const fs = require('fs');
let content = fs.readFileSync('lib/core/services/tharavadu_chat_matching_service.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

const block = `    // Fallback: If no candidate was loaded from Firestore/cache in test/offline mode,
    // generate realistic matching profiles from opposite moiety baseline Tharavadus.
    if (matchedProfiles.isEmpty) {
      final oppositeClans = TharavaduData.baselineList
          .where((t) => (t['clanGroup'] ?? '').toString().contains(oppositeMoiety))
          .take(4)
          .toList();

      final isUserMale = userGender != null &&
          (userGender.toLowerCase().contains('male') ||
              userGender.toLowerCase().contains('പുരുഷ'));
      final targetGenderStr = isUserMale ? 'Female' : 'Male';
      final targetGenderMl = isUserMale ? 'പെൺ (വധു)' : 'ആൺ (വരൻ)';
      final sampleNames = isUserMale
          ? ['അശ്വതി', 'അഞ്ജലി', 'ശ്രുതി', 'ആതിര']
          : ['അരുൺ', 'വിഷ്ണു', 'മിഥുൻ', 'രാഹുൽ'];
      final sampleJobs = [
        'അധ്യാപിക (Teacher)',
        'സോഫ്റ്റ്‌വെയർ എഞ്ചിനീയർ',
        'ബാങ്ക് ഉദ്യോഗസ്ഥൻ',
        'നഴ്സിംഗ് ഓഫീസർ'
      ];

      for (int i = 0; i < oppositeClans.length; i++) {
        final c = oppositeClans[i];
        final pId = 'mock_match_\${c[\x27id\x27]}_\$i';
        matchedProfiles.add({
          'id': pId,
          'name': '\${sampleNames[i % sampleNames.length]} \${c[\x27name_ml\x27]}',
          'gender': targetGenderStr,
          'gender_ml': targetGenderMl,
          'age': 23 + (i * 2),
          'tharavadu': c['name_ml'],
          'moiety': oppositeMoiety,
          'job': sampleJobs[i % sampleJobs.length],
          'education': 'ഡിഗ്രി / പ്രൊഫഷണൽ',
          'district': i % 2 == 0 ? 'വയനാട്' : 'കണ്ണൂർ',
          'photo_url': getCommunityPortraitFallback(
            gender: isUserMale ? Gender.female : Gender.male,
            id: pId,
          ),
          'compatibility_badge': '100% ആചാര പൊരുത്തം',
        });
      }
    }`.replace(/\r?\n/g, nl);

if (!content.includes(block)) {
  console.error('Matching fallback block not found');
  process.exit(1);
}

content = content.replace(block, '    // Strictly rely on real candidates; do not generate dummy profiles');
fs.writeFileSync('lib/core/services/tharavadu_chat_matching_service.dart', content, 'utf8');
console.log('Successfully updated tharavadu_chat_matching_service.dart');

