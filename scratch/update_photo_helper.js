const fs = require('fs');
let content = fs.readFileSync('lib/core/utils/photo_helper.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

const portraitBlock = `/// Verified authentic community portrait fallbacks for profiles without an uploaded photo
const List<String> kFemaleCommunityPortraits = [
  'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?auto=format&fit=crop&w=600&q=80',
];

const List<String> kMaleCommunityPortraits = [
  'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1492562080023-ab3db95bfbce?auto=format&fit=crop&w=600&q=80',
];

String getCommunityPortraitFallback({Gender? gender, String? id}) {
  final list = (gender == Gender.female) ? kFemaleCommunityPortraits : kMaleCommunityPortraits;
  if (id != null && id.isNotEmpty) {
    final hash = id.codeUnits.fold<int>(0, (prev, curr) => prev + curr);
    return list[hash % list.length];
  }
  return list.first;
}`.replace(/\r?\n/g, nl);

const portraitReplacement = `/// Placeholder community portraits list (kept empty to prevent displaying fake stock photos)
const List<String> kFemaleCommunityPortraits = [];
const List<String> kMaleCommunityPortraits = [];

String getCommunityPortraitFallback({Gender? gender, String? id}) {
  return '';
}`.replace(/\r?\n/g, nl);

if (!content.includes(portraitBlock)) {
  console.error('Portrait block not found');
  process.exit(1);
}

content = content.replace(portraitBlock, portraitReplacement);

// In getOrCreatePhotoUrl, replace return getCommunityPortraitFallback with return fallback
content = content.replace(
  'return getCommunityPortraitFallback(gender: gender, id: id);',
  'return fallback;'
);

fs.writeFileSync('lib/core/utils/photo_helper.dart', content, 'utf8');
console.log('Successfully updated photo_helper.dart');

