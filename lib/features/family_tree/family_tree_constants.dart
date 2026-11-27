import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../core/utils/mock_data.dart';
import '../../core/kurichiyar_clan_engine.dart';
import '../clan_feed/tharavadu_list.dart';

/// Constants and utility helpers for Kurichiyar Family Tree features.

/// 27 Authentic Panthi (പന്തി) Clans from Kurichiyar tradition (Dynamic master list from TharavaduService)
List<String> get panthiClans => TharavaduService.panthiNames;

/// 30 Authentic Bandhu (ബന്ധു) Clans from Kurichiyar tradition (Dynamic master list from TharavaduService)
List<String> get bandhuClans => TharavaduService.bandhuNames;

/// സമഗ്രമായ ബന്ധു (Bandhu) തറവാട് പേരുകൾ - Single Source of Truth from TharavaduService
List<String> get bandhuTharavadukal => TharavaduService.bandhuNames;

/// 🔄 പന്തി/ബന്ധു ലിസ്റ്റുകളിൽ നിന്ന് തറവാടിന്റെ ശരിയായ മൊയിറ്റി (Moiety) നിർണ്ണയിക്കുന്ന ലോജിക് - Single source of truth via KurichiyarClanEngine
String getMoietyForTharavadu(String tharavaduName) {
  final cleanName = tharavaduName.trim();
  if (cleanName.isEmpty) return 'PANTHI';
  return KurichiyarClanEngine.getMoiety(cleanName);
}


/// Normalize phone numbers by extracting clean digits and stripping national prefix
String cleanPhoneNumber(String? phone) {
  if (phone == null || phone.isEmpty) return '';
  String digits = phone.replaceAll(RegExp(r'\D'), '');
  if (digits.length > 10 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length > 10 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

String? _cachedEffectiveUserId;

/// Cache effective user ID locally
void setCachedEffectiveUserId(String? uid) {
  if (uid != null && uid.isNotEmpty) {
    _cachedEffectiveUserId = uid;
  }
}

/// Helper to get the effective active user ID across Firebase, cache, or MockData
String? getEffectiveUserId() {
  return FirebaseAuth.instance.currentUser?.uid ??
      _cachedEffectiveUserId ??
      MockData().currentUser?.id;
}

/// Recursively sanitizes Firestore / DateTime / non-JSON values for SharedPreferences jsonEncode
Map<String, dynamic> sanitizeForJson(Map<String, dynamic> map) {
  final clean = <String, dynamic>{};
  map.forEach((key, value) {
    if (value is FieldValue) {
      clean[key] = DateTime.now().toIso8601String();
    } else if (value is Timestamp) {
      clean[key] = value.toDate().toIso8601String();
    } else if (value is DateTime) {
      clean[key] = value.toIso8601String();
    } else if (value is String || value is num || value is bool || value == null) {
      clean[key] = value;
    } else if (value is List) {
      clean[key] = value.map((item) {
        if (item is Map<String, dynamic>) {
          return sanitizeForJson(item);
        } else if (item is Timestamp) {
          return item.toDate().toIso8601String();
        } else if (item is DateTime) {
          return item.toIso8601String();
        }
        return item;
      }).toList();
    } else if (value is Map) {
      clean[key] = sanitizeForJson(Map<String, dynamic>.from(value));
    } else {
      clean[key] = value.toString();
    }
  });
  return clean;
}

/// Helper to get the effective user phone across auth systems
String? getEffectiveUserPhone() {
  final firebasePhone = FirebaseAuth.instance.currentUser?.phoneNumber;
  if (firebasePhone != null && firebasePhone.isNotEmpty) return firebasePhone;

  final me = MockData().currentUser;
  if (me != null) {
    if (me.guardianPhone != null && me.guardianPhone!.trim().isNotEmpty) {
      return me.guardianPhone!.trim();
    }
    if (me.publicDisplayNumber != null && me.publicDisplayNumber!.trim().isNotEmpty) {
      return me.publicDisplayNumber!.trim();
    }
  }
  return null;
}

/// 🔄 അഡ്മിൻ അപ്രൂവലിനായി മാറ്റങ്ങൾ അയക്കുന്ന ഫംഗ്ഷൻ (Submit Field Change Request for Admin Approval)
Future<void> requestAdminApprovalForField({
  required BuildContext context,
  required String fieldName,
  required String newValue,
  String? oldValue,
  String? memberId,
  String? memberName,
  String? userId,
}) async {
  try {
    final currentUserId = (userId != null && userId.trim().isNotEmpty && userId != 'preview_user')
        ? userId.trim()
        : (FirebaseAuth.instance.currentUser?.uid ??
            getEffectiveUserId() ??
            'unknown_user');

    final requestData = {
      'userId': currentUserId,
      'user_id': currentUserId,
      'memberId': memberId ?? currentUserId,
      'memberName': memberName ?? '',
      'userName': memberName ?? '',
      'user_name': memberName ?? '',
      'fieldName': fieldName,
      'field_name': fieldName,
      'oldValue': oldValue ?? '',
      'old_value': oldValue ?? '',
      'requestedValue': newValue,
      'newValue': newValue,
      'new_value': newValue,
      'proposedValue': newValue,
      'request_type': (fieldName.toLowerCase().contains('gender') || fieldName.contains('ലിംഗ'))
          ? 'gender_change'
          : ((fieldName.toLowerCase().contains('tharavad') || fieldName.contains('തറവാട്'))
              ? 'tharavadu_change'
              : 'field_change'),
      'status': 'pending',
      'timestamp': FieldValue.serverTimestamp(),
      'created_at': FieldValue.serverTimestamp(),
    };

    // 1. Firestore-ലേക്ക് അഡ്മിൻ പെൻഡിങ് റിക്വസ്റ്റ് ആയി സേവ് ചെയ്യുന്നു ('admin_approval_requests')
    await FirebaseFirestore.instance
        .collection('admin_approval_requests')
        .add(requestData);

    // 2. നിലവിലുള്ള അഡ്മിൻ പാനലിനായി 'family_change_requests' കളക്ഷനിലേക്കും സിങ്ക് ചെയ്യുന്നു
    await FirebaseFirestore.instance
        .collection('family_change_requests')
        .add(requestData);

    // യൂസർക്ക് സക്സസ് മെസ്സേജ് കാണിക്കുക
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        const SnackBar(
          content: Text('മാറ്റങ്ങൾക്കായുള്ള അപേക്ഷ അഡ്മിന് അയച്ചു. അപ്രൂവലിനു ശേഷം അപ്ഡേറ്റ് ആകുന്നതാണ്.'),
          backgroundColor: Color(0xFF15803D),
          duration: Duration(seconds: 4),
        ),
      );
    }
  } catch (e) {
    debugPrint('Error requesting admin approval: $e');
    if (context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text('അപേക്ഷ അയക്കുന്നതിൽ തടസ്സമുണ്ടായി: $e'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    }
  }
}

/// 🔒 ലോക്ക് ചെയ്ത ഫീൽഡുകൾ കാണിക്കാനും അഡ്മിൻ അപ്രൂവലിനായി അഭ്യർത്ഥിക്കാനുമുള്ള റീയൂസബിൾ വിജറ്റ്
Widget buildLockedFieldWithApproval({
  required String label,
  required String currentValue,
  required IconData icon,
  required VoidCallback onRequestedChange,
}) {
  return Container(
    margin: const EdgeInsets.only(bottom: 16),
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: Colors.grey.shade100,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.grey.shade300),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, color: const Color(0xFF0F1E36)),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    currentValue,
                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.lock_rounded, size: 18, color: Color(0xFFD4AF37)),
          ],
        ),
        const SizedBox(height: 8),
        const Divider(height: 1),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Expanded(
              child: Text(
                'ഇതിൽ മാറ്റം വരുത്താൻ അഡ്മിൻ അപ്രൂവൽ ആവശ്യമാണ്.',
                style: TextStyle(fontSize: 11, color: Colors.black54, fontStyle: FontStyle.italic),
              ),
            ),
            TextButton.icon(
              onPressed: onRequestedChange,
              icon: const Icon(Icons.edit_note, size: 16),
              label: const Text(
                'അഭ്യർത്ഥിക്കുക',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F1E36)),
              ),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFF0F1E36),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

