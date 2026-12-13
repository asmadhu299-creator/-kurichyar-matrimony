import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'call_privacy_patterns.dart';

export 'call_privacy_patterns.dart' show PrivacyViolation, CallPrivacyPatterns;

/// Crash-proof voice privacy monitor that detects phone numbers and social IDs
/// in English and Malayalam transcripts and safely triggers auto-mute + disconnect.
class CallPrivacyGuardService {
  CallPrivacyGuardService._();
  static final CallPrivacyGuardService instance = CallPrivacyGuardService._();

  static const MethodChannel _speechChannel = MethodChannel('com.kurichiyar.matrimony/call_speech_guard');

  bool _isMonitoring = false;
  bool _hasTriggered = false;
  String? _activeCallId;
  Future<void> Function(PrivacyViolation violation)? _onViolation;
  void Function(String status)? _onStatus;

  bool get isMonitoring => _isMonitoring;
  bool get hasTriggered => _hasTriggered;

  /// Pure synchronous check for any spoken or transcribed utterance.
  PrivacyViolation? checkTranscript(String transcript) => CallPrivacyPatterns.detect(transcript);

  /// Starts speech monitoring safely for [callId]. Never throws if recognizer is unavailable.
  Future<bool> startMonitoring({
    required String callId,
    required Future<void> Function(PrivacyViolation violation) onViolation,
    void Function(String status)? onStatus,
  }) async {
    await stopMonitoring();
    _isMonitoring = true;
    _hasTriggered = false;
    _activeCallId = callId;
    _onViolation = onViolation;
    _onStatus = onStatus;

    _speechChannel.setMethodCallHandler(_handlePlatformCall);
    try {
      final started = await _speechChannel.invokeMethod<bool>('startListening');
      final ok = started == true;
      _safeStatus(ok ? 'active' : 'standby');
      return ok;
    } on MissingPluginException {
      _safeStatus('standby');
      return false;
    } catch (e) {
      debugPrint('[CallPrivacyGuardService] Speech monitor fallback: $e');
      _safeStatus('standby');
      return false;
    }
  }

  /// Evaluates [transcript] from native ASR, calling SDK captions, or tests.
  /// Idempotent: triggers mute + disconnect at most once per call without throwing.
  Future<PrivacyViolation?> evaluateTranscript(String transcript) async {
    final violation = CallPrivacyPatterns.detect(transcript);
    if (violation == null || !_isMonitoring || _hasTriggered) return violation;

    _hasTriggered = true;
    final callback = _onViolation;
    final callId = _activeCallId;
    await stopMonitoring();

    debugPrint('[CallPrivacyGuardService] Triggered for $callId (${violation.category})');
    if (callback != null) {
      try {
        await callback(violation);
      } catch (e) {
        debugPrint('[CallPrivacyGuardService] Safe violation handler error: $e');
      }
    }
    return violation;
  }

  /// Stops monitoring and detaches platform handlers cleanly.
  Future<void> stopMonitoring() async {
    _isMonitoring = false;
    _activeCallId = null;
    _onViolation = null;
    _onStatus = null;
    try {
      _speechChannel.setMethodCallHandler(null);
    } catch (_) {}
    try {
      await _speechChannel.invokeMethod<void>('stopListening');
    } catch (_) {}
  }

  Future<dynamic> _handlePlatformCall(MethodCall call) async {
    try {
      if (call.method == 'onTranscript' && call.arguments is Map) {
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        final text = (args['text'] ?? '').toString();
        if (text.isNotEmpty) await evaluateTranscript(text);
      } else if (call.method == 'onStatus' && call.arguments is Map) {
        final args = Map<dynamic, dynamic>.from(call.arguments as Map);
        _safeStatus((args['status'] ?? 'standby').toString());
      }
    } catch (e) {
      debugPrint('[CallPrivacyGuardService] Platform callback error ignored: $e');
    }
  }

  void _safeStatus(String status) {
    try {
      _onStatus?.call(status);
    } catch (_) {}
  }
}
