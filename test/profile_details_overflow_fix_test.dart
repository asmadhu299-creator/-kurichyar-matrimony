import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/providers/unlocked_contacts_provider.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/profile_detail/widgets/profile_info_grid_widget.dart';
import 'package:kurichiyar_matrimony/features/profile_detail/widgets/profile_preferences_widget.dart';
import 'package:kurichiyar_matrimony/widgets/profile/locked_phone_number_widget.dart';
import 'package:kurichiyar_matrimony/widgets/profile/profile_details_sections_widget.dart';

void main() {
  final testProfile = UserProfile.fromMap({
    'id': 'test_user_long_texts',
    'email': 'user@kurichiyar.com',
    'name': 'രാഘവൻ പലോടൻ നീണ്ട പേരുള്ള വ്യക്തി',
    'age': 29,
    'gender': 'male',
    'marital_status': 'first',
    'father_name': 'ശങ്കരൻ പലോടൻ മൂപ്പൻ കുടുംബ പ്രതിനിധി',
    'is_father_deceased': true,
    'mother_name': 'ലക്ഷ്മി നെല്ലിയമ്പം വലിയ തറവാട് മാതാവ്',
    'is_mother_deceased': true,
    'father_clan_id': 10,
    'father_tharavadu': 'പലോടൻ',
    'mother_clan_id': 23,
    'mother_tharavadu': 'പുച്ചേരി ചായമിൽ',
    'career_sector': 'Information Technology & Software Services',
    'job': 'Lead Senior Flutter Architect & Mobile Engineering Specialist',
    'is_job_verified': true,
    'annual_income': '18,00,000 to 24,00,000 INR Per Annum',
    // Marriage Preferences
    'first_marriage_open_to_remarriage': 'പുനർവിവാഹ ആലോചനകൾ സ്വീകരിക്കാൻ പൂർണ്ണ സമ്മതമാണ് (Open to Remarriage)',
    'first_marriage_adopt_children': 'കുട്ടികളെ ദത്തെടുക്കുന്നതിൽ എതിർപ്പില്ല (Open to Adopt Children)',
    'first_marriage_max_children': 'രണ്ട് കുട്ടികൾ വരെ സ്വീകരിക്കാം (Up to 2 Children)',
    // Post-Marriage Arrangements
    'groom_stay_wife_house': 'ഭാര്യയുടെ തറവാട്ടിലോ ജോലിസ്ഥലത്തോ മാറാൻ താല്പര്യമുണ്ട് (Willing to relocate)',
    'bride_husband_stay_home': 'ഭർത്താവിന്റെ വീട്ടിലോ സ്വന്തം വീട്ടിലോ അനുയോജ്യമായ തീരുമാനം',
    'residence_preference': 'കൂട്ടുകുടുംബമായോ അണുകുടുംബമായോ ഒരുമിച്ച് ജീവിക്കാൻ തയ്യാർ',
    'parent_care_preference': 'മാതാപിതാക്കളെ പൂർണ്ണ സ്നേഹത്തോടെയും ഉത്തരവാദിത്തത്തോടെയും സംരക്ഷിക്കും',
    'timeline': 'ആറു മാസത്തിനുള്ളിൽ വിവാഹം നടത്താൻ ആഗ്രഹിക്കുന്നു (Within 6 months)',
    // Partner Preferences
    'pref_age_min': 22,
    'pref_age_max': 28,
    'pref_education': 'Professional Degree / Masters in Science or Engineering',
    'pref_career': 'Government or Reputed Private Sector Employee',
    'pref_district': 'Wayanad, Kozhikode, Kannur, Malappuram',
    'pref_income': '5,00,000+ Annual Income Preferred',
    'pref_habits': 'Non-smoker, Non-alcoholic strictly preferred',
    'pref_relocate_to_bride_home': true,
    // Phone
    'public_display_number': '+91 9876543210',
    'guardian_phone': '+91 9876543211',
  });

  setUp(() {
    MockData().updateCurrentUser(testProfile);
  });

  Widget wrapWithScaffold(Widget child, {double width = 320}) {
    return ChangeNotifierProvider<UnlockedContactsProvider>(
      create: (_) => UnlockedContactsProvider(),
      child: MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: SizedBox(
              width: width,
              child: child,
            ),
          ),
        ),
      ),
    );
  }

  testWidgets('ProfileInfoGridWidget renders Marriage Preferences & Post-Marriage Arrangements without overflow on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      wrapWithScaffold(
        ProfileInfoGridWidget(
          profile: testProfile,
          isGuest: false,
          isLocked: false,
          isPhoneRevealed: true,
          onUpgrade: () {},
          onRevealPhone: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Verify key sections are present
    expect(find.text('Marriage Preferences (വിവാഹ മുൻഗണനകൾ)'), findsOneWidget);
    expect(find.text('Post-Marriage Arrangements (വിവാഹശേഷമുള്ള ക്രമീകരണങ്ങൾ)'), findsOneWidget);
    expect(find.text('Partner Preferences (പങ്കാളിയെക്കുറിച്ചുള്ള പ്രതീക്ഷകൾ)'), findsOneWidget);
    expect(find.text('Personal Details (വ്യക്തിഗത വിവരങ്ങൾ)'), findsOneWidget);
    expect(find.text('Education & Career (വിദ്യാഭ്യാസം & തൊഴിൽ)'), findsOneWidget);
  });

  testWidgets('ProfileDetailsSectionsWidget renders without overflow on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      wrapWithScaffold(
        ProfileDetailsSectionsWidget(me: testProfile),
      ),
    );
    await tester.pumpAndSettle();

    // Verify key section headers and labels rendered
    expect(find.text('Personal & Physical Details'), findsOneWidget);
    expect(find.text('Marriage Preferences'), findsOneWidget);
    expect(find.text('Post-Marriage Arrangements'), findsOneWidget);
    expect(find.text('Stay at Wife\'s House?'), findsOneWidget);
  });

  testWidgets('ProfilePreferencesWidget renders without overflow on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      wrapWithScaffold(
        ProfilePreferencesWidget(profile: testProfile),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('പ്രതീക്ഷകളും താല്പര്യങ്ങളും'), findsOneWidget);
  });

  testWidgets('LockedPhoneNumberWidget renders with long Malayalam label without overflow on 320px width', (tester) async {
    tester.view.physicalSize = const Size(320, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    await tester.pumpWidget(
      wrapWithScaffold(
        const LockedPhoneNumberWidget(
          targetUserId: 'other_user_456',
          phoneNumber: '9876543210',
          isAlreadyUnlocked: false,
          label: 'Guardian Phone (രക്ഷാധികാരിയുടെ ഫോൺ നമ്പർ വിവരങ്ങൾ)',
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Guardian Phone (രക്ഷാധികാരിയുടെ ഫോൺ നമ്പർ വിവരങ്ങൾ)'), findsOneWidget);
    expect(find.text('LOCKED (₹49)'), findsOneWidget);
  });
}
