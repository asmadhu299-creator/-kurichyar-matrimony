import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:kurichiyar_matrimony/core/services/coin_ad_slot_service.dart';
import 'promote_coin_slot_sheet.dart';

class CoinFlipLogoWidget extends StatefulWidget {
  final double size;

  const CoinFlipLogoWidget({super.key, this.size = 40.0});

  @override
  State<CoinFlipLogoWidget> createState() => _CoinFlipLogoWidgetState();
}

class _CoinFlipLogoWidgetState extends State<CoinFlipLogoWidget>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  static String? _cachedFrontUrl;
  static String? _cachedBackUrl;
  static bool _hasLoadedFromNetwork = false;

  String? _adminFrontUrl;
  String? _adminBackUrl;

  StreamSubscription? _subscription;

  @override
  void initState() {
    super.initState();

    _adminFrontUrl = _cachedFrontUrl;
    _adminBackUrl = _cachedBackUrl;

    // Setup continuous rotation animation (1 full spin every 4 seconds)
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    );
    _animation = Tween<double>(begin: 0, end: 2 * pi).animate(_controller);
    // Keep the AppBar identity mark stable. The old repeating flip exposed
    // the back-face placeholder every half rotation and looked like reloads.
    _controller.value = 0;

    if (!_hasLoadedFromNetwork) {
      _subscribeToChanges();
    }
    CoinAdSlotService.instance.init();
  }

  void _updateUrlsFromData(List<dynamic> rows) {
    String? newFront;
    String? newBack;

    for (var row in rows) {
      if (row['key'] == 'coin_logo_front') newFront = row['value'];
      if (row['key'] == 'coin_logo_back') newBack = row['value'];
    }

    _cachedFrontUrl = newFront ?? _cachedFrontUrl;
    _cachedBackUrl = newBack ?? _cachedBackUrl;
    _hasLoadedFromNetwork = true;

    if (!mounted) return;
    setState(() {
      if (newFront != null) _adminFrontUrl = newFront;
      if (newBack != null) _adminBackUrl = newBack;
    });
  }

  void _subscribeToChanges() {
    _subscription?.cancel();
    if (Firebase.apps.isEmpty) return;
    _subscription = FirebaseFirestore.instance
        .collection('admin_app_settings')
        .snapshots()
        .listen((snapshot) {
      final rows = snapshot.docs.map((d) {
        final data = d.data();
        data['key'] = data['key'] ?? d.id;
        return data;
      }).toList();
      _updateUrlsFromData(rows);
    }, onError: (e) {
      debugPrint('Error listening to coin logos: $e');
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _subscription?.cancel();
    super.dispose();
  }

  Widget _buildFace(String? url, bool isFront) {
    if (url == null || url.trim().isEmpty) {
      return Container(
        width: widget.size,
        height: widget.size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isFront ? Colors.amber.shade700 : Colors.indigo.shade700,
          border: Border.all(color: Colors.white, width: 2),
          boxShadow: const [
            BoxShadow(
              color: Colors.black26,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Center(
          child: Icon(
            isFront ? Icons.monetization_on : Icons.stars,
            color: Colors.white,
            size: widget.size * 0.5,
          ),
        ),
      );
    }

    return Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: Colors.white, width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: ClipOval(
        child: Image.network(
          url,
          width: widget.size,
          height: widget.size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            return Container(
              color: isFront ? Colors.amber.shade700 : Colors.indigo.shade700,
              child: Center(
                child: Icon(
                  isFront ? Icons.monetization_on : Icons.stars,
                  color: Colors.white,
                  size: widget.size * 0.5,
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  void _openPromotionSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const PromoteCoinSlotSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: CoinAdSlotService.instance,
      builder: (context, _) {
        final activeFront = CoinAdSlotService.instance.activeFrontSlot;
        final activeBack = CoinAdSlotService.instance.activeBackSlot;

        // Effective URLs: Active paid slot takes priority over admin default assets
        final effectiveFrontUrl =
            (activeFront != null && !activeFront.isExpired)
            ? activeFront.imageUrl
            : _adminFrontUrl;

        final effectiveBackUrl = (activeBack != null && !activeBack.isExpired)
            ? activeBack.imageUrl
            : _adminBackUrl;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _openPromotionSheet,
          child: AnimatedBuilder(
            animation: _animation,
            builder: (context, child) {
              final angle = _animation.value;
              final isBackVisible = angle > (pi / 2) && angle < (3 * pi / 2);

              return Transform(
                alignment: Alignment.center,
                transform: Matrix4.identity()
                  ..setEntry(3, 2, 0.001) // perspective
                  ..rotateY(angle),
                child: isBackVisible
                    ? Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()..rotateY(pi),
                        child: _buildFace(effectiveBackUrl, false),
                      )
                    : _buildFace(effectiveFrontUrl, true),
              );
            },
          ),
        );
      },
    );
  }
}
