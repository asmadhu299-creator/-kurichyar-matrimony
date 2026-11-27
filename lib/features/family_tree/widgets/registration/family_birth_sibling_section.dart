import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/theme/registration_theme.dart';
import 'family_section_card.dart';

/// Section 3: Birth Details & Sibling Connection
class FamilyBirthSiblingSection extends StatelessWidget {
  final DateTime? dob;
  final ValueChanged<DateTime?> onDobChanged;
  final TimeOfDay? birthTime;
  final ValueChanged<TimeOfDay?> onBirthTimeChanged;
  final TextEditingController siblingPhoneController;

  const FamilyBirthSiblingSection({
    super.key,
    this.dob,
    required this.onDobChanged,
    this.birthTime,
    required this.onBirthTimeChanged,
    required this.siblingPhoneController,
  });

  @override
  Widget build(BuildContext context) {
    return FamilySectionCard(
      icon: Icons.calendar_month_rounded,
      title: 'ജനന വിവരങ്ങളും സഹോദര ലിങ്കിംഗും',
      subtitle: 'Birth Details & Sibling Tree Connection',
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(
                    color: dob != null
                        ? RegistrationTheme.primaryNavy
                        : RegistrationTheme.cardBorder,
                    width: 1.2,
                  ),
                  backgroundColor: dob != null
                      ? RegistrationTheme.primaryNavy.withValues(alpha: 0.04)
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  Icons.calendar_month_outlined,
                  color: dob != null
                      ? RegistrationTheme.primaryNavy
                      : RegistrationTheme.textMuted,
                  size: 20,
                ),
                onPressed: () async {
                  final now = DateTime.now();
                  final firstDate = DateTime(1920);
                  DateTime initialDate = dob ?? DateTime(2000, 1, 1);
                  if (initialDate.isAfter(now)) initialDate = now;
                  if (initialDate.isBefore(firstDate)) initialDate = firstDate;

                  final d = await showDatePicker(
                    context: context,
                    initialDate: initialDate,
                    firstDate: firstDate,
                    lastDate: now,
                  );
                  if (d != null) {
                    onDobChanged(d);
                  }
                },
                label: Text(
                  dob == null
                      ? 'ജനനത്തീയതി (DOB)'
                      : '${dob!.day}/${dob!.month}/${dob!.year}',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: dob != null ? FontWeight.bold : FontWeight.w500,
                    color: dob != null
                        ? RegistrationTheme.primaryNavy
                        : RegistrationTheme.textDark,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  side: BorderSide(
                    color: birthTime != null
                        ? RegistrationTheme.primaryNavy
                        : RegistrationTheme.cardBorder,
                    width: 1.2,
                  ),
                  backgroundColor: birthTime != null
                      ? RegistrationTheme.primaryNavy.withValues(alpha: 0.04)
                      : Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: Icon(
                  Icons.access_time_outlined,
                  color: birthTime != null
                      ? RegistrationTheme.primaryNavy
                      : RegistrationTheme.textMuted,
                  size: 20,
                ),
                onPressed: () async {
                  final t = await showTimePicker(
                    context: context,
                    initialTime: birthTime ?? const TimeOfDay(hour: 9, minute: 0),
                  );
                  if (t != null) {
                    onBirthTimeChanged(t);
                  }
                },
                label: Text(
                  birthTime == null
                      ? 'ജനന സമയം (Time)'
                      : birthTime!.format(context),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        birthTime != null ? FontWeight.bold : FontWeight.w500,
                    color: birthTime != null
                        ? RegistrationTheme.primaryNavy
                        : RegistrationTheme.textDark,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: siblingPhoneController,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'സഹോദരന്റെ / സഹോദരിയുടെ ഫോൺ നമ്പർ (ഐച്ഛികം)',
            hintText: '10 അക്ക മൊബൈൽ നമ്പർ നൽകുക',
            prefixIcon: Icon(Icons.people_outline_rounded),
            helperText:
                'സഹോദരന്റെ കുടുംബവൃക്ഷവുമായി തത്സമയം ലിങ്ക് ചെയ്യാനുള്ള അഭ്യർത്ഥന അയക്കാൻ',
          ),
        ),
      ],
    );
  }
}

