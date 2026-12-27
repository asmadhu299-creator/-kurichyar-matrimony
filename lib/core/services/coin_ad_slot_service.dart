import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import '../models/coin_ad_slot_model.dart';

class CoinAdSlotService extends ChangeNotifier {
  static final CoinAdSlotService instance = CoinAdSlotService._internal();
  factory CoinAdSlotService() => instance;
  CoinAdSlotService._internal();

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _slotsSub;

  CoinAdSlot? activeFrontSlot;
  CoinAdSlot? activeBackSlot;
  CoinAdSlot? waitingFrontSlot;
  CoinAdSlot? waitingBackSlot;

  List<CoinAdSlot> allSlotsHistory = [];
  bool isLoading = false;

  void init() {
    if (Firebase.apps.isEmpty) return;
    fetchActiveSlots();
    _subscribeToSlotChanges();
  }

  /// Check if the active slot is free for a given position ('front' | 'back')
  bool isPositionActiveFree(String position) {
    final pos = position.toLowerCase();
    if (pos == 'front') {
      return activeFrontSlot == null || activeFrontSlot!.isExpired;
    } else {
      return activeBackSlot == null || activeBackSlot!.isExpired;
    }
  }

  /// Check if the waiting queue is free for a given position ('front' | 'back')
  bool isPositionWaitingFree(String position) {
    final pos = position.toLowerCase();
    if (pos == 'front') {
      return waitingFrontSlot == null || waitingFrontSlot!.isExpired;
    } else {
      return waitingBackSlot == null || waitingBackSlot!.isExpired;
    }
  }

  /// Check if both active and waiting slots are occupied for a given position ('front' | 'back')
  bool isPositionFullyBooked(String position) {
    return !isPositionActiveFree(position) && !isPositionWaitingFree(position);
  }

  /// Fetches current active and waiting slots from Firestore
  Future<void> fetchActiveSlots() async {
    if (Firebase.apps.isEmpty) return;
    isLoading = true;
    notifyListeners();

    try {
      final now = DateTime.now();
      final nowIso = now.toIso8601String();

      // 1. Auto-promotion logic: Check for expired active slots and promote waiting entries
      await _runAutoPromotion(nowIso);

      // 2. Fetch all recent coin ad slots
      final snap = await _firestore
          .collection('coin_ad_slots')
          .orderBy('created_at', descending: true)
          .get();

      final List<CoinAdSlot> allSlots = [];

      CoinAdSlot? frontActive;
      CoinAdSlot? backActive;
      CoinAdSlot? frontWaiting;
      CoinAdSlot? backWaiting;

      for (var doc in snap.docs) {
        final row = doc.data();
        row['id'] = doc.id;
        final slot = CoinAdSlot.fromMap(row);
        allSlots.add(slot);

        final pos = slot.slotPosition.toLowerCase().trim();
        final statusLower = slot.status.toLowerCase().trim();
        final isActiveStatus =
            statusLower == 'active' || row['is_active'] == true;

        if (isActiveStatus && !slot.isExpired) {
          if (pos == 'front') {
            frontActive ??= slot;
          } else if (pos == 'back') {
            backActive ??= slot;
          } else {
            frontActive ??= slot;
          }
        } else if (statusLower == 'waiting' || statusLower == 'pending') {
          if (pos == 'front' && frontWaiting == null) {
            frontWaiting = slot;
          } else if (pos == 'back' && backWaiting == null) {
            backWaiting = slot;
          }
        }
      }

      // If back active is free but front is set and there's a 2nd active ad, assign to back
      if (backActive == null && allSlots.isNotEmpty) {
        for (var slot in allSlots) {
          if (slot.id != frontActive?.id && slot.isActive) {
            backActive = slot;
            break;
          }
        }
      }

      activeFrontSlot = frontActive;
      activeBackSlot = backActive;
      waitingFrontSlot = frontWaiting;
      waitingBackSlot = backWaiting;
      allSlotsHistory = allSlots.take(20).toList();

      debugPrint(
        '[CoinAdSlotService] Active Front: ${activeFrontSlot?.imageUrl}, Back: ${activeBackSlot?.imageUrl}',
      );
    } catch (e) {
      debugPrint('[CoinAdSlotService] Error fetching coin ad slots: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  /// Automatically marks expired active slots and promotes waiting queue
  Future<void> _runAutoPromotion(String nowIso) async {
    if (Firebase.apps.isEmpty) return;
    try {
      final activeSlots = await _firestore
          .collection('coin_ad_slots')
          .where('status', isEqualTo: 'active')
          .get();

      final expiredActiveDocs = activeSlots.docs.where((doc) {
        final expiresAt = (doc.data()['expires_at'] ?? '').toString();
        return expiresAt.isNotEmpty && expiresAt.compareTo(nowIso) <= 0;
      }).toList();

      for (var doc in expiredActiveDocs) {
        final slot = doc.data();
        final slotId = doc.id;
        final pos = (slot['slot_position'] ?? 'front')
            .toString()
            .toLowerCase()
            .trim();

        // Mark active as expired
        await _firestore
            .collection('coin_ad_slots')
            .doc(slotId)
            .update({'status': 'expired'});

        // Check if there is a waiting slot for this position
        final waitingQueue = await _firestore
            .collection('coin_ad_slots')
            .where('status', whereIn: ['waiting', 'pending'])
            .where('slot_position', isEqualTo: pos)
            .orderBy('created_at', descending: false)
            .limit(1)
            .get();

        if (waitingQueue.docs.isNotEmpty) {
          final waitingDoc = waitingQueue.docs.first;
          final waitingId = waitingDoc.id;
          final promoStart = DateTime.now();
          final promoExpires = promoStart.add(const Duration(days: 7));

          await _firestore
              .collection('coin_ad_slots')
              .doc(waitingId)
              .update({
                'status': 'active',
                'starts_at': promoStart.toIso8601String(),
                'expires_at': promoExpires.toIso8601String(),
              });

          debugPrint(
            '[CoinAdSlotService] Promoted waiting slot $waitingId to ACTIVE for $pos face',
          );
        }
      }
    } catch (e) {
      debugPrint('[CoinAdSlotService] Auto-promotion check note: $e');
    }
  }

  void _subscribeToSlotChanges() {
    if (Firebase.apps.isEmpty) return;
    _slotsSub?.cancel();
    _slotsSub = _firestore
        .collection('coin_ad_slots')
        .snapshots()
        .listen((_) {
      fetchActiveSlots();
    }, onError: (err) {
      debugPrint('[CoinAdSlotService] Slot stream error: $err');
    });
  }

  Future<String> uploadSlotImage(File file, String userId) async {
    final ext = file.path.split('.').last.toLowerCase();
    final fileName =
        'coin_${userId}_${DateTime.now().millisecondsSinceEpoch}.$ext';
    final storagePath = 'coin_slots/$fileName';

    final ref = FirebaseStorage.instance.ref(storagePath);
    await ref.putFile(file);
    return await ref.getDownloadURL();
  }

  /// Books slot as ACTIVE (if free) or WAITING queue (if active busy and queue free)
  Future<({CoinAdSlot slot, bool isQueued})> activateOrQueueCoinSlot({
    required String slotPosition,
    required String userId,
    required String imageUrl,
    required double amountPaid,
    required String paymentId,
    int durationDays = 7,
  }) async {
    final pos = slotPosition.toLowerCase();
    final activeFree = isPositionActiveFree(pos);
    final waitingFree = isPositionWaitingFree(pos);

    if (!activeFree && !waitingFree) {
      throw Exception('ഈ സ്ലോട്ടുകൾ പൂർണ്ണമായി ബുക്ക് ചെയ്തിരിക്കുന്നു.');
    }

    final now = DateTime.now();
    DateTime startsAt = now;
    DateTime expiresAt = now.add(Duration(days: durationDays));
    String status = 'active';

    if (!activeFree) {
      final currentActive = (pos == 'front') ? activeFrontSlot : activeBackSlot;
      startsAt = currentActive?.expiresAt ?? now;
      expiresAt = startsAt.add(Duration(days: durationDays));
      status = 'pending';
    }

    final row = {
      'slot_position': pos,
      'user_id': userId,
      'image_url': imageUrl,
      'amount_paid': amountPaid,
      'duration_days': durationDays,
      'starts_at': startsAt.toIso8601String(),
      'expires_at': expiresAt.toIso8601String(),
      'status': status.toLowerCase().trim(),
      'payment_id': paymentId,
      'created_at': now.toIso8601String(),
    };

    final docRef = await _firestore.collection('coin_ad_slots').add(row);
    final snap = await docRef.get();
    final data = snap.data() ?? row;
    data['id'] = snap.id;
    final newSlot = CoinAdSlot.fromMap(data);

    await fetchActiveSlots();
    return (
      slot: newSlot,
      isQueued: status == 'pending' || status == 'waiting',
    );
  }

  // Backwards compatibility alias
  Future<CoinAdSlot> activateCoinSlot({
    required String slotPosition,
    required String userId,
    required String imageUrl,
    required double amountPaid,
    required String paymentId,
    int durationDays = 7,
  }) async {
    final res = await activateOrQueueCoinSlot(
      slotPosition: slotPosition,
      userId: userId,
      imageUrl: imageUrl,
      amountPaid: amountPaid,
      paymentId: paymentId,
      durationDays: durationDays,
    );
    return res.slot;
  }

  Future<void> adminOverrideSlot(String slotId, String newStatus) async {
    try {
      await _firestore
          .collection('coin_ad_slots')
          .doc(slotId)
          .update({'status': newStatus.toLowerCase().trim()});

      await fetchActiveSlots();
    } catch (e) {
      debugPrint('Error overriding coin slot: $e');
      rethrow;
    }
  }

  @override
  void dispose() {
    _slotsSub?.cancel();
    super.dispose();
  }
}
