const MEMBER_CHANNELS = Object.freeze({
  interest: "kym_ch_interest_express",
  kym_ch_interest_express: "kym_ch_interest_express",
  interest_accepted: "kym_ch_interest_accept",
  kym_ch_interest_accept: "kym_ch_interest_accept",
  mutual_interest: "kym_ch_match_ready",
  new_match: "kym_ch_match_ready",
  match_ready: "kym_ch_match_ready",
  incoming_call: "kym_ch_call_requests",
  video_call: "kym_ch_call_requests",
  incoming_webrtc_call: "kym_ch_call_requests",
  new_message: "kym_ch_chat_messages",
  chat: "kym_ch_chat_messages",
  profile_approved: "kym_ch_profile_approval",
  photo_approved: "kym_ch_profile_approval",
  photo_rejected: "kym_ch_account_corrections",
  account_correction: "kym_ch_account_corrections",
  payment_success: "kym_ch_payments",
  payment_receipt: "kym_ch_payments",
  support_message: "admin_support_channel",
  admin_support_channel: "admin_support_channel",
  family_link_request: "kym_ch_family_tree",
  kym_ch_tharavadu_feed: "kym_ch_tharavadu_feed",
  kym_ch_tharavadu_status: "kym_ch_tharavadu_status",
});

const FORBIDDEN_DATA_KEYS = new Set([
  "phone",
  "mobile",
  "userphone",
  "user_phone",
  "guardian_phone",
  "caller_phone",
  "notifier_phone",
  "submitter_phone",
  "upi",
  "upi_id",
  "vpa",
  "card",
  "card_number",
  "cvv",
  "pan",
  "bank_account",
  "account_number",
  "email",
  "email_uid",
  "reviewed_by",
  "internal_note",
  "admin_internal_note",
  "rejection_internal_note",
]);

function norm(val) {
  return String(val ?? "").trim().toLowerCase();
}

function resolveMemberChannelId(rawType) {
  return MEMBER_CHANNELS[norm(rawType)] || "kym_ch_system_general";
}

/**
 * Strips phone numbers, UPI IDs, and card-like digit sequences from any
 * member-visible notification title, body, or payload string while keeping
 * dates (e.g. 31/12/2026) and amounts (e.g. ₹250) intact.
 */
function redactSensitiveText(input) {
  return String(input ?? "")
    // 13-19 digit card numbers (optionally separated by spaces or dashes)
    .replace(/\b(?:\d[ -]*?){13,19}\b/g, "[കാർഡ് നമ്പർ മറച്ചു]")
    // UPI IDs (e.g. name@okaxis, 9876543210@ybl, a@ybl)
    .replace(
      /\b[a-zA-Z0-9._\-]{1,}@(?:ybl|okaxis|okicici|oksbi|okhdfcbank|paytm|ibl|axl|apl|upi|sbi|icici|hdfc|axisbank|kotak|pnb|bob|fbl|federal|indus|airtel|jio|freecharge|slice|cred|naviaxis|postbank)\b/gi,
      "[UPI മറച്ചു]"
    )
    // Phone numbers (10+ digits with optional + / spaces / dashes / parentheses)
    .replace(/\+?\d[\d\s\-()]{8,}\d/g, "[നമ്പർ മറച്ചു]")
    .replace(/\s+/g, " ")
    .trim();
}

function sanitizeNotificationData(rawData = {}, extraType = "") {
  const clean = {};
  const source = rawData && typeof rawData === "object" ? rawData : {};
  for (const [k, v] of Object.entries(source)) {
    if (v === undefined || v === null) continue;
    if (FORBIDDEN_DATA_KEYS.has(norm(k))) continue;
    clean[k] = redactSensitiveText(String(v)).slice(0, 240);
  }
  if (extraType && !clean.type) {
    clean.type = String(extraType);
  }
  return clean;
}

function extractToken(docData) {
  if (!docData || typeof docData !== "object") return "";
  for (const key of ["fcm_token", "fcmToken", "fcm_device_token", "token"]) {
    const val = String(docData[key] ?? "").trim();
    if (val) return val;
  }
  return "";
}

async function collectMemberFcmTokens({ db, auth, candidateIds = [] }) {
  const ids = new Set();
  for (const raw of candidateIds) {
    const id = String(raw ?? "").trim();
    if (!id) continue;
    ids.add(id);
    if (id.includes("@")) {
      ids.add(id.toLowerCase());
      try {
        if (auth && typeof auth.getUserByEmail === "function") {
          const rec = await auth.getUserByEmail(id.toLowerCase());
          if (rec?.uid) ids.add(rec.uid);
        }
      } catch (_) {}
    } else if (auth && typeof auth.getUser === "function") {
      try {
        const rec = await auth.getUser(id);
        if (rec?.email) ids.add(String(rec.email).toLowerCase());
      } catch (_) {}
    }
  }

  const tokens = new Set();
  for (const id of ids) {
    for (const col of ["fcm_tokens", "kurichiyar_profiles", "users"]) {
      try {
        const snap = await db.collection(col).doc(id).get();
        if (snap?.exists) {
          const tok = extractToken(snap.data());
          if (tok) tokens.add(tok);
        }
      } catch (_) {}
    }
  }
  return Array.from(tokens);
}

async function sendMemberFcmPush({
  db,
  auth,
  admin,
  candidateIds = [],
  type,
  title,
  body,
  data = {},
}) {
  const channelId = resolveMemberChannelId(type);
  const safeTitle = redactSensitiveText(title).slice(0, 120);
  const safeBody = redactSensitiveText(body).slice(0, 240);
  const safeData = sanitizeNotificationData(
    { ...data, channel_id: channelId },
    type
  );
  safeData.type = String(type || safeData.type || "general");
  safeData.channel_id = channelId;
  safeData.title = safeTitle;
  safeData.body = safeBody;

  const isMatch = channelId === "kym_ch_match_ready";
  const isMaxPriority = isMatch || channelId === "kym_ch_call_requests";
  const tokens = await collectMemberFcmTokens({ db, auth, candidateIds });
  if (tokens.length === 0) {
    return { tokenCount: 0, successCount: 0, channelId };
  }

  const messaging = admin?.messaging?.();
  if (!messaging || typeof messaging.sendEachForMulticast !== "function") {
    return { tokenCount: tokens.length, successCount: 0, channelId };
  }

  const payload = {
    tokens,
    notification: { title: safeTitle, body: safeBody },
    data: safeData,
    android: {
      priority: "high",
      notification: {
        channelId,
        sound: isMatch ? "match_found" : "default",
        defaultSound: !isMatch,
        defaultVibrateTimings: true,
        notificationPriority: isMaxPriority ? "PRIORITY_MAX" : "PRIORITY_HIGH",
      },
    },
    apns: {
      payload: {
        aps: {
          sound: isMatch ? "match_found.wav" : "default",
          badge: 1,
          "interruption-level": isMaxPriority ? "time-sensitive" : "active",
        },
      },
    },
  };

  try {
    const resp = await messaging.sendEachForMulticast(payload);
    return {
      tokenCount: tokens.length,
      successCount: resp?.successCount || 0,
      channelId,
    };
  } catch (err) {
    console.error("[memberPush] FCM multicast failed:", err?.message || "unknown");
    return { tokenCount: tokens.length, successCount: 0, channelId };
  }
}

async function notifyMemberInAppAndPush({
  db,
  auth,
  admin,
  recipientUid,
  candidateIds = [],
  senderId = null,
  senderName = null,
  type,
  title,
  body,
  data = {},
  route = null,
}) {
  const safeTitle = redactSensitiveText(title).slice(0, 120);
  const safeBody = redactSensitiveText(body).slice(0, 240);
  const safeData = sanitizeNotificationData(data, type);
  const safeSenderName = senderName
    ? redactSensitiveText(senderName).slice(0, 80)
    : null;
  const resolvedRecipient = String(recipientUid || candidateIds[0] || "").trim();
  const ids = Array.from(new Set([resolvedRecipient, ...candidateIds].filter(Boolean)));

  let notificationWritten = false;
  if (resolvedRecipient) {
    try {
      const docData = {
        user_id: resolvedRecipient,
        type: String(type || "general"),
        title: safeTitle,
        body: safeBody,
        is_read: false,
        created_at: admin.firestore.FieldValue.serverTimestamp(),
        ...(senderId ? { sender_id: String(senderId) } : {}),
        ...(safeSenderName ? { sender_name: safeSenderName } : {}),
        ...(route ? { route: String(route) } : {}),
        ...(Object.keys(safeData).length > 0 ? { data: safeData } : {}),
      };
      await db.collection("notifications").add(docData);
      notificationWritten = true;
    } catch (err) {
      console.error("[memberPush] notifications write failed:", err?.message || "unknown");
    }
  }

  const pushRes = await sendMemberFcmPush({
    db,
    auth,
    admin,
    candidateIds: ids,
    type,
    title: safeTitle,
    body: safeBody,
    data: safeData,
  });

  return { notificationWritten, ...pushRes };
}

module.exports = {
  MEMBER_CHANNELS,
  resolveMemberChannelId,
  redactSensitiveText,
  sanitizeNotificationData,
  collectMemberFcmTokens,
  sendMemberFcmPush,
  notifyMemberInAppAndPush,
};
