import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/registration/widgets/safe_dropdown.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';
import '../services/registration_localizer.dart';

class Step6PartnerPreferences extends StatefulWidget {
  final GlobalKey<FormState> formKey;
  final double prefAgeMin;
  final double prefAgeMax;
  final int userAge; // യൂസറുടെ യഥാർത്ഥ വയസ്സ്
  final String userGender; // 'Male' അല്ലെങ്കിൽ 'Female'
  final String? prefEducation;
  final String? prefCareer;
  final String? prefDistrict;
  final String? prefIncome;
  final String? prefHabits;
  final bool? prefRelocateToBrideHome;
  final String? residencePreference;
  final String? parentCarePreference;

  final ValueChanged<RangeValues> onAgeRangeChanged;
  final ValueChanged<String?> onPrefEducationChanged;
  final ValueChanged<String?> onPrefCareerChanged;
  final ValueChanged<String?> onPrefDistrictChanged;
  final ValueChanged<String?> onPrefIncomeChanged;
  final ValueChanged<String?> onPrefHabitsChanged;
  final ValueChanged<bool?> onPrefRelocateToBrideHomeChanged;
  final ValueChanged<String?> onResidencePreferenceChanged;
  final ValueChanged<String?> onParentCarePreferenceChanged;
  final Map<String, dynamic> config;
  final Widget Function({required Widget child}) buildCard;

  const Step6PartnerPreferences({
    super.key,
    required this.formKey,
    required this.prefAgeMin,
    required this.prefAgeMax,
    required this.userAge,
    required this.userGender,
    required this.prefEducation,
    required this.prefCareer,
    required this.prefDistrict,
    required this.prefIncome,
    required this.prefHabits,
    required this.prefRelocateToBrideHome,
    required this.residencePreference,
    required this.parentCarePreference,
    required this.onAgeRangeChanged,
    required this.onPrefEducationChanged,
    required this.onPrefCareerChanged,
    required this.onPrefDistrictChanged,
    required this.onPrefIncomeChanged,
    required this.onPrefHabitsChanged,
    required this.onPrefRelocateToBrideHomeChanged,
    required this.onResidencePreferenceChanged,
    required this.onParentCarePreferenceChanged,
    this.config = const {},
    required this.buildCard,
  });

  @override
  State<Step6PartnerPreferences> createState() => _Step6PartnerPreferencesState();
}

class _Step6PartnerPreferencesState extends State<Step6PartnerPreferences> {
  late double _currentMinAge;
  late double _currentMaxAge;

  @override
  void initState() {
    super.initState();
    _initializeAgeRange();
  }

  @override
  void didUpdateWidget(covariant Step6PartnerPreferences oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.prefAgeMin != widget.prefAgeMin ||
        oldWidget.prefAgeMax != widget.prefAgeMax ||
        oldWidget.userAge != widget.userAge ||
        oldWidget.userGender != widget.userGender) {
      setState(() {
        _initializeAgeRange();
      });
    }
  }

  /// പ്രായവ്യത്യാസ ലോജിക്:
  /// - ആൺകുട്ടിയാണെങ്കിൽ: പങ്കാളിയുടെ വയസ്സ് തന്റേക്കാൾ കുറവായിരിക്കും (ഉദാ: 30 വയസ്സാണെങ്കിൽ 27 - 30)
  /// - പെൺകുട്ടിയാണെങ്കിൽ: പങ്കാളിയുടെ വയസ്സ് തന്റേക്കാൾ കൂടുതലായിരിക്കും (ഉദാ: 30 വയസ്സാണെങ്കിൽ 30 - 33)
  void _initializeAgeRange() {
    // യൂസറുടെ യഥാർത്ഥ വയസ്സ് എടുക്കുന്നു (ലഭിച്ചില്ലെങ്കിൽ ഡിഫോൾട്ട് 28)
    int age = widget.userAge > 0 ? widget.userAge : 28; 
    
    // ജെൻഡർ പരിശോധിക്കുന്നു (Male അല്ലെങ്കിൽ Female / ആൺകുട്ടി / പെൺകുട്ടി)
    String gender = widget.userGender.trim().toLowerCase();
    bool isFemale = gender.contains('female') || 
                    gender.contains('പെൺകുട്ടി') || 
                    gender.contains('വധു') || 
                    gender == 'f';

    if (isFemale) {
      // പെൺകുട്ടിയാണ്: മിനിമം വയസ്സ് അവളുടെ വയസ്സ്, മാക്സിമം വയസ്സ് 3 വയസ്സ് കൂടുതൽ
      _currentMinAge = age.toDouble();
      _currentMaxAge = (age + 3).toDouble();
    } else {
      // ആൺകുട്ടിയാണ്: മാക്സിമം വയസ്സ് അവന്റെ വയസ്സ്, മിനിമം വയസ്സ് 3 വയസ്സ് കുറവ്
      _currentMaxAge = age.toDouble();
      _currentMinAge = (age - 3).toDouble();
      if (_currentMinAge < 18) _currentMinAge = 18; // വയസ്സ് 18-ൽ താഴെ പോകാതിരിക്കാൻ
    }

    // യൂസർ ഇതിനകം മാറ്റിയിട്ടുണ്ടെങ്കിൽ ആ വാല്യൂസ് നിലനിർത്താം
    if (widget.prefAgeMin > 0 && widget.prefAgeMax > 0 && widget.prefAgeMin != 18) {
      _currentMinAge = widget.prefAgeMin;
      _currentMaxAge = widget.prefAgeMax;
    }

    if (_currentMinAge < 18) _currentMinAge = 18;
    if (_currentMaxAge > 70) _currentMaxAge = 70;
    if (_currentMinAge > _currentMaxAge) _currentMinAge = _currentMaxAge;
  }

  @override
  Widget build(BuildContext context) {
    return widget.buildCard(
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // നിർദ്ദേശങ്ങൾ നൽകുന്ന ടെക്സ്റ്റ്
            Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Text(
                AppLocalizations.of(context)!.step6Instruction,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            // ഹെഡിങ്
            Text(
              AppLocalizations.of(context)!.partnerPreferences,
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 24),

            // പ്രായപരിധി ലേബൽ
            Text(
              '${AppLocalizations.of(context)!.preferredAgeRange}: ${_currentMinAge.toInt()} - ${_currentMaxAge.toInt()}',
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.indigo),
            ),
            const SizedBox(height: 8),

            // ഡൈനാമിക് റേഞ്ച് സ്ലൈഡർ
            SliderTheme(
              data: SliderTheme.of(context).copyWith(
                activeTrackColor: Colors.indigo,
                inactiveTrackColor: Colors.indigo.shade100,
                thumbColor: Colors.indigo,
                overlayColor: Colors.indigo.withValues(alpha: 0.2),
              ),
              child: RangeSlider(
                values: RangeValues(
                  _currentMinAge.clamp(18.0, 70.0),
                  _currentMaxAge.clamp(_currentMinAge, 70.0),
                ),
                min: 18,
                max: 70,
                divisions: 52,
                labels: RangeLabels(
                  '${_currentMinAge.toInt()} വയസ്സ്',
                  '${_currentMaxAge.toInt()} വയസ്സ്',
                ),
                onChanged: (RangeValues values) {
                  setState(() {
                    _currentMinAge = values.start;
                    _currentMaxAge = values.end;
                  });
                  widget.onAgeRangeChanged(values);
                },
              ),
            ),
            const SizedBox(height: 24),

            // 1. വിദ്യാഭ്യാസ യോഗ്യത താല്പര്യം
            Builder(
              builder: (context) {
                const canonicalEduItems = [
                  'Any',
                  '1 മുതൽ 9 വരെ ക്ലാസ്സ് (പത്താം ക്ലാസിനു താഴെ)',
                  'High School',
                  'Higher Secondary',
                  'Diploma',
                  "Bachelor's Degree",
                  "Master's Degree",
                  'Doctorate',
                  'Other',
                ];

                final seenLabels = <String>{};
                final uniqueEduItems = <DropdownMenuItem<String>>[];

                for (final item in canonicalEduItems) {
                  final label = RegistrationLocalizer.getOptionLabel(item, context);
                  if (seenLabels.add(label)) {
                    uniqueEduItems.add(
                      DropdownMenuItem(
                        value: item,
                        child: Text(label),
                      ),
                    );
                  }
                }

                return SafeDropdown<String>(
                  decoration: InputDecoration(
                    labelText: '${AppLocalizations.of(context)!.preferredEducation} *',
                    border: const OutlineInputBorder(),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                  initialValue: widget.prefEducation,
                  items: uniqueEduItems,
                  onChanged: widget.onPrefEducationChanged,
                  validator: (v) => v == null ? RegistrationLocalizer.tr(context, ml: 'ദയവായി താല്പര്യപ്പെടുന്ന വിദ്യാഭ്യാസം തിരഞ്ഞെടുക്കുക.', en: 'Please select preferred education.') : null,
                );
              },
            ),
            const SizedBox(height: 16),

            // 2. തൊഴിൽ മേഖല താല്പര്യം
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.preferredCareerSector} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.prefCareer,
              items: [
                'Any',
                'Private Sector',
                'Government/Public Sector',
                'Business/Self Employed',
                'Not Working',
              ].map((e) => DropdownMenuItem(value: e, child: Text(RegistrationLocalizer.getOptionLabel(e, context)))).toList(),
              onChanged: widget.onPrefCareerChanged,
              validator: (v) => v == null ? 'ദയവായി താല്പര്യപ്പെടുന്ന തൊഴിൽ മേഖല തിരഞ്ഞെടുക്കുക.' : null,
            ),
            const SizedBox(height: 16),

            // 3. ജില്ല താല്പര്യം
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.preferredDistrict} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.prefDistrict,
              items: [
                'Any',
                'Wayanad',
                'Kannur',
                'Kozhikode',
                'Malappuram',
              ].map((e) => DropdownMenuItem(value: e, child: Text(RegistrationLocalizer.getOptionLabel(e, context)))).toList(),
              onChanged: widget.onPrefDistrictChanged,
              validator: (v) => v == null ? 'ദയവായി താല്പര്യപ്പെടുന്ന ജില്ല തിരഞ്ഞെടുക്കുക.' : null,
            ),
            const SizedBox(height: 16),

            // 4. വരുമാന പരിധി താല്പര്യം (Config അനുസരിച്ച് കാണിക്കും)
            if (widget.config['show_income'] != false) ...[
              SafeDropdown<String>(
                decoration: InputDecoration(
                  labelText: '${AppLocalizations.of(context)!.preferredIncome} *',
                  border: const OutlineInputBorder(),
                  filled: true,
                  fillColor: Colors.grey.shade50,
                ),
                initialValue: widget.prefIncome,
                items: [
                  'Any',
                  'Below 2 Lakhs',
                  '2 - 5 Lakhs',
                  '5 - 10 Lakhs',
                  'Above 10 Lakhs',
                ].map((e) => DropdownMenuItem(value: e, child: Text(RegistrationLocalizer.getOptionLabel(e, context)))).toList(),
                onChanged: widget.onPrefIncomeChanged,
                validator: (v) => v == null ? 'ദയവായി താല്പര്യപ്പെടുന്ന വരുമാന പരിധി തിരഞ്ഞെടുക്കുക.' : null,
              ),
              const SizedBox(height: 16),
            ],

            // 5. ശീലങ്ങൾ (പുകവലി/മദ്യപാനം)
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.preferredHabitsSmokingDrinking} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.prefHabits,
              items: [
                DropdownMenuItem(value: 'Open', child: Text(RegistrationLocalizer.getOptionLabel('Open', context))),
                DropdownMenuItem(value: "Doesn't Matter", child: Text(RegistrationLocalizer.getOptionLabel("Doesn't Matter", context))),
                DropdownMenuItem(value: 'Strictly No', child: Text(RegistrationLocalizer.getOptionLabel('Strictly No', context))),
                DropdownMenuItem(value: 'Occasionally Acceptable', child: Text(RegistrationLocalizer.getOptionLabel('Occasionally Acceptable', context))),
              ],
              onChanged: widget.onPrefHabitsChanged,
              validator: (v) => v == null ? 'ശീലങ്ങളുമായി ബന്ധപ്പെട്ട താല്പര്യം തിരഞ്ഞെടുക്കുക.' : null,
            ),
            const SizedBox(height: 24),

            // വിവാഹശേഷമുള്ള താല്പര്യങ്ങൾ ഹെഡിങ്
            Text(
              AppLocalizations.of(context)!.postMarriagePreferences,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            // 6. വധുവിന്റെ വീട്ടിലേക്ക് മാറി താമസിക്കൽ
            SafeDropdown<bool>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.willingToRelocateToBridesHome} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.prefRelocateToBrideHome,
              items: [
                DropdownMenuItem(value: true, child: Text(RegistrationLocalizer.yes(context))),
                DropdownMenuItem(value: false, child: Text(RegistrationLocalizer.no(context))),
              ],
              onChanged: widget.onPrefRelocateToBrideHomeChanged,
              validator: (v) => v == null ? 'താമസ സൗകര്യവുമായി ബന്ധപ്പെട്ട താല്പര്യം വ്യക്തമാക്കുക.' : null,
            ),
            const SizedBox(height: 16),

            // 7. താമസസ്ഥല മുൻഗണന
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.residencePreference} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.residencePreference,
              items: [
                'Living with parents',
                'Independent House/Nuclear family',
                'Not Decided',
              ].map((e) => DropdownMenuItem(value: e, child: Text(RegistrationLocalizer.getOptionLabel(e, context)))).toList(),
              onChanged: widget.onResidencePreferenceChanged,
              validator: (v) => v == null ? 'വിവാഹശേഷം താമസിക്കാൻ ആഗ്രഹിക്കുന്ന സ്ഥലം തിരഞ്ഞെടുക്കുക.' : null,
            ),
            const SizedBox(height: 16),

            // 8. മാതാപിതാക്കളുടെ സംരക്ഷണം
            SafeDropdown<String>(
              decoration: InputDecoration(
                labelText: '${AppLocalizations.of(context)!.parentCarePreference} *',
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              initialValue: widget.parentCarePreference,
              items: [
                'Will live with my parents',
                'Will support them financially',
                'Will take care of both sides',
              ].map((e) => DropdownMenuItem(value: e, child: Text(RegistrationLocalizer.getOptionLabel(e, context)))).toList(),
              onChanged: widget.onParentCarePreferenceChanged,
              validator: (v) => v == null ? 'മാതാപിതാക്കളെ നോക്കുന്നതുമായി ബന്ധപ്പെട്ട താല്പര്യം തിരഞ്ഞെടുക്കുക.' : null,
            ),
          ],
        ),
      ),
    );
  }
}
