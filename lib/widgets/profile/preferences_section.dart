import 'package:flutter/material.dart';

class PreferencesSection extends StatelessWidget {
  // 10 ചോദ്യങ്ങളുടെ ലിസ്റ്റ്
  static const List<String> preferenceQuestions = [
    "1. വിവാഹശേഷം ഭർത്താവിന്റെ മാതാപിതാക്കളോടൊപ്പം കൂട്ടുകുടുംബമായി താമസിക്കാൻ താല്പര്യമുണ്ടോ?",
    "2. ഭർത്താവിന്റെ ജോലിയുടെ ഭാഗമായി വിദേശത്തേക്കോ മറ്റൊരു സ്ഥലത്തേക്കോ താമസം മാറാൻ തയ്യാറാണോ?",
    "3. വിവാഹശേഷം ജോലിയും കുടുംബ ഉത്തരവാദിത്തങ്ങളും ഒരുമിച്ച് കൊണ്ടുപോകാൻ ഉദ്ദേശിക്കുന്നുണ്ടോ?",
    "4. വിവാഹത്തിന് മുൻപ് പരസ്പരം മനസ്സിലാക്കാൻ നേരിട്ട് സംസാരിക്കാൻ ആഗ്രഹിക്കുന്നുണ്ടോ?",
    "5. വിവാഹശേഷം അണുകുടുംബമായി മാറി താമസിക്കാനാണോ താല്പര്യം?",
    "6. കുടുംബത്തിലെ സാമ്പത്തിക കാര്യങ്ങൾ പരസ്പരം ഒരുമിച്ച് കൈകാര്യം ചെയ്യാൻ താല്പര്യപ്പെടുന്നുണ്ടോ?",
    "7. നൈറ്റ് ഷിഫ്റ്റോ അടിക്കടിയുള്ള യാത്രയോ ഉള്ള പങ്കാളിയെ സ്വീകരിക്കുന്നതിൽ ബുദ്ധിമുട്ടുണ്ടോ?",
    "8. കുടുംബത്തിലെ പ്രധാന തീരുമാനങ്ങൾ പങ്കാളിയോട് ആലോചിച്ച ശേഷം എടുക്കുവാൻ താല്പര്യപ്പെടുന്നുണ്ടോ?",
    "9. വിവാഹത്തിന് മുൻപ് നിലവിലുള്ള സാമ്പത്തിക ബാധ്യതകൾ പങ്കാളിയോട് തുറന്നു പറയാൻ തയ്യാറാണോ?",
    "10. അവധി ദിവസങ്ങളിൽ പങ്കാളിയോടൊപ്പം യാത്രകൾ ചെയ്യാനും ഇടപഴകാനും ഇഷ്ടപ്പെടുന്ന ആളാണോ?",
  ];

  final Map<String, dynamic> userAnswers; // യൂസർ നൽകിയ ഉത്തരങ്ങൾ
  final Map<String, dynamic>? myAnswers; // താരതമ്യം ചെയ്യാനുള്ള നിലവിലെ യൂസറുടെ ഉത്തരങ്ങൾ
  final bool showUnanswered; // വ്യക്തമാക്കാത്ത ചോദ്യങ്ങൾ കാണിക്കണോ എന്ന് തീരുമാനിക്കാൻ

  const PreferencesSection({
    super.key,
    required this.userAnswers,
    this.myAnswers,
    this.showUnanswered = true,
  });

  /// 🎯 രണ്ടാളും നൽകിയ ഉത്തരങ്ങൾ താരതമ്യം ചെയ്ത് 10-ൽ എത്ര പൊരുത്തമുണ്ട് എന്ന് കണക്കാക്കുന്നു
  static int calculateMatchScore(
    Map<String, dynamic>? myAnswers,
    Map<String, dynamic>? profileAnswers,
  ) {
    if (myAnswers == null || profileAnswers == null) return 0;
    int matchingCount = 0;
    const int totalQuestions = 10;

    for (int i = 1; i <= totalQuestions; i++) {
      final key = 'preference_$i';
      final altKey = 'question_$i';

      final myAns = (myAnswers[key] ?? myAnswers[altKey])?.toString().trim();
      final profAns = (profileAnswers[key] ?? profileAnswers[altKey])?.toString().trim();

      // രണ്ടാളും ഒരേ ഉത്തരം നൽകിയിട്ടുണ്ടെങ്കിൽ മാർക്ക് കൂട്ടാം
      if (myAns != null &&
          myAns.isNotEmpty &&
          myAns != 'വ്യക്തമാക്കിയിട്ടില്ല' &&
          profAns != null &&
          profAns.isNotEmpty &&
          profAns != 'വ്യക്തമാക്കിയിട്ടില്ല' &&
          myAns.toLowerCase() == profAns.toLowerCase()) {
        matchingCount++;
      }
    }
    return matchingCount; // 10-ൽ എത്ര മാർക്ക് എന്ന് ലഭിക്കും
  }

  /// 🎖️ പൊരുത്തം ബാഡ്ജ് നിർമ്മിക്കുന്ന വിജറ്റ് (Match Score Badge)
  static Widget buildMatchScoreBadge(int score) {
    final int percentage = score * 10; // പെർസെന്റേജ് കണക്കാക്കാൻ

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.indigo.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.indigo.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified, color: Colors.indigo, size: 18),
          const SizedBox(width: 6),
          Text(
            'പൊരുത്തം: $score/10 ($percentage%)',
            style: const TextStyle(
              fontWeight: FontWeight.bold,
              color: Colors.indigo,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ഉത്തരങ്ങൾ എന്തെങ്കിലും നൽകിയിട്ടുണ്ടോ എന്ന് പരിശോധിക്കുന്നു
    final hasAnyAnswers = preferenceQuestions.asMap().entries.any((entry) {
      final key = 'preference_${entry.key + 1}';
      final altKey = 'question_${entry.key + 1}';
      final ans = (userAnswers[key] ?? userAnswers[altKey])?.toString().trim();
      return ans != null && ans.isNotEmpty && ans != 'വ്യക്തമാക്കിയിട്ടില്ല';
    });

    if (!showUnanswered && !hasAnyAnswers) {
      return const SizedBox.shrink();
    }

    final matchScore = myAnswers != null ? calculateMatchScore(myAnswers, userAnswers) : null;

    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      margin: const EdgeInsets.symmetric(vertical: 8),
      child: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.favorite_outline, size: 20, color: Colors.indigo),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text(
                    'വിവാഹ മുൻഗണനകളും കാഴ്ചപ്പാടുകളും (Preferences)',
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 15,
                      color: Color(0xFF000080),
                    ),
                  ),
                ),
                if (matchScore != null) ...[
                  const SizedBox(width: 8),
                  buildMatchScoreBadge(matchScore),
                ],
              ],
            ),
            const Divider(height: 24),

            // 🌟 താരതമ്യ സ്കോർ ബാനർ (Match Score Banner)
            if (matchScore != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: matchScore >= 7 ? Colors.green.shade50 : Colors.indigo.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: matchScore >= 7 ? Colors.green.shade300 : Colors.indigo.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      matchScore >= 7 ? Icons.verified : Icons.handshake,
                      color: matchScore >= 7 ? Colors.green.shade800 : Colors.indigo.shade800,
                      size: 22,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'കാഴ്ചപ്പാട് പൊരുത്തം: 10-ൽ $matchScore മാർക്ക് (${matchScore * 10}%)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13.5,
                              color: matchScore >= 7 ? Colors.green.shade900 : Colors.indigo.shade900,
                            ),
                          ),
                          Text(
                            matchScore >= 7
                                ? 'വളരെ മികച്ച അനുയോജ്യതയും പരസ്പര ധാരണയും ഉള്ള പങ്കാളിത്തം.'
                                : 'രണ്ടുപേരുടെയും ജീവിത മുൻഗണനകൾ പരിശോധിച്ച സ്കോർ.',
                            style: TextStyle(
                              fontSize: 11,
                              color: matchScore >= 7 ? Colors.green.shade800 : Colors.indigo.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: preferenceQuestions.length,
              separatorBuilder: (context, index) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final questionKey = 'preference_${index + 1}';
                final altKey = 'question_${index + 1}';
                final rawAnswer = userAnswers[questionKey] ?? userAnswers[altKey];
                final String answer = (rawAnswer != null && rawAnswer.toString().trim().isNotEmpty)
                    ? rawAnswer.toString().trim()
                    : "വ്യക്തമാക്കിയിട്ടില്ല";

                final bool isAnswered = answer != "വ്യക്തമാക്കിയിട്ടില്ല";

                if (!showUnanswered && !isAnswered) {
                  return const SizedBox.shrink();
                }

                // എന്റെ ഉത്തരവുമായി പൊരുത്തമുണ്ടോ എന്ന് നോക്കുന്നു
                bool isSameAsMine = false;
                if (myAnswers != null && isAnswered) {
                  final myRaw = (myAnswers![questionKey] ?? myAnswers![altKey])?.toString().trim();
                  if (myRaw != null && myRaw.isNotEmpty && myRaw != 'വ്യക്തമാക്കിയിട്ടില്ല') {
                    isSameAsMine = myRaw.toLowerCase() == answer.toLowerCase();
                  }
                }

                return Container(
                  padding: const EdgeInsets.all(12.0),
                  decoration: BoxDecoration(
                    color: isSameAsMine
                        ? Colors.green.shade50.withValues(alpha: 0.45)
                        : (isAnswered ? Colors.indigo.shade50.withValues(alpha: 0.35) : Colors.grey.shade50),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSameAsMine
                          ? Colors.green.shade300
                          : (isAnswered ? Colors.indigo.shade100 : Colors.grey.shade200),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              preferenceQuestions[index],
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                                color: Colors.black87,
                                height: 1.3,
                              ),
                            ),
                          ),
                          if (isSameAsMine)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade100,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'ഒരേ കാഴ്ചപ്പാട്',
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green.shade900,
                                ),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            isAnswered ? Icons.check_circle_outline : Icons.help_outline,
                            size: 16,
                            color: isSameAsMine
                                ? Colors.green.shade700
                                : (isAnswered ? Colors.indigo.shade700 : Colors.grey.shade500),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              answer,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: isAnswered ? FontWeight.bold : FontWeight.normal,
                                color: isSameAsMine
                                    ? Colors.green.shade900
                                    : (isAnswered ? Colors.indigo.shade900 : Colors.grey.shade600),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Top-level helper function matching user request signature
Widget buildMatchScoreBadge(int score) => PreferencesSection.buildMatchScoreBadge(score);
