const {
  ADMIN_PENDING_TOPIC,
  ADMIN_ANDROID_CHANNEL_ID,
  collectVerifiedAdminTokens,
} = require("./admin_pending_review");

const COMMUNITY_BROADCAST_TOPIC = "all_users";
const COMMUNITY_ANDROID_CHANNEL_ID = "kym_ch_community_notices";
const OBITUARY_ANDROID_CHANNEL_ID = "kym_ch_obituary_alerts";

const COMMUNITY_CATEGORY_LABELS = Object.freeze({
  community_events: "സമുദായ പരിപാടി / Community Event",
  cultural_ceremony: "ആചാര ചടങ്ങ് / Cultural Ceremony",
  general_meeting: "പൊതുയോഗം / General Meeting",
  obituary: "ചരമവാർത്ത / Obituary",
  other: "സമുദായ അറിയിപ്പ് / Community Notice",
});

function norm(val) {
  return String(val ?? "").trim().toLowerCase();
}

/**
 * Removes phone-like numbers from public notification text while preserving
 * dates such as 31/12/2026 and four-digit years.
 */
function redactPhoneNumbers(text) {
  return String(text ?? "")
    .replace(/\+?\d[\d\s\-()]{8,}\d/g, "[നമ്പർ മറച്ചു]")
    .replace(/\s+/g, " ")
    .trim();
}

function truncate(text, maxLen) {
  const clean = redactPhoneNumbers(text);
  if (clean.length <= maxLen) return clean;
  return `${clean.slice(0, Math.max(0, maxLen - 1)).trim()}…`;
}

function formatDateIST(raw) {
  if (!raw) return "";
  let date = null;
  if (typeof raw.toDate === "function") {
    date = raw.toDate();
  } else if (raw instanceof Date) {
    date = raw;
  } else if (typeof raw === "number" || typeof raw === "string") {
    const parsed = new Date(raw);
    if (!Number.isNaN(parsed.getTime())) date = parsed;
  }
  if (!date || Number.isNaN(date.getTime())) return "";
  const istMs = date.getTime() + 5.5 * 60 * 60 * 1000;
  const ist = new Date(istMs);
  const dd = String(ist.getUTCDate()).padStart(2, "0");
  const mm = String(ist.getUTCMonth() + 1).padStart(2, "0");
  const yyyy = ist.getUTCFullYear();
  return `${dd}/${mm}/${yyyy}`;
}

function isPostPublished(data) {
  if (!data || typeof data !== "object" || data.is_deleted === true) {
    return false;
  }
  return norm(data.status) === "approved" && data.is_active === true;
}

/**
 * Classifies a `community_posts/{postId}` write into one of three notification
 * events (or `null` when no notification should be sent).
 *
 * Strictly guards against duplicate broadcasts via transition checks AND
 * idempotency timestamps written by this trigger.
 */
function classifyCommunityPostEvent(beforeData, afterData) {
  if (!afterData || typeof afterData !== "object" || afterData.is_deleted === true) {
    return null;
  }

  const category = norm(afterData.category) || "community_events";
  const isObituary = category === "obituary";
  const wasPublished = isPostPublished(beforeData);
  const nowPublished = isPostPublished(afterData);

  // Case B: Newly published obituary / മരണവാർത്ത (on create OR approval transition).
  if (isObituary && nowPublished && (!beforeData || !wasPublished)) {
    if (afterData.notification_sent_at) return null;
    return "obituary_published";
  }

  // Case C: Regular community post transitioned to approved & active.
  if (!isObituary && nowPublished && (!beforeData || !wasPublished)) {
    if (afterData.notification_sent_at) return null;
    return "post_approved";
  }

  // Case A: New pending user submission awaiting admin approval.
  if (!beforeData && norm(afterData.status) === "pending") {
    if (afterData.admin_pending_notified_at) return null;
    return "pending_admin";
  }

  return null;
}

function getCategoryLabel(rawCategory) {
  const key = norm(rawCategory) || "community_events";
  return COMMUNITY_CATEGORY_LABELS[key] || COMMUNITY_CATEGORY_LABELS.other;
}

function buildCommunityBroadcastPayload(postId, data, isObituary) {
  const safeId = String(postId || "").trim();
  const category = norm(data?.category) || (isObituary ? "obituary" : "community_events");
  const categoryLabel = getCategoryLabel(category);
  const cleanTitle = truncate(data?.title || "പുതിയ അറിയിപ്പ്", 90);
  const cleanVenue = truncate(data?.venue || "", 60);
  const cleanTharavad = truncate(data?.tharavad || "", 50);
  const cleanDate = formatDateIST(data?.start_at || data?.event_date);
  const cleanBodySnippet = truncate(data?.body || "", 120);

  const title = isObituary
    ? `ചരമവാർത്ത / Obituary: ${cleanTitle}`
    : `${categoryLabel}: ${cleanTitle}`;

  const bodyParts = [];
  if (isObituary) {
    if (cleanTharavad) bodyParts.push(`തറവാട്: ${cleanTharavad}`);
    if (cleanVenue) bodyParts.push(cleanVenue);
    if (cleanDate) bodyParts.push(cleanDate);
    if (cleanBodySnippet) bodyParts.push(cleanBodySnippet);
  } else {
    if (cleanVenue) bodyParts.push(cleanVenue);
    if (cleanDate) bodyParts.push(cleanDate);
    if (cleanBodySnippet) bodyParts.push(cleanBodySnippet);
  }
  const body = truncate(
    bodyParts.join(" • ") || "വിശദാംശങ്ങൾക്ക് സമുദായം വിഭാഗം തുറക്കുക.",
    200
  );

  const type = isObituary ? "community_obituary" : "community_announcement";
  const channelId = isObituary
    ? OBITUARY_ANDROID_CHANNEL_ID
    : COMMUNITY_ANDROID_CHANNEL_ID;
  const tag = `${type}_${safeId}`;

  return {
    notification: { title, body },
    data: {
      type,
      category,
      postId: safeId,
      route: "/community",
      title,
      body,
    },
    android: {
      priority: "high",
      collapseKey: tag,
      notification: {
        channelId,
        defaultSound: true,
        defaultVibrateTimings: true,
        notificationPriority: isObituary ? "PRIORITY_MAX" : "PRIORITY_HIGH",
        tag,
      },
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
          badge: 1,
          "interruption-level": isObituary ? "time-sensitive" : "active",
        },
      },
    },
    webpush: {
      headers: { Urgency: "high" },
      notification: {
        title,
        body,
        vibrate: isObituary ? [250, 100, 250, 100, 400] : [180, 80, 180],
        requireInteraction: isObituary,
        tag,
      },
    },
  };
}

function buildAdminCommunityAlertPayload(postId, data, isObituary) {
  const safeId = String(postId || "").trim();
  const category = norm(data?.category) || (isObituary ? "obituary" : "community_events");
  const categoryLabel = getCategoryLabel(category);
  const cleanTitle = truncate(data?.title || "പുതിയ അറിയിപ്പ്", 90);
  const cleanVenue = truncate(data?.venue || "", 60);
  const cleanTharavad = truncate(data?.tharavad || "", 50);

  const title = isObituary
    ? "ചരമവാർത്ത / Obituary പ്രസിദ്ധീകരിച്ചു"
    : "പുതിയ സമുദായ അറിയിപ്പ് അംഗീകാരത്തിനായി കാത്തിരിക്കുന്നു";

  const bodyParts = [`${categoryLabel}: ${cleanTitle}`];
  if (isObituary && cleanTharavad) bodyParts.push(`തറവാട്: ${cleanTharavad}`);
  if (cleanVenue) bodyParts.push(cleanVenue);
  const body = truncate(bodyParts.join(" • "), 200);

  const type = isObituary ? "community_obituary" : "admin_community_pending";
  const tag = `${type}_admin_${safeId}`;

  return {
    notification: { title, body },
    data: {
      type,
      category,
      postId: safeId,
      route: "community",
      title,
      body,
    },
    android: {
      priority: "high",
      collapseKey: tag,
      notification: {
        channelId: ADMIN_ANDROID_CHANNEL_ID,
        defaultSound: true,
        defaultVibrateTimings: true,
        notificationPriority: "PRIORITY_MAX",
        tag,
      },
    },
    apns: {
      payload: {
        aps: {
          sound: "default",
          badge: 1,
          "interruption-level": "time-sensitive",
        },
      },
    },
    webpush: {
      headers: { Urgency: "high" },
      notification: {
        title,
        body,
        vibrate: [200, 100, 200, 100, 400],
        requireInteraction: true,
        tag,
      },
    },
  };
}

async function persistIdempotencyFlags({ db, change, postId, flags }) {
  const ref = change?.after?.ref;
  if (ref && typeof ref.set === "function") {
    await ref.set(flags, { merge: true });
    return;
  }
  await db.collection("community_posts").doc(postId).set(flags, { merge: true });
}

async function sendAdminCommunityAlert({ db, auth, admin, messaging, postId, data, isObituary }) {
  const adminPayload = buildAdminCommunityAlertPayload(postId, data, isObituary);

  try {
    await db.collection("admin_notifications").add({
      title: adminPayload.notification.title,
      body: adminPayload.notification.body,
      type: adminPayload.data.type,
      category: adminPayload.data.category,
      post_id: postId,
      is_read: false,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (err) {
    console.error("[notifyCommunityPost] admin_notifications write error:", err);
  }

  let adminTopicSent = false;
  try {
    await messaging.send({
      topic: ADMIN_PENDING_TOPIC,
      ...adminPayload,
    });
    adminTopicSent = true;
  } catch (err) {
    console.error("[notifyCommunityPost] admin topic send error:", err);
  }

  let adminTokenSuccessCount = 0;
  try {
    const adminTokens = await collectVerifiedAdminTokens({ db, auth });
    if (adminTokens.length > 0) {
      const resp = await messaging.sendEachForMulticast({
        tokens: adminTokens,
        ...adminPayload,
      });
      adminTokenSuccessCount = resp.successCount || 0;
    }
  } catch (err) {
    console.error("[notifyCommunityPost] admin token multicast error:", err);
  }

  return { adminTopicSent, adminTokenSuccessCount };
}

/**
 * Firestore `onWrite` handler for `community_posts/{postId}`.
 * Never reads `community_post_private` and never includes any phone numbers.
 */
async function handleNotifyCommunityPost({ db, auth, admin }, change, context) {
  const postId = String(context?.params?.postId || "").trim();
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;

  const event = classifyCommunityPostEvent(beforeData, afterData);
  if (!event) {
    return { skipped: true };
  }

  const messaging = admin.messaging();
  const serverTimestamp = () => admin.firestore.FieldValue.serverTimestamp();

  if (event === "pending_admin") {
    try {
      await persistIdempotencyFlags({
        db,
        change,
        postId,
        flags: { admin_pending_notified_at: serverTimestamp() },
      });
    } catch (err) {
      console.error("[notifyCommunityPost] flag write error:", err);
    }

    const { adminTopicSent, adminTokenSuccessCount } = await sendAdminCommunityAlert({
      db,
      auth,
      admin,
      messaging,
      postId,
      data: afterData,
      isObituary: false,
    });

    return {
      skipped: false,
      event,
      topicSent: false,
      adminTopicSent,
      adminTokenSuccessCount,
    };
  }

  const isObituary = event === "obituary_published";
  const shouldAlertAdmins = isObituary && !afterData.admin_obituary_notified_at;
  const flags = {
    notification_sent_at: serverTimestamp(),
    ...(shouldAlertAdmins ? { admin_obituary_notified_at: serverTimestamp() } : {}),
  };

  try {
    await persistIdempotencyFlags({ db, change, postId, flags });
  } catch (err) {
    console.error("[notifyCommunityPost] flag write error:", err);
  }

  const broadcastPayload = buildCommunityBroadcastPayload(postId, afterData, isObituary);
  let topicSent = false;
  try {
    await messaging.send({
      topic: COMMUNITY_BROADCAST_TOPIC,
      ...broadcastPayload,
    });
    topicSent = true;
  } catch (err) {
    console.error("[notifyCommunityPost] broadcast topic send error:", err);
  }

  let adminTopicSent = false;
  let adminTokenSuccessCount = 0;
  if (shouldAlertAdmins) {
    const adminResult = await sendAdminCommunityAlert({
      db,
      auth,
      admin,
      messaging,
      postId,
      data: afterData,
      isObituary: true,
    });
    adminTopicSent = adminResult.adminTopicSent;
    adminTokenSuccessCount = adminResult.adminTokenSuccessCount;
  }

  return {
    skipped: false,
    event,
    topicSent,
    adminTopicSent,
    adminTokenSuccessCount,
  };
}

module.exports = {
  COMMUNITY_BROADCAST_TOPIC,
  COMMUNITY_ANDROID_CHANNEL_ID,
  OBITUARY_ANDROID_CHANNEL_ID,
  COMMUNITY_CATEGORY_LABELS,
  redactPhoneNumbers,
  classifyCommunityPostEvent,
  buildCommunityBroadcastPayload,
  buildAdminCommunityAlertPayload,
  handleNotifyCommunityPost,
};
