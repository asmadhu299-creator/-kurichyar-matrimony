// ignore_for_file: library_private_types_in_public_api, deprecated_member_use
part of '../registration_wizard.dart';

class Step7DocumentVerification extends StatelessWidget {
  final _RegistrationWizardState state;
  const Step7DocumentVerification(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return state._buildCard(
        child: Form(
          key: state._formKeyStep7,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 24.0),
                  child: Text(
                    AppLocalizations.of(context)!.step7Instruction,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Colors.black87,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                ),
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A1128),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFFFFD700), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF0A1128).withValues(alpha: 0.2),
                        blurRadius: 14,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.verified_user_rounded,
                    size: 36,
                    color: Color(0xFFFFD700),
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  AppLocalizations.of(context)!.stepTitleIdentity,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'യൂസർമാരുടെ സുരക്ഷ ഉറപ്പാക്കുന്നതിനായി സർക്കാർ അംഗീകൃത തിരിച്ചറിയൽ രേഖ അപ്ലോഡ് ചെയ്യേണ്ടത് നിർബന്ധമാണ്.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  RegistrationLocalizer.selectIdDocType(context),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: state._idType,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    border: OutlineInputBorder(),
                    contentPadding: EdgeInsets.symmetric(horizontal: 16),
                  ),
                  items:
                      [
                            'Aadhaar Card',
                            'PAN Card',
                            'Driving Licence',
                            'Voter ID',
                            'Passport',
                          ]
                          .map(
                            (t) => DropdownMenuItem(
                              value: t,
                              child: Text(
                                RegistrationLocalizer.getOptionLabel(t, context),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                  onChanged: (v) {
                    if (v != null) {
                      state._selectIdDocumentType(v);
                    }
                  },
                ),
                const SizedBox(height: 8),
                const Text(
                  RegistrationLocalizer.allowedIdCardsNote,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  RegistrationLocalizer.enterIdNumberLabel(context),
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 8),
                TextFormField(
                  controller: state._idNumberController,
                  focusNode: state._idNumberFocus,
                  enabled: true,
                  readOnly: false,
                  keyboardType: state._idType == 'Aadhaar Card'
                      ? TextInputType.number
                      : TextInputType.text,
                  textCapitalization: TextCapitalization.characters,
                  onChanged: (_) => state._markIdNumberManuallyEdited(),
                  decoration: InputDecoration(
                    border: const OutlineInputBorder(),
                    hintText: RegistrationLocalizer.enterIdNumberHint(context),
                    counterText: "",
                    suffixIconConstraints: const BoxConstraints(
                      minWidth: 0,
                      minHeight: 0,
                    ),
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: state._idNumberController,
                      builder: (_, value, __) {
                        if (value.text.isEmpty) return const SizedBox.shrink();
                        return IconButton(
                          icon: const Icon(Icons.clear_rounded, size: 20),
                          tooltip: 'Clear',
                          onPressed: state._clearIdNumber,
                        );
                      },
                    ),
                  ),
                  validator: (_) => null,
                ),
                const SizedBox(height: 24),
                if (state._isAiProcessingId) ...[
                  Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEEF2FF),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFC7D2FE)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF3730A3),
                          ),
                        ),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'AI പ്രോസസ്സിംഗ്...',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF312E81),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                if (state.hasSelectedIdDocument) ...[
                  Container(
                    width: double.infinity,
                    constraints: const BoxConstraints(
                      minHeight: 150,
                      maxHeight: 225,
                    ),
                    padding: const EdgeInsets.all(6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0xFF16A34A),
                        width: 1.5,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: state._idDocumentBytes != null
                          ? Image.memory(
                              state._idDocumentBytes!,
                              fit: BoxFit.contain,
                              width: double.infinity,
                            )
                          : (state._idDocumentUrl != null &&
                                  state._idDocumentUrl!.startsWith('http')
                              ? Image.network(
                                  state._idDocumentUrl!,
                                  fit: BoxFit.contain,
                                  width: double.infinity,
                                )
                              : (!kIsWeb && state._idDocumentLocalPath != null
                                  ? Image.file(
                                      File(state._idDocumentLocalPath!),
                                      fit: BoxFit.contain,
                                      width: double.infinity,
                                    )
                                  : Image.asset(
                                      'assets/images/placeholder.png',
                                      fit: BoxFit.contain,
                                      width: double.infinity,
                                    ))),
                    ),
                  ),
                  const SizedBox(height: 12),
                  IdDetectedCardBadge(
                    detectedType: state._detectedIdType,
                    selectedType: state._idType,
                  ),
                  if (state._idVerificationSummary != null) ...[
                    const SizedBox(height: 10),
                    IdVerificationStatusCard(
                      summary: state._idVerificationSummary!,
                    ),
                  ],
                  const SizedBox(height: 10),
                  Text(
                    RegistrationLocalizer.docAttachedSuccess(context),
                    style: const TextStyle(
                      color: Colors.green,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                ElevatedButton.icon(
                  onPressed: state._isUploadingID
                      ? null
                      : () => state._showImageSourceActionSheet(false),
                  icon: state._isUploadingID
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.upload_file),
                  label: Text(
                    RegistrationLocalizer.uploadIdButton(
                      context,
                      state.hasSelectedIdDocument,
                      state._isUploadingID,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: (!state.hasSelectedIdDocument)
                        ? const Color(0xFF0A1128)
                        : const Color(0xFF15803D),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 26,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: const BorderSide(
                        color: Color(0x40FFD700),
                        width: 1.2,
                      ),
                    ),
                  ),
                ),
                if (state._isUploadingID) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F5F9),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Color(0xFF0A1128),
                          ),
                        ),
                        SizedBox(width: 12),
                        Flexible(
                          child: Text(
                            'Compressing & Uploading ID... Please wait',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Color(0xFF0A1128),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
    );
  }
}
