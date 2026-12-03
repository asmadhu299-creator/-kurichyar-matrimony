import 'package:flutter/material.dart';
import '../models/enums.dart';
import '../utils/failed_image_cache_helper.dart';
import '../utils/photo_helper.dart';

/// 👤 പ്രൊഫൈൽ കാർഡിലെ ഫോട്ടോ വിഡ്ജറ്റ് (Profile Card Photo Avatar)
/// ലോഗിൻ ചെയ്ത ആളുടെ സ്വന്തം കാർഡ് ആണെങ്കിൽ മാത്രം ക്യാമറ / എഡിറ്റ് ഐക്കൺ കാണിക്കുന്നു.
///
/// ```dart
/// PersonProfileAvatar(
///   person: person,
///   currentUserId: currentUserId,
///   onPickPhoto: (id) => _pickAndUploadPhoto(id),
/// )
/// ```
class PersonProfileAvatar extends StatelessWidget {
  final dynamic person; // PersonModel, PersonNode, UserProfile, or Map
  final String? currentUserId;
  final Function(String personId)? onPickPhoto;
  final double radius;

  const PersonProfileAvatar({
    super.key,
    required this.person,
    this.currentUserId,
    this.onPickPhoto,
    this.radius = 30,
  });

  @override
  Widget build(BuildContext context) {
    final String personId = _getId(person);
    final bool isMale = _getIsMale(person);
    final ImageProvider? imgProvider = getSafeImageProvider(person);

    return Stack(
      clipBehavior: Clip.none,
      children: [
        CircleAvatar(
          radius: radius,
          backgroundColor: Colors.grey.shade200,
          backgroundImage: imgProvider,
          onBackgroundImageError: (exception, stackTrace) {
            final rawUrl = _getPhotoUrl(person);
            if (rawUrl != null) FailedImageCacheHelper.markUrlFailed(rawUrl);
            debugPrint('[PersonProfileAvatar] Notice loading avatar image: $exception');
          },
          child: imgProvider == null
              ? Icon(
                  isMale ? Icons.man : Icons.woman,
                  size: radius * 1.1,
                  color: Colors.grey.shade700,
                )
              : null,
        ),

        // ലോഗിൻ ചെയ്ത ആളുടെ സ്വന്തം കാർഡ് ആണെങ്കിൽ മാത്രം ക്യാമറ / എഡിറ്റ് ഐക്കൺ കാണിക്കുക
        if (currentUserId != null && currentUserId == personId && personId.isNotEmpty)
          Positioned(
            bottom: 0,
            right: 0,
            child: InkWell(
              onTap: () {
                // സ്വന്തം ഫോണിൽ നിന്ന് ഫോട്ടോ സെലക്ട് ചെയ്യാനുള്ള ഫംഗ്ഷൻ
                if (onPickPhoto != null) {
                  onPickPhoto!(personId);
                }
              },
              child: const CircleAvatar(
                radius: 12,
                backgroundColor: Colors.amber,
                child: Icon(Icons.camera_alt, size: 14, color: Colors.black),
              ),
            ),
          ),
      ],
    );
  }

  static String? _getPhotoUrl(dynamic p) {
    if (p == null) return null;
    final url = getSafePhotoUrl(p);
    return url.isNotEmpty ? url : null;
  }

  static String _getId(dynamic p) {
    if (p == null) return '';
    try {
      if (p is Map) {
        return (p['id'] ?? p['uid'] ?? p['user_id'] ?? '').toString();
      }
      return (p.id ?? p.uid ?? '')?.toString() ?? '';
    } catch (_) {
      return '';
    }
  }

  static bool _getIsMale(dynamic p) {
    if (p == null) return true;
    try {
      if (p is Map) {
        final g = (p['gender'] ?? p['sex'])?.toString().toLowerCase();
        if (g != null && (g == 'female' || g == 'f' || g == 'സ്ത്രീ')) {
          return false;
        }
        return true;
      }
      if (p.isMale != null) return p.isMale as bool;
      if (p.gender != null) {
        if (p.gender is Gender) return p.gender == Gender.male;
        final g = p.gender.toString().toLowerCase();
        return g != 'female' && g != 'f' && g != 'സ്ത്രീ';
      }
      return true;
    } catch (_) {
      return true;
    }
  }
}

/// 🏷️ പേരിന് താഴെ തറവാട് ഡിസ്പ്ലേ ചെയ്യാനുള്ള വിഡ്ജറ്റ് (Person Tharavadu Text)
/// ഡാറ്റാബേസിൽ നിന്നുള്ള ഒറിജിനൽ വാല്യൂ സ്ക്രീനിലെ സ്റ്റൈലിന് അനുസരിച്ച് കാണിക്കുന്നു.
class PersonTharavaduText extends StatelessWidget {
  final dynamic person; // PersonModel, Map, or String
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  const PersonTharavaduText({
    super.key,
    required this.person,
    this.style,
    this.textAlign = TextAlign.center,
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  @override
  Widget build(BuildContext context) {
    final String tharavadu = _getTharavadu(person);

    // പേരിന് താഴെ തറവാട് ഡിസ്പ്ലേ ചെയ്യുമ്പോൾ
    return Text(
      tharavadu, // ഡാറ്റാബേസിൽ നിന്നുള്ള ഒറിജിനൽ വാല്യൂ
      style: TextStyle(
        fontSize: 14,
        color: Colors.brown[700], // സ്ക്രീനിലെ സ്റ്റൈലിന് അനുസരിച്ച്
        fontWeight: FontWeight.w500,
      ).merge(style),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  static String _getTharavadu(dynamic p) {
    if (p == null) return 'തറവാട് ലഭ്യമല്ല';
    if (p is String) return p.trim().isNotEmpty ? p.trim() : 'തറവാട് ലഭ്യമല്ല';
    try {
      if (p is Map) {
        final candidates = [
          p['tharavadu'],
          p['tharavad'],
          p['taravadu'],
          p['taravad'],
          p['mother_tharavadu'],
          p['motherTharavadu'],
          p['family_house_name'],
          p['tharavadu_name'],
          p['clan_name'],
        ];
        for (final c in candidates) {
          if (c != null && c.toString().trim().isNotEmpty && c.toString().trim() != 'തറവാട് ലഭ്യമല്ല') {
            return c.toString().trim();
          }
        }
      } else {
        final t = p.tharavadu ?? p.motherTharavadu ?? p.houseName;
        if (t != null && t.toString().trim().isNotEmpty && t.toString().trim() != 'തറവാട് ലഭ്യമല്ല') {
          return t.toString().trim();
        }
      }
      return 'തറവാട് ലഭ്യമല്ല';
    } catch (_) {
      return 'തറവാട് ലഭ്യമല്ല';
    }
  }
}
