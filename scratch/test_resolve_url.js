function cleanQuotes(s) {
  let res = s.trim();
  while (res.startsWith('"') || res.startsWith("'")) res = res.substring(1).trim();
  while (res.endsWith('"') || res.endsWith("'")) res = res.substring(0, res.length - 1).trim();
  return res;
}

function resolveGsUrl(url) {
  let trimmed = cleanQuotes(url);
  if (!trimmed) return '';
  if (trimmed.startsWith('//')) return 'https:' + trimmed;

  // Upgrade http to https (except local dev)
  if (trimmed.toLowerCase().startsWith('http://') &&
      !trimmed.toLowerCase().startsWith('http://localhost') &&
      !trimmed.toLowerCase().startsWith('http://127.0.0.1') &&
      !trimmed.toLowerCase().startsWith('http://10.0.2.2')) {
    trimmed = 'https://' + trimmed.substring(7);
  }

  // Fix previously double-encoded Firebase paths (%252F -> %2F)
  if (trimmed.includes('%252F') || trimmed.includes('%252f')) {
    trimmed = trimmed.replace(/%252[Ff]/g, '%2F');
  }
  // Strip erroneously encoded query params
  if (trimmed.includes('%3Falt%3Dmedia') || trimmed.includes('%3falt%3dmedia')) {
    trimmed = trimmed.replace(/%3[Ff]alt%3[Dd]media/g, '');
  }

  // Ensure firebasestorage URLs have alt=media
  if (trimmed.includes('firebasestorage.googleapis.com/v0/b/')) {
    if (!trimmed.includes('alt=media')) {
      const sep = trimmed.includes('?') ? '&' : '?';
      trimmed = `${trimmed}${sep}alt=media`;
    }
    return trimmed;
  }

  // Handle Firebase Storage gs:// URIs
  if (trimmed.toLowerCase().startsWith('gs://')) {
    const withoutPrefix = trimmed.substring(5);
    const slashIdx = withoutPrefix.indexOf('/');
    if (slashIdx === -1) return trimmed;
    const bucket = withoutPrefix.substring(0, slashIdx);
    let fullPath = withoutPrefix.substring(slashIdx + 1);
    let queryParams = '';
    const qIdx = fullPath.indexOf('?');
    if (qIdx !== -1) {
      queryParams = fullPath.substring(qIdx + 1);
      fullPath = fullPath.substring(0, qIdx);
    }
    try { fullPath = decodeURIComponent(fullPath); } catch (_) {}
    const encodedPath = encodeURIComponent(fullPath);
    let query = queryParams ? (queryParams.includes('alt=media') ? queryParams : queryParams + '&alt=media') : 'alt=media';
    return `https://firebasestorage.googleapis.com/v0/b/${bucket}/o/${encodedPath}?${query}`;
  }

  // Check if it is a relative storage path
  let cleanRelative = trimmed;
  while (cleanRelative.startsWith('/')) {
    cleanRelative = cleanRelative.substring(1).trim();
  }
  const lowerRel = cleanRelative.toLowerCase();

  const folderPrefixes = [
    'profiles/',
    'profile_photos/',
    'feed_photos/',
    'tharavadu_photos/',
    'user_identity_documents/',
    'users/',
    'members/',
    'uploads/',
    'photos/',
    'images/',
    'avatar/',
    'avatars/',
    'user_photos/',
    'status_photos/',
    'stories/',
    'documents/',
    'identity_docs/',
    'community/',
    'posts/',
  ];

  const hasFolderPrefix = folderPrefixes.some(p => lowerRel.startsWith(p));
  const hasImageExtension = /\.(jpe?g|png|webp|gif|bmp|heic)(\?.*)?$/i.test(cleanRelative);

  if (!trimmed.startsWith('https://') &&
      !trimmed.startsWith('data:') &&
      !trimmed.startsWith('blob:') &&
      !trimmed.startsWith('assets/') &&
      (hasFolderPrefix || hasImageExtension)) {
    const bucket = 'kurichya-matrimony.firebasestorage.app';
    let path = cleanRelative;
    let queryParams = '';
    const qIdx = path.indexOf('?');
    if (qIdx !== -1) {
      queryParams = path.substring(qIdx + 1);
      path = path.substring(0, qIdx);
    }
    try { path = decodeURIComponent(path); } catch (_) {}
    const encodedPath = encodeURIComponent(path);
    let query = queryParams ? (queryParams.includes('alt=media') ? queryParams : queryParams + '&alt=media') : 'alt=media';
    return `https://firebasestorage.googleapis.com/v0/b/${bucket}/o/${encodedPath}?${query}`;
  }

  return trimmed;
}

// Tests
console.log('1. Relative path:', resolveGsUrl('profiles/user1.jpg'));
console.log('2. Double-encoded:', resolveGsUrl('https://firebasestorage.googleapis.com/v0/b/b/o/profiles%252Fuser1.jpg?alt=media'));
console.log('3. Relative with query:', resolveGsUrl('profile_photos/user1.jpg?alt=media&token=123'));
console.log('4. Firebase URL missing alt=media:', resolveGsUrl('https://firebasestorage.googleapis.com/v0/b/b/o/profiles%2Fuser1.jpg'));
console.log('5. gs:// URI:', resolveGsUrl('gs://my-bucket/profiles/sub/user.jpg'));
console.log('6. http upgrade:', resolveGsUrl('http://images.unsplash.com/photo-123'));

