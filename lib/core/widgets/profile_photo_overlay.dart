import 'package:flutter/material.dart';
import '../localization/app_lang.dart';
import '../localization/app_strings.dart';
import '../localization/script_purity.dart';

/// Bottom-only gradient scrim leaving the upper ~75% of the photo untouched.
/// Renders pure localized `name • age` and `location` lines with soft shadow.
class ProfilePhotoOverlay extends StatelessWidget {
  final String name;
  final int age;
  final String location;

  const ProfilePhotoOverlay({
    super.key,
    required this.name,
    required this.age,
    required this.location,
  });

  static const _shadow = [
    Shadow(blurRadius: 6, color: Colors.black54, offset: Offset(0, 1)),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = resolveAppLang(context);
    final ageLabel = AppStrings.of(context, 'ageShort', args: {'age': '$age'});
    final cleanName = name.trim();
    final header = cleanName.isNotEmpty ? '$cleanName • $ageLabel' : ageLabel;
    final cleanLoc = location.trim();
    final displayLoc = cleanLoc.isNotEmpty
        ? enforceScriptPurity(cleanLoc, lang, fallback: '')
        : '';

    return Positioned.fill(
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment(0, 0.45),
            end: Alignment.bottomCenter,
            colors: [Colors.transparent, Color(0xB3000000)],
          ),
        ),
        child: Align(
          alignment: Alignment.bottomLeft,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  header,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white, fontSize: 13.5,
                    fontWeight: FontWeight.w700, shadows: _shadow,
                  ),
                ),
                if (displayLoc.isNotEmpty) ...[
                  const SizedBox(height: 1),
                  Text(
                    displayLoc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white, fontSize: 11,
                      fontWeight: FontWeight.w500, shadows: _shadow,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
