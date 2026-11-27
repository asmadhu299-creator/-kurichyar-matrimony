import 'package:flutter/material.dart';
import 'mixins/user_family_tree_state_mixin.dart';
import 'widgets/user_family_tree_submitted_view.dart';
import 'widgets/user_family_tree_otp_card.dart';
import 'widgets/user_family_tree_form_fields.dart';

class UserFamilyTreeRegistrationScreen extends StatefulWidget {
  final String userId;
  const UserFamilyTreeRegistrationScreen({super.key, required this.userId});

  @override
  State<UserFamilyTreeRegistrationScreen> createState() =>
      _UserFamilyTreeRegistrationScreenState();
}

class _UserFamilyTreeRegistrationScreenState
    extends State<UserFamilyTreeRegistrationScreen>
    with UserFamilyTreeStateMixin {
  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (hasSubmitted) {
      return UserFamilyTreeSubmittedView(userData: userData);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('ഫാമിലി ട്രീ രജിസ്ട്രേഷൻ'),
        backgroundColor: const Color(0xFF0F1E36),
        foregroundColor: Colors.white,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: ListView(
          children: [
            UserFamilyTreeOtpCard(
              isPhoneVerified: isPhoneVerified,
              phoneController: phoneController,
              otpController: otpController,
              isSendingOtp: isSendingOtp,
              isOtpSent: isOtpSent,
              isVerifyingOtp: isVerifyingOtp,
              onSendOtp: sendOtp,
              onVerifyOtp: verifyOtp,
            ),
            const SizedBox(height: 20),
            UserFamilyTreeFormFields(
              isPhoneVerified: isPhoneVerified,
              nameController: nameController,
              tharavaduController: tharavaduController,
              bandhuController: bandhuController,
              panthiController: panthiController,
              onSubmit: submitDataOnce,
            ),
          ],
        ),
      ),
    );
  }
}
