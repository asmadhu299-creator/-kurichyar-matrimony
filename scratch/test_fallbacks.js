// Simulate photo_helper tests
const kFemaleCommunityPortraits = [
  'https://images.unsplash.com/photo-1544005313-94ddf0286df2?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1517841905240-472988babdf9?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1524504388940-b1c1722653e1?auto=format&fit=crop&w=600&q=80',
];

const kMaleCommunityPortraits = [
  'https://images.unsplash.com/photo-1506794778202-cad84cf45f1d?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1507003211169-0a1dd7228f2d?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1500648767791-00dcc994a43e?auto=format&fit=crop&w=600&q=80',
  'https://images.unsplash.com/photo-1492562080023-ab3db95bfbce?auto=format&fit=crop&w=600&q=80',
];

function getCommunityPortraitFallback(gender, id) {
  const list = (gender === 'female') ? kFemaleCommunityPortraits : kMaleCommunityPortraits;
  if (id && id.length > 0) {
    let hash = 0;
    for (let i = 0; i < id.length; i++) hash += id.charCodeAt(i);
    return list[hash % list.length];
  }
  return list[0];
}

console.log('Female fallback for f1:', getCommunityPortraitFallback('female', 'f1'));
console.log('Male fallback for m1:', getCommunityPortraitFallback('male', 'm1'));
console.log('Fallbacks are non-empty and start with https:',
  getCommunityPortraitFallback('female', 'f1').startsWith('https://') &&
  getCommunityPortraitFallback('male', 'm1').startsWith('https://')
);

