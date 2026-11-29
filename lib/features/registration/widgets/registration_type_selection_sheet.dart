import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'registration_type_selection_body.dart';

/// Modal bottom sheet wrapper for selecting registration type
class RegistrationTypeSelectionSheet extends StatelessWidget {
  final User? authenticatedUser;
  final String? initialEmail;
  final String? initialName;
  final String? initialPhone;
  final bool isMandatory;
  final String? alertMessage;

  const RegistrationTypeSelectionSheet({
    super.key,
    this.authenticatedUser,
    this.initialEmail,
    this.initialName,
    this.initialPhone,
    this.isMandatory = false,
    this.alertMessage,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.90,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black26,
            blurRadius: 20,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: RegistrationTypeSelectionBody(
                  authenticatedUser: authenticatedUser,
                  initialEmail: initialEmail,
                  initialName: initialName,
                  initialPhone: initialPhone,
                  isMandatory: isMandatory,
                  alertMessage: alertMessage,
                  onCloseRequested: isMandatory ? null : () => Navigator.pop(context),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

