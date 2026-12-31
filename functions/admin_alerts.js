const {
  ADMIN_ANDROID_CHANNEL_ID,
  ADMIN_PENDING_TOPIC,
  collectVerifiedAdminTokens,
} = require("./admin_pending_review");

function norm(val) {
  return String(val ?? "").trim().toLowerCase();
}

/**
 * Strips phone-like digit sequences and truncates text so private phone numbers
 * or sensitive identifiers never leak into FCM push payloads.
 */
function sanitizeAlertText(raw, maxLen = 120) {
  const cleaned = String(raw ?? "")
    .replace(/\+?\d[\d\s\-()]{6,}\d/g, "[redacted]")
    .replace(
      /\b[\w.+-]+@(?:upi|ybl|ibl|axl|okaxis|okicici|oksbi|okhdfcbank|paytm|apl|fbl|icici|sbi|hdfcbank|kotak)\b/gi,
      "[redacted]"
    )
    .replace(/\s+/g, " ")
    .trim();
  if (!cleaned) return "";
  return cleaned.length > maxLen ? `${cleaned.slice(0, maxLen - 1)}…` : cleaned;
}

function buildAdminAlertPayload({
  type,
  title,
  body,
  route = "",
  entityId = "",
  category = "",
}) {
  const safeType = norm(type) || "admin_alert";
  const safeId = String(entityId ?? "").trim();
  const safeTitle = sanitizeAlertText(title, 90) || "Kurichiyar Admin Alert";
  const safeBody = sanitizeAlertText(body, 200);
  const tag = safeId ? `${safeType}_${safeId}` : safeType;

  return {
    notification: { title: safeTitle, body: safeBody },
    data: {
      type: safeType,
      route: String(route || ""),
      entityId: safeId,
      title: safeTitle,
      body: safeBody,
      ...(category ? { category: norm(category) } : {}),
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
        title: safeTitle,
        body: safeBody,
        icon: "/icons/Icon-192.png",
        vibrate: [200, 100, 200, 100, 400],
        requireInteraction: true,
        tag,
      },
    },
  };
}

async function sendAdminAlert({ db, auth, admin }, alertSpec) {
  const payload = buildAdminAlertPayload(alertSpec);
  const messaging = admin.messaging();

  try {
    await db.collection("admin_notifications").add({
      title: payload.notification.title,
      body: payload.notification.body,
      type: payload.data.type,
      route: payload.data.route,
      entity_id: payload.data.entityId,
      ...(payload.data.category ? { category: payload.data.category } : {}),
      is_read: false,
      timestamp: admin.firestore.FieldValue.serverTimestamp(),
    });
  } catch (err) {
    console.error(`[${payload.data.type}] admin_notifications write error:`, err);
  }

  let topicSent = false;
  try {
    await messaging.send({
      topic: ADMIN_PENDING_TOPIC,
      ...payload,
    });
    topicSent = true;
  } catch (err) {
    console.error(`[${payload.data.type}] topic send error:`, err);
  }

  let tokenSuccessCount = 0;
  try {
    const adminTokens = await collectVerifiedAdminTokens({ db, auth });
    if (adminTokens.length > 0) {
      const resp = await messaging.sendEachForMulticast({
        tokens: adminTokens,
        ...payload,
      });
      tokenSuccessCount = resp.successCount || 0;
    }
  } catch (err) {
    console.error(`[${payload.data.type}] token multicast error:`, err);
  }

  return { skipped: false, type: payload.data.type, topicSent, tokenSuccessCount };
}

function getStatus(data) {
  if (!data || typeof data !== "object") return "";
  return norm(
    data.status ??
      data.approval_status ??
      data.approvalStatus ??
      data.payment_status ??
      data.agent_status ??
      data.agentStatus
  );
}

const PENDING_STATUSES = new Set([
  "pending",
  "pending_review",
  "pending_approval",
  "pending approval",
  "submitted",
  "under_review",
  "pending_verification",
]);

const PAID_OR_PROOF_STATUSES = new Set([
  "paid",
  "success",
  "completed",
  "captured",
  "verified",
  "proof_submitted",
  "pending_verification",
]);

function transitionedInto(beforeData, afterData, targetSet, statusReader = getStatus) {
  if (!afterData || typeof afterData !== "object" || afterData.is_deleted === true) {
    return false;
  }
  const afterStatus = statusReader(afterData);
  if (!targetSet.has(afterStatus)) return false;
  if (!beforeData) return true;
  return !targetSet.has(statusReader(beforeData));
}

function safeName(data, fallback = "Member") {
  return sanitizeAlertText(
    data?.full_name || data?.fullName || data?.name || data?.sender_name || data?.user_name || fallback,
    60
  ) || fallback;
}

// 1. Inbound Support Chat Messages (`support_messages`)
function shouldNotifySupportMessage(data) {
  if (!data || typeof data !== "object") return false;
  if (data.is_from_admin === true || data.is_bot === true) return false;
  const senderType = norm(data.sender_type);
  if (senderType === "admin" || senderType === "bot") return false;
  return true;
}

async function handleNotifySupportMessage(deps, snap, context) {
  const data = snap?.data?.() || null;
  if (!shouldNotifySupportMessage(data)) return { skipped: true };
  const messageId = String(context?.params?.messageId || "").trim();
  const sender = safeName(data, "User");
  const msgPreview = sanitizeAlertText(data.message || data.text || "New media message", 120);
  return sendAdminAlert(deps, {
    type: "admin_support_message",
    title: `New Support Message: ${sender}`,
    body: msgPreview,
    route: "support_chat_inbox",
    entityId: messageId,
  });
}

// 2. Incoming Admin Direct Calls (`direct_calls`)
function shouldNotifyDirectCall(beforeData, afterData) {
  if (!afterData || typeof afterData !== "object") return false;
  const role = norm(afterData.caller_role || afterData.callerRole);
  if (role === "admin") return false;
  return transitionedInto(beforeData, afterData, new Set(["calling"]), (d) => norm(d?.status));
}

async function handleNotifyDirectCall(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!shouldNotifyDirectCall(beforeData, afterData)) return { skipped: true };
  const callId = String(context?.params?.callId || "").trim();
  const caller = safeName(afterData, "User");
  return sendAdminAlert(deps, {
    type: "admin_direct_call",
    title: `Incoming Support Call: ${caller}`,
    body: "A member is waiting on an admin support call.",
    route: "support_call",
    entityId: callId,
  });
}

// 3. Unified Reports (`kurichiyar_reports`, `reports`, `post_reports`, `group_message_reports`, `status_reports`)
async function handleNotifyReport(deps, snap, context, sourceCollection = "reports") {
  const data = snap?.data?.() || null;
  if (!data || typeof data !== "object") return { skipped: true };
  const reportId = String(context?.params?.reportId || "").trim();
  const reason = sanitizeAlertText(
    data.reason || data.description || data.category || "New moderation report submitted.",
    120
  );
  return sendAdminAlert(deps, {
    type: "admin_report",
    category: sourceCollection,
    title: `New Report (${sourceCollection})`,
    body: reason,
    route: "moderation_requests_logs",
    entityId: reportId,
  });
}

// 4. Support Tickets (`support_tickets`)
async function handleNotifySupportTicket(deps, snap, context) {
  const data = snap?.data?.() || null;
  if (!data || typeof data !== "object") return { skipped: true };
  const ticketId = String(context?.params?.ticketId || "").trim();
  const subject = sanitizeAlertText(data.subject || data.title || data.issue || "New support ticket", 120);
  return sendAdminAlert(deps, {
    type: "admin_support_ticket",
    title: "New Support Ticket",
    body: subject,
    route: "moderation_requests_logs",
    entityId: ticketId,
  });
}

// 5. Tharavadu Change Requests (`tharavadu_change_requests`)
async function handleNotifyTharavaduChange(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!transitionedInto(beforeData, afterData, PENDING_STATUSES)) return { skipped: true };
  const reqId = String(context?.params?.requestId || "").trim();
  const target = sanitizeAlertText(
    afterData.requested_tharavadu || afterData.requestedTharavadu || afterData.tharavadu || "Lineage update",
    100
  );
  return sendAdminAlert(deps, {
    type: "admin_tharavadu_change",
    title: "Tharavadu Change Request",
    body: `Pending approval: ${target}`,
    route: "tharavadu_approval",
    entityId: reqId,
  });
}

// 6. Family & Profile Change Requests (`family_change_requests`, `profile_change_requests`)
async function handleNotifyChangeRequest(deps, change, context, sourceCollection = "family_change_requests") {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!transitionedInto(beforeData, afterData, PENDING_STATUSES)) return { skipped: true };
  const reqId = String(context?.params?.requestId || "").trim();
  const label = sourceCollection === "profile_change_requests"
    ? "Profile Change Request"
    : "Family Change Request";
  const detail = sanitizeAlertText(afterData.field || afterData.new_value || afterData.reason || "Pending review", 100);
  return sendAdminAlert(deps, {
    type: "admin_change_request",
    category: sourceCollection,
    title: label,
    body: `Pending review: ${detail}`,
    route: "change_requests",
    entityId: reqId,
  });
}

// 7. Pending Family Tree Members (`ft_members`)
async function handleNotifyPendingFtMember(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!transitionedInto(beforeData, afterData, PENDING_STATUSES)) return { skipped: true };
  const memberId = String(context?.params?.memberId || "").trim();
  const memberName = safeName(afterData, "Family Member");
  return sendAdminAlert(deps, {
    type: "admin_ft_member_pending",
    title: "Pending Family Tree Member",
    body: `${memberName} is awaiting family tree approval.`,
    route: "family_tree",
    entityId: memberId,
  });
}

// 8. Pending Agent Applications (`agents`)
function isPendingAgentDoc(data) {
  if (!data || typeof data !== "object" || data.is_deleted === true) return false;
  if (data.is_agent_verified === true || data.is_approved === true) return false;
  const st = norm(data.agent_status || data.agentStatus || data.approval_status || data.status);
  if (PENDING_STATUSES.has(st)) return true;
  return data.applied_for_agent === true && st !== "approved" && st !== "rejected";
}

async function handleNotifyAgentApplication(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!isPendingAgentDoc(afterData) || isPendingAgentDoc(beforeData)) return { skipped: true };
  const agentId = String(context?.params?.agentId || "").trim();
  const name = safeName(afterData, "Applicant");
  return sendAdminAlert(deps, {
    type: "admin_agent_application",
    title: "New Agent Application",
    body: `${name} applied to join as an agent/facilitator.`,
    route: "agents",
    entityId: agentId,
  });
}

// 9. Payments & Manual Payment Proofs (`user_payments`, `payments`, `manual_payments`)
function shouldNotifyPayment(beforeData, afterData, sourceCollection) {
  const targetStatuses =
    sourceCollection === "manual_payments"
      ? new Set([...PAID_OR_PROOF_STATUSES, "pending"])
      : PAID_OR_PROOF_STATUSES;
  return transitionedInto(beforeData, afterData, targetStatuses, (d) =>
    norm(d?.payment_status || d?.status)
  );
}

async function handleNotifyPayment(deps, change, context, sourceCollection = "payments") {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!shouldNotifyPayment(beforeData, afterData, sourceCollection)) return { skipped: true };
  const paymentId = String(context?.params?.paymentId || "").trim();
  const status = norm(afterData.payment_status || afterData.status) || "updated";
  const amountVal = Number(afterData.amount ?? afterData.order_amount ?? 0);
  const amountPart = Number.isFinite(amountVal) && amountVal > 0 ? `₹${amountVal}` : "Payment";
  const planPart = sanitizeAlertText(afterData.plan_name || afterData.plan_tier || afterData.product_id || "", 40);
  const body = [amountPart, planPart, `Status: ${status}`].filter(Boolean).join(" • ");
  return sendAdminAlert(deps, {
    type: "admin_payment",
    category: sourceCollection,
    title: sourceCollection === "manual_payments" ? "Manual Payment Proof Submitted" : "Payment Update",
    body,
    route: "monetization",
    entityId: paymentId,
  });
}

// 10. Agent Cashout Requests (`agent_cashout_requests`)
async function handleNotifyAgentCashout(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!transitionedInto(beforeData, afterData, PENDING_STATUSES)) return { skipped: true };
  const reqId = String(context?.params?.requestId || "").trim();
  const amountVal = Number(afterData.amount ?? 0);
  const amountLabel = Number.isFinite(amountVal) && amountVal > 0 ? `₹${amountVal}` : "Withdrawal";
  return sendAdminAlert(deps, {
    type: "admin_agent_cashout",
    title: "Agent Cashout Request",
    body: `${amountLabel} payout request awaiting admin review.`,
    route: "agents",
    entityId: reqId,
  });
}

// 11. Account Deletion / Re-Registration Requests (`admin_approval_requests`)
async function handleNotifyAdminApprovalRequest(deps, change, context) {
  const beforeData = change?.before?.exists ? change.before.data() : null;
  const afterData = change?.after?.exists ? change.after.data() : null;
  if (!transitionedInto(beforeData, afterData, PENDING_STATUSES)) return { skipped: true };
  const reqId = String(context?.params?.requestId || "").trim();
  const reqType = sanitizeAlertText(
    afterData.request_type || afterData.type || "Account deletion / re-registration",
    60
  );
  return sendAdminAlert(deps, {
    type: "admin_approval_request",
    title: "Admin Approval Request",
    body: `Pending request: ${reqType}`,
    route: "moderation_requests_logs",
    entityId: reqId,
  });
}

module.exports = {
  sanitizeAlertText,
  buildAdminAlertPayload,
  sendAdminAlert,
  shouldNotifySupportMessage,
  shouldNotifyDirectCall,
  isPendingAgentDoc,
  shouldNotifyPayment,
  handleNotifySupportMessage,
  handleNotifyDirectCall,
  handleNotifyReport,
  handleNotifySupportTicket,
  handleNotifyTharavaduChange,
  handleNotifyChangeRequest,
  handleNotifyPendingFtMember,
  handleNotifyAgentApplication,
  handleNotifyPayment,
  handleNotifyAgentCashout,
  handleNotifyAdminApprovalRequest,
};
