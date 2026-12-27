const { test } = require("node:test");
const assert = require("node:assert/strict");
const { publicProfile } = require("../public_profiles");
const { sendMemberNotification } = require("../member_notifications");

test("public profile contains only explicitly selected display fields", () => {
  const result = publicProfile({
    name: "Anu", age: 25, is_approved: true, email: "private@example.com",
    phone: "9999999999", guardian_phone: "8888888888", address: "Private",
    id_number: "secret", id_document_url: "https://example.com/id",
    arbitrary: { phone: "secret" }, photo_url: "https://example.com/photo"
  }, "opaque-id");
  assert.equal(result.id, "opaque-id");
  assert.equal(result.name, "Anu");
  for (const key of ["email", "phone", "guardian_phone", "address", "id_number",
    "id_document_url", "arbitrary"]) assert.equal(key in result, false);
});

test("unapproved, hidden and blocked profiles are not projected", () => {
  const base = { name: "Anu", age: 25, is_approved: true };
  for (const change of [{ is_approved: false }, { is_hidden: true },
    { is_blocked: true }, { is_stealth_active: true }, { age: 15 }]) {
    assert.equal(publicProfile({ ...base, ...change }, "id"), null);
  }
});

test("notification endpoint rejects missing and invalid tokens before database access", async () => {
  for (const authorization of ["", "Bearer invalid"]) {
    let status;
    const res = { status(code) { status = code; return this; }, json() { return this; } };
    await sendMemberNotification({ db: {}, admin: {}, auth: {
      async verifyIdToken() { throw Error("invalid"); }
    } }, { method: "POST", headers: { authorization }, body: {
      type: "interest", target_id: "victim"
    } }, res);
    assert.equal(status, 401);
  }
});
