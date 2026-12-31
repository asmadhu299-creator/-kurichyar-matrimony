const functions = require("firebase-functions");
const admin = require("firebase-admin");
const cors = require("cors")({ origin: true });
const crypto = require("crypto");
const nodemailer = require("nodemailer");
const { onRequest: onRequestV2 } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();
const auth = admin.auth();
const { syncPublicProfile, resolveSourceId } = require("./public_profiles");
exports.syncPublicProfile = functions.firestore.document("kurichiyar_profiles/{profileId}")
  .onWrite((change, context) => syncPublicProfile(db, context.params.profileId));
const { handleNotifyAdminPendingReview } = require("./admin_pending_review");
exports.notifyAdminPendingReview = functions.firestore.document("kurichiyar_profiles/{profileId}")
  .onWrite((change, context) => handleNotifyAdminPendingReview({ db, auth, admin }, change, context));
const { handleNotifyCommunityPost } = require("./community_notifications");
exports.notifyCommunityPost = functions.firestore.document("community_posts/{postId}")
  .onWrite((change, context) => handleNotifyCommunityPost({ db, auth, admin }, change, context));
const {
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
} = require("./admin_alerts");
const adminDeps = { db, auth, admin };
exports.notifyAdminSupportMessage = functions.firestore.document("support_messages/{messageId}")
  .onCreate((snap, context) => handleNotifySupportMessage(adminDeps, snap, context));
exports.notifyAdminDirectCall = functions.firestore.document("direct_calls/{callId}")
  .onWrite((change, context) => handleNotifyDirectCall(adminDeps, change, context));
exports.notifyAdminKurichiyarReport = functions.firestore.document("kurichiyar_reports/{reportId}")
  .onCreate((snap, context) => handleNotifyReport(adminDeps, snap, context, "kurichiyar_reports"));
exports.notifyAdminGeneralReport = functions.firestore.document("reports/{reportId}")
  .onCreate((snap, context) => handleNotifyReport(adminDeps, snap, context, "reports"));
exports.notifyAdminPostReport = functions.firestore.document("post_reports/{reportId}")
  .onCreate((snap, context) => handleNotifyReport(adminDeps, snap, context, "post_reports"));
exports.notifyAdminGroupMessageReport = functions.firestore.document("group_message_reports/{reportId}")
  .onCreate((snap, context) => handleNotifyReport(adminDeps, snap, context, "group_message_reports"));
exports.notifyAdminStatusReport = functions.firestore.document("status_reports/{reportId}")
  .onCreate((snap, context) => handleNotifyReport(adminDeps, snap, context, "status_reports"));
exports.notifyAdminSupportTicket = functions.firestore.document("support_tickets/{ticketId}")
  .onCreate((snap, context) => handleNotifySupportTicket(adminDeps, snap, context));
exports.notifyAdminTharavaduChange = functions.firestore.document("tharavadu_change_requests/{requestId}")
  .onWrite((change, context) => handleNotifyTharavaduChange(adminDeps, change, context));
exports.notifyAdminFamilyChange = functions.firestore.document("family_change_requests/{requestId}")
  .onWrite((change, context) => handleNotifyChangeRequest(adminDeps, change, context, "family_change_requests"));
exports.notifyAdminProfileChange = functions.firestore.document("profile_change_requests/{requestId}")
  .onWrite((change, context) => handleNotifyChangeRequest(adminDeps, change, context, "profile_change_requests"));
exports.notifyAdminPendingFtMember = functions.firestore.document("ft_members/{memberId}")
  .onWrite((change, context) => handleNotifyPendingFtMember(adminDeps, change, context));
exports.notifyAdminAgentApplication = functions.firestore.document("agents/{agentId}")
  .onWrite((change, context) => handleNotifyAgentApplication(adminDeps, change, context));
exports.notifyAdminUserPayment = functions.firestore.document("user_payments/{paymentId}")
  .onWrite((change, context) => handleNotifyPayment(adminDeps, change, context, "user_payments"));
exports.notifyAdminPayment = functions.firestore.document("payments/{paymentId}")
  .onWrite((change, context) => handleNotifyPayment(adminDeps, change, context, "payments"));
exports.notifyAdminManualPayment = functions.firestore.document("manual_payments/{paymentId}")
  .onWrite((change, context) => handleNotifyPayment(adminDeps, change, context, "manual_payments"));
exports.notifyAdminAgentCashout = functions.firestore.document("agent_cashout_requests/{requestId}")
  .onWrite((change, context) => handleNotifyAgentCashout(adminDeps, change, context));
exports.notifyAdminApprovalRequest = functions.firestore.document("admin_approval_requests/{requestId}")
  .onWrite((change, context) => handleNotifyAdminApprovalRequest(adminDeps, change, context));
const { sendMemberNotification } = require("./member_notifications");
const {
  notifyMemberInAppAndPush,
  redactSensitiveText,
} = require("./member_push_helper");
exports.sendMemberNotification = functions.https.onRequest((req, res) =>
  cors(req, res, () => sendMemberNotification({ db, auth, admin }, req, res)));
if (process.env.SKIP_ASK_KURICHIYAR_AI !== "true") {
  const GEMINI_API_KEY = defineSecret("GEMINI_API_KEY");
  const { createAskKurichiyarAi } = require("./ask_kurichiyar_ai");
  exports.askKurichiyarAi = createAskKurichiyarAi({
    admin,
    db,
    auth,
    onRequest: onRequestV2,
    secret: GEMINI_API_KEY,
  });
}

const GMAIL_APP_PASS = defineSecret("GMAIL_APP_PASS");

function createOtpTransporter() {
  const user = (process.env.GMAIL_USER || "").trim();
  let rawPass = "";
  try {
    const secretVal = GMAIL_APP_PASS.value();
    if (secretVal) {
      rawPass = String(secretVal);
    }
  } catch (_) {}
  const pass = (rawPass || process.env.GMAIL_APP_PASS || "").replace(/\s+/g, "");
  console.log("[sendEmailOtp] SMTP config check:", { hasUser: Boolean(user), hasPass: Boolean(pass) });
  if (!user || !pass) {
    return null;
  }
  return {
    user,
    transporter: nodemailer.createTransport({
      host: "smtp.gmail.com",
      port: 465,
      secure: true,
      auth: { user, pass },
    }),
  };
}

// Official Pricing Catalog (Authoritative Backend Source of Truth)
const OFFICIAL_PRICE_CATALOG = {
  "FAMILY_TREE": 51.0,
  "LIFETIME_ACCESS": 51.0,
  "CONTACT_UNLOCK": 49.0,
  "PREMIUM_GOLD": 250.0,
  "PREMIUM_DIAMOND": 450.0,
  "PREMIUM_PLATINUM": 799.0,
  "LIFETIME_PLAN": 1499.0,
  "STEALTH_MODE": 200.0,
  "COIN_SLOT": 200.0,
  "MEMBERSHIP": 29.0,
  "COMPATIBILITY_PASS": 25.0,
  "GUEST_PASS": 99.0
};

const SUBSCRIPTION_PRODUCTS = Object.freeze({
  gold: { priceKey: "VIP_TIER1_PRICE", fallback: 250.0, tierId: "gold", durationMonths: 3 },
  diamond: { priceKey: "VIP_TIER2_PRICE", fallback: 450.0, tierId: "diamond", durationMonths: 6 },
  platinum: { priceKey: "VIP_TIER3_PRICE", fallback: 799.0, tierId: "platinum", durationMonths: 12 },
  stealth: { priceKey: null, fallback: 200.0, tierId: "stealth", durationMonths: 3 },
  lifetime: { priceKey: null, fallback: 1499.0, tierId: "lifetime", durationMonths: 0, lifetime: true },
});

const NON_SUBSCRIPTION_PRODUCTS = Object.freeze({
  family_tree: { amount: OFFICIAL_PRICE_CATALOG.FAMILY_TREE, purpose: "family_tree" },
  lifetime_access: { amount: OFFICIAL_PRICE_CATALOG.LIFETIME_ACCESS, purpose: "lifetime_access" },
  kinship_scan: { amount: OFFICIAL_PRICE_CATALOG.LIFETIME_ACCESS, purpose: "kinship_scan" },
  coin_slot: { amount: OFFICIAL_PRICE_CATALOG.COIN_SLOT, purpose: "coin_slot" },
  membership: { amount: OFFICIAL_PRICE_CATALOG.MEMBERSHIP, purpose: "membership" },
  compatibility_pass: { amount: OFFICIAL_PRICE_CATALOG.COMPATIBILITY_PASS, purpose: "compatibility_pass" },
  guest_pass: { amount: OFFICIAL_PRICE_CATALOG.GUEST_PASS, purpose: "guest_pass" },
});

/**
 * Normalizes clan category to standardized token: "BANDHU" or "PANTHI".
 */
function normalizeCategory(category) {
  if (!category) return "";
  const str = String(category).trim().toLowerCase();
  if (str.includes("bandhu") || str.includes("ബന്ധു")) {
    return "BANDHU";
  }
  if (str.includes("panthi") || str.includes("pandi") || str.includes("പന്തി")) {
    return "PANTHI";
  }
  return str.toUpperCase();
}

/**
 * Masks phone number securely for client consumption.
 * Example: "+91 86*****5174"
 */
function maskPhoneNumber(phone) {
  if (!phone || typeof phone !== "string") return "നമ്പർ ലഭ്യമല്ല";
  const clean = phone.replace(/\D/g, "");
  if (clean.length >= 10) {
    const firstTwo = clean.substring(clean.length - 10, clean.length - 8);
    const lastFour = clean.substring(clean.length - 4);
    return `+91 ${firstTwo}*****${lastFour}`;
  } else if (clean.length >= 4) {
    const lastFour = clean.substring(clean.length - 4);
    return `+91 ******${lastFour}`;
  }
  return "+91 **********";
}

function cashfreeEnvironment() {
  const raw = String(process.env.CASHFREE_ENVIRONMENT || "SANDBOX").trim().toUpperCase();
  return raw === "PRODUCTION" || raw === "PROD" ? "PRODUCTION" : "SANDBOX";
}

function extractBearerToken(authorizationHeader) {
  return String(authorizationHeader || "").replace(/^Bearer\s+/i, "").trim();
}

const USER_PAYMENT_WEBHOOK_PRODUCTS = new Set([
  "contact_unlock",
  "registration_fee",
  "coin_slot",
  "membership",
]);

function cashfreeApiBase() {
  return cashfreeEnvironment() === "PRODUCTION"
    ? "https://api.cashfree.com/pg"
    : "https://sandbox.cashfree.com/pg";
}

function cashfreeOrderPriceToPaise(value) {
  const amount = Number(value);
  return Number.isFinite(amount) ? Math.round(amount * 100) : -1;
}

function addCalendarMonths(value, months) {
  const date = new Date(value);
  const day = date.getDate();
  date.setDate(1);
  date.setMonth(date.getMonth() + months);
  const lastDay = new Date(date.getFullYear(), date.getMonth() + 1, 0).getDate();
  date.setDate(Math.min(day, lastDay));
  return date;
}

function normalizedEmailUid(decodedToken) {
  const email = typeof decodedToken.email === "string"
    ? decodedToken.email.trim().toLowerCase()
    : "";
  return email.includes("@") ? email : decodedToken.uid;
}

function hasStrictApprovedConsent(data) {
  return data?.is_approved === true &&
    String(data?.approval_status || "").trim().toLowerCase() === "approved" &&
    data?.waiting_consent_accepted === true &&
    data?.is_deleted !== true &&
    data?.is_blocked !== true &&
    data?.is_banned !== true &&
    data?.is_rejected !== true;
}

async function configuredSubscriptionPrice(product) {
  if (!product.priceKey) return product.fallback;
  const byKey = await db.collection("system_settings").doc(product.priceKey).get();
  const snap = byKey.exists ? null : await db.collection("system_settings")
    .where("config_key", "==", product.priceKey)
    .limit(1)
    .get();
  const row = byKey.data() || snap?.docs[0]?.data();
  const configured = Number(row?.config_value ?? row?.value);
  return Number.isFinite(configured) && configured > 0 ? configured : product.fallback;
}

// Creates orders from a fixed server-side product catalog. The caller can send
// a product id, but cannot supply an amount, currency, owner, duration, or tier.
exports.createCashfreeOrder = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") return res.status(405).json({ error: "METHOD_NOT_ALLOWED" });
      const token = extractBearerToken(req.headers.authorization);
      if (!token) return res.status(401).json({ error: "AUTH_REQUIRED" });
      const decoded = await auth.verifyIdToken(token);
      const callerUid = decoded.uid;
      const emailUid = normalizedEmailUid(decoded);
      const productId = String(req.body?.product_id || "").trim().toLowerCase();
      if (productId === "contact_unlock") {
        return res.status(410).json({ error: "CONTACT_UNLOCK_RETIRED", message: "Contact access is included with an active Premium plan." });
      }
      const subscriptionProduct = SUBSCRIPTION_PRODUCTS[productId];
      const otherProduct = NON_SUBSCRIPTION_PRODUCTS[productId];
      const registrationFeeProduct = productId === "registration_fee";
      if (!subscriptionProduct && !otherProduct && !registrationFeeProduct) {
        return res.status(400).json({ error: "UNKNOWN_PRODUCT" });
      }

      const appId = String(process.env.CASHFREE_APP_ID || "").trim();
      const secret = String(process.env.CASHFREE_SECRET_KEY || "").trim();
      if (!appId || !secret) return res.status(503).json({ error: "PAYMENTS_NOT_CONFIGURED" });

      let registrationFee = null;
      if (registrationFeeProduct) {
        const profile = (await db.collection("kurichiyar_profiles").doc(callerUid).get()).data() ||
          (await db.collection("kurichiyar_profiles").doc(emailUid).get()).data() || {};
        const gender = String(profile.gender || "").toLowerCase();
        if (gender !== "male" && gender !== "female") {
          return res.status(409).json({ error: "REGISTRATION_PROFILE_REQUIRED" });
        }
        const fee = await db.collection("registration_fee_settings")
          .where("gender", "==", gender)
          .limit(1)
          .get();
        registrationFee = Number(fee.docs[0]?.data()?.fee_amount);
        if (!Number.isFinite(registrationFee) || registrationFee <= 0) {
          return res.status(409).json({ error: "REGISTRATION_FEE_NOT_CONFIGURED" });
        }
      }
      const price = subscriptionProduct
        ? await configuredSubscriptionPrice(subscriptionProduct)
        : (registrationFeeProduct ? registrationFee : otherProduct.amount);
      const purpose = subscriptionProduct ? productId :
        (registrationFeeProduct ? "registration_fee" : otherProduct.purpose);
      const tierId = subscriptionProduct?.tierId ||
        (productId === "guest_pass" ? "guest_pass" :
          productId === "compatibility_pass" ? "compatibility_pass" : null);
      const durationMonths = subscriptionProduct?.durationMonths ??
        (productId === "guest_pass" || productId === "compatibility_pass" ? 12 : 0);
      const isLifetime = subscriptionProduct?.lifetime === true;
      const userProfile = (await db.collection("kurichiyar_profiles").doc(callerUid).get()).data() ||
        (await db.collection("kurichiyar_profiles").doc(emailUid).get()).data() || {};

      let email = typeof decoded.email === "string" ? decoded.email.trim().toLowerCase() : "";
      if (!email && userProfile.email) {
        email = String(userProfile.email).trim().toLowerCase();
      }
      if (!email && userProfile.email_uid && String(userProfile.email_uid).includes("@")) {
        email = String(userProfile.email_uid).trim().toLowerCase();
      }
      if (!email && String(req.body?.customer_email || "").includes("@")) {
        email = String(req.body.customer_email).trim().toLowerCase();
      }
      if (!email && emailUid.includes("@")) {
        email = emailUid;
      }
      if (!email) {
        email = `${callerUid.replace(/[^a-zA-Z0-9]/g, "")}@kurichiyarmatrimony.app`;
      }

      const existing = await db.collection("cashfree_orders")
        .where("email_uid", "==", emailUid)
        .limit(25)
        .get();
      const nowMs = Date.now();
      for (const doc of existing.docs) {
        const order = doc.data();
        if (order.product_id !== productId || order.status !== "PENDING") continue;
        const createdMs = order.created_at?.toMillis?.() || 0;
        if (createdMs && nowMs - createdMs < 15 * 60 * 1000) {
          return res.status(200).json({
            order_id: doc.id,
            payment_session_id: order.payment_session_id,
            order_amount: order.amount_inr,
            enforced_amount: order.amount_inr,
            order_currency: "INR",
            environment: cashfreeEnvironment(),
          });
        }
        await doc.ref.set({ status: "EXPIRED", updated_at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
      }

      if (subscriptionProduct) {
        const entitlement = (await db.collection("subscription_entitlements").doc(emailUid).get()).data();
        const active = entitlement?.payment_verified === true &&
          entitlement?.verified_by === "SERVER_PAYMENT_VERIFIER" &&
          (entitlement?.is_lifetime_paid === true ||
           (entitlement?.status === "active" && entitlement?.expires_at?.toDate?.() > new Date()));
        if (active && String(entitlement?.tier_id || "").toLowerCase() === tierId) {
          return res.status(409).json({ error: "PLAN_ALREADY_ACTIVE" });
        }
      }

      const proposedOrderId = `KYM_${crypto.randomBytes(16).toString("hex")}`;
      const lockId = crypto.createHash("sha256").update(`${emailUid}:${productId}`).digest("hex");
      const lockRef = db.collection("cashfree_order_locks").doc(lockId);
      const orderExpiry = new Date(Date.now() + 15 * 60 * 1000).toISOString();
      const reservation = await db.runTransaction(async (transaction) => {
        const lockSnap = await transaction.get(lockRef);
        const lock = lockSnap.data() || {};
        const lockExpires = lock.expires_at?.toDate?.();
        if ((lock.status === "CREATING" || lock.status === "PENDING") &&
            lockExpires && lockExpires > new Date()) {
          return { active: true, orderId: lock.order_id };
        }
        transaction.set(lockRef, {
          caller_uid: callerUid,
          email_uid: emailUid,
          product_id: productId,
          order_id: proposedOrderId,
          status: "CREATING",
          created_at: admin.firestore.FieldValue.serverTimestamp(),
          expires_at: admin.firestore.Timestamp.fromDate(new Date(orderExpiry)),
        });
        return { active: false, orderId: proposedOrderId };
      });
      if (reservation.active) {
        const existingOrder = reservation.orderId
          ? await db.collection("cashfree_orders").doc(reservation.orderId).get()
          : null;
        const activeData = existingOrder?.data();
        if (existingOrder?.exists && activeData?.payment_session_id) {
          return res.status(200).json({
            order_id: existingOrder.id,
            payment_session_id: activeData.payment_session_id,
            order_amount: activeData.amount_inr,
            enforced_amount: activeData.amount_inr,
            order_currency: "INR",
            environment: cashfreeEnvironment(),
          });
        }
        return res.status(409).json({ error: "ORDER_IN_PROGRESS" });
      }

      // Cashfree customer_id must contain alphanumeric, '_', and '-' ONLY.
      // Replaces '@' and '.' with '_' and removes any other symbols.
      const rawCustomerId = String(req.body?.customer_id || callerUid || emailUid).trim();
      const safeCustomerId = rawCustomerId
        .replace(/@/g, "_")
        .replace(/\./g, "_")
        .replace(/[^a-zA-Z0-9_-]/g, "_")
        .slice(0, 48) || `cust_${Date.now()}`;

      const rawPhone = String(req.body?.customer_phone || userProfile.phone || userProfile.guardian_phone || "9999999999");
      const cleanPhoneDigits = rawPhone.replace(/\D/g, "");
      const safeCustomerPhone = cleanPhoneDigits.length >= 10
        ? cleanPhoneDigits.slice(-10)
        : "9999999999";

      const safeCustomerName = String(
        req.body?.customer_name || userProfile.name || "Community Member"
      ).trim().slice(0, 100);

      const orderId = proposedOrderId;
      const orderBody = {
        order_id: orderId,
        order_amount: price,
        order_currency: "INR",
        order_expiry_time: orderExpiry,
        customer_details: {
          customer_id: safeCustomerId,
          customer_phone: safeCustomerPhone,
          customer_email: email,
          customer_name: safeCustomerName,
        },
      };
      const response = await fetch(`${cashfreeApiBase()}/orders`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-api-version": "2023-08-01",
          "x-client-id": appId,
          "x-client-secret": secret,
          "x-idempotency-key": crypto.randomUUID(),
        },
        body: JSON.stringify(orderBody),
      });
      const cashfree = await response.json().catch(() => ({}));
      if (!response.ok || !cashfree.payment_session_id) {
        console.error(
          "[createCashfreeOrder] Cashfree order creation failed",
          "HTTP Status:", response.status,
          "Cashfree Error:", JSON.stringify(cashfree)
        );
        await lockRef.set({
          status: "FAILED",
          error_detail: cashfree?.message || "Cashfree order creation rejected",
          updated_at: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });
        return res.status(502).json({
          error: "ORDER_CREATION_FAILED",
          status_code: response.status,
          message: cashfree?.message || "Cashfree order rejected by gateway"
        });
      }

      await db.collection("cashfree_orders").doc(orderId).create({
        order_id: orderId,
        caller_uid: callerUid,
        email_uid: emailUid,
        product_id: productId,
        purpose,
        tier_id: tierId,
        amount_inr: price,
        currency: "INR",
        duration_months: durationMonths,
        is_lifetime_paid: isLifetime,
        payment_session_id: cashfree.payment_session_id,
        status: "PENDING",
        created_at: admin.firestore.FieldValue.serverTimestamp(),
        expires_at: admin.firestore.Timestamp.fromDate(new Date(orderExpiry)),
      });
      await lockRef.set({
        status: "PENDING",
        payment_session_id: cashfree.payment_session_id,
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });

      return res.status(201).json({
        order_id: orderId,
        payment_session_id: cashfree.payment_session_id,
        order_amount: price,
        enforced_amount: price,
        order_currency: "INR",
        environment: cashfreeEnvironment(),
      });
    } catch (error) {
      console.error("[createCashfreeOrder] Request failed", error?.message || "unknown");
      return res.status(500).json({ error: "ORDER_CREATION_FAILED" });
    }
  });
});

exports.verifyCashfreeOrder = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") return res.status(405).json({ error: "METHOD_NOT_ALLOWED" });
      const token = extractBearerToken(req.headers.authorization);
      if (!token) return res.status(401).json({ error: "AUTH_REQUIRED" });
      const decoded = await auth.verifyIdToken(token);
      const orderId = String(req.body?.order_id || "").trim();
      if (!orderId) return res.status(400).json({ error: "ORDER_ID_REQUIRED" });
      const snap = await db.collection("cashfree_orders").doc(orderId).get();
      if (!snap.exists) return res.status(404).json({ error: "ORDER_NOT_FOUND" });
      const order = snap.data();
      if (order.caller_uid !== decoded.uid && order.email_uid !== normalizedEmailUid(decoded)) {
        return res.status(403).json({ error: "ORDER_OWNER_MISMATCH" });
      }
      const paid = order.status === "PAID" && order.webhook_verified === true;
      return res.status(200).json({
        success: paid,
        isPaid: paid,
        status: order.status,
        order_id: orderId,
      });
    } catch (_) {
      return res.status(401).json({ error: "ORDER_VERIFICATION_FAILED" });
    }
  });
});

// Cashfree signs timestamp + raw request bytes with the webhook secret (HMAC-SHA256/base64).
exports.cashfreeWebhook = functions.https.onRequest(async (req, res) => {
  try {
    if (req.method !== "POST") return res.status(405).send("method not allowed");
    const signature = String(req.headers["x-webhook-signature"] || "");
    const timestamp = String(req.headers["x-webhook-timestamp"] || "");
    const secret = String(process.env.CASHFREE_WEBHOOK_SECRET || "");
    const rawBody = Buffer.isBuffer(req.rawBody) ? req.rawBody : Buffer.from("");
    if (!signature || !timestamp || !secret || rawBody.length === 0) {
      return res.status(401).send("invalid webhook signature");
    }
    const expected = crypto.createHmac("sha256", secret)
      .update(Buffer.concat([Buffer.from(timestamp), rawBody]))
      .digest("base64");
    const expectedBytes = Buffer.from(expected);
    const receivedBytes = Buffer.from(signature);
    if (expectedBytes.length !== receivedBytes.length ||
        !crypto.timingSafeEqual(expectedBytes, receivedBytes)) {
      return res.status(401).send("invalid webhook signature");
    }

    const event = JSON.parse(rawBody.toString("utf8"));
    const order = event?.data?.order || {};
    const payment = event?.data?.payment || {};
    const orderId = String(order.order_id || "");
    const paymentId = String(payment.cf_payment_id || "");
    if (!orderId || !paymentId) return res.status(400).send("missing order or payment id");
    const paymentStatus = String(payment.payment_status || "").toUpperCase();
    const orderAmountPaise = cashfreeOrderPriceToPaise(order.order_amount);
    const paymentAmountPaise = cashfreeOrderPriceToPaise(payment.payment_amount);
    const currency = String(order.order_currency || "").toUpperCase();
    const paymentCurrency = String(payment.payment_currency || currency).toUpperCase();
    const orderRef = db.collection("cashfree_orders").doc(orderId);
    const eventId = crypto.createHash("sha256").update(rawBody).digest("hex");
    const eventRef = db.collection("cashfree_webhook_events").doc(eventId);

    let paidOrderInfo = null;
    const outcome = await db.runTransaction(async (transaction) => {
      const [orderSnap, eventSnap] = await Promise.all([
        transaction.get(orderRef),
        transaction.get(eventRef),
      ]);
      if (eventSnap.exists) return "DUPLICATE_EVENT";
      if (!orderSnap.exists) return "ORDER_NOT_FOUND";
      const expectedOrder = orderSnap.data();
      if (expectedOrder.status === "PAID") return "ORDER_ALREADY_PAID";
      const orderLockRef = db.collection("cashfree_order_locks").doc(
        crypto.createHash("sha256")
          .update(`${expectedOrder.email_uid}:${expectedOrder.product_id}`)
          .digest("hex"),
      );
      if (expectedOrder.status !== "PENDING" || expectedOrder.expires_at?.toDate?.() <= new Date()) {
        transaction.set(orderRef, { status: "EXPIRED", updated_at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
        transaction.set(orderLockRef, { status: "EXPIRED", updated_at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
        transaction.create(eventRef, { order_id: orderId, payment_id: paymentId, result: "EXPIRED_ORDER", received_at: admin.firestore.FieldValue.serverTimestamp() });
        return "EXPIRED_ORDER";
      }
      if (orderId !== expectedOrder.order_id ||
          orderAmountPaise !== cashfreeOrderPriceToPaise(expectedOrder.amount_inr) ||
          paymentAmountPaise !== cashfreeOrderPriceToPaise(expectedOrder.amount_inr) ||
          currency !== expectedOrder.currency || paymentCurrency !== expectedOrder.currency) {
        return "ORDER_MISMATCH";
      }
      if (paymentStatus !== "SUCCESS") {
        const terminal = paymentStatus === "FAILED" || paymentStatus === "USER_DROPPED";
        transaction.set(orderRef, {
          status: terminal ? "FAILED" : "PENDING",
          last_payment_status: paymentStatus,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
        if (terminal) {
          transaction.set(orderLockRef, { status: "FAILED", updated_at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
        }
        transaction.create(eventRef, { order_id: orderId, payment_id: paymentId, result: paymentStatus || "UNKNOWN", received_at: admin.firestore.FieldValue.serverTimestamp() });
        return terminal ? "PAYMENT_FAILED" : "PAYMENT_PENDING";
      }

      if (USER_PAYMENT_WEBHOOK_PRODUCTS.has(expectedOrder.product_id)) {
        transaction.set(db.collection("user_payments").doc(orderId), {
          user_id: expectedOrder.caller_uid,
          email_uid: expectedOrder.email_uid,
          order_id: orderId,
          payment_id: paymentId,
          purpose: expectedOrder.product_id,
          amount: expectedOrder.amount_inr,
          currency: "INR",
          status: "PAID",
          payment_status: "PAID",
          webhook_verified: true,
          verified_by: "SERVER_WEBHOOK",
          paid_at: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: true });
      }

      if (expectedOrder.tier_id) {
        const entitlementRef = db.collection("subscription_entitlements").doc(expectedOrder.email_uid);
        const isLifetime = expectedOrder.is_lifetime_paid === true;
        const expiresAt = isLifetime ? null : admin.firestore.Timestamp.fromDate(
          addCalendarMonths(new Date(), Number(expectedOrder.duration_months || 0)),
        );
        transaction.set(entitlementRef, {
          email_uid: expectedOrder.email_uid,
          tier_id: expectedOrder.tier_id,
          amount_inr: expectedOrder.amount_inr,
          status: "active",
          is_lifetime_paid: isLifetime,
          expires_at: expiresAt,
          payment_verified: true,
          verified_by: "SERVER_PAYMENT_VERIFIER",
          payment_id: paymentId,
          order_id: orderId,
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        }, { merge: false });
      }
      const productFeature = expectedOrder.product_id === "family_tree" ||
        expectedOrder.product_id === "lifetime_access" ? "family_tree" :
        expectedOrder.product_id === "kinship_scan" ? "kinship_scan" : null;
      if (productFeature) {
        transaction.set(
          db.collection("product_entitlements").doc(`${expectedOrder.email_uid}_${productFeature}`),
          {
            user_id: expectedOrder.caller_uid,
            email_uid: expectedOrder.email_uid,
            feature_id: productFeature,
            status: "active",
            is_lifetime_paid: true,
            payment_verified: true,
            verified_by: "SERVER_PAYMENT_VERIFIER",
            payment_id: paymentId,
            order_id: orderId,
            updated_at: admin.firestore.FieldValue.serverTimestamp(),
          },
          { merge: false },
        );
      }
      transaction.set(orderRef, {
        status: "PAID",
        payment_id: paymentId,
        payment_status: "SUCCESS",
        webhook_verified: true,
        paid_at: admin.firestore.FieldValue.serverTimestamp(),
        updated_at: admin.firestore.FieldValue.serverTimestamp(),
      }, { merge: true });
      transaction.set(orderLockRef, { status: "PAID", updated_at: admin.firestore.FieldValue.serverTimestamp() }, { merge: true });
      transaction.create(eventRef, { order_id: orderId, payment_id: paymentId, result: "PAID", received_at: admin.firestore.FieldValue.serverTimestamp() });
      paidOrderInfo = {
        caller_uid: expectedOrder.caller_uid,
        email_uid: expectedOrder.email_uid,
        product_id: expectedOrder.product_id,
        tier_id: expectedOrder.tier_id || null,
        amount_inr: expectedOrder.amount_inr,
        order_id: orderId,
      };
      return "PAID";
    });

    if (outcome === "PAID" && paidOrderInfo) {
      const planLabels = {
        gold: "Gold Membership",
        diamond: "Diamond Membership",
        platinum: "Platinum Membership",
        lifetime: "Lifetime Plan",
        contact_unlock: "Contact Unlock",
        registration_fee: "Registration Fee",
        coin_slot: "Coin Slot",
        membership: "Membership",
        guest_pass: "Guest Pass",
        family_tree: "Family Tree Access",
        lifetime_access: "Family Tree Access",
        kinship_scan: "Kinship Scan",
      };
      const productKey = String(paidOrderInfo.tier_id || paidOrderInfo.product_id || "").toLowerCase();
      const planName = planLabels[productKey] || "Payment";
      const safeOrderId = String(paidOrderInfo.order_id || "").trim();
      const amount = Number(paidOrderInfo.amount_inr || 0);
      await notifyMemberInAppAndPush({
        db,
        auth,
        admin,
        recipientUid: paidOrderInfo.caller_uid || paidOrderInfo.email_uid,
        candidateIds: [paidOrderInfo.caller_uid, paidOrderInfo.email_uid],
        type: "payment_success",
        title: "പേയ്‌മെന്റ് വിജയകരമായി പൂർത്തിയായി!",
        body: `${planName} (₹${amount}) വിജയകരമായി സ്ഥിരീകരിച്ചു. ഓർഡർ: ${safeOrderId}`,
        data: {
          type: "payment_success",
          order_id: safeOrderId,
          product_id: productKey,
        },
      });
    }

    if (outcome === "DUPLICATE_EVENT" || outcome === "ORDER_ALREADY_PAID") {
      return res.status(409).send("duplicate payment event");
    }
    if (outcome === "ORDER_NOT_FOUND" || outcome === "ORDER_MISMATCH") {
      return res.status(400).send("order verification failed");
    }
    return res.status(200).send(outcome);
  } catch (error) {
    console.error("[cashfreeWebhook] Verification failed", error?.message || "unknown");
    return res.status(400).send("webhook rejected");
  }
});

// Admin-only Cashfree refund endpoint. Keeps API credentials strictly server-side.
exports.refundCashfreeOrder = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") return res.status(405).json({ error: "METHOD_NOT_ALLOWED" });
      const token = extractBearerToken(req.headers.authorization);
      if (!token) return res.status(401).json({ error: "AUTH_REQUIRED" });
      let decoded;
      try {
        decoded = await auth.verifyIdToken(token);
      } catch (_) {
        return res.status(401).json({ error: "AUTH_REQUIRED" });
      }
      const userRecord = await auth.getUser(decoded.uid);
      const isAdmin = await verifyAdminPrivileges(userRecord, decoded.uid);
      if (!isAdmin) return res.status(403).json({ error: "ADMIN_REQUIRED" });

      const appId = String(process.env.CASHFREE_APP_ID || "").trim();
      const secret = String(process.env.CASHFREE_SECRET_KEY || "").trim();
      if (!appId || !secret) return res.status(503).json({ error: "PAYMENTS_NOT_CONFIGURED" });

      const orderId = String(req.body?.order_id || "").trim();
      const refundAmount = Number(req.body?.refund_amount);
      const refundNote = String(req.body?.refund_note || "Admin requested refund").trim().slice(0, 200);
      if (!orderId) return res.status(400).json({ error: "ORDER_ID_REQUIRED" });
      if (!Number.isFinite(refundAmount) || refundAmount <= 0) {
        return res.status(400).json({ error: "INVALID_REFUND_AMOUNT" });
      }

      const orderSnap = await db.collection("cashfree_orders").doc(orderId).get();
      if (orderSnap.exists) {
        const orderAmount = Number(orderSnap.data()?.amount_inr);
        if (Number.isFinite(orderAmount) && refundAmount > orderAmount) {
          return res.status(400).json({ error: "REFUND_EXCEEDS_ORDER_AMOUNT" });
        }
      }

      const refundId = `refund_${orderId}_${Date.now()}`
        .replace(/[^a-zA-Z0-9_-]/g, "_")
        .slice(0, 40);
      const response = await fetch(`${cashfreeApiBase()}/orders/${encodeURIComponent(orderId)}/refunds`, {
        method: "POST",
        headers: {
          "Content-Type": "application/json",
          "x-api-version": "2023-08-01",
          "x-client-id": appId,
          "x-client-secret": secret,
          "x-idempotency-key": crypto.randomUUID(),
        },
        body: JSON.stringify({
          refund_amount: refundAmount,
          refund_id: refundId,
          refund_note: refundNote,
        }),
      });
      const cashfree = await response.json().catch(() => ({}));
      if (!response.ok) {
        console.error(
          "[refundCashfreeOrder] Cashfree refund failed",
          "HTTP Status:", response.status,
          "Cashfree Error:", JSON.stringify(cashfree)
        );
        return res.status(502).json({
          error: "REFUND_FAILED",
          status_code: response.status,
          message: cashfree?.message || "Refund rejected by gateway",
        });
      }

      await db.collection("cashfree_refunds").doc(refundId).set({
        refund_id: refundId,
        order_id: orderId,
        refund_amount: refundAmount,
        refund_note: refundNote,
        requested_by_uid: decoded.uid,
        cashfree_status: cashfree?.refund_status || "PENDING",
        cf_refund_id: cashfree?.cf_refund_id || null,
        environment: cashfreeEnvironment(),
        created_at: admin.firestore.FieldValue.serverTimestamp(),
      });

      return res.status(200).json({
        success: true,
        refund_id: refundId,
        order_id: orderId,
        refund_amount: refundAmount,
        refund_status: cashfree?.refund_status || "PENDING",
        environment: cashfreeEnvironment(),
      });
    } catch (error) {
      console.error("[refundCashfreeOrder] Request failed", error?.message || "unknown");
      return res.status(500).json({ error: "REFUND_FAILED" });
    }
  });
});

/**
 * Validates if the authenticated user has App Admin privileges.
 */
async function verifyAdminPrivileges(userRecord, uid) {
  if (userRecord?.customClaims?.admin === true) return true;
  const email = userRecord?.emailVerified === true
    ? String(userRecord.email || "").trim().toLowerCase() : "";
  if (email === "kurichar8@gmail.com" || email === "matimonykuchiyar@gmail.com") return true;
  for (const id of [...new Set([uid, email].filter(Boolean))]) {
    const profile = await db.collection("kurichiyar_profiles").doc(id).get();
    if (profile.exists && ["admin", "super_admin"].includes(profile.data().role)) return true;
  }
  return false;
}

// ============================================================================
// 1. SECURE THARAVADU / KINSHIP EXOGAMY VALIDATION
// ============================================================================
exports.validateTharavaduExogamy = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const data = req.method === "POST" ? req.body : req.query;
      const {
        fatherCategory,
        motherCategory,
        motherTharavaduA,
        motherTharavaduB,
        motherClanIdA,
        motherClanIdB
      } = data;

      const fCat = normalizeCategory(fatherCategory);
      const mCat = normalizeCategory(motherCategory);

      // Check Sibling Tharavadu (സഹോദര തറവാട്) prohibition
      if (motherClanIdA && motherClanIdB && Number(motherClanIdA) > 0 && Number(motherClanIdA) === Number(motherClanIdB)) {
        return res.status(200).json({
          success: true,
          isValid: false,
          reason: "SAME_MOTHER_CLAN",
          message: "സഹോദര തറവാടുകൾ തമ്മിൽ വിവാഹം അനുവദനീയമല്ല (Same Mother Clan)."
        });
      }

      if (motherTharavaduA && motherTharavaduB) {
        const cleanA = String(motherTharavaduA).trim().toLowerCase();
        const cleanB = String(motherTharavaduB).trim().toLowerCase();
        if (cleanA.length > 0 && cleanA === cleanB) {
          return res.status(200).json({
            success: true,
            isValid: false,
            reason: "SAME_MOTHER_THARAVADU",
            message: "അമ്മയുടെ തറവാട് ഒന്നായതിനാൽ വിവാഹബന്ധം അനുവദനീയമല്ല."
          });
        }
      }

      // Check Category rules
      if (fCat && mCat) {
        // Invalid combinations
        if (fCat === "BANDHU" && mCat === "BANDHU") {
          return res.status(200).json({
            success: true,
            isValid: false,
            reason: "BANDHU_BANDHU_RESTRICTED",
            message: "അനുവദനീയമല്ല: ബന്ധു-ബന്ധു വിവാഹം പാടില്ല."
          });
        }
        if (fCat === "PANTHI" && mCat === "PANTHI") {
          return res.status(200).json({
            success: true,
            isValid: false,
            reason: "PANTHI_PANTHI_RESTRICTED",
            message: "അനുവദനീയമല്ല: പന്തി-പന്തി വിവാഹം പാടില്ല."
          });
        }

        // Cross combinations accepted
        if ((fCat === "BANDHU" && mCat === "PANTHI") || (fCat === "PANTHI" && mCat === "BANDHU")) {
          return res.status(200).json({
            success: true,
            isValid: true,
            reason: "VALID_EXOGAMY",
            message: "സാധുവായ കോമ്പിനേഷൻ: വിവാഹബന്ധം അനുവദനീയമാണ്."
          });
        }
      }

      return res.status(200).json({
        success: true,
        isValid: true,
        reason: "COMPATIBLE",
        message: "പൊരുത്തം പരിശോധിച്ചു: നിയന്ത്രണങ്ങൾ ഒന്നും കണ്ടെത്തിയില്ല."
      });
    } catch (error) {
      console.error("[validateTharavaduExogamy] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 2. SECURE CONTACT UNLOCK (Server-Side Verification & Phone Masking)
// ============================================================================
exports.unlockContact = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const authHeader = req.headers.authorization || "";
      if (!authHeader.startsWith("Bearer ")) {
        return res.status(401).json({ success: false, error: "Missing or invalid authorization token" });
      }

      const idToken = authHeader.split("Bearer ")[1];
      const decodedToken = await auth.verifyIdToken(idToken);
      if (decodedToken.email && decodedToken.email_verified !== true) {
        return res.status(401).json({ success: false, error: "EMAIL_NOT_VERIFIED" });
      }
      const callerUid = decodedToken.uid;
      const canonicalUid = typeof decodedToken.email === "string"
        ? decodedToken.email.trim().toLowerCase()
        : callerUid;

      const { targetUserId, paymentId } = req.body || {};
      if (!targetUserId) {
        return res.status(400).json({ success: false, error: "targetUserId is required" });
      }

      const callerProfile = await db.collection("kurichiyar_profiles").doc(canonicalUid).get();
      if (!callerProfile.exists || !hasStrictApprovedConsent(callerProfile.data())) {
        return res.status(403).json({ success: false, error: "APPROVAL_AND_CONSENT_REQUIRED" });
      }
      const targetSourceId = await resolveSourceId(db, targetUserId);
      if (!targetSourceId) return res.status(400).json({ success: false, error: "INVALID_TARGET" });
      const requestedTarget = await db.collection("kurichiyar_profiles").doc(targetSourceId).get();
      if (!requestedTarget.exists || !hasStrictApprovedConsent(requestedTarget.data())) {
        return res.status(404).json({ success: false, error: "CONTACT_NOT_AVAILABLE" });
      }

      if (callerUid === targetSourceId || canonicalUid === targetSourceId) {
        const phone = requestedTarget.data()?.phone || requestedTarget.data()?.contactNumber || "";
        return res.status(200).json({
          success: true,
          unlocked: true,
          phoneNumber: phone,
          message: "Own profile contact number accessed."
        });
      }

      // 1. Check if caller already unlocked this target
      const unlockDocId = `${callerUid}_${targetUserId}`;
      const existingUnlock = await db.collection("unlocked_contacts").doc(unlockDocId).get();
      const legacyUnlock = targetSourceId !== targetUserId
        ? await db.collection("unlocked_contacts").doc(`${callerUid}_${targetSourceId}`).get() : null;
      if (existingUnlock.exists || legacyUnlock?.exists) {
        const realPhone = requestedTarget.data()?.phone || requestedTarget.data()?.contactNumber || "";
        return res.status(200).json({
          success: true,
          unlocked: true,
          alreadyUnlocked: true,
          phoneNumber: realPhone,
          message: "Contact already unlocked."
        });
      }

      // 2. Verify Premium only from the server-owned entitlement collection.
      const entitlementSnap = await db.collection("subscription_entitlements").doc(canonicalUid).get();
      const entitlement = entitlementSnap.data() || {};
      const entitlementExpiry = entitlement.expires_at?.toDate
        ? entitlement.expires_at.toDate()
        : (entitlement.expires_at ? new Date(entitlement.expires_at) : null);
      const entitlementVerified = entitlementSnap.exists &&
        entitlement.email_uid === canonicalUid &&
        entitlement.payment_verified === true &&
        entitlement.verified_by === "SERVER_PAYMENT_VERIFIER";
      const hasActivePremium = entitlementVerified && (
        entitlement.is_lifetime_paid === true ||
        (entitlement.status === "active" && entitlementExpiry && entitlementExpiry > new Date())
      );

      if (!hasActivePremium) {
        return res.status(402).json({
          success: false,
          unlocked: false,
          error: "PREMIUM_REQUIRED",
          message: "An active Premium plan is required to reveal contact details."
        });
      }

      // 3. Persist unlock securely via Admin SDK
      await db.collection("unlocked_contacts").doc(unlockDocId).set({
        user_id: callerUid,
        target_user_id: targetUserId,
        amount: 0,
        payment_id: "VERIFIED_SERVER_ENTITLEMENT",
        verified_by: "SERVER_CLOUD_FUNCTION",
        unlocked_at: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });

      // 4. Retrieve real target phone number
      const targetSnap = await db.collection("kurichiyar_profiles").doc(targetSourceId).get();
      if (!targetSnap.exists || !hasStrictApprovedConsent(targetSnap.data())) {
        return res.status(404).json({ success: false, error: "CONTACT_NOT_AVAILABLE" });
      }
      const realPhone = targetSnap.data()?.phone || targetSnap.data()?.contactNumber || "";

      return res.status(200).json({
        success: true,
        unlocked: true,
        phoneNumber: realPhone,
        message: "Contact successfully unlocked."
      });
    } catch (error) {
      console.error("[unlockContact] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 3. GET MASKED OR UNLOCKED CONTACT (Hides Raw Phone from Scrapers / MitM)
// ============================================================================
exports.getMaskedOrUnlockedContact = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const authHeader = req.headers.authorization || "";
      let callerUid = null;
      let callerEmail = null;
      let isAdmin = false;

      if (authHeader.startsWith("Bearer ")) {
        try {
          const idToken = authHeader.split("Bearer ")[1];
          const decoded = await auth.verifyIdToken(idToken);
          callerUid = decoded.uid;
          callerEmail = decoded.email_verified === true ? decoded.email?.toLowerCase() : null;
          isAdmin = decoded.admin === true;
        } catch (_) {
          // Token invalid or expired
        }
      }

      const targetUserId = req.query.targetUserId || req.body?.targetUserId;
      if (!targetUserId) {
        return res.status(400).json({ success: false, error: "targetUserId is required" });
      }

      if (!callerUid) return res.status(401).json({ success: false, error: "AUTH_REQUIRED" });
      const targetSourceId = await resolveSourceId(db, targetUserId);
      if (!targetSourceId) return res.status(400).json({ success: false, error: "INVALID_TARGET" });
      const targetSnap = await db.collection("kurichiyar_profiles").doc(targetSourceId).get();
      if (!targetSnap.exists) {
        return res.status(404).json({ success: false, error: "Profile not found" });
      }

      const targetData = targetSnap.data() || {};
      const realPhone = targetData.phone || targetData.contactNumber || "";
      const maskedPhone = maskPhoneNumber(realPhone);

      // Rule 1: Viewing own profile
      if (callerUid === targetSourceId || callerEmail === targetSourceId) {
        return res.status(200).json({
          success: true,
          isUnlocked: true,
          isOwnProfile: true,
          phoneNumber: realPhone
        });
      }

      // Rule 2: App Admin viewing profile
      if (callerUid) {
        if (!isAdmin) {
          const userRec = await auth.getUser(callerUid);
          isAdmin = await verifyAdminPrivileges(userRec, callerUid);
        }
        if (isAdmin) {
          return res.status(200).json({
            success: true,
            isUnlocked: true,
            isAdmin: true,
            phoneNumber: realPhone
          });
        }
      }

      // Rule 3: Check unlocked_contacts collection (re-check target consent/active status)
      if (callerUid) {
        const unlockDocId = `${callerUid}_${targetUserId}`;
        const unlockSnap = await db.collection("unlocked_contacts").doc(unlockDocId).get();
        const legacyUnlock = targetSourceId !== targetUserId
          ? await db.collection("unlocked_contacts").doc(`${callerUid}_${targetSourceId}`).get() : null;
        if (unlockSnap.exists || legacyUnlock?.exists) {
          if (!hasStrictApprovedConsent(targetData)) {
            return res.status(200).json({
              success: true,
              isUnlocked: false,
              unavailable: true,
              phoneNumber: maskedPhone
            });
          }
          return res.status(200).json({
            success: true,
            isUnlocked: true,
            phoneNumber: realPhone
          });
        }
      }

      // Rule 4: Active Premium entitlement grants contact access directly.
      const canonicalUid = callerEmail || callerUid;
      const entitlementSnap = await db.collection("subscription_entitlements").doc(canonicalUid).get();
      const entitlement = entitlementSnap.data() || {};
      const entitlementExpiry = entitlement.expires_at?.toDate
        ? entitlement.expires_at.toDate()
        : (entitlement.expires_at ? new Date(entitlement.expires_at) : null);
      const hasActivePremium = entitlementSnap.exists &&
        entitlement.email_uid === canonicalUid &&
        entitlement.payment_verified === true &&
        entitlement.verified_by === "SERVER_PAYMENT_VERIFIER" &&
        (entitlement.is_lifetime_paid === true ||
          (entitlement.status === "active" && entitlementExpiry && entitlementExpiry > new Date()));
      const callerProfileSnap = await db.collection("kurichiyar_profiles").doc(canonicalUid).get();
      if (hasActivePremium && callerProfileSnap.exists && hasStrictApprovedConsent(callerProfileSnap.data())) {
        return res.status(200).json({
          success: true,
          isUnlocked: true,
          isPremium: true,
          phoneNumber: realPhone
        });
      }

      // Default: Return ONLY masked phone number
      return res.status(200).json({
        success: true,
        isUnlocked: false,
        phoneNumber: maskedPhone
      });
    } catch (error) {
      console.error("[getMaskedOrUnlockedContact] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 4. SECURE ADMIN ROLE & CUSTOM CLAIMS PROMOTION
// ============================================================================
exports.setAdminRole = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const authHeader = req.headers.authorization || "";
      if (!authHeader.startsWith("Bearer ")) {
        return res.status(401).json({ success: false, error: "Unauthorized" });
      }

      const idToken = authHeader.split("Bearer ")[1];
      const decodedToken = await auth.verifyIdToken(idToken);
      const callerUid = decodedToken.uid;
      const callerRec = await auth.getUser(callerUid);

      const isCallerAdmin = await verifyAdminPrivileges(callerRec, callerUid);
      if (!isCallerAdmin) {
        return res.status(403).json({ success: false, error: "Only Super Admins can assign admin privileges" });
      }

      const { targetUid, role = "admin" } = req.body || {};
      const uidToPromote = targetUid || callerUid;

      // Set Firebase Auth Custom User Claims
      await auth.setCustomUserClaims(uidToPromote, { admin: true, role });

      // Update Firestore user & profile documents using Admin SDK
      const batch = db.batch();
      const profileRef = db.collection("kurichiyar_profiles").doc(uidToPromote);
      const userRef = db.collection("users").doc(uidToPromote);

      batch.set(profileRef, {
        role,
        isAdmin: true,
        is_admin: true,
        approval_status: "APPROVED",
        is_approved: true,
        updated_at: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });

      batch.set(userRef, {
        role,
        isAdmin: true,
        is_admin: true,
        approval_status: "APPROVED",
        updated_at: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });

      await batch.commit();

      return res.status(200).json({
        success: true,
        message: `Admin role and custom claims successfully granted to ${uidToPromote}.`
      });
    } catch (error) {
      console.error("[setAdminRole] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 5. SECURE ADMIN / AGENT PROFILE REVIEW & VERIFICATION
// ============================================================================
exports.adminReviewProfile = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const authHeader = req.headers.authorization || "";
      if (!authHeader.startsWith("Bearer ")) {
        return res.status(401).json({ success: false, error: "Unauthorized" });
      }

      const idToken = authHeader.split("Bearer ")[1];
      const decoded = await auth.verifyIdToken(idToken);
      const reviewerUid = decoded.uid;
      const reviewerRec = await auth.getUser(reviewerUid);

      const isAdmin = await verifyAdminPrivileges(reviewerRec, reviewerUid);
      if (!isAdmin) {
        return res.status(403).json({ success: false, error: "Insufficient permissions for profile review" });
      }

      const {
        targetUserId,
        status,
        action,
        rejectionReason,
        admin_custom_note,
        custom_note,
      } = req.body || {};
      const rawAction = String(action || status || "").trim().toLowerCase();
      if (!targetUserId || !rawAction) {
        return res.status(400).json({ success: false, error: "targetUserId and status or action are required" });
      }

      const isApproveAction = rawAction === "approved" || rawAction === "approve" || rawAction === "approve_photo";
      const isRejectAction = rawAction === "rejected" || rawAction === "reject" || rawAction === "reject_photo";
      const isNoteOnlyAction = rawAction === "update_note" ||
        rawAction === "set_note" ||
        rawAction === "send_note" ||
        rawAction === "admin_note" ||
        rawAction === "update_photo_note";
      const isPhotoOnlyAction = rawAction === "approve_photo" || rawAction === "reject_photo";

      const rawCustomNote = admin_custom_note !== undefined ? admin_custom_note : custom_note;
      const customNote = rawCustomNote !== undefined && rawCustomNote !== null
        ? String(rawCustomNote).trim()
        : "";
      if (isNoteOnlyAction && !customNote) {
        return res.status(400).json({ success: false, error: "admin_custom_note is required for note updates" });
      }

      const normalizedStatus = isApproveAction
        ? "APPROVED"
        : isRejectAction
          ? "REJECTED"
          : isNoteOnlyAction
            ? "NOTE_UPDATED"
            : String(status || action).trim().toUpperCase();
      const isApproved = isApproveAction;

      const targetIds = new Set([String(targetUserId).trim()]);
      let resolvedEmail = "";
      for (const col of ["kurichiyar_profiles", "users", "profiles"]) {
        try {
          const snap = await db.collection(col).doc(String(targetUserId).trim()).get();
          if (snap.exists) {
            const d = snap.data() || {};
            const email = String(d.email || d.email_uid || "").toLowerCase().trim();
            if (email && email.includes("@")) resolvedEmail = email;
            if (d.auth_uid) targetIds.add(String(d.auth_uid).trim());
            if (d.email_uid) targetIds.add(String(d.email_uid).trim());
          }
        } catch (_) {}
      }
      if (resolvedEmail) {
        targetIds.add(resolvedEmail);
        try {
          const lookup = await db.collection("email_lookup").doc(resolvedEmail).get();
          if (lookup.exists && lookup.data()) {
            if (lookup.data().uid) targetIds.add(String(lookup.data().uid).trim());
            if (lookup.data().auth_uid) targetIds.add(String(lookup.data().auth_uid).trim());
          }
        } catch (_) {}
        if (isApproved && !isPhotoOnlyAction) {
          for (const col of ["kurichiyar_profiles", "users", "profiles", "approvals", "approved_emails"]) {
            try {
              const qSnap = await db.collection(col).where("email", "==", resolvedEmail).get();
              qSnap.forEach((doc) => {
                if (doc.id) targetIds.add(String(doc.id).trim());
              });
            } catch (_) {}
          }
        }
      }

      if (isNoteOnlyAction) {
        const noteUpdates = {
          photo_admin_custom_note: customNote,
          photo_admin_note_updated_at: admin.firestore.FieldValue.serverTimestamp(),
          reviewed_by: reviewerUid,
          reviewed_at: admin.firestore.FieldValue.serverTimestamp(),
          updated_at: admin.firestore.FieldValue.serverTimestamp(),
        };
        const batch = db.batch();
        for (const id of targetIds) {
          if (!id) continue;
          for (const col of ["kurichiyar_profiles", "users", "profiles"]) {
            batch.set(db.collection(col).doc(id), noteUpdates, { merge: true });
          }
        }
        const auditRef = db.collection("activity_logs").doc();
        batch.set(auditRef, {
          action: "PHOTO_ADMIN_NOTE_UPDATED",
          target_user_id: targetUserId,
          email_uid: resolvedEmail || null,
          performed_by: reviewerUid,
          timestamp: admin.firestore.FieldValue.serverTimestamp(),
          metadata: { hasCustomNote: true },
        });
        await batch.commit();
        const noteRecipientIds = Array.from(targetIds).filter(Boolean);
        await notifyMemberInAppAndPush({
          db,
          auth,
          admin,
          recipientUid: noteRecipientIds[0] || String(targetUserId).trim(),
          candidateIds: noteRecipientIds,
          type: "account_correction",
          title: "അഡ്മിനിൽ നിന്ന് പുതിയ നിർദ്ദേശം ലഭിച്ചു",
          body: redactSensitiveText(customNote).slice(0, 200),
          data: { type: "account_correction" },
        });
        return res.status(200).json({
          success: true,
          message: `Admin photo note updated for ${targetUserId}.`,
        });
      }

      let targetProfile = null;
      try {
        const targetSnap = await db.collection("kurichiyar_profiles")
          .doc(String(targetUserId).trim()).get();
        if (targetSnap.exists) targetProfile = targetSnap.data() || {};
      } catch (_) {}
      const isRegistrationDraft = targetProfile &&
        (targetProfile.is_registration_photo_pending === true ||
         String(targetProfile.verification_status || "").toLowerCase() === "draft");
      const keepDraftFields = isRegistrationDraft || isPhotoOnlyAction;
      const photoStatus = isApproved ? "approved" : "rejected";

      const updates = {
        photo_review_status: photoStatus,
        photo_moderation_status: photoStatus,
        photo_status: photoStatus,
        is_registration_photo_pending: false,
        ...(isApproved ? {
          photo_rejection_reason: admin.firestore.FieldValue.delete(),
          photo_admin_custom_note: admin.firestore.FieldValue.delete(),
          photo_admin_note_updated_at: admin.firestore.FieldValue.delete(),
        } : isRejectAction ? {
          photo_rejection_reason: String(rejectionReason || "").trim() || "ഫോട്ടോ അംഗീകരിച്ചില്ല.",
          photo_rejection_count: admin.firestore.FieldValue.increment(1),
          ...(customNote ? {
            photo_admin_custom_note: customNote,
            photo_admin_note_updated_at: admin.firestore.FieldValue.serverTimestamp(),
          } : {}),
        } : {
          photo_rejection_reason: String(rejectionReason || "").trim() || "ഫോട്ടോ അംഗീകരിച്ചില്ല.",
        }),
        ...(keepDraftFields ? {
          verification_status: (targetProfile && targetProfile.verification_status) || "draft",
        } : {
        approval_status: normalizedStatus,
        account_status: normalizedStatus,
        registration_status: normalizedStatus,
        status: normalizedStatus,
        verification_status: isApproved ? "approved" : normalizedStatus.toLowerCase(),
        is_approved: isApproved,
        isApproved: isApproved,
        admin_approved: isApproved,
        approved: isApproved,
        is_verified: isApproved,
        ...(isApproved ? {
          is_deleted: false,
          is_active: true,
          is_rejected: false,
          is_blocked: false,
          isBlocked: false,
          is_banned: false,
          isBanned: false,
          screenMode: admin.firestore.FieldValue.delete(),
          screen_mode: admin.firestore.FieldValue.delete(),
          current_screen: admin.firestore.FieldValue.delete(),
          app_screen_override: admin.firestore.FieldValue.delete(),
          mode: admin.firestore.FieldValue.delete(),
          user_mode: admin.firestore.FieldValue.delete(),
        } : {}),
        }),
        reviewed_by: reviewerUid,
        reviewed_at: admin.firestore.FieldValue.serverTimestamp(),
        updated_at: admin.firestore.FieldValue.serverTimestamp()
      };
      if (resolvedEmail) {
        updates.email = resolvedEmail;
        updates.email_uid = resolvedEmail;
      }

      if (rejectionReason && !isApproved) {
        updates.rejection_reason = rejectionReason;
      }

      const batch = db.batch();
      for (const id of targetIds) {
        if (!id) continue;
        for (const col of ["kurichiyar_profiles", "users", "profiles", "approvals", "approved_emails"]) {
          batch.set(db.collection(col).doc(id), updates, { merge: true });
        }
      }
      if (resolvedEmail && !keepDraftFields) {
        batch.set(db.collection("email_lookup").doc(resolvedEmail), {
          email: resolvedEmail,
          email_uid: resolvedEmail,
          approval_status: normalizedStatus,
          is_approved: isApproved,
          is_verified: isApproved,
          updated_at: admin.firestore.FieldValue.serverTimestamp()
        }, { merge: true });
      }

      // Record audit entry
      const auditRef = db.collection("activity_logs").doc();
      batch.set(auditRef, {
        action: `PROFILE_REVIEW_${normalizedStatus}`,
        target_user_id: targetUserId,
        email_uid: resolvedEmail || null,
        performed_by: reviewerUid,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        metadata: {
          status: normalizedStatus,
          action: rawAction,
          rejectionReason: rejectionReason || null,
          hasCustomNote: Boolean(customNote),
        }
      });

      await batch.commit();

      const memberCandidateIds = Array.from(targetIds).filter(Boolean);
      const primaryRecipient = memberCandidateIds[0] || String(targetUserId).trim();
      if (isApproved) {
        const approveType = keepDraftFields ? "photo_approved" : "profile_approved";
        await notifyMemberInAppAndPush({
          db,
          auth,
          admin,
          recipientUid: primaryRecipient,
          candidateIds: memberCandidateIds,
          type: approveType,
          title: keepDraftFields
            ? "നിങ്ങളുടെ ഫോട്ടോ അംഗീകരിച്ചു!"
            : "നിങ്ങളുടെ പ്രൊഫൈൽ അംഗീകരിച്ചു!",
          body: keepDraftFields
            ? "Step 8 ഫോട്ടോ പരിശോധന പൂർത്തിയായി. ഇനി അടുത്ത ഘട്ടത്തിലേക്ക് പോകാം."
            : "അഭിനന്ദനങ്ങൾ! നിങ്ങളുടെ കുറിച്ച്യർ മാട്രിമോണി പ്രൊഫൈൽ സജീവമായി.",
          data: { type: approveType },
        });
      } else if (isRejectAction) {
        const userReason = redactSensitiveText(
          String(rejectionReason || "").trim() || "ഫോട്ടോ / പ്രൊഫൈൽ തിരുത്തൽ ആവശ്യമാണ്."
        ).slice(0, 160);
        const noteSuffix = customNote
          ? ` — ${redactSensitiveText(customNote).slice(0, 120)}`
          : "";
        await notifyMemberInAppAndPush({
          db,
          auth,
          admin,
          recipientUid: primaryRecipient,
          candidateIds: memberCandidateIds,
          type: "photo_rejected",
          title: "ഫോട്ടോ / പ്രൊഫൈൽ തിരുത്തൽ ആവശ്യമാണ്",
          body: `${userReason}${noteSuffix}`,
          data: { type: "photo_rejected" },
        });
      }

      return res.status(200).json({
        success: true,
        photo_review_status: photoStatus,
        message: `Profile ${targetUserId} status updated to ${normalizedStatus}.`
      });
    } catch (error) {
      console.error("[adminReviewProfile] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 6. AUTHORITATIVE HOROSCOPE / PORUTHAM MATCHING ENGINE
// ============================================================================
exports.calculateHoroscopeCompatibility = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      const data = req.method === "POST" ? req.body : req.query;
      const { brideNakshatra, groomNakshatra } = data || {};

      if (!brideNakshatra || !groomNakshatra) {
        return res.status(400).json({ success: false, error: "brideNakshatra and groomNakshatra required" });
      }

      // Traditional 27 Nakshatras order index
      const NAKSHATRAS = [
        "Ashwini", "Bharani", "Krittika", "Rohini", "Mrigashira", "Ardra",
        "Punarvasu", "Pushya", "Ashlesha", "Magha", "Purva Phalguni", "Uttara Phalguni",
        "Hasta", "Chitra", "Swati", "Vishakha", "Anuradha", "Jyeshtha",
        "Mula", "Purva Ashadha", "Uttara Ashadha", "Shravana", "Dhanishta", "Shatabhisha",
        "Purva Bhadrapada", "Uttara Bhadrapada", "Revati"
      ];

      const bIndex = NAKSHATRAS.findIndex(n => n.toLowerCase() === String(brideNakshatra).trim().toLowerCase());
      const gIndex = NAKSHATRAS.findIndex(n => n.toLowerCase() === String(groomNakshatra).trim().toLowerCase());

      if (bIndex === -1 || gIndex === -1) {
        return res.status(200).json({
          success: true,
          score: 7,
          totalPoints: 10,
          status: "MODERATE",
          message: "പൊരുത്തം കണക്കാക്കാൻ കൂടുതൽ വിവരങ്ങൾ ആവശ്യമാണ്."
        });
      }

      // Authoritative Porutham calculations
      let matchedCount = 0;
      const results = {};

      // 1. Dinam Porutham (Count from Bride to Groom)
      const count = ((gIndex - bIndex + 27) % 27) + 1;
      const badDinam = [2, 4, 6, 8, 9, 11, 13, 15, 18, 20, 24, 26];
      results.dinam = !badDinam.includes(count);
      if (results.dinam) matchedCount++;

      // 2. Ganam Porutham
      const ganaMap = ["Deva", "Manushya", "Rakshasa"];
      const bGana = ganaMap[bIndex % 3];
      const gGana = ganaMap[gIndex % 3];
      results.ganam = bGana === gGana || (bGana === "Deva" && gGana === "Manushya") || (bGana === "Manushya" && gGana === "Deva");
      if (results.ganam) matchedCount++;

      // 3. Mahendram Porutham
      const mahendramValid = [4, 7, 10, 13, 16, 19, 22, 25];
      results.mahendram = mahendramValid.includes(count);
      if (results.mahendram) matchedCount++;

      // 4. Sthree Deergham
      results.sthreeDeergham = count > 13;
      if (results.sthreeDeergham) matchedCount++;

      // 5. Yoni Porutham
      results.yoni = (bIndex % 2) !== (gIndex % 2);
      if (results.yoni) matchedCount++;

      // 6. Rasi Porutham
      const bRasi = Math.floor(bIndex / 2.25);
      const gRasi = Math.floor(gIndex / 2.25);
      const rasiDiff = ((gRasi - bRasi + 12) % 12) + 1;
      results.rasi = [7, 11, 12].includes(rasiDiff);
      if (results.rasi) matchedCount++;

      // 7. Rasyadhipathi
      results.rasyadhipathi = bRasi === gRasi || Math.abs(bRasi - gRasi) === 6;
      if (results.rasyadhipathi) matchedCount++;

      // 8. Vasyam
      results.vasyam = (bRasi % 4) === (gRasi % 4);
      if (results.vasyam) matchedCount++;

      // 9. Rajju (Critical Dosham check: Same Rajju is incompatible)
      const rajjuMap = ["Padam", "Kati", "Nabhi", "Kantam", "Siras"];
      const bRajju = rajjuMap[bIndex % 5];
      const gRajju = rajjuMap[gIndex % 5];
      results.rajju = bRajju !== gRajju;
      if (results.rajju) matchedCount++;

      // 10. Vedham (Affliction check)
      results.vedham = Math.abs(bIndex - gIndex) !== 13;
      if (results.vedham) matchedCount++;

      const isCompatible = matchedCount >= 6 && results.rajju;
      const statusText = matchedCount >= 8 ? "ഉത്തമം (EXCELLENT)" : (isCompatible ? "മധ്യമം (COMPATIBLE)" : "പൊരുത്തം കുറവ് (INCOMPATIBLE)");

      return res.status(200).json({
        success: true,
        score: matchedCount,
        totalPoints: 10,
        isCompatible,
        rajjuDosham: !results.rajju,
        status: statusText,
        details: results,
        message: `10-ൽ ${matchedCount} പൊരുത്തങ്ങൾ ഉണ്ട്. ${statusText}`
      });
    } catch (error) {
      console.error("[calculateHoroscopeCompatibility] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

// ============================================================================
// 7. SECURE EMAIL OTP DISPATCHER CLOUD FUNCTION
// ============================================================================
exports.sendEmailOtp = functions
  .runWith({ secrets: [GMAIL_APP_PASS] })
  .https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") {
        return res.status(405).json({ success: false, error: "Only POST method allowed" });
      }

      const { email, otp } = req.body || {};
      if (!email || !otp) {
        return res.status(400).json({ success: false, error: "email and otp are required" });
      }

      const otpMailer = createOtpTransporter();
      if (!otpMailer) {
        console.error("[sendEmailOtp] Missing GMAIL_USER or GMAIL_APP_PASS configuration");
        return res.status(500).json({
          success: false,
          error: "Email OTP service is not configured (missing GMAIL_USER or GMAIL_APP_PASS)",
        });
      }

      const cleanEmail = String(email).trim().toLowerCase();
      const cleanOtp = String(otp).trim();

      // Send direct SMTP email via Nodemailer (fail with HTTP 500 if delivery fails)
      const mailOptions = {
        from: `"Kurichiyar Matrimony" <${otpMailer.user}>`,
        to: cleanEmail,
        subject: "Your OTP Code for Kurichiyar Matrimony",
        text: `Your OTP code is: ${cleanOtp}. Please use this to verify your account.`,
        html: `
          <div style="font-family: Arial, sans-serif; padding: 20px; background-color: #f7f9fa;">
            <div style="max-width: 500px; margin: auto; background: white; padding: 25px; border-radius: 10px; box-shadow: 0 2px 8px rgba(0,0,0,0.05);">
              <h2 style="color: #000080; text-align: center;">കുറിച്ച്യർ മാട്രിമോണി</h2>
              <hr style="border: 0; border-top: 1px solid #eee; margin: 15px 0;" />
              <p style="font-size: 15px; color: #333;">നമസ്കാരം,</p>
              <p style="font-size: 14px; color: #555;">താങ്കളുടെ കുറിച്ച്യർ മാട്രിമോണി അക്കൗണ്ട് വെരിഫിക്കേഷനായുള്ള OTP താഴെ നൽകുന്നു:</p>
              <div style="text-align: center; margin: 25px 0;">
                <span style="font-size: 32px; font-weight: bold; letter-spacing: 6px; color: #000080; background: #eef2ff; padding: 10px 24px; border-radius: 8px; border: 1px dashed #000080;">
                  ${cleanOtp}
                </span>
              </div>
              <p style="font-size: 12px; color: #888; text-align: center;">ഈ കോഡ് അടുത്ത 15 മിനിറ്റ് വരെ മാത്രമേ സാധുവാകൂ. മറ്റാരുമായും പങ്കുവെക്കരുത്.</p>
            </div>
          </div>
        `,
      };

      let info;
      try {
        info = await otpMailer.transporter.sendMail(mailOptions);
        console.log("[sendEmailOtp] Email sent successfully via Nodemailer:", info.response);
      } catch (smtpErr) {
        console.error("[sendEmailOtp] Direct Nodemailer SMTP delivery error:", smtpErr && smtpErr.message ? smtpErr.message : smtpErr);
        return res.status(500).json({
          success: false,
          error: "Failed to send OTP email via SMTP",
        });
      }

      // Store in email_otps collection with 15-min expiry after successful send
      await db.collection("email_otps").doc(cleanEmail).set({
        otp: cleanOtp,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: Date.now() + (15 * 60 * 1000),
      });

      return res.status(200).json({
        success: true,
        messageId: info.messageId,
        message: `OTP email successfully sent to ${cleanEmail}`,
      });
    } catch (error) {
      console.error("[sendEmailOtp] Fatal Error:", error && error.message ? error.message : error);
      return res.status(500).json({ success: false, error: "Internal server error while sending OTP email" });
    }
  });
});

// ============================================================================
// 8. KURICHIYAR AI VOICE AGENT BACKEND & TOOL CALL DISPATCHER
// ============================================================================
exports.dispatchAiToolCall = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") {
        return res.status(405).json({ success: false, error: "Only POST method allowed" });
      }

      const idToken = extractBearerToken(req.headers.authorization);
      if (!idToken) return res.status(401).json({ success: false, error: "AUTH_REQUIRED" });
      let decodedToken;
      try {
        decodedToken = await auth.verifyIdToken(idToken);
      } catch (_) {
        return res.status(401).json({ success: false, error: "INVALID_TOKEN" });
      }
      if (decodedToken.email && decodedToken.email_verified !== true) {
        return res.status(401).json({ success: false, error: "EMAIL_NOT_VERIFIED" });
      }
      const { action, params = {} } = req.body || {};
      if (!action) {
        return res.status(400).json({ success: false, error: "action is required" });
      }

      const activeEmailUid = normalizedEmailUid(decodedToken);

      switch (action) {
        // 1. getUserProfile
        case "getUserProfile": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const doc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          if (!doc.exists) {
            return res.status(200).json({ success: false, message: "പ്രൊഫൈൽ കണ്ടെത്തിയില്ല" });
          }
          const data = doc.data();
          return res.status(200).json({
            success: true,
            profile: {
              id: doc.id,
              name: data.name || "അംഗം",
              age: data.age || 0,
              gender: data.gender || "male",
              email: data.email || activeEmailUid,
              phone: maskPhoneNumber(data.phone || data.guardian_phone),
              father_tharavadu: data.father_tharavadu || "",
              mother_tharavadu: data.mother_tharavadu || "",
              approval_status: data.approval_status || "pending",
              is_approved: data.is_approved === true,
              subscription_tier: data.subscription_tier || "free",
              curated_match_uids: data.curated_match_uids || [],
              photo_allowed_uids: data.photo_allowed_uids || [],
            },
          });
        }

        // 2. getRegistrationStatus
        case "getRegistrationStatus": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const doc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          if (!doc.exists) {
            return res.status(200).json({
              success: true,
              status: "unregistered",
              message: "രജിസ്ട്രേഷൻ പൂർത്തിയാക്കിയിട്ടില്ല. ദയവായി അപേക്ഷ സമർപ്പിക്കുക.",
            });
          }
          const data = doc.data();
          const isSubmitted = data.is_submitted === true || data.registration_status === "SUBMITTED";
          return res.status(200).json({
            success: true,
            status: isSubmitted ? "submitted" : "in_progress",
            is_registered: true,
            is_submitted: isSubmitted,
            has_mandatory_details: Boolean(data.name && data.age && (data.father_tharavadu || data.mother_tharavadu)),
          });
        }

        // 3. getApprovalStatus
        case "getApprovalStatus": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const doc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          if (!doc.exists) {
            return res.status(200).json({ success: true, status: "unregistered" });
          }
          const data = doc.data();
          const isApproved = hasStrictApprovedConsent(data);
          const rawStatus = (data.approval_status || "pending").toLowerCase();
          return res.status(200).json({
            success: true,
            status: isApproved ? "approved" : (data.is_blocked ? "blocked" : rawStatus),
            is_approved: isApproved,
            consent_accepted: data.waiting_consent_accepted === true,
            message: isApproved
              ? "താങ്കളുടെ പ്രൊഫൈൽ അഡ്മിൻ അപ്രൂവ് ചെയ്തിട്ടുണ്ട്."
              : "താങ്കളുടെ പ്രൊഫൈൽ അഡ്മിൻ പരിശോധനയിലാണ്. അപ്രൂവൽ ലഭിച്ച ശേഷം മാച്ചുകൾ ലഭ്യമാകും.",
          });
        }

        // 4. getTharavaduInformation
        case "getTharavaduInformation": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const doc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          const data = doc.data() || {};
          const fatherTharavadu = data.father_tharavadu || "";
          const motherTharavadu = data.mother_tharavadu || "";
          const fatherMoiety = normalizeCategory(data.father_category || fatherTharavadu);
          const motherMoiety = normalizeCategory(data.mother_category || motherTharavadu);
          return res.status(200).json({
            success: true,
            father_tharavadu: fatherTharavadu,
            mother_tharavadu: motherTharavadu,
            father_group: fatherMoiety,
            mother_group: motherMoiety,
            description: `പിതൃ തറവാട്: ${fatherTharavadu || "നൽകിയിട്ടില്ല"} (${fatherMoiety || "ഗ്രൂപ്പ് 1"}), മാതൃ തറവാട്: ${motherTharavadu || "നൽകിയിട്ടില്ല"} (${motherMoiety || "ഗ്രൂപ്പ് 2"})`,
          });
        }

        // 5. getGroupInformation
        case "getGroupInformation": {
          return res.status(200).json({
            success: true,
            group_a: {
              name: "Panthi (പന്തി)",
              description: "ഗ്രൂപ്പ് എ (പന്തി) തറവാടുകൾ. ബന്ധു (ഗ്രൂപ്പ് ബി) തറവാടുകളുമായി മാത്രം വിവാഹബന്ധം അനുവദനീയമാണ്.",
            },
            group_b: {
              name: "Bandhu (ബന്ധു)",
              description: "ഗ്രൂപ്പ് ബി (ബന്ധു) തറവാടുകൾ. പന്തി (ഗ്രൂപ്പ് എ) തറവാടുകളുമായി മാത്രം വിവാഹബന്ധം അനുവദനീയമാണ്.",
            },
            rule: "ഒരേ ഗ്രൂപ്പിൽപ്പെട്ട തറവാടുകൾ തമ്മിൽ (പന്തി-പന്തി, ബന്ധു-ബന്ധു) വിവാഹബന്ധം കർശനമായി നിരോധിച്ചിരിക്കുന്നു.",
          });
        }

        // 6. checkMatchingEligibility
        case "checkMatchingEligibility": {
          const { candidateUid, candidateMoiety, candidateMotherTharavadu } = params;
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const myDoc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          if (!myDoc.exists) {
            return res.status(200).json({ success: false, isEligible: false, reason: "PROFILE_NOT_FOUND" });
          }
          const myData = myDoc.data();
          const myMoiety = normalizeCategory(myData.father_category || myData.father_tharavadu);
          const myMotherTharavadu = String(myData.mother_tharavadu || "").trim().toLowerCase();

          let candMoiety = normalizeCategory(candidateMoiety);
          let candMotherTharavadu = String(candidateMotherTharavadu || "").trim().toLowerCase();

          if (candidateUid && (!candMoiety || !candMotherTharavadu)) {
            const candDoc = await db.collection("kurichiyar_profiles").doc(candidateUid).get();
            if (candDoc.exists) {
              const cData = candDoc.data();
              candMoiety = normalizeCategory(cData.father_category || cData.father_tharavadu);
              candMotherTharavadu = String(cData.mother_tharavadu || "").trim().toLowerCase();
            }
          }

          if (myMoiety && candMoiety && myMoiety === candMoiety) {
            return res.status(200).json({
              success: true,
              isEligible: false,
              reason: "SAME_MOIETY_PROHIBITED",
              message: `അനുവദനീയമല്ല: രണ്ടുപേരും ഒരേ ഗ്രൂപ്പിൽപ്പട്ടവരാണ് (${myMoiety}).`,
            });
          }

          if (myMotherTharavadu && candMotherTharavadu && myMotherTharavadu === candMotherTharavadu) {
            return res.status(200).json({
              success: true,
              isEligible: false,
              reason: "SAME_MOTHER_THARAVADU_PROHIBITED",
              message: "അനുവദനീയമല്ല: അമ്മയുടെ തറവാട് ഒന്നാണ്.",
            });
          }

          return res.status(200).json({
            success: true,
            isEligible: true,
            reason: "MATCH_ELIGIBLE",
            message: "സാധുവായ പൊരുത്തം: ആചാരപരമായി വിവാഹബന്ധം അനുവദനീയമാണ്.",
          });
        }

        // 7. searchEligibleMatches
        case "searchEligibleMatches": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const myDoc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          if (!myDoc.exists) {
            return res.status(200).json({ success: true, matches: [] });
          }
          const myData = myDoc.data();
          const targetGender = (myData.gender || "").toLowerCase() === "female" ? "male" : "female";
          const myMoiety = normalizeCategory(myData.father_category || myData.father_tharavadu);
          const curatedUids = Array.isArray(myData.curated_match_uids) ? myData.curated_match_uids : [];

          const snap = await db.collection("kurichiyar_profiles")
            .where("is_approved", "==", true)
            .where("gender", "==", targetGender)
            .limit(30)
            .get();

          const matches = [];
          for (const doc of snap.docs) {
            const data = doc.data();
            const candUid = doc.id;
            if (curatedUids.length > 0 && !curatedUids.includes(candUid) && !curatedUids.includes(data.email)) {
              continue;
            }
            const candMoiety = normalizeCategory(data.father_category || data.father_tharavadu);
            if (myMoiety && candMoiety && myMoiety === candMoiety) {
              continue;
            }
            matches.push({
              id: doc.id,
              name: data.name || "അംഗം",
              age: data.age || 0,
              father_tharavadu: data.father_tharavadu || "",
              mother_tharavadu: data.mother_tharavadu || "",
              district: data.district || "",
            });
          }

          return res.status(200).json({
            success: true,
            count: matches.length,
            matches: matches.slice(0, 10),
          });
        }

        // 8. getMembershipStatus
        case "getMembershipStatus": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const doc = await db.collection("kurichiyar_profiles").doc(activeEmailUid).get();
          const data = doc.data() || {};
          return res.status(200).json({
            success: true,
            tier: data.subscription_tier || "free",
            views_used: data.profile_views_used || 0,
            view_quota: data.view_quota || 50,
            is_premium: data.is_premium === true,
            is_lifetime: data.is_lifetime_paid === true,
          });
        }

        // 9. getPaymentStatus
        case "getPaymentStatus": {
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const txSnap = await db.collection("transactions")
            .where("user_id", "==", activeEmailUid)
            .orderBy("created_at", "desc")
            .limit(5)
            .get();
          const transactions = txSnap.docs.map(d => ({ id: d.id, ...d.data() }));
          return res.status(200).json({
            success: true,
            count: transactions.length,
            recent_transactions: transactions,
          });
        }

        // 10. getAppRules
        case "getAppRules": {
          const kbSnap = await db.collection("ai_knowledge_base").get();
          const rules = {};
          kbSnap.forEach(d => {
            rules[d.id] = d.data();
          });
          return res.status(200).json({
            success: true,
            rules: rules,
            community_rules: "കുറിച്ച്യർ ഗോത്ര ആചാരങ്ങൾ അനുസരിച്ച് ഒരേ ഗോത്രക്കാർ (പന്തി-പന്തി, ബന്ധു-ബന്ധു) തമ്മിൽ വിവാഹം അനുവദനീയമല്ല.",
          });
        }

        // 11. createSupportRequest
        case "createSupportRequest": {
          const { category = "General", description = "" } = params;
          if (!activeEmailUid) {
            return res.status(200).json({ success: false, error: "Unauthenticated request" });
          }
          const ref = await db.collection("support_tickets").add({
            user_id: activeEmailUid,
            category: category,
            description: description || "Voice AI generated support inquiry",
            status: "open",
            created_at: admin.firestore.FieldValue.serverTimestamp(),
          });
          return res.status(200).json({
            success: true,
            ticket_id: ref.id,
            message: "താങ്കളുടെ സപ്പോർട്ട് റിക്വസ്റ്റ് വിജയകരമായി രജിസ്റ്റർ ചെയ്തു.",
          });
        }

        // 12. reportUser
        case "reportUser": {
          const { targetUid, reason = "" } = params;
          if (!activeEmailUid || !targetUid) {
            return res.status(200).json({ success: false, error: "targetUid is required" });
          }
          const ref = await db.collection("reports").add({
            reporter_id: activeEmailUid,
            target_id: targetUid,
            reason: reason || "Inappropriate behavior reported via Voice AI",
            status: "pending_review",
            created_at: admin.firestore.FieldValue.serverTimestamp(),
          });
          return res.status(200).json({
            success: true,
            report_id: ref.id,
            message: "റിപ്പോർട്ട് സമർപ്പിച്ചു. അഡ്മിൻ പാനൽ ഉടൻ പരിശോധിക്കുന്നതാണ്.",
          });
        }

        // 13. getAppNavigation
        case "getAppNavigation": {
          const query = String(params.query || req.body.query || "").trim().toLowerCase();
          let route = "/home";
          let label = "Home";

          if (query.includes("പ്രൊഫൈൽ") || query.includes("profile") || query.includes("ഫോട്ടോ")) {
            route = "/profile";
            label = "My Profile";
          } else if (query.includes("മാച്ച്") || query.includes("match") || query.includes("പൊരുത്തം")) {
            route = "/matches";
            label = "Matches";
          } else if (query.includes("സ്റ്റാറ്റസ്") || query.includes("status") || query.includes("അപ്രൂവൽ") || query.includes("waiting")) {
            route = "/waiting";
            label = "Approval Status";
          } else if (query.includes("സെറ്റിംഗ്സ്") || query.includes("settings")) {
            route = "/settings";
            label = "Settings";
          } else if (query.includes("പ്ലാൻ") || query.includes("subscription") || query.includes("പണം") || query.includes("സബ്സ്ക്രിപ്ഷൻ")) {
            route = "/subscriptions";
            label = "Subscriptions";
          } else if (query.includes("ചെക്കർ") || query.includes("moiety") || query.includes("ചെക്ക്")) {
            route = "/moiety_checker";
            label = "Moiety Checker";
          }

          return res.status(200).json({
            success: true,
            query: query,
            route: route,
            label: label,
            shouldNavigate: true,
          });
        }

        default:
          return res.status(400).json({ success: false, error: `Unknown action: ${action}` });
      }
    } catch (error) {
      console.error("[dispatchAiToolCall] Fatal Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

exports.getAdminUserStats = functions.https.onRequest((req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method === "OPTIONS") {
        return res.status(204).send("");
      }

      const authHeader = req.headers.authorization || "";
      if (!authHeader.startsWith("Bearer ")) {
        return res.status(401).json({ success: false, error: "Unauthorized: Missing token" });
      }

      const idToken = authHeader.split("Bearer ")[1];
      const decodedToken = await admin.auth().verifyIdToken(idToken);
      const email = String(decodedToken.email || "").toLowerCase().trim();
      const isAdmin = decodedToken.admin === true ||
        decodedToken.role === "admin" ||
        decodedToken.role === "super_admin" ||
        email === "kurichar8@gmail.com" ||
        email === "support@kurichiyar.com";

      if (!isAdmin) {
        return res.status(403).json({ success: false, error: "Forbidden: Admin access required" });
      }

      let totalAuthUsers = 0;
      let registeredUsers = 0;
      let anonymousGuests = 0;
      let activeToday = 0;

      const todayStr = new Date().toISOString().split("T")[0];

      let pageToken;
      do {
        const listResult = await admin.auth().listUsers(1000, pageToken);
        for (const user of listResult.users) {
          totalAuthUsers++;

          const hasEmail = Boolean(user.email && user.email.trim());
          const hasPhone = Boolean(user.phoneNumber && user.phoneNumber.trim());
          const hasProviders = Array.isArray(user.providerData) && user.providerData.length > 0;

          if (hasEmail || hasPhone || hasProviders) {
            registeredUsers++;
          } else {
            anonymousGuests++;
          }

          if (user.metadata && user.metadata.lastSignInTime) {
            const lastSignInStr = new Date(user.metadata.lastSignInTime).toISOString().split("T")[0];
            if (lastSignInStr === todayStr) {
              activeToday++;
            }
          }
        }
        pageToken = listResult.pageToken;
      } while (pageToken);

      let totalProfiles = 0;
      let approvedProfiles = 0;
      let totalVisitors = 0;

      try {
        const profSnap = await admin.firestore().collection("kurichiyar_profiles").count().get();
        totalProfiles = profSnap.data().count;
      } catch (_) {}

      try {
        const apprSnap = await admin.firestore().collection("kurichiyar_profiles")
          .where("status", "==", "approved").count().get();
        approvedProfiles = apprSnap.data().count;
      } catch (_) {}

      try {
        const visSnap = await admin.firestore().collection("visitors").count().get();
        totalVisitors = visSnap.data().count;
      } catch (_) {}

      return res.status(200).json({
        success: true,
        stats: {
          totalAuthUsers: totalAuthUsers,
          registeredUsers: registeredUsers,
          anonymousGuests: anonymousGuests,
          activeToday: activeToday,
          totalProfiles: totalProfiles,
          approvedProfiles: approvedProfiles,
          totalVisitors: totalVisitors,
        },
        timestamp: new Date().toISOString(),
      });
    } catch (error) {
      console.error("[getAdminUserStats] Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});
