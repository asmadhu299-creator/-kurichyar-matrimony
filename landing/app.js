import { initializeApp } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-app.js";
import { getAuth, createUserWithEmailAndPassword } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-auth.js";
import { getFirestore, doc, onSnapshot, setDoc, serverTimestamp } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-firestore.js";
import { I18N } from "./i18n.js";
import { THARAVADU_57 } from "./tharavadu_57.js";

// Firebase-only web config (matches lib/firebase_options.dart).
const firebaseConfig = {
  apiKey: "AIzaSyBFLKV01T-XGVmHEV6QlBRHkVcaHejs0hc",
  authDomain: "kurichya-matrimony.firebaseapp.com",
  projectId: "kurichya-matrimony",
  storageBucket: "kurichya-matrimony.firebasestorage.app",
  messagingSenderId: "224732363568"
};

const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

let lang = "ml";
let lastConfig = null;
let localApkAvailable = false;

const LOCAL_APK_PATH = "./downloads/kurichiyar-matrimony.apk";
const byId = (id) => document.getElementById(id);
const safeHttpUrl = (raw) => /^https?:\/\//i.test(String(raw || "").trim()) ? String(raw).trim() : "";

function initLogoFallback() {
  const logo = byId("brand-logo");
  const badge = byId("logo-fallback");
  let triedFallback = false;
  logo.addEventListener("error", () => {
    if (!triedFallback && logo.dataset.fallback) {
      triedFallback = true;
      logo.src = logo.dataset.fallback;
      return;
    }
    logo.style.display = "none";
    badge.style.display = "inline-flex";
  });
}

function populateClanSelect(el, defaultIdx) {
  const prev = el.value !== "" ? el.value : String(defaultIdx);
  el.innerHTML = "";
  THARAVADU_57.forEach((item, idx) => {
    const label = lang === "ml" ? `${item.id}. ${item.name_ml}` : `${item.id}. ${item.name}`;
    el.add(new Option(label, String(idx)));
  });
  el.value = prev;
}

function renderInstallSection(cfg) {
  const d = I18N[lang];
  const apkBtn = byId("btn-install-apk");
  const remoteApk = safeHttpUrl(cfg?.apk_url || cfg?.apkUrl);
  const href = remoteApk || (localApkAvailable ? LOCAL_APK_PATH : "");

  if (href) {
    apkBtn.href = href;
    if (remoteApk) {
      apkBtn.target = "_blank";
      apkBtn.rel = "noopener";
    } else {
      apkBtn.removeAttribute("target");
      apkBtn.removeAttribute("rel");
    }
    apkBtn.setAttribute("download", "");
    apkBtn.className = "btn btn-primary";
    apkBtn.removeAttribute("aria-disabled");
    apkBtn.textContent = d.installApk;
  } else {
    apkBtn.href = LOCAL_APK_PATH;
    apkBtn.removeAttribute("target");
    apkBtn.removeAttribute("rel");
    apkBtn.className = "btn btn-disabled";
    apkBtn.setAttribute("aria-disabled", "true");
    apkBtn.textContent = d.installSoon;
  }
}

async function detectLocalApk() {
  try {
    const res = await fetch(LOCAL_APK_PATH, { method: "HEAD" });
    const ct = (res.headers.get("content-type") || "").toLowerCase();
    // Firebase Hosting rewrites missing files to /index.html (text/html).
    localApkAvailable = res.ok && !ct.includes("text/html");
  } catch (_) {
    localApkAvailable = false;
  }
  renderInstallSection(lastConfig);
}

function runCheck() {
  const d = I18N[lang];
  const a = THARAVADU_57[Number(byId("chk-a").value)];
  const b = THARAVADU_57[Number(byId("chk-b").value)];
  const resEl = byId("chk-result");
  if (!a || !b) return;
  const grpA = a.type === "PANDI" ? d.pandi : d.bandhu;
  const grpB = b.type === "PANDI" ? d.pandi : d.bandhu;
  const compatible = a.type !== b.type;
  resEl.className = compatible ? "status ok" : "status bad";
  resEl.textContent = `${grpA} × ${grpB}: ${compatible ? d.diffMoiety : d.sameMoiety}`;
}

function setRegStatus(msg, ok) {
  const el = byId("reg-status");
  el.className = ok ? "status ok" : "status bad";
  el.textContent = msg;
}

async function handleRegister(e) {
  e.preventDefault();
  const d = I18N[lang];
  const fullName = byId("reg-name").value.trim();
  const email = byId("reg-email").value.trim().toLowerCase();
  const password = byId("reg-password").value;
  const confirm = byId("reg-confirm").value;
  const phone = byId("reg-phone").value.trim();
  const age = Number(byId("reg-age").value);
  const gender = byId("reg-gender").value;
  const motherClan = THARAVADU_57[Number(byId("reg-mother-clan").value)];
  const fatherClan = THARAVADU_57[Number(byId("reg-father-clan").value)];
  const district = byId("reg-district").value.trim();

  if (fullName.length < 2) return setRegStatus(d.regInvalidName, false);
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return setRegStatus(d.regInvalidEmail, false);
  if (password.length < 6) return setRegStatus(d.regInvalidPassword, false);
  if (password !== confirm) return setRegStatus(d.regPasswordMismatch, false);
  if (!Number.isInteger(age) || age < 18 || age > 80) return setRegStatus(d.regInvalidAge, false);
  if (phone.replace(/\D/g, "").length < 10) return setRegStatus(d.regInvalidPhone, false);

  const submitBtn = byId("reg-submit");
  submitBtn.disabled = true;
  submitBtn.textContent = d.regSubmitting;

  try {
    const cred = await createUserWithEmailAndPassword(auth, email, password);
    await setDoc(doc(db, "kurichiyar_profiles", email), {
      uid: cred.user.uid,
      email,
      email_uid: email,
      full_name: fullName,
      name: fullName,
      phone,
      age,
      gender,
      mother_clan_id: motherClan ? motherClan.id : 0,
      mother_tharavadu: motherClan ? (lang === "ml" ? motherClan.name_ml : motherClan.name) : "",
      father_clan_id: fatherClan ? fatherClan.id : 0,
      father_tharavadu: fatherClan ? (lang === "ml" ? fatherClan.name_ml : fatherClan.name) : "",
      district,
      role: "member",
      approval_status: "pending",
      is_approved: false,
      isApproved: false,
      admin_approved: false,
      is_premium: false,
      is_lifetime_paid: false,
      subscription_tier: "free",
      subscription_status: "none",
      source: "web_landing",
      created_at: serverTimestamp(),
      updated_at: serverTimestamp()
    });
    byId("reg-form").reset();
    populateClanSelect(byId("reg-mother-clan"), 27);
    populateClanSelect(byId("reg-father-clan"), 0);
    setRegStatus(d.regSuccess, true);
  } catch (err) {
    const msg = err && err.code === "auth/email-already-in-use" ? d.regEmailExists : d.regFailed;
    setRegStatus(msg, false);
  } finally {
    submitBtn.disabled = false;
    submitBtn.textContent = I18N[lang].regSubmit;
  }
}

function applyLang(next) {
  lang = next;
  document.documentElement.lang = next;
  const d = I18N[next];
  document.title = d.title;
  document.querySelectorAll(".lang-bar button").forEach((b) => {
    b.classList.toggle("active", b.dataset.lang === next);
  });
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const k = el.dataset.i18n;
    if (d[k]) el.textContent = d[k];
  });
  byId("brand-logo").alt = d.title;
  populateClanSelect(byId("chk-a"), 0);
  populateClanSelect(byId("chk-b"), 27);
  populateClanSelect(byId("reg-mother-clan"), 27);
  populateClanSelect(byId("reg-father-clan"), 0);
  renderInstallSection(lastConfig);
  if (byId("chk-result").className.includes("status ")) runCheck();
}

initLogoFallback();
document.querySelectorAll(".lang-bar button").forEach((b) => {
  b.addEventListener("click", () => applyLang(b.dataset.lang));
});
byId("chk-btn").addEventListener("click", runCheck);
byId("reg-form").addEventListener("submit", handleRegister);

applyLang("ml");
detectLocalApk();

onSnapshot(doc(db, "site_config", "public_settings"), (snap) => {
  lastConfig = snap.exists() ? snap.data() : null;
  renderInstallSection(lastConfig);
}, () => {
  renderInstallSection(null);
});
