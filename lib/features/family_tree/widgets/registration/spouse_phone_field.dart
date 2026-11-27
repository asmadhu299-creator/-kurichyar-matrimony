import 'package:flutter/material.dart';

/// Optional phone number input for wife (used for automated future profile matching)
class SpousePhoneField extends StatelessWidget {
  final TextEditingController controller;

  const SpousePhoneField({
    super.key,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.phone,
      decoration: const InputDecoration(
        labelText: 'ഭാര്യയുടെ ഫോൺ നമ്പർ (Optional)',
        hintText: '10 അക്ക മൊബൈൽ നമ്പർ',
        prefixIcon: Icon(Icons.phone_outlined),
        helperText:
            'നിർബന്ധമില്ല (ഭാര്യ പിന്നീട് രജിസ്റ്റർ ചെയ്യുമ്പോൾ ഓട്ടോമാറ്റിക്കായി ലിങ്ക് ചെയ്യപ്പെടും)',
      ),
    );
  }
}

