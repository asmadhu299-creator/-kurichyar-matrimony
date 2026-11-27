import 'package:flutter/material.dart';

/// Status badge for terminal interest states: Mutual Match or Rejected/Declined
class InterestStatusBadge extends StatelessWidget {
  final bool fullWidth;
  final EdgeInsetsGeometry? padding;
  final bool isMutual;

  const InterestStatusBadge.mutual({
    super.key,
    required this.fullWidth,
    this.padding,
  }) : isMutual = true;

  const InterestStatusBadge.rejected({
    super.key,
    required this.fullWidth,
    this.padding,
  }) : isMutual = false;

  @override
  Widget build(BuildContext context) {
    if (isMutual) {
      return Container(
        width: fullWidth ? double.infinity : null,
        padding: padding ??
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFF15803D),
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.green.withValues(alpha: 0.3),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: const Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.check_circle, color: Colors.white, size: 20),
            SizedBox(width: 8),
            Text(
              '🎉 പരസ്പര പൊരുത്തം (Mutual Match)',
              style: TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      width: fullWidth ? double.infinity : null,
      padding: padding ??
          const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.grey.shade800,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade900.withValues(alpha: 0.5)),
      ),
      child: const Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.block, size: 18, color: Colors.redAccent),
          SizedBox(width: 8),
          Text(
            'താല്പര്യം നിരസിച്ചു (Declined)',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

