import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';

/// Displays legacy Jitsi verification video call prompt and joins room on acceptance.
void showLegacyVerificationCallDialog({
  required BuildContext context,
  required String callDocId,
  required String roomName,
  required VoidCallback onDismissed,
}) {
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('അഡ്മിനിൽ നിന്നുള്ള വെരിഫിക്കേഷൻ വീഡിയോ കോൾ'),
      content: const Text('അഡ്മിൻ നിങ്ങളെ വെരിഫിക്കേഷനായി വിളിക്കുന്നു.'),
      actions: [
        TextButton(
          onPressed: () {
            onDismissed();
            FirebaseFirestore.instance.collection('calls').doc(callDocId).update({'status': 'rejected'});
            Navigator.pop(ctx);
          },
          child: const Text('നിരസിക്കുക'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
          onPressed: () {
            onDismissed();
            FirebaseFirestore.instance.collection('calls').doc(callDocId).update({'status': 'accepted'});
            Navigator.pop(ctx);
            JitsiMeet().join(JitsiMeetConferenceOptions(
              room: roomName,
              configOverrides: {'startWithVideoMuted': false, 'startWithAudioMuted': false},
            ));
          },
          child: const Text('സ്വീകരിക്കുക', style: TextStyle(color: Colors.white)),
        ),
      ],
    ),
  );
}
