import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../models/tharavadu_election_model.dart';
import 'notification_manager.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';

/// Service managing Tharavadu automated voting, 24-hour tie-breaker run-off elections,
/// and seniority / incumbent fallback admin selection.
class TharavaduElectionService {
  TharavaduElectionService._internal();
  static final TharavaduElectionService instance = TharavaduElectionService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Set<String> _processingElectionIds = {};

  /// Streams active or most recent election for a specific Tharavadu/Clan
  Stream<TharavaduElection?> streamActiveOrLatestElection(int clanId) {
    return _firestore
        .collection('tharavadu_elections')
        .where('clan_id', isEqualTo: clanId)
        .snapshots()
        .map((snapshot) {
      if (snapshot.docs.isEmpty) return null;

      final elections = snapshot.docs.map((doc) {
        final data = doc.data();
        data['id'] = doc.id;
        return TharavaduElection.fromMap(data);
      }).toList();

      // Check if any active election has expired and needs automatic processing
      for (final election in elections) {
        if (election.status == ElectionStatus.active && election.isExpired) {
          _scheduleAutoProcessing(election);
        }
      }

      // Priority 1: Active 24-hour run-off election
      try {
        final activeRunoff = elections.firstWhere(
          (e) => e.status == ElectionStatus.active && e.isRunoff && !e.isExpired,
        );
        return activeRunoff;
      } catch (_) {}

      // Priority 2: Active regular election
      try {
        final activeGeneral = elections.firstWhere(
          (e) => e.status == ElectionStatus.active && !e.isExpired,
        );
        return activeGeneral;
      } catch (_) {}

      // Priority 3: Any active election that just expired (waiting for tally)
      try {
        final expiring = elections.firstWhere((e) => e.status == ElectionStatus.active);
        return expiring;
      } catch (_) {}

      // Priority 4: Most recent completed or tied election
      elections.sort((a, b) => b.endTime.compareTo(a.endTime));
      return elections.isNotEmpty ? elections.first : null;
    });
  }

  void _scheduleAutoProcessing(TharavaduElection election) {
    if (_processingElectionIds.contains(election.id)) return;
    _processingElectionIds.add(election.id);
    Future.microtask(() async {
      try {
        await evaluateAndProcessElection(election);
      } catch (e) {
        debugPrint('[TharavaduElectionService] Error auto-processing election ${election.id}: $e');
      } finally {
        _processingElectionIds.remove(election.id);
      }
    });
  }

  /// Automatically evaluates the election outcome when voting ends:
  /// 1. Detects ties automatically.
  /// 2. If tied in regular election, triggers a 24-hour tie-breaker run-off election
  ///    specifically between the tied candidates.
  /// 3. If still tied after the 24-hour run-off, falls back to incumbent priority
  ///    or seniority (earlier registration date) to select the admin.
  Future<void> evaluateAndProcessElection(TharavaduElection election, {bool force = false}) async {
    final docRef = _firestore.collection('tharavadu_elections').doc(election.id);
    final freshDoc = await docRef.get();
    if (!freshDoc.exists) return;

    final freshData = freshDoc.data()!;
    freshData['id'] = freshDoc.id;
    final currentElection = TharavaduElection.fromMap(freshData);

    // Ensure election is active or forced
    if (currentElection.status != ElectionStatus.active && !force) {
      return;
    }

    if (!currentElection.isExpired && !force) {
      return;
    }

    final candidates = currentElection.candidates;
    if (candidates.isEmpty) {
      debugPrint('[TharavaduElectionService] No candidates in election ${currentElection.id}');
      return;
    }

    // 1. Tally votes & detect top candidate(s)
    int highestVotes = -1;
    for (final c in candidates) {
      if (c.votes > highestVotes) {
        highestVotes = c.votes;
      }
    }

    final topCandidates = candidates.where((c) => c.votes == highestVotes).toList();

    debugPrint('[TharavaduElectionService] Tallying election ${currentElection.id}: '
        'maxVotes=$highestVotes, topCandidates=${topCandidates.map((c) => "${c.name}(${c.votes})").join(", ")}');

    // CASE 1: Clear Winner (No Tie)
    if (topCandidates.length == 1) {
      final winner = topCandidates.first;
      final String reason = currentElection.isRunoff
          ? '24 മണിക്കൂർ ടൈ-ബ്രേക്കർ റൺ-ഓഫിൽ ഭൂരിപക്ഷം വോട്ടുകൾ ($highestVotes വോട്ടുകൾ) നേടി വിജയിച്ചു'
          : 'ഭൂരിപക്ഷം വോട്ടുകൾ നേടി ($highestVotes വോട്ടുകൾ) വിജയിച്ചു';

      await _appointAdmin(
        election: currentElection,
        winner: winner,
        reason: reason,
      );
      return;
    }

    // CASE 2: Tie in First-Round Election -> Trigger 24-Hour Run-Off Election
    if (!currentElection.isRunoff) {
      final tiedCandidateIds = topCandidates.map((c) => c.id).toList();
      final tiedCandidateNames = topCandidates.map((c) => c.name).join(', ');

      debugPrint('[TharavaduElectionService] Tie detected between $tiedCandidateNames! '
          'Triggering 24-hour tie-breaker run-off election...');

      final runoffRef = _firestore.collection('tharavadu_elections').doc();
      final now = DateTime.now();
      final runoffEndTime = now.add(const Duration(hours: 24));

      // 1. Mark original election as tied
      await docRef.update({
        'status': ElectionStatus.tied.name,
        'tied_candidate_ids': tiedCandidateIds,
        'runoff_election_id': runoffRef.id,
        'completed_at': now.toIso8601String(),
      });

      // 2. Create the 24-hour run-off election strictly between tied candidates (votes reset to 0)
      final runoffCandidates = topCandidates.map((c) {
        return TharavaduCandidate(
          id: c.id,
          name: c.name,
          photoUrl: c.photoUrl,
          votes: 0,
          voters: const [],
          registeredAt: c.registeredAt,
          isIncumbent: c.isIncumbent,
        );
      }).toList();

      final runoffElection = TharavaduElection(
        id: runoffRef.id,
        clanId: currentElection.clanId,
        clanName: currentElection.clanName,
        title: '${currentElection.clanName} അഡ്മിൻ ടൈ-ബ്രേക്കർ റൺ-ഓഫ് തെരഞ്ഞെടുപ്പ് (24 മണിക്കൂർ)',
        status: ElectionStatus.active,
        startTime: now,
        endTime: runoffEndTime,
        candidates: runoffCandidates,
        isRunoff: true,
        originalElectionId: currentElection.id,
        tiedCandidateIds: tiedCandidateIds,
      );

      await runoffRef.set(runoffElection.toMap());

      // 3. Post Announcement in Tharavadu chat
      await _postTharavaduAnnouncement(
        clanId: currentElection.clanId,
        clanName: currentElection.clanName,
        title: '⚖️ അഡ്മിൻ തെരഞ്ഞെടുപ്പിൽ തുല്യ വോട്ട് (ടൈ)!',
        message: 'സ്ഥാനാർത്ഥികളായ $tiedCandidateNames എന്നിവർ തുല്യ വോട്ടുകൾ ($highestVotes വോട്ടുകൾ വീതം) നേടിയിരിക്കുന്നു.\n\n'
            'തുല്യ വോട്ടുകൾ പിളർക്കാൻ ഇവർക്കായി പ്രത്യേക 24 മണിക്കൂർ ടൈ-ബ്രേക്കർ റൺ-ഓഫ് വോട്ടെടുപ്പ് ആരംഭിച്ചിരിക്കുന്നു! '
            'എല്ലാ തറവാട് അംഗങ്ങളും അടുത്ത 24 മണിക്കൂറിനുള്ളിൽ വോട്ട് രേഖപ്പെടുത്തുക.',
      );

      // 4. Trigger push/local notification
      NotificationManager.showNotification(
        title: AppStrings.byLang(activeAppLang(), 'notifElectionRunoffTitle'),
        body: AppStrings.byLang(activeAppLang(), 'notifElectionRunoffBody',
            args: {'clan': currentElection.clanName}),
        type: 'kym_ch_tharavadu_feed',
      );
      return;
    }

    // CASE 3: Still Tied After 24-Hour Run-Off Election -> Fallback to Seniority or Incumbent Priority
    debugPrint('[TharavaduElectionService] Run-off election ${currentElection.id} still tied! '
        'Falling back to Incumbent Priority or Seniority...');

    TharavaduCandidate? winner;
    String winnerReason = '';

    // Step 3a: Incumbent Priority Check
    final incumbentCandidates = topCandidates.where((c) => c.isIncumbent).toList();
    if (incumbentCandidates.isNotEmpty) {
      winner = incumbentCandidates.first;
      winnerReason = '24-മണിക്കൂർ റൺ-ഓഫിൽ തുല്യ വോട്ട് വന്നതിനെ തുടർന്ന് മുൻ അഡ്മിൻ മുൻഗണന (Incumbent Priority) പ്രകാരം തെരഞ്ഞെടുക്കപ്പെട്ടു.';
      debugPrint('[TharavaduElectionService] Resolved tie via Incumbent Priority: ${winner.name}');
    } else {
      // Step 3b: Fall back to Seniority Priority (earliest registered date)
      final sortedBySeniority = List<TharavaduCandidate>.from(topCandidates)
        ..sort((a, b) => a.registeredAt.compareTo(b.registeredAt));

      winner = sortedBySeniority.first;
      final regDateFormatted = DateFormat('dd MMM yyyy').format(winner.registeredAt);
      winnerReason = '24-മണിക്കൂർ റൺ-ഓഫിൽ തുല്യ വോട്ട് വന്നതിനെ തുടർന്ന് സീനിയോറിറ്റി (മുൻഗണനാ രജിസ്ട്രേഷൻ തീയതി: $regDateFormatted) പ്രകാരം തെരഞ്ഞെടുക്കപ്പെട്ടു.';
      debugPrint('[TharavaduElectionService] Resolved tie via Seniority Priority: ${winner.name} (Reg: $regDateFormatted)');
    }

    // Finalize the run-off election with seniority/incumbent winner
    await _appointAdmin(
      election: currentElection,
      winner: winner,
      reason: winnerReason,
      isSeniorityResolution: true,
    );
  }

  /// Appoints the winning candidate as the Tharavadu Admin across Firestore and Chat
  Future<void> _appointAdmin({
    required TharavaduElection election,
    required TharavaduCandidate winner,
    required String reason,
    bool isSeniorityResolution = false,
  }) async {
    final now = DateTime.now();

    // 1. Update election document to completed
    await _firestore.collection('tharavadu_elections').doc(election.id).update({
      'status': ElectionStatus.completed.name,
      'winner_id': winner.id,
      'winner_name': winner.name,
      'winner_reason': reason,
      'completed_at': now.toIso8601String(),
    });

    // 2. Update Tharavadu / Clan record with newly appointed admin
    await _firestore.collection('kurichiyar_clans').doc(election.clanId.toString()).set({
      'admin_id': winner.id,
      'admin_name': winner.name,
      'admin_selected_at': now.toIso8601String(),
      'admin_selection_reason': reason,
    }, SetOptions(merge: true));

    // 3. Update member's profile role to 'clan_admin'
    if (winner.id.isNotEmpty && winner.id != 'guest') {
      try {
        await _firestore.collection('kurichiyar_profiles').doc(winner.id).set({
          'role': 'clan_admin',
          'is_elder': true,
          'clan_admin_assigned_at': now.toIso8601String(),
        }, SetOptions(merge: true));
      } catch (e) {
        debugPrint('[TharavaduElectionService] Error updating winner profile: $e');
      }
    }

    // 4. Post celebration announcement in Tharavadu chat
    final headerEmoji = isSeniorityResolution ? '🏛️' : '🏆';
    final announcementTitle = isSeniorityResolution
        ? '$headerEmoji ടൈ-ബ്രേക്കർ റൺ-ഓഫ് ഫലം പ്രഖ്യാപിച്ചു!'
        : '$headerEmoji തെരഞ്ഞെടുപ്പ് ഫലം പ്രഖ്യാപിച്ചു!';

    final announcementBody = 'അഭിനന്ദനങ്ങൾ! ${winner.name} ${election.clanName} തറവാടിന്റെ അഡ്മിനായി ഔദ്യോഗികമായി തെരഞ്ഞെടുക്കപ്പെട്ടിരിക്കുന്നു.\n\n'
        '📌 തെരഞ്ഞെടുപ്പ് രീതി: $reason';

    await _postTharavaduAnnouncement(
      clanId: election.clanId,
      clanName: election.clanName,
      title: announcementTitle,
      message: announcementBody,
    );

    // 5. Trigger notification
    NotificationManager.showNotification(
      title: AppStrings.byLang(activeAppLang(), 'notifElectionWinnerTitle'),
      body: AppStrings.byLang(activeAppLang(), 'notifElectionWinnerBody',
          args: {'clan': election.clanName, 'winner': winner.name}),
      type: 'kym_ch_tharavadu_feed',
    );
  }

  /// Casts or switches a member's vote in an active election
  Future<void> castVote({
    required String electionId,
    required String candidateId,
    required String voterUserId,
    required String voterUserName,
  }) async {
    if (voterUserId.isEmpty) {
      throw Exception('വോട്ടർ ലോഗിൻ ചെയ്തിരിക്കണം (User must be logged in)');
    }

    final docRef = _firestore.collection('tharavadu_elections').doc(electionId);
    final docSnap = await docRef.get();
    if (!docSnap.exists) {
      throw Exception('തെരഞ്ഞെടുപ്പ് കണ്ടെത്തിയില്ല (Election not found)');
    }

    final election = TharavaduElection.fromMap(docSnap.data()!);
    if (election.status != ElectionStatus.active) {
      throw Exception('ഈ തെരഞ്ഞെടുപ്പ് അവസാനിച്ചിരിക്കുന്നു (Election is no longer active)');
    }

    if (election.isExpired) {
      // Auto-trigger evaluation
      evaluateAndProcessElection(election);
      throw Exception('വോട്ടെടുപ്പ് സമയം അവസാനിച്ചു (Voting time expired)');
    }

    // Update candidates list: ensure 1 vote per voter (switch candidate if already voted)
    final updatedCandidates = election.candidates.map((c) {
      final voters = List<String>.from(c.voters);
      if (c.id == candidateId) {
        if (!voters.contains(voterUserId)) {
          voters.add(voterUserId);
        }
      } else {
        voters.remove(voterUserId);
      }
      return c.copyWith(
        voters: voters,
        votes: voters.length,
      );
    }).toList();

    await docRef.update({
      'candidates': updatedCandidates.map((c) => c.toMap()).toList(),
    });

    // Record individual ballot for audit trail
    await docRef.collection('votes').doc(voterUserId).set({
      'candidate_id': candidateId,
      'voter_id': voterUserId,
      'voter_name': voterUserName,
      'voted_at': FieldValue.serverTimestamp(),
    });
  }

  /// Broadcasts a system announcement to the Tharavadu chat feed
  Future<void> _postTharavaduAnnouncement({
    required int clanId,
    required String clanName,
    required String title,
    required String message,
  }) async {
    try {
      final chatRef = _firestore.collection('tharavad_chat_messages').doc();
      final now = DateTime.now();

      await chatRef.set({
        'id': chatRef.id,
        'clan_id': clanId,
        'tharavad_name': clanName,
        'sender_id': 'system_election_bot',
        'sender_name': '🏛️ തറവാട് തെരഞ്ഞെടുപ്പ് കമ്മീഷൻ',
        'text': '$title\n\n$message',
        'message_type': 'ANNOUNCEMENT',
        'audience_scope': 'THARAVAD_ONLY',
        'is_pinned': true,
        'pinned_at': now.toIso8601String(),
        'pinned_by_id': 'system',
        'timestamp': FieldValue.serverTimestamp(),
        'created_at_timestamp': now.millisecondsSinceEpoch,
        'expires_at_timestamp': now.add(const Duration(days: 7)).millisecondsSinceEpoch,
        'likes_count': 0,
      });
    } catch (e) {
      debugPrint('[TharavaduElectionService] Error posting announcement: $e');
    }
  }

  /// Seeds an election for a clan if none exists, using real registered clan members as candidates.
  Future<TharavaduElection> seedElectionForClan({
    required int clanId,
    required String clanName,
    Duration duration = const Duration(hours: 24),
  }) async {
    final docRef = _firestore.collection('tharavadu_elections').doc();
    final now = DateTime.now();

    final List<TharavaduCandidate> candidates = [];
    try {
      final snap = await _firestore
          .collection('users')
          .where('mother_clan_id', isEqualTo: clanId)
          .limit(5)
          .get();

      for (int i = 0; i < snap.docs.length; i++) {
        final d = snap.docs[i];
        final data = d.data();
        final name = (data['full_name'] ?? data['name'] ?? 'കുടുംബാംഗം').toString();
        final photo = (data['photo_url'] ?? data['photoUrl'] ?? '').toString();
        final regAt = data['created_at'] is Timestamp
            ? (data['created_at'] as Timestamp).toDate()
            : DateTime.now().subtract(Duration(days: 30 * (i + 1)));

        candidates.add(
          TharavaduCandidate(
            id: d.id,
            name: name,
            photoUrl: photo,
            votes: 0,
            voters: const [],
            registeredAt: regAt,
            isIncumbent: i == 0,
          ),
        );
      }
    } catch (e) {
      debugPrint('Error fetching clan members for election: $e');
    }

    final election = TharavaduElection(
      id: docRef.id,
      clanId: clanId,
      clanName: clanName,
      title: '$clanName തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ്',
      status: ElectionStatus.active,
      startTime: now,
      endTime: now.add(duration),
      candidates: candidates,
      isRunoff: false,
    );

    await docRef.set(election.toMap());

    await _postTharavaduAnnouncement(
      clanId: clanId,
      clanName: clanName,
      title: '🗳️ പുതിയ തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ് ആരംഭിച്ചു!',
      message: '$clanName തറവാടിന്റെ അടുത്ത അഡ്മിനെ തെരഞ്ഞെടുക്കാനുള്ള വോട്ടെടുപ്പ് ആരംഭിച്ചു. എല്ലാ അംഗങ്ങളും സ്ഥാനാർത്ഥികളെ പരിശോധിച്ച് വോട്ട് രേഖപ്പെടുത്തുക.',
    );

    return election;
  }

  /// Helper for testing: Simulates an exact tie vote between the first two candidates
  Future<void> simulateTieVoteForTesting(String electionId) async {
    final docRef = _firestore.collection('tharavadu_elections').doc(electionId);
    final snap = await docRef.get();
    if (!snap.exists) return;

    final election = TharavaduElection.fromMap(snap.data()!);
    if (election.candidates.length < 2) return;

    final c0 = election.candidates[0];
    final c1 = election.candidates[1];

    final updated = election.candidates.map((c) {
      if (c.id == c0.id) {
        return c.copyWith(votes: 5, voters: ['test_voter_1', 'test_voter_2', 'test_voter_3', 'test_voter_4', 'test_voter_5']);
      } else if (c.id == c1.id) {
        return c.copyWith(votes: 5, voters: ['test_voter_6', 'test_voter_7', 'test_voter_8', 'test_voter_9', 'test_voter_10']);
      } else {
        return c.copyWith(votes: 1, voters: ['test_voter_other']);
      }
    }).toList();

    await docRef.update({
      'candidates': updated.map((c) => c.toMap()).toList(),
    });
  }

  /// Helper for testing: Fast-forwards the election timer to end immediately and triggers evaluation
  Future<void> forceExpireAndEvaluate(String electionId) async {
    final docRef = _firestore.collection('tharavadu_elections').doc(electionId);
    final snap = await docRef.get();
    if (!snap.exists) return;

    final pastEndTime = DateTime.now().subtract(const Duration(seconds: 5));
    await docRef.update({
      'end_time': pastEndTime.toIso8601String(),
    });

    final updatedSnap = await docRef.get();
    final updatedElection = TharavaduElection.fromMap(updatedSnap.data()!);
    await evaluateAndProcessElection(updatedElection, force: true);
  }
}
