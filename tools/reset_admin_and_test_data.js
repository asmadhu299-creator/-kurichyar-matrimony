/**
 * Cleans all Firestore test/lead/abandoned registration data while keeping
 * Admin accounts, app settings, master Tharavadu data, and Family Tree intact.
 *
 * Usage:
 *   node tools/reset_admin_and_test_data.js --dry-run
 *   node tools/reset_admin_and_test_data.js --confirm
 */
const fs = require('fs');
const path = require('path');
const {
  TEST_COLLECTIONS,
  PRESERVED_COLLECTIONS,
  isPreservedAdminDoc,
} = require('./reset_collections_config');

function loadAdmin() {
  try {
    return require('firebase-admin');
  } catch (_) {
    try {
      return require(path.join(__dirname, '..', 'functions', 'node_modules', 'firebase-admin'));
    } catch (err) {
      console.error('firebase-admin not found. Run: npm install firebase-admin');
      process.exit(1);
    }
  }
}

async function processCollection(db, col, dryRun) {
  let deleted = 0;
  let preserved = 0;
  let lastDoc = null;
  while (true) {
    let q = db.collection(col).limit(200);
    if (lastDoc) q = q.startAfter(lastDoc);
    const snap = await q.get();
    if (snap.empty) break;
    lastDoc = snap.docs[snap.docs.length - 1];
    const batch = db.batch();
    let ops = 0;
    for (const doc of snap.docs) {
      if (isPreservedAdminDoc(col, doc.id, doc.data())) {
        preserved++;
        continue;
      }
      if (!dryRun) batch.delete(doc.reference);
      ops++;
    }
    if (!dryRun && ops > 0) await batch.commit();
    deleted += ops;
    if (snap.size < 200) break;
  }
  return { deleted, preserved };
}

async function main() {
  const dryRun = process.argv.includes('--dry-run');
  const confirmed = process.argv.includes('--confirm');
  if (!dryRun && !confirmed) {
    console.error('Pass --dry-run to inspect or --confirm to delete test/lead docs.');
    process.exit(1);
  }
  const keyPath = process.env.GOOGLE_APPLICATION_CREDENTIALS ||
    path.join(__dirname, '..', 'assets', 'service-account.json');
  if (!fs.existsSync(keyPath)) {
    console.error(`Service account key not found at: ${keyPath}`);
    process.exit(1);
  }
  const admin = loadAdmin();
  if (!admin.apps.length) {
    admin.initializeApp({ credential: admin.credential.cert(require(keyPath)) });
  }
  const db = admin.firestore();
  let totalDeleted = 0;
  for (const col of TEST_COLLECTIONS) {
    if (PRESERVED_COLLECTIONS.has(col)) continue;
    const { deleted, preserved } = await processCollection(db, col, dryRun);
    if (deleted > 0 || preserved > 0) {
      const action = dryRun ? 'Would delete' : 'Deleted';
      console.log(`${col}: ${action} ${deleted}, preserved ${preserved} admin doc(s)`);
    }
    totalDeleted += deleted;
  }
  console.log(`${dryRun ? '[DRY RUN] ' : ''}Done. Total target docs: ${totalDeleted}`);
}

main().catch((err) => {
  console.error('Firestore reset failed:', err.message || err);
  process.exit(1);
});
