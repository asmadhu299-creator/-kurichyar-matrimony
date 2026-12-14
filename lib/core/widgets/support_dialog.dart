import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:url_launcher/url_launcher.dart';
import '../services/support_contact_service.dart';

void showSupportDialog(BuildContext context) {
  showModalBottomSheet(
    context: context,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    backgroundColor: Colors.white,
    builder: (context) {
      return ListenableBuilder(
        listenable: SupportContactService.instance,
        builder: (context, _) {
          final fallbackContact = SupportContactService.instance.current;
          if (Firebase.apps.isEmpty) {
            return _buildSupportSheetBody(fallbackContact);
          }
          return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
            stream: FirebaseFirestore.instance
                .collection('app_config')
                .doc('support_info')
                .snapshots(),
            builder: (context, snapshot) {
              final contact = SupportContactInfo.fromMap(
                snapshot.data?.data(),
                fallback: fallbackContact,
              );
              return _buildSupportSheetBody(contact);
            },
          );
        },
      );
    },
  );
}

Widget _buildSupportSheetBody(SupportContactInfo contact) {
  return SafeArea(
    child: Material(
      type: MaterialType.transparency,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.phone, color: Colors.green),
                ),
                title: const Text(
                  "ഫോൺ സഹായം",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  contact.phone,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () async {
                  final uri = contact.telUri;
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.email, color: Colors.blue),
                ),
                title: const Text(
                  "ഇമെയിൽ സഹായം",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  contact.email,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () async {
                  final uri = contact.mailtoUri;
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri);
                  }
                },
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.indigo.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.language, color: Colors.indigo),
                ),
                title: const Text(
                  "വെബ്സൈറ്റ്",
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  contact.websiteDisplay,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.arrow_forward_ios, size: 14),
                onTap: () async {
                  final uri = contact.websiteUri;
                  if (await canLaunchUrl(uri)) {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  }
                },
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
