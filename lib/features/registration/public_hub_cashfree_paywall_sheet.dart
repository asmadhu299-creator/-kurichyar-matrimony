import 'package:flutter/material.dart';
import '../../core/services/cashfree_payment_helper.dart';
import '../../core/utils/app_toast.dart';
import '../../core/utils/haptic_helper.dart';
import 'widgets/paywall_form_content.dart';
import 'widgets/paywall_payment_helper.dart';

class PublicHubCashfreePaywallSheet extends StatefulWidget {
  final VoidCallback? onPaymentSuccess;
  const PublicHubCashfreePaywallSheet({super.key, this.onPaymentSuccess});

  static Future<void> show(BuildContext context, {VoidCallback? onPaymentSuccess}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => PublicHubCashfreePaywallSheet(onPaymentSuccess: onPaymentSuccess),
    );
  }

  @override
  State<PublicHubCashfreePaywallSheet> createState() => _PublicHubCashfreePaywallSheetState();
}

class _PublicHubCashfreePaywallSheetState extends State<PublicHubCashfreePaywallSheet> {
  bool _isProcessing = false;
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _startPayment() async {
    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();
    if (name.isEmpty || phone.length < 10) {
      AppToast.showError(context, 'പേരും സാധുവായ മൊബൈൽ നമ്പറും നൽകുക.');
      return;
    }
    setState(() => _isProcessing = true);
    HapticHelper.mediumImpact();
    await PaywallPaymentHelper.processPayment(
      context: context,
      name: name,
      phone: phone,
      onSuccess: () {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        Navigator.pop(context);
        Navigator.pushNamed(context, '/register');
        widget.onPaymentSuccess?.call();
      },
      onFailure: (err) {
        if (!mounted) return;
        setState(() => _isProcessing = false);
        AppToast.showError(
          context,
          CashfreePaymentHelper.toMalayalamErrorMessage(err),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.only(
        top: 24, left: 24, right: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: PaywallFormContent(
        nameController: _nameController,
        phoneController: _phoneController,
        isProcessing: _isProcessing,
        onSubmit: _startPayment,
      ),
    );
  }
}
