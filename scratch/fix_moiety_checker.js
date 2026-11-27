const fs = require('fs');

const filePath = 'lib/features/moiety_checker/checker_screen.dart';
let code = fs.readFileSync(filePath, 'utf8');

// 1. In _buildRecentMatchesSection, ensure Padding and Material are properly closed:
const recentMatchesTarget = `          }),
        ],
      ),
    );
  }

  Widget _buildFaqAccordion() {`;

const recentMatchesReplacement = `          }),
        ],
      ),
    ),
  );
}

  Widget _buildFaqAccordion() {`;

if (code.includes(recentMatchesTarget)) {
  code = code.replace(recentMatchesTarget, recentMatchesReplacement);
  console.log('Fixed _buildRecentMatchesSection closing tags.');
} else {
  console.log('recentMatchesTarget not found or already fixed.');
}

// 2. In _buildFaqAccordion, replace inner Container/Material wrapping ExpansionTile and outer closing
const faqItemRegex = /return Container\(\s*margin:\s*const EdgeInsets\.only\(bottom: 8\),\s*decoration:\s*BoxDecoration\(\s*color:\s*Colors\.white\.withValues\(alpha: 0\.05\),\s*borderRadius:\s*BorderRadius\.circular\(10\),\s*\),\s*child:\s*Material\(\s*color:\s*Colors\.transparent,\s*borderRadius:\s*BorderRadius\.circular\(10\),\s*clipBehavior:\s*Clip\.antiAlias,\s*child:\s*ExpansionTile\([\s\S]*?children:\s*\[[\s\S]*?padding:\s*const EdgeInsets\.fromLTRB\(16, 0, 16, 12\),[\s\S]*?child:\s*Text\([\s\S]*?item\['a'\]![\s\S]*?\),[\s\S]*?\),[\s\S]*?\],[\s\S]*?\),[\s\S]*?\),[\s\S]*?\);[\s\S]*?\}\),[\s\S]*?\],[\s\S]*?\),[\s\S]*?\);[\s\S]*?\}/;

// Let's do exact string replacement for the FAQ accordion items:
const faqOld = `            return Container(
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
  }`;

const faqNew = `            return Padding(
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

// Normalize line endings for replacement
const normalizedCode = code.replace(/\r\n/g, '\n');
const normalizedOld = faqOld.replace(/\r\n/g, '\n');
const normalizedNew = faqNew.replace(/\r\n/g, '\n');

if (normalizedCode.includes(normalizedOld)) {
  code = normalizedCode.replace(normalizedOld, normalizedNew);
  console.log('Fixed _buildFaqAccordion structure.');
} else {
  console.log('faqOld block not found directly, checking partial...');
}

fs.writeFileSync(filePath, code, 'utf8');
console.log('Done!');
