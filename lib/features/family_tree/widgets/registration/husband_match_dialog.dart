import 'package:flutter/material.dart';
import 'husband_match_header.dart';
import 'husband_match_phone_form.dart';
import 'husband_match_actions.dart';

/// Modal dialog for auto-matching and linking a wife to her husband's family tree
class HusbandMatchDialog extends StatefulWidget {
  final String husbandDocId;
  final Map<String, dynamic> husbandData;
  final String husbandName;
  final String husbandTharavadu;
  final String initialWifePhone;
  final VoidCallback onSkip;
  final Future<void> Function(String wifePhone) onConfirmLink;

  const HusbandMatchDialog({
    super.key,
    required this.husbandDocId,
    required this.husbandData,
    required this.husbandName,
    required this.husbandTharavadu,
    required this.initialWifePhone,
    required this.onSkip,
    required this.onConfirmLink,
  });

  static Future<void> show({
    required BuildContext context,
    required String husbandDocId,
    required Map<String, dynamic> husbandData,
    required String husbandName,
    required String husbandTharavadu,
    required String initialWifePhone,
    required VoidCallback onSkip,
    required Future<void> Function(String wifePhone) onConfirmLink,
  }) {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => HusbandMatchDialog(
        husbandDocId: husbandDocId,
        husbandData: husbandData,
        husbandName: husbandName,
        husbandTharavadu: husbandTharavadu,
        initialWifePhone: initialWifePhone,
        onSkip: onSkip,
        onConfirmLink: onConfirmLink,
      ),
    );
  }

  @override
  State<HusbandMatchDialog> createState() => _HusbandMatchDialogState();
}

class _HusbandMatchDialogState extends State<HusbandMatchDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _phoneController;
  bool _isLinking = false;

  @override
  void initState() {
    super.initState();
    _phoneController = TextEditingController(text: widget.initialWifePhone);
  }

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleConfirm() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isLinking = true);
    try {
      await widget.onConfirmLink(_phoneController.text.trim());
    } finally {
      if (mounted) {
        setState(() => _isLinking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 10),
      title: const HusbandMatchHeader(),
      content: HusbandMatchPhoneForm(
        formKey: _formKey,
        husbandName: widget.husbandName,
        husbandTharavadu: widget.husbandTharavadu,
        phoneController: _phoneController,
      ),
      actions: [
        HusbandMatchActions(
          isLinking: _isLinking,
          onSkip: widget.onSkip,
          onConfirm: _handleConfirm,
        ),
      ],
    );
  }
}
