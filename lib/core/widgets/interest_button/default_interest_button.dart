import 'package:flutter/material.dart';

/// Primary action button for sending interest or displaying pending status
class DefaultInterestButton extends StatelessWidget {
  final bool fullWidth;
  final EdgeInsetsGeometry? padding;
  final bool isSent;
  final VoidCallback onTap;

  const DefaultInterestButton({
    super.key,
    required this.fullWidth,
    this.padding,
    required this.isSent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final String label = isSent ? 'താല്പര്യം അയച്ചു (Pending)' : 'താല്പര്യം അറിയിക്കുക';
    final IconData icon = isSent ? Icons.hourglass_top : Icons.favorite_border;
    final Color bg = isSent ? Colors.amber.shade800 : const Color(0xFF000080);
    const Color fg = Colors.white;

    return SizedBox(
      width: fullWidth ? double.infinity : null,
      child: ElevatedButton.icon(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: fg,
          padding: padding ??
              const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 2,
        ),
        icon: Icon(icon, size: 18),
        label: Text(
          label,
          style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
        ),
      ),
    );
  }
}

