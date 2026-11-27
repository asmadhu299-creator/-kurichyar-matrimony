import 'package:cloud_firestore/cloud_firestore.dart';

/// Candidate in a Tharavadu Admin Election
class TharavaduCandidate {
  final String id;
  final String name;
  final String? photoUrl;
  final int votes;
  final List<String> voters;
  final DateTime registeredAt; // Seniority date (earlier date = higher seniority)
  final bool isIncumbent; // Incumbent priority if tied

  const TharavaduCandidate({
    required this.id,
    required this.name,
    this.photoUrl,
    this.votes = 0,
    this.voters = const [],
    required this.registeredAt,
    this.isIncumbent = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'photo_url': photoUrl ?? '',
      'votes': votes,
      'voters': voters,
      'registered_at': registeredAt.toIso8601String(),
      'is_incumbent': isIncumbent,
    };
  }

  factory TharavaduCandidate.fromMap(Map<String, dynamic> map) {
    DateTime reg = DateTime.now();
    final r = map['registered_at'];
    if (r is Timestamp) {
      reg = r.toDate();
    } else if (r != null) {
      reg = DateTime.tryParse(r.toString()) ?? DateTime.now();
    }

    return TharavaduCandidate(
      id: map['id']?.toString() ?? '',
      name: map['name']?.toString() ?? 'അംഗം',
      photoUrl: map['photo_url']?.toString(),
      votes: (map['votes'] as int?) ?? ((map['voters'] as List?)?.length ?? 0),
      voters: (map['voters'] as List<dynamic>?)?.map((e) => e.toString()).toList() ?? [],
      registeredAt: reg,
      isIncumbent: map['is_incumbent'] == true,
    );
  }

  TharavaduCandidate copyWith({
    int? votes,
    List<String>? voters,
    bool? isIncumbent,
    DateTime? registeredAt,
  }) {
    return TharavaduCandidate(
      id: id,
      name: name,
      photoUrl: photoUrl,
      votes: votes ?? this.votes,
      voters: voters ?? this.voters,
      registeredAt: registeredAt ?? this.registeredAt,
      isIncumbent: isIncumbent ?? this.isIncumbent,
    );
  }
}

enum ElectionStatus {
  active,
  tied,
  completed,
}

/// Tharavadu Election with automated tie detection, 24h run-off, and seniority fallback
class TharavaduElection {
  final String id;
  final int clanId;
  final String clanName;
  final String title;
  final ElectionStatus status;
  final DateTime startTime;
  final DateTime endTime;
  final List<TharavaduCandidate> candidates;
  final bool isRunoff;
  final String? originalElectionId;
  final String? runoffElectionId;
  final List<String> tiedCandidateIds;
  final String? winnerId;
  final String? winnerName;
  final String? winnerReason;
  final DateTime? completedAt;

  const TharavaduElection({
    required this.id,
    required this.clanId,
    required this.clanName,
    required this.title,
    required this.status,
    required this.startTime,
    required this.endTime,
    required this.candidates,
    this.isRunoff = false,
    this.originalElectionId,
    this.runoffElectionId,
    this.tiedCandidateIds = const [],
    this.winnerId,
    this.winnerName,
    this.winnerReason,
    this.completedAt,
  });

  bool get isExpired => DateTime.now().isAfter(endTime);

  Duration get remainingTime {
    final diff = endTime.difference(DateTime.now());
    return diff.isNegative ? Duration.zero : diff;
  }

  int get totalVotes {
    int count = 0;
    for (final c in candidates) {
      count += c.votes;
    }
    return count;
  }

  int get maxVotes {
    if (candidates.isEmpty) return 0;
    int max = 0;
    for (final c in candidates) {
      if (c.votes > max) max = c.votes;
    }
    return max;
  }

  List<TharavaduCandidate> get topCandidates {
    if (candidates.isEmpty) return [];
    final max = maxVotes;
    return candidates.where((c) => c.votes == max).toList();
  }

  bool get isTie => topCandidates.length > 1;

  bool hasUserVoted(String userId) {
    if (userId.isEmpty) return false;
    return candidates.any((c) => c.voters.contains(userId));
  }

  String? getUserVotedCandidateId(String userId) {
    if (userId.isEmpty) return null;
    for (final c in candidates) {
      if (c.voters.contains(userId)) return c.id;
    }
    return null;
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'clan_id': clanId,
      'clan_name': clanName,
      'title': title,
      'status': status.name,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime.toIso8601String(),
      'candidates': candidates.map((c) => c.toMap()).toList(),
      'is_runoff': isRunoff,
      'original_election_id': originalElectionId,
      'runoff_election_id': runoffElectionId,
      'tied_candidate_ids': tiedCandidateIds,
      'winner_id': winnerId,
      'winner_name': winnerName,
      'winner_reason': winnerReason,
      'completed_at': completedAt?.toIso8601String(),
    };
  }

  factory TharavaduElection.fromMap(Map<String, dynamic> map) {
    DateTime parseDt(dynamic val, DateTime fallback) {
      if (val is Timestamp) return val.toDate();
      if (val != null) return DateTime.tryParse(val.toString()) ?? fallback;
      return fallback;
    }

    final statusStr = (map['status'] ?? 'active').toString().toLowerCase();
    ElectionStatus s = ElectionStatus.active;
    if (statusStr == 'tied') s = ElectionStatus.tied;
    if (statusStr == 'completed') s = ElectionStatus.completed;

    final candidateList = (map['candidates'] as List<dynamic>?)
            ?.map((c) => TharavaduCandidate.fromMap(Map<String, dynamic>.from(c as Map)))
            .toList() ??
        [];

    final tiedIds = (map['tied_candidate_ids'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .toList() ??
        [];

    return TharavaduElection(
      id: map['id']?.toString() ?? '',
      clanId: (map['clan_id'] as int?) ?? 0,
      clanName: map['clan_name']?.toString() ?? 'തറവാട്',
      title: map['title']?.toString() ?? 'തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ്',
      status: s,
      startTime: parseDt(map['start_time'], DateTime.now()),
      endTime: parseDt(map['end_time'], DateTime.now().add(const Duration(hours: 24))),
      candidates: candidateList,
      isRunoff: map['is_runoff'] == true,
      originalElectionId: map['original_election_id']?.toString(),
      runoffElectionId: map['runoff_election_id']?.toString(),
      tiedCandidateIds: tiedIds,
      winnerId: map['winner_id']?.toString(),
      winnerName: map['winner_name']?.toString(),
      winnerReason: map['winner_reason']?.toString(),
      completedAt: map['completed_at'] != null ? parseDt(map['completed_at'], DateTime.now()) : null,
    );
  }
}
