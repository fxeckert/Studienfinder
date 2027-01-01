//  Deutsche Sätze aus den Begründungen der Engine.
//  Die Engine nennt zu jeder Bedingung zuerst den Namen aus der Regel, oft auf Englisch: „HIV infection“: nicht im
//  Profil (…). Die Seite zeigt darüber schon die deutsche Kurzfassung des Kriteriums. Deshalb trennt `explain` den
//  Namen ab und sagt nur, was in den Angaben steht.

const months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"];

export function germanDate(iso: string): string {
  const [year, month, day] = iso.split("-").map(Number);
  return day ? `${day}. ${months[month! - 1]} ${year}` : `${months[month! - 1]} ${year}`;
}

// MARK: Zahlen, Zeichen, Einheiten (wie EngineTextFormatter.swift, dazu lesbare Einheiten)

export function germanReason(text: string): string {
  return text
    .split(/(„[^“]*“)/)
    .map((part, index) => (index % 2 ? part : symbols(normLimits(decimalCommas(units(isoDates(part)))))))
    .join("");
}

const isoDates = (text: string) =>
  text.replace(/\b(\d{4})-(\d{2})-(\d{2})\b/g, (date, _year, month, day) =>
    +month >= 1 && +month <= 12 && +day >= 1 && +day <= 31 ? germanDate(date) : date);

const units = (text: string) =>
  text
    .replaceAll("mL/min/{1.73_m2}", "ml/min/1,73 m²").replaceAll("umol/L", "µmol/l").replaceAll("mm[Hg]", "mmHg").replaceAll("kg/m2", "kg/m²")
    .replace(/ ?(10\*9\/L|\/nL)/g, " × 10⁹/l")
    .replace(/(?<=\d )(mmol|mg|g|U|pg|mL)\/(dL|mL|L|min)\b/g, (unit) => unit.replaceAll("L", "l"))
    .replace(/ ?x ?ULN\b/g, " × ONG").replace(/ ?x ?LLN\b/g, " × UNG");

const decimalCommas = (text: string) => text.replace(/(?<![\d.,])(\d+)\.(\d+)(?![.,]?\d)/g, "$1,$2");

const normSide = (tag: string) => (tag === "ONG" ? "oberen" : "unteren");

const normLimits = (text: string) =>
  text
    .replace(/(\d+(?:,\d+)?)–(\d+(?:,\d+)?) ?× ?(ONG|UNG)\b/g, (_, low, high, tag) => `das ${low}- bis ${high}-Fache der ${normSide(tag)} Normgrenze`)
    .replace(/( = )?(\d+(?:,\d+)?) ?× ?(ONG|UNG)\b/g, (_, equals, factor, tag) => `${equals ? ", das ist das" : "das"} ${factor}-Fache der ${normSide(tag)} Normgrenze`);

const words: Record<string, string> = {
  "≤": "höchstens", "≥": "mindestens", "<": "unter", ">": "über", "≈": "entspricht etwa", "≠": "ungleich",
};

const symbols = (text: string) => text.replace(/(^|[\s(])([≤≥<>≈≠]) /g, (_, before, symbol) => `${before}${words[symbol]} `);

// MARK: Biomarker (wie BiomarkerReasonText in EngineTextFormatter.swift)

const findings: Record<string, string> = {
  positive: "positiv", negative: "negativ", mutated: "Mutation nachgewiesen", wildtype: "keine Mutation (Wildtyp)",
  amplified: "amplifiziert", fusion_rearrangement: "Fusion oder Umlagerung", overexpressed: "überexprimiert",
  low: "niedrig", high: "hoch", deleted: "Deletion", other: "anderer Befund",
};
const finding = (code: string) => findings[code] ?? code;

const knownVariants: Record<string, string> = {
  "exon 19 deletion": "Exon-19-Deletion", "exon 20 insertion": "Exon-20-Insertion", "exon 21 l858r": "L858R (Exon 21)",
  germline: "vererbt (Keimbahn)", somatic: "nur im Tumor (somatisch)", "ish positive": "ISH positiv", "ish negative": "ISH negativ",
  "ihc 2+, ish negative": "IHC 2+, ISH negativ", other: "andere Variante",
};
const variantWords: Record<string, string> = {
  exon: "Exon", deletion: "Deletion", insertion: "Insertion", mutation: "Mutation", mutations: "Mutationen",
  positive: "positiv", negative: "negativ", or: "oder", and: "und", amplification: "Amplifikation", fusion: "Fusion",
  rearrangement: "Umlagerung", other: "andere", skipping: "Skipping", germline: "vererbt", pathogenic: "krankheitsauslösend",
};
const variant = (text: string) =>
  knownVariants[text.toLowerCase()] ?? text.replace(/\b[A-Za-z]+\b/g, (word) => variantWords[word.toLowerCase()] ?? word);

function germanFinding(text: string): string {
  let m = /^Befund „(.*)“, gefordert „(.*)“$/.exec(text);
  if (m) return `Befund „${finding(m[1]!)}“, gefordert „${finding(m[2]!)}“`;
  m = /^Befund „(.*)“ nicht eindeutig vergleichbar mit „(.*)“$/.exec(text);
  if (m) return `Befund „${finding(m[1]!)}“ nicht eindeutig vergleichbar mit „${finding(m[2]!)}“`;
  m = /^Variante nicht angegeben \(gefordert (.*)\)$/.exec(text);
  if (m) return `Variante nicht angegeben (gefordert: ${variant(m[1]!)})`;
  m = /^Variante (.*) – ob „(.*)“ zutrifft, ist nicht automatisch entscheidbar$/.exec(text);
  if (m) return `Variante ${variant(m[1]!)} – ob „${variant(m[2]!)}“ zutrifft, ist nicht automatisch entscheidbar`;
  m = /^Variante (.*), gefordert (.*)$/.exec(text);
  if (m) return `Variante ${variant(m[1]!)}, gefordert ${variant(m[2]!)}`;
  m = /^(\S+)(?: \((.*)\))?$/.exec(text);
  if (m && m[1]! in findings) return finding(m[1]!) + (m[2] ? ` (${variant(m[2])})` : "");
  return text;
}

// MARK: Eine Bedingung erklären

export interface RuleCondition {
  kind?: string;
  label?: string | null;
  marker?: string | null;
}

export interface Explanation {
  /** Englischer Name der Bedingung aus der Regel. Nur nötig, wenn ein Kriterium mehrere Bedingungen hat. */
  name: string | null;
  text: string;
  /** Die Bedingung kommt in den Angaben nicht vor oder ist dort verneint. */
  absent: boolean;
}

/** Sagt zu einer Bedingung, was in den Angaben steht. `age`: Alter in vollendeten Jahren. */
export function explain(raw: string, condition: RuleCondition, exclusion: boolean, age: number): Explanation {
  let reason = raw, excluded = exclusion;
  while (reason.startsWith("NICHT[") && reason.endsWith("]")) {
    reason = reason.slice("NICHT[".length, -1);
    excluded = !excluded;
  }
  // `name` ist ein englischer Name aus der Regel, `subject` ein deutscher der Engine, etwa „Hämoglobin“.
  let name: string | null = null, subject: string | null = null, text = reason;
  const quoted = /^„(.*?)“:? (.*)$/.exec(reason), own = condition.label || condition.marker;
  if (quoted) [name, text] = [quoted[1]!, quoted[2]!];
  else if (own && reason.startsWith(`${own}: `)) [name, text] = [own, reason.slice(own.length + 2)];
  else {
    const named = /^([^:„]{2,60}): (.*)$/.exec(reason);
    if (named) [subject, text] = [named[1]!, named[2]!];
  }
  if (condition.kind === "biomarker" && condition.marker) {
    const marker = condition.marker.trim();
    text = germanFinding(text);
    [name, subject] = [null, text.startsWith("Hormonrezeptor") ? null : (markerNames[marker] ?? marker)];
  }

  const say = (text: string, absent = false): Explanation => {
    const german = germanReason(subject ? `${subject}: ${text}` : text)
      .replace(/(unter|über) das ([\d,]+)-Fache\b/g, "$1 dem $2-Fachen")
      .replace(", gefordert ", excluded ? "; ausgeschlossen: " : ", gefordert ");
    return { name, text: sentence(german), absent };
  };

  // Hämoglobin steht im Profil oft in mmol/l, im Register meist in g/dl.
  let m = /^([\d.]+) mmol\/L, (gefordert .* g\/dL)$/.exec(text);
  if (m && subject === "Hämoglobin") return say(`${m[1]} mmol/L (entspricht ${(Number(m[1]) * 1.611).toFixed(1)} g/dL), ${m[2]}`);
  // Die Engine rundet das Alter in Begründungen kaufmännisch (61,5 Jahre → „62“); hier zählt das vollendete Jahr.
  m = /^Alter \d+ Jahre, (.*)$/.exec(text);
  if (m) return say(`${age} Jahre alt, ${m[1]}`);
  if (/^nicht im Profil \(.*vollständig bestätigt\)$/.test(text)) return say("kommt in den Angaben nicht vor", true);
  if (text === "nein (männlich)") return { name: null, text: "Trifft auf Männer nicht zu.", absent: true };
  if (text === "laut Profil ausgeschlossen") return say("in den Angaben ausdrücklich verneint", true);
  m = /^im Profil \((.*)\)$/.exec(text);
  if (m) return say(`angegeben: ${m[1]}`);
  m = /^(.*) gehört zur selben Klasse, ob gemeint, ist offen$/.exec(text);
  if (m) return say(`angegeben: ${m[1]}. Ob das hier gemeint ist, bleibt offen`);
  m = /^(\d+) passende Therapielinie\(n\), gefordert (.*)$/.exec(text);
  if (m) return say(`${m[1] === "0" ? "keine" : m[1]} passende Therapielinie${Number(m[1]) > 1 ? "n" : ""} angegeben, gefordert ${m[2]!.replace("> ", "mehr als ").replace("< ", "weniger als ")}`);
  m = /^Stadium nach (.*) nicht im Profil$/.exec(text);
  if (m) return say(m[1] === "OTHER" ? "kein Stadium nach diesem System angegeben" : `kein Stadium nach ${stageSystem(m[1]!)} angegeben`);
  if (/^Gewebeart fehlt \(/.test(text)) return say("Gewebeart nicht angegeben");
  m = /^Stadium (.*) \((.*)\), gefordert (.*)$/.exec(text);
  if (m) return say(`Stadium ${m[1]} (${stageSystem(m[2]!)}), gefordert ${m[3]!.replaceAll("/", ", ")}`);
  return say(fixedTexts[text] ?? text);
}

const sentence = (text: string) => {
  // „eGFR“ (Niere) darf nicht zu „EGFR“ (Tumormerkmal) werden.
  const t = /^([a-z][A-Z]|del\()/.test(text) ? text : text.charAt(0).toUpperCase() + text.slice(1);
  return /[.!?]$/.test(t) ? t : `${t}.`;
};

const stageSystem = (code: string) => code.replace("UICC_AJCC", "UICC").replace("_", " ");

const fixedTexts: Record<string, string> = {
  "nicht getestet/keine Angabe": "nicht getestet oder nicht angegeben",
  "kein Wert im Profil": "kein Wert angegeben",
  "keine Angabe": "nicht angegeben",
  "ohne Codierung – nicht automatisch prüfbar": "lässt sich nicht automatisch prüfen",
  "Wirkstoffgruppe nicht automatisch prüfbar": "lässt sich nicht automatisch prüfen",
  "Messgröße nicht im Katalog": "lässt sich nicht automatisch prüfen",
  "HER2-low gilt nicht als HER2-positiv": "niedrig gilt nicht als HER2-positiv",
};

/** Fehlende Angaben: aus „Biomarker ALK“ und „Kreatinin-Clearance (< 50 mL/min)“ wird ein deutscher Satz. */
export function missingText(labels: string[]): string {
  const markers = labels
    .filter((l) => l.startsWith("Biomarker "))
    .map((l) => l.slice(10).replace(" (Detailbefund)", ""))
    .map((marker) => markerNames[marker] ?? marker);
  const other = labels.filter((l) => !l.startsWith("Biomarker ")).map((label) => {
    const name = label.replace(/ \((?:[<>≤≥]|[\d.]+–).*\)$/, "");
    return missingNames.find(([pattern]) => pattern.test(name))?.[1] ?? name;
  });
  const parts = [...(markers.length ? [`Befund zu ${list([...new Set(markers)])}`] : []), ...new Set(other)];
  return parts.length ? `Es fehlt: ${list(parts)}.` : "Es fehlt eine Angabe.";
}

const markerNames: Record<string, string> = { "Anti-EPO antibody": "Anti-EPO-Antikörper", C9ORF72: "C9orf72", ERBB2: "HER2" };

const list = (items: string[]) => (items.length > 1 ? `${items.slice(0, -1).join(", ")} und ${items.at(-1)}` : items[0]!);

const missingNames: [RegExp, string][] = [
  [/NYHA/, "NYHA-Stadium der Herzschwäche"], [/^ECOG/, "ECOG-Wert"], [/^Karnofsky/, "Karnofsky-Wert"], [/\(PND\)/, "PND-Stadium"],
  [/^TRICALS/, "TRICALS-Risikowert"], [/^ALSFRS-R progression/, "Verlauf des ALSFRS-R-Werts"], [/^ACR revised/, "ACR-Funktionsklasse"],
  [/^Shaffer/, "Weite des Kammerwinkels"], [/^Blutdruck/, "Blutdruck"], [/Linksventrikuläre Ejektionsfraktion/, "Pumpleistung des Herzens (LVEF)"],
  [/^Vitalkapazität/, "Vitalkapazität"], [/^FEV1/, "Lungenwert FEV1"], [/^eGFR/, "Nierenwert eGFR"], [/^Neutrophile/, "Neutrophile"],
  [/^Bilirubin/, "Bilirubin"], [/^Gewebeart/, "Gewebeart"], [/UICC_AJCC/, "Stadium nach UICC"], [/^Stadium \(OTHER\)/, "Stadium"],
  [/^Stadium \(FIGO\)/, "Stadium nach FIGO"], [/^fortgeschritten$/, "ob die Erkrankung fortgeschritten ist"],
  [/^metastasiert$/, "ob es Metastasen gibt"], [/^refraktär$/, "ob die Behandlung wirkt"], [/^Rezidiv$/, "ob es ein Rückfall ist"],
  [/^messbare Erkrankung/, "ob der Tumor messbar ist"],
];
