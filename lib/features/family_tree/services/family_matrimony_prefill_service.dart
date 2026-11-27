import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../family_tree_constants.dart';
import 'family_date_time_parser.dart';
import 'family_tharavadu_matcher.dart';
import 'family_user_data_mapper.dart';

export 'family_date_time_parser.dart';
export 'family_tharavadu_matcher.dart';
export 'family_user_data_mapper.dart';

/// Form binder callbacks for applying fetched user data
class FamilyPrefillCallbacks {
  final ValueChanged<String>? onGenderChanged;
  final ValueChanged<DateTime>? onDobChanged;
  final ValueChanged<TimeOfDay>? onBirthTimeChanged;
  final ValueChanged<String>? onPhotoUrlChanged;
  final ValueChanged<bool>? onFatherDeceasedChanged;
  final ValueChanged<bool>? onMotherDeceasedChanged;
  final ValueChanged<bool>? onSpouseDeceasedChanged;
  final ValueChanged<bool>? onMarriedChanged;
  final ValueChanged<String>? onRawFatherTharavadu;
  final ValueChanged<String>? onRawMotherTharavadu;
  final ValueChanged<String>? onRawSpouseTharavadu;

  const FamilyPrefillCallbacks({
    this.onGenderChanged,
    this.onDobChanged,
    this.onBirthTimeChanged,
    this.onPhotoUrlChanged,
    this.onFatherDeceasedChanged,
    this.onMotherDeceasedChanged,
    this.onSpouseDeceasedChanged,
    this.onMarriedChanged,
    this.onRawFatherTharavadu,
    this.onRawMotherTharavadu,
    this.onRawSpouseTharavadu,
  });
}

/// Service to fetch and parse existing matrimony registration data for auto-prefilling
class FamilyMatrimonyPrefillService {
  static final collections = [
    'kurichiyar_profiles',
    'profiles',
    'users',
    'ft_members',
  ];

  /// Parses date time from Firestore Timestamp, DateTime or date string
  static DateTime? parseDateTime(dynamic val) =>
      FamilyDateTimeParser.parseDateTime(val);

  /// Parses time from TimeOfDay or 24/12h string
  static TimeOfDay? parseTimeOfDay(dynamic val) =>
      FamilyDateTimeParser.parseTimeOfDay(val);

  /// Matches tharavadu ID from direct ID, clan ID, or name search
  static String? matchTharavaduId(
    dynamic val,
    List<Map<String, dynamic>> tharavaduList,
  ) =>
      FamilyTharavaduMatcher.matchTharavaduId(val, tharavaduList);

  /// Resolves selected IDs from raw user values or mock profile
  static void matchUserSelections({
    required List<Map<String, dynamic>> tharavaduList,
    required String? rawFatherVal,
    required String? rawMotherVal,
    required String? rawSpouseVal,
    required String? currentFatherId,
    required String? currentMotherId,
    required String? currentSpouseId,
    required ValueChanged<String> onFatherMatched,
    required ValueChanged<String> onMotherMatched,
    required ValueChanged<String> onSpouseMatched,
  }) =>
      FamilyTharavaduMatcher.matchUserSelections(
        tharavaduList: tharavaduList,
        rawFatherVal: rawFatherVal,
        rawMotherVal: rawMotherVal,
        rawSpouseVal: rawSpouseVal,
        currentFatherId: currentFatherId,
        currentMotherId: currentMotherId,
        currentSpouseId: currentSpouseId,
        onFatherMatched: onFatherMatched,
        onMotherMatched: onMotherMatched,
        onSpouseMatched: onSpouseMatched,
      );

  /// Initial local fast prefill from widget params, auth credentials, and active mock user
  static void prefillInitialParams({
    String? initialName,
    String? initialEmail,
    String? initialPhotoUrl,
    required TextEditingController nameController,
    required TextEditingController emailController,
    required TextEditingController phoneController,
    required TextEditingController houseController,
    required TextEditingController fatherNameController,
    required TextEditingController motherNameController,
    required ValueChanged<String> onPhotoUrl,
    required ValueChanged<DateTime> onDob,
    required ValueChanged<bool> onFatherDeceased,
    required ValueChanged<bool> onMotherDeceased,
  }) =>
      FamilyUserDataMapper.prefillInitialParams(
        initialName: initialName,
        initialEmail: initialEmail,
        initialPhotoUrl: initialPhotoUrl,
        nameController: nameController,
        emailController: emailController,
        phoneController: phoneController,
        houseController: houseController,
        fatherNameController: fatherNameController,
        motherNameController: motherNameController,
        onPhotoUrl: onPhotoUrl,
        onDob: onDob,
        onFatherDeceased: onFatherDeceased,
        onMotherDeceased: onMotherDeceased,
      );

  /// Maps fetched user profile data to text controllers and invokes state callbacks
  static void applyUserDataToControllers({
    required Map<String, dynamic> data,
    required TextEditingController nameController,
    required TextEditingController nicknameController,
    required TextEditingController emailController,
    required TextEditingController phoneController,
    required TextEditingController houseController,
    required TextEditingController fatherNameController,
    required TextEditingController motherNameController,
    required TextEditingController wifeNameController,
    required TextEditingController wifePhoneController,
    required FamilyPrefillCallbacks callbacks,
  }) =>
      FamilyUserDataMapper.applyUserDataToControllers(
        data: data,
        nameController: nameController,
        nicknameController: nicknameController,
        emailController: emailController,
        phoneController: phoneController,
        houseController: houseController,
        fatherNameController: fatherNameController,
        motherNameController: motherNameController,
        wifeNameController: wifeNameController,
        wifePhoneController: wifePhoneController,
        callbacks: callbacks,
      );

  /// Automatically fetches user's previously submitted matrimony profile data from Firestore
  static Future<Map<String, dynamic>?> fetchExistingMatrimonyData({
    required String? fallbackPhone,
    required String? fallbackEmail,
  }) async {
    try {
      User? user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        try {
          user = await FirebaseAuth.instance
              .authStateChanges()
              .first
              .timeout(const Duration(milliseconds: 1200));
        } catch (_) {}
      }

      final uid = user?.uid ??
          FirebaseAuth.instance.currentUser?.uid ??
          getEffectiveUserId();

      Map<String, dynamic>? userData;

      if (uid != null && uid.isNotEmpty) {
        for (String col in collections) {
          try {
            final doc =
                await FirebaseFirestore.instance.collection(col).doc(uid).get();
            if (doc.exists && doc.data() != null) {
              userData ??= {};
              doc.data()!.forEach((k, v) {
                if (v != null && (v is! String || v.trim().isNotEmpty)) {
                  userData![k] = v;
                }
              });
            }
          } catch (e) {
            debugPrint('Error fetching from $col: $e');
          }
        }
      }

      // Fallback 1: Query by phone
      if (userData == null || userData.isEmpty) {
        final phone = user?.phoneNumber ??
            FirebaseAuth.instance.currentUser?.phoneNumber ??
            getEffectiveUserPhone() ??
            fallbackPhone ??
            '';
        if (phone.isNotEmpty) {
          final digitsOnly = phone.replaceAll(RegExp(r'\D'), '');
          final last10 = digitsOnly.length >= 10
              ? digitsOnly.substring(digitsOnly.length - 10)
              : digitsOnly;
          if (last10.isNotEmpty) {
            for (String col in collections) {
              try {
                final querySnap = await FirebaseFirestore.instance
                    .collection(col)
                    .where('phone', isGreaterThanOrEqualTo: last10)
                    .limit(5)
                    .get();
                for (final doc in querySnap.docs) {
                  final dPhone = (doc.data()['phone'] ??
                          doc.data()['phone_number'] ??
                          doc.data()['phoneNumber'] ??
                          '')
                      .toString()
                      .replaceAll(RegExp(r'\D'), '');
                  if (dPhone.endsWith(last10)) {
                    userData = doc.data();
                    break;
                  }
                }
                if (userData != null && userData.isNotEmpty) break;
              } catch (_) {}
            }
          }
        }
      }

      // Fallback 2: Query by email
      if (userData == null || userData.isEmpty) {
        final email = (user?.email ??
                FirebaseAuth.instance.currentUser?.email ??
                fallbackEmail ??
                '')
            .toLowerCase()
            .trim();
        if (email.isNotEmpty && email.contains('@')) {
          for (String col in collections) {
            try {
              final querySnap = await FirebaseFirestore.instance
                  .collection(col)
                  .where('email', isEqualTo: email)
                  .limit(1)
                  .get();
              if (querySnap.docs.isNotEmpty) {
                userData = querySnap.docs.first.data();
                break;
              }
            } catch (_) {}
          }
        }
      }

      return userData;
    } catch (e) {
      debugPrint('Error fetching existing user data: $e');
      return null;
    }
  }
}
