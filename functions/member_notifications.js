const crypto = require("node:crypto");
const { publicProfile } = require("./public_profiles");
const {
  redactSensitiveText,
  sendMemberFcmPush,
} = require("./member_push_helper");

const hash = (value) => crypto.createHash("sha256").update(value).digest("hex");
const validId = (value) => typeof value === "string" && value.length > 0 &&
  value.length <= 320 && !value.includes("/");

async function resolveProfile(db, id) {
  if (!validId(id)) return null;
  const links = await db.collection("public_profile_links").where("public_id", "==", id).limit(1).get();
  const sourceId = links.empty ? id : links.docs[0].data().source_id;
  if (!validId(sourceId)) return null;
  const doc = await db.collection("kurichiyar_profiles").doc(sourceId).get();
  return doc.exists ? { id: sourceId, data: doc.data() } : null;
}

async function sendMemberNotification({ db, auth, admin }, req, res) {
  if (req.method !== "POST") return res.status(405).json({ error: "METHOD_NOT_ALLOWED" });
  const match = /^Bearer\s+(\S+)$/i.exec(req.headers.authorization || "");
  if (!match) return res.status(401).json({ error: "AUTH_REQUIRED" });
  let token;
  try { token = await auth.verifyIdToken(match[1]); }
  catch (_) { return res.status(401).json({ error: "INVALID_TOKEN" }); }
  if (token.email && token.email_verified !== true) return res.status(401).json({ error: "EMAIL_NOT_VERIFIED" });
  const { type, target_id: targetId, call_id: callId, story_id: storyId, reply } = req.body || {};
  if (!["interest", "mutual_interest", "incoming_call", "new_message"].includes(type) || !validId(targetId)) {
    return res.status(400).json({ error: "INVALID_REQUEST" });
  }
  try {
    const sender = await resolveProfile(db, token.email ? token.email.toLowerCase() : token.uid) ||
      await resolveProfile(db, token.uid);
    const target = await resolveProfile(db, targetId);
    if (!sender || !target || sender.id === target.id || !publicProfile(target.data, "check")) {
      return res.status(403).json({ error: "INVALID_RECIPIENT" });
    }
    const name = redactSensitiveText(sender.data.name || "ഒരു ഉപയോക്താവ്").slice(0, 80) || "ഒരു ഉപയോക്താവ്";
    let title, body, data;
    if (type === "interest") {
      title = "🔔 പുതിയ താല്പര്യം ലഭിച്ചു!";
      body = `${name} നിങ്ങൾക്ക് താല്പര്യം അറിയിച്ചിട്ടുണ്ട്.`;
    } else if (type === "mutual_interest") {
      title = "🎉 പരസ്പര പൊരുത്തം! (Mutual Match)";
      body = `${name} നിങ്ങളുടെ താല്പര്യം സ്വീകരിച്ചു! ചാറ്റും കോളുകളും അൺലോക്ക് ആയി.`;
    } else if (type === "incoming_call") {
      if (!validId(callId)) return res.status(400).json({ error: "INVALID_CALL" });
      const call = (await db.collection("call_sessions").doc(callId).get()).data();
      const aliases = [token.uid, token.email?.toLowerCase(), sender.id];
      if (!call || !aliases.includes(call.caller_id) ||
          ![targetId, target.id].includes(call.target_user_id || call.receiver_id)) {
        return res.status(403).json({ error: "INVALID_CALL" });
      }
      const video = call.call_type === "video";
      const room = (await db.collection("call_rooms").doc(callId).get()).data() || {};
      title = video ? "📹 ഇൻകമിംഗ് വീഡിയോ കോൾ" : "📞 ഇൻകമിംഗ് ഓഡിയോ കോൾ";
      body = `${name} നിങ്ങളെ ${video ? "video" : "audio"} കോൾ ചെയ്യുന്നു...`;
      data = { call_id: callId, caller_id: sender.id, caller_name: name,
        call_type: video ? "video" : "audio", channel_name: room.channel_name || "",
        status: "ringing", priority: "high" };
    } else {
      if (!validId(storyId) || typeof reply !== "string" || !reply.trim() || reply.length > 500) {
        return res.status(400).json({ error: "INVALID_REPLY" });
      }
      const stories = await Promise.all(["tharavadu_stories", "statuses", "stories"].map(
        (collection) => db.collection(collection).doc(storyId).get()));
      if (!stories.some((doc) => doc.exists &&
          [doc.data().author_id, doc.data().user_id, doc.data().creator_id].some(
            (id) => id === target.id || id === targetId))) {
        return res.status(403).json({ error: "INVALID_STORY" });
      }
      const safeReply = redactSensitiveText(reply.trim()).slice(0, 240);
      title = "സ്റ്റാറ്റസ് മറുപടി";
      body = `${name} replied to your status: "${safeReply}"`;
    }
    const eventKey = (a, b, kind) => hash(JSON.stringify([a, b, kind]));
    const limit = db.collection("notification_rate_limits").doc(eventKey(sender.id, target.id, type));
    const globalLimit = db.collection("notification_rate_limits").doc(hash(JSON.stringify([sender.id, "global"])));
    const reverse = db.collection("notification_rate_limits").doc(eventKey(target.id, sender.id, "interest"));
    let recipientUid = target.id;
    if (target.id.includes("@")) {
      try { recipientUid = (await auth.getUserByEmail(target.id)).uid; }
      catch (_) { /* Legacy email-keyed account. */ }
    }
    const notification = db.collection("notifications").doc();
    const result = await db.runTransaction(async (tx) => {
      const [l, g, r] = await Promise.all([tx.get(limit), tx.get(globalLimit), tx.get(reverse)]);
      const now = Date.now();
      if (type === "mutual_interest" && !r.exists) return "NO_PRIOR_INTEREST";
      if (l.exists && now - l.data().at < 60000) return "RATE_LIMITED";
      const recent = g.exists && now - g.data().at < 60000;
      if (recent && g.data().count >= 20) return "RATE_LIMITED";
      tx.set(limit, { at: now });
      tx.set(globalLimit, { at: recent ? g.data().at : now, count: recent ? g.data().count + 1 : 1 });
      tx.set(notification, { user_id: recipientUid, sender_id: token.uid, sender_name: name,
        type, title, body, ...(data ? { data } : {}), is_read: false,
        created_at: admin.firestore.FieldValue.serverTimestamp() });
      return "OK";
    });
    if (result !== "OK") return res.status(result === "RATE_LIMITED" ? 429 : 403).json({ error: result });
    await sendMemberFcmPush({
      db,
      auth,
      admin,
      candidateIds: [recipientUid, target.id, targetId],
      type,
      title,
      body,
      data: { type, ...(data || {}) },
    });
    return res.status(200).json({ success: true });
  } catch (error) {
    console.error("[sendMemberNotification]", error);
    return res.status(500).json({ error: "INTERNAL" });
  }
}

module.exports = { sendMemberNotification };
