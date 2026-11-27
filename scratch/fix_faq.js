const fs = require('fs');

const filePath = 'lib/features/moiety_checker/checker_screen.dart';
let code = fs.readFileSync(filePath, 'utf8');

const targetStr = `return Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.05),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(10),
                clipBehavior: Clip.antiAlias,
                child: ExpansionTile(
                key: Key('faq_$idx'),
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
                  ],
                ),
              ),
            ),
          );
          }),
        ],
      ),
    );
  }
}`;

const replacementStr = `return Padding(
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
}`;

const normCode = code.replace(/\r\n/g, '\n');
const normTarget = targetStr.replace(/\r\n/g, '\n');
const normReplacement = replacementStr.replace(/\r\n/g, '\n');

if (normCode.includes(normTarget)) {
  fs.writeFileSync(filePath, normCode.replace(normTarget, normReplacement), 'utf8');
  console.log('SUCCESSFULLY REPLACED FAQ ACCORDION');
} else {
  console.log('Target still not matched.');
}
