import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'app_dictionary.dart';

class LocalizationService extends ChangeNotifier {
  static final LocalizationService instance = LocalizationService._internal();

  String _currentLanguage = 'ENGLISH';
  String get currentLanguage => _currentLanguage;

  LocalizationService._internal() {
    _initLanguage();
  }

  Future<void> _initLanguage() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('user_settings')
            .doc(user.uid)
            .get();

        final data = doc.data();
        if (data != null && data['app_language'] != null) {
          _currentLanguage = data['app_language'] as String;
          notifyListeners();
        } else {
          await FirebaseFirestore.instance.collection('user_settings').doc(user.uid).set({
            'user_id': user.uid,
            'app_language': 'ENGLISH',
            'created_at': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      }
    } catch (e) {
      debugPrint('Error initializing language: $e');
    }
  }

  Future<void> setLanguage(String newLanguage) async {
    if (!['ENGLISH', 'MALAYALAM', 'HINDI'].contains(newLanguage)) return;
    if (_currentLanguage == newLanguage) return;

    _currentLanguage = newLanguage;
    notifyListeners();

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        await FirebaseFirestore.instance.collection('user_settings').doc(user.uid).set({
          'user_id': user.uid,
          'app_language': newLanguage,
          'updated_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint('Error updating language in DB: $e');
    }
  }

  String translate(String key) {
    final languageDict =
        appDictionary[_currentLanguage] ?? appDictionary['ENGLISH']!;
    return languageDict[key] ?? key;
  }
}
