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
        const Text('കുറിച്ച്യർ പബ്ലിക് ഹബ്ബ് - 1 വർഷത്തെ പാസ്സ്', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              '₹349',
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey.shade500,
                decoration: TextDecoration.lineThrough,
                decorationColor: Colors.redAccent,
                decorationThickness: 2,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade100,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.green.shade600),
              ),
              child: const Text(
                'ഓഫർ പ്രകാരം ഇപ്പോൾ ₹99 / 1 വർഷം',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF15803D),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text('365 ദിവസത്തേക്ക് പരസ്യരഹിത ഗെസ്റ്റ് പേജും അൺലിമിറ്റഡ് പൊരുത്ത പരിശോധനയും.', textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: Colors.grey)),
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
          label: Text(isProcessing ? 'പ്രോസസ്സ് ചെയ്യുന്നു...' : 'Cashfree വഴി ഓഫർ വില ₹99 നൽകുക'),
          style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF000080), foregroundColor: Colors.white, padding: const EdgeInsets.symmetric(vertical: 14)),
        ),
      ],
    );
  }
}
