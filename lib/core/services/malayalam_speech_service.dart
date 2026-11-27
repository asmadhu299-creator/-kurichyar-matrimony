import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

/// Centralized Malayalam Speech-to-Text & Audio Sensitivity Service.
///
/// Features:
/// 1. Explicit Malayalam (`ml-IN`) locale configuration for Speech Recognition.
/// 2. High microphone listening sensitivity tuned to capture quiet, soft-spoken,
///    and normal vocal levels without premature audio cutoffs.
/// 3. Balanced audio stream buffering preventing false "audio not clear" errors.
class MalayalamSpeechService {
  MalayalamSpeechService._internal();
  static final MalayalamSpeechService instance = MalayalamSpeechService._internal();

  /// Primary Malayalam (India) locale tag for STT
  static const String localeId = 'ml-IN';
  static const String altLocaleId = 'ml_IN';
  static const String languageCode = 'ml';

  /// Audio sensitivity threshold in dBFS (decibels relative to full scale).
  /// Lowered from -50.0 dBFS to -75.0 dBFS to capture quiet, soft, and normal voice input.
  static const double audioEnergySensitivityThreshold = -75.0;

  /// Minimum audio buffer size in bytes to process (prevents empty files while capturing short words).
  static const int minAudioBufferBytes = 250;

  /// Maximum recording duration in seconds before auto-sending the turn (adjusted from 7s to 12s).
  static const int maxSpeechTurnSeconds = 12;

  /// Returns the optimized [RecordConfig] for high-sensitivity Malayalam voice capture.
  RecordConfig getHighSensitivityRecordConfig({bool isWeb = false}) {
    if (isWeb) {
      return const RecordConfig(
        encoder: AudioEncoder.opus,
        numChannels: 1,
        noiseSuppress: true,
        echoCancel: true,
        autoGain: true,
      );
    }

    return const RecordConfig(
      encoder: AudioEncoder.aacLc,
      bitRate: 128000, // Higher fidelity audio buffer for speech clarity
      sampleRate: 44100, // Studio-grade speech sampling
      numChannels: 1, // Mono channel focusing on foreground voice
      noiseSuppress: true, // Hardware Active Noise Suppression (ANS)
      echoCancel: true, // Acoustic Echo Cancellation (AEC)
      autoGain: true, // Automatic Vocal Leveling (AGC) for quiet speakers
      androidConfig: AndroidRecordConfig(
        audioSource: AndroidAudioSource.voiceRecognition,
        manageBluetooth: true,
      ),
    );
  }

  /// Evaluates whether the recorded audio buffer contains sufficient vocal energy,
  /// using high-sensitivity thresholds (-75.0 dBFS and >= 250 bytes).
  bool hasSufficientAudioEnergy({
    required double maxRecordedAmplitude,
    required int byteLength,
  }) {
    // If amplitude was measured, check against high-sensitivity threshold (-75.0 dBFS)
    final bool amplitudeValid = maxRecordedAmplitude > audioEnergySensitivityThreshold;
    final bool bufferValid = byteLength >= minAudioBufferBytes;

    return bufferValid && amplitudeValid;
  }
}
