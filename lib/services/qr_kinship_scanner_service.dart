import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/person_model.dart';
import '../screens/scan_result_screen.dart';
import '../core/services/support_contact_service.dart';

/// 🔍 QR സ്കാനിംഗും കുടുംബവൃക്ഷ പരിശോധനയും (QR Kinship Scanner Service)
class QrKinshipScannerService {
  /// 1. ഡാറ്റാബേസിൽ (Firestore) വ്യക്തി ഉണ്ടോ എന്ന് നോക്കുന്നു
  static Future<PersonModel?> fetchUserFromDatabase(String scannedUserId) async {
    final trimmedId = scannedUserId.trim();
    if (trimmedId.isEmpty) return null;

    String lookupId = trimmedId;
    String? lookupPhone;

    // KM_MEMBER:id:phone... ഫോർമാറ്റ് വേർതിരിക്കുന്നു
    if (trimmedId.startsWith('KM_MEMBER:')) {
      final parts = trimmedId.split(':');
      if (parts.length > 1 && parts[1].isNotEmpty) lookupId = parts[1];
      if (parts.length > 2 && parts[2].isNotEmpty) lookupPhone = parts[2];
    } else if (trimmedId.startsWith('{') && trimmedId.endsWith('}')) {
      try {
        final decoded = jsonDecode(trimmedId) as Map<String, dynamic>;
        lookupId = (decoded['id'] ?? decoded['uid'] ?? '').toString();
        lookupPhone = (decoded['phone'] ?? decoded['phoneNumber'])?.toString();
      } catch (_) {}
    }

    try {
      // 1. ഫയർബേസ് users കളക്ഷൻ പരിശോധിക്കുന്നു
      if (lookupId.isNotEmpty) {
        final doc = await FirebaseFirestore.instance.collection('users').doc(lookupId).get();
        if (doc.exists && doc.data() != null) {
          final person = PersonModel.fromFirestore(doc);
          if (person.name.isNotEmpty) return person;
        }
      }

      // 2. ഫയർബേസ് kurichiyar_profiles കളക്ഷൻ പരിശോധിക്കുന്നു
      if (lookupId.isNotEmpty) {
        final kpDoc = await FirebaseFirestore.instance.collection('kurichiyar_profiles').doc(lookupId).get();
        if (kpDoc.exists && kpDoc.data() != null) {
          final person = PersonModel.fromFirestore(kpDoc);
          if (person.name.isNotEmpty) return person;
        }
      }

      // 3. ഫോൺ നമ്പർ വെച്ച് Firestore പരിശോധിക്കുന്നു
      final phoneToSearch = lookupPhone ?? (RegExp(r'^\d{10}$').hasMatch(lookupId) ? lookupId : null);
      if (phoneToSearch != null) {
        final phoneQuery = await FirebaseFirestore.instance
            .collection('users')
            .where('phone', isEqualTo: phoneToSearch)
            .limit(1)
            .get();
        if (phoneQuery.docs.isNotEmpty) {
          return PersonModel.fromFirestore(phoneQuery.docs.first);
        }
      }
    } catch (e) {
      debugPrint('[QrKinshipScannerService] Error fetching user: $e');
    }

    return null;
  }

  /// വാട്സാപ്പ് വഴി ഇൻവൈറ്റ് ലിങ്ക് അയക്കുന്നു
  static Future<void> shareInviteLink(String scannedUserId) async {
    final inviteId = scannedUserId.replaceAll('KM_MEMBER:', '').split(':').first;
    final message =
        "നമസ്കാരം! കുറിച്ച്യർ മാട്രിമോണി & കുടുംബവൃക്ഷം ആപ്പിൽ നിങ്ങളുടെ തറവാടും കുടുംബവും രജിസ്റ്റർ ചെയ്യൂ.\n"
        "തറവാട്ടു ബന്ധങ്ങളും മുറവിളികളും തത്സമയം അറിയാൻ താഴെയുള്ള ലിങ്ക് സന്ദർശിക്കുക:\n"
        "${SupportContactService.instance.current.buildUrl('#/register?invite=$inviteId')}";

    try {
      final whatsappUrl = Uri.parse("whatsapp://send?text=${Uri.encodeComponent(message)}");
      if (await canLaunchUrl(whatsappUrl)) {
        await launchUrl(whatsappUrl, mode: LaunchMode.externalApplication);
        return;
      }
    } catch (_) {}

    await Share.share(message, subject: "കുറിച്ച്യർ കുടുംബവൃക്ഷം ക്ഷണക്കത്ത്");
  }

  /// രജിസ്റ്റർ ചെയ്യാത്ത വ്യക്തിക്ക് മുന്നറിയിപ്പ് കാണിക്കുന്ന ബോട്ടംഷീറ്റ്
  static void showUnregisteredBottomSheet({
    required BuildContext context,
    String message = "ഈ വ്യക്തി കുടുംബവൃക്ഷത്തിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല.",
    VoidCallback? onInvite,
    String? scannedUserId,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          decoration: const BoxDecoration(
            color: Color(0xFFFFFDF8),
            borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
            boxShadow: [
              BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, -4)),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ഡ്രാഗ് ഹാൻഡിൽ
              Container(
                width: 48,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),

              // മുന്നറിയിപ്പ് ഐക്കൺ
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: Colors.amber.shade100,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.amber.shade400, width: 2),
                ),
                child: const Icon(
                  Icons.person_off_rounded,
                  size: 40,
                  color: Color(0xFFB45309),
                ),
              ),
              const SizedBox(height: 16),

              // തലക്കെട്ട്
              const Text(
                "കുടുംബവൃക്ഷത്തിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല",
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF0F1E36),
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),

              // സന്ദേശം
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF78350F),
                    height: 1.4,
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              const SizedBox(height: 12),

              const Text(
                "സമുദായ ആചാരപരമായ ബന്ധങ്ങളും മുറവിളികളും തിരിച്ചറിയാൻ ഈ വ്യക്തി കുടുംബവൃക്ഷത്തിൽ രജിസ്റ്റർ ചെയ്യേണ്ടതുണ്ട്.",
                style: TextStyle(fontSize: 12, color: Colors.grey, height: 1.3),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // വാട്സാപ്പ് ഇൻവൈറ്റ് ബട്ടൺ
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366), // WhatsApp Green
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                    elevation: 2,
                  ),
                  onPressed: () {
                    Navigator.pop(sheetCtx);
                    if (onInvite != null) {
                      onInvite();
                    } else if (scannedUserId != null) {
                      shareInviteLink(scannedUserId);
                    }
                  },
                  icon: const Icon(Icons.share, size: 20),
                  label: const Text(
                    "വാട്സാപ്പ് വഴി ഇൻവൈറ്റ് ചെയ്യുക",
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // റദ്ദാക്കുക
              TextButton(
                onPressed: () => Navigator.pop(sheetCtx),
                child: const Text("റദ്ദാക്കുക", style: TextStyle(color: Colors.grey, fontSize: 14)),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  /// വ്യക്തി രജിസ്റ്റർ ചെയ്തതാണെങ്കിൽ ബാക്കി പേയ്മെന്റ്/കിൻഷിപ്പ് ഫ്ലോയിലേക്ക് പോകുന്നു
  static void proceedToKinshipFlow(
    BuildContext context,
    PersonModel targetData, {
    PersonModel? currentUser,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (ctx) => ScanResultScreen(
          scannedPerson: targetData,
          currentUser: currentUser,
        ),
      ),
    );
  }
}

/// 📲 ക്യുആർ കോഡ് സ്കാൻ ചെയ്യുമ്പോൾ വിളിക്കേണ്ട പ്രധാന ഫംഗ്ഷൻ
void onQrCodeScanned({
  required BuildContext context,
  required String scannedUserId,
  PersonModel? currentUser,
  Function(PersonModel targetData)? onRegisteredUserFound,
}) async {
  // 1. ഡാറ്റാബേസിൽ വ്യക്തി ഉണ്ടോ എന്ന് നോക്കുന്നു
  final targetData = await QrKinshipScannerService.fetchUserFromDatabase(scannedUserId);

  // വ്യക്തി ഇല്ലെങ്കിലോ, ഫാമിലി ട്രീ വിവരങ്ങൾ അപൂർണ്ണമാണെങ്കിലോ:
  if (targetData == null || targetData.lineage == null) {
    if (context.mounted) {
      QrKinshipScannerService.showUnregisteredBottomSheet(
        context: context,
        message: "ഈ വ്യക്തി കുടുംബവൃക്ഷത്തിൽ രജിസ്റ്റർ ചെയ്തിട്ടില്ല.",
        scannedUserId: scannedUserId,
        onInvite: () {
          // വാട്സാപ്പ് വഴി ഇൻവൈറ്റ് ലിങ്ക് അയക്കുന്നു
          QrKinshipScannerService.shareInviteLink(scannedUserId);
        },
      );
    }
    return;
  }

  // 2. വ്യക്തി രജിസ്റ്റർ ചെയ്തതാണെങ്കിൽ ബാക്കി പേയ്മെന്റ്/കിൻഷിപ്പ് ലോജിക് റൺ ചെയ്യുന്നു
  if (onRegisteredUserFound != null) {
    onRegisteredUserFound(targetData);
  } else if (context.mounted) {
    QrKinshipScannerService.proceedToKinshipFlow(
      context,
      targetData,
      currentUser: currentUser,
    );
  }
}
