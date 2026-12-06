const functions = require("firebase-functions");
const admin = require("firebase-admin");
const cors = require("cors")({ origin: true });
const crypto = require("crypto");
const nodemailer = require("nodemailer");

if (!admin.apps.length) {
  admin.initializeApp();
}

const db = admin.firestore();
const auth = admin.auth();

const otpTransporter = nodemailer.createTransport({
  host: "smtp.gmail.com",
  port: 465,
  secure: true,
  auth: {
    user: process.env.GMAIL_USER || "kurichiyarmatrimony@gmail.com",
    pass: process.env.GMAIL_APP_PASS || "pokfhfyuejkbmmbl",
  },
});

// Authoritative Super Admin identifiers
const SUPER_ADMIN_PHONES = ["8606415174", "8129057934", "+918606415174", "+918129057934"];
const SUPER_ADMIN_EMAILS = ["kuricha8@gmail.com", "support@kurichiyar.com"];

// Official Pricing Catalog (Authoritative Backend Source of Truth)
const OFFICIAL_PRICE_CATALOG = {
  "FAMILY_TREE": 51.0,
  "LIFETIME_ACCESS": 51.0,
  "CONTACT_UNLOCK": 49.0,
  "PREMIUM_GOLD": 99.0,
  "PREMIUM_DIAMOND": 199.0,
  "PREMIUM_PLATINUM": 299.0,
  "STEALTH_MODE": 149.0,
  "COIN_SLOT": 200.0,
  "MEMBERSHIP": 29.0
};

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

/**
 * Validates if the authenticated user has App Admin privileges.
 */
async function verifyAdminPrivileges(userRecord, uid) {
  // 1. Check custom claims
  if (userRecord?.customClaims?.admin === true || userRecord?.admin === true) {
    return true;
  }

  // 2. Check known super admin phone or email
  const phone = (userRecord?.phoneNumber || "").replace(/\D/g, "");
  const email = (userRecord?.email || "").toLowerCase().trim();

  if (SUPER_ADMIN_PHONES.some(p => p.replace(/\D/g, "") === phone)) {
    return true;
  }
  if (SUPER_ADMIN_EMAILS.includes(email)) {
    return true;
  }

  // 3. Check Firestore kurichiyar_profiles role
  if (uid) {
    const profileSnap = await db.collection("kurichiyar_profiles").doc(uid).get();
    if (profileSnap.exists) {
      const data = profileSnap.data();
      if (data?.role === "admin" || data?.role === "super_admin") {
        return true;
      }
    }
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
      const callerUid = decodedToken.uid;

      const { targetUserId, paymentId, amount } = req.body || {};
      if (!targetUserId) {
        return res.status(400).json({ success: false, error: "targetUserId is required" });
      }

      if (callerUid === targetUserId) {
        // Own profile, immediately retrieve
        const profileSnap = await db.collection("kurichiyar_profiles").doc(targetUserId).get();
        const phone = profileSnap.data()?.phone || profileSnap.data()?.contactNumber || "";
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
      if (existingUnlock.exists) {
        const targetProfile = await db.collection("kurichiyar_profiles").doc(targetUserId).get();
        const realPhone = targetProfile.data()?.phone || targetProfile.data()?.contactNumber || "";
        return res.status(200).json({
          success: true,
          unlocked: true,
          alreadyUnlocked: true,
          phoneNumber: realPhone,
          message: "Contact already unlocked."
        });
      }

      // 2. Verify payment or active premium status
      let isVerifiedUnlock = false;

      // Check caller's profile for active premium
      const callerProfile = await db.collection("kurichiyar_profiles").doc(callerUid).get();
      const callerData = callerProfile.data() || {};
      if (callerData.is_premium === true || callerData.is_lifetime_paid === true) {
        isVerifiedUnlock = true;
      }

      // Or check if paymentId is verified in user_payments
      if (paymentId) {
        const paymentSnap = await db.collection("user_payments").doc(paymentId).get();
        if (paymentSnap.exists) {
          const pData = paymentSnap.data();
          if (pData.user_id === callerUid && (pData.status === "PAID" || pData.status === "SUCCESS")) {
            isVerifiedUnlock = true;
          }
        }
      }

      // If neither is present, check payment amount and require valid verified transaction
      if (!isVerifiedUnlock) {
        return res.status(402).json({
          success: false,
          unlocked: false,
          error: "PAYMENT_REQUIRED",
          requiredAmount: OFFICIAL_PRICE_CATALOG.CONTACT_UNLOCK,
          message: "Please complete ₹49 contact unlock payment or upgrade to Premium."
        });
      }

      // 3. Persist unlock securely via Admin SDK
      await db.collection("unlocked_contacts").doc(unlockDocId).set({
        user_id: callerUid,
        target_user_id: targetUserId,
        amount: amount || OFFICIAL_PRICE_CATALOG.CONTACT_UNLOCK,
        payment_id: paymentId || "VERIFIED_SERVER_SESSION",
        verified_by: "SERVER_CLOUD_FUNCTION",
        unlocked_at: admin.firestore.FieldValue.serverTimestamp()
      }, { merge: true });

      // 4. Retrieve real target phone number
      const targetSnap = await db.collection("kurichiyar_profiles").doc(targetUserId).get();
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
      let isAdmin = false;

      if (authHeader.startsWith("Bearer ")) {
        try {
          const idToken = authHeader.split("Bearer ")[1];
          const decoded = await auth.verifyIdToken(idToken);
          callerUid = decoded.uid;
          isAdmin = decoded.admin === true;
        } catch (_) {
          // Token invalid or expired
        }
      }

      const targetUserId = req.query.targetUserId || req.body?.targetUserId;
      if (!targetUserId) {
        return res.status(400).json({ success: false, error: "targetUserId is required" });
      }

      const targetSnap = await db.collection("kurichiyar_profiles").doc(targetUserId).get();
      if (!targetSnap.exists) {
        return res.status(404).json({ success: false, error: "Profile not found" });
      }

      const targetData = targetSnap.data() || {};
      const realPhone = targetData.phone || targetData.contactNumber || "";
      const maskedPhone = maskPhoneNumber(realPhone);

      // Rule 1: Viewing own profile
      if (callerUid && callerUid === targetUserId) {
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

      // Rule 3: Check unlocked_contacts collection
      if (callerUid) {
        const unlockDocId = `${callerUid}_${targetUserId}`;
        const unlockSnap = await db.collection("unlocked_contacts").doc(unlockDocId).get();
        if (unlockSnap.exists) {
          return res.status(200).json({
            success: true,
            isUnlocked: true,
            phoneNumber: realPhone
          });
        }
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

      const { targetUserId, status, rejectionReason } = req.body || {};
      if (!targetUserId || !status) {
        return res.status(400).json({ success: false, error: "targetUserId and status are required" });
      }

      const normalizedStatus = String(status).toUpperCase();
      const isApproved = normalizedStatus === "APPROVED";

      const updates = {
        approval_status: normalizedStatus,
        account_status: normalizedStatus,
        registration_status: normalizedStatus,
        is_approved: isApproved,
        is_verified: isApproved,
        reviewed_by: reviewerUid,
        reviewed_at: admin.firestore.FieldValue.serverTimestamp()
      };

      if (rejectionReason) {
        updates.rejection_reason = rejectionReason;
      }

      const batch = db.batch();
      batch.set(db.collection("kurichiyar_profiles").doc(targetUserId), updates, { merge: true });
      batch.set(db.collection("users").doc(targetUserId), updates, { merge: true });

      // Record audit entry
      const auditRef = db.collection("activity_logs").doc();
      batch.set(auditRef, {
        action: `PROFILE_REVIEW_${normalizedStatus}`,
        target_user_id: targetUserId,
        performed_by: reviewerUid,
        timestamp: admin.firestore.FieldValue.serverTimestamp(),
        metadata: { status: normalizedStatus, rejectionReason }
      });

      await batch.commit();

      return res.status(200).json({
        success: true,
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
exports.sendEmailOtp = functions.https.onRequest(async (req, res) => {
  return cors(req, res, async () => {
    try {
      if (req.method !== "POST") {
        return res.status(405).json({ success: false, error: "Only POST method allowed" });
      }

      const { email, otp } = req.body || {};
      if (!email || !otp) {
        return res.status(400).json({ success: false, error: "email and otp are required" });
      }

      const cleanEmail = String(email).trim().toLowerCase();
      const cleanOtp = String(otp).trim();

      // 1. Store in email_otps collection with 15-min expiry
      await db.collection("email_otps").doc(cleanEmail).set({
        otp: cleanOtp,
        createdAt: admin.firestore.FieldValue.serverTimestamp(),
        expiresAt: Date.now() + (15 * 60 * 1000),
      });

      // 2. Queue in mail collection for Firebase Trigger Email extension
      try {
        await db.collection("mail").add({
          to: [cleanEmail],
          message: {
            subject: "Your OTP Code for Kurichiyar Matrimony",
            text: `Your OTP code is: ${cleanOtp}. Please use this to verify your account.`,
            html: `<p>Your OTP code is: <b>${cleanOtp}</b></p>`,
          },
        });
      } catch (e) {
        console.warn("[sendEmailOtp] Failed to queue in mail collection:", e);
      }

      // 3. Attempt direct SMTP email dispatch via Nodemailer
      const mailOptions = {
        from: '"Kurichiyar Matrimony" <kurichiyarmatrimony@gmail.com>',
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

      try {
        const info = await otpTransporter.sendMail(mailOptions);
        console.log("✅ [sendEmailOtp] Email sent successfully via Nodemailer:", info.response);
        return res.status(200).json({
          success: true,
          messageId: info.messageId,
          message: `OTP email successfully sent to ${cleanEmail}`
        });
      } catch (smtpErr) {
        console.error("❌ [sendEmailOtp] Direct Nodemailer SMTP delivery error:", smtpErr);
        return res.status(200).json({
          success: true,
          fallback: true,
          message: `OTP queued for delivery to ${cleanEmail}`
        });
      }
    } catch (error) {
      console.error("[sendEmailOtp] Fatal Error:", error);
      return res.status(500).json({ success: false, error: error.message });
    }
  });
});

