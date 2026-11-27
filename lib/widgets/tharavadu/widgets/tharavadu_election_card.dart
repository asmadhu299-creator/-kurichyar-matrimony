import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kurichiyar_matrimony/core/models/tharavadu_election_model.dart';
import 'package:kurichiyar_matrimony/core/services/tharavadu_election_service.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';

/// Interactive UI Card for Tharavadu Automated Elections, 24-hour Run-Offs,
/// and Seniority/Incumbent Fallback displays.
class TharavaduElectionCard extends StatefulWidget {
  final TharavaduElection election;
  final bool isClanMember;
  final UserProfile? currentUser;
  final VoidCallback? onRefresh;

  const TharavaduElectionCard({
    super.key,
    required this.election,
    required this.isClanMember,
    this.currentUser,
    this.onRefresh,
  });

  @override
  State<TharavaduElectionCard> createState() => _TharavaduElectionCardState();
}

class _TharavaduElectionCardState extends State<TharavaduElectionCard> {
  Timer? _countdownTimer;
  Duration _remaining = Duration.zero;
  bool _isSubmittingVote = false;
  bool _showAdminTestingTools = false;

  @override
  void initState() {
    super.initState();
    _updateRemaining();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        _updateRemaining();
      }
    });
  }

  void _updateRemaining() {
    setState(() {
      _remaining = widget.election.remainingTime;
    });

    // If active and just hit zero, trigger evaluation
    if (widget.election.status == ElectionStatus.active &&
        widget.election.isExpired &&
        !_isSubmittingVote) {
      TharavaduElectionService.instance.evaluateAndProcessElection(widget.election);
    }
  }

  @override
  void didUpdateWidget(covariant TharavaduElectionCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateRemaining();
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
  }

  String _formatRemaining(Duration d) {
    if (d <= Duration.zero) return 'സമയം കഴിഞ്ഞു (Tallying...)';
    final hours = d.inHours;
    final minutes = d.inMinutes.remainder(60);
    final seconds = d.inSeconds.remainder(60);

    if (hours > 0) {
      return '${hours}h ${minutes}m ${seconds}s';
    } else if (minutes > 0) {
      return '${minutes}m ${seconds}s';
    } else {
      return '${seconds}s';
    }
  }

  String _getCurrentUserId() {
    final u = widget.currentUser ?? MockData().currentUser;
    return u?.id ?? 'guest';
  }

  String _getCurrentUserName() {
    final u = widget.currentUser ?? MockData().currentUser;
    return (u?.name.isNotEmpty == true) ? u!.name : 'അംഗം';
  }

  Future<void> _handleVote(TharavaduCandidate candidate) async {
    if (!widget.isClanMember) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('തറവാട് അംഗങ്ങൾക്ക് മാത്രമേ വോട്ട് ചെയ്യാൻ അനുവാദമുള്ളൂ.'),
          backgroundColor: Colors.deepOrange,
        ),
      );
      return;
    }

    final userId = _getCurrentUserId();
    if (userId == 'guest' || userId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('വോട്ട് രേഖപ്പെടുത്താൻ ലോഗിൻ ചെയ്യുക.'),
          backgroundColor: Colors.deepOrange,
        ),
      );
      return;
    }

    setState(() => _isSubmittingVote = true);
    try {
      await TharavaduElectionService.instance.castVote(
        electionId: widget.election.id,
        candidateId: candidate.id,
        voterUserId: userId,
        voterUserName: _getCurrentUserName(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${candidate.name}-ന് നിങ്ങളുടെ വോട്ട് രേഖപ്പെടുത്തി!'),
            backgroundColor: const Color(0xFF006400),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmittingVote = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final election = widget.election;
    final isRunoff = election.isRunoff;
    final isCompleted = election.status == ElectionStatus.completed;
    final isTied = election.status == ElectionStatus.tied;
    final currentUserId = _getCurrentUserId();
    final userVotedCandidateId = election.getUserVotedCandidateId(currentUserId);
    final totalVotes = election.totalVotes;

    // Theme styling based on election state
    final Color primaryColor = isCompleted
        ? const Color(0xFF006400)
        : (isRunoff ? const Color(0xFFD97706) : const Color(0xFF000080));

    final Color badgeBgColor = isCompleted
        ? const Color(0xFFE8F5E9)
        : (isRunoff ? const Color(0xFFFEF3C7) : const Color(0xFFEEF2FF));

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isRunoff
              ? const Color(0xFFF59E0B)
              : (isCompleted ? const Color(0xFF4CAF50) : const Color(0xFFCBD5E1)),
          width: isRunoff ? 2.0 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: (isRunoff ? Colors.amber : Colors.blueGrey).withValues(alpha: 0.12),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Header Banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: badgeBgColor,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(15),
                topRight: Radius.circular(15),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  isCompleted
                      ? Icons.military_tech_rounded
                      : (isRunoff ? Icons.balance_rounded : Icons.how_to_vote_rounded),
                  color: primaryColor,
                  size: 22,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              isRunoff
                                  ? '⚖️ 24-മണിക്കൂർ ടൈ-ബ്രേക്കർ റൺ-ഓഫ്'
                                  : (isCompleted
                                      ? '🏆 അഡ്മിൻ തെരഞ്ഞെടുക്കപ്പെട്ടു'
                                      : '🗳️ തറവാട് അഡ്മിൻ തെരഞ്ഞെടുപ്പ്'),
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: primaryColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (isRunoff && !isCompleted) ...[
                            const SizedBox(width: 6),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDC2626),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'RUN-OFF',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        election.title,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Remaining Time or Completed Status Badge
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? const Color(0xFF2E7D32)
                        : (isRunoff ? const Color(0xFFB45309) : const Color(0xFF1E3A8A)),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    isCompleted
                        ? 'പൂർത്തിയായി'
                        : (isTied ? 'ടൈ സംഭവിച്ചു' : _formatRemaining(_remaining)),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 2. Tie Notice / Explanatory Banner
          if (isRunoff && !isCompleted)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              color: const Color(0xFFFFFBEB),
              child: Row(
                children: [
                  const Icon(Icons.info_outline, color: Color(0xFFB45309), size: 16),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ആദ്യ ഘട്ടത്തിൽ സ്ഥാനാർത്ഥികൾ തുല്യ വോട്ട് നേടിയതിനാൽ ഈ 24 മണിക്കൂർ റൺ-ഓഫ് ആരംഭിച്ചു. വീണ്ടും ടൈ ആയാൽ സീനിയോറിറ്റി / മുൻ അഡ്മിൻ മുൻഗണന വഴി അഡ്മിനെ നിശ്ചയിക്കും.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.amber.shade900,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          // 3. Completed Winner Banner
          if (isCompleted && election.winnerName != null)
            Container(
              margin: const EdgeInsets.all(12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFF0FDF4), Color(0xFFDCFCE7)],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFF86EFAC)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: Color(0xFF16A34A),
                        child: Icon(Icons.military_tech, color: Colors.white, size: 24),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'വിജയി: ${election.winnerName}',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: Color(0xFF166534),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              election.winnerReason ?? 'ഭൂരിപക്ഷം വോട്ട് നേടി തെരഞ്ഞെടുക്കപ്പെട്ടു.',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.green.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

          // 4. Candidates Ballot List
          Padding(
            padding: const EdgeInsets.all(12.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isCompleted ? 'അന്തിമ വോട്ട് നില (Final Tally):' : 'സ്ഥാനാർത്ഥികൾ (Candidates):',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF475569),
                      ),
                    ),
                    Text(
                      'ആകെ വോട്ടുകൾ: $totalVotes',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                ...election.candidates.map((candidate) {
                  final bool hasVotedThis = userVotedCandidateId == candidate.id;
                  final double percent = totalVotes > 0 ? (candidate.votes / totalVotes) : 0.0;
                  final bool isWinner = election.winnerId == candidate.id;
                  final regDateFormatted = DateFormat('dd/MM/yyyy').format(candidate.registeredAt);

                  return Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isWinner
                          ? const Color(0xFFF0FDF4)
                          : (hasVotedThis ? const Color(0xFFF8FAFC) : Colors.white),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isWinner
                            ? const Color(0xFF22C55E)
                            : (hasVotedThis ? const Color(0xFF000080) : Colors.grey.shade300),
                        width: (hasVotedThis || isWinner) ? 1.5 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // Candidate Avatar
                            CircleAvatar(
                              radius: 18,
                              backgroundColor: Colors.grey.shade200,
                              backgroundImage: candidate.photoUrl != null &&
                                      candidate.photoUrl!.isNotEmpty
                                  ? NetworkImage(candidate.photoUrl!)
                                  : null,
                              child: candidate.photoUrl == null || candidate.photoUrl!.isEmpty
                                  ? Text(
                                      candidate.name.isNotEmpty ? candidate.name[0] : '?',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF000080),
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          candidate.name,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13,
                                            color: isWinner
                                                ? const Color(0xFF15803D)
                                                : const Color(0xFF1E293B),
                                          ),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      if (isWinner) ...[
                                        const SizedBox(width: 4),
                                        const Icon(Icons.check_circle,
                                            color: Color(0xFF16A34A), size: 16),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  // Seniority & Incumbent metadata pills
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 4,
                                    children: [
                                      if (candidate.isIncumbent)
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 6, vertical: 1.5),
                                          decoration: BoxDecoration(
                                            color: const Color(0xFFEFF6FF),
                                            borderRadius: BorderRadius.circular(4),
                                            border: Border.all(color: const Color(0xFF93C5FD)),
                                          ),
                                          child: const Text(
                                            '⭐ നിലവിലെ അഡ്മിൻ (Incumbent)',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w600,
                                              color: Color(0xFF1D4ED8),
                                            ),
                                          ),
                                        ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 6, vertical: 1.5),
                                        decoration: BoxDecoration(
                                          color: Colors.grey.shade100,
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          '📅 രജിസ്ട്രേഷൻ: $regDateFormatted (Seniority)',
                                          style: TextStyle(
                                            fontSize: 9.5,
                                            color: Colors.grey.shade700,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 8),

                            // Vote Button (if active)
                            if (!isCompleted && !isTied)
                              ElevatedButton(
                                onPressed: (_isSubmittingVote || hasVotedThis)
                                    ? null
                                    : () => _handleVote(candidate),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: hasVotedThis
                                      ? const Color(0xFF006400)
                                      : (isRunoff
                                          ? const Color(0xFFD97706)
                                          : const Color(0xFF000080)),
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                                child: Text(
                                  hasVotedThis ? '✓ വോട്ട് ചെയ്തു' : 'വോട്ട്',
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                          ],
                        ),

                        const SizedBox(height: 8),

                        // Vote Progress Bar & Tally
                        Row(
                          children: [
                            Expanded(
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: LinearProgressIndicator(
                                  value: percent,
                                  minHeight: 8,
                                  backgroundColor: Colors.grey.shade200,
                                  valueColor: AlwaysStoppedAnimation<Color>(
                                    isWinner
                                        ? const Color(0xFF16A34A)
                                        : (isRunoff
                                            ? const Color(0xFFF59E0B)
                                            : const Color(0xFF3B82F6)),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Text(
                              '${candidate.votes} വോട്ട് (${(percent * 100).toStringAsFixed(0)}%)',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  );
                }),
              ],
            ),
          ),

          // 5. Member restriction or testing controls
          if (!widget.isClanMember)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 12),
              color: Colors.amber.shade50,
              child: const Text(
                'ℹ️ നിങ്ങൾ ഈ തറവാട്ടിലെ ഔദ്യോഗിക അംഗമല്ല. അംഗങ്ങൾക്ക് മാത്രമേ വോട്ടെടുപ്പിൽ പങ്കെടുക്കാൻ സാധിക്കൂ.',
                style: TextStyle(fontSize: 10.5, color: Color(0xFF92400E)),
                textAlign: TextAlign.center,
              ),
            ),

          // 6. Admin / Testing Tools Toggle
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      _showAdminTestingTools = !_showAdminTestingTools;
                    });
                  },
                  icon: Icon(
                    _showAdminTestingTools
                        ? Icons.keyboard_arrow_up
                        : Icons.build_circle_outlined,
                    size: 15,
                    color: Colors.grey.shade600,
                  ),
                  label: Text(
                    _showAdminTestingTools ? 'ടെസ്റ്റിംഗ് ടൂളുകൾ ഒതുക്കുക' : 'ടൈ-ബ്രേക്കർ ഡെമോ ടൂളുകൾ (Demo)',
                    style: TextStyle(fontSize: 10.5, color: Colors.grey.shade600),
                  ),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ),
          ),

          if (_showAdminTestingTools)
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 10),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '⚡ ഓട്ടോമേറ്റഡ് ടൈ-ബ്രേക്കർ വെരിഫിക്കേഷൻ:',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF334155)),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await TharavaduElectionService.instance
                              .simulateTieVoteForTesting(widget.election.id);
                          if (mounted) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('സ്ഥാനാർത്ഥികൾക്ക് തുല്യ വോട്ട് നൽകി (Tie Simulated)!'),
                                backgroundColor: Color(0xFF000080),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.equalizer, size: 14),
                        label: const Text('തുല്യ വോട്ട് നൽകുക (Simulate Tie)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(fontSize: 10.5),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await TharavaduElectionService.instance
                              .forceExpireAndEvaluate(widget.election.id);
                          if (mounted) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('സമയം അവസാനിപ്പിച്ചു, ഫലം കണക്കാക്കി!'),
                                backgroundColor: Color(0xFF006400),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.timer_off, size: 14),
                        label: const Text('സമയം അവസാനിപ്പിക്കുക (Tally Now)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFD97706),
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(fontSize: 10.5),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                        ),
                      ),
                      ElevatedButton.icon(
                        onPressed: () async {
                          final messenger = ScaffoldMessenger.of(context);
                          await TharavaduElectionService.instance.seedElectionForClan(
                            clanId: widget.election.clanId,
                            clanName: widget.election.clanName,
                          );
                          if (mounted) {
                            messenger.showSnackBar(
                              const SnackBar(
                                content: Text('പുതിയ തെരഞ്ഞെടുപ്പ് ആരംഭിച്ചു!'),
                                backgroundColor: Color(0xFF006400),
                              ),
                            );
                          }
                        },
                        icon: const Icon(Icons.restart_alt, size: 14),
                        label: const Text('പുതിയ തെരഞ്ഞെടുപ്പ്'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.grey.shade700,
                          foregroundColor: Colors.white,
                          textStyle: const TextStyle(fontSize: 10.5),
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          minimumSize: Size.zero,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
