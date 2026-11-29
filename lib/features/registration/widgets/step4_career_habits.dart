import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/safe_dropdown.dart';
import 'package:kurichiyar_matrimony/core/models/models.dart';
import '../services/registration_localizer.dart';
import 'job_role_selection_widget.dart';

class Step4CareerHabits extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final Gender gender;
  final String? careerSector;
  final TextEditingController careerDetailController;
  final String? smokingHabit;
  final String? drinkingHabit;
  final List<String> selectedHobbies;
  final TextEditingController customHobbyController;
  final ValueChanged<String?> onCareerSectorChanged;
  final ValueChanged<String?> onSmokingHabitChanged;
  final ValueChanged<String?> onDrinkingHabitChanged;
  final ValueChanged<String> onHobbyToggled;
  final VoidCallback onCustomHobbyChanged;
  final Map<String, dynamic> config;
  final Widget Function({required Widget child}) buildCard;

  const Step4CareerHabits({
    super.key,
    required this.formKey,
    required this.gender,
    required this.careerSector,
    required this.careerDetailController,
    required this.smokingHabit,
    required this.drinkingHabit,
    required this.selectedHobbies,
    required this.customHobbyController,
    required this.onCareerSectorChanged,
    required this.onSmokingHabitChanged,
    required this.onDrinkingHabitChanged,
    required this.onHobbyToggled,
    required this.onCustomHobbyChanged,
    this.config = const {},
    required this.buildCard,
  });

  @override
  Widget build(BuildContext context) {
    List<String> careers = [
      'Government Job',
      'Private Job',
      'Business',
      'Agriculture / Farming',
      'Unemployed',
      'Others',
    ];
    if (gender == Gender.female) {
      careers.addAll(['Home Maker', 'Preparing for PSC / Competitive Exams']);
    }

    return buildCard(
      child: Form(
        key: formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              RegistrationLocalizer.step4Title(context),
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8.0, bottom: 24.0),
              child: Text(
                RegistrationLocalizer.step4Subtitle(context),
                style: const TextStyle(
                  fontSize: 13,
                  color: Colors.black87,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            if (config['show_occupation'] != false) ...[
              SafeDropdown<String>(
                decoration: InputDecoration(
                  labelText: RegistrationLocalizer.careerSectorLabel(context),
                  border: const OutlineInputBorder(),
                  helperText: RegistrationLocalizer.careerSectorHelper(context),
                  helperMaxLines: 2,
                ),
                initialValue: careerSector,
                items: careers
                    .map(
                      (c) => DropdownMenuItem(
                        value: c,
                        child: Text(RegistrationLocalizer.getOptionLabel(c, context)),
                      ),
                    )
                    .toList(),
                onChanged: onCareerSectorChanged,
                validator: (v) => v == null ? 'Required' : null,
              ),
              const SizedBox(height: 16),
              // Role Suggestions & Always-Present Custom Job Typing Box
              JobRoleSelectionWidget(
                careerSector: careerSector,
                careerDetailController: careerDetailController,
                onRoleSelected: (role) {
                  careerDetailController.text = role;
                  onCustomHobbyChanged();
                },
                onChanged: onCustomHobbyChanged,
              ),
              const SizedBox(height: 32),
            ],
            Text(
              RegistrationLocalizer.habitsTitle(context),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              RegistrationLocalizer.habitsSubtitle(context),
              style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
            ),
            const SizedBox(height: 16),
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.smokingLabel(context),
                border: const OutlineInputBorder(),
              ),
              initialValue: smokingHabit,
              items: ['Never', 'Occasionally', 'Regularly']
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(RegistrationLocalizer.getOptionLabel(c, context)),
                    ),
                  )
                  .toList(),
              onChanged: onSmokingHabitChanged,
              validator: (v) => v == null ? 'Required' : null,
            ),
            const SizedBox(height: 16),
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.drinkingLabel(context),
                border: const OutlineInputBorder(),
              ),
              initialValue: drinkingHabit,
              items: ['Never', 'Occasionally', 'Regularly']
                  .map(
                    (c) => DropdownMenuItem(
                      value: c,
                      child: Text(RegistrationLocalizer.getOptionLabel(c, context)),
                    ),
                  )
                  .toList(),
              onChanged: onDrinkingHabitChanged,
              validator: (v) => v == null ? 'Required' : null,
            ),

            if (config['show_hobbies'] != false) ...[
              const SizedBox(height: 32),
              Text(
                RegistrationLocalizer.hobbiesTitle(context),
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 4),
              Text(
                RegistrationLocalizer.hobbiesSubtitle(context),
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8.0,
                runSpacing: 4.0,
                children:
                    [
                      'Travelling',
                      'Reading',
                      'Farming',
                      'Sports',
                      'Cooking',
                      'Music',
                    ].map((hobby) {
                      final isSelected = selectedHobbies.contains(hobby);
                      return FilterChip(
                        label: Text(RegistrationLocalizer.getOptionLabel(hobby, context)),
                        selected: isSelected,
                        selectedColor: Theme.of(
                          context,
                        ).colorScheme.secondary.withValues(alpha: 0.2),
                        checkmarkColor: Theme.of(context).colorScheme.secondary,
                        onSelected: (bool selected) {
                          onHobbyToggled(hobby);
                        },
                      );
                    }).toList(),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: customHobbyController,
                decoration: InputDecoration(
                  labelText: RegistrationLocalizer.otherHobbiesLabel(context),
                  hintText: RegistrationLocalizer.otherHobbiesHint(context),
                  border: const OutlineInputBorder(),
                ),
                onChanged: (v) {
                  onCustomHobbyChanged();
                },
              ),
            ],
          ],
        ),
      ),
    );
  }
}
