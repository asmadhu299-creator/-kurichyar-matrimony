import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Shows a beautiful, properly-encoded and aligned dialog allowing users
/// to submit a request to add a new Tharavadu / Family name when their
/// tharavadu is not found in the existing clan master list.
Future<void> showAddTharavaduDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (dialogCtx) => const AddTharavaduDialog(),
  );
}

class AddTharavaduDialog extends StatefulWidget {
  const AddTharavaduDialog({super.key});

  @override
  State<AddTharavaduDialog> createState() => _AddTharavaduDialogState();
}

class _AddTharavaduDialogState extends State<AddTharavaduDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _placeController = TextEditingController();
  final _phoneController = TextEditingController();

  bool _isSaving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _placeController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  TextStyle _malayalamStyle({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.normal,
    Color? color,
    double? height,
  }) {
    return GoogleFonts.notoSansMalayalam(
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: height,
    ).copyWith(
      fontFamilyFallback: const [
        'Noto Sans Malayalam',
        'Manjari',
        'Roboto',
        'sans-serif',
      ],
    );
  }

  Future<void> _submitRequest() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      await FirebaseFirestore.instance.collection('tharavadu_add_requests').add({
        'name': _nameController.text.trim(),
        'place': _placeController.text.trim(),
        'phone': _phoneController.text.trim(),
        'status': 'pending',
        'created_at': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      Navigator.of(context).pop();

      // Show success modal
      if (context.mounted) {
        showDialog<void>(
          context: context,
          builder: (successCtx) => AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check_circle_rounded, color: Colors.green, size: 28),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'വിജയിച്ചു (Success)',
                    style: _malayalamStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF0F1E36),
                    ),
                  ),
                ),
              ],
            ),
            content: Text(
              'നിങ്ങളുടെ തറവാട് വിവരങ്ങൾ വിജയകരമായി സമർപ്പിച്ചു. അഡ്മിൻ പരിശോധിച്ച് അംഗീകരിച്ച ശേഷം അറിയിപ്പ് ലഭിക്കുന്നതാണ്.',
              style: _malayalamStyle(
                fontSize: 13.5,
                color: Colors.black87,
                height: 1.45,
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(successCtx).pop(),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF0A1128),
                  textStyle: _malayalamStyle(fontSize: 14, fontWeight: FontWeight.bold),
                ),
                child: const Text('ശരി (OK)'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'അഭ്യർത്ഥന സമർപ്പിക്കുന്നതിൽ പരാജയപ്പെട്ടു: $e',
              style: _malayalamStyle(color: Colors.white),
            ),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      elevation: 12,
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: SingleChildScrollView(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 20),
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Header
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0A1128).withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: const Icon(
                          Icons.add_home_work_rounded,
                          color: Color(0xFF0A1128),
                          size: 26,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'പുതിയ തറവാട് ചേർക്കുക',
                              style: _malayalamStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.bold,
                                color: const Color(0xFF0A1128),
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Suggest New Tharavadu / Family',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey.shade600,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!_isSaving)
                        IconButton(
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: Icon(Icons.close, color: Colors.grey.shade500, size: 22),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Notice Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A), width: 1.2),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline_rounded,
                          color: Color(0xFFD97706),
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'കുറിച്ച്യ സമുദായത്തിലെ പ്രധാന 57 തറവാടുകളാണ് ലിസ്റ്റിൽ ഉള്ളത്. ഇതിൽ ഉൾപ്പെടാത്ത ശാഖാ തറവാടുകളോ വീട്ടുപേരുകളോ ഉണ്ടെങ്കിൽ ദയവായി താഴെ രേഖപ്പെടുത്തുക. പരിശോധനയ്ക്ക് ശേഷം അഡ്മിൻ ഇത് ഉൾപ്പെടുത്തുന്നതാണ്.',
                            style: _malayalamStyle(
                              fontSize: 12,
                              color: const Color(0xFF92400E),
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),

                  // Field 1: Tharavadu / House Name
                  Text(
                    'വീട്ടുപേര് / തറവാട് പേര്',
                    style: _malayalamStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _nameController,
                    enabled: !_isSaving,
                    style: _malayalamStyle(fontSize: 14.5, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'ഉദാ: കല്ലൂർ, പള്ളിയറ, വട്ടോളി...',
                      hintStyle: _malayalamStyle(fontSize: 13, color: Colors.grey.shade400),
                      prefixIcon: const Icon(Icons.home_outlined, size: 20, color: Color(0xFF0A1128)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        borderSide: const BorderSide(color: Color(0xFF0A1128), width: 1.8),
                      ),
                    ),
                    validator: (val) {
                      final v = val?.trim() ?? '';
                      if (v.isEmpty) {
                        return 'തറവാടിന്റെ പേര് നൽകുക (Required)';
                      }
                      if (v.length < 2) {
                        return 'കുറഞ്ഞത് 2 അക്ഷരങ്ങൾ ഉണ്ടായിരിക്കണം';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Field 2: Place / Location
                  Text(
                    'സ്ഥലം / പ്രദേശം',
                    style: _malayalamStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _placeController,
                    enabled: !_isSaving,
                    style: _malayalamStyle(fontSize: 14.5, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'ഉദാ: മാനന്തവാടി, വയനാട്...',
                      hintStyle: _malayalamStyle(fontSize: 13, color: Colors.grey.shade400),
                      prefixIcon: const Icon(Icons.location_on_outlined, size: 20, color: Color(0xFF0A1128)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        borderSide: const BorderSide(color: Color(0xFF0A1128), width: 1.8),
                      ),
                    ),
                    validator: (val) {
                      final v = val?.trim() ?? '';
                      if (v.isEmpty) {
                        return 'സ്ഥലം രേഖപ്പെടുത്തുക (Required)';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Field 3: Contact Phone
                  Text(
                    'ബന്ധപ്പെടേണ്ട ഫോൺ നമ്പർ',
                    style: _malayalamStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    enabled: !_isSaving,
                    style: const TextStyle(fontSize: 14.5, color: Colors.black87, letterSpacing: 0.5),
                    decoration: InputDecoration(
                      hintText: '10 അക്ക മൊബൈൽ നമ്പർ',
                      hintStyle: _malayalamStyle(fontSize: 13, color: Colors.grey.shade400),
                      prefixIcon: const Icon(Icons.phone_outlined, size: 20, color: Color(0xFF0A1128)),
                      filled: true,
                      fillColor: const Color(0xFFF8FAFC),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                        borderSide: const BorderSide(color: Color(0xFF0A1128), width: 1.8),
                      ),
                    ),
                    validator: (val) {
                      final clean = (val ?? '').replaceAll(RegExp(r'\D'), '');
                      if (clean.isEmpty) {
                        return 'ഫോൺ നമ്പർ നൽകുക (Required)';
                      }
                      if (clean.length < 10) {
                        return 'സാധുവായ 10 അക്ക മൊബൈൽ നമ്പർ നൽകുക';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),

                  // Buttons (Cancel and Submit)
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _isSaving ? null : () => Navigator.of(context).pop(),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            side: BorderSide(color: Colors.grey.shade300),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            'റദ്ദാക്കുക (Cancel)',
                            style: _malayalamStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: _isSaving ? null : _submitRequest,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            backgroundColor: const Color(0xFF0A1128),
                            foregroundColor: Colors.white,
                            elevation: 2,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  'സമർപ്പിക്കുക (Submit)',
                                  style: _malayalamStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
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
  }
}
