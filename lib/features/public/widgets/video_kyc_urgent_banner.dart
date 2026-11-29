import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../../registration/auto_video_verification_screen.dart';

/// Urgent Video KYC action banner driven strictly by user Firestore document.
class VideoKycUrgentBanner extends StatelessWidget {
  final String userId;
  final Stream<DocumentSnapshot<Map<String, dynamic>>>? stream;

  const VideoKycUrgentBanner({
    super.key,
    required this.userId,
    required this.stream,
  });

  @override
  Widget build(BuildContext context) {
    if (stream == null) return const SizedBox.shrink();
    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: stream,
      builder: (context, snapshot) {
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return const SizedBox.shrink();
        }
        final data = snapshot.data!.data() ?? {};
        final status =
            (data['video_kyc_status'] ?? '').toString().toLowerCase().trim();
        final isRequested = status == 'requested';
        final isRequired = data['video_kyc_required'] == true;
        if (!isRequested && !isRequired) return const SizedBox.shrink();

        return Container(
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFD32F2F), Color(0xFFFF5722), Color(0xFFFF8F00)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.amber.shade200, width: 2),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => AutoVideoVerificationScreen.start(
              context,
              userId: userId,
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  const Icon(
                    Icons.videocam_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      'വീഡിയോ കെവൈസി ആവശ്യപ്പെട്ടിരിക്കുന്നു: '
                      'സെൽഫി വീഡിയോ അപ്ലോഡ് ചെയ്യുക.',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFFD32F2F),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 8,
                      ),
                    ),
                    onPressed: () => AutoVideoVerificationScreen.start(
                      context,
                      userId: userId,
                    ),
                    child: const Text(
                      'അപ്‌ലോഡ്',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
