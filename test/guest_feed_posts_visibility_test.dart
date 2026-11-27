import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/features/auth_splash/guest_page.dart';
import 'package:kurichiyar_matrimony/features/tharavadu_status/ui/screens/guest_status_page.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Guest Page & Public View Feed Posts & Photos Visibility Tests', () {
    testWidgets('GuestStatusPage renders status feed and handles like interactions without login', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: GuestStatusPage(),
        ),
      );

      await tester.pump();

      // Verify the AppBar title
      expect(find.text('ഗസ്റ്റ് പേജ് സ്റ്റാറ്റസുകൾ'), findsOneWidget);

      // Verify sample/fallback post content is rendered
      expect(find.text('ഈ വർഷത്തെ തറവാട് ഉത്സവം ഭക്തിസാന്ദ്രമായി നടന്നു.'), findsOneWidget);
      expect(find.text('സുരേഷ് കുമാർ'), findsOneWidget);
      expect(find.text('തെക്കേടത്ത് തറവാട്'), findsOneWidget);

      // Verify floating status action button exists
      expect(find.text('സ്റ്റാറ്റസ് വെക്കുക'), findsOneWidget);

      // Verify like button can be pressed by guest without error
      final likeBtnFinder = find.byIcon(Icons.favorite_border).first;
      expect(likeBtnFinder, findsOneWidget);
      await tester.tap(likeBtnFinder);
      await tester.pump();

      // Like should increment and heart turns filled
      expect(find.byIcon(Icons.favorite), findsWidgets);
    });

    testWidgets('GuestPublicHubFeedTab displays Member Posts & Photos stream section', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: GuestPublicHubFeedTab(),
          ),
        ),
      );

      await tester.pump();

      // Verify the Member Posts & Photos stream header is displayed
      expect(find.text('അംഗങ്ങൾ പങ്കുവെച്ച ചിത്രങ്ങൾ & പോസ്റ്റുകൾ'), findsOneWidget);
      expect(find.text('Latest Member Posts & Photos'), findsOneWidget);
      expect(find.text('എല്ലാം (View All)'), findsOneWidget);

      // Verify Status Updates filter chip exists
      expect(find.text('Status Updates (സ്റ്റാറ്റസുകൾ)'), findsOneWidget);
    });
  });
}
