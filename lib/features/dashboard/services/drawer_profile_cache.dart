import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/models/models.dart';
import '../../../core/utils/photo_helper.dart';
import 'drawer_avatar_image_cache.dart';
import 'drawer_profile_snapshot.dart';

export 'drawer_profile_snapshot.dart';

/// Persistent ValueNotifier snapshot for the Drawer header per canonicalEmailUid.
class DrawerProfileCache {
  DrawerProfileCache._();
  static final DrawerProfileCache instance = DrawerProfileCache._();
  static const _activeOwnerKey = 'drawer_profile_active_owner';
  static const _prefix = 'drawer_profile_snapshot_';

  final ValueNotifier<DrawerProfileSnapshot?> snapshotNotifier = ValueNotifier(null);

  ImageProvider? imageProviderFor(String url) =>
      DrawerAvatarImageCache.instance.providerFor(url);

  void precache(String url, BuildContext? context) =>
      DrawerAvatarImageCache.instance.precache(url, context);

  Future<void> hydrateFromPrefs(String ownerUid, {BuildContext? context}) async {
    final owner = ownerUid.trim().toLowerCase();
    if (owner.isEmpty) return;
    final cur = snapshotNotifier.value;
    if (cur != null && cur.canonicalEmailUid == owner && cur.displayName.isNotEmpty) {
      return precache(cur.photoUrl, context);
    }
    if (cur != null && cur.canonicalEmailUid != owner) {
      snapshotNotifier.value = null;
      DrawerAvatarImageCache.instance.clear();
    }
    try {
      final raw = (await SharedPreferences.getInstance()).getString('$_prefix$owner');
      if (raw == null || raw.isEmpty) return;
      final snap = DrawerProfileSnapshot.fromJson(Map<String, dynamic>.from(jsonDecode(raw)));
      if (snap.canonicalEmailUid == owner) {
        snapshotNotifier.value = snap;
        if (context != null && context.mounted) precache(snap.photoUrl, context);
      }
    } catch (_) {}
  }

  Future<void> updateFromProfile(UserProfile user, {BuildContext? context}) async {
    final owner = DrawerProfileSnapshot.resolveOwnerUid(user);
    if (owner.isEmpty) return;
    if (snapshotNotifier.value != null && snapshotNotifier.value!.canonicalEmailUid != owner) {
      await clear();
    }
    final base = snapshotNotifier.value?.canonicalEmailUid == owner
        ? snapshotNotifier.value!
        : DrawerProfileSnapshot.empty(owner);
    await _commit(base.mergeProfile(user, owner), context: context != null && context.mounted ? context : null);
  }

  Future<void> updateImmediate({
    required String canonicalEmailUid,
    String? displayName,
    String? subtitle,
    String? photoUrl,
    BuildContext? context,
  }) async {
    final owner = canonicalEmailUid.trim().toLowerCase();
    if (owner.isEmpty) return;
    final prev = snapshotNotifier.value?.canonicalEmailUid == owner ? snapshotNotifier.value : null;
    final name = (displayName != null && !DrawerProfileSnapshot.isRawId(displayName, ownerUid: owner)) ? displayName.trim() : (prev?.displayName ?? '');
    final sub = (subtitle != null && !DrawerProfileSnapshot.isRawId(subtitle, ownerUid: owner)) ? subtitle.trim() : (prev?.subtitle ?? '');
    final photo = (photoUrl != null && photoUrl.trim().isNotEmpty) ? resolveGsUrl(photoUrl.trim()) : (prev?.photoUrl ?? '');
    await _commit(DrawerProfileSnapshot(canonicalEmailUid: owner, displayName: name, subtitle: sub, photoUrl: photo), context: context);
  }

  Future<void> _commit(DrawerProfileSnapshot next, {BuildContext? context}) async {
    precache(next.photoUrl, context);
    if (next.sameAs(snapshotNotifier.value)) return;
    snapshotNotifier.value = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_activeOwnerKey, next.canonicalEmailUid);
      await prefs.setString('$_prefix${next.canonicalEmailUid}', jsonEncode(next.toJson()));
    } catch (_) {}
  }

  Future<void> clear() async {
    final prevOwner = snapshotNotifier.value?.canonicalEmailUid;
    snapshotNotifier.value = null;
    DrawerAvatarImageCache.instance.clear();
    try {
      final prefs = await SharedPreferences.getInstance();
      final activeOwner = prefs.getString(_activeOwnerKey) ?? prevOwner;
      await prefs.remove(_activeOwnerKey);
      if (activeOwner != null && activeOwner.isNotEmpty) await prefs.remove('$_prefix$activeOwner');
    } catch (_) {}
  }
}
