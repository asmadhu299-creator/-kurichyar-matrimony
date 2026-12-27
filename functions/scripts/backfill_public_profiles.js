// Run with Application Default Credentials and an explicit project ID.
const admin = require("firebase-admin");
const { syncPublicProfile } = require("../public_profiles");
const projectId = process.env.GCLOUD_PROJECT;
if (!projectId || !process.argv.includes("--apply")) {
  console.error("Set GCLOUD_PROJECT and pass --apply to backfill public profiles.");
  process.exit(1);
}
admin.initializeApp({ projectId });
const db = admin.firestore();
(async () => {
  let last;
  let count = 0;
  for (;;) {
    let query = db.collection("kurichiyar_profiles").orderBy(admin.firestore.FieldPath.documentId()).limit(200);
    if (last) query = query.startAfter(last);
    const page = await query.get();
    if (page.empty) break;
    for (const doc of page.docs) {
      await syncPublicProfile(db, doc.id);
      count++;
    }
    last = page.docs[page.docs.length - 1];
  }
  console.log(`Synchronized ${count} profiles.`);
})().catch((error) => { console.error(error); process.exitCode = 1; });
