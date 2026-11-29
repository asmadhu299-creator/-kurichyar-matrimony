/**
 * Removes Unknown Member, nameless, photoless, and draft orphan documents
 * from Firestore while keeping Admin accounts and complete valid profiles intact.
 *
 * Usage:
 *   node tools/cleanup_unknown_members.js --dry-run
 *   node tools/cleanup_unknown_members.js --confirm
 */
const fs = require('fs');
const path = require('path');

const DRAFT_COLS = ['draft_registrations', 'incomplete_registrations', 'registration_leads', 'admin_leads'];
const PROFILE_COLS = [
  'kurichiyar_profiles', 'users', 'profiles', 'users_core',
  'admin_verifications', 'pending_approvals', 'verifications',
  'registrations', 'admin_approval_requests',
];
const PLACEHOLDERS = new Set([
  '', 'null', 'n/a', 'unknown', 'unknown member', 'anonymous', 'unnamed',
  'അംഗം', 'അജ്ഞാത ഉപയോക്താവ്', 'mridula', 'google user', 'new member', 'test', 'user',
]);

function hasPhoto(d) {
  const keys = ['photo_url', 'photoUrl', 'profile_photo_url', 'profilePhotoUrl', 'profile_photo', 'imageUrl', 'profileImage', 'avatar'];
  if (keys.some((k) => typeof d[k] === 'string' && d[k].trim().length > 5)) return true;
  return ['photo_urls', 'photoUrls'].some((k) => Array.isArray(d[k]) && d[k].length > 0);
}

function isOrphan(id, d) {
  const role = String(d.role || '').toLowerCase().trim();
  if (d.is_admin === true || d.isAdmin === true || role === 'admin' || role === 'super_admin') return false;
  if (d.is_draft === true) return true;
  if (/^(u_|lead_|draft_|anon_|anonymous_)/i.test(id)) return true;
  const name = String(d.fullName || d.full_name || d.name || d.displayName || '').trim().toLowerCase();
  if (PLACEHOLDERS.has(name) || name.length < 2) return true;
  const approved = d.is_approved === true || d.isApproved === true || String(d.approval_status || d.status || '').toUpperCase() === 'APPROVED';
  return !approved && !hasPhoto(d);
}

async function sweepCol(db, col, deleteAll, dryRun) {
  let count = 0;
  const snap = await db.collection(col).limit(400).get();
  const batch = db.batch();
  for (const doc of snap.docs) {
    if (deleteAll || isOrphan(doc.id, doc.data() || {})) {
      if (!dryRun) batch.delete(doc.reference);
      count++;
    }
  }
  if (!dryRun && count > 0) await batch.commit();
  return count;
}

async function main() {
  const dryRun = process.argv.includes('--dry-run');
  if (!dryRun && !process.argv.includes('--confirm')) {
    console.error('Pass --dry-run to preview or --confirm to delete orphan records.');
    process.exit(1);
  }
  const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS || path.join(__dirname, '..', 'assets', 'service-account.json');
  if (!fs.existsSync(keyPath)) {
    console.error(`Service account key not found at: ${keyPath}`);
    process.exit(1);
  }
  const admin = require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
  if (!admin.apps.length) admin.initializeApp({ credential: admin.credential.cert(require(keyPath)) });
  const db = admin.firestore();

  let total = 0;
  for (const col of DRAFT_COLS) total += await sweepCol(db, col, true, dryRun);
  for (const col of PROFILE_COLS) total += await sweepCol(db, col, false, dryRun);
  console.log(`${dryRun ? '[DRY RUN] ' : ''}Unknown/incomplete orphans cleaned: ${total}`);
}

main().catch((e) => { console.error(e.message || e); process.exit(1); });
