import 'package:flutter/material.dart';

/// Accept and Reject action buttons for incoming interest requests (theySent)
class IncomingInterestActionsRow extends StatelessWidget {
  final bool fullWidth;
  final bool isProcessing;
  final EdgeInsetsGeometry? padding;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const IncomingInterestActionsRow({
    super.key,
    required this.fullWidth,
    required this.isProcessing,
    this.padding,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: isProcessing
          ? Container(
              height: 48,
              decoration: BoxDecoration(
                color: Colors.grey.shade900,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                ),
              ),
            )
          : Row(
              children: [
                // 1. Accept Button (Green: അക്സെപ്റ്റ് ചെയ്യുക)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onAccept,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF16A34A), // Rich Emerald Green
                      foregroundColor: Colors.white,
                      padding: padding ??
                          const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                    ),
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'അക്സെപ്റ്റ് ചെയ്യുക',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                // 2. Reject Button (Red: റിജക്ട് ചെയ്യുക)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: onReject,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626), // Clear Bright Red
                      foregroundColor: Colors.white,
                      padding: padding ??
                          const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 12,
                          ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 3,
                    ),
                    icon: const Icon(Icons.cancel_outlined, size: 18),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'റിജക്ട് ചെയ്യുക',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.1,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

