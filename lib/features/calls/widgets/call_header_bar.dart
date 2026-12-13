import 'package:flutter/material.dart';
import '../services/daily_call_limit_service.dart';

/// Top header bar for [SecureAudioCallScreen] showing security status and 5-minute countdown.
class CallHeaderBar extends StatelessWidget {
  final bool isRinging;
  final bool isVideo;
  final bool isConnected;
  final int remainingSeconds;
  final int ringingSeconds;
  final String engineLabel;

  const CallHeaderBar({
    super.key,
    required this.isRinging,
    required this.isVideo,
    required this.isConnected,
    required this.remainingSeconds,
    required this.ringingSeconds,
    required this.engineLabel,
  });

  @override
  Widget build(BuildContext context) {
    final isUrgent = !isRinging && remainingSeconds < 60;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(color: Colors.white10, borderRadius: BorderRadius.circular(20)),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isConnected ? Icons.verified_user : Icons.sync,
                    color: isConnected ? Colors.greenAccent : Colors.amberAccent,
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      isRinging
                          ? 'റിംഗിംഗ് • നമ്പർ മറച്ചിരിക്കുന്നു'
                          : '${isVideo ? "സുരക്ഷിത വീഡിയോ" : "സുരക്ഷിത ഓഡിയോ"} • $engineLabel',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white70, fontSize: 11),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: (isRinging ? Colors.amber : (isUrgent ? Colors.red : Colors.blue)).withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: isRinging ? Colors.amber : (isUrgent ? Colors.redAccent : Colors.blueAccent),
              ),
            ),
            child: Text(
              isRinging
                  ? 'റിംഗ് (${ringingSeconds}s)'
                  : '${DailyCallLimitService.formatSeconds(remainingSeconds)} / 05:00',
              style: TextStyle(
                color: isRinging ? Colors.amber : (isUrgent ? Colors.redAccent : Colors.white),
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
