import 'package:flutter/material.dart';

/// User-friendly Malayalam network status banner for offline/reconnecting states
class FamilyTreeNetworkBanner extends StatelessWidget {
  final bool isOffline;
  final VoidCallback? onRefresh;

  const FamilyTreeNetworkBanner({
    super.key,
    required this.isOffline,
    this.onRefresh,
  });

  @override
  Widget build(BuildContext context) {
    if (!isOffline) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      color: const Color(0xFFC2410C),
      child: Row(
        children: [
          const Icon(Icons.wifi_off_rounded, color: Colors.white, size: 18),
          const SizedBox(width: 10),
          const Expanded(
            child: Text(
              'ഇന്റർനെറ്റ് കണക്ഷൻ വിച്ഛേദിക്കപ്പെട്ടു. കണക്ഷൻ തിരിച്ചെത്തുമ്പോൾ ഡാറ്റ ഓട്ടോമാറ്റിക്കായി അപ്‌ഡേറ്റ് ആകുന്നതാണ്.',
              style: TextStyle(
                color: Colors.white,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          if (onRefresh != null) ...[
            const SizedBox(width: 8),
            GestureDetector(
              onTap: onRefresh,
              child: const Row(
                children: [
                  Icon(Icons.refresh_rounded, color: Colors.white, size: 16),
                  SizedBox(width: 2),
                  Text(
                    'വീണ്ടും ശ്രമിക്കുക',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
