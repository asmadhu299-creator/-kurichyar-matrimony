import 'package:flutter/material.dart';
import '../services/registration_localizer.dart';

/// Displays the detected or uploaded Step 7 ID card indicator without blocking
/// uploads if the user initially picked a different dropdown option.
class IdDetectedCardBadge extends StatelessWidget {
  final String? detectedType;
  final String selectedType;

  const IdDetectedCardBadge({
    super.key,
    required this.detectedType,
    required this.selectedType,
  });

  @override
  Widget build(BuildContext context) {
    final activeType =
        (detectedType != null && detectedType!.trim().isNotEmpty)
            ? detectedType!.trim()
            : selectedType;
    final localizedCardName =
        RegistrationLocalizer.getOptionLabel(activeType, context);
    final bool isAutoDetected =
        detectedType != null && detectedType!.trim().isNotEmpty;
    final String label = isAutoDetected
        ? RegistrationLocalizer.tr(
            context,
            ml: 'തിരിച്ചറിഞ്ഞ കാർഡ്: $localizedCardName',
            en: 'Detected Card: $localizedCardName',
            hi: 'पहचाना गया कार्ड: $localizedCardName',
          )
        : RegistrationLocalizer.tr(
            context,
            ml: 'അപ്‌ലോഡ് ചെയ്ത രേഖ: $localizedCardName',
            en: 'Uploaded Card: $localizedCardName',
            hi: 'अपलोड किया गया कार्ड: $localizedCardName',
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFECFDF5),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFA7F3D0)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.badge_outlined,
            size: 18,
            color: Color(0xFF047857),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: Color(0xFF065F46),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
