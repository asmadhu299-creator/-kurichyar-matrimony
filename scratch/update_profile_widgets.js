const fs = require('fs');

// 1. Update ProfileFamilyWidget
const pfwPath = 'lib/features/profile_detail/widgets/profile_family_widget.dart';
let pfw = fs.readFileSync(pfwPath, 'utf8');

const pfwTarget = `                          showMoietyBadge: true,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],`;

const pfwReplacement = `                          showMoietyBadge: true,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            color: Colors.redAccent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 1. Conditional Rendering for Spouse & Children
                  // Only show spouse and children sections if valid data exists
                  if (profile.spouseName != null && profile.spouseName!.trim().isNotEmpty) ...[
                    const Divider(height: 16),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        backgroundColor: const Color(0xFFE8F5E9),
                        child: Icon(
                          profile.gender == Gender.male ? Icons.woman : Icons.man,
                          color: const Color(0xFF2E7D32),
                        ),
                      ),
                      title: Text(
                        profile.gender == Gender.male ? 'ഭാര്യ (Spouse)' : 'ഭർത്താവ് (Spouse)',
                        style: const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      subtitle: Text(
                        profile.spouseName!,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    if (profile.hasChildren && profile.childrenCount > 0) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF1F8E9),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF81C784), width: 0.8),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.child_care, size: 18, color: Color(0xFF2E7D32)),
                            const SizedBox(width: 8),
                            Text(
                              'മക്കൾ (Children): \${profile.childrenCount} പേർ',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1B5E20),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ] else ...[
                    // Hide completely if no spouse exists (പങ്കാളി നിലവിലില്ലെങ്കിൽ ഒഴിവാക്കുക)
                    const SizedBox.shrink(),
                  ],
                ],
              ],`;

pfw = pfw.replace(pfwTarget, pfwReplacement);
fs.writeFileSync(pfwPath, pfw, 'utf8');
console.log('Updated profile_family_widget.dart');

// 2. Update ProfileDetailsSectionsWidget
const pdswPath = 'lib/widgets/profile/profile_details_sections_widget.dart';
let pdsw = fs.readFileSync(pdswPath, 'utf8');

const pdswTarget = `                if (me.houseName != null && me.houseName!.isNotEmpty)`;
const pdswReplacement = `                // 1. Conditional Rendering for Spouse & Children
                // Only show spouse and children sections if valid data exists
                if (me.spouseName != null && me.spouseName!.trim().isNotEmpty) ...[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: Color(0xFFE8F5E9),
                      child: Icon(Icons.people_outline, color: Color(0xFF2E7D32)),
                    ),
                    title: const Text(
                      'Spouse Name (പങ്കാളി)',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    subtitle: Text(
                      me.spouseName!,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ] else ...[
                  // Hide completely if no spouse exists (പങ്കാളി നിലവിലില്ലെങ്കിൽ ഒഴിവാക്കുക)
                  const SizedBox.shrink(),
                ],
                if (me.houseName != null && me.houseName!.isNotEmpty)`;

pdsw = pdsw.replace(pdswTarget, pdswReplacement);
fs.writeFileSync(pdswPath, pdsw, 'utf8');
console.log('Updated profile_details_sections_widget.dart');

