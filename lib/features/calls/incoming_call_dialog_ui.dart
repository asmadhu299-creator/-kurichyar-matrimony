import 'package:flutter/material.dart';

/// UI body for [IncomingCallDialog] kept modular under 100 lines.
class IncomingCallDialogBody extends StatelessWidget {
  final AnimationController pulseController;
  final bool isVideo;
  final String callerName;
  final VoidCallback onAccept;
  final VoidCallback onReject;

  const IncomingCallDialogBody({
    super.key,
    required this.pulseController,
    required this.isVideo,
    required this.callerName,
    required this.onAccept,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      backgroundColor: const Color(0xFF0F172A),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedBuilder(
              animation: pulseController,
              builder: (_, __) => Transform.scale(
                scale: 1.0 + (pulseController.value * 0.12),
                child: CircleAvatar(
                  radius: 44,
                  backgroundColor: isVideo ? Colors.blue.shade700 : Colors.green.shade700,
                  child: Icon(isVideo ? Icons.videocam : Icons.phone, size: 44, color: Colors.white),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              isVideo ? '📹 ഇൻകമിംഗ് വീഡിയോ കോൾ' : '📞 ഇൻകമിംഗ് ഓഡിയോ കോൾ',
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.amber),
            ),
            const SizedBox(height: 8),
            Text(
              callerName,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Colors.white),
            ),
            const SizedBox(height: 6),
            const Text('അഡ്മിൻ മധ്യസ്ഥതയിലുള്ള സുരക്ഷിത കോൾ', style: TextStyle(fontSize: 12, color: Colors.white54)),
            const SizedBox(height: 28),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _actionColumn(icon: Icons.call_end, label: 'നിരസിക്കുക', bg: Colors.red, labelColor: Colors.redAccent, onPressed: onReject),
                const SizedBox(width: 24),
                _actionColumn(icon: isVideo ? Icons.videocam : Icons.call, label: 'സ്വീകരിക്കുക', bg: const Color(0xFF22C55E), labelColor: const Color(0xFF22C55E), boldLabel: true, onPressed: onAccept),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionColumn({
    required IconData icon,
    required String label,
    required Color bg,
    required Color labelColor,
    required VoidCallback onPressed,
    bool boldLabel = false,
  }) =>
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton.filled(
            iconSize: 32,
            onPressed: onPressed,
            icon: Icon(icon),
            style: IconButton.styleFrom(backgroundColor: bg, foregroundColor: Colors.white, padding: const EdgeInsets.all(16)),
          ),
          const SizedBox(height: 6),
          Text(label, style: TextStyle(color: labelColor, fontSize: 12, fontWeight: boldLabel ? FontWeight.bold : FontWeight.normal)),
        ],
      );
}
