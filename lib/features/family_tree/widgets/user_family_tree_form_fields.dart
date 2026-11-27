import 'package:flutter/material.dart';
import 'package:kurichiyar_matrimony/features/clan_feed/tharavadu_list.dart';

/// Form inputs for personal and tharavadu fields in UserFamilyTreeRegistrationScreen
class UserFamilyTreeFormFields extends StatelessWidget {
  final bool isPhoneVerified;
  final TextEditingController nameController;
  final TextEditingController tharavaduController;
  final TextEditingController bandhuController;
  final TextEditingController panthiController;
  final VoidCallback onSubmit;

  const UserFamilyTreeFormFields({
    super.key,
    required this.isPhoneVerified,
    required this.nameController,
    required this.tharavaduController,
    required this.bandhuController,
    required this.panthiController,
    required this.onSubmit,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: isPhoneVerified ? 1.0 : 0.45,
      child: IgnorePointer(
        ignoring: !isPhoneVerified,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: 'പൂർണ്ണമായ പേര് *',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            RawAutocomplete<String>(
              textEditingController: tharavaduController,
              focusNode: FocusNode(),
              optionsBuilder: (TextEditingValue textEditingValue) {
                final list = TharavaduService.tharavaduNames;
                if (textEditingValue.text.trim().isEmpty) {
                  return list;
                }
                final q = textEditingValue.text.trim().toLowerCase();
                return list.where((t) => t.toLowerCase().contains(q));
              },
              fieldViewBuilder:
                  (context, controller, focusNode, onFieldSubmitted) {
                return TextField(
                  controller: controller,
                  focusNode: focusNode,
                  decoration: const InputDecoration(
                    labelText: 'തറവാടിന്റെ പേര് *',
                    border: OutlineInputBorder(),
                  ),
                );
              },
              optionsViewBuilder: (context, onSelected, options) {
                return Align(
                  alignment: Alignment.topLeft,
                  child: Material(
                    elevation: 4.0,
                    borderRadius: BorderRadius.circular(12),
                    child: ConstrainedBox(
                      constraints:
                          const BoxConstraints(maxHeight: 200, maxWidth: 350),
                      child: ListView.builder(
                        padding: EdgeInsets.zero,
                        shrinkWrap: true,
                        itemCount: options.length,
                        itemBuilder: (BuildContext context, int index) {
                          final String option = options.elementAt(index);
                          return ListTile(
                            dense: true,
                            title: Text(option),
                            onTap: () => onSelected(option),
                          );
                        },
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 15),
            TextField(
              controller: bandhuController,
              decoration: const InputDecoration(
                labelText:
                    'ബന്ധുക്കളുടെ പേരുകൾ (bandhu_list - കോമ ഇട്ട് എഴുതുക)',
                hintText: 'ഉദാ: തറവാട് 1, തറവാട് 2',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 15),
            TextField(
              controller: panthiController,
              decoration: const InputDecoration(
                labelText: 'പന്തി വിവരങ്ങൾ (panthi_list - കോമ ഇട്ട് എഴുതുക)',
                hintText: 'ഉദാ: പന്തി തറവാട് 1, പന്തി തറവാട് 2',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0F1E36),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: onSubmit,
              child: const Text(
                'രജിസ്ട്രേഷൻ സബ്മിറ്റ് ചെയ്യുക',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

