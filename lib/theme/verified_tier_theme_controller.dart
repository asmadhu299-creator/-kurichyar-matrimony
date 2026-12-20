import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import '../core/backend/canonical_identity.dart';
import '../core/services/verified_entitlement_registry.dart';
import 'app_theme.dart';

/// Selects a visual tier only from server-origin Firestore documents.
/// Missing, expired, offline, or mismatched records always use the neutral theme.
class VerifiedTierThemeController extends ChangeNotifier
    with WidgetsBindingObserver {
  VerifiedTierThemeController({FirebaseFirestore? firestore})
      : _firestore = firestore {
    WidgetsBinding.instance.addObserver(this);
    if (Firebase.apps.isNotEmpty) {
      _firestore ??= FirebaseFirestore.instance;
      _authSubscription = FirebaseAuth.instance.authStateChanges().listen(
        _refreshForUser,
        onError: (_) => _setTier(VerifiedThemeTier.neutral),
      );
      unawaited(_refreshForUser(FirebaseAuth.instance.currentUser));
    }
  }

  FirebaseFirestore? _firestore;
  StreamSubscription<User?>? _authSubscription;
  User? _activeUser;
  int _generation = 0;
  bool _disposed = false;
  VerifiedThemeTier _tier = VerifiedThemeTier.neutral;

  VerifiedThemeTier get tier => _tier;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshForUser(_activeUser));
    }
  }

  Future<void> _refreshForUser(User? user) async {
    if (_disposed) return;
    _activeUser = user;
    final generation = ++_generation;
    if (user?.email != null) {
      VerifiedEntitlementRegistry.clear(
        CanonicalIdentity.normalizeEmail(user!.email),
      );
    } else if (user == null) {
      VerifiedEntitlementRegistry.clearAll();
    }
    _setTier(VerifiedThemeTier.neutral);

    final email = CanonicalIdentity.normalizeEmail(user?.email);
    if (!CanonicalIdentity.isRealEmail(email)) return;
    final firestore = _firestore;
    if (firestore == null) return;
    final emailUid = CanonicalIdentity.resolveEmailUid(email: email);

    try {
      final profile = await firestore
          .collection('kurichiyar_profiles')
          .doc(emailUid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      if (!_isCurrent(generation) || !profile.exists || profile.data() == null) {
        return;
      }

      final profileData = <String, dynamic>{...profile.data()!, 'id': profile.id};
      if (!CanonicalIdentity.isMainScreenEligibleMap(
        profileData,
        uid: emailUid,
        email: email,
      )) {
        return;
      }

      final entitlement = await firestore
          .collection('subscription_entitlements')
          .doc(emailUid)
          .get(const GetOptions(source: Source.server))
          .timeout(const Duration(seconds: 5));
      if (!_isCurrent(generation) || !entitlement.exists) return;

      final data = entitlement.data();
      if (data == null ||
          CanonicalIdentity.normalizeEmail(data['email_uid']?.toString()) !=
              emailUid ||
          data['status']?.toString().toLowerCase().trim() != 'active' ||
          data['payment_verified'] != true ||
          data['verified_by'] != 'SERVER_PAYMENT_VERIFIER') {
        return;
      }

      final isLifetime = data['is_lifetime_paid'] == true;
      final expiry = _dateTime(data['expires_at']);
      if (!isLifetime && (expiry == null || !expiry.isAfter(DateTime.now()))) {
        return;
      }

      final tierId = data['tier_id']?.toString().toLowerCase().trim();
      final verifiedTier = switch (tierId) {
        'gold' || 'tier1' || 'stealth' => VerifiedThemeTier.gold,
        'diamond' || 'tier2' => VerifiedThemeTier.diamond,
        'platinum' || 'tier3' || 'lifetime' => VerifiedThemeTier.platinum,
        _ => VerifiedThemeTier.neutral,
      };
      if (verifiedTier == VerifiedThemeTier.neutral) return;

      VerifiedEntitlementRegistry.setVerifiedActive(
        emailUid,
        isLifetime ? DateTime.utc(9999, 12, 31) : expiry!,
      );
      if (_isCurrent(generation)) _setTier(verifiedTier);
    } catch (_) {
      if (_isCurrent(generation)) _setTier(VerifiedThemeTier.neutral);
    }
  }

  DateTime? _dateTime(dynamic value) {
    if (value is Timestamp) return value.toDate();
    if (value is DateTime) return value;
    return DateTime.tryParse(value?.toString() ?? '');
  }

  bool _isCurrent(int generation) =>
      !_disposed && generation == _generation;

  void _setTier(VerifiedThemeTier value) {
    if (_disposed || _tier == value) return;
    _tier = value;
    notifyListeners();
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _generation++;
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_authSubscription?.cancel());
    _authSubscription = null;
    super.dispose();
  }
}
