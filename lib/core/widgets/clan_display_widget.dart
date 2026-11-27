import 'package:flutter/material.dart';
import '../../core/models/models.dart';
import '../../features/clan_feed/tharavadu_list.dart';

/// Centralized Common Widget for displaying Kurichiyar Clan (തറവാട്) names across the app.
/// 
/// Guarantees:
/// 1. Real-time Admin Sync: Listens to [TharavaduService.instance] so edits in the admin panel
///    immediately reflect on all screens without caching or state lag.
/// 2. Preserves Full Names: Ensures identical sub-names (e.g., 'Edappadi Edappadi', 'Edamana Edamana')
///    are never truncated, stripped, or split.
/// 3. Uniform presentation across registration, profile view, profile edit, lists, cards, and admin screens.
class ClanDisplayWidget extends StatelessWidget {
  /// The integer ID of the clan (e.g., profile.fatherClanId, profile.motherClanId).
  final int? clanId;

  /// The raw string name of the clan (e.g., profile.fatherTharavadu, profile.motherTharavadu).
  final String? clanName;

  /// Optional sub-name/sub-tharavad/house name (e.g., 'ചായമിൽ', 'കൊടങ്ങേല').
  final String? subName;

  /// Direct [Clan] object if already resolved.
  final Clan? clan;

  /// Optional prefix label (e.g., 'പിതൃ ഗോത്രം: ', 'മാതൃ ഗോത്രം: ', 'തറവാട്: ').
  final String? label;

  /// Custom TextStyle for the clan name text.
  final TextStyle? style;

  /// Custom TextStyle for the label prefix.
  final TextStyle? labelStyle;

  /// Whether to display a styled moiety badge ([പന്തി] / [ബന്ധു]).
  final bool showMoietyBadge;

  /// Whether to format the text with moiety in parenthesis e.g. "പന്തി (പേര്)".
  final bool showMoietyText;

  /// Optional leading icon (e.g., Icons.man, Icons.woman, Icons.account_tree).
  final IconData? icon;

  /// Optional color for the leading icon.
  final Color? iconColor;

  /// Optional size for the leading icon.
  final double? iconSize;

  /// Highlight as Mother Clan (Red Accent theme).
  final bool isMotherClan;

  /// Highlight as Father Clan (Navy/Indigo theme).
  final bool isFatherClan;

  /// Fallback text if no clan is set or resolved.
  final String fallbackText;

  /// Maximum lines for text rendering.
  final int? maxLines;

  /// Overflow strategy (defaults to TextOverflow.ellipsis).
  final TextOverflow overflow;

  const ClanDisplayWidget({
    super.key,
    this.clanId,
    this.clanName,
    this.subName,
    this.clan,
    this.label,
    this.style,
    this.labelStyle,
    this.showMoietyBadge = false,
    this.showMoietyText = false,
    this.icon,
    this.iconColor,
    this.iconSize = 16,
    this.isMotherClan = false,
    this.isFatherClan = false,
    this.fallbackText = 'രേഖപ്പെടുത്തിയിട്ടില്ല',
    this.maxLines = 1,
    this.overflow = TextOverflow.ellipsis,
  });

  /// Static helper to resolve and format a clan name string with identical sub-names preserved.
  static String resolveClanName({
    int? clanId,
    String? rawName,
    String? subName,
    Clan? clan,
    String fallback = 'രേഖപ്പെടുത്തിയിട്ടില്ല',
    bool withMoiety = false,
  }) {
    Clan? resolved = clan;
    if (resolved == null && clanId != null && clanId > 0) {
      resolved = TharavaduService.getClanById(clanId);
    }
    if (resolved == null && rawName != null && rawName.trim().isNotEmpty) {
      resolved = TharavaduService.getClanByName(rawName.trim());
    }

    if (resolved != null) {
      String fullClanName = resolved.name.trim();
      if (fullClanName.isEmpty) {
        fullClanName = resolved.nameMl.isNotEmpty ? resolved.nameMl : resolved.nameEn;
      }

      // If an explicit subName was passed and not yet contained in the resolved name
      if (subName != null && subName.trim().isNotEmpty) {
        final cleanSub = subName.trim();
        final subLower = cleanSub.toLowerCase();
        final fullLower = fullClanName.toLowerCase();
        final doubledSub = '$subLower $subLower';
        if (fullLower == doubledSub || fullLower.contains(doubledSub)) {
          // already contains doubled subName, preserve as is
        } else if (fullLower == subLower) {
          fullClanName = '$fullClanName $cleanSub'.trim();
        } else if (!fullLower.contains(subLower)) {
          fullClanName = '$fullClanName $cleanSub'.trim();
        }
      } else if (resolved.subName.isNotEmpty) {
        final rSub = resolved.subName.trim();
        final rSubLower = rSub.toLowerCase();
        final fullLower = fullClanName.toLowerCase();
        if (!fullLower.contains(rSubLower)) {
          fullClanName = '$fullClanName $rSub'.trim();
        }
      }

      if (withMoiety) {
        final group = resolved.isBandhu ? 'ബന്ധു' : 'പന്തി';
        return '$group ($fullClanName)';
      }
      return fullClanName;
    }

    if (rawName != null && rawName.trim().isNotEmpty) {
      String base = rawName.trim();
      if (subName != null && subName.trim().isNotEmpty) {
        final cleanSub = subName.trim();
        final subLower = cleanSub.toLowerCase();
        final baseLower = base.toLowerCase();
        final doubledSub = '$subLower $subLower';
        if (baseLower == doubledSub || baseLower.contains(doubledSub)) {
          // already contains doubled subName, preserve as is
        } else if (baseLower == subLower) {
          base = '$base $cleanSub'.trim();
        } else if (!baseLower.contains(subLower)) {
          base = '$base $cleanSub'.trim();
        }
      }
      return base;
    }

    if (subName != null && subName.trim().isNotEmpty) {
      return subName.trim();
    }

    return fallback;
  }

  /// മെയിൻ തറവാടും സബ്-നെയിമും ഒരേ വരിയിൽ കാണിക്കാൻ:
  /// Text('തറവാട്: ${userData['taravad'] ?? ''} ${userData['sub_taravad'] ?? ''}', style: TextStyle(fontSize: 14))
  static Widget fromUserData(
    Map<String, dynamic>? userData, {
    TextStyle style = const TextStyle(fontSize: 14),
    String prefix = 'തറവാട്: ',
  }) {
    if (userData == null) return Text('$prefix-', style: style);
    final String mainT = (userData['taravad'] ??
            userData['tharavad'] ??
            userData['tharavadu'] ??
            userData['clan_name'] ??
            '')
        .toString()
        .trim();
    final String subT = (userData['sub_taravad'] ??
            userData['sub_tharavad'] ??
            userData['sub_tharavadu'] ??
            userData['sub_name'] ??
            userData['subName'] ??
            '')
        .toString()
        .trim();

    final String? houseName = (userData['house_name'] ??
            userData['houseName'] ??
            userData['family_house_name'] ??
            userData['familyHouseName'])
        ?.toString()
        .trim();

    String cleanMainT = mainT;
    String cleanSubT = subT;

    if (houseName != null && houseName.isNotEmpty) {
      cleanMainT = cleanMainT
          .replaceAll(RegExp(RegExp.escape(houseName), caseSensitive: false), '')
          .replaceAll(RegExp(r'\(\s*\)'), '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      final hLower = houseName.toLowerCase();
      if (cleanSubT.toLowerCase() == hLower ||
          cleanSubT.toLowerCase().replaceAll(RegExp(r'\s+'), '') ==
              hLower.replaceAll(RegExp(r'\s+'), '')) {
        cleanSubT = '';
      }
    }

    String combined = cleanMainT;
    if (cleanSubT.isNotEmpty && !cleanMainT.contains(cleanSubT)) {
      combined = cleanMainT.isNotEmpty ? '$cleanMainT $cleanSubT' : cleanSubT;
    }

    return Text(
      '$prefix$combined',
      style: style,
    );
  }

  /// മെയിൻ തറവാടും സബ് തറവാടും രണ്ട് വരികളിലായി (Column) കാണിക്കാൻ:
  /// Column(
  ///   crossAxisAlignment: CrossAxisAlignment.start,
  ///   children: [
  ///     Text('തറവാട്: ${userData['taravad'] ?? "ലഭ്യമല്ല"}'),
  ///     Text('സബ് തറവാട്: ${userData['sub_taravad'] ?? "ലഭ്യമല്ല"}'),
  ///   ],
  /// )
  static Widget fromUserDataColumn(
    Map<String, dynamic>? userData, {
    TextStyle? style,
    TextStyle? subStyle,
    CrossAxisAlignment crossAxisAlignment = CrossAxisAlignment.start,
    String fallbackText = 'ലഭ്യമല്ല',
  }) {
    final Map<String, dynamic> data = userData ?? const {};
    final String mainT = (data['taravad'] ??
            data['tharavad'] ??
            data['tharavadu'] ??
            data['clan_name'] ??
            fallbackText)
        .toString()
        .trim();
    final String subT = (data['sub_taravad'] ??
            data['sub_tharavad'] ??
            data['sub_tharavadu'] ??
            data['sub_name'] ??
            data['subName'] ??
            fallbackText)
        .toString()
        .trim();

    final String? houseName = (data['house_name'] ??
            data['houseName'] ??
            data['family_house_name'] ??
            data['familyHouseName'])
        ?.toString()
        .trim();

    String cleanMainT = mainT;
    String cleanSubT = subT;

    if (houseName != null && houseName.isNotEmpty) {
      cleanMainT = cleanMainT
          .replaceAll(RegExp(RegExp.escape(houseName), caseSensitive: false), '')
          .replaceAll(RegExp(r'\(\s*\)'), '')
          .replaceAll(RegExp(r'\s{2,}'), ' ')
          .trim();
      final hLower = houseName.toLowerCase();
      if (cleanSubT.toLowerCase() == hLower ||
          cleanSubT.toLowerCase().replaceAll(RegExp(r'\s+'), '') ==
              hLower.replaceAll(RegExp(r'\s+'), '')) {
        cleanSubT = fallbackText;
      }
    }

    return Column(
      crossAxisAlignment: crossAxisAlignment,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'തറവാട്: ${cleanMainT.isEmpty ? fallbackText : cleanMainT}',
          style: style,
        ),
        Text(
          'സബ് തറവാട്: ${cleanSubT.isEmpty ? fallbackText : cleanSubT}',
          style: subStyle ?? style,
        ),
      ],
    );
  }

  /// ഫോർമാറ്റിംഗ്: '${clan?.tharavadName ?? 'Tharavadu'}${clan?.subTharavadName != null ? ' (${clan!.subTharavadName})' : ''}'
  static Widget formatWithSubTharavad(
    Clan? clan, {
    String fallback = 'Tharavadu',
    TextStyle? style,
    int? maxLines = 1,
    TextOverflow overflow = TextOverflow.ellipsis,
  }) {
    final mainName = clan?.tharavadName ?? fallback;
    final sub = clan?.subTharavadName;
    final text = (sub != null && sub.isNotEmpty && !mainName.contains(sub))
        ? '$mainName ($sub)'
        : mainName;

    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: TharavaduService.instance,
      builder: (context, _) {
        Clan? resolved = clan;
        if (resolved == null && clanId != null && clanId! > 0) {
          resolved = TharavaduService.getClanById(clanId!);
        }
        if (resolved == null && clanName != null && clanName!.trim().isNotEmpty) {
          resolved = TharavaduService.getClanByName(clanName!.trim());
        }

        String displayName = fallbackText;
        if (resolved != null) {
          final String fullClanName = resolved.subName.isNotEmpty && !resolved.nameMl.contains(resolved.subName)
              ? '${resolved.nameMl} ${resolved.subName}'
              : resolved.nameMl;
          displayName = fullClanName.isNotEmpty ? fullClanName.trim() : resolved.name.trim();

          // If clanName has additional sub-branch information not in resolved (e.g. passed a combined string)
          if (clanName != null && clanName!.trim().isNotEmpty) {
            final cName = clanName!.trim();
            if (cName.length > displayName.length && cName.toLowerCase().contains(displayName.toLowerCase())) {
              displayName = cName;
            }
          }
        } else if (clanName != null && clanName!.trim().isNotEmpty) {
          final cName = clanName!.trim();
          if (fallbackText != 'രേഖപ്പെടുത്തിയിട്ടില്ല' &&
              fallbackText.isNotEmpty &&
              fallbackText.contains(cName)) {
            displayName = fallbackText;
          } else {
            displayName = cName;
          }
        }

        if (subName != null && subName!.trim().isNotEmpty && !displayName.toLowerCase().contains(subName!.trim().toLowerCase())) {
          displayName = displayName == fallbackText ? subName!.trim() : '$displayName ${subName!.trim()}'.trim();
        }

        final bool isUnknown = displayName == fallbackText;
        final bool isBandhu = resolved?.isBandhu ??
            (displayName.contains('ബന്ധു') ||
                (clanName?.toLowerCase().contains('bandhu') ?? false));

        final Color defaultTextColor = isUnknown
            ? const Color(0xFF94A3B8)
            : (isMotherClan
                ? const Color(0xFFDC2626)
                : (isFatherClan
                    ? const Color(0xFF000080)
                    : const Color(0xFF1E293B)));

        final effectiveStyle = style ??
            TextStyle(
              fontSize: 14,
              fontWeight: isUnknown ? FontWeight.normal : FontWeight.w600,
              color: defaultTextColor,
            );

        final String finalDisplayText = (showMoietyText && resolved != null)
            ? '${isBandhu ? 'ബന്ധു' : 'പന്തി'} ($displayName)'
            : displayName;

        Widget content = Text.rich(
          TextSpan(
            children: [
              if (label != null && label!.isNotEmpty)
                TextSpan(
                  text: label,
                  style: labelStyle ??
                      TextStyle(
                        fontSize: effectiveStyle.fontSize != null
                            ? effectiveStyle.fontSize! * 0.95
                            : 13,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF64748B),
                      ),
                ),
              TextSpan(
                text: finalDisplayText,
                style: effectiveStyle,
              ),
            ],
          ),
          maxLines: maxLines,
          overflow: overflow,
        );

        if (showMoietyBadge && resolved != null) {
          final badgeColor = isBandhu ? const Color(0xFFDC2626) : const Color(0xFF000080);
          final badgeBg = isBandhu ? const Color(0xFFFEE2E2) : const Color(0xFFE0E7FF);
          final badgeText = isBandhu ? 'ബന്ധു' : 'പന്തി';

          content = Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                margin: const EdgeInsets.only(right: 6),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.3)),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
              Flexible(child: content),
            ],
          );
        }

        if (icon != null) {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: iconSize,
                color: iconColor ?? defaultTextColor,
              ),
              const SizedBox(width: 5),
              Flexible(child: content),
            ],
          );
        }

        return content;
      },
    );
  }
}
