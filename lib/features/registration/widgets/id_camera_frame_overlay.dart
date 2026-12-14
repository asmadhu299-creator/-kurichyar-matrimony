import 'package:flutter/material.dart';

/// Card-aligned framing overlay, auto-capture status, and dark-room flash pill.
class IdCameraFrameOverlay extends StatelessWidget {
  final bool isLowLight;
  final bool isFlashOn;
  final bool cardDetected;
  final bool autoCapturing;

  const IdCameraFrameOverlay({
    super.key,
    required this.isLowLight,
    required this.isFlashOn,
    this.cardDetected = false,
    this.autoCapturing = false,
  });

  @override
  Widget build(BuildContext context) {
    final Color frameColor = (cardDetected || autoCapturing)
        ? const Color(0xFF22C55E)
        : const Color(0xFFFFD700);
    final String guideText = autoCapturing
        ? 'AI കാർഡ് ക്യാപ്ചർ ചെയ്യുന്നു...'
        : (cardDetected
            ? 'കാർഡ് കണ്ടെത്തി ✓ അനക്കാതെ പിടിക്കുക (സ്വയം എടുക്കും)'
            : 'കാർഡ് ഫ്രെയിമിൽ കാണിക്കുക — സ്വയം ഫോട്ടോ എടുക്കും');

    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final frameWidth = constraints.maxWidth * 0.88;
          final frameHeight =
              (frameWidth / 1.586).clamp(140.0, constraints.maxHeight * 0.65);

          return Stack(
            children: [
              Positioned.fill(
                child: ColorFiltered(
                  colorFilter: ColorFilter.mode(
                    Colors.black.withValues(alpha: 0.48),
                    BlendMode.srcOut,
                  ),
                  child: Stack(
                    children: [
                      Container(
                        decoration: const BoxDecoration(
                          color: Colors.black,
                          backgroundBlendMode: BlendMode.dstOut,
                        ),
                      ),
                      Center(
                        child: Container(
                          width: frameWidth,
                          height: frameHeight,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: frameWidth,
                  height: frameHeight,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: frameColor,
                      width: (cardDetected || autoCapturing) ? 3.2 : 2.5,
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 16,
                left: 16,
                right: 16,
                child: Column(
                  children: [
                    if (isLowLight || isFlashOn)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        margin: const EdgeInsets.only(bottom: 8),
                        decoration: BoxDecoration(
                          color: Colors.black87,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFFFD700)),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isFlashOn
                                  ? Icons.flash_on
                                  : Icons.wb_sunny_outlined,
                              color: const Color(0xFFFFD700),
                              size: 16,
                            ),
                            const SizedBox(width: 6),
                            Flexible(
                              child: Text(
                                isFlashOn
                                    ? 'കുറഞ്ഞ വെളിച്ചം: ഫ്ലാഷ് ഓൺ ആണ്'
                                    : 'കുറഞ്ഞ വെളിച്ചം: ഓട്ടോ ഫ്ലാഷ് തയ്യാറാണ്',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: (cardDetected || autoCapturing)
                            ? const Color(0xFF064E3B)
                            : Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: frameColor, width: 1),
                      ),
                      child: Text(
                        guideText,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
