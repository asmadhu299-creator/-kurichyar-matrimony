const fs = require('fs');
const path = require('path');

const files = [
  'lib/features/family_tree/services/user_family_tree_service.dart',
  'lib/features/family_tree/mixins/user_family_tree_state_mixin.dart',
  'lib/features/family_tree/widgets/registration/family_spouse_details_fields.dart',
  'lib/features/family_tree/widgets/registration/family_children_list_section.dart',
  'lib/features/family_tree/widgets/registration/spouse_name_field.dart',
  'lib/features/family_tree/widgets/registration/spouse_tharavadu_dropdown.dart',
  'lib/features/family_tree/widgets/registration/husband_search_check_button.dart',
  'lib/features/family_tree/widgets/registration/spouse_phone_field.dart',
  'lib/features/family_tree/widgets/registration/husband_match_dialog.dart',
  'lib/features/family_tree/widgets/registration/husband_match_header.dart',
  'lib/features/family_tree/widgets/registration/husband_match_phone_form.dart',
  'lib/features/family_tree/widgets/registration/husband_match_actions.dart',
  'lib/features/family_tree/mixins/family_registration_section_builders.dart',
  'lib/features/family_tree/family_registration_screen.dart',
  'lib/features/family_tree/user_family_tree_registration_screen.dart',
  'lib/features/registration/widgets/registration_type_selection_body.dart',
  'lib/features/registration/widgets/registration_type_selection_sheet.dart',
  'lib/features/registration/widgets/registration_mandatory_alert.dart',
  'lib/features/registration/widgets/registration_option_card.dart',
  'lib/features/registration/widgets/registration_type_header.dart',
  'lib/features/family_tree/services/family_tharavadu_matcher.dart',
  'lib/features/family_tree/services/family_date_time_parser.dart',
  'lib/features/family_tree/services/family_husband_link_coordinator.dart',
  'lib/features/family_tree/services/family_registration_submit_service.dart',
  'lib/features/family_tree/services/family_matrimony_prefill_service.dart',
  'lib/features/family_tree/mixins/family_registration_state_mixin.dart',
  'lib/features/family_tree/mixins/family_registration_lineage_mixin.dart',
  'lib/features/family_tree/mixins/family_registration_children_mixin.dart',
  'lib/features/family_tree/widgets/registration/family_marriage_children_section.dart'
];

for (const f of files) {
  if (!fs.existsSync(f)) continue;
  const content = fs.readFileSync(f, 'utf8');
  const lines = content.split('\n');
  const imports = [];
  lines.forEach((l, idx) => {
    const match = l.match(/^\s*import\s+['"]([^'"]+)['"]/);
    if (match) imports.push({ line: l, path: match[1], idx: idx + 1 });
  });

  const code = lines.filter(l => !l.trim().startsWith('import ')).join('\n');

  for (const imp of imports) {
    let target = imp.path;
    if (target.startsWith('package:kurichiyar_matrimony/')) {
      target = 'lib/' + target.replace('package:kurichiyar_matrimony/', '');
    } else if (target.startsWith('package:') || target.startsWith('dart:')) {
      continue;
    } else {
      target = path.join(path.dirname(f), target);
    }

    if (fs.existsSync(target)) {
      const targetContent = fs.readFileSync(target, 'utf8');
      const classMatches = [...targetContent.matchAll(/(?:class|enum|mixin|typedef|extension)\s+([A-Za-z0-9_]+)/g)].map(m => m[1]);
      const funcMatches = [...targetContent.matchAll(/(?:Clan\??|String\??|int\??|bool\??|void)\s+([A-Za-z0-9_]+)\s*\(/g)].map(m => m[1]);
      const allDecls = [...classMatches, ...funcMatches];
      
      const found = allDecls.some(c => new RegExp('\\b' + c + '\\b').test(code));
      if (!found && allDecls.length > 0) {
        console.log(`${f}:${imp.idx} UNUSED: ${imp.path} -> declarations: ${allDecls.join(', ')}`);
      }
    }
  }
}
