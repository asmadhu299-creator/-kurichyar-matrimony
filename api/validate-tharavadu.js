/**
 * Backend Validation Script for Father's and Mother's Tharavadu / Category fields
 * according to Kurichiyar customary marriage and exogamy rules.
 *
 * Rules:
 * 1. Both parents cannot belong to the same category:
 *    - Father = 'Bandhu' and Mother = 'Bandhu' is INVALID.
 *    - Father = 'Panthi' and Mother = 'Panthi' is INVALID.
 * 2. Cross combinations must be allowed and accepted as valid:
 *    - Father = 'Bandhu' and Mother = 'Panthi' is VALID.
 *    - Father = 'Panthi' and Mother = 'Bandhu' is VALID.
 */

/**
 * Normalizes category input to standardized token: "BANDHU" or "PANTHI".
 * Accepts English ('Bandhu', 'Panthi', 'Pandi') and Malayalam ('ബന്ധു', 'പന്തി').
 *
 * @param {string} category
 * @returns {"BANDHU" | "PANTHI" | string}
 */
function normalizeCategory(category) {
  if (!category) return "";
  const str = String(category).trim().toLowerCase();
  if (str.includes("bandhu") || str.includes("ബന്ധു")) {
    return "BANDHU";
  }
  if (
    str.includes("panthi") ||
    str.includes("pandi") ||
    str.includes("പന്തി")
  ) {
    return "PANTHI";
  }
  return str.toUpperCase();
}

/**
 * Validates Father's and Mother's category fields.
 *
 * @param {string} fatherCategory - Father's clan category ('Bandhu' / 'Panthi' / 'ബന്ധു' / 'പന്തി')
 * @param {string} motherCategory - Mother's clan category ('Bandhu' / 'Panthi' / 'ബന്ധു' / 'പന്തി')
 * @returns {{ success: boolean, isValid: boolean, message: string }}
 */
function validateTaravad(fatherCategory, motherCategory) {
  if (!fatherCategory || !motherCategory) {
    return {
      success: false,
      isValid: false,
      message: "അച്ഛന്റെയും അമ്മയുടെയും വിഭാഗങ്ങൾ (Category) നിർബന്ധമായും നൽകേണ്ടതാണ്.",
    };
  }

  const fCat = normalizeCategory(fatherCategory);
  const mCat = normalizeCategory(motherCategory);

  // 1. രണ്ടും ബന്ധു-ബന്ധു ആണെങ്കിൽ തടയുക (Invalid)
  if (fCat === "BANDHU" && mCat === "BANDHU") {
    return {
      success: false,
      isValid: false,
      message: "അനുവദനീയമല്ല: ബന്ധു-ബന്ധു വരാൻ പാടില്ല.",
    };
  }

  // 2. രണ്ടും പന്തി-പന്തി ആണെങ്കിൽ തടയുക (Invalid)
  if (fCat === "PANTHI" && mCat === "PANTHI") {
    return {
      success: false,
      isValid: false,
      message: "അനുവദനീയമല്ല: പന്തി-പന്തി വരാൻ പാടില്ല.",
    };
  }

  // 3. ബന്ധു-പന്തി അല്ലെങ്കിൽ പന്തി-ബന്ധു വന്നാൽ (Cross combination) അനുവദിക്കുക (Valid)
  if (
    (fCat === "BANDHU" && mCat === "PANTHI") ||
    (fCat === "PANTHI" && mCat === "BANDHU")
  ) {
    return {
      success: true,
      isValid: true,
      message: "സാധുവായ കോമ്പിനേഷൻ: വിവാഹബന്ധം അനുവദനീയമാണ്.",
    };
  }

  // മറ്റ് അപരിചിതമായ വിഭാഗങ്ങൾ ആണെങ്കിൽ
  return {
    success: false,
    isValid: false,
    message: "അസാധുവായ വിഭാഗം: തറവാട് വിഭാഗം ദയവായി പരിശോധിക്കുക.",
  };
}

/**
 * Serverless API handler (Vercel / Node.js)
 * Endpoints:
 *   POST /api/validate-tharavadu  { fatherCategory: "...", motherCategory: "..." }
 *   GET  /api/validate-tharavadu?fatherCategory=...&motherCategory=...
 */
async function handler(req, res) {
  // CORS Headers
  res.setHeader("Access-Control-Allow-Credentials", true);
  res.setHeader("Access-Control-Allow-Origin", "*");
  res.setHeader(
    "Access-Control-Allow-Methods",
    "GET,OPTIONS,PATCH,DELETE,POST,PUT"
  );
  res.setHeader(
    "Access-Control-Allow-Headers",
    "X-CSRF-Token, X-Requested-With, Accept, Accept-Version, Content-Length, Content-MD5, Content-Type, Date, X-Api-Version"
  );

  if (req.method === "OPTIONS") {
    return res.status(200).end();
  }

  const data = req.method === "POST" ? req.body || {} : req.query || {};
  const fatherCategory = data.fatherCategory || data.father_category || data.fatherCategoryName;
  const motherCategory = data.motherCategory || data.mother_category || data.motherCategoryName;

  const result = validateTaravad(fatherCategory, motherCategory);
  const statusCode = result.success ? 200 : 400;

  return res.status(statusCode).json({
    ...result,
    fatherCategory: fatherCategory || null,
    motherCategory: motherCategory || null,
  });
}

module.exports = handler;
module.exports.validateTaravad = validateTaravad;
module.exports.normalizeCategory = normalizeCategory;
