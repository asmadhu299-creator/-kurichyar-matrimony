// ignore_for_file: library_private_types_in_public_api, deprecated_member_use
part of 'package:kurichiyar_matrimony/features/registration/registration_wizard.dart';

class Step8MediaSecurity extends StatelessWidget {
  final _RegistrationWizardState state;
  const Step8MediaSecurity(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return state._buildCard(
      child: Form(
        key: state._formKeyStep8,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 24.0),
                child: const Text(
                  'നിങ്ങളുടെ വ്യക്തമായ ഫോട്ടോയും സുരക്ഷാ വിവരങ്ങളും നൽകുക.',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.black87,
                    fontStyle: FontStyle.italic,
                  ),
                ),
              ),
              Text(
                AppLocalizations.of(context)!.stepTitleMedia,
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Step8PhotoAuthenticityNotice(
                reviewStatus: state._photoReviewStatus,
                hasUploadedPhoto: state.hasSelectedPhoto,
              ),
              const SizedBox(height: 10),
              if (state._profilePhotoError != null) ...[
                Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    border: Border.all(color: Colors.red.shade300, width: 1.5),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(Icons.error_outline, color: Colors.red.shade900),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state._profilePhotoError!,
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              Center(
                child: GestureDetector(
                  onTap: state._isUploadingProfile
                      ? null
                      : () => state._showImageSourceActionSheet(true),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 250),
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: state.hasSelectedPhoto
                          ? const LinearGradient(
                              colors: [Color(0xFF0A1128), Color(0xFFFFD700)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            )
                          : null,
                      border: !state.hasSelectedPhoto
                          ? Border.all(
                              color: state._profilePhotoError != null
                                  ? const Color(0xFFEF4444)
                                  : const Color(0xFFCBD5E1),
                              width: 2.0,
                            )
                          : null,
                      boxShadow: state.hasSelectedPhoto
                          ? [
                              BoxShadow(
                                color: const Color(0xFF0A1128).withValues(alpha: 0.25),
                                blurRadius: 16,
                                offset: const Offset(0, 4),
                              ),
                            ]
                          : null,
                    ),
                    child: CircleAvatar(
                      radius: 54,
                      backgroundColor: const Color(0xFFF1F5F9),
                      backgroundImage: state._profilePhotoBytes != null
                          ? MemoryImage(state._profilePhotoBytes!) as ImageProvider
                          : (state._profilePhotoUrl != null &&
                                  state._profilePhotoUrl!.startsWith('http')
                              ? NetworkImage(state._profilePhotoUrl!) as ImageProvider
                              : (!kIsWeb && state._profilePhotoLocalPath != null
                                  ? FileImage(File(state._profilePhotoLocalPath!)) as ImageProvider
                                  : null)),
                      child: state._isUploadingProfile
                          ? const CircularProgressIndicator(
                              color: Color(0xFF0A1128),
                              strokeWidth: 2.5,
                            )
                          : (!state.hasSelectedPhoto)
                          ? const Icon(
                              Icons.add_a_photo_rounded,
                              size: 32,
                              color: Color(0xFF0A1128),
                            )
                          : null,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Center(
                child: Text(
                  state._isUploadingProfile
                      ? 'ക്രോപ്പ് ചെയ്ത ഫോട്ടോ പ്രോസസ്സ് & അപ്‌ലോഡ് ചെയ്യുന്നു...'
                      : AppLocalizations.of(context)!.tapToUploadPrimaryPhoto,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: state._isUploadingProfile
                        ? const Color(0xFF1D4ED8)
                        : const Color(0xFF0F172A),
                  ),
                ),
              ),
              if (state._profilePhotoBytes != null) ...[
                const SizedBox(height: 8),
                Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFECFDF5),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: const Color(0xFFA7F3D0)),
                    ),
                    child: Text(
                      'പാസ്പോർട്ട് സൈസ്: ${(state._profilePhotoBytes!.length / 1024).toStringAsFixed(0)} KB (≤ 200 KB) ✓',
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF065F46),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 14),
              Center(
                child: Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    OutlinedButton.icon(
                      onPressed: state._isUploadingProfile
                          ? null
                          : () => state._showImageSourceActionSheet(true),
                      icon: const Icon(Icons.photo_camera_outlined, size: 18),
                      label: Text(
                        state.hasSelectedPhoto
                            ? 'ഫോട്ടോ മാറ്റുക'
                            : 'ഫോട്ടോ എടുക്കുക',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0A1128),
                        side: const BorderSide(color: Color(0xFFCBD5E1)),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: state._isUploadingProfile
                          ? null
                          : state._openStep8Cropper,
                      icon: const Icon(Icons.crop_rounded, size: 18),
                      label: const Text('മുഖം ക്രോപ്പ് ചെയ്യുക (Crop)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0A1128),
                        foregroundColor: const Color(0xFFFFD700),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8FAFC),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      RegistrationLocalizer.marketingConsentTitle(context),
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<bool>(
                            value: true,
                            groupValue: state._isMarketingAllowed,
                            activeColor: const Color(0xFF0A1128),
                            title: Text(
                              RegistrationLocalizer.yes(context),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            contentPadding: EdgeInsets.zero,
                            onChanged: (val) =>
                                _handleConsentChange(context, val),
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<bool>(
                            value: false,
                            groupValue: state._isMarketingAllowed,
                            activeColor: const Color(0xFF0A1128),
                            title: Text(
                              RegistrationLocalizer.no(context),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            contentPadding: EdgeInsets.zero,
                            onChanged: (val) =>
                                _handleConsentChange(context, val),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _handleConsentChange(BuildContext context, bool? value) {
    if (value == true) {
      if (!state.hasSelectedPhoto) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              RegistrationLocalizer.tr(
                context,
                ml: 'ആദ്യം ഒരു പ്രൊഫൈൽ ഫോട്ടോ അപ്‌ലോഡ് ചെയ്യുക!',
                en: 'Please upload a profile photo first!',
              ),
            ),
          ),
        );
        return;
      }
      state.updateState(() {
        state._isMarketingAllowed = true;
      });
      _showAdPreviewDialog(context);
    } else {
      state.updateState(() {
        state._isMarketingAllowed = false;
      });
    }
  }

  void _showAdPreviewDialog(BuildContext context) {
    final fullName = state._nameController.text.trim();
    final age = state._dob != null
        ? (DateTime.now().year - state._dob!.year).toString()
        : '25';
    final careerSector = state._careerSector ?? '';
    final careerDetail = state._careerDetailController.text.trim();

    final careerLabels = {
      'Government Job': 'സർക്കാർ ജോലി',
      'Private Job': 'സ്വകാര്യ മേഖല',
      'Business': 'സ്വയം തൊഴിൽ / ബിസിനസ്സ്',
      'Agriculture / Farming': 'കൃഷി',
      'Unemployed': 'തൊഴിൽ ഇല്ല',
      'Others': 'മറ്റുള്ളവ',
      'Home Maker': 'വീട്ടമ്മ',
      'Preparing for PSC / Competitive Exams':
          'പി.എസ്.സി / പരീക്ഷകൾക്ക് തയ്യാറെടുക്കുന്നു',
    };

    final localizedSector = careerLabels[careerSector] ?? careerSector;

    String occupation = '';
    if (careerSector == 'Business' || careerSector == 'Others') {
      occupation = careerDetail.isNotEmpty ? careerDetail : localizedSector;
    } else {
      occupation = [
        localizedSector,
        careerDetail,
      ].where((s) => s.trim().isNotEmpty).join(' - ');
    }

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 20,
            vertical: 24,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28),
            child: Container(
              color: const Color(
                0xFFF9F4EB,
              ), // ട്രഡീഷണൽ വുഡൻ/ക്രീം ബാക്ക്ഗ്രൗണ്ട്
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 24,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 1. ഏറ്റവും മുകളിലെ ലോഗോയും ആപ്പ് പേരും
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.favorite,
                            color: Color(0xFFC0392B),
                            size: 26,
                          ),
                          const SizedBox(width: 8),
                          const Text(
                            "Kurichar Matrimony",
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF8B2500),
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),

                      // 2. മലയാളം ഹെഡ്ലൈൻ
                      const Text(
                        "നിങ്ങളുടെ അനുയോജ്യമായ\nജീവിതപങ്കാളിയെ കണ്ടെത്തൂ",
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFB71C1C),
                          height: 1.3,
                        ),
                      ),
                      const SizedBox(height: 20),

                      // 3. ഫ്രെയിമിലുള്ള പ്രൊഫൈൽ ഫോട്ടോ
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: const Color(0xFFB8860B), // ഗോൾഡൻ ബോർഡർ
                            width: 3.5,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.brown.withValues(alpha: 0.2),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: CircleAvatar(
                          radius: 65,
                          backgroundColor: Colors.grey.shade300,
                          backgroundImage: state._profilePhotoLocalPath != null
                              ? FileImage(File(state._profilePhotoLocalPath!))
                                    as ImageProvider
                              : (state._profilePhotoUrl != null
                                    ? (state._profilePhotoUrl!.startsWith(
                                                'http',
                                              )
                                              ? NetworkImage(
                                                  state._profilePhotoUrl!,
                                                )
                                              : FileImage(
                                                  File(state._profilePhotoUrl!),
                                                ))
                                          as ImageProvider
                                    : null),
                          child:
                              (state._profilePhotoLocalPath == null &&
                                  state._profilePhotoUrl == null)
                              ? const Icon(
                                  Icons.person,
                                  size: 65,
                                  color: Colors.grey,
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 16),

                      // 4. പേര്, വയസ്സ്, ജോലി
                      Text(
                        fullName.isNotEmpty ? fullName : "User Name",
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF2C3E50),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "വയസ്സ്: $age  |  ജോലി: ${occupation.trim().isNotEmpty ? occupation.trim() : "വിവരങ്ങൾ ലഭ്യമല്ല"}",
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF424242),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 5. ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്യാനുള്ള മെസ്സേജ് ബോക്സ്
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F5E9),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFA5D6A7)),
                        ),
                        child: const Text(
                          "കൂടുതൽ വിവരങ്ങൾ അറിയാൻ ഇപ്പോൾ\nതന്നെ ഞങ്ങളുടെ ആപ്പ് ഇൻസ്റ്റാൾ ചെയ്യൂ!",
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1B5E20),
                            height: 1.3,
                          ),
                        ),
                      ),
                      const SizedBox(height: 18),

                      // 6. QR Code & Website Link
                      ListenableBuilder(
                        listenable: SupportContactService.instance,
                        builder: (context, _) {
                          final contact = SupportContactService.instance.current;
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      color: Colors.white,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: Colors.grey.shade300,
                                      ),
                                    ),
                                    child: QrImageView(
                                      data: contact.websiteUrl,
                                      version: QrVersions.auto,
                                      size: 64,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Expanded(
                                    child: Text(
                                      "സ്കാൻ ചെയ്ത്\nഡൗൺലോഡ് ചെയ്യുക",
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF37474F),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                "സന്ദർശിക്കുക: ${contact.websiteDisplay}",
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF616161),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 22),

                      // 7. ആക്ഷൻ ബട്ടണുകൾ (റദ്ദാക്കുക & സ്ഥിരീകരിക്കുക)
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                side: const BorderSide(
                                  color: Color(0xFF0D1B2A),
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                state.updateState(() {
                                  state._isMarketingAllowed = false;
                                });
                              },
                              child: Text(
                                RegistrationLocalizer.tr(context, ml: 'റദ്ദാക്കുക', en: 'Cancel'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF0D1B2A),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFC0392B),
                                padding: const EdgeInsets.symmetric(
                                  vertical: 12,
                                ),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(30),
                                ),
                              ),
                              onPressed: () {
                                Navigator.pop(dialogContext);
                                // already set to true in _handleConsentChange
                              },
                              child: Text(
                                RegistrationLocalizer.tr(context, ml: 'സ്ഥിരീകരിക്കുക', en: 'Confirm'),
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
