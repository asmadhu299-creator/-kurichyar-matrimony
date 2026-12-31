const ADMIN_EMAIL = "kurichar8@gmail.com";
const VERIFIED_ADMIN_EMAILS = [
  "kurichar8@gmail.com",
  "matimonykuchiyar@gmail.com",
];
const ADMIN_PENDING_TOPIC = "admin_pending_reviews";
const ADMIN_ANDROID_CHANNEL_ID = "admin_high_priority_alerts";

const PENDING_PHOTO_STATUSES = new Set([
  "pending_review",
  "pending",
  "under_review",
]);

const PENDING_PROFILE_STATUSES = new Set([
  "pending",
  "pending_review",
  "pending approval",
  "submitted",
  "under_review",
]);

function norm(val) {
  return String(val ?? "").trim().toLowerCase();
}

function hasPhotoUrl(data) {
  if (!data || typeof data !== "object") return false;
  for (const key of ["photo_url", "photoUrl", "profile_photo_url", "profilePhotoUrl"]) {
    const v = String(data[key] ?? "").trim();
    if (v.startsWith("http://") || v.startsWith("https://")) return true;
  }
  for (const key of ["photo_urls", "photoUrls"]) {
    if (Array.isArray(data[key]) && data[key].some((u) => String(u ?? "").trim().startsWith("http"))) {
      return true;
    }
  }
  return false;
}

function isPhotoPendingReview(data) {
  if (!data || typeof data !== "object" || data.is_deleted === true) return false;
  if (!hasPhotoUrl(data)) return false;
  return [
    data.photo_review_status,
    data.photo_moderation_status,
    data.photo_status,
    data.photoReviewStatus,
  ].some((s) => PENDING_PHOTO_STATUSES.has(norm(s)));
}

function isProfilePendingReview(data) {
  if (!data || typeof data !== "object") return false;
  if (data.is_deleted === true || data.is_approved === true || data.isApproved === true) {
    return false;
  }
  const hasPendingStatus = [
    data.status,
    data.approval_status,
    data.approvalStatus,
    data.verification_status,
  ].some((s) => PENDING_PROFILE_STATUSES.has(norm(s)));
  if (!hasPendingStatus) return false;
  return data.is_submitted === true || hasPhotoUrl(data);
}

/**
 * Returns true ONLY when a profile or Step 8 photo newly enters Pending Review / pending.
 * Prevents duplicate alerts on unrelated document updates.
 */
function shouldNotifyAdminPendingReview(beforeData, afterData) {
  if (!afterData || typeof afterData !== "object" || afterData.is_deleted === true) {
    return false;
  }

  const afterPhotoPending = isPhotoPendingReview(afterData);
  const beforePhotoPending = isPhotoPendingReview(beforeData);
  const afterPhotoUrl = String(
    afterData.photo_url || afterData.photoUrl || afterData.profile_photo_url || ""
  ).trim();
  const beforePhotoUrl = String(
    beforeData?.photo_url || beforeData?.photoUrl || beforeData?.profile_photo_url || ""
  ).trim();

  const photoEnteredPending =
    afterPhotoPending &&
    (!beforeData ||
      !beforePhotoPending ||
      (afterPhotoUrl && afterPhotoUrl !== beforePhotoUrl));
  const photoUploadTimestampChanged = afterPhotoPending && !!beforeData &&
    String(afterData.photo_uploaded_at ?? '') !==
      String(beforeData.photo_uploaded_at ?? '') &&
    afterData.photo_uploaded_at != null;

  const afterProfilePending = isProfilePendingReview(afterData);
  const beforeProfilePending = isProfilePendingReview(beforeData);
  const profileEnteredPending =
    afterProfilePending && (!beforeData || !beforeProfilePending);

  return photoEnteredPending || photoUploadTimestampChanged || profileEnteredPending;
}

function extractDisplayName(data, profileId) {
  const raw = String(
    data?.full_name || data?.fullName || data?.name || profileId || "പുതിയ അംഗം"
  ).trim();
  return (raw || "പുതിയ അംഗം").slice(0, 80);
}

function buildAdminPendingReviewPayload(profileId, data) {
  const memberName = extractDisplayName(data, profileId);
  const title = "Step 8 ഫോട്ടോ അംഗീകാരത്തിനായി കാത്തിരിക്കുന്നു";
  const body = `${memberName} രജിസ്ട്രേഷൻ ഫോട്ടോ പരിശോധിച്ച് അംഗീകരിക്കുക.`;
  const safeId = String(profileId || "").trim();
  const tag = `admin_pending_review_${safeId}`;

  return {
    notification: { title, body },
    data: {
      type: "admin_pending_review",
      profileId: safeId,
      title,
      body,
    },
    android: {
      priority: "high",
      collapseKey: tag,
      notification: {
        channelId: ADMIN_ANDROID_CHANNEL_ID,
        sound: "default",
        defaultSound: true,
        defaultVibrateTimings: true,
        notificationPriority: "PRIORITY_MAX",
        tag,
      },
    },
    webpush: {
      headers: { Urgency: "high" },
      notification: {
        title,
        body,
        icon: "/icons/Icon-192.png",
        vibrate: [200, 100, 200, 100, 400],
        requireInteraction: true,
        tag,
      },
    },
  };
}

function extractToken(docData) {
  if (!docData || typeof docData !== "object") return "";
  for (const key of ["fcm_token", "fcmToken", "fcm_device_token", "token"]) {
    const val = String(docData[key] ?? "").trim();
    if (val) return val;
  }
  return "";
}

async function collectVerifiedAdminTokens({ db, auth }) {
  const tokens = new Set();
  const candidateIds = new Set();
  const verifiedAdminEmails = new Set();
  const verifiedAdminUids = new Set();

  for (const email of VERIFIED_ADMIN_EMAILS) {
    try {
      const adminUser = await auth.getUserByEmail(email);
      if (adminUser && adminUser.emailVerified === true) {
        verifiedAdminEmails.add(email);
        candidateIds.add(email);
        if (adminUser.uid) {
          verifiedAdminUids.add(adminUser.uid);
          candidateIds.add(adminUser.uid);
        }
      }
    } catch (_) {}
  }

  try {
    const adminProfiles = await db
      .collection("kurichiyar_profiles")
      .where("role", "in", ["admin", "super_admin"])
      .limit(25)
      .get();
    for (const doc of adminProfiles.docs) {
      const id = doc.id;
      try {
        const userRec = id.includes("@")
          ? await auth.getUserByEmail(id)
          : await auth.getUser(id);
        const userEmail = norm(userRec?.email);
        const verifiedAllowlisted =
          userRec?.emailVerified === true &&
          VERIFIED_ADMIN_EMAILS.includes(userEmail);
        const verifiedRoleEmail =
          userRec?.emailVerified === true &&
          ["admin", "super_admin"].includes(norm(doc.data()?.role));
        const hasClaim = userRec?.customClaims?.admin === true;
        if (verifiedAllowlisted || verifiedRoleEmail || hasClaim) {
          if (userRec.uid) {
            verifiedAdminUids.add(userRec.uid);
            candidateIds.add(userRec.uid);
          }
          if (userRec.emailVerified === true && userEmail) {
            verifiedAdminEmails.add(userEmail);
            candidateIds.add(userEmail);
          }
          const tok = extractToken(doc.data());
          if (tok) tokens.add(tok);
        }
      } catch (_) {}
    }
  } catch (_) {}

  // Include Chrome Web Push + Android admin tokens stored in `admin_fcm_tokens`
  // ONLY for verified admin emails/UIDs.
  try {
    const adminTokenSnap = await db
      .collection("admin_fcm_tokens")
      .where("isActive", "==", true)
      .limit(100)
      .get();
    for (const doc of adminTokenSnap.docs || []) {
      const data = doc.data() || {};
      const docEmail = norm(data.adminEmail || data.email);
      const docUid = String(data.adminUid || data.uid || "").trim();
      if (
        (docEmail && verifiedAdminEmails.has(docEmail)) ||
        (docUid && verifiedAdminUids.has(docUid))
      ) {
        const tok = extractToken(data);
        if (tok) tokens.add(tok);
      }
    }
  } catch (_) {}

  for (const id of candidateIds) {
    for (const col of ["fcm_tokens", "kurichiyar_profiles", "users"]) {
      try {
        const snap = await db.collection(col).doc(id).get();
        if (snap.exists) {
          const tok = extractToken(snap.data());
          if (tok) tokens.add(tok);
        }
      } catch (_) {}
    }
  }

  return Array.from(tokens);
}

async function handleNotifyAdminPendingReview({ db, auth, admin }, change, context) {
  const profileId = context?.params?.profileId || "";
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;

  if (!shouldNotifyAdminPendingReview(beforeData, afterData)) {
    return { skipped: true };
  }

  const basePayload = buildAdminPendingReviewPayload(profileId, afterData);
  const messaging = admin.messaging();

  // 1. Write in-app notification record for Admin Console bell/history.
  try {
    await db.collection("admin_notifications").add({
      title: basePayload.notification.title,
      body: basePayload.notification.body,
      type: "admin_pending_review",
      profile_id: profileId,
      is_read: false,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (err) {
    console.error("[notifyAdminPendingReview] admin_notifications write error:", err);
  }

  // 2. Send high-priority topic push to verified admin subscribers.
  let topicSent = false;
  try {
    await messaging.send({
      topic: ADMIN_PENDING_TOPIC,
      ...basePayload,
    });
    topicSent = true;
  } catch (err) {
    console.error("[notifyAdminPendingReview] topic send error:", err);
  }

  // 3. Also send directly to verified admin FCM tokens (deduplicated via tag/collapseKey).
  let tokenSuccessCount = 0;
  try {
    const adminTokens = await collectVerifiedAdminTokens({ db, auth });
    if (adminTokens.length > 0) {
      const resp = await messaging.sendEachForMulticast({
        tokens: adminTokens,
        ...basePayload,
      });
      tokenSuccessCount = resp.successCount || 0;
    }
  } catch (err) {
    console.error("[notifyAdminPendingReview] token multicast error:", err);
  }

  return { skipped: false, topicSent, tokenSuccessCount };
}

module.exports = {
  ADMIN_EMAIL,
  VERIFIED_ADMIN_EMAILS,
  ADMIN_PENDING_TOPIC,
  ADMIN_ANDROID_CHANNEL_ID,
  isPhotoPendingReview,
  isProfilePendingReview,
  shouldNotifyAdminPendingReview,
  buildAdminPendingReviewPayload,
  collectVerifiedAdminTokens,
  handleNotifyAdminPendingReview,
};
