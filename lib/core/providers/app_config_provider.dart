import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import '../services/feature_toggle_service.dart';
import 'app_config_defaults.dart';

/// Provides real-time application configuration streaming via Firestore `snapshots()`.
/// Cleanly disposes stream subscriptions so remote config changes update live in real time.
class AppConfigProvider with ChangeNotifier {
  Map<String, dynamic> visualTheme = Map.from(AppConfigDefaults.defaultVisualTheme);
  Map<String, dynamic> brandAssets = Map.from(AppConfigDefaults.defaultBrandAssets);
  Map<String, dynamic> contactInfo = Map.from(AppConfigDefaults.defaultContactInfo);
  Map<String, dynamic> pricingTiers = Map.from(AppConfigDefaults.defaultPricingTiers);
  Map<String, dynamic> systemSwitches = Map.from(AppConfigDefaults.defaultSystemSwitches);

  bool isLoading = false;
  bool _isDisposed = false;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _configSubscription;

  AppConfigProvider() {
    _initRealtimeConfigStream();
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
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _fetchFallbackConfig() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('app_config')
          .doc(AppConfigDefaults.fallbackDocId)
          .get(const GetOptions(source: Source.serverAndCache));
      if (doc.exists && doc.data() != null) {
        _applyConfigData(doc.data()!);
      }
    } catch (e) {
      debugPrint('[AppConfigProvider] Fallback config error: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  void _applyConfigData(Map<String, dynamic> response) {
    if (_isDisposed) return;
    visualTheme = response['visual_theme'] ?? visualTheme;
    brandAssets = response['brand_assets'] ?? brandAssets;
    contactInfo = response['contact_info'] ?? contactInfo;
    pricingTiers = response['pricing_tiers'] ?? pricingTiers;
    systemSwitches = response['system_switches'] ?? systemSwitches;
    isLoading = false;
    notifyListeners();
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
