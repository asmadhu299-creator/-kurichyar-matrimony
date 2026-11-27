import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/widgets/profile/preferences_section.dart';

void main() {
  test('PreferencesSection.calculateMatchScore calculates correctly out of 10', () {
    final myAnswers = {
      'preference_1': 'അതെ',
      'preference_2': 'തയ്യാറാണ്',
      'preference_3': 'തീർച്ചയായും',
      'preference_4': 'വ്യക്തമാക്കിയിട്ടില്ല',
      'preference_5': 'അല്ല',
    };

    final profileAnswers = {
      'preference_1': 'അതെ',
      'preference_2': 'തയ്യാറല്ല',
      'preference_3': 'തീർച്ചയായും',
      'preference_4': 'വ്യക്തമാക്കിയിട്ടില്ല',
      'preference_5': 'അല്ല',
    };

    // Matched: 1, 3, 5 -> 3 points
    final score = PreferencesSection.calculateMatchScore(myAnswers, profileAnswers);
    expect(score, equals(3));
  });

  testWidgets('PreferencesSection renders questions and user answers correctly', (tester) async {
    final mockAnswers = {
      'preference_1': 'അതെ, താല്പര്യമുണ്ട്',
      'preference_2': 'തയ്യാറാണ്',
      'preference_3': 'തീർച്ചയായും',
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PreferencesSection(userAnswers: mockAnswers),
          ),
        ),
      ),
    );

    // Verify section header
    expect(find.textContaining('വിവാഹ മുൻഗണനകളും കാഴ്ചപ്പാടുകളും'), findsOneWidget);

    // Verify first question and its custom answer
    expect(
      find.text('1. വിവാഹശേഷം ഭർത്താവിന്റെ മാതാപിതാക്കളോടൊപ്പം കൂട്ടുകുടുംബമായി താമസിക്കാൻ താല്പര്യമുണ്ടോ?'),
      findsOneWidget,
    );
    expect(find.text('അതെ, താല്പര്യമുണ്ട്'), findsOneWidget);

    // Verify unanswered question displays default text
    expect(
      find.text('4. വിവാഹത്തിന് മുൻപ് പരസ്പരം മനസ്സിലാക്കാൻ നേരിട്ട് സംസാരിക്കാൻ ആഗ്രഹിക്കുന്നുണ്ടോ?'),
      findsOneWidget,
    );
    expect(find.text('വ്യക്തമാക്കിയിട്ടില്ല'), findsWidgets);
  });

  testWidgets('PreferencesSection renders match score banner and matched tag when myAnswers is provided', (tester) async {
    final myAnswers = {
      'preference_1': 'അതെ',
      'preference_2': 'അതെ',
    };

    final candidateAnswers = {
      'preference_1': 'അതെ',
      'preference_2': 'അല്ല',
    };

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PreferencesSection(
              userAnswers: candidateAnswers,
              myAnswers: myAnswers,
            ),
          ),
        ),
      ),
    );

    // Verify match banner displays 1 out of 10 (10%)
    expect(find.textContaining('കാഴ്ചപ്പാട് പൊരുത്തം: 10-ൽ 1 മാർക്ക് (10%)'), findsOneWidget);

    // Verify 'ഒരേ കാഴ്ചപ്പാട്' tag is shown for matched question 1
    expect(find.text('ഒരേ കാഴ്ചപ്പാട്'), findsOneWidget);
  });

  testWidgets('buildMatchScoreBadge renders percentage and score correctly', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: buildMatchScoreBadge(8),
        ),
      ),
    );

    expect(find.text('പൊരുത്തം: 8/10 (80%)'), findsOneWidget);
    expect(find.byIcon(Icons.verified), findsOneWidget);
  });
}
