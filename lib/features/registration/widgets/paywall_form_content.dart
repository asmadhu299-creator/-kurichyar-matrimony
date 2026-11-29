import 'package:flutter/material.dart';

/// Form body inside PublicHubCashfreePaywallSheet.
class PaywallFormContent extends StatelessWidget {
  final TextEditingController nameController;
  final TextEditingController phoneController;
  final bool isProcessing;
  final VoidCallback onSubmit;

  const PaywallFormContent({
    super.key,
    required this.nameController,
    required this.phoneController,
    required this.isProcessing,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 50,
            height: 5,
            decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 18),
        const CircleAvatar(
          radius: 34,
          backgroundColor: Color(0xFFF1F5F9),
          child: Icon(Icons.workspace_premium_rounded, size: 38, color: Color(0xFF000080)),
        ),
        const SizedBox(height: 12),
        const Text('കുറിച്ച്യർ പബ്ലിക് ഹബ് ലൈഫ്ടൈം മെമ്പർഷിപ്പ്', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('₹29 നൽകി തുടരൂ (Cashfree UPI / GPay / Card).', textAlign: TextAlign.center, style: TextStyle(fontSize: 13, color: Colors.grey)),
        const SizedBox(height: 18),
        TextField(controller: nameController, decoration: const InputDecoration(labelText: 'പേര് (Full Name)', prefixIcon: Icon(Icons.person_outline), border: OutlineInputBorder())),
        const SizedBox(height: 12),
        TextField(controller: phoneController, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'മൊബൈൽ നമ്പർ', prefixIcon: Icon(Icons.phone_android), border: OutlineInputBorder())),
        const SizedBox(height: 18),
        ElevatedButton.icon(
          onPressed: isProcessing ? null : onSubmit,
          icon: isProcessing
              ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
              : const Icon(Icons.payment_rounded),
          label: Text(isProcessing ? 'പ്രോസസ്സ് ചെയ്യുന്നു...' : 'Cashfree വഴി ₹29 നൽകുക (Pay ₹29)'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
      ],
    );
  }
}
