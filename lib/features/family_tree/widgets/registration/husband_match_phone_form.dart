import 'package:flutter/material.dart';
import 'husband_match_summary_card.dart';

/// Form body for HusbandMatchDialog displaying husband details and wife's phone field
class HusbandMatchPhoneForm extends StatelessWidget {
  final GlobalKey<FormState> formKey;
  final String husbandName;
  final String husbandTharavadu;
  final TextEditingController phoneController;

  const HusbandMatchPhoneForm({
    super.key,
    required this.formKey,
    required this.husbandName,
    required this.husbandTharavadu,
    required this.phoneController,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      child: Form(
        key: formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RichText(
              text: TextSpan(
                style: const TextStyle(
                  fontSize: 14,
                  color: Colors.black87,
                  height: 1.4,
                ),
                children: [
                  const TextSpan(text: 'നിങ്ങളുടെ ഭർത്താവ് '),
                  TextSpan(
                    text: '[$husbandName]',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF000080),
                    ),
                  ),
                  const TextSpan(
                    text:
                        ' കുടുംബമാലയിൽ വിവരങ്ങൾ നേരത്തെ ചേർത്തിട്ടുണ്ട്. നിങ്ങളുടെ ഫോൺ നമ്പർ നൽകി ഈ കുടുംബവുമായി ബന്ധിപ്പിക്കുക.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            HusbandMatchSummaryCard(
              husbandName: husbandName,
              husbandTharavadu: husbandTharavadu,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: phoneController,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'നിങ്ങളുടെ ഫോൺ നമ്പർ (ഭാര്യയുടെ നമ്പർ)',
                hintText: '10 അക്ക മൊബൈൽ നമ്പർ',
                prefixIcon: Icon(Icons.phone),
                border: OutlineInputBorder(),
              ),
              validator: (val) {
                if (val == null || val.trim().isEmpty) {
                  return 'ഫോൺ നമ്പർ നൽകുക';
                }
                if (val.trim().replaceAll(RegExp(r'\D'), '').length < 10) {
                  return 'സാധുവായ 10 അക്ക നമ്പർ നൽകുക';
                }
                return null;
              },
            ),
          ],
        ),
      ),
    );
  }
}

