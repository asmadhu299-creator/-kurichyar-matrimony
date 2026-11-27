const fs = require('fs');

const filesToCheck = [
  'lib/features/auth_splash/widgets/guest_public_hub_tab.dart',
  'lib/features/public/public_hub_screen.dart',
  'lib/features/tharavadu_status/ui/screens/guest_status_page.dart',
  'lib/features/dashboard/home_tab.dart',
  'lib/features/settings/guest_settings_screen.dart',
  'lib/core/services/tharavadu_election_service.dart',
  'lib/core/services/community_service.dart',
  'lib/core/services/tharavadu_stories_service.dart',
  'lib/core/utils/photo_helper.dart',
  'lib/core/widgets/sponsored_banner_card.dart',
  'lib/widgets/tharavadu/widgets/tharavadu_election_card.dart',
  'lib/widgets/tharavadu/widgets/tharavad_post_card_list.dart',
  'lib/core/models/profile/user_account_status.dart',
  'lib/core/models/profile/user_profile_compatibility.dart',
  'lib/core/security/ssl_pinning_service.dart',
  'lib/core/utils/email_helper.dart',
  'lib/features/agent_dashboard/agent_qr_scanner_screen.dart',
  'lib/features/family_tree/services/family_link_service.dart',
  'lib/features/family_tree/services/family_registration_submit_service.dart',
  'lib/features/family_tree/widgets/registration/family_registration_dialogs.dart'
];

for (const file of filesToCheck) {
  if (!fs.existsSync(file)) continue;
  const content = fs.readFileSync(file, 'utf8');
  const lines = content.split('\n');
  console.log(`\n=== ${file} ===`);
  lines.forEach((line, idx) => {
    if (/sample|dummy|unsplash|seedElection|test_user|mock/i.test(line)) {
      console.log(`${idx + 1}: ${line.trim()}`);
    }
  });
}

