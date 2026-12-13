import 'package:flutter/material.dart';
import 'family_member_card.dart';
import '../../models/person_model.dart';

/// 🌳 പരമ്പരാഗത കുറിച്ച്യർ ഫാമിലി ട്രീ ലേഔട്ട് (Kurichiyar Family Tree Layout View)
/// മാതാപിതാക്കൾ (Father & Mother) -> ട്രീ കണക്ഷൻ ലൈൻ -> ദമ്പതികൾ / ഞാൻ (Self & Spouse)
class FamilyTreeView extends StatelessWidget {
  final String fatherName;
  final String fatherTharavadu;
  final String? fatherPhotoUrl;

  final String motherName;
  final String motherTharavadu;
  final String? motherPhotoUrl;
  final bool isMotherLocked;

  final String myName;
  final String myTharavadu;
  final String? myPhotoUrl;
  final VoidCallback? onMyPhotoTap;

  final String? spouseName;
  final String spouseTharavadu;
  final String? spousePhotoUrl;
  final String spouseRelationRole;

  const FamilyTreeView({
    super.key,
    this.fatherName = "അച്ഛൻ",
    this.fatherTharavadu = "തറവാട് ചേർത്തിട്ടില്ല",
    this.fatherPhotoUrl,
    this.motherName = "അമ്മ",
    this.motherTharavadu = "തറവാട് ചേർത്തിട്ടില്ല",
    this.motherPhotoUrl,
    this.isMotherLocked = true,
    this.myName = "ഞാൻ",
    this.myTharavadu = "തറവാട് ചേർത്തിട്ടില്ല",
    this.myPhotoUrl,
    this.onMyPhotoTap,
    this.spouseName,
    this.spouseTharavadu = "തറവാട് ചേർത്തിട്ടില്ല",
    this.spousePhotoUrl,
    this.spouseRelationRole = "ഭാര്യ / പങ്കാളി",
  });

  /// PersonModel-കളിൽ നിന്ന് ഡൈനാമിക് ആയി ട്രീ നിർമ്മിക്കാനുള്ള ഫാക്ടറി
  factory FamilyTreeView.fromModels({
    Key? key,
    PersonModel? father,
    PersonModel? mother,
    required PersonModel self,
    PersonModel? spouse,
    VoidCallback? onSelfPhotoTap,
  }) {
    final bool hasValidSpouse = spouse != null &&
        spouse.name.trim().isNotEmpty &&
        spouse.name != "പങ്കാളി" &&
        spouse.name != "ഇല്ല";

    final String resolvedMyName = (self.name.trim().isNotEmpty &&
            self.name.trim() != "ഞാൻ" &&
            self.name.trim() != "Self" &&
            self.name.trim() != "N/A" &&
            self.name.trim() != "പേരില്ല")
        ? self.name.trim()
        : (self.extraData['fullName']?.toString().trim().isNotEmpty == true
            ? self.extraData['fullName'].toString().trim()
            : (self.extraData['full_name']?.toString().trim().isNotEmpty == true
                ? self.extraData['full_name'].toString().trim()
                : (self.extraData['displayName']?.toString().trim().isNotEmpty == true
                    ? self.extraData['displayName'].toString().trim()
                    : (self.name.trim().isNotEmpty ? self.name.trim() : "ഞാൻ"))));

    final String resolvedFatherName = (father != null &&
            father.name.trim().isNotEmpty &&
            father.name.trim() != "അച്ഛൻ" &&
            father.name.trim() != "N/A" &&
            father.name.trim() != "പേരില്ല")
        ? father.name.trim()
        : (father?.extraData['fullName']?.toString().trim().isNotEmpty == true
            ? father!.extraData['fullName'].toString().trim()
            : (father?.extraData['full_name']?.toString().trim().isNotEmpty == true
                ? father!.extraData['full_name'].toString().trim()
                : (self.extraData['father_name']?.toString().trim().isNotEmpty == true
                    ? self.extraData['father_name'].toString().trim()
                    : (self.extraData['fatherName']?.toString().trim().isNotEmpty == true
                        ? self.extraData['fatherName'].toString().trim()
                        : (self.extraData['father_full_name']?.toString().trim().isNotEmpty == true
                            ? self.extraData['father_full_name'].toString().trim()
                            : "N/A")))));

    final String resolvedMotherName = (mother != null &&
            mother.name.trim().isNotEmpty &&
            mother.name.trim() != "അമ്മ" &&
            mother.name.trim() != "N/A" &&
            mother.name.trim() != "പേരില്ല")
        ? mother.name.trim()
        : (mother?.extraData['fullName']?.toString().trim().isNotEmpty == true
            ? mother!.extraData['fullName'].toString().trim()
            : (mother?.extraData['full_name']?.toString().trim().isNotEmpty == true
                ? mother!.extraData['full_name'].toString().trim()
                : (self.extraData['mother_name']?.toString().trim().isNotEmpty == true
                    ? self.extraData['mother_name'].toString().trim()
                    : (self.extraData['motherName']?.toString().trim().isNotEmpty == true
                        ? self.extraData['motherName'].toString().trim()
                        : (self.extraData['mother_full_name']?.toString().trim().isNotEmpty == true
                            ? self.extraData['mother_full_name'].toString().trim()
                            : "N/A")))));

    return FamilyTreeView(
      key: key,
      fatherName: resolvedFatherName,
      fatherTharavadu: (father?.tharavadu.trim().isNotEmpty ?? false) ? father!.tharavadu : "തറവാട് ചേർത്തിട്ടില്ല",
      fatherPhotoUrl: father?.photoUrl,
      motherName: resolvedMotherName,
      motherTharavadu: (mother?.tharavadu.trim().isNotEmpty ?? false) ? mother!.tharavadu : (self.tharavadu.trim().isNotEmpty ? self.tharavadu : "തറവാട് ചേർത്തിട്ടില്ല"),
      motherPhotoUrl: mother?.photoUrl,
      isMotherLocked: true,
      myName: resolvedMyName,
      myTharavadu: self.tharavadu.trim().isNotEmpty ? self.tharavadu : "തറവാട് ചേർത്തിട്ടില്ല",
      myPhotoUrl: self.photoUrl,
      onMyPhotoTap: onSelfPhotoTap,
      spouseName: hasValidSpouse ? spouse.name : null,
      spouseTharavadu: (spouse?.tharavadu.trim().isNotEmpty ?? false) ? spouse!.tharavadu : "തറവാട് ചേർത്തിട്ടില്ല",
      spousePhotoUrl: spouse?.photoUrl,
      spouseRelationRole: self.isMale ? "ഭാര്യ / പങ്കാളി" : "ഭർത്താവ് / പങ്കാളി",
    );
  }

  @override
  Widget build(BuildContext context) {
    // 1. Conditional Rendering for Spouse & Children
    // Only show spouse section if valid data exists (പങ്കാളി ഉള്ളപ്പോൾ മാത്രം കാണിക്കുക)
    final bool hasSpouse = spouseName != null &&
        spouseName!.trim().isNotEmpty &&
        spouseName != "പങ്കാളി" &&
        spouseName != "ഇല്ല";

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // 1. മാതാപിതാക്കൾ
        const Text(
          "മാതാപിതാക്കൾ",
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF7A5835),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FamilyMemberCard(
              name: (fatherName.isNotEmpty && fatherName != "അച്ഛൻ")
                  ? "അച്ഛൻ: $fatherName"
                  : "അച്ഛൻ: ${fatherName.isNotEmpty ? fatherName : 'N/A'}",
              tharavadu: fatherTharavadu,
              relationRole: "അച്ഛൻ",
              photoUrl: fatherPhotoUrl,
              isSelf: false, // ലോഗിൻ ചെയ്തയാളല്ലെങ്കിൽ false
            ),
            const SizedBox(width: 16),
            FamilyMemberCard(
              name: (motherName.isNotEmpty && motherName != "അമ്മ")
                  ? "അമ്മ: $motherName"
                  : "അമ്മ: ${motherName.isNotEmpty ? motherName : 'N/A'}",
              tharavadu: motherTharavadu,
              relationRole: "അമ്മ",
              photoUrl: motherPhotoUrl,
              isLocked: isMotherLocked,
              isSelf: false,
            ),
          ],
        ),

        // നടുവിലൂടെ പോകുന്ന ട്രീ കണക്ഷൻ ലൈൻ
        Container(
          width: 2,
          height: 24,
          color: const Color(0xFFC5A059),
        ),

        // 2. ദമ്പതികൾ / ഞാൻ (Self & Spouse)
        Text(
          hasSpouse ? "ദമ്പതികൾ (Self & Spouse)" : "ഞാൻ (Self)",
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: Color(0xFF7A5835),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            FamilyMemberCard(
              name: myName,
              tharavadu: myTharavadu,
              relationRole: "ഞാൻ",
              photoUrl: myPhotoUrl,
              isSelf: true, // ✅ സ്വന്തം കാർഡ് ആയതുകൊണ്ട് ക്യാമറ ഓപ്ഷനും ഗോൾഡ് ബോർഡറും വരും
              onPhotoTap: onMyPhotoTap,
            ),
            if (hasSpouse) ...[
              const SizedBox(width: 16),
              FamilyMemberCard(
                name: spouseName!,
                tharavadu: spouseTharavadu,
                relationRole: spouseRelationRole,
                photoUrl: spousePhotoUrl,
                isSelf: false,
              ),
            ] else ...[
              // Hide completely if no spouse exists (പങ്കാളി നിലവിലില്ലെങ്കിൽ ഒഴിവാക്കുക)
              const SizedBox.shrink(),
            ],
          ],
        ),
      ],
    );
  }
}
