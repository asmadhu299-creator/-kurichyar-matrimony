import '../models/models.dart';

const _ignoredPlaceholders = <String>{
  'unknown',
  'null',
  'undefined',
  'guest',
  'guest user',
  'member',
  'user',
  'user name',
  'new member',
  'അംഗം',
  'അജ്ഞാതൻ',
  'सदस्य',
};

/// Resolves a valid, non-placeholder profile display name or returns `''`.
String resolveValidProfileName({
  UserProfile? profile,
  Map<String, dynamic>? rawData,
  List<dynamic> extraCandidates = const [],
}) {
  final raw = rawData ?? profile?.rawProfileData;
  final candidates = <dynamic>[
    ...extraCandidates,
    profile?.fullName,
    profile?.name,
    raw?['full_name'],
    raw?['fullName'],
    raw?['display_name'],
    raw?['displayName'],
    raw?['name'],
    raw?['candidate_name'],
    raw?['candidateName'],
    raw?['user_name'],
    raw?['userName'],
    raw?['member_name'],
    raw?['memberName'],
    raw?['first_name'],
    raw?['firstName'],
  ];

  for (final candidate in candidates) {
    if (candidate == null) continue;
    final clean = candidate.toString().trim();
    if (clean.isNotEmpty && !_ignoredPlaceholders.contains(clean.toLowerCase())) {
      return clean;
    }
  }
  return '';
}

/// Returns `true` when the profile has a valid, non-placeholder display name.
bool hasValidProfileName({
  UserProfile? profile,
  Map<String, dynamic>? rawData,
  List<dynamic> extraCandidates = const [],
}) =>
    resolveValidProfileName(
      profile: profile,
      rawData: rawData,
      extraCandidates: extraCandidates,
    ).isNotEmpty;
