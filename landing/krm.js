import { initializeApp } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-app.js";
import { getAuth, GoogleAuthProvider, signInWithPopup, signOut, onAuthStateChanged } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-auth.js";
import { getFirestore, collection, query, where, onSnapshot, addDoc, deleteDoc, doc, serverTimestamp } from "https://www.gstatic.com/firebasejs/10.12.2/firebase-firestore.js";
import { initInlineChecker } from "./krm_checker.js";

const firebaseConfig = {
  apiKey: "AIzaSyBFLKV01T-XGVmHEV6QlBRHkVcaHejs0hc",
  authDomain: "kurichya-matrimony.firebaseapp.com",
  projectId: "kurichya-matrimony",
  storageBucket: "kurichya-matrimony.firebasestorage.app",
  messagingSenderId: "224732363568"
};

const PORTAL_URL = "https://kurichya-matrimony.web.app";
const app = initializeApp(firebaseConfig);
const auth = getAuth(app);
const db = getFirestore(app);

const I18N = {
  ml: {
    brandTitle: "കുറിച്യർ മാട്രിമോണി",
    brandSub: "കുറിച്യർ സമുദായ പ്ലാറ്റ്‌ഫോം",
    navAds: "പരസ്യങ്ങൾ",
    navChecker: "പൊരുത്ത ചെക്കർ",
    navAdmin: "അഡ്മിൻ",
    heroTitle: "കുറിച്യർ മാട്രിമോണി — വിശ്വാസ്യതയും പാരമ്പര്യവും",
    heroDesc: "രജിസ്ട്രേഷൻ, ലോഗിൻ, സമുദായ പരസ്യങ്ങൾ, ആപ്പ് ഡൗൺലോഡ് എന്നിവയ്ക്കുള്ള ഔദ്യോഗിക കേന്ദ്രം.",
    btnRegister: "രജിസ്റ്റർ",
    btnLogin: "ലോഗിൻ",
    btnGuest: "ഗസ്റ്റ് മോഡ്",
    btnAdminPanel: "അഡ്മിൻ പരസ്യ പാനൽ",
    qrHeading: "ആപ്പും ക്യുആറും",
    btnApk: "ആൻഡ്രോയിഡ് ആപ്പ്",
    adsTitle: "സമുദായ പരസ്യങ്ങളും വീഡിയോകളും",
    adsEmpty: "ഇപ്പോൾ പരസ്യങ്ങളൊന്നുമില്ല. അഡ്മിൻ പാനൽ വഴി വീഡിയോയോ പരസ്യമോ ചേർക്കാം.",
    openLink: "ലിങ്ക് തുറക്കുക",
    deleteBtn: "നീക്കുക",
    adminTitle: "അഡ്മിൻ പരസ്യം ചേർക്കുക",
    lblTitle: "പരസ്യ തലക്കെട്ട്",
    lblYoutube: "വീഡിയോ ലിങ്ക്",
    lblLink: "വെബ് ലിങ്ക്",
    lblActive: "നില",
    optActive: "സജീവം",
    optHidden: "മറച്ചത്",
    lblDesc: "വിവരണം",
    btnPublish: "പ്രസിദ്ധീകരിക്കുക",
    btnSignIn: "അഡ്മിൻ ലോഗിൻ",
    btnSignOut: "ലോഗ് ഔട്ട്",
    authNeeded: "പരസ്യം ചേർക്കാൻ അഡ്മിൻ ലോഗിൻ ചെയ്യുക.",
    authSignedIn: "ലോഗിൻ ചെയ്തത്: ",
    savedOk: "പരസ്യം സേവ് ചെയ്തു — വെബ്സൈറ്റിൽ അപ്‌ഡേറ്റ് ആയി.",
    saveErr: "സേവ് ചെയ്യാൻ കഴിഞ്ഞില്ല. അഡ്മിൻ അനുമതി പരിശോധിക്കുക."
  },
  en: {
    brandTitle: "Kurichiyar Matrimony",
    brandSub: "Official community platform",
    navAds: "Ads & Videos",
    navChecker: "Compatibility Checker",
    navAdmin: "Admin",
    heroTitle: "Kurichiyar Matrimony — Trust and Heritage",
    heroDesc: "Official portal for registration, login, community ads, videos, and app download.",
    btnRegister: "Register",
    btnLogin: "Login",
    btnGuest: "Guest Mode",
    btnAdminPanel: "Admin Ads Panel",
    qrHeading: "App & QR",
    btnApk: "Android APK",
    adsTitle: "Community Ads & Videos",
    adsEmpty: "No active ads yet. Add a video or ad from the Admin panel.",
    openLink: "Open Link",
    deleteBtn: "Remove",
    adminTitle: "Add Community Ad / Video",
    lblTitle: "Ad Title",
    lblYoutube: "Video Link (Optional)",
    lblLink: "Target Link (Optional)",
    lblActive: "Status",
    optActive: "Active (Visible)",
    optHidden: "Draft / Hidden",
    lblDesc: "Description",
    btnPublish: "Publish Ad",
    btnSignIn: "Admin Sign In",
    btnSignOut: "Sign Out",
    authNeeded: "Sign in as admin to publish or remove ads.",
    authSignedIn: "Signed in: ",
    savedOk: "Ad saved and updated live.",
    saveErr: "Could not save ad. Check admin permissions."
  },
  hi: {
    brandTitle: "कुरिचियार मैट्रिमोनी",
    brandSub: "आधिकारिक समुदाय मंच",
    navAds: "विज्ञापन",
    navChecker: "अनुकूलता जांच",
    navAdmin: "व्यवस्थापक",
    heroTitle: "कुरिचियार मैट्रिमोनी — विश्वास और परंपरा",
    heroDesc: "पंजीकरण, लॉगिन, समुदाय विज्ञापन, वीडियो और ऐप डाउनलोड का आधिकारिक मंच।",
    btnRegister: "पंजीकरण",
    btnLogin: "लॉगिन",
    btnGuest: "अतिथि दृश्य",
    btnAdminPanel: "विज्ञापन पैनल",
    qrHeading: "ऐप और कोड",
    btnApk: "एंड्रॉइड ऐप",
    adsTitle: "समुदाय विज्ञापन और वीडियो",
    adsEmpty: "अभी कोई सक्रिय विज्ञापन नहीं है। व्यवस्थापक पैनल से जोड़ें।",
    openLink: "लिंक खोलें",
    deleteBtn: "हटाएं",
    adminTitle: "नया विज्ञापन / वीडियो जोड़ें",
    lblTitle: "विज्ञापन शीर्षक",
    lblYoutube: "वीडियो लिंक",
    lblLink: "वेब लिंक",
    lblActive: "स्थिति",
    optActive: "सक्रिय",
    optHidden: "छिपा हुआ",
    lblDesc: "विवरण",
    btnPublish: "प्रकाशित करें",
    btnSignIn: "व्यवस्थापक लॉगिन",
    btnSignOut: "लॉग आउट",
    authNeeded: "विज्ञापन जोड़ने के लिए व्यवस्थापक लॉगिन करें।",
    authSignedIn: "लॉगिन खाता: ",
    savedOk: "विज्ञापन सहेजा गया और लाइव अपडेट हुआ।",
    saveErr: "सहेजा नहीं जा सका। व्यवस्थापक अनुमति जांचें।"
  }
};

let lang = "ml";
let currentUser = null;
let lastAds = [];
let checkerApi = null;

const byId = (id) => document.getElementById(id);
const esc = (s = "") => String(s).replace(/[&<>"']/g, (m) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[m]));
const safeUrl = (u) => /^https?:\/\//i.test(String(u || "").trim()) ? String(u).trim() : "";

function extractYouTubeId(url) {
  const m = String(url || "").match(/(?:youtu\.be\/|youtube\.com\/(?:watch\?v=|shorts\/|embed\/))([A-Za-z0-9_-]{11})/);
  return m ? m[1] : null;
}

function renderQr() {
  const slot = byId("qrSlot");
  if (typeof window.qrcode !== "function") {
    slot.textContent = "kurichya-matrimony.web.app";
    return;
  }
  const qr = window.qrcode(0, "M");
  qr.addData(PORTAL_URL);
  qr.make();
  slot.innerHTML = qr.createSvgTag({ cellSize: 4, margin: 0, scalable: true });
}

function renderAds() {
  const d = I18N[lang];
  const list = byId("adsList");
  if (!lastAds.length) {
    list.innerHTML = `<div class="ad-card"><p>${esc(d.adsEmpty)}</p></div>`;
    return;
  }
  list.innerHTML = lastAds.map((ad) => {
    const ytId = extractYouTubeId(ad.youtube_url || "");
    const videoHtml = ytId
      ? `<div class="video-frame"><iframe src="https://www.youtube-nocookie.com/embed/${encodeURIComponent(ytId)}" title="${esc(ad.title)}" allowfullscreen loading="lazy"></iframe></div>`
      : "";
    const target = safeUrl(ad.target_url);
    const linkHtml = target ? `<a class="btn-gold" href="${esc(target)}" target="_blank" rel="noopener noreferrer">${esc(d.openLink)}</a>` : "";
    const delHtml = currentUser ? `<button class="btn-danger" data-del="${esc(ad.id)}">${esc(d.deleteBtn)}</button>` : "";
    return `<article class="ad-card">${videoHtml}<h3>${esc(ad.title)}</h3><p>${esc(ad.description || "")}</p><div class="row">${linkHtml}${delHtml}</div></article>`;
  }).join("");
}

function applyLang(next) {
  lang = next;
  document.documentElement.lang = next;
  const d = I18N[next];
  document.title = d.brandTitle;
  document.querySelectorAll(".lang-btn").forEach((b) => b.classList.toggle("active", b.dataset.lang === next));
  document.querySelectorAll("[data-i18n]").forEach((el) => {
    const k = el.dataset.i18n;
    if (d[k]) el.textContent = d[k];
  });
  byId("customLogoImg").alt = d.brandTitle;
  byId("adminAuthStatus").textContent = currentUser ? `${d.authSignedIn}${currentUser.email || ""}` : d.authNeeded;
  renderAds();
  renderApkRelease();
  if (checkerApi) checkerApi.refresh();
}

function initLogo() {
  const img = byId("customLogoImg");
  const svg = byId("defaultLogoSvg");
  img.addEventListener("error", () => {
    img.style.display = "none";
    svg.style.display = "block";
  });
}

let versionControlData = null;
let publicSettingsData = null;
let unsubPublicSettingsFallback = null;

function ensureApkMetaElements(anchor) {
  if (!anchor || !anchor.parentElement) return { badge: null, notes: null };
  let badge = byId("apkVersionBadge");
  if (!badge) {
    badge = document.createElement("div");
    badge.id = "apkVersionBadge";
    badge.style.cssText = "display:none;margin-top:8px;padding:3px 10px;border-radius:999px;background:#f1f5f9;color:#0a1628;font-size:0.76rem;font-weight:700;word-break:break-word;";
    anchor.insertAdjacentElement("afterend", badge);
  }
  let notes = byId("apkReleaseNotes");
  if (!notes) {
    notes = document.createElement("div");
    notes.id = "apkReleaseNotes";
    notes.style.cssText = "display:none;margin-top:6px;padding:8px 10px;border-radius:8px;background:#f8f4ec;border:1px solid rgba(212,175,106,0.35);color:#334155;font-size:0.76rem;line-height:1.45;text-align:left;white-space:pre-line;max-height:110px;overflow-y:auto;";
    badge.insertAdjacentElement("afterend", notes);
  }
  return { badge, notes };
}

function getApkButtons() {
  const nodes = document.querySelectorAll('#apkLink, [data-apk-download], a[href*="#/download"], a[href*="/download/app.apk"]');
  return Array.from(new Set(nodes));
}

function formatVersionBadge(vc) {
  const versionName = String(vc?.latestVersionName ?? vc?.versionName ?? "").trim();
  const rawCode = vc?.latestVersionCode ?? vc?.versionCode;
  const versionCode = rawCode !== undefined && rawCode !== null && String(rawCode).trim() !== ""
    ? String(rawCode).trim()
    : "";
  if (versionName && versionCode) return `v${versionName} (Build ${versionCode})`;
  if (versionName) return `v${versionName}`;
  if (versionCode) return `Build ${versionCode}`;
  return "";
}

function renderApkRelease() {
  const primaryApk = safeUrl(versionControlData?.apkDownloadUrl) || safeUrl(versionControlData?.apk_url);
  const fallbackApk = safeUrl(publicSettingsData?.apk_url || publicSettingsData?.apkUrl);
  const apk = primaryApk || fallbackApk;
  const buttons = getApkButtons();

  buttons.forEach((btn) => {
    if (!btn.dataset.defaultHref) {
      btn.dataset.defaultHref = btn.getAttribute("href") || "";
    }
    if (apk) {
      btn.href = apk;
      btn.target = "_blank";
      btn.rel = "noopener noreferrer";
      btn.setAttribute("download", "");
    } else if (btn.dataset.defaultHref) {
      btn.href = btn.dataset.defaultHref;
      btn.removeAttribute("target");
      btn.removeAttribute("rel");
      btn.removeAttribute("download");
    }
  });

  const primaryBtn = byId("apkLink") || buttons[0] || null;
  const { badge, notes } = ensureApkMetaElements(primaryBtn);
  const versionText = formatVersionBadge(versionControlData);
  const releaseNotes = String(versionControlData?.releaseNotes ?? versionControlData?.release_notes ?? "").trim();

  if (badge) {
    badge.textContent = versionText;
    badge.style.display = versionText ? "inline-block" : "none";
  }
  if (notes) {
    notes.textContent = releaseNotes;
    notes.style.display = releaseNotes ? "block" : "none";
  }
}

function syncPublicSettingsFallback() {
  const hasPrimaryApk = Boolean(
    safeUrl(versionControlData?.apkDownloadUrl) || safeUrl(versionControlData?.apk_url)
  );
  if (hasPrimaryApk) {
    if (unsubPublicSettingsFallback) {
      unsubPublicSettingsFallback();
      unsubPublicSettingsFallback = null;
    }
    return;
  }
  if (unsubPublicSettingsFallback) return;
  unsubPublicSettingsFallback = onSnapshot(doc(db, "site_config", "public_settings"), (snap) => {
    publicSettingsData = snap.exists() ? snap.data() : null;
    renderApkRelease();
  }, () => {
    publicSettingsData = null;
    renderApkRelease();
  });
}

function subscribeApkRelease() {
  onSnapshot(doc(db, "app_config", "version_control"), (snap) => {
    versionControlData = snap.exists() ? snap.data() : null;
    syncPublicSettingsFallback();
    renderApkRelease();
  }, () => {
    versionControlData = null;
    syncPublicSettingsFallback();
    renderApkRelease();
  });
}

onAuthStateChanged(auth, (user) => {
  currentUser = user;
  byId("btnAdminSignIn").classList.toggle("hidden", !!user);
  byId("btnAdminSignOut").classList.toggle("hidden", !user);
  applyLang(lang);
});

byId("btnAdminSignIn").addEventListener("click", () => signInWithPopup(auth, new GoogleAuthProvider()).catch(() => {}));
byId("btnAdminSignOut").addEventListener("click", () => signOut(auth));
byId("btnToggleAdmin").addEventListener("click", () => byId("adminSection").classList.toggle("hidden"));
byId("navAdminLink").addEventListener("click", () => byId("adminSection").classList.remove("hidden"));

byId("adForm").addEventListener("submit", async (e) => {
  e.preventDefault();
  const msg = byId("adminMsg");
  try {
    await addDoc(collection(db, "site_ads"), {
      title: byId("adTitle").value.trim(),
      youtube_url: byId("adYoutube").value.trim(),
      target_url: byId("adLink").value.trim(),
      is_active: byId("adActive").value === "true",
      description: byId("adDesc").value.trim(),
      created_at: serverTimestamp()
    });
    e.target.reset();
    msg.textContent = I18N[lang].savedOk;
  } catch (_) {
    msg.textContent = I18N[lang].saveErr;
  }
});

byId("adsList").addEventListener("click", async (e) => {
  const btn = e.target.closest("button[data-del]");
  if (!btn) return;
  try {
    await deleteDoc(doc(db, "site_ads", btn.dataset.del));
  } catch (_) {
    byId("adminMsg").textContent = I18N[lang].saveErr;
  }
});

document.querySelectorAll(".lang-btn").forEach((b) => b.addEventListener("click", () => applyLang(b.dataset.lang)));
initLogo();
renderQr();
checkerApi = initInlineChecker(() => lang);
applyLang("ml");
subscribeApkRelease();

const q = query(collection(db, "site_ads"), where("is_active", "==", true));
onSnapshot(q, (snap) => {
  lastAds = snap.docs
    .map((d) => ({ id: d.id, ...d.data() }))
    .sort((a, b) => (b.created_at?.seconds || 0) - (a.created_at?.seconds || 0));
  renderAds();
}, () => {
  lastAds = [];
  renderAds();
});
