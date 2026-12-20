import 'package:shared_preferences/shared_preferences.dart';
import '../../services/admin_app_update_models.dart';

/// Immutable draft & active-sync state for the Admin APK / Version Control form.
class AdminUpdateDraftState {
  final String versionName;
  final String versionCode;
  final String apkUrl;
  final String fileName;
  final String fileSize;
  final String releaseNotes;
  final bool forceUpdate;
  final bool hasUnsavedDraft;
  final String syncedReleaseSignature;
  final List<String> sessionUploadedUrls;

  const AdminUpdateDraftState({
    this.versionName = '',
    this.versionCode = '',
    this.apkUrl = '',
    this.fileName = '',
    this.fileSize = '',
    this.releaseNotes = '',
    this.forceUpdate = false,
    this.hasUnsavedDraft = false,
    this.syncedReleaseSignature = '',
    this.sessionUploadedUrls = const [],
  });

  bool get isVersionEmpty =>
      versionName.trim().isEmpty && versionCode.trim().isEmpty;

  AdminUpdateDraftState copyWith({
    String? versionName,
    String? versionCode,
    String? apkUrl,
    String? fileName,
    String? fileSize,
    String? releaseNotes,
    bool? forceUpdate,
    bool? hasUnsavedDraft,
    String? syncedReleaseSignature,
    List<String>? sessionUploadedUrls,
  }) {
    return AdminUpdateDraftState(
      versionName: versionName ?? this.versionName,
      versionCode: versionCode ?? this.versionCode,
      apkUrl: apkUrl ?? this.apkUrl,
      fileName: fileName ?? this.fileName,
      fileSize: fileSize ?? this.fileSize,
      releaseNotes: releaseNotes ?? this.releaseNotes,
      forceUpdate: forceUpdate ?? this.forceUpdate,
      hasUnsavedDraft: hasUnsavedDraft ?? this.hasUnsavedDraft,
      syncedReleaseSignature:
          syncedReleaseSignature ?? this.syncedReleaseSignature,
      sessionUploadedUrls: sessionUploadedUrls ?? this.sessionUploadedUrls,
    );
  }
}

/// Persists Admin Version Control fields across reloads/tab switches and
/// ensures published active versions never reset or revert unexpectedly.
class AdminUpdateDraftHelper {
  static const String kSavedVersionName = 'admin_update_saved_version_name';
  static const String kSavedVersionCode = 'admin_update_saved_version_code';
  static const String kSavedApkUrl = 'admin_update_saved_apk_url';
  static const String kSavedFileName = 'admin_update_saved_file_name';
  static const String kSavedFileSize = 'admin_update_saved_file_size';
  static const String kSavedReleaseNotes = 'admin_update_saved_release_notes';
  static const String kSavedForceUpdate = 'admin_update_saved_force_update';
  static const String kHasUnsavedDraft = 'admin_update_has_unsaved_draft';
  static const String kSyncedSignature = 'admin_update_synced_signature';
  static const String kSessionUploadedUrls = 'admin_update_session_uploaded_urls';

  static String releaseSignature(AdminReleaseRecord live) {
    return [
      live.versionName.trim(),
      '${live.versionCode}',
      live.apkUrl.trim(),
      '${live.forceUpdate}',
      live.releaseNotes.trim(),
    ].join('|');
  }

  static String draftSignature(AdminUpdateDraftState state) {
    return [
      state.versionName.trim(),
      state.versionCode.trim(),
      state.apkUrl.trim(),
      '${state.forceUpdate}',
      state.releaseNotes.trim(),
    ].join('|');
  }

  /// Returns true when the form should sync directly from the remote active
  /// live release (e.g., first load, no unsaved user edits, or remote active
  /// release changed on another device/session while local form matched the old one).
  static bool shouldSyncFromLive(
    AdminUpdateDraftState local,
    AdminReleaseRecord live,
  ) {
    if (!local.hasUnsavedDraft || local.isVersionEmpty) {
      return true;
    }
    final liveSig = releaseSignature(live);
    if (local.syncedReleaseSignature.isNotEmpty &&
        local.syncedReleaseSignature != liveSig &&
        draftSignature(local) == local.syncedReleaseSignature) {
      return true;
    }
    return false;
  }

  static AdminUpdateDraftState fromLiveRelease(
    AdminReleaseRecord live, {
    List<String> sessionUploadedUrls = const [],
  }) {
    return AdminUpdateDraftState(
      versionName: live.versionName.trim(),
      versionCode: live.versionCode > 0 ? '${live.versionCode}' : '',
      apkUrl: live.apkUrl.trim(),
      fileName: live.fileName.trim(),
      fileSize: live.fileSize.trim(),
      releaseNotes: live.releaseNotes.trim(),
      forceUpdate: live.forceUpdate,
      hasUnsavedDraft: false,
      syncedReleaseSignature: releaseSignature(live),
      sessionUploadedUrls: sessionUploadedUrls,
    );
  }

  static AdminUpdateDraftState load(SharedPreferences prefs) {
    return AdminUpdateDraftState(
      versionName: prefs.getString(kSavedVersionName) ?? '',
      versionCode: prefs.getString(kSavedVersionCode) ?? '',
      apkUrl: prefs.getString(kSavedApkUrl) ?? '',
      fileName: prefs.getString(kSavedFileName) ?? '',
      fileSize: prefs.getString(kSavedFileSize) ?? '',
      releaseNotes: prefs.getString(kSavedReleaseNotes) ?? '',
      forceUpdate: prefs.getBool(kSavedForceUpdate) ?? false,
      hasUnsavedDraft: prefs.getBool(kHasUnsavedDraft) ?? false,
      syncedReleaseSignature: prefs.getString(kSyncedSignature) ?? '',
      sessionUploadedUrls:
          prefs.getStringList(kSessionUploadedUrls) ?? const [],
    );
  }

  static Future<void> save(
    SharedPreferences prefs,
    AdminUpdateDraftState state,
  ) async {
    await prefs.setString(kSavedVersionName, state.versionName.trim());
    await prefs.setString(kSavedVersionCode, state.versionCode.trim());
    await prefs.setString(kSavedApkUrl, state.apkUrl.trim());
    await prefs.setString(kSavedFileName, state.fileName.trim());
    await prefs.setString(kSavedFileSize, state.fileSize.trim());
    await prefs.setString(kSavedReleaseNotes, state.releaseNotes);
    await prefs.setBool(kSavedForceUpdate, state.forceUpdate);
    await prefs.setBool(kHasUnsavedDraft, state.hasUnsavedDraft);
    await prefs.setString(kSyncedSignature, state.syncedReleaseSignature);
    await prefs.setStringList(
      kSessionUploadedUrls,
      state.sessionUploadedUrls.where((u) => u.trim().isNotEmpty).toList(),
    );
  }
}
