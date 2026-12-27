const crypto = require("node:crypto");

// Copy only fields needed for public browsing. Never copy identifiers, contact
// details, addresses, identity documents, payment data or arbitrary objects.
const TEXT_FIELDS = [
  "name", "full_name", "fullName", "gender", "marital_status", "maritalStatus",
  "tharavadu", "primary_tharavadu", "tharavadu_name", "mother_tharavadu",
  "father_tharavadu", "mother_clan", "father_clan", "height", "weight",
  "education", "education_level", "occupation", "job", "career", "district",
  "taluk", "native_place", "sub_tharavad",
  "sub_tharavadu", "mother_sub_tharavad", "father_sub_tharavad",
];
const NUMBER_FIELDS = ["age", "exact_age", "height_cm", "mother_clan_id", "father_clan_id", "tharavadu_id"];

function publicProfile(data, publicId) {
  const approved = data && (data.is_approved === true || data.isApproved === true ||
    (!("is_approved" in data) && !("isApproved" in data) &&
     String(data.approval_status || "").toLowerCase() === "approved"));
  const name = data?.name || data?.full_name || data?.fullName;
  if (!approved ||
      ["is_deleted", "is_blocked", "is_banned", "is_hidden", "is_profile_hidden",
        "is_stealth_active", "is_admin"].some((key) => data[key] === true) ||
      ["admin", "super_admin"].includes(data.role) ||
      [data.status, data.account_status, data.approval_status, data.registration_status].some(
        (value) => ["deleted", "blocked", "banned", "rejected", "suspended"].includes(String(value || "").toLowerCase())) ||
      typeof name !== "string" || !name.trim() || Number(data.age) < 18 ||
      !Number.isFinite(Number(data.age))) return null;
  const result = { id: publicId, uid: publicId, user_id: publicId, is_approved: true,
    approval_status: "approved", status: "approved", role: "member", name };
  for (const key of TEXT_FIELDS) {
    if (typeof data[key] === "string" && data[key].length <= 250) result[key] = data[key];
  }
  for (const key of NUMBER_FIELDS) {
    if (typeof data[key] === "number" && Number.isFinite(data[key])) result[key] = data[key];
  }
  // Do not expose photos when a profile has opted out or moderation is pending.
  const photo = data.photo_url || data.profile_photo_url || data.photoUrl;
  const review = String(data.photo_review_status || data.photo_moderation_status || "").toLowerCase();
  if (data.hide_photo !== true && data.is_photo_hidden !== true &&
      (!review || ["approved", "verified"].includes(review)) &&
      typeof photo === "string" && /^https:\/\//i.test(photo) && !photo.includes("@")) {
    result.photo_url = photo;
    result.profile_photo_url = photo;
  }
  return result;
}

async function syncPublicProfile(db, sourceId) {
  const linkId = crypto.createHash("sha256").update(sourceId).digest("hex");
  const source = db.collection("kurichiyar_profiles").doc(sourceId);
  const link = db.collection("public_profile_links").doc(linkId);
  // Prefer the Firebase Auth UID so existing member interactions retain their
  // account identifier. Never publish an email or phone as a document ID.
  let newId = db.collection("public_profiles").doc().id;
  try {
    const auth = require("firebase-admin").auth();
    const account = sourceId.includes("@")
      ? await auth.getUserByEmail(sourceId) : await auth.getUser(sourceId);
    if (account.uid && !account.uid.includes("@") && !account.uid.includes("/") &&
        !/^\+?\d{8,15}$/.test(account.uid)) newId = account.uid;
  } catch (_) {
    // Legacy records without an Auth account receive a stable random ID.
  }
  await db.runTransaction(async (tx) => {
    const [sourceSnap, linkSnap] = await Promise.all([tx.get(source), tx.get(link)]);
    const publicId = linkSnap.exists ? linkSnap.data().public_id : newId;
    const projection = publicProfile(sourceSnap.data(), publicId);
    const dest = db.collection("public_profiles").doc(publicId);
    if (!linkSnap.exists) tx.set(link, { public_id: publicId, source_id: sourceId });
    if (projection) tx.set(dest, projection);
    else tx.delete(dest);
  });
}

async function resolveSourceId(db, id) {
  if (typeof id !== "string" || !id || id.length > 320 || id.includes("/")) return null;
  const links = await db.collection("public_profile_links").where("public_id", "==", id).limit(1).get();
  return links.empty ? id : links.docs[0].data().source_id;
}

module.exports = { publicProfile, syncPublicProfile, resolveSourceId };
