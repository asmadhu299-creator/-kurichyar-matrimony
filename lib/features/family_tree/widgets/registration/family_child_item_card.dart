import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'child_dob_time_row.dart';
import 'deceased_member_toggle.dart';

/// Single Child Form Card in Family Registration
class FamilyChildItemCard extends StatelessWidget {
  final int index;
  final Map<String, dynamic> child;
  final bool isMarried;
  final String motherTharavaduDisplay;
  final VoidCallback onRemove;
  final ValueChanged<String> onGenderChanged;
  final ValueChanged<DateTime> onDobChanged;
  final ValueChanged<TimeOfDay> onTimeChanged;
  final ValueChanged<bool> onDeceasedChanged;

  const FamilyChildItemCard({
    super.key,
    required this.index,
    required this.child,
    required this.isMarried,
    required this.motherTharavaduDisplay,
    required this.onRemove,
    required this.onGenderChanged,
    required this.onDobChanged,
    required this.onTimeChanged,
    required this.onDeceasedChanged,
  });

  @override
  Widget build(BuildContext context) {
    final childController = child['name_controller'] as TextEditingController;
    final childPhoneController =
        child['phone_controller'] as TextEditingController?;
    final DateTime? childDob = child['dob'] as DateTime?;
    final TimeOfDay? childTime = child['time'] as TimeOfDay?;
    final bool isDeceased = child['is_deceased'] == true;
    final String currentGender = child['gender'] as String? ?? 'Male';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: RegistrationTheme.cardBorder, width: 1.2),
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: RegistrationTheme.primaryNavy.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'കുട്ടി #${index + 1}',
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: RegistrationTheme.primaryNavy,
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.delete_outline_rounded,
                    color: Colors.red, size: 20),
                tooltip: 'ഒഴിവാക്കുക',
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: onRemove,
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: childController,
            decoration: const InputDecoration(
              labelText: 'കുട്ടിയുടെ പേര്',
              isDense: true,
              prefixIcon: Icon(Icons.person_outline, size: 20),
            ),
            validator: (v) {
              if (isMarried && (v == null || v.trim().isEmpty)) {
                return 'കുട്ടിയുടെ പേര് നൽകുക';
              }
              return null;
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'ലിംഗം: ',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: RegistrationTheme.textDark),
              ),
              ChoiceChip(
                label: const Text('ആൺകുട്ടി (Boy)'),
                selected: currentGender == 'Male',
                onSelected: (selected) {
                  if (selected) onGenderChanged('Male');
                },
                selectedColor: RegistrationTheme.primaryNavy,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: currentGender == 'Male'
                      ? Colors.white
                      : RegistrationTheme.textDark,
                ),
              ),
              ChoiceChip(
                label: const Text('പെൺകുട്ടി (Girl)'),
                selected: currentGender == 'Female',
                onSelected: (selected) {
                  if (selected) onGenderChanged('Female');
                },
                selectedColor: RegistrationTheme.primaryNavy,
                labelStyle: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: currentGender == 'Female'
                      ? Colors.white
                      : RegistrationTheme.textDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ChildDobTimeRow(
            childDob: childDob,
            childTime: childTime,
            onDobChanged: onDobChanged,
            onTimeChanged: onTimeChanged,
          ),
          const SizedBox(height: 10),
          TextFormField(
            controller: childPhoneController,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'കുട്ടിയുടെ ഫോൺ നമ്പർ (Optional)',
              hintText: '10 അക്ക മൊബൈൽ നമ്പർ',
              isDense: true,
              prefixIcon: Icon(Icons.phone_outlined, size: 20),
            ),
          ),
          const SizedBox(height: 10),
          TextFormField(
            initialValue: motherTharavaduDisplay,
            enabled: false,
            decoration: const InputDecoration(
              labelText: 'കുട്ടിയുടെ തറവാട് (അമ്മയുടെ തറവാട്)',
              filled: true,
              fillColor: Color(0xFFF1F5F9),
              isDense: true,
              prefixIcon: Icon(Icons.lock_outline,
                  size: 20, color: RegistrationTheme.primaryNavy),
              helperText:
                  'കുറിച്ച്യർ ആചാരപ്രകാരം കുട്ടികൾക്ക് അമ്മയുടെ തറവാട് ഫിക്സഡ് ആയി വരുന്നു',
              helperStyle:
                  TextStyle(fontSize: 11, color: RegistrationTheme.textMuted),
            ),
          ),
          const SizedBox(height: 10),
          DeceasedMemberToggle(
            isDeceased: isDeceased,
            onChanged: onDeceasedChanged,
            title: 'കുട്ടി മരിച്ചതാണോ? (Deceased)',
            subtitle: 'പരേതനായ കുട്ടിയുടെ പേര് കുടുംബവൃക്ഷത്തിൽ രേഖപ്പെടുത്തും',
            emoji: '🕊️ ',
          ),
        ],
      ),
    );
  }
}
