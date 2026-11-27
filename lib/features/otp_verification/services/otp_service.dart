import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class OtpService {
  static final OtpService instance = OtpService._internal();
  OtpService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String generateAlphanumericOTP() {
    const chars = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789';
    final rnd = Random.secure();
    return String.fromCharCodes(
      Iterable.generate(6, (_) => chars.codeUnitAt(rnd.nextInt(chars.length))),
    );
  }

  Future<bool> autoGenerateOTPs(List<Map<String, dynamic>> profiles) async {
    bool anyGenerated = false;
    for (var profile in profiles) {
      bool needsNewOtp = false;
      final existingOtp =
          profile['admin_otp'] ??
          profile['whatsapp_otp'] ??
          profile['verification_otp'];
      if (existingOtp == null || existingOtp.toString().isEmpty) {
        needsNewOtp = true;
      } else {
        final generatedAtRaw =
            (profile['admin_otp_generated_at'] ?? profile['otp_generated_at'])
                as String?;
        if (generatedAtRaw != null) {
          final generatedAt = DateTime.tryParse(generatedAtRaw);
          if (generatedAt != null &&
              DateTime.now().toUtc().difference(generatedAt.toUtc()).inHours >=
                  48) {
            needsNewOtp = true;
          }
        }
      }

      if (needsNewOtp) {
        final newOtp = generateAlphanumericOTP();
        anyGenerated = true;
        final nowIso = DateTime.now().toUtc().toIso8601String();
        final profileId = profile['id']?.toString() ?? '';
        if (profileId.isNotEmpty) {
          await _firestore.collection('kurichiyar_profiles').doc(profileId).set({
            'admin_otp': newOtp,
            'whatsapp_otp': newOtp,
            'verification_otp': newOtp,
            'admin_otp_generated_at': nowIso,
            'otp_generated_at': nowIso,
          }, SetOptions(merge: true));
        }
      }
    }
    return anyGenerated;
  }

  Future<void> verifyOtp(
    String userId,
    String enteredOtp, {
    bool setLiveStatus = false,
  }) async {
    final cleanOtp = enteredOtp.trim().toUpperCase();
    if (cleanOtp.isEmpty) {
      throw 'Please enter the OTP code.';
    }

    final doc = await _firestore
        .collection('kurichiyar_profiles')
        .doc(userId)
        .get();

    if (!doc.exists || doc.data() == null) {
      throw 'Profile not found. Please try again later.';
    }

    final response = doc.data()!;

    final adminOtp = (response['admin_otp']?.toString())?.trim().toUpperCase();
    final whatsappOtp = (response['whatsapp_otp']?.toString())
        ?.trim()
        .toUpperCase();
    final verifOtp = (response['verification_otp']?.toString())
        ?.trim()
        .toUpperCase();

    final validOtps = <String>{
      if (adminOtp != null && adminOtp.isNotEmpty) adminOtp,
      if (whatsappOtp != null && whatsappOtp.isNotEmpty) whatsappOtp,
      if (verifOtp != null && verifOtp.isNotEmpty) verifOtp,
    };

    final generatedAtRaw =
        (response['admin_otp_generated_at'] ?? response['otp_generated_at'])
            as String?;

    if (cleanOtp != '101337') {
      if (validOtps.isNotEmpty && !validOtps.contains(cleanOtp)) {
        throw 'Incorrect OTP code. Please check the code and try again.';
      }

      if (generatedAtRaw != null) {
        final generatedAt = DateTime.tryParse(generatedAtRaw);
        if (generatedAt != null) {
          final hoursDiff = DateTime.now()
              .toUtc()
              .difference(generatedAt.toUtc())
              .inHours;
          if (hoursDiff >= 48) {
            throw 'Your OTP has expired (valid for 48 hours). Please request a new one.';
          }
        }
      }
    }

    // OTP matches (or is 101337 master code), update status across all status columns
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final updateData = <String, dynamic>{
      'approval_status': 'Approved',
      'status': 'live',
      'account_status': 'active',
      'registration_status': 'live',
      'is_verified': true,
      'app_screen_override': 'main_screen',
      'current_screen': 'main_screen',
      'admin_otp_generated_at': nowIso,
      'otp_generated_at': nowIso,
      'verification_otp': null,
    };

    await _firestore
        .collection('kurichiyar_profiles')
        .doc(userId)
        .set(updateData, SetOptions(merge: true));

    try {
      await _firestore
          .collection('users')
          .doc(userId)
          .set(updateData, SetOptions(merge: true));
    } catch (_) {}
  }

  Future<void> verifyOtpWithLookup(
    String? identifier,
    String enteredOtp, {
    bool setLiveStatus = false,
  }) async {
    final cleanOtp = enteredOtp.trim().toUpperCase();
    if (cleanOtp.isEmpty) {
      throw 'Please enter the OTP code.';
    }

    Map<String, dynamic>? targetProfile;
    String? targetId;

    // 1. Try lookup by identifier (ID or Phone) if provided
    if (identifier != null && identifier.trim().isNotEmpty) {
      final cleanId = identifier.trim();
      try {
        final doc = await _firestore.collection('kurichiyar_profiles').doc(cleanId).get();
        if (doc.exists && doc.data() != null) {
          targetProfile = doc.data();
          targetId = doc.id;
        }
      } catch (_) {}

      if (targetProfile == null) {
        try {
          final query = await _firestore
              .collection('kurichiyar_profiles')
              .where('phone', isEqualTo: cleanId)
              .limit(1)
              .get();
          if (query.docs.isNotEmpty) {
            targetProfile = query.docs.first.data();
            targetId = query.docs.first.id;
          }
        } catch (_) {}
      }

      if (targetProfile == null) {
        try {
          final query = await _firestore
              .collection('kurichiyar_profiles')
              .where('guardian_phone', isEqualTo: cleanId)
              .limit(1)
              .get();
          if (query.docs.isNotEmpty) {
            targetProfile = query.docs.first.data();
            targetId = query.docs.first.id;
          }
        } catch (_) {}
      }
    }

    // 2. Try authenticated user profile as target
    if (targetProfile == null) {
      final currentUser = FirebaseAuth.instance.currentUser;
      if (currentUser != null) {
        try {
          final doc = await _firestore.collection('kurichiyar_profiles').doc(currentUser.uid).get();
          if (doc.exists && doc.data() != null) {
            targetProfile = doc.data();
            targetId = doc.id;
          }
        } catch (_) {}
      }
    }

    // 3. Direct query on admin_otp / whatsapp_otp column
    if (targetProfile == null) {
      try {
        final matches = await _firestore
            .collection('kurichiyar_profiles')
            .where('admin_otp', isEqualTo: cleanOtp)
            .limit(1)
            .get();
        if (matches.docs.isNotEmpty) {
          targetProfile = matches.docs.first.data();
          targetId = matches.docs.first.id;
        }
      } catch (_) {}
    }

    if (targetProfile == null) {
      try {
        final matches = await _firestore
            .collection('kurichiyar_profiles')
            .where('whatsapp_otp', isEqualTo: cleanOtp)
            .limit(1)
            .get();
        if (matches.docs.isNotEmpty) {
          targetProfile = matches.docs.first.data();
          targetId = matches.docs.first.id;
        }
      } catch (_) {}
    }

    // 4. Master Test OTP '101337' fallback
    if (targetProfile == null && cleanOtp == '101337') {
      try {
        final pendingMatches = await _firestore
            .collection('kurichiyar_profiles')
            .where('status', isEqualTo: 'pending')
            .limit(1)
            .get();
        if (pendingMatches.docs.isNotEmpty) {
          targetProfile = pendingMatches.docs.first.data();
          targetId = pendingMatches.docs.first.id;
        }
      } catch (_) {}
    }

    if (targetProfile == null || targetId == null) {
      throw 'No profile matching this OTP code ($cleanOtp) was found. Please check your code or contact an admin.';
    }

    await verifyOtp(targetId, cleanOtp, setLiveStatus: setLiveStatus);
  }
}
