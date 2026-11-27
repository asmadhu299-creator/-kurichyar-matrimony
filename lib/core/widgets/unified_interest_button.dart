import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import '../models/user_profile.dart';
import '../services/interest_backend_service.dart';
import 'interest_button/incoming_interest_actions_row.dart';
import 'interest_button/confirm_interest_button.dart';
import 'interest_button/interest_status_badge.dart';
import 'interest_button/default_interest_button.dart';

enum InterestStatus { none, iSent, theySent, mutual, rejected }

class UnifiedInterestButton extends StatefulWidget {
  final UserProfile targetProfile;
  final Function(InterestStatus newStatus)? onStateChanged;
  final bool fullWidth;
  final EdgeInsetsGeometry? padding;

  const UnifiedInterestButton({
    super.key,
    required this.targetProfile,
    this.onStateChanged,
    this.fullWidth = true,
    this.padding,
  });

  @override
  State<UnifiedInterestButton> createState() => _UnifiedInterestButtonState();
}

class _UnifiedInterestButtonState extends State<UnifiedInterestButton> {
  static final Map<String, InterestStatus> _interestStatusCache = {};

  bool _loading = true;
  bool _isProcessing = false;
  InterestStatus _status = InterestStatus.none;
  bool _isConfirmingInterest = false;
  Timer? _confirmResetTimer;
  StreamSubscription? _sub1;
  StreamSubscription? _sub2;
  List<Map<String, dynamic>> _sentDocs = [];
  List<Map<String, dynamic>> _receivedDocs = [];

  @override
  void initState() {
    super.initState();
    final currentUserId = InterestBackendService.resolveCurrentUserId();
    if (currentUserId != null) {
      final cacheKey = '${currentUserId}_${widget.targetProfile.id}';
      if (_interestStatusCache.containsKey(cacheKey)) {
        _status = _interestStatusCache[cacheKey]!;
        _loading = false;
      }
    }
    _subscribeRealtime();
  }

  void _subscribeRealtime() {
    try {
      if (Firebase.apps.isEmpty) return;
    } catch (_) {
      return;
    }
    final currentUserId = InterestBackendService.resolveCurrentUserId();
    if (currentUserId == null) return;
    final String uid = currentUserId;
    final targetId = widget.targetProfile.id;

    _sub1?.cancel();
    _sub1 = FirebaseFirestore.instance
        .collection('profile_interests')
        .where('sender_id', isEqualTo: uid)
        .where('receiver_id', isEqualTo: targetId)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      _sentDocs = snap.docs.map((d) => d.data()).toList();
      _parseAndApplyInterestStatus(uid, targetId);
    });

    _sub2?.cancel();
    _sub2 = FirebaseFirestore.instance
        .collection('profile_interests')
        .where('sender_id', isEqualTo: targetId)
        .where('receiver_id', isEqualTo: uid)
        .snapshots()
        .listen((snap) {
      if (!mounted) return;
      _receivedDocs = snap.docs.map((d) => d.data()).toList();
      _parseAndApplyInterestStatus(uid, targetId);
    });
  }

  Future<void> _parseAndApplyInterestStatus(String currentUserId, String targetId) async {
    InterestStatus determinedStatus = InterestStatus.none;

    bool meSentPending = false;
    bool targetSentPending = false;
    bool isMutual = false;
    bool isRejected = false;

    for (var data in _sentDocs) {
      final st = data['status']?.toString().toLowerCase();
      if (st == 'mutual_accepted') {
        isMutual = true;
      } else if (st == 'pending') {
        meSentPending = true;
      } else if (st == 'rejected') {
        isRejected = true;
      }
    }

    for (var data in _receivedDocs) {
      final st = data['status']?.toString().toLowerCase();
      if (st == 'mutual_accepted') {
        isMutual = true;
      } else if (st == 'pending') {
        targetSentPending = true;
      } else if (st == 'rejected') {
        isRejected = true;
      }
    }

    if (!isMutual && !meSentPending && !targetSentPending && !isRejected) {
      final sb = await InterestBackendService.querySupabaseInterest(
        currentUserId: currentUserId,
        targetId: targetId,
      );
      if (sb.found) {
        if (sb.status == 'mutual_accepted') {
          isMutual = true;
        } else if (sb.status == 'pending') {
          if (sb.senderId == targetId && sb.receiverId == currentUserId) {
            targetSentPending = true;
          } else if (sb.senderId == currentUserId && sb.receiverId == targetId) {
            meSentPending = true;
          }
        } else if (sb.status == 'rejected') {
          isRejected = true;
        }
      }
    }

    if (meSentPending && targetSentPending) {
      isMutual = true;
    }

    if (isMutual) {
      determinedStatus = InterestStatus.mutual;
    } else if (targetSentPending) {
      determinedStatus = InterestStatus.theySent;
    } else if (meSentPending) {
      determinedStatus = InterestStatus.iSent;
    } else if (isRejected) {
      determinedStatus = InterestStatus.rejected;
    } else {
      determinedStatus = InterestStatus.none;
    }

    final cacheKey = '${currentUserId}_$targetId';
    _interestStatusCache[cacheKey] = determinedStatus;

    if (mounted) {
      setState(() {
        _status = determinedStatus;
        _loading = false;
      });
    }
  }

  @override
  void didUpdateWidget(covariant UnifiedInterestButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.targetProfile.id != widget.targetProfile.id) {
      _isConfirmingInterest = false;
      _sentDocs.clear();
      _receivedDocs.clear();
      final currentUserId = InterestBackendService.resolveCurrentUserId();
      if (currentUserId != null) {
        final cacheKey = '${currentUserId}_${widget.targetProfile.id}';
        if (_interestStatusCache.containsKey(cacheKey)) {
          _status = _interestStatusCache[cacheKey]!;
          _loading = false;
        }
      }
      _subscribeRealtime();
    }
  }

  @override
  void dispose() {
    _confirmResetTimer?.cancel();
    _sub1?.cancel();
    _sub2?.cancel();
    super.dispose();
  }

  Future<void> _handleAccept() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    HapticFeedback.heavyImpact();

    final currentUserId = InterestBackendService.resolveCurrentUserId();
    if (currentUserId == null) {
      if (mounted) setState(() => _isProcessing = false);
      return;
    }

    final targetId = widget.targetProfile.id;

    try {
      await InterestBackendService.playCelebrationChime();
      await InterestBackendService.recordMutualAcceptance(
        currentUserId: currentUserId,
        targetId: targetId,
      );
      InterestBackendService.dispatchNotification(
        currentUserId: currentUserId,
        targetId: targetId,
        isMutual: true,
      );

      if (mounted) {
        setState(() {
          _status = InterestStatus.mutual;
          _isProcessing = false;
        });
      }

      widget.onStateChanged?.call(InterestStatus.mutual);
      _showToastForStatus(InterestStatus.mutual);
    } catch (e) {
      debugPrint('[UnifiedInterestButton] Error accepting interest: $e');
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleReject() async {
    if (_isProcessing) return;
    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    final currentUserId = InterestBackendService.resolveCurrentUserId();
    if (currentUserId == null) {
      if (mounted) setState(() => _isProcessing = false);
      return;
    }

    final targetId = widget.targetProfile.id;

    try {
      await InterestBackendService.recordRejection(
        currentUserId: currentUserId,
        targetId: targetId,
      );

      if (mounted) {
        setState(() {
          _status = InterestStatus.rejected;
          _isProcessing = false;
        });
      }

      widget.onStateChanged?.call(InterestStatus.rejected);
      _showToastForStatus(InterestStatus.rejected);
    } catch (e) {
      debugPrint('[UnifiedInterestButton] Error rejecting interest: $e');
      if (mounted) setState(() => _isProcessing = false);
    }
  }

  Future<void> _handleToggle() async {
    final currentUserId = InterestBackendService.resolveCurrentUserId();
    if (currentUserId == null) return;

    final targetId = widget.targetProfile.id;

    // STEP 1: FIRST TAP (SHOW AGE DIFFERENCE & ASK FOR CONFIRMATION)
    if (_status == InterestStatus.none && !_isConfirmingInterest) {
      HapticFeedback.mediumImpact();
      setState(() => _isConfirmingInterest = true);

      _confirmResetTimer?.cancel();
      _confirmResetTimer = Timer(const Duration(seconds: 6), () {
        if (mounted && _isConfirmingInterest) {
          setState(() => _isConfirmingInterest = false);
        }
      });
      return;
    }

    // STEP 2: SECOND TAP (CONFIRM & SEND INTEREST)
    _confirmResetTimer?.cancel();
    if (_isConfirmingInterest) {
      setState(() => _isConfirmingInterest = false);
    }

    HapticFeedback.heavyImpact();
    await InterestBackendService.playCelebrationChime();

    InterestStatus newStatus = InterestStatus.none;

    try {
      final docId = '${currentUserId}_$targetId';
      final reverseDocId = '${targetId}_$currentUserId';

      if (_status == InterestStatus.none || _status == InterestStatus.rejected) {
        await FirebaseFirestore.instance
            .collection('profile_interests')
            .doc(docId)
            .set({
          'sender_id': currentUserId,
          'receiver_id': targetId,
          'status': 'pending',
          'type': 'interest',
          'created_at': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));

        unawaited(
          InterestBackendService.syncToSupabase(
            senderId: currentUserId,
            receiverId: targetId,
            status: 'pending',
          ),
        );

        newStatus = InterestStatus.iSent;
      } else if (_status == InterestStatus.theySent) {
        await _handleAccept();
        return;
      } else if (_status == InterestStatus.iSent) {
        await FirebaseFirestore.instance
            .collection('profile_interests')
            .doc(docId)
            .delete();

        unawaited(
          InterestBackendService.syncToSupabase(
            senderId: currentUserId,
            receiverId: targetId,
            status: 'canceled',
          ),
        );

        newStatus = InterestStatus.none;
      } else if (_status == InterestStatus.mutual) {
        await FirebaseFirestore.instance
            .collection('profile_interests')
            .doc(docId)
            .delete();

        await FirebaseFirestore.instance
            .collection('profile_interests')
            .doc(reverseDocId)
            .update({'status': 'pending'})
            .catchError((_) {});

        newStatus = InterestStatus.theySent;
      }

      if (mounted) {
        setState(() => _status = newStatus);
      }
      widget.onStateChanged?.call(newStatus);
      _showToastForStatus(newStatus);
      InterestBackendService.dispatchNotification(
        currentUserId: currentUserId,
        targetId: targetId,
        isMutual: newStatus == InterestStatus.mutual,
      );
    } catch (e) {
      debugPrint('Error toggling profile interest: $e');
    }
  }

  void _showToastForStatus(InterestStatus status) {
    if (!mounted) return;
    String text = '';
    Color bg = Colors.pink.shade700;
    final ageDiffText = InterestBackendService.getAgeDiffString(widget.targetProfile);

    switch (status) {
      case InterestStatus.iSent:
        text =
            'താല്പര്യം അയച്ചു! (Interest Sent to ${widget.targetProfile.name}) ❤️${ageDiffText.isNotEmpty ? "\n• $ageDiffText" : ""}';
        bg = const Color(0xFF2E7D32);
        break;
      case InterestStatus.theySent:
        text = 'താല്പര്യം റദ്ദാക്കി';
        bg = Colors.grey.shade800;
        break;
      case InterestStatus.mutual:
        text =
            '🎉 പരസ്പര പൊരുത്തം! താല്പര്യം സ്വീകരിച്ചു. ചാറ്റും കോളുകളും അൺലോക്ക് ആയി! (Mutual Match with ${widget.targetProfile.name})${ageDiffText.isNotEmpty ? "\n• $ageDiffText" : ""}';
        bg = const Color(0xFF16A34A);
        break;
      case InterestStatus.rejected:
        text = 'താല്പര്യം നിരസിച്ചു (Interest Declined)';
        bg = const Color(0xFFDC2626);
        break;
      case InterestStatus.none:
        text = 'താല്പര്യം മാറ്റി തിരിച്ചു (Interest Removed)';
        bg = Colors.grey.shade800;
        break;
    }

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: const TextStyle(fontWeight: FontWeight.bold, height: 1.3),
        ),
        backgroundColor: bg,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return SizedBox(
        height: 48,
        width: widget.fullWidth ? double.infinity : 140,
        child: const Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    if (_status == InterestStatus.theySent) {
      return IncomingInterestActionsRow(
        fullWidth: widget.fullWidth,
        isProcessing: _isProcessing,
        padding: widget.padding,
        onAccept: _handleAccept,
        onReject: _handleReject,
      );
    }

    if (_isConfirmingInterest) {
      return ConfirmInterestButton(
        fullWidth: widget.fullWidth,
        padding: widget.padding,
        ageDiff: InterestBackendService.getAgeDiffString(widget.targetProfile),
        onConfirm: _handleToggle,
      );
    }

    if (_status == InterestStatus.mutual) {
      return InterestStatusBadge.mutual(
        fullWidth: widget.fullWidth,
        padding: widget.padding,
      );
    }

    if (_status == InterestStatus.rejected) {
      return InterestStatusBadge.rejected(
        fullWidth: widget.fullWidth,
        padding: widget.padding,
      );
    }

    return DefaultInterestButton(
      fullWidth: widget.fullWidth,
      padding: widget.padding,
      isSent: _status == InterestStatus.iSent,
      onTap: _handleToggle,
    );
  }
}
