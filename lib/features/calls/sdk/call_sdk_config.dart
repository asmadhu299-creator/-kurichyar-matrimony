import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Supported pluggable 1-to-1 calling SDK backends with INR billing support.
enum CallSdkBackend { oneHundredMs, videoSdk, agora, sandbox }

/// Configuration & INR billing metadata for pluggable calling SDKs.
class CallSdkConfig {
  final CallSdkBackend backend;
  final String billingCurrency;
  final double audioRateInrPerMin;
  final double videoRateInrPerMin;
  final String? hmsTokenEndpoint;
  final String? hmsRoomCode;
  final String? videoSdkToken;
  final String? videoSdkEndpoint;
  final String? agoraAppId;

  const CallSdkConfig({
    required this.backend,
    this.billingCurrency = 'INR',
    this.audioRateInrPerMin = 3.0,
    this.videoRateInrPerMin = 6.0,
    this.hmsTokenEndpoint,
    this.hmsRoomCode,
    this.videoSdkToken,
    this.videoSdkEndpoint,
    this.agoraAppId,
  });

  bool get hasLiveCredentials {
    switch (backend) {
      case CallSdkBackend.oneHundredMs:
        return (hmsTokenEndpoint?.isNotEmpty == true) || (hmsRoomCode?.isNotEmpty == true);
      case CallSdkBackend.videoSdk:
        return videoSdkToken?.isNotEmpty == true;
      case CallSdkBackend.agora:
        return agoraAppId?.isNotEmpty == true;
      case CallSdkBackend.sandbox:
        return false;
    }
  }

  String get providerLabel {
    switch (backend) {
      case CallSdkBackend.oneHundredMs:
        return hasLiveCredentials ? '100ms Live (INR)' : '100ms Ready (Safe Mode)';
      case CallSdkBackend.videoSdk:
        return hasLiveCredentials ? 'VideoSDK Live (INR)' : 'VideoSDK Ready (Safe Mode)';
      case CallSdkBackend.agora:
        return hasLiveCredentials ? 'Agora Live' : 'Safe Standby (No Key)';
      case CallSdkBackend.sandbox:
        return 'Safe Standby (100ms / VideoSDK Ready • INR)';
    }
  }

  double estimateInrCost(int connectedSeconds, String callType) {
    if (connectedSeconds <= 0) return 0;
    final rate = callType == 'video' ? videoRateInrPerMin : audioRateInrPerMin;
    return (connectedSeconds / 60.0) * rate;
  }

  /// Loads SDK selection & credentials safely even before `.env` has live calling keys.
  factory CallSdkConfig.fromEnvironment() {
    String? env(String key) {
      if (!dotenv.isInitialized) return null;
      final v = dotenv.env[key]?.trim();
      return (v == null || v.isEmpty) ? null : v;
    }

    final rawProvider = (env('CALL_SDK_PROVIDER') ?? '').toLowerCase();
    final backend = switch (rawProvider) {
      '100ms' || 'hms' => CallSdkBackend.oneHundredMs,
      'videosdk' || 'video_sdk' => CallSdkBackend.videoSdk,
      'agora' => CallSdkBackend.agora,
      _ => CallSdkBackend.oneHundredMs,
    };

    return CallSdkConfig(
      backend: backend,
      billingCurrency: env('CALL_BILLING_CURRENCY') ?? 'INR',
      hmsTokenEndpoint: env('HMS_TOKEN_ENDPOINT'),
      hmsRoomCode: env('HMS_ROOM_CODE'),
      videoSdkToken: env('VIDEOSDK_TOKEN'),
      videoSdkEndpoint: env('VIDEOSDK_API_ENDPOINT'),
      agoraAppId: env('AGORA_APP_ID'),
    );
  }
}
