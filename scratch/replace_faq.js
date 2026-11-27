const fs = require('fs');

const filePath = 'lib/features/moiety_checker/checker_screen.dart';
let code = fs.readFileSync(filePath, 'utf8').replace(/\r\n/g, '\n');

const startIdx = code.indexOf('Widget _buildFaqAccordion()');

const newMethod = `Widget _buildFaqAccordion() {
    final faqs = [
      {
        'q': 'എന്താണ് പന്തിയും (Pandi) ബന്ധുവും (Bandhu)?',
        'a':
            'കുറിച്ച്യർ സമുദായത്തിലെ 57 തറവാടുകൾ പന്തി, ബന്ധു എന്നീ രണ്ട് പ്രധാന ഇല്ലങ്ങളായി തിരിച്ചിരിക്കുന്നു. ഒരു ഇല്ലത്തിലെ അംഗം മറ്റേ ഇല്ലത്തിലെ അംഗത്തെ മാത്രമേ വിവാഹം കഴിക്കാൻ പാടുള്ളൂ (Exogamy Rule).',
      },
      {
        'q':
            'വരന്റെയും വധുവിന്റെയും അമ്മയുടെയും അച്ഛന്റെയും തറവാടുകൾ പരിശോധിക്കേണ്ടതുണ്ടോ?',
        'a':
            'അതെ, പൂർണ്ണ പൊരുത്ത കൃത്യതയ്ക്കായി അമ്മയുടെ തറവാടുകൾ വ്യത്യസ്ത ഇല്ലങ്ങളിൽ നിന്നുള്ളവരായിരിക്കണം. കൂടാതെ അച്ഛന്റെ തറവാടും പാരമ്പര്യമായി പരിശോധിക്കപ്പെടുന്നു.',
      },
      {
        'q': 'ഒരേ ഇല്ലക്കാർ തമ്മിൽ വിവാഹം കഴിച്ചാൽ എന്ത് സംഭവിക്കും?',
        'a':
            'പരമ്പരാഗത നിയമപ്രകാരം ഒരേ ഇല്ലക്കാർ (Pandi ↔ Pandi / Bandhu ↔ Bandhu) സഹോദരസ്ഥാനത്തുള്ളവരായതിനാൽ വിവാഹം അനുവദനീയമല്ല.',
      },
    ];

    return Material(
      color: Colors.white.withValues(alpha: 0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.15)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.help_outline, color: Colors.amber, size: 20),
                SizedBox(width: 8),
                Text(
                  'Quick Guide & FAQ Box',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ...faqs.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final isExpanded = _expandedFaqIndex == idx;

              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ExpansionTile(
                    key: Key('faq_$idx'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    initiallyExpanded: isExpanded,
                    onExpansionChanged: (exp) {
                      setState(() {
                        _expandedFaqIndex = exp ? idx : -1;
                      });
                    },
                    iconColor: Colors.amber,
                    collapsedIconColor: Colors.white70,
                    title: Text(
                      item['q']!,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                        child: Text(
                          item['a']!,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
`;

code = code.substring(0, startIdx) + newMethod;
fs.writeFileSync(filePath, code, 'utf8');
console.log('REPLACED _buildFaqAccordion SUCCESSFULLY');
