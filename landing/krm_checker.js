import { THARAVADU_57 } from "./tharavadu_57.js";

const CHECKER_I18N = {
  ml: {
    heading: "പൊരുത്ത ചെക്കർ",
    groom: "വരന്റെ തറവാട്",
    bride: "വധുവിന്റെ തറവാട്",
    check: "പരിശോധിക്കുക",
    same: "ഒരേ ഗോത്രം — പൊരുത്തമില്ല",
    diff: "വ്യത്യസ്ത ഗോത്രം — പരിശോധനയ്ക്ക് അനുയോജ്യം",
    pandi: "പന്തി",
    bandhu: "ബന്ധു"
  },
  en: {
    heading: "Compatibility Checker",
    groom: "Groom's Tharavadu",
    bride: "Bride's Tharavadu",
    check: "Check Compatibility",
    same: "Same moiety — not compatible",
    diff: "Different moiety — eligible to proceed",
    pandi: "Panthi",
    bandhu: "Bandhu"
  },
  hi: {
    heading: "अनुकूलता जांच",
    groom: "वर का थरवाडु",
    bride: "वधू का थरवाडु",
    check: "अनुकूलता जांचें",
    same: "समान गोत्र — उपयुक्त नहीं",
    diff: "भिन्न गोत्र — आगे बढ़ सकते हैं",
    pandi: "पंथी",
    bandhu: "बंधु"
  }
};

export function initInlineChecker(getLang) {
  const selA = document.getElementById("chk-a");
  const selB = document.getElementById("chk-b");
  const btn = document.getElementById("chk-btn");
  const resEl = document.getElementById("chk-result");
  if (!selA || !selB || !btn || !resEl) return { refresh: () => {} };

  function fill(el, fallbackIdx, lang) {
    const prev = el.value !== "" ? el.value : String(fallbackIdx);
    el.innerHTML = "";
    THARAVADU_57.forEach((item, idx) => {
      const text = lang === "ml" ? `${item.id}. ${item.name_ml}` : `${item.id}. ${item.name}`;
      el.add(new Option(text, String(idx)));
    });
    el.value = prev;
  }

  function evaluate() {
    const d = CHECKER_I18N[getLang()] || CHECKER_I18N.ml;
    const a = THARAVADU_57[Number(selA.value)];
    const b = THARAVADU_57[Number(selB.value)];
    if (!a || !b) return;
    const grpA = a.type === "PANDI" ? d.pandi : d.bandhu;
    const grpB = b.type === "PANDI" ? d.pandi : d.bandhu;
    const ok = a.type !== b.type;
    resEl.textContent = `${grpA} × ${grpB}: ${ok ? d.diff : d.same}`;
    resEl.style.display = "block";
    resEl.style.background = ok ? "#dcfce7" : "#fee2e2";
    resEl.style.color = ok ? "#166534" : "#991b1b";
  }

  function refresh() {
    const lang = getLang();
    const d = CHECKER_I18N[lang] || CHECKER_I18N.ml;
    document.getElementById("chk-heading").textContent = d.heading;
    document.getElementById("chk-lbl-a").textContent = d.groom;
    document.getElementById("chk-lbl-b").textContent = d.bride;
    btn.textContent = d.check;
    fill(selA, 0, lang);
    fill(selB, 27, lang);
    if (resEl.style.display === "block") evaluate();
  }

  btn.addEventListener("click", evaluate);
  refresh();
  return { refresh };
}
