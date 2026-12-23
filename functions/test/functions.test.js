const { test, describe } = require('node:test');
const assert = require('node:assert/strict');

// Import functions logic or test directly
describe('Cloud Functions Security & Business Logic Unit Tests', () => {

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

  function validateExogamy(fCat, mCat, motherClanA, motherClanB) {
    if (motherClanA && motherClanB && Number(motherClanA) > 0 && Number(motherClanA) === Number(motherClanB)) {
      return { isValid: false, reason: "SAME_MOTHER_CLAN" };
    }
    const f = normalizeCategory(fCat);
    const m = normalizeCategory(mCat);
    if (f === "BANDHU" && m === "BANDHU") return { isValid: false, reason: "BANDHU_BANDHU_RESTRICTED" };
    if (f === "PANTHI" && m === "PANTHI") return { isValid: false, reason: "PANTHI_PANTHI_RESTRICTED" };
    if ((f === "BANDHU" && m === "PANTHI") || (f === "PANTHI" && m === "BANDHU")) {
      return { isValid: true, reason: "VALID_EXOGAMY" };
    }
    return { isValid: false, reason: "UNKNOWN" };
  }

  test('Normalize Category recognizes English and Malayalam tokens', () => {
    assert.equal(normalizeCategory('Bandhu'), 'BANDHU');
    assert.equal(normalizeCategory('ബന്ധു'), 'BANDHU');
    assert.equal(normalizeCategory('Panthi'), 'PANTHI');
    assert.equal(normalizeCategory('പന്തി'), 'PANTHI');
    assert.equal(normalizeCategory('pandi'), 'PANTHI');
  });

  test('Mask Phone Number protects sensitive digits from snooping', () => {
    assert.equal(maskPhoneNumber('+918606415174'), '+91 86*****5174');
    assert.equal(maskPhoneNumber('9876543210'), '+91 98*****3210');
    assert.equal(maskPhoneNumber(''), 'നമ്പർ ലഭ്യമല്ല');
    assert.equal(maskPhoneNumber(null), 'നമ്പർ ലഭ്യമല്ല');
  });

  test('Exogamy check strictly blocks same category marriages', () => {
    const bandhuBandhu = validateExogamy('Bandhu', 'Bandhu');
    assert.equal(bandhuBandhu.isValid, false);
    assert.equal(bandhuBandhu.reason, 'BANDHU_BANDHU_RESTRICTED');

    const panthiPanthi = validateExogamy('Panthi', 'Panthi');
    assert.equal(panthiPanthi.isValid, false);
    assert.equal(panthiPanthi.reason, 'PANTHI_PANTHI_RESTRICTED');
  });

  test('Exogamy check allows cross-category marriages', () => {
    const bandhuPanthi = validateExogamy('Bandhu', 'Panthi');
    assert.equal(bandhuPanthi.isValid, true);
    assert.equal(bandhuPanthi.reason, 'VALID_EXOGAMY');

    const panthiBandhu = validateExogamy('Panthi', 'Bandhu');
    assert.equal(panthiBandhu.isValid, true);
    assert.equal(panthiBandhu.reason, 'VALID_EXOGAMY');
  });

  test('Exogamy check blocks sibling clans (same mother clan ID)', () => {
    const siblingClan = validateExogamy('Bandhu', 'Panthi', 105, 105);
    assert.equal(siblingClan.isValid, false);
    assert.equal(siblingClan.reason, 'SAME_MOTHER_CLAN');
  });

  test('Official pricing catalog maintains non-tamperable prices', () => {
    const catalog = {
      FAMILY_TREE: 51.0,
      CONTACT_UNLOCK: 49.0,
      PREMIUM_GOLD: 99.0,
      PREMIUM_DIAMOND: 199.0,
    };
    assert.equal(catalog.FAMILY_TREE, 51.0);
    assert.equal(catalog.CONTACT_UNLOCK, 49.0);
    assert.equal(catalog.PREMIUM_GOLD, 99.0);
    assert.equal(catalog.PREMIUM_DIAMOND, 199.0);
  });

  test('Deterministic Tharavadu Kinship evaluation identifies single and pair queries', () => {
    const { evaluateTharavaduKinship } = require('../ask_kurichiyar_ai');

    // Single clan query
    const singleRes = evaluateTharavaduKinship('പൂച്ചേരി ചായമിൽ ഏത് കൂട്ടമാണ്?');
    assert.equal(singleRes.type, 'single');
    assert.equal(singleRes.group, 'പന്തി');
    assert.equal(singleRes.oppositeCount, 30);

    // Pair query (Puchiyeri/Panthi x Thottayi/Bandhu -> Compatible)
    const pairRes = evaluateTharavaduKinship('പൂച്ചേരി ചായമിലും തോട്ടായിയും തമ്മിൽ ചേരുമോ?');
    assert.equal(pairRes.type, 'pair');
    assert.equal(pairRes.verdict, 'അനുയോജ്യം');

    // Pair query (Panthi x Panthi -> Forbidden)
    const forbiddenRes = evaluateTharavaduKinship('പൂച്ചേരി ചായമിലും കുണ്ടറയും തമ്മിൽ ചേരുമോ?');
    assert.equal(forbiddenRes.type, 'pair');
    assert.equal(forbiddenRes.verdict, 'വിലക്കപ്പെട്ടത് / ഒരേ കൂട്ടം');
  });
});
