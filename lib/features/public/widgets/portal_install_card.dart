import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'portal_qr_badge.dart';

class PortalInstallCard extends StatelessWidget {
  const PortalInstallCard({super.key});
  @override
  Widget build(BuildContext context) => StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: FirebaseFirestore.instance.collection('app_config').doc('release').snapshots(),
        builder: (context, snapshot) {
          final data = snapshot.data?.data() ?? const <String, dynamic>{};
          final apk = (data['apkUrl'] ?? '').toString().trim();
          final version = (data['versionName'] ?? '').toString().trim();
          return Card(
            color: Colors.white, elevation: 0,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18), side: const BorderSide(color: Color(0xFFE5DCCB))),
            child: Padding(padding: const EdgeInsets.all(22), child: LayoutBuilder(builder: (context, box) {
              final info = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                const Text('Android ആപ്പ്', style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold, color: Color(0xFF10223A))),
                const SizedBox(height: 7),
                Text(version.isEmpty ? 'ഏറ്റവും പുതിയ പതിപ്പ്' : 'പതിപ്പ് $version', style: const TextStyle(color: Color(0xFF526174))),
                const SizedBox(height: 15),
                FilledButton.icon(
                  onPressed: apk.isEmpty ? null : () => launchUrl(Uri.parse(apk), mode: LaunchMode.externalApplication),
                  icon: const Icon(Icons.android), label: const Text('Android ആപ്പ് ഡൗൺലോഡ്'),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF10223A), foregroundColor: Colors.white),
                ),
              ]);
              final qr = apk.isEmpty ? null : Column(mainAxisSize: MainAxisSize.min, children: [
                const Text('സ്കാൻ ചെയ്ത് ഡൗൺലോഡ്', style: TextStyle(color: Color(0xFF39485A))),
                const SizedBox(height: 8), PortalQrBadge(size: 112, url: apk),
              ]);
              if (box.maxWidth < 540) return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [info, if (qr != null) ...[const SizedBox(height: 20), qr]]);
              return Row(children: [Expanded(child: info), if (qr != null) ...[const SizedBox(width: 20), qr]]);
            })),
          );
        },
      );
}
