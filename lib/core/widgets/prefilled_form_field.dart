import 'package:flutter/material.dart';

/// 🔒 മാട്രിമോണി പ്രൊഫൈലിൽ നിന്ന് മുൻകൂട്ടി ലഭ്യമായ വിവരങ്ങൾ ഓട്ടോഫിൽ ചെയ്യാനും,
/// അവ ലോക്ക് ചെയ്തു കാണിക്കാനും പുതിയ വിവരങ്ങൾ ചേർക്കാനുമുള്ള റീയൂസബിൾ ഫോം ഫീൽഡ്.
class PrefilledFormField extends StatefulWidget {
  final String fieldKey;
  final String labelText;
  final TextEditingController controller;
  final Map<String, dynamic> matrimonyData;
  final TextInputType keyboardType;
  final Widget? prefixIcon;
  final String? Function(String?)? validator;
  final String? helperText;
  final bool isMandatory;
  final int maxLines;

  const PrefilledFormField({
    super.key,
    required this.fieldKey,
    required this.labelText,
    required this.controller,
    required this.matrimonyData,
    this.keyboardType = TextInputType.text,
    this.prefixIcon,
    this.validator,
    this.helperText,
    this.isMandatory = true,
    this.maxLines = 1,
  });

  @override
  State<PrefilledFormField> createState() => _PrefilledFormFieldState();
}

class _PrefilledFormFieldState extends State<PrefilledFormField> {
  late bool _isAlreadyFilled;

  @override
  void initState() {
    super.initState();
    _checkAndAutofill();
  }

  @override
  void didUpdateWidget(covariant PrefilledFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.matrimonyData != widget.matrimonyData ||
        oldWidget.fieldKey != widget.fieldKey) {
      _checkAndAutofill();
    }
  }

  void _checkAndAutofill() {
    final rawVal = widget.matrimonyData[widget.fieldKey];
    _isAlreadyFilled = rawVal != null && rawVal.toString().trim().isNotEmpty;

    // പൂരിപ്പിച്ചതാണെങ്കിൽ ആ വാല്യൂ ടെക്സ്റ്റ് ഫീൽഡിലേക്ക് തനിയെ ഇടുന്നു
    if (_isAlreadyFilled && widget.controller.text.isEmpty) {
      widget.controller.text = rawVal.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextFormField(
            controller: widget.controller,
            // ഓൾറെഡി പൂരിപ്പിച്ചതാണെങ്കിൽ എഡിറ്റ് ചെയ്യാൻ പറ്റാത്തവിധം ലോക്ക് ചെയ്യുന്നു
            readOnly: _isAlreadyFilled,
            keyboardType: widget.keyboardType,
            maxLines: widget.maxLines,
            style: TextStyle(
              fontSize: 15,
              fontWeight: _isAlreadyFilled ? FontWeight.w600 : FontWeight.normal,
              color: _isAlreadyFilled ? const Color(0xFF1E293B) : Colors.black87,
            ),
            decoration: InputDecoration(
              labelText: widget.labelText,
              labelStyle: TextStyle(
                color: _isAlreadyFilled ? const Color(0xFF64748B) : const Color(0xFF0F1E36),
                fontWeight: FontWeight.w500,
              ),
              prefixIcon: widget.prefixIcon,
              // ലോക്ക് ചെയ്തതാണെങ്കിൽ ലോക്ക് ഐക്കണും ടൂൾടിപ്പും കാണിക്കുന്നു
              suffixIcon: _isAlreadyFilled
                  ? Tooltip(
                      message: "മാട്രിമോണി പ്രൊഫൈലിൽ നിന്ന് സ്ഥിരീകരിച്ച വിവരം (ലോക്ക് ചെയ്തു)",
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.verified, size: 16, color: Color(0xFFD4AF37)),
                            SizedBox(width: 4),
                            Icon(Icons.lock, size: 16, color: Color(0xFF64748B)),
                          ],
                        ),
                      ),
                    )
                  : const Icon(Icons.edit_note, size: 20, color: Color(0xFF94A3B8)),
              helperText: _isAlreadyFilled
                  ? "മാട്രിമോണി അക്കൗണ്ടിൽ നിന്ന് സ്വയം എടുത്ത വിവരങ്ങൾ"
                  : widget.helperText,
              helperStyle: TextStyle(
                fontSize: 11,
                color: _isAlreadyFilled ? const Color(0xFF8C6D32) : const Color(0xFF94A3B8),
              ),
              filled: true,
              fillColor: _isAlreadyFilled ? const Color(0xFFF8FAFC) : Colors.white,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFFCBD5E1)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(
                  color: _isAlreadyFilled ? const Color(0xFFE2E8F0) : const Color(0xFFCBD5E1),
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: Color(0xFF0F1E36), width: 1.8),
              ),
            ),
            validator: (value) {
              if (widget.isMandatory) {
                if (value == null || value.trim().isEmpty) {
                  return "${widget.labelText} പൂരിപ്പിക്കേണ്ടതുണ്ട്";
                }
              }
              if (widget.validator != null) {
                return widget.validator!(value);
              }
              return null;
            },
          ),
        ],
      ),
    );
  }
}

/// 📋 കോമൺ ഫംഗ്ഷൻ (നിങ്ങളുടെ കോഡിൽ നേരിട്ട് ഉപയോഗിക്കാൻ)
Widget buildFormField({
  required Map<String, dynamic> matrimonyData,
  required String fieldKey,
  required String labelText,
  required TextEditingController controller,
  TextInputType keyboardType = TextInputType.text,
  Widget? prefixIcon,
  String? Function(String?)? validator,
}) {
  return PrefilledFormField(
    fieldKey: fieldKey,
    labelText: labelText,
    controller: controller,
    matrimonyData: matrimonyData,
    keyboardType: keyboardType,
    prefixIcon: prefixIcon,
    validator: validator,
  );
}
