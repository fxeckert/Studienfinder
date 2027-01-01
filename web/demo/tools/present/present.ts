//  Macht aus den Studien und der Ausgabe der Engine die Anzeigedaten der Seite.
import type { CriterionMatch, CriterionText, EngineCriterion, EngineMatch, Match, Outcome, Section, Trial } from "../../src/model.ts";
import { explain, missingText, type RuleCondition } from "./text.ts";
import { topicFor } from "./topic.ts";

export interface RuleCriterion {
  id: string;
  type: "inclusion" | "exclusion";
  category: string;
  summary_de: string;
  original_text: string;
  not_formalized_reason: string | null;
  conditions: (RuleCondition & { negated?: boolean; other_malignancy?: boolean; codes?: { code: string }[] })[];
}

export interface RegistryTrial {
  nct_id: string;
  title: string;
  acronym: string | null;
  overall_status: string;
  last_update: string;
  study_type: string | null;
  phases: string[];
  mesh_terms: string[];
  interventions: { type: string; name: string }[];
  sponsor: string | null;
  brief_summary: string | null;
  sites_de: { facility: string | null; city: string | null; status: string | null }[];
  rules: { criteria: RuleCriterion[] };
}

const sections: Record<EngineMatch["status"], Section> = {
  eligible: "possible", possibly_eligible: "possible", not_eligible: "unlikely", diagnosis_mismatch: "unlikely", area_mismatch: "otherArea",
};
const outcomes: Record<EngineCriterion["met"], Outcome> = { true: "met", false: "notMet", unknown: "open" };

const siteStatus: Record<string, string> = {
  RECRUITING: "Nimmt Teilnehmende auf",
  NOT_YET_RECRUITING: "Noch nicht gestartet",
  ACTIVE_NOT_RECRUITING: "Läuft, nimmt niemanden mehr auf",
  ENROLLING_BY_INVITATION: "Teilnahme nur auf Einladung",
  SUSPENDED: "Unterbrochen",
  TERMINATED: "Abgebrochen",
  COMPLETED: "Abgeschlossen",
  WITHDRAWN: "Zurückgezogen",
};
const interventionKinds: Record<string, string> = {
  DRUG: "Arzneimittel", BIOLOGICAL: "Arzneimittel", DEVICE: "Medizinprodukt", PROCEDURE: "Eingriff", RADIATION: "Bestrahlung",
  BEHAVIORAL: "Verhalten oder Training", DIETARY_SUPPLEMENT: "Ernährung", GENETIC: "Gentherapie", DIAGNOSTIC_TEST: "Diagnostik",
  COMBINATION_PRODUCT: "Arzneimittel und Medizinprodukt",
};

export const presentTrial = (trial: RegistryTrial, areas: string[]): Trial => ({
  id: trial.nct_id,
  title: trial.title,
  acronym: trial.acronym,
  topic: topicFor(areas, trial.mesh_terms, diagnosisCodes(trial)),
  phase: phase(trial.phases),
  kind: trial.study_type === "OBSERVATIONAL"
    ? "Beobachtungsstudie"
    : [...new Set(trial.interventions.map((i) => interventionKinds[i.type]).filter(Boolean))].join(", ") || null,
  sponsor: trial.sponsor,
  updated: trial.last_update,
  description: trial.brief_summary ?? "",
  criteria: Object.fromEntries(trial.rules.criteria.map((c) => [c.id, criterionText(c)])),
  sites: trial.sites_de.map((s) => ({
    name: s.facility ?? "Zentrum ohne Namen",
    city: s.city ?? "",
    recruiting: s.status === "RECRUITING",
    status: siteStatus[s.status ?? ""] ?? "Status unbekannt",
  })),
});

const criterionText = (c: RuleCriterion): CriterionText => ({
  exclusion: c.type === "exclusion",
  summary: c.summary_de.trim() || c.original_text,
  original: c.original_text.startsWith("Registry: ") ? null : c.original_text,
});

const diagnosisCodes = (trial: RegistryTrial) =>
  trial.rules.criteria
    .filter((c) => c.type === "inclusion" && c.category === "primary_diagnosis")
    .flatMap((c) => c.conditions.filter((x) => x.kind === "condition" && !x.negated && !x.other_malignancy))
    .flatMap((x) => (x.codes ?? []).map((code) => code.code));

function phase(codes: string[]): string | null {
  const numbers = codes.filter((c) => c !== "NA").map((c) => c.replace("EARLY_PHASE1", "frühe 1").replace("PHASE", ""));
  return numbers.length ? `Phase ${numbers.join("/")}` : null;
}

export function presentMatch(match: EngineMatch, trial: RegistryTrial, age: number): Match {
  const rules = new Map(trial.rules.criteria.map((c) => [c.id, c]));
  return {
    id: match.nct_id,
    section: sections[match.status],
    reason: cardReason(match, rules),
    city: match.city,
    km: match.km,
    cohort: match.cohort,
    sitesKm: match.sites_km,
    criteria: match.criteria.map((c) => presentCriterion(c, rules.get(c.id)!, age)),
  };
}

/** Ein Satz auf der Karte, warum die Studie wahrscheinlich nicht passt. Wie CardReason.swift. */
function cardReason(match: EngineMatch, rules: Map<string, RuleCriterion>): string | null {
  if (match.status === "diagnosis_mismatch") {
    const diagnosis = match.criteria.find((c) => {
      const rule = rules.get(c.id)!;
      return rule.type === "inclusion" && rule.category === "primary_diagnosis" && (c.met === "false" || c.core === "false");
    });
    return diagnosis
      ? `Gesucht: ${rules.get(diagnosis.id)!.summary_de}`
      : "Die Grunderkrankung passt wahrscheinlich nicht.";
  }
  if (match.status !== "not_eligible") return null;
  const failed = match.criteria.filter((c) => c.met === "false"), first = failed[0] && rules.get(failed[0].id)!;
  if (!first) return "Mindestens ein Kriterium ist nicht erfüllt.";
  const line = `${first.type === "exclusion" ? "Ausschlusskriterium trifft zu" : "Nicht erfüllt"}: ${first.summary_de}`;
  return failed.length > 1 ? `${line} (und ${failed.length - 1} ${failed.length === 2 ? "weiteres" : "weitere"})` : line;
}

const centreReasons: Record<string, string> = {
  investigator_judgment: "Das entscheidet die Studienärztin oder der Studienarzt.",
  consent_or_willingness: "Es geht um Einwilligung oder Bereitschaft.",
  protocol_procedure_or_logistics: "Es geht um den Ablauf der Studie.",
  vague_or_subjective: "Im Register ungenau formuliert.",
  requires_clinical_assessment: "Das braucht eine ärztliche Untersuchung oder Beurteilung.",
  too_complex: "Zu vielschichtig für eine automatische Prüfung.",
  insufficient_information: "Das Register sagt dazu zu wenig.",
};

function presentCriterion(c: EngineCriterion, rule: RuleCriterion, age: number): CriterionMatch {
  const exclusion = rule.type === "exclusion", outcome = outcomes[c.met];
  const all = c.conditions.map((condition, index) => ({
    ...explain(condition.reason, rule.conditions.length === c.conditions.length ? rule.conditions[index]! : {}, exclusion, age),
    value: condition.value,
  }));
  const details = all.length > 1 ? all.map(({ name, text }) => ({ name, text })) : [];
  const result = (reason: string, open: CriterionMatch["open"] = null): CriterionMatch => ({ id: c.id, outcome, open, reason, details });

  if (outcome === "open") {
    if (c.cause === "missing_info") return result(missingText(c.missing), "information");
    if (c.cause === "unreviewed") {
      const outcome = exclusion ? "Nach der Rechnung trifft der Ausschlussgrund zu." : "Die Rechnung ergibt „nicht erfüllt“.";
      return result(`${outcome} Die Regel ist aber noch nicht fachlich geprüft und zählt deshalb als offen.`, "centre");
    }
    // Teilweise prüfbar: `core` ist das Ergebnis der prüfbaren Bedingungen allein.
    if (c.core === "true") return result(exclusion ? "Der prüfbare Teil trifft zu. Ob das zum Ausschluss führt, klärt das Studienzentrum." : "Der prüfbare Teil ist erfüllt.", "centre");
    if (c.core === "false") return result(exclusion ? "Der prüfbare Teil trifft nicht zu." : "Der prüfbare Teil ist nicht erfüllt, der Text lässt aber mehr zu.", "centre");
    return result(centreReasons[rule.not_formalized_reason ?? ""] ?? "Lässt sich nicht automatisch prüfen.", "centre");
  }

  // Entscheidend ist, was das Ergebnis trägt: bei einem Ausschlusskriterium die zutreffende Bedingung und umgekehrt.
  const decisive = all.filter((x) => x.value === ((outcome === "met") !== exclusion ? "true" : "false"));
  const shown = decisive.length ? decisive : all;
  if (shown.every((x) => x.absent)) return result(shown.length > 1 ? "Nichts davon kommt in den Angaben vor." : shown[0]!.text);
  const texts = [...new Set(shown.filter((x) => !x.absent).map((x) => x.text))];
  const more = texts.length - 2;
  return result(texts.slice(0, 2).join(" ") + (more > 0 ? ` ${more === 1 ? "Eine weitere Bedingung" : `${more} weitere Bedingungen`} ${exclusion === (outcome === "met") ? (more === 1 ? "trifft nicht zu" : "treffen nicht zu") : more === 1 ? "trifft auch zu" : "treffen auch zu"}.` : ""));
}
