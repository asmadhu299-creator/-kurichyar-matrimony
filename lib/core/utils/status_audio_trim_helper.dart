/// Helper to enforce a maximum 30-second clip window for status songs/audio.
class StatusAudioTrimHelper {
  StatusAudioTrimHelper._();

  static const int maxStatusSeconds = 30;

  static int clampStartSeconds({
    required int startSeconds,
    required int totalDurationSeconds,
  }) {
    if (totalDurationSeconds <= maxStatusSeconds) return 0;
    final maxStart = totalDurationSeconds - maxStatusSeconds;
    return startSeconds.clamp(0, maxStart);
  }

  static int resolveEndSeconds({
    required int startSeconds,
    required int totalDurationSeconds,
  }) {
    if (totalDurationSeconds <= 0) return maxStatusSeconds;
    final safeStart = clampStartSeconds(
      startSeconds: startSeconds,
      totalDurationSeconds: totalDurationSeconds,
    );
    final end = safeStart + maxStatusSeconds;
    return end > totalDurationSeconds ? totalDurationSeconds : end;
  }

  static String formatWindowLabel(int startSeconds, int endSeconds) {
    return '${startSeconds}s - ${endSeconds}s (Max ${maxStatusSeconds}s)';
  }
}
