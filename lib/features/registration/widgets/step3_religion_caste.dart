import 'package:flutter/material.dart';
import '../../../core/services/digipin_service.dart';
import '../../../core/services/post_office_location_resolver.dart';
import 'safe_dropdown.dart';
import '../../../core/models/models.dart';
import '../services/registration_localizer.dart';
import 'package:kurichiyar_matrimony/l10n/app_localizations.dart';

class Step3ReligionCaste extends StatefulWidget {
  final GlobalKey<FormState> formKey;
  final Widget Function({required Widget child}) buildCard;
  final Gender gender;
  final String? motherTongue;
  final List<String> languagesKnown;
  final String? coreValues;
  final TextEditingController? digipinController;
  final TextEditingController pincodeController;
  final TextEditingController? districtController;
  final TextEditingController? talukController;
  final TextEditingController? panchayathController;
  final TextEditingController? postOfficeController;
  final TextEditingController aboutMeController;
  final List<String> postOffices;
  final String? postOffice;
  final String? taluk;
  final String? district;
  final String? panchayath;
  final String? groomStayWifeHouse;
  final String? brideHusbandStayHome;

  final ValueChanged<String?> onMotherTongueChanged;
  final ValueChanged<List<String>> onLanguagesKnownChanged;
  final ValueChanged<String?> onCoreValuesChanged;
  final ValueChanged<String>? onDigipinChanged;
  final ValueChanged<String> onPincodeChanged;
  final ValueChanged<String?> onPostOfficeChanged;
  final ValueChanged<String>? onDistrictChanged;
  final ValueChanged<String>? onTalukChanged;
  final ValueChanged<String>? onPanchayathChanged;
  final ValueChanged<String?> onGroomStayChanged;
  final ValueChanged<String?> onBrideStayChanged;

  const Step3ReligionCaste({
    super.key,
    required this.formKey,
    required this.buildCard,
    required this.gender,
    required this.motherTongue,
    required this.languagesKnown,
    required this.coreValues,
    this.digipinController,
    required this.pincodeController,
    this.districtController,
    this.talukController,
    this.panchayathController,
    this.postOfficeController,
    required this.aboutMeController,
    required this.postOffices,
    required this.postOffice,
    required this.taluk,
    required this.district,
    this.panchayath,
    required this.groomStayWifeHouse,
    required this.brideHusbandStayHome,
    required this.onMotherTongueChanged,
    required this.onLanguagesKnownChanged,
    required this.onCoreValuesChanged,
    this.onDigipinChanged,
    required this.onPincodeChanged,
    required this.onPostOfficeChanged,
    this.onDistrictChanged,
    this.onTalukChanged,
    this.onPanchayathChanged,
    required this.onGroomStayChanged,
    required this.onBrideStayChanged,
  });

  @override
  State<Step3ReligionCaste> createState() => _Step3ReligionCasteState();
}

class _Step3ReligionCasteState extends State<Step3ReligionCaste> {
  late final TextEditingController _digipinController;
  late final TextEditingController _districtController;
  late final TextEditingController _talukController;
  late final TextEditingController _panchayathController;
  late final TextEditingController _postOfficeController;
  bool _isLocatingDigipin = false;

  @override
  void initState() {
    super.initState();
    _digipinController = widget.digipinController ?? TextEditingController();
    _districtController = widget.districtController ?? TextEditingController(text: widget.district ?? '');
    _talukController = widget.talukController ?? TextEditingController(text: widget.taluk ?? '');
    _panchayathController = widget.panchayathController ?? TextEditingController(text: widget.panchayath ?? '');
    _postOfficeController = widget.postOfficeController ?? TextEditingController(text: widget.postOffice ?? '');

    if (_districtController.text.isEmpty && widget.district != null) {
      _districtController.text = widget.district!;
    }
    if (_talukController.text.isEmpty && widget.taluk != null) {
      _talukController.text = widget.taluk!;
    }
    if (_panchayathController.text.isEmpty && widget.panchayath != null) {
      _panchayathController.text = widget.panchayath!;
    }
    if (_postOfficeController.text.isEmpty && widget.postOffice != null) {
      _postOfficeController.text = widget.postOffice!;
    }

    // Auto-fetch high accuracy GPS DIGIPIN on screen load if empty
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_digipinController.text.trim().isEmpty) {
        _autoFetchDigipin(showSnackBar: false);
      }
    });
  }

  @override
  void didUpdateWidget(Step3ReligionCaste oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.district != null && widget.district!.isNotEmpty && _districtController.text != widget.district) {
      _districtController.text = widget.district!;
    }
    if (widget.taluk != null && widget.taluk!.isNotEmpty && _talukController.text != widget.taluk) {
      _talukController.text = widget.taluk!;
    }
    if (widget.panchayath != null && widget.panchayath!.isNotEmpty && _panchayathController.text != widget.panchayath) {
      _panchayathController.text = widget.panchayath!;
    }
    if (widget.postOffice != null && widget.postOffice!.isNotEmpty && _postOfficeController.text != widget.postOffice) {
      _postOfficeController.text = widget.postOffice!;
    }
  }

  Future<void> _autoFetchDigipin({bool showSnackBar = true}) async {
    if (_isLocatingDigipin) return;
    setState(() => _isLocatingDigipin = true);

    try {
      final currentPin =
          await DigiPinService.fetchCurrentDigiPin(context: context);
      if (currentPin != null && currentPin.isNotEmpty && mounted) {
        setState(() {
          _digipinController.text = currentPin;
        });
        widget.onDigipinChanged?.call(currentPin);
      }
    } catch (e) {
      debugPrint('Auto DIGIPIN error: $e');
    } finally {
      if (mounted) {
        setState(() => _isLocatingDigipin = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return widget.buildCard(
      child: Form(
        key: widget.formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Instruction Subtitle
            Padding(
              padding: const EdgeInsets.only(bottom: 12.0),
              child: Text(
                RegistrationLocalizer.step3Subtitle(context),
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),

            // Fixed Step 3 Heading
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1128).withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFF0A1128),
                    size: 22,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    RegistrationLocalizer.step3Header(context),
                    style: const TextStyle(
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),

            Text(
              RegistrationLocalizer.smartLocationHeader(context),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 14),

            // 1. DIGIPIN Field (Editable + GPS Auto-fill)
            TextFormField(
              key: const ValueKey('DIGIPIN_FIELD'),
              controller: _digipinController,
              readOnly: false,
              textCapitalization: TextCapitalization.characters,
              maxLength: 12,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.digipinLabel(context),
                hintText: '4MP-K6P-J5L3',
                helperText: RegistrationLocalizer.digipinHelper(context),
                helperMaxLines: 2,
                border: const OutlineInputBorder(),
                filled: true,
                fillColor: const Color(0xFFF8FAFC),
                prefixIcon: const Icon(
                  Icons.qr_code_2_rounded,
                  color: Color(0xFF0A1128),
                ),
                suffixIcon: _isLocatingDigipin
                    ? const Padding(
                        padding: EdgeInsets.all(12.0),
                        child: SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF0A1128),
                          ),
                        ),
                      )
                    : IconButton(
                        icon: const Icon(
                          Icons.my_location_rounded,
                          color: Color(0xFF0A1128),
                        ),
                        tooltip: RegistrationLocalizer.tr(context, ml: 'നിലവിലെ GPS ലൊക്കേഷൻ എടുക്കുക', en: 'Get Current GPS Location'),
                        onPressed: () => _autoFetchDigipin(showSnackBar: true),
                      ),
              ),
              onChanged: (val) {
                widget.onDigipinChanged?.call(val.trim().toUpperCase());
              },
            ),
            const SizedBox(height: 16),

            // 2. Postal Pincode Field (6-digit auto-fetch)
            TextFormField(
              key: const ValueKey('PINCODE_FIELD'),
              controller: widget.pincodeController,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.pincodeLabel(context),
                hintText: RegistrationLocalizer.pincodeHint(context),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.pin_drop_outlined),
              ),
              keyboardType: TextInputType.number,
              maxLength: 6,
              onChanged: widget.onPincodeChanged,
              validator: (v) {
                final trimmed = v?.trim() ?? '';
                if (trimmed.isEmpty || trimmed.length != 6) {
                  return RegistrationLocalizer.pincodeHint(context);
                }
                return null;
              },
            ),
            const SizedBox(height: 12),

            // 3. Area / Post Office Dropdown
            if (widget.postOffices.isNotEmpty)
              SafeDropdown<String>(
                key: const ValueKey('POST_OFFICE'),
                decoration: InputDecoration(
                  labelText: RegistrationLocalizer.postOfficeLabel(context),
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.location_city_outlined),
                ),
                initialValue: widget.postOffice,
                items: widget.postOffices
                    .map(
                      (po) => DropdownMenuItem(
                        value: po,
                        child: Text(po, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (val) {
                  final po = val ?? '';
                  _postOfficeController.text = po;
                  widget.onPostOfficeChanged(val);
                  if (po.isNotEmpty) {
                    final resolvedPanch = PostOfficeLocationResolver.resolvePanchayath(postOffice: po);
                    if (resolvedPanch.isNotEmpty) {
                      setState(() {
                        _panchayathController.text = resolvedPanch;
                      });
                      widget.onPanchayathChanged?.call(resolvedPanch);
                    }
                  }
                },
                validator: (v) =>
                    v == null || v.isEmpty ? RegistrationLocalizer.tr(context, ml: 'പോസ്റ്റ് ഓഫീസ് തിരഞ്ഞെടുക്കുക', en: 'Select Post Office') : null,
              )
            else
              Padding(
                padding: const EdgeInsets.only(bottom: 8.0),
                child: Text(
                  RegistrationLocalizer.tr(context, ml: 'പോസ്റ്റ് ഓഫീസ് വിവരങ്ങൾ വരാൻ 6 അക്ക പിൻകോഡ് നൽകുക', en: 'Enter 6-digit Pincode to load Post Offices'),
                  style: const TextStyle(
                    color: Colors.grey,
                    fontStyle: FontStyle.italic,
                    fontSize: 13,
                  ),
                ),
              ),

            const SizedBox(height: 14),

            // 4. Grama Panchayath Selectable Dropdown / Picker with Custom Input Fallback
            Builder(
              builder: (context) {
                final currentPo = _postOfficeController.text.trim();
                final availablePanchayaths = PostOfficeLocationResolver.getAvailablePanchayaths(
                  postOffice: currentPo,
                  allPostOffices: widget.postOffices,
                );

                if (availablePanchayaths.isNotEmpty) {
                  final currentVal = _panchayathController.text.trim();
                  final initialPanch = availablePanchayaths.contains(currentVal)
                      ? currentVal
                      : availablePanchayaths.first;

                  if (_panchayathController.text.trim().isEmpty) {
                    _panchayathController.text = initialPanch;
                    widget.onPanchayathChanged?.call(initialPanch);
                  }

                  return SafeDropdown<String>(
                    key: ValueKey('PANCHAYATH_DROPDOWN_${widget.postOffices.length}_${currentPo}_${_panchayathController.text}'),
                    decoration: InputDecoration(
                      labelText: RegistrationLocalizer.panchayathLabel(context),
                      border: const OutlineInputBorder(),
                      prefixIcon: const Icon(Icons.location_on_outlined),
                    ),
                    initialValue: availablePanchayaths.contains(_panchayathController.text.trim())
                        ? _panchayathController.text.trim()
                        : availablePanchayaths.first,
                    items: availablePanchayaths
                        .map((p) => DropdownMenuItem(value: p, child: Text(p, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (val) {
                      if (val != null && val.isNotEmpty) {
                        setState(() {
                          _panchayathController.text = val;
                        });
                        widget.onPanchayathChanged?.call(val);
                      }
                    },
                    validator: (v) => v == null || v.isEmpty
                        ? RegistrationLocalizer.tr(context, ml: 'ഗ്രാമപഞ്ചായത്ത് തിരഞ്ഞെടുക്കുക', en: 'Select Grama Panchayath')
                        : null,
                  );
                }

                return TextFormField(
                  key: const ValueKey('PANCHAYATH_FIELD'),
                  controller: _panchayathController,
                  decoration: InputDecoration(
                    labelText: RegistrationLocalizer.panchayathLabel(context),
                    border: const OutlineInputBorder(),
                    prefixIcon: const Icon(Icons.location_on_outlined),
                  ),
                  onChanged: (val) {
                    widget.onPanchayathChanged?.call(val.trim());
                  },
                );
              },
            ),
            const SizedBox(height: 14),

            // 5. Taluk Field (Auto-filled / Editable)
            TextFormField(
              key: const ValueKey('TALUK_FIELD'),
              controller: _talukController,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.talukLabel(context),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.map_outlined),
              ),
              onChanged: (val) {
                widget.onTalukChanged?.call(val.trim());
              },
            ),
            const SizedBox(height: 14),

            // 6. District Field (Auto-filled / Editable)
            TextFormField(
              key: const ValueKey('DISTRICT_FIELD'),
              controller: _districtController,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.districtLabel(context),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.holiday_village_outlined),
              ),
              onChanged: (val) {
                widget.onDistrictChanged?.call(val.trim());
              },
            ),

            const SizedBox(height: 24),
            Text(
              RegistrationLocalizer.livingPrefHeader(context),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 16),

            // 7. Living Preferences for Groom / Bride
            if (widget.gender == Gender.male) ...[
              SafeDropdown<String>(
                key: const ValueKey('MALE_LIVING_PREFERENCE'),
                decoration: InputDecoration(
                  labelText: AppLocalizations.of(
                    context,
                  )!.willingToStayAtWifesHouse,
                  border: const OutlineInputBorder(),
                  helperText: AppLocalizations.of(
                    context,
                  )!.residencePreferenceHelperText,
                  helperMaxLines: 4,
                ),
                initialValue: widget.groomStayWifeHouse,
                items: [
                  DropdownMenuItem(
                    value: 'YES',
                    child: Text(
                      RegistrationLocalizer.yes(context),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'NO',
                    child: Text(
                      RegistrationLocalizer.no(context),
                    ),
                  ),
                  DropdownMenuItem(
                    value: 'DEPENDS',
                    child: Text(
                      RegistrationLocalizer.tr(context, ml: 'ചർച്ച ചെയ്യാം', en: 'Open to Discuss'),
                    ),
                  ),
                ],
                onChanged: widget.onGroomStayChanged,
                validator: (v) => v == null ? 'Required' : null,
              ),
            ],

            if (widget.gender == Gender.female)
              SafeDropdown<String>(
                key: const ValueKey('FEMALE_LIVING_PREFERENCE'),
                decoration: InputDecoration(
                  labelText: RegistrationLocalizer.brideStayLabel(context),
                  border: const OutlineInputBorder(),
                ),
                initialValue: widget.brideHusbandStayHome,
                items: ['YES', 'NO', 'PREFER INDEPENDENT LIVING']
                    .map((c) => DropdownMenuItem(value: c, child: Text(RegistrationLocalizer.getOptionLabel(c, context))))
                    .toList(),
                onChanged: widget.onBrideStayChanged,
                validator: (v) => v == null ? 'Required' : null,
              ),
          ],
        ),
      ),
    );
  }
}
