import 'dart:async';
import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/feature_toggle_service.dart';
import 'app_config_defaults.dart';

/// Provides real-time application configuration streaming via Firestore `snapshots()`.
/// Cleanly disposes stream subscriptions and skips redundant notifications when values are unchanged.
class AppConfigProvider with ChangeNotifier {
  Map<String, dynamic> visualTheme = Map.from(AppConfigDefaults.defaultVisualTheme);
  Map<String, dynamic> brandAssets = Map.from(AppConfigDefaults.defaultBrandAssets);
  Map<String, dynamic> contactInfo = Map.from(AppConfigDefaults.defaultContactInfo);
  Map<String, dynamic> pricingTiers = Map.from(AppConfigDefaults.defaultPricingTiers);
  Map<String, dynamic> systemSwitches = Map.from(AppConfigDefaults.defaultSystemSwitches);

  bool isLoading = false;
  bool _isDisposed = false;
  String _lastAppliedDigest = '';
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _configSubscription;

  AppConfigProvider() {
    _lastAppliedDigest = _computeConfigDigest();
    _initRealtimeConfigStream();
  }

  String _computeConfigDigest() {
    try {
      return jsonEncode(<String, dynamic>{
        'visual_theme': visualTheme,
        'brand_assets': brandAssets,
        'contact_info': contactInfo,
        'pricing_tiers': pricingTiers,
        'system_switches': systemSwitches,
      });
    } catch (_) {
      return '$visualTheme|$brandAssets|$contactInfo|$pricingTiers|$systemSwitches';
    }
  }

  void _initRealtimeConfigStream() {
    try {
      _configSubscription?.cancel();
      _configSubscription = FirebaseFirestore.instance
          .collection('app_configs')
          .doc(AppConfigDefaults.configDocId)
          .snapshots()
          .listen((doc) {
        if (doc.exists && doc.data() != null) {
          _applyConfigData(doc.data()!);
        } else {
          _fetchFallbackConfig();
        }
      }, onError: (e) {
        debugPrint('[AppConfigProvider] Realtime stream error: $e');
        _fetchFallbackConfig();
      });
    } catch (e) {
      debugPrint('[AppConfigProvider] Init error: $e');
      if (isLoading) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _fetchFallbackConfig() async {
    final wasLoading = isLoading;
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc(AppConfigDefaults.fallbackDocId)
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists && doc.data() != null) {
        _applyConfigData(doc.data()!);
        return;
      }
    } catch (e) {
      debugPrint('[AppConfigProvider] Fallback config error: $e');
    }
    if (_isDisposed) return;
    isLoading = false;
    if (wasLoading) {
      notifyListeners();
    }
  }

  void _applyConfigData(Map<String, dynamic> response) {
    if (_isDisposed) return;
    final wasLoading = isLoading;
    visualTheme = response['visual_theme'] ?? visualTheme;
    brandAssets = response['brand_assets'] ?? brandAssets;
    contactInfo = response['contact_info'] ?? contactInfo;
    pricingTiers = response['pricing_tiers'] ?? pricingTiers;
    systemSwitches = response['system_switches'] ?? systemSwitches;
    isLoading = false;
    final nextDigest = _computeConfigDigest();
    if (wasLoading || nextDigest != _lastAppliedDigest) {
      _lastAppliedDigest = nextDigest;
      notifyListeners();
    }
  }

  Future<void> updateConfig(String column, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance
        .collection('app_configs')
        .doc(AppConfigDefaults.configDocId)
        .set({column: data}, SetOptions(merge: true));
  }

  Color get primaryColor => AppConfigDefaults.parseHexColor(
        visualTheme['primary_color'],
        const Color(0xFF000080),
      );

  Color get accentColor => AppConfigDefaults.parseHexColor(
        visualTheme['accent_color'],
        const Color(0xFFFFC107),
      );

  bool get isMaintenance => systemSwitches['maintenance_mode'] ?? false;
  bool get autoApprove => systemSwitches['auto_approve_profiles'] ?? false;
  bool get isAgentRegEnabled =>
      (systemSwitches['is_agent_reg_enabled'] as bool?) ??
      FeatureToggleService.instance.isAgentRegEnabled;
  bool get isFamilyTreeEnabled =>
      (systemSwitches['is_family_tree_enabled'] as bool?) ??
      FeatureToggleService.instance.isFamilyTreeEnabled;

  @override
  void dispose() {
    _isDisposed = true;
    _configSubscription?.cancel();
    _configSubscription = null;
    super.dispose();
  }
}
