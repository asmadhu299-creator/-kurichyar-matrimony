import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/features/admin/public_hub_memberships_page.dart';
import 'package:kurichiyar_matrimony/features/admin/services/public_hub_membership_service.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/admin_feature_toggle_panel.dart';
import 'package:kurichiyar_matrimony/features/admin/widgets/public_hub_membership_card.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/paywall_payment_helper.dart';

void main() {
  test('PaywallPaymentHelper builds ₹29 membership payload with normalized email', () {
    final payload = PaywallPaymentHelper.buildMembershipPayload(
      userId: 'usr_123',
      orderId: 'KM_LIFETIME_1001',
      name: '  Arjun Menon  ',
      phone: ' 9876543210 ',
      normalizedEmail: '  Arjun.Menon@Example.COM  ',
      paymentStatus: 'PAID',
    );

    expect(payload['full_name'], 'Arjun Menon');
    expect(payload['phone_number'], '9876543210');
    expect(payload['amount'], 29);
    expect(payload['payment_status'], 'PAID');
    expect(payload['email'], 'arjun.menon@example.com');
    expect(payload['is_lifetime_paid'], isTrue);
    expect(payload['membership_type'], 'public_hub_lifetime');
  });

  test('PublicHubMembershipEntry parses Firestore map fields cleanly', () {
    final entry = PublicHubMembershipEntry.fromMap({
      'full_name': 'Sreelakshmi K',
      'phone_number': '9447001122',
      'email': ' Sree.K@Gmail.com ',
      'amount': 29,
      'payment_status': 'PAID',
      'order_id': 'KM_LIFETIME_2002',
      'paid_at': '2026-11-28T18:30:00.000Z',
    }, 'KM_LIFETIME_2002');

    expect(entry.fullName, 'Sreelakshmi K');
    expect(entry.phoneNumber, '9447001122');
    expect(entry.email, 'sree.k@gmail.com');
    expect(entry.amount, 29.0);
    expect(entry.isPaid, isTrue);
    expect(entry.createdAt, isNotNull);
  });

  testWidgets('PublicHubMembershipCard and AdminFeatureTogglePanel render ₹29 membership tab', (tester) async {
    final entry = PublicHubMembershipEntry(
      id: 'KM_LIFETIME_3003',
      fullName: 'Madhusudhan P',
      phoneNumber: '9895012345',
      email: 'madhu@example.com',
      amount: 29,
      paymentStatus: 'PAID',
      orderId: 'KM_LIFETIME_3003',
      createdAt: DateTime(2026, 11, 28, 10, 30),
    );

    await tester.pumpWidget(MaterialApp(home: Scaffold(body: PublicHubMembershipCard(entry: entry))));
    expect(find.text('Madhusudhan P'), findsOneWidget);
    expect(find.text('മൊബൈൽ: 9895012345'), findsOneWidget);
    expect(find.text('₹29'), findsOneWidget);
    expect(find.text('PAID'), findsOneWidget);

    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: AdminFeatureTogglePanel())));
    expect(find.text('₹29 മെമ്പർഷിപ്പ്'), findsOneWidget);
    await tester.tap(find.text('₹29 മെമ്പർഷിപ്പ്'));
    await tester.pumpAndSettle();
    expect(find.byType(PublicHubMembershipsPage), findsOneWidget);
    expect(find.text('₹29 ഷീറ്റ്'), findsOneWidget);
  });
}
