import 'package:flutter/material.dart';

/// 🌿 ബന്ധത്തിന്റെ ദൂരം (Relation Depth Level)
enum RelationDepth {
  direct, // സ്വന്തം കുടുംബം (Level 0)
  inLaw, // പെങ്ങൾ, അളിയൻ (Level 1 - അനുവദനീയം)
  distant, // അളിയന്റെ പെങ്ങൾ മുതലായവ (Level 2+ - പ്രൈവസി ലോക്ക്)
}

/// 🌿 കുടുംബ ശാഖാ നാവിഗേഷൻ നോഡ് (Branch Navigation Node with Depth Guard)
@immutable
class BranchNavigationNode {
  final String personId;
  final String personName;
  final String relationshipTitle; // ഉദാ: 'പെങ്ങൾ', 'അളിയൻ'
  final int depthLevel; // 0 = Self, 1 = First Degree In-law, 2 = Distant
  final String? tharavadu;
  final String? gender;
  final Map<String, dynamic>? memberData;

  const BranchNavigationNode({
    required this.personId,
    required this.personName,
    required this.relationshipTitle,
    required this.depthLevel,
    this.tharavadu,
    this.gender,
    this.memberData,
  });

  /// ലെവൽ 1 കഴിഞ്ഞാൽ നേരിട്ട് കയറാൻ അനുവാദമില്ല (Privacy Lock for Level 2+)
  bool get canNavigateWithoutQR => depthLevel <= 1;

  /// ബന്ധത്തിന്റെ ലെവൽ കണ്ടെത്തുന്നു
  RelationDepth get relationDepth {
    if (depthLevel <= 0) return RelationDepth.direct;
    if (depthLevel == 1) return RelationDepth.inLaw;
    return RelationDepth.distant;
  }

  /// ലെവൽ വിശദീകരണം മലയാളത്തിൽ
  String get depthDescription {
    switch (relationDepth) {
      case RelationDepth.direct:
        return 'സ്വന്തം കുടുംബം (Level 0)';
      case RelationDepth.inLaw:
        return 'നേരിട്ടുള്ള ബന്ധുക്കൾ (Level 1 - നേരിട്ട് കാണാം)';
      case RelationDepth.distant:
        return 'വിദൂര ബന്ധുക്കൾ (Level $depthLevel - പ്രൈവസി ലോക്ക്)';
    }
  }

  /// മക്കളില്ലാത്ത നോഡാണോ എന്ന് പരിശോധിക്കുന്നു (Childless branch end)
  bool get isChildless {
    if (memberData == null) return false;
    return memberData!['is_childless'] == true ||
        memberData!['has_no_children'] == true ||
        memberData!['has_children'] == false;
  }

  /// കുറിച്ച്യർ മാതൃവംശ പാരമ്പര്യ പ്രകാരം വിവാഹബന്ധത്തിന് അനുയോജ്യമാണോ എന്ന് പരിശോധിക്കുന്നു
  /// (അളിയന്റെ പെങ്ങൾ മുതലായ ഇൻ-ലോ ബന്ധുക്കൾക്ക് സ്വന്തം അമ്മയുടെ തറവാടല്ലാതെ മറ്റൊന്നാണെങ്കിൽ വിവാഹബന്ധത്തിന് അനുയോജ്യർ)
  bool isEligibleForMatrimony(String userMaternalTharavadu) {
    if (tharavadu == null || tharavadu!.trim().isEmpty) return false;
    if (userMaternalTharavadu.trim().isEmpty) return false;
    return tharavadu!.trim().toLowerCase() != userMaternalTharavadu.trim().toLowerCase();
  }

  BranchNavigationNode copyWith({
    String? personId,
    String? personName,
    String? relationshipTitle,
    int? depthLevel,
    String? tharavadu,
    String? gender,
    Map<String, dynamic>? memberData,
  }) {
    return BranchNavigationNode(
      personId: personId ?? this.personId,
      personName: personName ?? this.personName,
      relationshipTitle: relationshipTitle ?? this.relationshipTitle,
      depthLevel: depthLevel ?? this.depthLevel,
      tharavadu: tharavadu ?? this.tharavadu,
      gender: gender ?? this.gender,
      memberData: memberData ?? this.memberData,
    );
  }
}
