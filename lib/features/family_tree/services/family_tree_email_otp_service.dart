import 'dart:convert';
import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/services/email_otp_dispatcher.dart';

/// Helper service for Family Tree Email OTP generation, verification & session logic
class FamilyTreeEmailOtpService {
  static final _firestore = FirebaseFirestore.instance;

  /// Check if email is registered in ft_members or users collection
  static Future<Map<String, dynamic>?> findRegisteredMember(String email) async {
    final clean = email.trim().toLowerCase();
    final ftSnap = await _firestore
        .collection('ft_members')
        .where('email', isEqualTo: clean)
        .limit(1)
        .get();
    if (ftSnap.docs.isNotEmpty) {
      final doc = ftSnap.docs.first;
      final data = Map<String, dynamic>.from(doc.data());
      data['uid'] = doc.id;
      return data;
    }

    final userSnap = await _firestore
        .collection('users')
        .where('email', isEqualTo: clean)
        .limit(1)
        .get();
    if (userSnap.docs.isNotEmpty) {
      final doc = userSnap.docs.first;
      final data = Map<String, dynamic>.from(doc.data());
      data['uid'] = doc.id;
      return data;
    }
    return null;
  }

  /// Generate & dispatch 6-digit numeric OTP to email using EmailOtpDispatcher
  static Future<String?> sendEmailOtp(String email, {BuildContext? context}) async {
    final clean = email.trim().toLowerCase();
    final otp = (100000 + Random().nextInt(900000)).toString();

    final sent = await EmailOtpDispatcher.dispatchOtp(
      context: context,
      email: clean,
      otp: otp,
      subject: 'Kurichiyar Family Tree Login OTP',
    );

    return sent ? otp : null;
  }

  /// Save session data and navigate to Family Tree screen
  static Future<void> saveSessionAndNavigate(
    BuildContext context,
    Map<String, dynamic> memberData,
  ) async {
    final uid = memberData['uid']?.toString() ?? '';
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('ft_is_registered', true);
    await prefs.setString('ft_member_uid', uid);
    await prefs.setString('ft_member_data', jsonEncode(memberData));

    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('ലോഗിൻ വിജയിച്ചു! കുടുംബവൃക്ഷത്തിലേക്ക് സ്വാഗതം.'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 2),
      ),
    );
    Navigator.pushNamedAndRemoveUntil(context, '/family_tree', (_) => false);
  }
}
