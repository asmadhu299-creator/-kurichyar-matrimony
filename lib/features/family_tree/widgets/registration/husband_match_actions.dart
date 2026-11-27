import 'package:flutter/material.dart';

/// Action buttons for HusbandMatchDialog (Skip and Confirm Link)
class HusbandMatchActions extends StatelessWidget {
  final bool isLinking;
  final VoidCallback onSkip;
  final VoidCallback onConfirm;

  const HusbandMatchActions({
    super.key,
    required this.isLinking,
    required this.onSkip,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        TextButton(
          onPressed: isLinking ? null : onSkip,
          child: const Text('പിന്നീട് (Skip)'),
        ),
        const SizedBox(width: 8),
        ElevatedButton.icon(
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            foregroundColor: Colors.white,
          ),
          onPressed: isLinking ? null : onConfirm,
          icon: isLinking
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.link, size: 18),
          label: const Text('ബന്ധിപ്പിക്കുക (Confirm & Link)'),
        ),
      ],
    );
  }
}

