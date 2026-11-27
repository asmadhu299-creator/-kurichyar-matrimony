import 'package:flutter/material.dart';

/// Two-step confirmation button showing age difference and requesting second tap
class ConfirmInterestButton extends StatelessWidget {
  final bool fullWidth;
  final EdgeInsetsGeometry? padding;
  final String ageDiff;
  final VoidCallback onConfirm;

  const ConfirmInterestButton({
    super.key,
    required this.fullWidth,
    this.padding,
    required this.ageDiff,
    required this.onConfirm,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: ElevatedButton.icon(
        onPressed: onConfirm,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFD81B60),
          foregroundColor: Colors.white,
          padding: padding ??
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 4,
        ),
        icon: const Icon(
          Icons.touch_app,
          size: 20,
          color: Colors.amberAccent,
        ),
        label: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'താല്പര്യം അയക്കാൻ ക്ലിക്ക് ചെയ്യുക (Confirm)',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.2,
              ),
            ),
            if (ageDiff.isNotEmpty)
              Text(
                ageDiff,
                style: const TextStyle(
                  fontSize: 11,
                  color: Colors.white70,
                  fontWeight: FontWeight.w500,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

