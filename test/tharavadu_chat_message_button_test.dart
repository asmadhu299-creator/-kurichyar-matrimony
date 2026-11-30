import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/chat/chat_tab.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/widgets/global_feed_header.dart';
import 'package:kurichiyar_matrimony/widgets/tharavadu/tharavadu_chat_feed.dart';

void main() {
  late UserProfile mockUser;

  setUp(() {
    SharedPreferences.setMockInitialValues({});

    mockUser = UserProfile(
      id: 'test_user_001',
      email: 'test@kurichiyar.com',
      name: 'വിഷ്ണു നാരായണൻ',
      photoUrl: 'https://example.com/avatar.jpg',
      gender: Gender.male,
      maritalStatus: MaritalStatus.first,
      fatherClanId: 1,
      motherClanId: 23, // puchiyeri
      motherTharavadu: 'പുച്ചിയേരി',
      isOutOfCaste: false,
      age: 27,
      isPremium: true,
    );
    MockData().setCurrentUser(mockUser);
  });

  group('Tharavadu Chat Card & Story Section Message Button Tests', () {
    testWidgets('ChatTab renders Premium Secure Inbox without Tharavadu Chat banner', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ChatTab(),
          ),
        ),
      );

      await tester.pump();

      // Verify Premium Secure Inbox header
      expect(find.text('Premium Secure Inbox'), findsOneWidget);

      // Verify the Tharavadu Chat banner has been removed as requested
      expect(find.textContaining('നിങ്ങളുടെ തറവാട് ചാറ്റ്'), findsNothing);
      expect(find.text('ലൈവ് കൂട്ടായ്മ'), findsNothing);
    });

    testWidgets('ChatTab renders without overflow on narrow 320px screen', (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ChatTab(),
          ),
        ),
      );

      await tester.pump();

      expect(tester.takeException(), isNull);
      expect(find.text('Premium Secure Inbox'), findsOneWidget);
    });

    testWidgets('GlobalFeedHeader renders + സ്റ്റാറ്റസ് button and no Send Message Button', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GlobalFeedHeader(),
          ),
        ),
      );

      await tester.pump();

      // Verify 'മെസ്സേജ് അയക്കുക' button is completely removed
      expect(find.text('മെസ്സേജ് അയക്കുക'), findsNothing);
      expect(find.widgetWithText(ElevatedButton, 'മെസ്സേജ് അയക്കുക'), findsNothing);

      // Verify + സ്റ്റാറ്റസ് button is present on the feed header
      expect(find.text('+ സ്റ്റാറ്റസ്'), findsOneWidget);
    });

    testWidgets('TharavaduChatFeed renders read-only banner when viewing other Tharavad group', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final otherClan = Clan(
        id: 99,
        name: 'കരിമ്പൻ',
        nameMl: 'കരിമ്പൻ',
        nameEn: 'Karimban',
        type: 'pandi',
        clanGroup: 'പന്തി',
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TharavaduChatFeed(
              clan: otherClan,
              currentUser: mockUser,
              onClanImageUpdate: (_) {},
            ),
          ),
        ),
      );

      await tester.pump();

      // Verify read-only banner is displayed for non-own Tharavad
      expect(find.textContaining('സ്വന്തം തറവാട്ടിൽ മാത്രമേ മെസ്സേജ് അയക്കാൻ സാധിക്കൂ'), findsOneWidget);
    });
  });
}
