import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'cloud_functions_service.dart';
import 'kurichiyar_ai_error_helper.dart';
import 'malayalam_tts_service.dart';

enum AiState { idle, listening, processing, speaking, error }

class AiResponseResult {
  final String userQuery;
  final String textResponse;
  final String? targetRoute;
  final String? routeLabel;
  final Map<String, dynamic>? toolResult;

  const AiResponseResult({
    required this.userQuery,
    required this.textResponse,
    this.targetRoute,
    this.routeLabel,
    this.toolResult,
  });
}

/// Centralized Controller for Kurichiyar AI Voice Agent.
class KurichiyarAiController extends ChangeNotifier {
  AiState _state = AiState.idle;
  String _currentQuery = '';
  String _currentResponse = '';
  String? _pendingNavigationRoute;
  String? _pendingRouteLabel;
  Map<String, dynamic>? _lastToolData;

  AiState get state => _state;
  String get currentQuery => _currentQuery;
  String get currentResponse => _currentResponse;
  String? get pendingNavigationRoute => _pendingNavigationRoute;
  String? get pendingRouteLabel => _pendingRouteLabel;
  Map<String, dynamic>? get lastToolData => _lastToolData;

  void setState(AiState newState) {
    if (_state != newState) {
      _state = newState;
      notifyListeners();
    }
  }

  void clearNavigation() {
    _pendingNavigationRoute = null;
    _pendingRouteLabel = null;
  }

  /// Processes spoken audio bytes (from speech recorder / mic input).
  Future<AiResponseResult?> processVoiceInput(Uint8List audioBytes) async {
    setState(AiState.processing);
    try {
      final transcribed = await CloudFunctionsService.instance.transcribeKurichiyarAiAudio(
        audioBytes,
        mimeType: 'audio/mp4',
      );

      if (transcribed.trim().isEmpty ||
          transcribed.contains('__UNCLEAR_AUDIO__')) {
        const fallback = 'ക്ഷമിക്കണം, ശബ്ദം വ്യക്തമായി കേട്ടില്ല. വീണ്ടും പറയൂ.';
        _currentResponse = fallback;
        setState(AiState.speaking);
        await MalayalamTtsService.instance.speak(fallback);
        setState(AiState.idle);
        return const AiResponseResult(
          userQuery: '...',
          textResponse: fallback,
        );
      }

      _currentQuery = transcribed.trim();
      notifyListeners();
      return await processTextQuery(_currentQuery);
    } catch (e) {
      debugPrint('[KurichiyarAiController] Error processing voice input: $e');
      setState(AiState.error);
      return null;
    }
  }

  /// Processes text or transcribed query with backend tool dispatch & voice output.
  Future<AiResponseResult> processTextQuery(String query) async {
    setState(AiState.processing);
    _currentQuery = query.trim();
    clearNavigation();
    try {
      final result = await CloudFunctionsService.instance
          .askKurichiyarAi(_currentQuery);
      final response = _stripMarkdown(result['answer']?.toString() ?? '');
      _currentResponse = response;
      _lastToolData = null;
      setState(AiState.speaking);
      await MalayalamTtsService.instance.speak(response);
      setState(AiState.idle);
      return AiResponseResult(userQuery: _currentQuery, textResponse: response);
    } catch (error) {
      if (kDebugMode) {
        final detail = error is KurichiyarAiRequestFailure
            ? 'code=${error.code}, message=${error.message}'
            : 'type=${error.runtimeType}, message=$error';
        debugPrint('[KurichiyarAI] request failed: $detail');
      }
      String? response;
      if (isAiUnavailable(error)) {
        try {
          response = await ownQuickAnswer(_currentQuery);
        } catch (fallbackError) {
          if (kDebugMode) {
            debugPrint('[KurichiyarAI] local fallback failed: ${fallbackError.runtimeType}');
          }
        }
      }
      response ??= aiErrorMessage(
        error is KurichiyarAiRequestFailure ? error.code :
            (error is TimeoutException ? 'deadline-exceeded' : 'unavailable'),
      );
      _currentResponse = response;
      setState(AiState.error);
      await MalayalamTtsService.instance.speak(_stripMarkdown(response));
      return AiResponseResult(userQuery: _currentQuery, textResponse: response);
    } finally {
      if (_state != AiState.idle) setState(AiState.idle);
    }
  }

  static String _stripMarkdown(String value) => value
      .replaceAll(RegExp(r'^\s{0,3}#{1,6}\s*', multiLine: true), '')
      .replaceAll(RegExp(r'[*#_`~>]'), '')
      .replaceAll(RegExp(r'^\s*[-+]\s+', multiLine: true), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  void stopSpeaking() {
    MalayalamTtsService.instance.stop();
    setState(AiState.idle);
  }
}
