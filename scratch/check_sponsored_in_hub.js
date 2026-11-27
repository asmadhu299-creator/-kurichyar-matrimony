const fs = require('fs');
const content = fs.readFileSync('lib/features/auth_splash/widgets/guest_public_hub_tab.dart', 'utf8');
const lines = content.split('\n');
lines.forEach((line, idx) => {
  if (line.includes('SponsoredBannerCard')) {
    console.log(`${idx + 1}: ${line.trim()}`);
  }
});

