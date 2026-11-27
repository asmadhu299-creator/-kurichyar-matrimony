import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'local_cache_service.dart';

class NetworkSyncEngine {
  static final NetworkSyncEngine instance = NetworkSyncEngine._internal();
  NetworkSyncEngine._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  bool _isOnline = true;

  bool get isOnline => _isOnline;

  Future<void> initialize() async {
    final results = await _connectivity.checkConnectivity();
    _updateStatus(results);

    _subscription = _connectivity.onConnectivityChanged.listen((results) {
      _updateStatus(results);
    });
    debugPrint('NetworkSyncEngine Initialized');
  }

  void _updateStatus(List<ConnectivityResult> results) {
    bool wasOffline = !_isOnline;
    _isOnline = !results.contains(ConnectivityResult.none);

    if (wasOffline && _isOnline) {
      debugPrint('Connectivity restored. Triggering background sync to Firestore...');
      _triggerBackgroundSync();
    }
  }

  Future<void> _triggerBackgroundSync() async {
    try {
      final actions = LocalCacheService.instance.getPendingActions();
      if (actions.isNotEmpty) {
        debugPrint('Syncing ${actions.length} pending actions to Cloud Firestore.');
        
        for (var action in actions) {
          final type = action['type']?.toString() ?? 'unknown';
          final payload = action['payload'];
          
          if (payload is Map<String, dynamic>) {
            // ഫയർസ്റ്റോറിലെ അനുയോജ്യമായ കളക്ഷനിലേക്ക് ആക്ഷൻ സേവ് ചെയ്യുന്നു
            await FirebaseFirestore.instance
                .collection('pending_sync_actions')
                .add({
              'type': type,
              'payload': payload,
              'synced_at': FieldValue.serverTimestamp(),
            });
            debugPrint('Successfully synced action: $type');
          }
        }

        // സിങ്ക് ചെയ്തു കഴിഞ്ഞാൽ ലോക്കൽ ക്യൂ ക്ലിയർ ചെയ്യുന്നു
        await LocalCacheService.instance.clearPendingActions();
      }
    } catch (e) {
      debugPrint('Background sync to Firestore failed: $e');
    }
  }

  void dispose() {
    _subscription?.cancel();
  }
}

// Helper mixin/widget to show offline snackbar
void showOfflineSnackbar(BuildContext context) {
  if (!NetworkSyncEngine.instance.isOnline) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'നിങ്ങൾ ഇപ്പോൾ ഓഫ്‌ലൈനാണ്. ഇന്റർനെറ്റ് ലഭ്യമാകുമ്പോൾ ഡാറ്റ ഓട്ടോമാറ്റിക്കായി സിങ്ക് ആകുന്നതാണ്.',
        ),
        duration: Duration(seconds: 3),
        backgroundColor: Colors.orange,
      ),
    );
  }
}
