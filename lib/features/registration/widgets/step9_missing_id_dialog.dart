import 'package:flutter/material.dart';

/// Action choices shown when final submit needs a PAN / ID card upload.
enum MissingIdAction {
  camera,
  gallery,
  goToStep7,
}

/// Safe modal prompting for PAN / ID capture right from Submit without losing draft/step.
class Step9MissingIdDialog extends StatelessWidget {
  const Step9MissingIdDialog({super.key});

  static Future<MissingIdAction?> show(BuildContext context) {
    return showModalBottomSheet<MissingIdAction>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const Step9MissingIdDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 18,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Icon(Icons.credit_card_rounded, size: 42, color: Color(0xFF0A1128)),
            const SizedBox(height: 10),
            const Text(
              'തിരിച്ചറിയൽ രേഖ (PAN / Aadhaar) ആവശ്യമാണ്',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'അപേക്ഷ സമർപ്പിക്കുന്നതിന് മുൻപ് വ്യക്തമായ PAN കാർഡ് അല്ലെങ്കിൽ അംഗീകൃത തിരിച്ചറിയൽ രേഖ അപ്‌ലോഡ് ചെയ്യുക. നിങ്ങളുടെ ഡ്രാഫ്റ്റും ഘട്ടവും നഷ്ടമാകില്ല.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
            ),
            const SizedBox(height: 18),
            ElevatedButton.icon(
              onPressed: () => Navigator.of(context).pop(MissingIdAction.camera),
              icon: const Icon(Icons.camera_alt_rounded, size: 18),
              label: const Text('ക്യാമറ വഴി PAN / ID എടുക്കുക'),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0A1128),
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => Navigator.of(context).pop(MissingIdAction.gallery),
              icon: const Icon(Icons.photo_library_rounded, size: 18),
              label: const Text('ഗാലറിയിൽ നിന്ന് തിരഞ്ഞെടുക്കുക'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFF0A1128),
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.of(context).pop(MissingIdAction.goToStep7),
              child: const Text('ഘട്ടം 7 (ID പരിശോധന) തുറക്കുക'),
            ),
          ],
        ),
      ),
    );
  }
}
