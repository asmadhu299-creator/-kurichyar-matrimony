import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import 'package:kurichiyar_matrimony/core/utils/email_helper.dart';

void main() {
  group('isSyntheticEmail & getSafeEmail tests', () {
    test('correctly identifies phone-prefixed auth domain as synthetic', () {
      expect(isSyntheticEmail('8606415175@auth.kurichiyar.com'), isTrue);
      expect(isSyntheticEmail('+918606415175@auth.kurichiyar.com'), isTrue);
      expect(isSyntheticEmail('9876543210@auth.kurichiyar.com'), isTrue);
    });

    test('correctly identifies placeholder matrimony/kurichiyar domain as synthetic', () {
      expect(isSyntheticEmail('8606415175@kurichiyar.com'), isTrue);
      expect(isSyntheticEmail('user@kurichiyar.com'), isTrue);
      expect(isSyntheticEmail('usr_12345@kurichiyarmatrimony.in'), isTrue);
    });

    test('preserves official administrative emails', () {
      expect(isSyntheticEmail('admin@kurichiyar.com'), isFalse);
      expect(isSyntheticEmail('support@kurichiyar.com'), isFalse);
    });

    test('correctly identifies real independent user emails as non-synthetic', () {
      expect(isSyntheticEmail('raghavan.palodan@gmail.com'), isFalse);
      expect(isSyntheticEmail('user@yahoo.co.in'), isFalse);
      expect(isSyntheticEmail('doctor.anitha@outlook.com'), isFalse);
      expect(isSyntheticEmail(''), isFalse);
      expect(isSyntheticEmail(null), isFalse);
    });

    test('getSafeEmail returns empty string for synthetic emails and keeps real emails', () {
      expect(getSafeEmail('8606415175@auth.kurichiyar.com'), equals(''));
      expect(getSafeEmail('+918606415175@auth.kurichiyar.com'), equals(''));
      expect(getSafeEmail('raghavan.palodan@gmail.com'), equals('raghavan.palodan@gmail.com'));
      expect(getSafeEmail(null), equals(''));
      expect(getSafeEmail(''), equals(''));
    });
  });

  group('UserProfile serialization with email field', () {
    test('sanitizes synthetic email during UserProfile.fromMap deserialization', () {
      final profileWithSyntheticEmail = UserProfile.fromMap({
        'id': 'usr_test_1',
        'name': 'രാഘവൻ',
        'phone': '8606415175',
        'email': '8606415175@auth.kurichiyar.com',
        'age': 28,
        'gender': 'Male',
        'marital_status': 'first',
      });

      // Synthetic email must NOT be exposed as profile.email
      expect(profileWithSyntheticEmail.email, equals(''));
    });

    test('retains real independent user email during UserProfile.fromMap', () {
      final profileWithRealEmail = UserProfile.fromMap({
        'id': 'usr_test_2',
        'name': 'ശങ്കരൻ',
        'phone': '9876543210',
        'email': 'shankaran@gmail.com',
        'age': 30,
        'gender': 'Male',
        'marital_status': 'first',
      });

      expect(profileWithRealEmail.email, equals('shankaran@gmail.com'));
    });

    test('handles empty or missing email gracefully', () {
      final profileWithoutEmail = UserProfile.fromMap({
        'id': 'usr_test_3',
        'name': 'ലക്ഷ്മി',
        'phone': '9123456789',
        'age': 25,
        'gender': 'Female',
        'marital_status': 'first',
      });

      expect(profileWithoutEmail.email, equals(''));
    });
  });

  group('Email form field validation and optionality', () {
    testWidgets('allows user to keep email field blank without error', (tester) async {
      final formKey = GlobalKey<FormState>();
      final emailController = TextEditingController();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Form(
              key: formKey,
              child: TextFormField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email Address (Optional)'),
                validator: (v) {
                  final trimmed = v?.trim() ?? '';
                  if (trimmed.isEmpty) return null; // Blank is allowed
                  if (isSyntheticEmail(trimmed)) return null;
                  if (!RegExp(r"^[a-zA-Z0-9.a-zA-Z0-9.!#$%&'*+-/=?^_`{|}~]+@[a-zA-Z0-9]+\.[a-zA-Z]+").hasMatch(trimmed)) {
                    return 'Enter a valid email address';
                  }
                  return null;
                },
              ),
            ),
          ),
        ),
      );

      // Verify form validates successfully when blank
      expect(formKey.currentState!.validate(), isTrue);

      // Enter a valid real email
      emailController.text = 'myrealemail@gmail.com';
      await tester.pump();
      expect(formKey.currentState!.validate(), isTrue);

      // Enter an invalid email
      emailController.text = 'invalid_email_format';
      await tester.pump();
      expect(formKey.currentState!.validate(), isFalse);
    });
  });
}
