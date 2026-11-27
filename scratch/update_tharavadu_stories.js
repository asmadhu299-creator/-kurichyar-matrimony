const fs = require('fs');
let content = fs.readFileSync('lib/core/services/tharavadu_stories_service.dart', 'utf8');

const isCRLF = content.includes('\r\n');
const nl = isCRLF ? '\r\n' : '\n';

// Replace fallback block
const fallbackBlock = `    // If remote DB returned empty or offline, provide curated vibrant demo stories
    if (fetchedItems.isEmpty) {
      fetchedItems.addAll(_getSampleActiveStories());
    }`.replace(/\r?\n/g, nl);

if (!content.includes(fallbackBlock)) {
  console.error('Fallback block not found');
  process.exit(1);
}

content = content.replace(fallbackBlock, '    // Strictly rely on real stories; no demo fallbacks');

// Find _getSampleActiveStories() start and cut until end of class
const fnStart = content.indexOf('  List<TharavaduStoryItem> _getSampleActiveStories()');
if (fnStart === -1) {
  console.error('Fn start not found');
  process.exit(1);
}

// Find doc comment before it if any
const docComment = content.lastIndexOf('  /// Curated active stories', fnStart);
const cutFrom = docComment !== -1 ? docComment : fnStart;

// The file ends with `}` of class
const lastBrace = content.lastIndexOf('}');
content = content.substring(0, cutFrom) + '}' + (isCRLF ? '\r\n' : '\n');

fs.writeFileSync('lib/core/services/tharavadu_stories_service.dart', content, 'utf8');
console.log('Successfully updated tharavadu_stories_service.dart');

