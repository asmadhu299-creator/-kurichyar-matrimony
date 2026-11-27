const fs = require('fs');
let content = fs.readFileSync('lib/core/services/community_service.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

content = content.replace(/_loadFallbackAnnouncements\(\);/g, '// No fallback');
content = content.replace(/_loadFallbackHistory\(\);/g, '// No fallback');

// Remove the two functions
const removeFn1 = `  void _loadFallbackAnnouncements() {
    MockData().updateAnnouncements([
      Announcement(
        id: 'm1',
        message:
            'Welcome to the Kurichiyar Matrimony App! Explore our new features.',
        imageUrl:
            'https://images.unsplash.com/photo-1546410531-bb4caa6b424d?w=800',
        targetType: 'all',
        createdAt: DateTime.now(),
      ),
    ]);
  }`.replace(/\r?\n/g, nl);

const removeFn2 = `  void _loadFallbackHistory() {
    MockData().updateHistory([
      CommunityHistory(
        id: 'h1',
        title: 'The Great Kurichiyar Uprising',
        content:
            'The Kurichiyars are a scheduled tribe of Kerala, known for their participation in the Pazhassi Raja revolts against the British...',
        imageUrl:
            'https://images.unsplash.com/photo-1517436073-3b1b1b1b1b1b?w=800',
        date: DateTime(1812, 1, 1),
      ),
    ]);
  }`.replace(/\r?\n/g, nl);

content = content.replace(removeFn1, '');
content = content.replace(removeFn2, '');

fs.writeFileSync('lib/core/services/community_service.dart', content, 'utf8');
console.log('Successfully updated community_service.dart');

