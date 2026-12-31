const { test, describe } = require("node:test");
const assert = require("node:assert/strict");
const fs = require("node:fs");
const path = require("node:path");
const {
  resolveMemberChannelId,
  redactSensitiveText,
  sanitizeNotificationData,
  notifyMemberInAppAndPush,
} = require("../member_push_helper");
const { sendMemberNotification } = require("../member_notifications");

function makeMemberHarness() {
  const notifications = [];
  const multicastSent = [];
  const profiles = {
    sender_uid: {
      name: "Arun +91 9876543210",
      is_approved: true,
    },
    target_uid: {
      name: "Anu",
      age: 25,
      is_approved: true,
      fcm_token: "tok_target_1",
    },
  };
  const txStore = new Map();

  const admin = {
    firestore: {
      FieldValue: {
        serverTimestamp() {
          return { __serverTimestamp: true };
        },
      },
    },
    messaging() {
      return {
        async sendEachForMulticast(msg) {
          multicastSent.push(msg);
          return { successCount: msg.tokens.length, failureCount: 0 };
        },
      };
    },
  };

  const auth = {
    async verifyIdToken() {
      return { uid: "sender_uid", email: "sender@example.com", email_verified: true };
    },
    async getUserByEmail() {
      throw new Error("not found");
    },
    async getUser(uid) {
      return { uid, email: `${uid}@example.com`, emailVerified: true };
    },
  };

  const db = {
    collection(name) {
      return {
        where() {
          return {
            limit() {
              return {
                async get() {
                  return { empty: true, docs: [] };
                },
              };
            },
          };
        },
        async add(doc) {
          if (name === "notifications") notifications.push(doc);
          return { id: `notif_${notifications.length}` };
        },
        doc(id = `auto_${notifications.length + 1}`) {
          return {
            id,
            _col: name,
            async get() {
              if (name === "kurichiyar_profiles" && profiles[id]) {
                return { exists: true, data: () => profiles[id] };
              }
              if (name === "call_sessions" && id === "call_1") {
                return {
                  exists: true,
                  data: () => ({
                    caller_id: "sender_uid",
                    target_user_id: "target_uid",
                    call_type: "video",
                  }),
                };
              }
              if (name === "call_rooms" && id === "call_1") {
                return { exists: true, data: () => ({ channel_name: "room_1" }) };
              }
              if (name === "tharavadu_stories" && id === "story_1") {
                return { exists: true, data: () => ({ author_id: "target_uid" }) };
              }
              return { exists: false, data: () => null };
            },
          };
        },
      };
    },
    async runTransaction(fn) {
      const tx = {
        async get(ref) {
          const key = `${ref._col}/${ref.id}`;
          if (txStore.has(key)) {
            return { exists: true, data: () => txStore.get(key) };
          }
          return { exists: false, data: () => null };
        },
        set(ref, data) {
          const key = `${ref._col}/${ref.id}`;
          if (ref._col === "notifications") {
            notifications.push(data);
          } else {
            txStore.set(key, data);
          }
        },
      };
      return await fn(tx);
    },
  };

  function seedPriorInterest() {
    const crypto = require("node:crypto");
    const key = crypto
      .createHash("sha256")
      .update(JSON.stringify(["target_uid", "sender_uid", "interest"]))
      .digest("hex");
    txStore.set(`notification_rate_limits/${key}`, { at: Date.now() - 5000 });
  }

  return { deps: { db, auth, admin }, notifications, multicastSent, seedPriorInterest };
}

describe("member push helper & member_notifications", () => {
  test("resolveMemberChannelId maps all core member notification types accurately", () => {
    assert.equal(resolveMemberChannelId("interest"), "kym_ch_interest_express");
    assert.equal(resolveMemberChannelId("mutual_interest"), "kym_ch_match_ready");
    assert.equal(resolveMemberChannelId("incoming_call"), "kym_ch_call_requests");
    assert.equal(resolveMemberChannelId("INCOMING_CALL"), "kym_ch_call_requests");
    assert.equal(resolveMemberChannelId("video_call"), "kym_ch_call_requests");
    assert.equal(resolveMemberChannelId("new_message"), "kym_ch_chat_messages");
    assert.equal(resolveMemberChannelId("profile_approved"), "kym_ch_profile_approval");
    assert.equal(resolveMemberChannelId("photo_approved"), "kym_ch_profile_approval");
    assert.equal(resolveMemberChannelId("photo_rejected"), "kym_ch_account_corrections");
    assert.equal(resolveMemberChannelId("account_correction"), "kym_ch_account_corrections");
    assert.equal(resolveMemberChannelId("payment_success"), "kym_ch_payments");
    assert.equal(resolveMemberChannelId("payment_receipt"), "kym_ch_payments");
    assert.equal(resolveMemberChannelId("support_message"), "admin_support_channel");
    assert.equal(resolveMemberChannelId("family_link_request"), "kym_ch_family_tree");
  });

  test("redactSensitiveText strips phones, UPI IDs, and card numbers while keeping dates/amounts", () => {
    const raw = "Call +91 98765 43210 pay arun@okaxis card 4111 1111 1111 1111 on 31/12/2026 ₹250";
    const clean = redactSensitiveText(raw);
    assert.equal(clean.includes("98765"), false);
    assert.equal(clean.includes("okaxis"), false);
    assert.equal(clean.includes("4111"), false);
    assert.match(clean, /31\/12\/2026/);
    assert.match(clean, /₹250/);

    const data = sanitizeNotificationData({
      phone: "9876543210",
      upi_id: "test@ybl",
      card_number: "4111111111111111",
      reviewed_by: "admin_uid",
      order_id: "ORD_1",
    });
    assert.deepEqual(data, { order_id: "ORD_1" });
  });

  test("sendMemberNotification redacts phone numbers and sends high-priority FCM push with exact channelId", async () => {
    const cases = [
      { type: "interest", channelId: "kym_ch_interest_express", extra: {} },
      { type: "mutual_interest", channelId: "kym_ch_match_ready", extra: {} },
      { type: "incoming_call", channelId: "kym_ch_call_requests", extra: { call_id: "call_1" } },
      {
        type: "new_message",
        channelId: "kym_ch_chat_messages",
        extra: { story_id: "story_1", reply: "Text me 9998887776 or a@ybl" },
      },
    ];

    for (const c of cases) {
      const h = makeMemberHarness();
      if (c.type === "mutual_interest") h.seedPriorInterest();
      let statusCode = 0;
      const res = {
        status(code) {
          statusCode = code;
          return this;
        },
        json() {
          return this;
        },
      };
      await sendMemberNotification(
        h.deps,
        {
          method: "POST",
          headers: { authorization: "Bearer valid" },
          body: { type: c.type, target_id: "target_uid", ...c.extra },
        },
        res
      );

      assert.equal(statusCode, 200, `Failed for ${c.type}`);
      assert.equal(h.notifications.length, 1);
      assert.equal(h.multicastSent.length, 1);
      assert.equal(h.multicastSent[0].android.priority, "high");
      assert.equal(h.multicastSent[0].android.notification.channelId, c.channelId);

      const dump = JSON.stringify({ notif: h.notifications[0], push: h.multicastSent[0] });
      assert.equal(dump.includes("9876543210"), false, `Sender phone leaked in ${c.type}`);
      assert.equal(dump.includes("9998887776"), false, `Reply phone leaked in ${c.type}`);
      assert.equal(dump.includes("a@ybl"), false, `UPI leaked in ${c.type}`);
    }
  });

  test("notifyMemberInAppAndPush writes top-level notifications and enforces privacy for approval/correction/payment", async () => {
    const h = makeMemberHarness();
    const res = await notifyMemberInAppAndPush({
      ...h.deps,
      recipientUid: "target_uid",
      candidateIds: ["target_uid"],
      type: "payment_success",
      title: "Payment Done",
      body: "Gold Membership ₹250 confirmed for 4111-1111-1111-1111 / user@okicici",
      data: { type: "payment_success", order_id: "ORD_9", upi_id: "user@okicici", phone: "9876543210" },
    });
    assert.equal(res.notificationWritten, true);
    assert.equal(res.channelId, "kym_ch_payments");
    assert.equal(res.successCount, 1);
    const dump = JSON.stringify({ n: h.notifications[0], p: h.multicastSent[0] });
    assert.equal(dump.includes("4111"), false);
    assert.equal(dump.includes("okicici"), false);
    assert.equal(dump.includes("9876543210"), false);

    const idxSrc = fs.readFileSync(path.join(__dirname, "..", "index.js"), "utf8");
    assert.match(idxSrc, /exports\.adminReviewProfile[\s\S]*type:\s*approveType/);
    assert.match(idxSrc, /type:\s*"photo_rejected"/);
    assert.match(idxSrc, /type:\s*"account_correction"/);
    assert.match(idxSrc, /exports\.cashfreeWebhook[\s\S]*type:\s*"payment_success"/);
    assert.match(idxSrc, /exports\.notifyCommunityPost\s*=/);
    assert.match(
      idxSrc,
      /if \(unlockSnap\.exists \|\| legacyUnlock\?\.exists\)[\s\S]*if \(!hasStrictApprovedConsent\(targetData\)\)[\s\S]*isUnlocked:\s*false[\s\S]*unavailable:\s*true[\s\S]*phoneNumber:\s*maskedPhone/
    );
  });
});
