const { test, describe } = require("node:test");
const assert = require("node:assert/strict");
const {
  ADMIN_ANDROID_CHANNEL_ID,
  ADMIN_PENDING_TOPIC,
  VERIFIED_ADMIN_EMAILS,
  collectVerifiedAdminTokens,
} = require("../admin_pending_review");
const {
  sanitizeAlertText,
  buildAdminAlertPayload,
  shouldNotifySupportMessage,
  shouldNotifyDirectCall,
  isPendingAgentDoc,
  shouldNotifyPayment,
  handleNotifySupportMessage,
  handleNotifyDirectCall,
  handleNotifyReport,
  handleNotifyPayment,
  handleNotifyAdminApprovalRequest,
} = require("../admin_alerts");

function makeFakeDeps({
  authUsersByEmail = {},
  authUsersByUid = {},
  collections = {},
} = {}) {
  const added = [];
  const topicSent = [];
  const multicastSent = [];

  const db = {
    collection(colName) {
      const docs = collections[colName] || [];
      return {
        async add(doc) {
          added.push({ colName, doc });
        },
        doc(id) {
          const hit = docs.find((d) => d.id === id);
          return {
            async get() {
              return hit
                ? { exists: true, id: hit.id, data: () => hit.data }
                : { exists: false, id, data: () => null };
            },
          };
        },
        where(field, op, value) {
          const filtered = docs.filter((d) => {
            const v = d.data?.[field];
            if (op === "==") return v === value;
            if (op === "in") return Array.isArray(value) && value.includes(v);
            return false;
          });
          return {
            limit() {
              return {
                async get() {
                  return {
                    docs: filtered.map((d) => ({
                      id: d.id,
                      data: () => d.data,
                    })),
                  };
                },
              };
            },
          };
        },
      };
    },
  };

  const auth = {
    async getUserByEmail(email) {
      const rec = authUsersByEmail[email];
      if (!rec) throw new Error("not found");
      return rec;
    },
    async getUser(uid) {
      const rec = authUsersByUid[uid];
      if (!rec) throw new Error("not found");
      return rec;
    },
  };

  const admin = {
    firestore: { FieldValue: { serverTimestamp: () => "TS" } },
    messaging: () => ({
      async send(msg) {
        topicSent.push(msg);
      },
      async sendEachForMulticast(msg) {
        multicastSent.push(msg);
        return { successCount: msg.tokens.length };
      },
    }),
  };

  return { db, auth, admin, added, topicSent, multicastSent };
}

describe("collectVerifiedAdminTokens", () => {
  test("includes verified matimonykuchiyar@gmail.com and admin_fcm_tokens, rejects unverified, deduplicates", async () => {
    assert.ok(VERIFIED_ADMIN_EMAILS.includes("kurichar8@gmail.com"));
    assert.ok(VERIFIED_ADMIN_EMAILS.includes("matimonykuchiyar@gmail.com"));

    const deps = makeFakeDeps({
      authUsersByEmail: {
        "kurichar8@gmail.com": {
          uid: "uid_admin_1",
          email: "kurichar8@gmail.com",
          emailVerified: true,
        },
        "matimonykuchiyar@gmail.com": {
          uid: "uid_admin_2",
          email: "matimonykuchiyar@gmail.com",
          emailVerified: true,
        },
      },
      collections: {
        admin_fcm_tokens: [
          {
            id: "web_admin_1",
            data: {
              adminEmail: "kurichar8@gmail.com",
              adminUid: "uid_admin_1",
              fcm_token: "tok_web_1",
              isActive: true,
            },
          },
          {
            id: "web_admin_2",
            data: {
              adminEmail: "matimonykuchiyar@gmail.com",
              adminUid: "uid_admin_2",
              fcm_token: "tok_web_2",
              isActive: true,
            },
          },
          {
            id: "android_dup",
            data: {
              adminEmail: "kurichar8@gmail.com",
              fcm_token: "tok_android_1",
              isActive: true,
            },
          },
          {
            id: "untrusted_user",
            data: {
              adminEmail: "attacker@example.com",
              adminUid: "uid_attacker",
              fcm_token: "tok_evil",
              isActive: true,
            },
          },
        ],
        fcm_tokens: [
          { id: "uid_admin_1", data: { fcm_token: "tok_android_1" } },
          { id: "matimonykuchiyar@gmail.com", data: { fcm_token: "tok_android_2" } },
        ],
      },
    });

    const tokens = await collectVerifiedAdminTokens(deps);
    assert.deepEqual(tokens.sort(), [
      "tok_android_1",
      "tok_android_2",
      "tok_web_1",
      "tok_web_2",
    ]);
  });

  test("excludes matimonykuchiyar@gmail.com when emailVerified is false", async () => {
    const deps = makeFakeDeps({
      authUsersByEmail: {
        "matimonykuchiyar@gmail.com": {
          uid: "uid_admin_2",
          email: "matimonykuchiyar@gmail.com",
          emailVerified: false,
        },
      },
      collections: {
        admin_fcm_tokens: [
          {
            id: "web_admin_2",
            data: {
              adminEmail: "matimonykuchiyar@gmail.com",
              adminUid: "uid_admin_2",
              fcm_token: "tok_should_not_send",
              isActive: true,
            },
          },
        ],
        fcm_tokens: [
          {
            id: "matimonykuchiyar@gmail.com",
            data: { fcm_token: "tok_should_not_send" },
          },
        ],
      },
    });

    const tokens = await collectVerifiedAdminTokens(deps);
    assert.deepEqual(tokens, []);
  });
});

describe("admin_alerts payload & privacy guards", () => {
  test("includes Android high-priority sound and WebPush high urgency", () => {
    const payload = buildAdminAlertPayload({
      type: "admin_support_ticket",
      title: "New Support Ticket",
      body: "Call me at +91 9876543210 or pay test@ybl",
      route: "moderation_requests_logs",
      entityId: "t_1",
    });
    assert.equal(payload.android.priority, "high");
    assert.equal(payload.android.notification.channelId, ADMIN_ANDROID_CHANNEL_ID);
    assert.equal(payload.android.notification.sound, "default");
    assert.equal(payload.android.notification.defaultSound, true);
    assert.equal(payload.webpush.headers.Urgency, "high");
    assert.equal(payload.webpush.notification.icon, "/icons/Icon-192.png");
    assert.equal(payload.webpush.notification.requireInteraction, true);
    assert.ok(!payload.notification.body.includes("9876543210"));
    assert.ok(!payload.notification.body.includes("test@ybl"));
  });

  test("sanitizeAlertText redacts phone numbers without dropping text", () => {
    const clean = sanitizeAlertText("Urgent issue from 9876543210 regarding photo");
    assert.equal(clean, "Urgent issue from [redacted] regarding photo");
  });
});

describe("admin_alerts transition & duplicate guards", () => {
  test("support messages skip admin and bot messages", () => {
    assert.equal(shouldNotifySupportMessage({ is_from_admin: true, message: "hi" }), false);
    assert.equal(shouldNotifySupportMessage({ sender_type: "admin", message: "hi" }), false);
    assert.equal(shouldNotifySupportMessage({ is_bot: true, message: "hi" }), false);
    assert.equal(shouldNotifySupportMessage({ is_from_admin: false, message: "Need help" }), true);
  });

  test("direct calls only trigger on transition to calling by non-admin", () => {
    assert.equal(shouldNotifyDirectCall(null, { status: "calling", caller_role: "user" }), true);
    assert.equal(
      shouldNotifyDirectCall({ status: "calling", caller_role: "user" }, { status: "calling", caller_role: "user" }),
      false
    );
    assert.equal(shouldNotifyDirectCall(null, { status: "calling", caller_role: "admin" }), false);
  });

  test("agent applications trigger only when pending", () => {
    assert.equal(isPendingAgentDoc({ applied_for_agent: true, status: "pending" }), true);
    assert.equal(isPendingAgentDoc({ applied_for_agent: true, status: "approved", is_approved: true }), false);
  });

  test("payments trigger on paid or manual proof transition only", () => {
    assert.equal(shouldNotifyPayment({ status: "created" }, { status: "paid" }, "user_payments"), true);
    assert.equal(shouldNotifyPayment({ status: "paid" }, { status: "paid" }, "user_payments"), false);
    assert.equal(shouldNotifyPayment(null, { status: "pending" }, "manual_payments"), true);
    assert.equal(shouldNotifyPayment(null, { status: "created" }, "user_payments"), false);
  });

  test("handlers send alert to topic + admin_fcm_tokens without exposing private phone/card fields", async () => {
    const deps = makeFakeDeps({
      authUsersByEmail: {
        "matimonykuchiyar@gmail.com": {
          uid: "uid_2",
          email: "matimonykuchiyar@gmail.com",
          emailVerified: true,
        },
      },
      collections: {
        admin_fcm_tokens: [
          {
            id: "web_2",
            data: {
              adminEmail: "matimonykuchiyar@gmail.com",
              adminUid: "uid_2",
              fcm_token: "tok_web_2",
              isActive: true,
            },
          },
        ],
      },
    });

    await handleNotifySupportMessage(
      deps,
      { data: () => ({ sender_name: "Anu", phone: "9998887776", message: "Help please", is_from_admin: false }) },
      { params: { messageId: "m1" } }
    );
    await handleNotifyDirectCall(
      deps,
      { before: { exists: false, data: () => null }, after: { exists: true, data: () => ({ status: "calling", caller_role: "user", caller_name: "Ravi", phone: "9876501234" }) } },
      { params: { callId: "c1" } }
    );
    await handleNotifyReport(
      deps,
      { data: () => ({ reason: "Fake profile", reporter_phone: "9112233445" }) },
      { params: { reportId: "r1" } },
      "kurichiyar_reports"
    );
    await handleNotifyPayment(
      deps,
      { before: { exists: false, data: () => null }, after: { exists: true, data: () => ({ status: "paid", amount: 99, plan_tier: "ad_free_99", card_number: "4111-1111-1111-1111", upi_id: "user@okicici", phone: "9000011111" }) } },
      { params: { paymentId: "p1" } },
      "user_payments"
    );
    await handleNotifyAdminApprovalRequest(
      deps,
      { before: { exists: false, data: () => null }, after: { exists: true, data: () => ({ status: "pending", request_type: "account_deletion", phone: "9000022222" }) } },
      { params: { requestId: "a1" } }
    );

    assert.equal(deps.topicSent.length, 5);
    assert.equal(deps.multicastSent.length, 5);
    for (const msg of deps.topicSent) {
      assert.equal(msg.topic, ADMIN_PENDING_TOPIC);
      const serialized = JSON.stringify(msg);
      assert.ok(!serialized.includes("9998887776"));
      assert.ok(!serialized.includes("9876501234"));
      assert.ok(!serialized.includes("9112233445"));
      assert.ok(!serialized.includes("4111-1111"));
      assert.ok(!serialized.includes("user@okicici"));
      assert.ok(!serialized.includes("9000011111"));
      assert.ok(!serialized.includes("9000022222"));
    }
    for (const msg of deps.multicastSent) {
      assert.deepEqual(msg.tokens, ["tok_web_2"]);
    }
  });
});
