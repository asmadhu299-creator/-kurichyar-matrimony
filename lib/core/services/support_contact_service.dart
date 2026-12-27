import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import '../config/admin_config.dart';
import '../utils/youtube_url_helper.dart';

/// Immutable model representing live Admin-editable Support & Contact Settings.
@immutable
class SupportContactInfo {
  final String phone;
  final String email;
  final String website;
  final String waitingYoutubeUrl;
  final DateTime? updatedAt;
  final String? updatedBy;

  const SupportContactInfo({
    this.phone = AdminConfig.formattedAdminPhone,
    this.email = AdminConfig.supportEmail,
    this.website = AdminConfig.websiteDomain,
    this.waitingYoutubeUrl = '',
    this.updatedAt,
    this.updatedBy,
  });

  static const SupportContactInfo defaults = SupportContactInfo();

  /// Normalizes a YouTube watch/shorts/youtu.be URL to canonical format, or `''` if blank/invalid.
  static String normalizeYoutubeUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return '';
    return YouTubeUrlHelper.normalizeWatchUrl(trimmed) ?? '';
  }

  /// Normalizes display phone number, falling back to default `+91 81290 57934`.
  static String normalizePhone(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return AdminConfig.formattedAdminPhone;
    return trimmed;
  }

  /// Normalizes email address, stripping accidental `mailto:` prefix.
  static String normalizeEmail(String? raw) {
    var trimmed = (raw ?? '').trim();
    if (trimmed.toLowerCase().startsWith('mailto:')) {
      trimmed = trimmed.substring(7).trim();
    }
    if (trimmed.isEmpty) return AdminConfig.supportEmail;
    return trimmed;
  }

  /// Normalizes website for display (e.g. `kurichya-matrimony.web.app`).
  static String normalizeWebsiteDisplay(String? raw) {
    var trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return AdminConfig.websiteDomain;
    trimmed = trimmed.replaceFirst(RegExp(r'^https?://', caseSensitive: false), '');
    trimmed = trimmed.replaceAll(RegExp(r'/+$'), '');
    if (trimmed.isEmpty) return AdminConfig.websiteDomain;
    return trimmed;
  }

  /// Normalizes website as a full HTTPS/HTTP URL.
  static String normalizeWebsiteUrl(String? raw) {
    final trimmed = (raw ?? '').trim();
    if (trimmed.isEmpty) return AdminConfig.websiteUrl;
    if (trimmed.toLowerCase().startsWith('http://') ||
        trimmed.toLowerCase().startsWith('https://')) {
      return trimmed.replaceAll(RegExp(r'/+$'), '');
    }
    return 'https://${normalizeWebsiteDisplay(trimmed)}';
  }

  static bool _isLegacyDummyPhone(String value, {bool treatTestPlaceholderAsDummy = false}) {
    final digits = value.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return true;
    if (digits.endsWith('8589892221')) return true;
    if (treatTestPlaceholderAsDummy && digits.endsWith('9876543210')) {
      return true;
    }
    return false;
  }

  static bool _isLegacyDummyEmail(String value) {
    final lower = value.trim().toLowerCase();
    return lower.isEmpty ||
        lower == 'support@kurichiyarmatrimony.com' ||
        lower == 'admin@kurichiyarmatrimony.in' ||
        lower == 'guest@kurichiyarmatrimony.com';
  }

  static bool _isLegacyDummyWebsite(String value) {
    final clean = normalizeWebsiteDisplay(value).toLowerCase();
    return clean.isEmpty ||
        clean == 'kurichiyarmatrimony.app' ||
        clean == 'kurichiyamatrimony.app' ||
        clean == 'kuricharmatrimony.vercel.app' ||
        clean == 'kurichiyar-matrimony.vercel.app' ||
        clean == 'pcmwayanad.com' ||
        clean == 'pcm-wayanad-portal.surge.sh' ||
        clean == 'kurichiyarmatrimony.web.app';
  }

  factory SupportContactInfo.fromMap(
    Map<String, dynamic>? data, {
    SupportContactInfo fallback = defaults,
    bool treatTestPlaceholderAsDummy = false,
  }) {
    if (data == null || data.isEmpty) return fallback;

    final rawPhone = (data['phone'] ??
            data['support_phone'] ??
            data['contact_phone'] ??
            data['support_whatsapp'])
        ?.toString()
        .trim();
    final rawEmail = (data['email'] ??
            data['support_email'] ??
            data['help_email'] ??
            data['grievance_email'])
        ?.toString()
        .trim();
    final rawWebsite = (data['website'] ??
            data['website_url'] ??
            data['official_website'] ??
            data['website_domain'])
        ?.toString()
        .trim();

    final resolvedPhone = (rawPhone != null &&
            rawPhone.isNotEmpty &&
            !_isLegacyDummyPhone(
              rawPhone,
              treatTestPlaceholderAsDummy: treatTestPlaceholderAsDummy,
            ))
        ? rawPhone
        : fallback.phone;

    final resolvedEmail = (rawEmail != null &&
            rawEmail.isNotEmpty &&
            !_isLegacyDummyEmail(rawEmail))
        ? normalizeEmail(rawEmail)
        : fallback.email;

    final resolvedWebsite = (rawWebsite != null &&
            rawWebsite.isNotEmpty &&
            !_isLegacyDummyWebsite(rawWebsite))
        ? normalizeWebsiteDisplay(rawWebsite)
        : fallback.website;

    final hasYoutubeKey = data.containsKey('waiting_youtube_url') ||
        data.containsKey('youtube_url') ||
        data.containsKey('verification_youtube_url');
    final rawYoutube = (data['waiting_youtube_url'] ??
            data['youtube_url'] ??
            data['verification_youtube_url'])
        ?.toString();
    final resolvedYoutube = hasYoutubeKey
        ? normalizeYoutubeUrl(rawYoutube)
        : fallback.waitingYoutubeUrl;

    DateTime? parsedUpdatedAt;
    final rawTs = data['updated_at'];
    if (rawTs is Timestamp) {
      parsedUpdatedAt = rawTs.toDate();
    } else if (rawTs is String) {
      parsedUpdatedAt = DateTime.tryParse(rawTs);
    }

    return SupportContactInfo(
      phone: resolvedPhone,
      email: resolvedEmail,
      website: resolvedWebsite,
      waitingYoutubeUrl: resolvedYoutube,
      updatedAt: parsedUpdatedAt ?? fallback.updatedAt,
      updatedBy: data['updated_by']?.toString() ?? fallback.updatedBy,
    );
  }

  /// Dialable phone string (digits and leading `+` preserved).
  String get dialablePhone {
    final clean = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (clean.isEmpty) return AdminConfig.adminPhoneNumber;
    return clean;
  }

  /// Digits-only WhatsApp number (defaults to Indian country code `91` for 10-digit numbers).
  String get whatsappDigits {
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return '91${AdminConfig.superAdminPhone}';
    if (digits.length == 10) return '91$digits';
    return digits;
  }

  /// Clean website domain/path without `https://` scheme or trailing slash.
  String get websiteDisplay => normalizeWebsiteDisplay(website);

  /// Full `https://` website URL.
  String get websiteUrl => normalizeWebsiteUrl(website);

  Uri get telUri => Uri(scheme: 'tel', path: dialablePhone);

  Uri get mailtoUri => Uri(scheme: 'mailto', path: email);

  Uri get websiteUri => Uri.parse(websiteUrl);

  Uri whatsAppUri([String? message]) {
    final query = (message != null && message.isNotEmpty)
        ? '?text=${Uri.encodeComponent(message)}'
        : '';
    return Uri.parse('https://wa.me/$whatsappDigits$query');
  }

  /// Builds a full URL under the configured official website (e.g. `/profile/123`).
  String buildUrl(String path) {
    final base = websiteUrl.replaceAll(RegExp(r'/+$'), '');
    if (path.isEmpty || path == '/') return base;
    final cleanPath = path.startsWith('/') ? path : '/$path';
    return '$base$cleanPath';
  }

  bool get hasWaitingYoutubeVideo =>
      YouTubeUrlHelper.isValidYoutubeUrl(waitingYoutubeUrl);

  Uri? get waitingYoutubeUri {
    final watch = YouTubeUrlHelper.normalizeWatchUrl(waitingYoutubeUrl);
    return watch != null ? Uri.tryParse(watch) : null;
  }

  SupportContactInfo copyWith({
    String? phone,
    String? email,
    String? website,
    String? waitingYoutubeUrl,
    DateTime? updatedAt,
    String? updatedBy,
  }) {
    return SupportContactInfo(
      phone: phone ?? this.phone,
      email: email ?? this.email,
      website: website ?? this.website,
      waitingYoutubeUrl: waitingYoutubeUrl ?? this.waitingYoutubeUrl,
      updatedAt: updatedAt ?? this.updatedAt,
      updatedBy: updatedBy ?? this.updatedBy,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is SupportContactInfo &&
            other.phone == phone &&
            other.email == email &&
            other.website == website &&
            other.waitingYoutubeUrl == waitingYoutubeUrl);
  }

  @override
  int get hashCode => Object.hash(phone, email, website, waitingYoutubeUrl);
}

/// Centralized real-time service managing Admin-editable Support & Contact Settings.
///
/// Authoritative Firestore document: `app_config/support_info`.
/// Also mirrors changes to `app_settings/footer_config` and `app_configs/global`
/// so all legacy/existing consumers remain synchronized in real time.
class SupportContactService extends ChangeNotifier {
  SupportContactService._();
  static final SupportContactService instance = SupportContactService._();

  static const String configCollection = 'app_config';
  static const String supportDocId = 'support_info';

  SupportContactInfo _current = SupportContactInfo.defaults;
  SupportContactInfo? _testOverride;
  StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>? _supportSub;
  bool _isListening = false;

  SupportContactInfo get current => _testOverride ?? _current;
  String get phone => current.phone;
  String get email => current.email;
  String get website => current.websiteDisplay;
  String get websiteUrl => current.websiteUrl;
  String get waitingYoutubeUrl => current.waitingYoutubeUrl;
  bool get hasWaitingYoutubeVideo => current.hasWaitingYoutubeVideo;

  /// Starts real-time Firestore subscription to `app_config/support_info`.
  void startListening() {
    if (_isListening || Firebase.apps.isEmpty) return;
    _isListening = true;
    try {
      _supportSub?.cancel();
      _supportSub = FirebaseFirestore.instance
          .collection(configCollection)
          .doc(supportDocId)
          .snapshots()
          .listen(
            (doc) {
              if (doc.exists && doc.data() != null) {
                _applyInfo(SupportContactInfo.fromMap(doc.data()));
              } else {
                unawaited(_loadSecondaryFallbacks());
              }
            },
            onError: (e) {
              debugPrint('[SupportContactService] Snapshot error: $e');
            },
          );
    } catch (e) {
      _isListening = false;
      debugPrint('[SupportContactService] Failed to start listener: $e');
    }
  }

  Future<void> _loadSecondaryFallbacks() async {
    if (Firebase.apps.isEmpty) return;
    var resolved = SupportContactInfo.defaults;
    try {
      final footerDoc = await FirebaseFirestore.instance
          .collection('app_settings')
          .doc('footer_config')
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      if (footerDoc.exists && footerDoc.data() != null) {
        resolved = SupportContactInfo.fromMap(
          footerDoc.data(),
          fallback: resolved,
          treatTestPlaceholderAsDummy: true,
        );
      }
    } catch (_) {}

    try {
      final globalDoc = await FirebaseFirestore.instance
          .collection('app_configs')
          .doc('global')
          .get(const GetOptions(source: Source.serverAndCache))
          .timeout(const Duration(seconds: 3));
      final contactMap = globalDoc.data()?['contact_info'];
      if (contactMap is Map) {
        resolved = SupportContactInfo.fromMap(
          Map<String, dynamic>.from(contactMap),
          fallback: resolved,
          treatTestPlaceholderAsDummy: true,
        );
      }
    } catch (_) {}

    _applyInfo(resolved);
  }

  /// Fetches the latest saved contact settings from Firestore (server-first).
  Future<SupportContactInfo> fetchLatest({bool serverFirst = true}) async {
    if (_testOverride != null) return _testOverride!;
    if (Firebase.apps.isEmpty) return _current;

    startListening();
    final ref = FirebaseFirestore.instance
        .collection(configCollection)
        .doc(supportDocId);

    DocumentSnapshot<Map<String, dynamic>>? doc;
    if (serverFirst) {
      try {
        doc = await ref
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 4));
      } catch (_) {}
    }
    if (doc == null || !doc.exists) {
      try {
        doc = await ref
            .get(const GetOptions(source: Source.serverAndCache))
            .timeout(const Duration(seconds: 3));
      } catch (_) {}
    }

    if (doc != null && doc.exists && doc.data() != null) {
      _applyInfo(SupportContactInfo.fromMap(doc.data()));
      return current;
    }

    await _loadSecondaryFallbacks();
    return current;
  }

  /// Saves Admin-edited Support & Contact Settings to Firestore and notifies listeners.
  Future<SupportContactInfo> saveSettings({
    required String phone,
    required String email,
    required String website,
    String? waitingYoutubeUrl,
    String? updatedBy,
  }) async {
    final normalizedPhone = SupportContactInfo.normalizePhone(phone);
    final normalizedEmail = SupportContactInfo.normalizeEmail(email);
    final normalizedWebsite = SupportContactInfo.normalizeWebsiteDisplay(website);
    final fullWebsiteUrl = SupportContactInfo.normalizeWebsiteUrl(normalizedWebsite);
    final normalizedYoutube = waitingYoutubeUrl != null
        ? SupportContactInfo.normalizeYoutubeUrl(waitingYoutubeUrl)
        : current.waitingYoutubeUrl;

    final next = SupportContactInfo(
      phone: normalizedPhone,
      email: normalizedEmail,
      website: normalizedWebsite,
      waitingYoutubeUrl: normalizedYoutube,
      updatedAt: DateTime.now(),
      updatedBy: updatedBy,
    );

    if (Firebase.apps.isEmpty) {
      _applyInfo(next);
      return next;
    }

    final db = FirebaseFirestore.instance;
    final actor = updatedBy ??
        FirebaseAuth.instance.currentUser?.email ??
        FirebaseAuth.instance.currentUser?.uid ??
        'admin';

    final supportPayload = <String, dynamic>{
      'phone': normalizedPhone,
      'email': normalizedEmail,
      'website': normalizedWebsite,
      'website_url': fullWebsiteUrl,
      'waiting_youtube_url': normalizedYoutube,
      'youtube_url': normalizedYoutube,
      'updated_at': FieldValue.serverTimestamp(),
      'updated_by': actor,
    };

    await db
        .collection(configCollection)
        .doc(supportDocId)
        .set(supportPayload, SetOptions(merge: true));

    // Mirror to footer_config & global config (best-effort) so all consumers stay aligned.
    try {
      await db.collection('app_settings').doc('footer_config').set({
        'phone': normalizedPhone,
        'email': normalizedEmail,
        'website': normalizedWebsite,
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[SupportContactService] footer_config mirror note: $e');
    }

    try {
      await db.collection('app_configs').doc('global').set({
        'contact_info': {
          'support_phone': normalizedPhone,
          'support_whatsapp': next.dialablePhone,
          'help_email': normalizedEmail,
          'website_url': fullWebsiteUrl,
          'waiting_youtube_url': normalizedYoutube,
        },
        'updated_at': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
    } catch (e) {
      debugPrint('[SupportContactService] app_configs mirror note: $e');
    }

    _applyInfo(next);
    return next;
  }

  void _applyInfo(SupportContactInfo info) {
    final changed = _current != info ||
        _current.updatedAt != info.updatedAt ||
        _current.updatedBy != info.updatedBy;
    _current = info;
    if (changed) {
      notifyListeners();
    }
  }

  /// Overrides active contact info in unit/widget tests.
  @visibleForTesting
  void setTestOverride(SupportContactInfo? info) {
    _testOverride = info;
    notifyListeners();
  }

  /// Resets service state cleanly between tests.
  @visibleForTesting
  void resetForTesting() {
    _testOverride = null;
    _current = SupportContactInfo.defaults;
    _supportSub?.cancel();
    _supportSub = null;
    _isListening = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _supportSub?.cancel();
    _supportSub = null;
    _isListening = false;
    super.dispose();
  }
}
