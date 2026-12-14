// ignore_for_file: library_private_types_in_public_api, deprecated_member_use
part of '../registration_wizard.dart';

class Step9Final extends StatelessWidget {
  final _RegistrationWizardState state;
  const Step9Final(this.state, {super.key});

  @override
  Widget build(BuildContext context) {
    return state._buildCard(
      child: Form(
        key: state._formKeyStep9,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 24.0),
              child: Text(
                AppLocalizations.of(context)!.step9Instruction,
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            Container(
              width: 68,
              height: 68,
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
                Icons.verified_rounded,
                size: 36,
                color: Color(0xFFFFD700),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              AppLocalizations.of(context)!.stepTitleFinal,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
                letterSpacing: -0.2,
              ),
            ),
            const SizedBox(height: 24),

            // --- BIO SECTION ---
            Text(
              RegistrationLocalizer.tr(context, ml: 'എന്നെക്കുറിച്ച്', en: 'About Me'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const ValueKey('ABOUT_ME_FIELD'),
              controller: state._aboutMeController,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.tr(context, ml: 'എന്നെക്കുറിച്ച് ഫീൽഡ്', en: 'About Me Description'),
                border: const OutlineInputBorder(),
                hintText: RegistrationLocalizer.tr(context, ml: 'നിങ്ങളെക്കുറിച്ച് ലളിതമായി വിവരിക്കുക...', en: 'Describe yourself briefly...'),
              ),
            ),

            // --- PRIVACY SECTION ---
            const SizedBox(height: 24),
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0), width: 1.2),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppLocalizations.of(context)!.privacySettings,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        AppLocalizations.of(context)!.hideProfilePaid,
                      ),
                      subtitle: Text(
                        '${AppLocalizations.of(context)!.fee} \u20B9${state._privacyFee}',
                      ),
                      value: state._isProfileHiddenPaid,
                      onChanged: (val) {
                        if (val) {
                          showModalBottomSheet(
                            context: context,
                            isScrollControlled: true,
                            backgroundColor: Colors.transparent,
                            builder: (ctx) => _CashfreeRegistrationPaymentSheet(
                              state: state,
                              amount: state._privacyFee,
                              durationMonths: state._privacyDuration,
                              onSuccess: () {
                                Navigator.pop(ctx);
                                state.updateState(() {
                                  state._isProfileHiddenPaid = true;
                                  state._hideContactInfo = true;
                                  state._saveDraft();
                                });
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      '🎉 Cashfree പേയ്‌മെന്റ് വിജയകരം! പ്രൊഫൈൽ സുരക്ഷ അൺലോക്ക് ആയി.',
                                    ),
                                    backgroundColor: Color(0xFF1B5E20),
                                  ),
                                );
                              },
                              onFailure: ([String? errorMsg]) {
                                Navigator.pop(ctx);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                      'സൗജന്യ രജിസ്ട്രേഷൻ തുടരുന്നു (പ്രൊഫൈൽ സാധാരണ പോലെ ദൃശ്യമായിരിക്കും).',
                                    ),
                                    backgroundColor: Colors.blueGrey,
                                  ),
                                );
                                state.updateState(() {
                                  state._isProfileHiddenPaid = false;
                                  state._hideContactInfo = false;
                                  state._saveDraft();
                                });
                              },
                            ),
                          );
                        } else {
                          state.updateState(() {
                            state._isProfileHiddenPaid = false;
                            state._hideContactInfo = false;
                            state._saveDraft();
                          });
                        }
                      },
                      activeColor: const Color(0xFF000080),
                    ),
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text(
                        "പ്രൊമോഷണൽ മാർക്കറ്റിംഗ് സന്ദേശങ്ങൾ ലഭിക്കാൻ താല്പര്യമുണ്ടോ?",
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w500),
                      ),
                      value: state.isPromotionalOptIn,
                      activeColor: Colors.green,
                      onChanged: (bool value) {
                        state.updateState(() {
                          state.isPromotionalOptIn = value;
                          state._saveDraft();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 32),
            Text(
              RegistrationLocalizer.tr(
                context,
                ml: 'തദ്ദേശീയ ഏജന്റ് വഴിയാണ് നിങ്ങൾ രജിസ്റ്റർ ചെയ്യുന്നതെങ്കിൽ, അവരുടെ റെഫറൻസ് കോഡ് താഴെ നൽകുക. ഏജന്റ് കോഡുള്ള പ്രൊഫൈലുകൾ ഏജന്റ് ഡാഷ്‌ബോർഡ് വഴി അതിവേഗം അപ്രൂവ് ചെയ്യപ്പെടും.',
                en: 'If guided by a local Agent, enter their Reference Code below. Profiles with an Agent Code are processed faster through the local Agent Dashboard.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, color: Color(0xFF475569), height: 1.4),
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: state._agentCodeController,
              decoration: InputDecoration(
                labelText: RegistrationLocalizer.tr(
                  context,
                  ml: 'ഏജന്റ് റെഫറൻസ് കോഡ് (ഐച്ഛികം)',
                  en: 'Agent Reference Code (Optional)',
                ),
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.badge),
              ),
            ),
            const SizedBox(height: 32),

            // --- LEGAL DECLARATION CHECKLIST ---
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                RegistrationLocalizer.tr(
                  context,
                  ml: 'സത്യവാങ്മൂലം',
                  en: 'Legal Declaration Checklist',
                ),
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _buildLegalCheckbox(
              context,
              value: state._legalCheck1,
              onChanged: (val) => state.updateState(() {
                state._legalCheck1 = val ?? false;
              }),
              enText:
                  '1. I certify that all details provided (Age, Education, Occupation, Marital Status) are 100% accurate and true.',
              mlText:
                  '1. ഈ പ്രൊഫൈലിൽ ഞാൻ നൽകിയിരിക്കുന്ന എല്ലാ വിവരങ്ങളും (വയസ്സ്, വിദ്യാഭ്യാസം, ജോലി, വിവാഹ നില) 100% സത്യസന്ധവും കൃത്യവുമാണെന്ന് ഞാൻ സാക്ഷ്യപ്പെടുത്തുന്നു.',
            ),
            _buildLegalCheckbox(
              context,
              value: state._legalCheck2,
              onChanged: (val) => state.updateState(() {
                state._legalCheck2 = val ?? false;
              }),
              enText:
                  '2. I agree that verifying the background of profiles found through this app is my sole responsibility.',
              mlText:
                  '2. ഈ ആപ്പ് വഴി കണ്ടെത്തുന്ന ആലോചനകളുടെ പശ്ചാത്തലം നേരിട്ട് അന്വേഷിച്ച് ബോധ്യപ്പെടേണ്ടത് എന്റെ മാത്രം ഉത്തരവാദിത്തമാണെന്ന് ഞാൻ സമ്മതിക്കുന്നു.',
            ),
            _buildLegalCheckbox(
              context,
              value: state._legalCheck3,
              onChanged: (val) => state.updateState(() {
                state._legalCheck3 = val ?? false;
              }),
              enText:
                  '3. I promise not to misuse or misappropriate any data or phone numbers of other members.',
              mlText:
                  '3. മറ്റ് അംഗങ്ങളുടെ വിവരങ്ങളോ ഫോൺ നമ്പറോ ഞാൻ ദുരുപയോഗം ചെയ്യുകയോ ദുരുദ്ദേശത്തോടെ ഉപയോഗിക്കുകയോ ഇല്ല എന്ന് ഉറപ്പുനൽകുന്നു.',
            ),
            _buildLegalCheckbox(
              context,
              value: state._legalCheck4,
              onChanged: (val) => state.updateState(() {
                state._legalCheck4 = val ?? false;
              }),
              enText:
                  '4. I explicitly accept and bind myself to the full Terms & Conditions and Privacy Policy of Kurichiyar Matrimony.',
              mlText:
                  '4. കുറിച്ചിയർ മാട്രിമോണിയുടെ ഔദ്യോഗിക നിയമ വ്യവസ്ഥകളും സ്വകാര്യതാ നയങ്ങളും ഞാൻ പൂർണ്ണമായി വായിച്ചു മനസ്സിലാക്കി അംഗീകരിക്കുന്നു.',
            ),

            const SizedBox(height: 32),
            if (MockData().currentUser?.isAgent == true)
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pushNamed(context, '/agent_qr_scanner');
                },
                icon: const Icon(Icons.qr_code_scanner),
                label: Text(
                  AppLocalizations.of(context)!.scanUserQrCodeToFinalize,
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0A1128),
                  foregroundColor: Colors.white,
                  minimumSize: const Size(double.infinity, 50),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: const BorderSide(color: Color(0x40FFD700), width: 1.2),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CashfreeRegistrationPaymentSheet extends StatefulWidget {
  final _RegistrationWizardState state;
  final double amount;
  final int durationMonths;
  final VoidCallback onSuccess;
  final void Function([String? errorMsg]) onFailure;

  const _CashfreeRegistrationPaymentSheet({
    required this.state,
    required this.amount,
    this.durationMonths = 6,
    required this.onSuccess,
    required this.onFailure,
  });

  @override
  State<_CashfreeRegistrationPaymentSheet> createState() =>
      _CashfreeRegistrationPaymentSheetState();
}

class _CashfreeRegistrationPaymentSheetState
    extends State<_CashfreeRegistrationPaymentSheet> {
  bool _isProcessing = false;
  String? _paymentError;

  Future<void> _processCashfreePayment() async {
    setState(() {
      _isProcessing = true;
      _paymentError = null;
    });

    try {
      final user = FirebaseAuth.instance.currentUser;
      final phone = widget.state._phoneController.text.trim().isNotEmpty
          ? widget.state._phoneController.text.trim()
          : (user?.phoneNumber ?? '9876543210');
      final name = widget.state._nameController.text.trim().isNotEmpty
          ? widget.state._nameController.text.trim()
          : (user?.displayName ?? 'New Member');
      final cleanPhoneDigits = phone.replaceAll(RegExp(r'\D'), '');
      final rawEmail = widget.state._emailController.text.trim().isNotEmpty
          ? widget.state._emailController.text.trim()
          : user?.email;
      final email = CashfreePaymentHelper.sanitizeCustomerEmail(
        rawEmail,
        cleanPhoneDigits.isNotEmpty ? cleanPhoneDigits : 'member',
      );
      final userId = user?.uid ?? 'reg_${DateTime.now().millisecondsSinceEpoch}';

      final result = await PaymentService.instance.processPayment(
        context,
        PaymentParams(
          amount: widget.amount,
          purpose: 'Registration Privacy & Profile Protection Fee',
          userId: userId,
          customerPhone: phone,
          customerName: name,
          customerEmail: email,
          orderIdPrefix: 'REG_FEE',
          showLoadingModal: true,
          showSuccessDialog: true,
          showFailureSnackbar: false,
          successTitle: 'രജിസ്ട്രേഷൻ ഫീസ് വിജയകരം! 🎉',
          successSubtitle:
              'Cashfree വഴി ₹${widget.amount.toInt()} വിജയകരമായി അടച്ചു.',
          onSuccess: (paymentResult) async {
            if (mounted) setState(() => _isProcessing = false);
            widget.onSuccess();
          },
          onFailure: (errorMsg) {
            if (mounted) {
              setState(() {
                _isProcessing = false;
                _paymentError =
                    CashfreePaymentHelper.toMalayalamErrorMessage(errorMsg);
              });
            }
          },
          onCancel: () {
            if (mounted) setState(() => _isProcessing = false);
          },
        ),
      );

      if (!result.isSuccess && mounted) {
        setState(() {
          _isProcessing = false;
          _paymentError ??= CashfreePaymentHelper.toMalayalamErrorMessage(
            result.errorMessage,
          );
        });
      }
    } catch (e) {
      debugPrint('[CashfreeRegistration] Error: $e');
      if (mounted) {
        setState(() {
          _isProcessing = false;
          _paymentError = CashfreePaymentHelper.toMalayalamErrorMessage(
            e.toString(),
          );
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.only(
        top: 20,
        left: 20,
        right: 20,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF000080).withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.verified_user_rounded,
                size: 42,
                color: Color(0xFF000080),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'കുറിച്ച്യർ മാട്രിമോണി പ്രൊഫൈൽ സുരക്ഷ',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF000080),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'ഔദ്യോഗിക Cashfree പേയ്‌മെന്റ് ഗേറ്റ്‌വേ വഴി ₹${widget.amount.toInt()} അടയ്ക്കുക (${widget.durationMonths} മാസത്തേക്ക്)',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
          ),
          const SizedBox(height: 14),
          ProfilePrivacyPlanBanner(
            amount: widget.amount,
            durationMonths: widget.durationMonths,
          ),
          const SizedBox(height: 14),

          // Features breakdown
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.blue.shade50.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.blue.shade100),
            ),
            child: Column(
              children: [
                _buildBenefitRow(
                  Icons.lock_outline,
                  'പ്രൊഫൈൽ ഫോട്ടോയും ഫോൺ നമ്പറും പൂർണ്ണ സുരക്ഷിതം',
                ),
                const SizedBox(height: 8),
                _buildBenefitRow(
                  Icons.check_circle_outline,
                  'തത്സമയ ക്യാഷ്ഫ്രീ UPI (GPay, PhonePe, Paytm) സപ്പോർട്ട്',
                ),
                const SizedBox(height: 8),
                _buildBenefitRow(
                  Icons.credit_card,
                  'ഡെബിറ്റ്/ക്രെഡിറ്റ് കാർഡുകൾ & നെറ്റ് ബാങ്കിംഗ്',
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (_paymentError != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFFEF2F2),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFFECACA)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.error_outline_rounded,
                    color: Color(0xFFDC2626),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _paymentError!,
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: Color(0xFF991B1B),
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Cashfree Pay Button
          ElevatedButton(
            onPressed: _isProcessing ? null : _processCashfreePayment,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF000080),
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 2,
            ),
            child: _isProcessing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.payment_rounded, size: 20),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          _paymentError == null
                              ? 'Cashfree വഴി ₹${widget.amount.toInt()} അടയ്ക്കുക'
                              : 'വീണ്ടും ശ്രമിക്കുക (₹${widget.amount.toInt()})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 8),

          TextButton(
            onPressed: () {
              if (_paymentError != null) {
                widget.onFailure(_paymentError);
              } else {
                Navigator.pop(context);
              }
            },
            child: Text(
              _paymentError == null
                  ? 'ഇപ്പോൾ വേണ്ട (Cancel)'
                  : 'പേയ്‌മെന്റ് ഇല്ലാതെ സൗജന്യ രജിസ്ട്രേഷൻ തുടരുക',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey.shade700),
            ),
          ),
        ],
        ),
      ),
    );
  }

  Widget _buildBenefitRow(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF000080)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(fontSize: 12, color: Colors.black87),
          ),
        ),
      ],
    );
  }
}

Widget _buildLegalCheckbox(
  BuildContext context, {
  required bool value,
  required ValueChanged<bool?> onChanged,
  required String enText,
  required String mlText,
}) {
  final isMl = Localizations.localeOf(context).languageCode.toLowerCase() == 'ml';
  final displayText = isMl ? mlText : enText;

  return Padding(
    padding: const EdgeInsets.only(bottom: 12.0),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Checkbox(
          value: value,
          onChanged: onChanged,
          activeColor: const Color(0xFF0A1128),
          checkColor: Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
        ),
        Expanded(
          child: Text(
            displayText,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: Color(0xFF0F172A),
              height: 1.4,
            ),
          ),
        ),
      ],
    ),
  );
}
