import 'package:flutter/material.dart';
import '../../models/person_model.dart';
import '../utils/photo_helper.dart';

/// 👨‍👩‍👧‍👦 കുടുംബാംഗ പ്രൊഫൈൽ കാർഡ് (Family Member Card)
/// ഫാമിലി ട്രീയിലും പ്രൊഫൈൽ ലിസ്റ്റുകളിലും ഓരോ കുടുംബാംഗത്തെയും
/// റോയൽ തീമിൽ പ്രദർശിപ്പിക്കുന്നതിനുള്ള മനോഹരമായ കാർഡ് വിഡ്ജറ്റ്.
class FamilyMemberCard extends StatelessWidget {
  final String name;
  final String tharavadu;
  final String relationRole;
  final String? photoUrl;
  final bool isSelf;
  final bool isLocked;
  final bool isDeceased;
  final String? motherType; // 'biological' (സ്വന്തം അമ്മ) or 'step' (ഇളയമ്മ / രണ്ടാം ഭാര്യ)
  final String? approxBirthYear;
  final String? kinshipTitle;
  final bool isCustodian;
  final VoidCallback? onPhotoTap;
  final VoidCallback? onEditTap;

  const FamilyMemberCard({
    super.key,
    required this.name,
    required this.tharavadu,
    required this.relationRole,
    this.photoUrl,
    this.isSelf = false,
    this.isLocked = false,
    this.isDeceased = false,
    this.motherType,
    this.approxBirthYear,
    this.kinshipTitle,
    this.isCustodian = false,
    this.onPhotoTap,
    this.onEditTap,
  });

  /// PersonModel-ൽ നിന്ന് നേരിട്ട് കാർഡ് നിർമ്മിക്കുന്നതിനുള്ള ഫാക്ടറി
  factory FamilyMemberCard.fromPersonModel({
    Key? key,
    required PersonModel person,
    bool isSelf = false,
    bool isLocked = false,
    bool isCustodian = false,
    VoidCallback? onPhotoTap,
    VoidCallback? onEditTap,
  }) {
    return FamilyMemberCard(
      key: key,
      name: person.name,
      tharavadu: person.tharavadu,
      relationRole: person.relationRole.isNotEmpty
          ? person.relationRole
          : (isSelf ? 'ഞാൻ' : ''),
      photoUrl: person.photoUrl,
      isSelf: isSelf,
      isLocked: isLocked,
      isDeceased: person.isDeceased,
      motherType: person.motherType,
      approxBirthYear: person.birthYear,
      kinshipTitle: person.kinshipTitle,
      isCustodian: isCustodian || (!isSelf && person.isDeceased),
      onPhotoTap: onPhotoTap,
      onEditTap: onEditTap,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool isFather = relationRole.contains('അച്ഛൻ') || relationRole.contains('പിതാവ്') || relationRole.toLowerCase().contains('father');
    final bool isMother = (relationRole.contains('അമ്മ') || relationRole.toLowerCase().contains('mother')) &&
        !relationRole.contains('ഇളയമ്മ') &&
        !relationRole.contains('രണ്ടാം');

    String effectiveRelationRole = relationRole;
    String? effectiveMotherType = motherType;
    String? effectiveKinshipTitle = kinshipTitle;

    if (isFather) {
      effectiveRelationRole = 'അച്ഛൻ';
      if (effectiveKinshipTitle != null) {
        final k = effectiveKinshipTitle.toLowerCase();
        if (k.contains('വല്യച്ഛൻ') || k.contains('വലിയച്ഛൻ') || k.contains('മൂത്തച്ഛൻ') || k.contains('valyachan')) {
          effectiveKinshipTitle = null;
        }
      }
    } else if (isMother) {
      effectiveRelationRole = 'സ്വന്തം അമ്മ';
      effectiveMotherType = 'biological';
      if (effectiveKinshipTitle != null) {
        final k = effectiveKinshipTitle.toLowerCase();
        if (k.contains('വലിയമ്മ') || k.contains('വല്യമ്മ') || k.contains('valyamma') || k.contains('ഇളയമ്മ') || k.contains('ചിറ്റമ്മ')) {
          effectiveKinshipTitle = null;
        }
      }
    }

    final bool isFemale = effectiveRelationRole.contains('അമ്മ') ||
        effectiveRelationRole.contains('മാതാവ്') ||
        effectiveRelationRole.contains('ഭാര്യ') ||
        effectiveRelationRole.contains('മകൾ') ||
        effectiveRelationRole.contains('പെങ്ങൾ') ||
        effectiveRelationRole.contains('സഹോദരി') ||
        effectiveRelationRole.contains('നാത്തൂൻ') ||
        effectiveRelationRole.contains('അമ്മായി');

    final String deceasedBadgeText = isFemale ? '🕊️ പരേതയായ' : '🕊️ പരേതനായ';

    final Color cardBg = isDeceased
        ? const Color(0xFFF7F8F9) // മൃദുവായ മ്യൂട്ടഡ് സ്ലേറ്റ് കളർ
        : (isSelf ? const Color(0xFFFFF9E6) : const Color(0xFFF9F7F2));

    final Color borderColor = isDeceased
        ? const Color(0xFFB0BEC5)
        : (isSelf ? const Color(0xFFD4AF37) : const Color(0xFFD1C7B7));

    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: borderColor,
          width: isSelf ? 2.0 : 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: isSelf
                ? const Color(0xFFD4AF37).withValues(alpha: 0.2)
                : (isDeceased ? Colors.black.withValues(alpha: 0.03) : Colors.black12),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 🕊️ പരേതർ ബാഡ്ജ് (Deceased State Badge)
          if (isDeceased) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF455A64), // ശാന്തമായ സ്ലേറ്റ് ബാഡ്ജ്
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                deceasedBadgeText,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],

          // ഫോട്ടോ & ക്യാമറ ബട്ടൺ
          Stack(
            children: [
              Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isDeceased
                        ? const Color(0xFF90A4AE)
                        : const Color(0xFFC5A059),
                    width: 2.5,
                  ),
                ),
                child: CircleAvatar(
                  radius: 36,
                  backgroundColor: isDeceased
                      ? const Color(0xFFECEFF1)
                      : const Color(0xFFE8DFD1),
                  backgroundImage: getSafeImageProvider(photoUrl),
                  child: getSafeImageProvider(photoUrl) == null
                      ? Icon(
                          Icons.person,
                          size: 40,
                          color: isDeceased
                              ? const Color(0xFF78909C)
                              : const Color(0xFF8C7355),
                        )
                      : null,
                ),
              ),
              // സ്വന്തം പ്രൊഫൈൽ അല്ലെങ്കിൽ പരേതരായ പൂർവ്വികർക്ക് കസ്റ്റോഡിയൻ അവകാശമുണ്ടെങ്കിൽ ക്യാമറ ഐക്കൺ കാണിക്കും
              if (isSelf || isCustodian)
                Positioned(
                  bottom: 0,
                  right: 0,
                  child: InkWell(
                    onTap: onPhotoTap,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: isCustodian ? const Color(0xFF37474F) : Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: const [BoxShadow(color: Colors.black26, blurRadius: 4)],
                      ),
                      child: Icon(
                        Icons.camera_alt,
                        size: 14,
                        color: isCustodian ? const Color(0xFFECEFF1) : const Color(0xFF5A4A3A),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),

          // പേര്
          Text(
            name,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: isDeceased ? const Color(0xFF37474F) : const Color(0xFF0F1E36),
            ),
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),

          // തറവാട് / വീട്ടുപേര് (പരേതരുടെ തറവാട് മാറ്റമില്ലാതെ വ്യക്തമായി സൂക്ഷിക്കുന്നു)
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: isDeceased ? const Color(0xFFECEFF1) : const Color(0xFFF3EFE6),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    tharavadu.isNotEmpty ? tharavadu : 'തറവാട് ചേർത്തിട്ടില്ല',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: isDeceased ? const Color(0xFF263238) : const Color(0xFF6E5D4F),
                      fontWeight: FontWeight.w600,
                    ),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ),
              if (isLocked) ...[
                const SizedBox(width: 4),
                const Icon(Icons.lock, size: 12, color: Colors.grey),
              ],
            ],
          ),
          // 🌿 ഉദ്ദേശ ജനന വർഷം (Approximate Birth Year)
          if (approxBirthYear != null && approxBirthYear!.isNotEmpty) ...[
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFFECEFF1),
                borderRadius: BorderRadius.circular(5),
              ),
              child: Text(
                'ജനനം: ~$approxBirthYear',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF455A64),
                ),
              ),
            ),
          ],
          // 🏛️ ബന്ധുത്വ പദവി (Computed Kinship Title: വല്യച്ഛൻ, ചിറ്റപ്പൻ, മാമൻ...)
          if (effectiveKinshipTitle != null && effectiveKinshipTitle.isNotEmpty) ...[
            const SizedBox(height: 3),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
              decoration: BoxDecoration(
                color: const Color(0xFFEFEBE9),
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: const Color(0xFFD7CCC8), width: 0.8),
              ),
              child: Text(
                'പദവി: $effectiveKinshipTitle',
                style: const TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF4E342E),
                ),
              ),
            ),
          ],
          const SizedBox(height: 8),

          // പെറ്റമ്മ / ഇളയമ്മ ലേബൽ (Biological Mother vs Step-Mother)
          if (effectiveMotherType != null && effectiveMotherType.isNotEmpty) ...[
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: effectiveMotherType == 'biological'
                    ? const Color(0xFFE8F5E9)
                    : const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: effectiveMotherType == 'biological'
                      ? Colors.green.shade400
                      : Colors.orange.shade400,
                  width: 0.8,
                ),
              ),
              child: Text(
                effectiveMotherType == 'biological'
                    ? 'സ്വന്തം അമ്മ'
                    : 'ഇളയമ്മ / രണ്ടാം ഭാര്യ',
                style: TextStyle(
                  fontSize: 9.5,
                  fontWeight: FontWeight.bold,
                  color: effectiveMotherType == 'biological'
                      ? const Color(0xFF1B5E20)
                      : const Color(0xFFE65100),
                ),
              ),
            ),
          ],

          // റിലേഷൻ ബാഡ്ജ് (അച്ഛൻ, അമ്മ, ഞാൻ...)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 6),
            decoration: BoxDecoration(
              color: isDeceased
                  ? const Color(0xFF607D8B) // മ്യൂട്ടഡ് റോയൽ ഗ്രേ ബാഡ്ജ്
                  : const Color(0xFF8C6D46), // റോയൽ ബ്രൗൺ ബാഡ്ജ്
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              effectiveRelationRole,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          // തിരുത്തൽ / കസ്റ്റോഡിയൻ ബട്ടൺ
          if ((isSelf || isCustodian) && onEditTap != null) ...[
            const SizedBox(height: 6),
            InkWell(
              onTap: onEditTap,
              borderRadius: BorderRadius.circular(6),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 4),
                decoration: BoxDecoration(
                  color: isCustodian ? const Color(0xFF37474F) : const Color(0xFF0F1E36),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.edit,
                      size: 11,
                      color: isCustodian ? const Color(0xFFECEFF1) : const Color(0xFFF7D070),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isCustodian ? 'കസ്റ്റോഡിയൻ തിരുത്തൽ' : 'തിരുത്തുക',
                      style: TextStyle(
                        fontSize: 10,
                        color: isCustodian ? const Color(0xFFECEFF1) : const Color(0xFFF7D070),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
