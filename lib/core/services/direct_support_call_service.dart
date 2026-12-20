import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:jitsi_meet_flutter_sdk/jitsi_meet_flutter_sdk.dart';
import 'package:url_launcher/url_launcher.dart';
import 'notification_manager.dart';
import 'support_contact_service.dart';

/// Centralized Service to handle direct support calls to Admin via 'direct_calls' and 'active_support_calls'.
class DirectSupportCallService {
  DirectSupportCallService._();
  static final DirectSupportCallService instance = DirectSupportCallService._();

  /// യൂസർ സപ്പോർട്ട് ബട്ടൺ അമർത്തുമ്പോൾ ഫയർബേസിലേക്ക് ഡയറക്റ്റ് കോൾ റിക്വസ്റ്റ് ഇടുക
  static Future<String?> triggerDirectSupportCall(
    String userId,
    String userName,
  ) async {
    try {
      // ഫയർബേസിലെ 'direct_calls' കളക്ഷനിൽ പുതിയ കോൾ ഡോക്യുമെന്റ് ഉണ്ടാക്കുന്നു
      final callRef =
          await FirebaseFirestore.instance.collection('direct_calls').add({
        'userId': userId,
        'userName': userName,
        'status': 'calling', // calling, accepted, rejected, ended
        'timestamp': FieldValue.serverTimestamp(),
      });

      // ഇവിടെ അഡ്മിന് ഫയർബേസ് ക്ലൗഡ് മെസ്സേജിങ് (FCM) വഴി പുഷ് നോട്ടിഫിക്കേഷൻ അയക്കാനുള്ള ട്രിഗർ ആക്ടീവ് ആകുന്നു
      try {
        final adminProfiles = await FirebaseFirestore.instance
            .collection('kurichiyar_profiles')
            .where('role', isEqualTo: 'super_admin')
            .limit(1)
            .get();

        if (adminProfiles.docs.isNotEmpty) {
          final adminId = adminProfiles.docs.first.id;
          await NotificationManager.instance.sendPushNotification(
            adminId,
            '📞 പുതിയ സപ്പോർട്ട് കോൾ റിക്വസ്റ്റ്',
            '$userName സപ്പോർട്ട് ആവശ്യപ്പെട്ട് വിളിക്കുന്നു...',
            data: {
              'type': 'direct_support_call',
              'call_id': callRef.id,
              'user_id': userId,
              'user_name': userName,
              'status': 'calling',
            },
            actorUid: userId,
            recipientUid: adminId,
          );
        }
      } catch (fcmErr) {
        debugPrint('FCM Notification error for direct call: $fcmErr');
      }

      debugPrint("കോൾ റിക്വസ്റ്റ് സെൻഡ് ചെയ്തു: ${callRef.id}");
      return callRef.id;
    } catch (e) {
      debugPrint("എറർ: $e");
      return null;
    }
  }

  /// ഫയർബേസിൽ റൂം ഡാറ്റ സേവ് ചെയ്യുകയും Jitsi Meet ഓപ്പൺ ചെയ്യുകയും ചെയ്യുന്നു
  static Future<void> startUserSupportCall(
    BuildContext context,
    String userName,
    String userId,
  ) async {
    // ഒരു യൂണിക്ക് റൂം ഐഡി ക്രിയേറ്റ് ചെയ്യുന്നു (ഉദാഹരണത്തിന്: support_room_userId)
    final String roomName = "kurichiyar_support_$userId";

    try {
      // 1. ഫയർബേസിൽ റൂം ഡാറ്റ സേവ് ചെയ്യുന്നു (അഡ്മിന് കണക്ട് ചെയ്യാൻ)
      await FirebaseFirestore.instance
          .collection('active_support_calls')
          .doc(userId)
          .set({
        'userId': userId,
        'userName': userName,
        'roomName': roomName,
        'status': 'waiting',
        'timestamp': FieldValue.serverTimestamp(),
      });

      // 2. Jitsi Meet ഓപ്പൺ ചെയ്യുക
      final jitsiMeet = JitsiMeet();
      final options = JitsiMeetConferenceOptions(
        room: roomName,
        configOverrides: {
          "startWithAudioMuted": false,
          "startWithVideoMuted": false,
        },
        userInfo: JitsiMeetUserInfo(
          displayName: userName,
          email: "$userId@kurichiyar.com",
        ),
      );

      await jitsiMeet.join(options);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('കോൾ കണക്ട് ചെയ്യുന്നതിൽ പിശക്: $e')),
        );
      }
    }
  }

  /// Direct Phone Dialer (tel: intent) to Super Admin
  static Future<bool> callAdminPhone({String? phone}) async {
    final targetPhone = (phone != null && phone.trim().isNotEmpty)
        ? phone
        : SupportContactService.instance.current.dialablePhone;
    final clean = targetPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final uri = Uri.parse('tel:$clean');
    try {
      if (await canLaunchUrl(uri)) {
        return await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        return await launchUrl(uri);
      }
    } catch (e) {
      debugPrint('[DirectSupportCallService] tel launch error: $e');
      return false;
    }
  }

  /// Direct WhatsApp Intent to Super Admin
  static Future<bool> openAdminWhatsApp(
      {String? phone, String? message}) async {
    final fallbackDigits =
        SupportContactService.instance.current.whatsappDigits;
    final targetPhone =
        (phone != null && phone.trim().isNotEmpty) ? phone : fallbackDigits;
    var clean = targetPhone.replaceAll(RegExp(r'[^0-9]'), '');
    if (clean.length == 10) clean = '91$clean';
    final text = message ??
        'ഹലോ അഡ്മിൻ, കുറിച്ച്യർ മാട്രിമോണി ആപ്പിൽ എനിക്ക് സപ്പോർട്ട് ആവശ്യമുണ്ട്.';
    final uri =
        Uri.parse('https://wa.me/$clean?text=${Uri.encodeComponent(text)}');
    try {
      return await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e) {
      debugPrint('[DirectSupportCallService] whatsapp launch error: $e');
      return false;
    }
  }

  /// Shows the interactive Live Admin call options modal sheet
  static Future<void> showLiveAdminCallOptions(
    BuildContext context, {
    required String userId,
    required String userName,
    String? reason,
  }) async {
    // 1. Alert admin via Firestore & FCM immediately in the background
    triggerDirectSupportCall(userId, userName);

    final contact = SupportContactService.instance.current;
    final adminPhone = contact.dialablePhone;
    final formattedPhone = contact.phone;

    if (!context.mounted) return;

    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
          child: Material(
            type: MaterialType.transparency,
            child: SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 5,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.headset_mic,
                          color: Colors.green,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ലൈവ് അഡ്മിൻ സപ്പോർട്ട്',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF000080),
                              ),
                            ),
                            Text(
                              'അഡ്മിൻ രനീഷ് / സപ്പോർട്ട് ടീം ഉടൻ ലഭ്യമാണ്',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  const Divider(height: 1),
                  const SizedBox(height: 12),

                  // Option 1: Direct Phone Call
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.green.shade100,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child:
                          const Icon(Icons.phone_in_talk, color: Colors.green),
                    ),
                    title: const Text(
                      'നേരിട്ട് ഫോൺ വിളിക്കുക (Direct Phone Call)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: Text(
                      formattedPhone,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          color: Colors.green.shade800,
                          fontWeight: FontWeight.w600),
                    ),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                      ),
                      onPressed: () async {
                        Navigator.pop(sheetContext);
                        await callAdminPhone(phone: adminPhone);
                      },
                      child: const Text('വിളിക്കുക'),
                    ),
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await callAdminPhone(phone: adminPhone);
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 2: WhatsApp Chat
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.chat_bubble_outline,
                          color: Colors.teal),
                    ),
                    title: const Text(
                      'വാട്സാപ്പ് വഴി സംസാരിക്കുക (WhatsApp)',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: const Text('അഡ്മിന് തത്സമയ സന്ദേശം അയക്കാം'),
                    trailing: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.teal.shade700,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                      ),
                      onPressed: () async {
                        Navigator.pop(sheetContext);
                        await openAdminWhatsApp(
                          phone: adminPhone,
                          message:
                              'ഹലോ അഡ്മിൻ, കുറിച്ച്യർ മാട്രിമോണി ആപ്പിൽ എനിക്ക് സപ്പോർട്ട് വേണം. (യൂസർ: $userName, ID: $userId)',
                        );
                      },
                      child: const Text('ചാറ്റ്'),
                    ),
                    onTap: () async {
                      Navigator.pop(sheetContext);
                      await openAdminWhatsApp(
                        phone: adminPhone,
                        message:
                            'ഹലോ അഡ്മിൻ, കുറിച്ച്യർ മാട്രിമോണി ആപ്പിൽ എനിക്ക് സപ്പോർട്ട് വേണം. (യൂസർ: $userName, ID: $userId)',
                      );
                    },
                  ),
                  const SizedBox(height: 8),

                  // Option 3: In-App Live Room / Jitsi / Support Lobby
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.meeting_room_outlined,
                          color: Color(0xFF000080)),
                    ),
                    title: const Text(
                      'ഇൻ-ആപ്പ് സപ്പോർട്ട് ലോബി & വോയ്സ് റൂം',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    subtitle: const Text('തത്സമയ അറിയിപ്പുകൾ കേൾക്കുക'),
                    trailing: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF000080),
                        side: const BorderSide(color: Color(0xFF000080)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20)),
                      ),
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        startUserSupportCall(context, userName, userId);
                      },
                      child: const Text('ലോബി'),
                    ),
                    onTap: () {
                      Navigator.pop(sheetContext);
                      startUserSupportCall(context, userName, userId);
                    },
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Update call status (e.g. 'accepted', 'rejected', 'ended')
  static Future<void> updateCallStatus(String callId, String status) async {
    try {
      await FirebaseFirestore.instance
          .collection('direct_calls')
          .doc(callId)
          .update({
        'status': status,
        'updated_at': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint("Error updating direct call status: $e");
    }
  }
}

/// Global top-level function matching user request signature
Future<String?> triggerDirectSupportCall(String userId, String userName) =>
    DirectSupportCallService.triggerDirectSupportCall(userId, userName);

/// Global top-level function matching user request signature
Future<void> startUserSupportCall(
  BuildContext context,
  String userName,
  String userId,
) =>
    DirectSupportCallService.startUserSupportCall(context, userName, userId);

Future<void> showLiveAdminCallOptions(
  BuildContext context, {
  required String userId,
  required String userName,
  String? reason,
}) =>
    DirectSupportCallService.showLiveAdminCallOptions(
      context,
      userId: userId,
      userName: userName,
      reason: reason,
    );
