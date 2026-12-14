import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/config/admin_config.dart';
import 'package:kurichiyar_matrimony/core/services/rule_based_chatbot_service.dart';
import 'package:kurichiyar_matrimony/core/services/support_contact_service.dart';
import 'package:kurichiyar_matrimony/core/widgets/app_footer.dart';
import 'package:kurichiyar_matrimony/core/widgets/dynamic_footer_widget.dart';
import 'package:kurichiyar_matrimony/core/widgets/support_dialog.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_feature_toggle_panel.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_support_contact_tab.dart';

void main() {
  tearDown(() {
    SupportContactService.instance.resetForTesting();
  });

  group('SupportContactInfo & SupportContactService', () {
    test('uses required real default values', () {
      const info = SupportContactInfo.defaults;
      expect(info.phone, '+91 81290 57934');
      expect(info.email, 'Kurichar8@gmail.com');
      expect(info.websiteDisplay, 'kurichiyarmatrimony.app');
      expect(info.websiteUrl, 'https://kurichiyarmatrimony.app');
      expect(info.dialablePhone, '+918129057934');
      expect(info.whatsappDigits, '918129057934');
      expect(
        info.buildUrl('/profile/123'),
        'https://kurichiyarmatrimony.app/profile/123',
      );
      expect(AdminConfig.formattedAdminPhone, '+91 81290 57934');
      expect(AdminConfig.supportEmail, 'Kurichar8@gmail.com');
      expect(AdminConfig.websiteDomain, 'kurichiyarmatrimony.app');
    });

    test('filters legacy dummy contacts back to safe defaults', () {
      final parsed = SupportContactInfo.fromMap({
        'phone': '+91 8589 89 2221',
        'email': 'support@kurichiyarmatrimony.com',
        'website': 'https://pcmwayanad.com/',
      });
      expect(parsed.phone, '+91 81290 57934');
      expect(parsed.email, 'Kurichar8@gmail.com');
      expect(parsed.websiteDisplay, 'kurichiyarmatrimony.app');

      final parsedOldTypo = SupportContactInfo.fromMap({
        'phone': '+918589892221',
        'email': 'admin@kurichiyarmatrimony.in',
        'website': 'https://kurichiyamatrimony.app',
      });
      expect(parsedOldTypo.phone, '+91 81290 57934');
      expect(parsedOldTypo.email, 'Kurichar8@gmail.com');
      expect(parsedOldTypo.websiteDisplay, 'kurichiyarmatrimony.app');
    });

    test('normalizes valid custom admin values and builds URIs', () {
      final parsed = SupportContactInfo.fromMap({
        'phone': '+91 98470 11223',
        'email': 'mailto:helpdesk@kurichiyarmatrimony.app',
        'website': 'https://portal.kurichiyarmatrimony.app/',
      });
      expect(parsed.phone, '+91 98470 11223');
      expect(parsed.email, 'helpdesk@kurichiyarmatrimony.app');
      expect(parsed.websiteDisplay, 'portal.kurichiyarmatrimony.app');
      expect(parsed.websiteUrl, 'https://portal.kurichiyarmatrimony.app');
      expect(parsed.dialablePhone, '+919847011223');
      expect(parsed.whatsappDigits, '919847011223');
      expect(
        parsed.buildUrl('download/app.apk'),
        'https://portal.kurichiyarmatrimony.app/download/app.apk',
      );
    });
  });

  group('AdminSupportContactTab UI & Validation', () {
    testWidgets(
      'displays defaults, validates inputs, saves changes, and fits 320px width',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(body: AdminSupportContactTab()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Support & Contact Settings'), findsOneWidget);
        expect(find.text('+91 81290 57934'), findsWidgets);
        expect(find.text('Kurichar8@gmail.com'), findsWidgets);
        expect(find.text('kurichiyarmatrimony.app'), findsWidgets);

        final fields = find.byType(TextFormField);
        expect(fields, findsNWidgets(3));

        // Trigger validation error on invalid email
        await tester.enterText(fields.at(1), 'invalid-email');
        final saveBtn = find.textContaining('സേവ് ചെയ്യുക');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();
        expect(find.textContaining('സാധുവായ ഇമെയിൽ'), findsOneWidget);

        // Enter valid custom values and save
        await tester.enterText(fields.at(0), '+91 94470 22334');
        await tester.enterText(fields.at(1), 'care@kurichiyarmatrimony.app');
        await tester.enterText(fields.at(2), 'https://my.kurichiyarmatrimony.app/');
        await tester.ensureVisible(saveBtn);
        await tester.tap(saveBtn);
        await tester.pumpAndSettle();

        expect(SupportContactService.instance.phone, '+91 94470 22334');
        expect(SupportContactService.instance.email, 'care@kurichiyarmatrimony.app');
        expect(
          SupportContactService.instance.website,
          'my.kurichiyarmatrimony.app',
        );
        expect(find.text('+91 94470 22334'), findsWidgets);
        expect(find.text('care@kurichiyarmatrimony.app'), findsWidgets);
        expect(find.text('my.kurichiyarmatrimony.app'), findsWidgets);

        // Dismiss the save confirmation SnackBar so it does not obscure buttons
        ScaffoldMessenger.of(
          tester.element(find.byType(AdminSupportContactTab)),
        ).clearSnackBars();
        await tester.pumpAndSettle();

        // Restore defaults refills form fields cleanly
        final defaultsBtn = find.textContaining('Defaults');
        await tester.ensureVisible(defaultsBtn);
        await tester.tap(defaultsBtn);
        await tester.pumpAndSettle();
        expect(find.text('+91 81290 57934'), findsWidgets);

        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('AdminFeatureTogglePanel exposes Support & Contact tab', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(body: AdminFeatureTogglePanel()),
        ),
      );
      await tester.pumpAndSettle();

      final supportTab = find.text('സപ്പോർട്ട് വിവരങ്ങൾ');
      expect(supportTab, findsOneWidget);
      await tester.ensureVisible(supportTab);
      await tester.pumpAndSettle();
      await tester.tap(supportTab);
      await tester.pumpAndSettle();
      expect(find.text('Support & Contact Settings'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Dynamic Propagation Across App Widgets & Services', () {
    testWidgets(
      'showSupportDialog, AppFooter, and DynamicFooterWidget reflect live updates without overflow',
      (WidgetTester tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        SupportContactService.instance.setTestOverride(
          const SupportContactInfo(
            phone: '+91 94001 11222',
            email: 'adminhelp@kurichiyarmatrimony.app',
            website: 'help.kurichiyarmatrimony.app',
          ),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    Builder(
                      builder: (ctx) => ElevatedButton(
                        onPressed: () => showSupportDialog(ctx),
                        child: const Text('Open Support'),
                      ),
                    ),
                    const AppFooter(stream: Stream.empty()),
                    const DynamicFooterWidget(stream: Stream.empty()),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Footers immediately show overridden contact info
        expect(find.text('+91 94001 11222'), findsNWidgets(2));
        expect(find.text('adminhelp@kurichiyarmatrimony.app'), findsNWidgets(2));
        expect(find.text('help.kurichiyarmatrimony.app'), findsNWidgets(2));

        // Open support bottom sheet
        await tester.tap(find.text('Open Support'));
        await tester.pumpAndSettle();

        expect(find.text('ഫോൺ സഹായം'), findsOneWidget);
        expect(find.text('+91 94001 11222'), findsNWidgets(3));
        expect(find.text('adminhelp@kurichiyarmatrimony.app'), findsNWidgets(3));
        expect(find.text('help.kurichiyarmatrimony.app'), findsNWidgets(3));

        // Update override dynamically while sheet is open
        SupportContactService.instance.setTestOverride(
          const SupportContactInfo(
            phone: '+91 95555 66666',
            email: 'liveupdate@kurichiyarmatrimony.app',
            website: 'portal.kurichiyarmatrimony.app',
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('+91 95555 66666'), findsNWidgets(3));
        expect(find.text('liveupdate@kurichiyarmatrimony.app'), findsNWidgets(3));
        expect(find.text('portal.kurichiyarmatrimony.app'), findsNWidgets(3));
        expect(tester.takeException(), isNull);
      },
    );

    test('RuleBasedChatbotService uses dynamic SupportContactService values', () {
      SupportContactService.instance.setTestOverride(
        const SupportContactInfo(
          phone: '+91 97777 88888',
          email: 'desk@kurichiyarmatrimony.app',
          website: 'connect.kurichiyarmatrimony.app',
        ),
      );

      final replyEn = RuleBasedChatbotService.instance.getResponse(
        'Talk to live admin',
        language: 'en',
      );
      expect(replyEn, contains('+91 97777 88888'));
      expect(replyEn, contains('desk@kurichiyarmatrimony.app'));
      expect(replyEn, contains('connect.kurichiyarmatrimony.app'));

      final replyMl = RuleBasedChatbotService.instance.getResponse(
        'അപ്രൂവൽ വിവരങ്ങൾ',
        language: 'ml',
      );
      expect(replyMl, contains('+91 97777 88888'));
    });
  });
}
