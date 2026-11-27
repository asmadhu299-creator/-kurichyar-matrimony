import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kurichiyar_matrimony/core/services/firebase_auth_service.dart';

/// Service handling OTP verification, Firestore operations, and local caching
/// for User Family Tree Registration.
class UserFamilyTreeService {
  UserFamilyTreeService._();
  static final UserFamilyTreeService instance = UserFamilyTreeService._();

  /// Normalizes and returns a valid Firebase UID string.
  /// Falls back to current logged-in user if input is null or empty.
  static String toValidFirebaseUid(String? userId) {
    return FirebaseAuthService.toValidFirebaseUid(userId);
  }

  /// Standardizes a phone number to a clean 10-digit numeric string.
  static String sanitizePhoneNumber(String phone) {
    var cleaned = phone.replaceAll(RegExp(r'\D'), '');
    if (cleaned.length > 10 && cleaned.startsWith('91')) {
      cleaned = cleaned.substring(2);
    }
    return cleaned.trim();
  }

  /// Checks whether user has already submitted registration.
  /// Returns a map with submission status, member data, and prefill phone.
  Future<Map<String, dynamic>> checkUserStatus(String userId) async {
    final effectiveUid = FirebaseAuthService.toValidFirebaseUid(userId);
    final prefs = await SharedPreferences.getInstance();
    final localSubmitted = prefs.getBool('ft_submitted_$effectiveUid') ?? false;

    // Check Firestore ft_members first
    final doc = await FirebaseFirestore.instance
        .collection('ft_members')
        .doc(effectiveUid)
        .get();

    if (doc.exists && doc.data() != null) {
      final data = doc.data()!;
      return {
        'userData': data,
        'hasSubmitted': (data['is_registered'] == true) || localSubmitted,
        'initialPhone': null,
      };
    }

    // Fallback: If locally submitted and offline, attempt to restore from cache
    Map<String, dynamic>? cachedData;
    if (localSubmitted) {
      final cachedStr = prefs.getString('ft_member_data');
      if (cachedStr != null && cachedStr.isNotEmpty) {
        try {
          cachedData = jsonDecode(cachedStr) as Map<String, dynamic>?;
        } catch (_) {}
      }
    }

    if (cachedData != null) {
      return {
        'userData': cachedData,
        'hasSubmitted': true,
        'initialPhone': null,
      };
    }

    // Fetch phone from users collection or current Firebase auth profile
    final userDoc = await FirebaseFirestore.instance
        .collection('users')
        .doc(effectiveUid)
        .get();

    String? userPhone = userDoc.data()?['phone'] ??
        FirebaseAuth.instance.currentUser?.phoneNumber;

    String? sanitizedPhone;
    if (userPhone != null && userPhone.isNotEmpty) {
      sanitizedPhone = sanitizePhoneNumber(userPhone);
    }

    return {
      'userData': null,
      'hasSubmitted': localSubmitted,
      'initialPhone': sanitizedPhone,
    };
  }

  /// Generates a random 6-digit OTP, saves it to Firestore, and returns it.
  Future<String> sendPhoneOtp(String rawPhone) async {
    final cleanPhone = sanitizePhoneNumber(rawPhone);
    final otp = (100000 + (DateTime.now().millisecondsSinceEpoch % 900000)).toString();

    await FirebaseFirestore.instance
        .collection('phone_verifications')
        .doc(cleanPhone)
        .set({
      'phone': cleanPhone,
      'otp': otp,
      'created_at': FieldValue.serverTimestamp(),
    });

    return otp;
  }

  /// Verifies entered OTP against Firestore records or fallback generated OTP.
  Future<bool> verifyPhoneOtp({
    required String rawPhone,
    required String enteredOtp,
    String? fallbackOtp,
  }) async {
    final cleanPhone = sanitizePhoneNumber(rawPhone);
    final doc = await FirebaseFirestore.instance
        .collection('phone_verifications')
        .doc(cleanPhone)
        .get();

    final serverOtp = doc.data()?['otp']?.toString() ?? fallbackOtp;
    return enteredOtp == serverOtp;
  }

  /// Submits family tree registration data once and caches locally.
  Future<Map<String, dynamic>> submitMemberData({
    required String userId,
    required String name,
    required String tharavadu,
    required String phone,
    required List<String> bandhuList,
    required List<String> panthiList,
  }) async {
    final effectiveUid = FirebaseAuthService.toValidFirebaseUid(userId);
    final cleanPhone = sanitizePhoneNumber(phone);

    final payload = {
      'fullName': name,
      'full_name': name,
      'tharavadu': tharavadu,
      'phone': cleanPhone.isNotEmpty ? cleanPhone : phone.trim(),
      'bandhu_list': bandhuList,
      'panthi_list': panthiList,
      'is_registered': true,
      'submitted_at': FieldValue.serverTimestamp(),
    };

    await FirebaseFirestore.instance
        .collection('ft_members')
        .doc(effectiveUid)
        .set(payload, SetOptions(merge: true));

    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ft_submitted_$effectiveUid', true);
    await prefs.setString('ft_member_data', jsonEncode(payload));

    return payload;
  }
}
