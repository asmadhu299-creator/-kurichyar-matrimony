import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import '../config/family_tree_feature_config.dart';

/// 🎛️ ഫീച്ചർ ടോഗിൾ സർവീസ് (Feature Toggle & Remote Config Service)
/// ആപ്പ് ഫീച്ചറുകൾ അഡ്മിൻ പാനലിൽ നിന്ന് തത്സമയം പ്രവർത്തനക്ഷമമാക്കാനും
/// പ്രവർത്തനരഹിതമാക്കാനും (Coming Soon / ഉടൻ വരുന്നു) സഹായിക്കുന്നു.
class FeatureToggleService extends ChangeNotifier {
  FeatureToggleService._();
  static final FeatureToggleService _instance = FeatureToggleService._();
  static FeatureToggleService get instance => _instance;

  // Key Constants
  static const String keyAgentRegEnabled = 'is_agent_reg_enabled';
  static const String keyFamilyTreeEnabled = 'is_family_tree_enabled';

  static const List<String> agentRegKeys = [
    'is_agent_reg_enabled',
    'agent_registration_enabled',
    'agent_reg_enabled',
    'isAgentRegEnabled',
    'agent_enabled',
  ];

  static const List<String> familyTreeKeys = [
    'is_family_tree_enabled',
    'family_tree_enabled',
    'isFamilyTreeEnabled',
    'familyTree',
  ];

  // Master toggles: Enabled to dynamically honor Firestore admin feature toggles in real time
  static const bool kMasterFamilyTreeEnabled = true;
  static const bool kMasterAgentRegEnabled = true;

  // In-memory state (defaults to false while feature is undergoing maintenance)
  bool _isAgentRegEnabled = false;
  bool _isFamilyTreeEnabled = false;

  // Test overrides (used by unit and widget tests)
  final Map<String, bool> _testOverrides = {};

  // Stream controller for StreamBuilder subscribers
  final StreamController<Map<String, bool>> _flagsController =
      StreamController<Map<String, bool>>.broadcast();

  Stream<Map<String, bool>> get flagsStream => _flagsController.stream;

  StreamSubscription? _systemSettingsSub;
  StreamSubscription? _appConfigsSub;
  StreamSubscription? _adminSettingsSub;

  /// ഏജന്റ് രജിസ്ട്രേഷൻ / ലോഗിൻ പ്രവർത്തനക്ഷമമാണോ
  bool get isAgentRegEnabled {
    if (_testOverrides.containsKey(keyAgentRegEnabled)) {
      return _testOverrides[keyAgentRegEnabled]!;
    }
    if (!kMasterAgentRegEnabled) {
      return false;
    }
    return _isAgentRegEnabled;
  }

  /// കുടുംബമാല (Family Tree) പ്രവർത്തനക്ഷമമാണോ
  bool get isFamilyTreeEnabled {
    if (_testOverrides.containsKey(keyFamilyTreeEnabled)) {
      return _testOverrides[keyFamilyTreeEnabled]!;
    }
    if (!FamilyTreeFeatureConfig.isEnabled) {
      return false;
    }
    return _isFamilyTreeEnabled;
  }

  /// ഏതെങ്കിലും ഫീച്ചർ കീ പ്രകാരം പരിശോധിക്കുന്നു
  bool isFeatureEnabled(String key, {bool defaultValue = true}) {
    if (_testOverrides.containsKey(key)) {
      return _testOverrides[key]!;
    }
    if (agentRegKeys.contains(key)) return isAgentRegEnabled;
    if (familyTreeKeys.contains(key)) return isFamilyTreeEnabled;
    return defaultValue;
  }

  /// ടെസ്റ്റിംഗിനായുള്ള ഓവർറൈഡ് സെറ്റ് ചെയ്യുക
  void setFeatureOverride(String key, bool? value) {
    if (value == null) {
      _testOverrides.remove(key);
    } else {
      _testOverrides[key] = value;
    }
    _emitCurrentState();
    notifyListeners();
  }

  /// എല്ലാ ടെസ്റ്റ് ഓവർറൈഡുകളും നീക്കം ചെയ്യുക
  void clearTestOverrides() {
    _testOverrides.clear();
    _emitCurrentState();
    notifyListeners();
  }

  /// ആപ്പ് ആരംഭിക്കുമ്പോൾ ഫീച്ചർ ഫ്ലാഗുകൾ ഫയർസ്റ്റോറിൽ നിന്നും റിമോട്ട് കോൺഫിഗിൽ നിന്നും ലോഡ് ചെയ്യുന്നു
  Future<void> initialize() async {
    if (Firebase.apps.isEmpty) {
      debugPrint('FeatureToggleService: Firebase not initialized, using defaults');
      return;
    }

    try {
      final firestore = FirebaseFirestore.instance;

      // 0. ഫയർസ്റ്റോർ admin_settings / feature_flags പരിശോധിക്കുന്നു
      try {
        final doc0 = await firestore
            .collection('admin_settings')
            .doc('feature_flags')
            .get()
            .timeout(const Duration(seconds: 3));
        if (doc0.exists && doc0.data() != null) {
          _applyDocumentData(doc0.data()!);
        }
      } catch (_) {}

      // 1. ഫയർസ്റ്റോർ system_settings / feature_toggles പരിശോധിക്കുന്നു
      try {
        final doc1 = await firestore
            .collection('system_settings')
            .doc('feature_toggles')
            .get()
            .timeout(const Duration(seconds: 3));
        if (doc1.exists && doc1.data() != null) {
          _applyDocumentData(doc1.data()!);
        }
      } catch (_) {}

      // 2. ഫയർസ്റ്റോർ app_configs / global പരിശോധിക്കുന്നു
      try {
        final doc2 = await firestore
            .collection('app_configs')
            .doc('global')
            .get()
            .timeout(const Duration(seconds: 3));
        if (doc2.exists && doc2.data() != null) {
          _applyDocumentData(doc2.data()!);
        }
      } catch (_) {}

      // 3. ഫയർസ്റ്റോർ system_settings / global_features_config പരിശോധിക്കുന്നു
      try {
        final doc3 = await firestore
            .collection('system_settings')
            .doc('global_features_config')
            .get()
            .timeout(const Duration(seconds: 3));
        if (doc3.exists && doc3.data() != null) {
          _applyDocumentData(doc3.data()!);
        }
      } catch (_) {}

      // 4. ഫയർബേസ് റിമോട്ട് കോൺഫിഗ് ഉണ്ടെങ്കിൽ പരിശോധിക്കുന്നു
      try {
        final remoteConfig = FirebaseRemoteConfig.instance;
        if (remoteConfig.lastFetchStatus != RemoteConfigFetchStatus.noFetchYet) {
          final rcAgent = remoteConfig.getBool(keyAgentRegEnabled);
          final rcFamily = remoteConfig.getBool(keyFamilyTreeEnabled);
          if (remoteConfig.getAll().containsKey(keyAgentRegEnabled)) {
            _isAgentRegEnabled = rcAgent;
          }
          if (remoteConfig.getAll().containsKey(keyFamilyTreeEnabled)) {
            _isFamilyTreeEnabled = rcFamily;
          }
        }
      } catch (rcError) {
        debugPrint('FeatureToggleService: RemoteConfig check note: $rcError');
      }

      _emitCurrentState();
      notifyListeners();
    } catch (e) {
      debugPrint('FeatureToggleService: Error loading settings: $e');
    }
  }

  /// തത്സമയ അപ്‌ഡേറ്റുകൾ സബ്‌സ്‌ക്രൈബ് ചെയ്യുന്നു (Realtime Stream Listener)
  void initRealtimeListener() {
    if (Firebase.apps.isEmpty) return;

    _systemSettingsSub?.cancel();
    _appConfigsSub?.cancel();
    _adminSettingsSub?.cancel();

    try {
      final firestore = FirebaseFirestore.instance;

      _adminSettingsSub = firestore
          .collection('admin_settings')
          .doc('feature_flags')
          .snapshots()
          .listen(
            (snap) {
              if (snap.exists && snap.data() != null) {
                _applyDocumentData(snap.data()!);
                _emitCurrentState();
                notifyListeners();
              }
            },
            onError: (err) {
              debugPrint('FeatureToggleService: admin_settings stream error: $err');
            },
          );

      _systemSettingsSub = firestore
          .collection('system_settings')
          .doc('feature_toggles')
          .snapshots()
          .listen(
            (snap) {
              if (snap.exists && snap.data() != null) {
                _applyDocumentData(snap.data()!);
                _emitCurrentState();
                notifyListeners();
              }
            },
            onError: (err) {
              debugPrint('FeatureToggleService: feature_toggles stream error: $err');
            },
          );

      _appConfigsSub = firestore
          .collection('app_configs')
          .doc('global')
          .snapshots()
          .listen(
            (snap) {
              if (snap.exists && snap.data() != null) {
                _applyDocumentData(snap.data()!);
                _emitCurrentState();
                notifyListeners();
              }
            },
            onError: (err) {
              debugPrint('FeatureToggleService: app_configs stream error: $err');
            },
          );
    } catch (e) {
      debugPrint('FeatureToggleService: Failed to init realtime listeners: $e');
    }
  }

  void _applyDocumentData(Map<String, dynamic> data) {
    bool? agentFlag;
    bool? familyFlag;

    // Direct root keys
    for (final k in agentRegKeys) {
      if (data.containsKey(k)) {
        agentFlag = _parseBool(data[k]);
        break;
      }
    }
    for (final k in familyTreeKeys) {
      if (data.containsKey(k)) {
        familyFlag = _parseBool(data[k]);
        break;
      }
    }

    // Nested under system_switches or features
    if (data['system_switches'] is Map) {
      final nested = data['system_switches'] as Map;
      for (final k in agentRegKeys) {
        if (nested.containsKey(k)) {
          agentFlag = _parseBool(nested[k]);
          break;
        }
      }
      for (final k in familyTreeKeys) {
        if (nested.containsKey(k)) {
          familyFlag = _parseBool(nested[k]);
          break;
        }
      }
    }

    if (data['features'] is Map) {
      final nested = data['features'] as Map;
      for (final k in agentRegKeys) {
        if (nested.containsKey(k)) {
          agentFlag = _parseBool(nested[k]);
          break;
        }
      }
      for (final k in familyTreeKeys) {
        if (nested.containsKey(k)) {
          familyFlag = _parseBool(nested[k]);
          break;
        }
      }
    }

    // Encoded JSON in 'value' or 'config_data'
    if (data['value'] is String) {
      try {
        final decoded = jsonDecode(data['value'] as String);
        if (decoded is List) {
          for (final item in decoded) {
            if (item is Map) {
              final id = item['id']?.toString() ?? '';
              if (agentRegKeys.contains(id)) agentFlag = _parseBool(item['enabled']);
              if (familyTreeKeys.contains(id)) familyFlag = _parseBool(item['enabled']);
            }
          }
        }
      } catch (_) {}
    }

    if (agentFlag != null) _isAgentRegEnabled = agentFlag;
    if (familyFlag != null) _isFamilyTreeEnabled = familyFlag;
  }

  bool _parseBool(dynamic val) {
    if (val is bool) return val;
    if (val is num) return val != 0;
    if (val is String) {
      final s = val.trim().toLowerCase();
      if (s == 'false' || s == '0' || s == 'disabled' || s == 'off') return false;
      if (s == 'true' || s == '1' || s == 'enabled' || s == 'on') return true;
    }
    return true;
  }

  void _emitCurrentState() {
    if (!_flagsController.isClosed) {
      _flagsController.add({
        keyAgentRegEnabled: isAgentRegEnabled,
        keyFamilyTreeEnabled: isFamilyTreeEnabled,
      });
    }
  }

  /// ⏳ "Coming Soon" (ഉടൻ വരുന്നു) പോപ്പ്അപ്പ് / സ്നാക്ക്ബാർ പ്രദർശിപ്പിക്കുന്നു
  static void showComingSoon(
    BuildContext context, {
    String? featureName,
    bool preferAlert = false,
  }) {
    final title = (featureName != null && featureName.trim().isNotEmpty)
        ? featureName
        : 'ഈ സേവനം';

    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger != null && !preferAlert) {
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Row(
            children: [
              const Icon(Icons.hourglass_top_rounded, color: Color(0xFFF7D070), size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'ഉടൻ വരുന്നു (Coming Soon): $title ഉടൻ ലഭ്യമാകുന്നതാണ്.',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                    fontSize: 13,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: const Color(0xFF0F1E36),
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 3),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Color(0xFFF7D070), width: 1.2),
          ),
        ),
      );
    } else {
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          backgroundColor: const Color(0xFF0F1E36),
          title: const Row(
            children: [
              Icon(Icons.hourglass_top_rounded, color: Color(0xFFF7D070)),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'ഉടൻ വരുന്നു (Coming Soon)',
                  style: TextStyle(
                    color: Color(0xFFF7D070),
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          content: Text(
            '$title ഉടൻ ലഭ്യമാകുന്നതാണ്. കൂടുതൽ വിവരങ്ങൾക്ക് കാത്തിരിക്കുക.',
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogCtx).pop(),
              child: const Text(
                'ശരി (OK)',
                style: TextStyle(
                  color: Color(0xFFF7D070),
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      );
    }
  }

  /// അലേർട്ട് ഡയലോഗ് മോഡിൽ "Coming Soon" കാണിക്കുന്നു
  static void showComingSoonDialog(
    BuildContext context, {
    String? featureName,
  }) {
    showComingSoon(context, featureName: featureName, preferAlert: true);
  }

  @override
  void dispose() {
    _adminSettingsSub?.cancel();
    _systemSettingsSub?.cancel();
    _appConfigsSub?.cancel();
    _flagsController.close();
    super.dispose();
  }
}

