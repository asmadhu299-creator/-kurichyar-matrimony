import 'package:flutter/material.dart';
import '../../../../core/models/models.dart';
import '../../../clan_feed/tharavadu_list.dart';
import 'admin_request_dialog.dart';

class PersonalDetailsSection extends StatelessWidget {
  final UserProfile user;
  final TextEditingController nameController;
  final TextEditingController dobController;
  final TextEditingController ageController;
  final Gender? selectedGender;
  final int? selectedFatherClanId;
  final int? selectedMotherClanId;
  final List<Clan> uniqueClans;
  final VoidCallback onRefresh;
  final TextEditingController emailController;
  final TextEditingController bioController;
  final TextEditingController locationController;
  final TextEditingController educationController;
  final TextEditingController occupationController;
  final TextEditingController phoneController;
  final TextEditingController publicDisplayNumberController;
  final TextEditingController fatherNameController;
  final TextEditingController motherNameController;
  final TextEditingController houseNameController;

  const PersonalDetailsSection({
    super.key,
    required this.user,
    required this.nameController,
    required this.dobController,
    required this.ageController,
    required this.selectedGender,
    required this.selectedFatherClanId,
    required this.selectedMotherClanId,
    required this.uniqueClans,
    required this.onRefresh,
    required this.emailController,
    required this.bioController,
    required this.locationController,
    required this.educationController,
    required this.occupationController,
    required this.phoneController,
    required this.publicDisplayNumberController,
    required this.fatherNameController,
    required this.motherNameController,
    required this.houseNameController,
  });

  InputDecoration _buildInputDecoration(
    BuildContext context,
    String labelMl,
    String labelEn,
    IconData icon, {
    bool isReadOnly = false,
  }) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
    return InputDecoration(
      labelText: isMl ? labelMl : labelEn,
      prefixIcon: Icon(
        icon,
        color: isReadOnly ? Colors.grey.shade500 : const Color(0xFFD4AF37),
      ),
      filled: true,
      fillColor: isReadOnly ? Colors.grey.shade100 : Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: Colors.grey.shade300),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: Color(0xFFD4AF37), width: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
    final profile = user.toMap();

    final rawFather = (user.fatherTharavadu ?? profile['father_tharavadu'] ?? '').toString().trim();
    final fClanFromId = (selectedFatherClanId != null && selectedFatherClanId! > 0)
        ? getClanById(selectedFatherClanId!)
        : null;
    final fatherDisplay = rawFather.isNotEmpty
        ? rawFather
        : (fClanFromId?.displayName ?? 'ലഭ്യമല്ല');

    final rawMother = (user.motherTharavadu ?? profile['mother_tharavadu'] ?? '').toString().trim();
    final mClanFromId = (selectedMotherClanId != null && selectedMotherClanId! > 0)
        ? getClanById(selectedMotherClanId!)
        : null;
    final motherDisplay = rawMother.isNotEmpty
        ? rawMother
        : (mClanFromId?.displayName ?? 'ലഭ്യമല്ല');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                isMl
                    ? 'അഡ്മിൻ അപ്രൂവൽ ആവശ്യമുള്ള നിർണ്ണായക വിവരങ്ങൾ'
                    : 'LOCKED CRITICAL DETAILS',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF5C3E00),
                ),
                softWrap: true,
              ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.lock, size: 12, color: Color(0xFF5C3E00)),
                  const SizedBox(width: 4),
                  Text(
                    isMl ? 'ലോക്ക്ഡ്' : 'LOCKED',
                    style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF5C3E00),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Locked Full Name Field
        TextFormField(
          controller: nameController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'പൂർണ്ണ നാമം',
            'Full Name (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        // Locked Email Address Field
        TextFormField(
          controller: emailController,
          readOnly: true,
          enableInteractiveSelection: false,
          decoration: _buildInputDecoration(
            context,
            'ഇമെയിൽ വിലാസം',
            'Email Address (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        // Locked OR Selectable Gender Field
        Builder(
          builder: (ctx) {
            final String? rawGender = (user.gender == Gender.female)
                ? 'പെൺ'
                : ((user.gender == Gender.male) ? 'ആൺ' : (profile['gender']?.toString().trim()));
            final bool isGenderLocked = rawGender != null &&
                rawGender.isNotEmpty &&
                rawGender != 'null' &&
                rawGender != 'undefined';

            final String genderDisplay = (selectedGender == Gender.female || rawGender == 'പെൺ' || rawGender == 'female')
                ? (isMl ? 'പെൺ (Female)' : 'Female')
                : (isMl ? 'ആൺ (Male)' : 'Male');

            if (isGenderLocked) {
              return InputDecorator(
                decoration: _buildInputDecoration(
                  context,
                  'ലിംഗഭേദം',
                  'Gender (Locked)',
                  Icons.lock,
                  isReadOnly: true,
                ),
                child: Row(
                  children: [
                    Icon(
                      (selectedGender == Gender.female || rawGender == 'പെൺ' || rawGender == 'female')
                          ? Icons.female_rounded
                          : Icons.male_rounded,
                      color: const Color(0xFF000080),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      genderDisplay,
                      style: TextStyle(
                        color: Colors.grey.shade800,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              );
            }

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isMl ? 'ലിംഗഭേദം തിരഞ്ഞെടുക്കുക' : 'Select Gender',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF5C3E00),
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Text(isMl ? 'ആൺ (Male)' : 'Male'),
                        selected: selectedGender == Gender.male,
                        onSelected: (selected) {
                          if (selected) {
                            onRefresh();
                          }
                        },
                        selectedColor: const Color(0xFF000080),
                        labelStyle: TextStyle(
                          color: selectedGender == Gender.male ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ChoiceChip(
                        label: Text(isMl ? 'പെൺ (Female)' : 'Female'),
                        selected: selectedGender == Gender.female,
                        onSelected: (selected) {
                          if (selected) {
                            onRefresh();
                          }
                        },
                        selectedColor: Colors.pink.shade700,
                        labelStyle: TextStyle(
                          color: selectedGender == Gender.female ? Colors.white : Colors.black87,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 12),

        // Locked Date of Birth & Age
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: dobController,
                readOnly: true,
                decoration: _buildInputDecoration(
                  context,
                  'ജനനത്തീയതി',
                  'Date of Birth (Locked)',
                  Icons.lock,
                  isReadOnly: true,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: ageController,
                readOnly: true,
                decoration: _buildInputDecoration(
                  context,
                  'വയസ്സ്',
                  'Age (Locked)',
                  Icons.lock,
                  isReadOnly: true,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),

        // Locked Guardian Phone & Public Display Number
        TextFormField(
          controller: phoneController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'രക്ഷിതാവിന്റെ ഫോൺ നമ്പർ',
            'Guardian Phone (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        TextFormField(
          controller: publicDisplayNumberController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'പബ്ലിക് ഡിസ്‌പ്ലേ നമ്പർ',
            'Public Display Number (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        // Locked Father's & Mother's Name
        TextFormField(
          controller: fatherNameController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'അച്ഛന്റെ പേര്',
            'Father\'s Name (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        TextFormField(
          controller: motherNameController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'അമ്മയുടെ പേര്',
            'Mother\'s Name (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        // Locked House Name & Tharavadu
        TextFormField(
          controller: houseNameController,
          readOnly: true,
          decoration: _buildInputDecoration(
            context,
            'വീട്ടുപേര് / തറവാട്',
            'House Name / Tharavadu (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
        ),
        const SizedBox(height: 12),

        // Locked Primary Tharavadu
        InputDecorator(
          decoration: _buildInputDecoration(
            context,
            'തറവാട് / കുലം',
            'Tharavadu / Clan (Locked)',
            Icons.lock,
            isReadOnly: true,
          ),
          child: Text(
            motherDisplay.isNotEmpty ? motherDisplay : (fatherDisplay.isNotEmpty ? fatherDisplay : 'ലഭ്യമല്ല'),
            style: TextStyle(
              color: Colors.grey.shade800,
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Lock Notice Box
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Colors.amber.shade400),
          ),
          child: Row(
            children: [
              const Icon(Icons.lock_clock, color: Color(0xFF5C3E00), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isMl
                      ? 'ലോക്ക് ചെയ്ത വിവരങ്ങൾ. തിരുത്താൻ അഡ്മിൻ അനുമതി ആവശ്യമാണ്.'
                      : 'LOCKED CRITICAL FIELDS. REQUIRES ADMIN APPROVAL TO EDIT.',
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF5C3E00),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        ElevatedButton.icon(
          onPressed: () => AdminRequestDialog.show(
            context,
            user,
            onRefresh,
            nameController,
            dobController,
            selectedGender,
            selectedFatherClanId,
            selectedMotherClanId,
          ),
          icon: const Icon(
            Icons.mark_email_unread_outlined,
            color: Colors.white,
          ),
          label: Text(
            isMl
                ? 'അഡ്മിൻ അനുമതിക്കായി അപേക്ഷിക്കുക'
                : 'Request Change to Admin',
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF000080),
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),

        const SizedBox(height: 24),
        Text(
          isMl ? 'എഡിറ്റ് ചെയ്യാവുന്ന വിവരങ്ങൾ' : 'EDITABLE PERSONAL DETAILS',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: Color(0xFF5C3E00),
          ),
        ),
        const SizedBox(height: 8),
        TextFormField(
          controller: bioController,
          maxLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: _buildInputDecoration(
            context,
            'എന്നെക്കുറിച്ച്',
            'Bio / About Me',
            Icons.description,
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: locationController,
          textCapitalization: TextCapitalization.words,
          decoration: _buildInputDecoration(
            context,
            'സ്ഥലം (ജില്ല/സിറ്റി)',
            'Location (District/City)',
            Icons.location_on,
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: educationController,
          textCapitalization: TextCapitalization.words,
          decoration: _buildInputDecoration(context, 'വിദ്യാഭ്യാസ യോഗ്യത', 'Education Level', Icons.school),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: occupationController,
          textCapitalization: TextCapitalization.words,
          decoration: _buildInputDecoration(context, 'തൊഴിൽ മേഖല', 'Occupation', Icons.work),
        ),
      ],
    );
  }
}
