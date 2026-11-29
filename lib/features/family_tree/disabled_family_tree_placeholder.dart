import 'package:flutter/material.dart';

/// 🌳 താൽക്കാലികമായി ഡിസേബിൾ ചെയ്ത ഫാമിലി ട്രീ പ്ലേസ്‌ഹോൾഡർ സ്ക്രീൻ
class DisabledFamilyTreePlaceholder extends StatelessWidget {
  final bool showAppBar;
  const DisabledFamilyTreePlaceholder({super.key, this.showAppBar = true});

  @override
  Widget build(BuildContext context) {
    final body = Center(
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.account_tree_outlined,
                size: 64,
                color: Colors.green.shade700,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'കുടുംബമാല (Family Tree)',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'കുടുംബമാല സേവനം കൂടുതൽ ഫീച്ചറുകളോടെ മെച്ചപ്പെടുത്തുന്നതിനായി താൽക്കാലികമായി നിർത്തിവെച്ചിരിക്കുകയാണ്.\n\nപുതിയ അപ്‌ഡേറ്റിൽ ഇത് വീണ്ടും ലഭ്യമാകുന്നതാണ്. നിങ്ങളുടെ വംശാവലി വിവരങ്ങൾ സുരക്ഷിതമാണ്.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey.shade700,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );

    if (!showAppBar) return body;

    return Scaffold(
      appBar: AppBar(
        title: const Text('കുടുംബമാല (Family Tree)'),
        backgroundColor: const Color(0xFF000080),
        foregroundColor: Colors.white,
      ),
      body: body,
    );
  }
}
