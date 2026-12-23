const fs = require("fs");
const path = require("path");
const admin = require("firebase-admin");

if (!admin.apps.length) admin.initializeApp();

async function main() {
  const seedPath = path.join(__dirname, "..", "ai_knowledge_base_seed.json");
  const entries = JSON.parse(fs.readFileSync(seedPath, "utf8"));
  const db = admin.firestore();
  const batch = db.batch();
  for (const entry of entries) {
    const { id, title, category, content } = entry;
    if (!id || !title || !category || !content) throw new Error("Invalid AI knowledge entry");
    batch.set(db.collection("ai_knowledge_base").doc(id), {
      title,
      category,
      content,
      is_active: true,
      updated_at: admin.firestore.FieldValue.serverTimestamp(),
    }, { merge: true });
  }
  await batch.commit();
  console.log(`Seeded ${entries.length} active AI knowledge documents.`);
}

main().catch((error) => {
  console.error(error);
  process.exitCode = 1;
});
