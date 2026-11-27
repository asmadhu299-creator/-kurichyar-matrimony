import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/mock_data.dart';
import 'package:kurichiyar_matrimony/features/chat/chat_tab.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/widgets/tharavad_horizontal_circles.dart';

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

    testWidgets('TharavadHorizontalCircles renders story row with Home Icon and Send Message Button', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TharavadHorizontalCircles(currentUser: mockUser),
          ),
        ),
      );

      await tester.pump();

      // Verify story circle and 'മെസ്സേജ് അയക്കുക' button are present
      expect(find.widgetWithText(ElevatedButton, 'മെസ്സേജ് അയക്കുക'), findsOneWidget);
      expect(find.byIcon(Icons.home), findsOneWidget);
      expect(find.text('എന്റെ തറവാട്'), findsOneWidget);
    });
  });
}
