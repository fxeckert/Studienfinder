//  Datenmodell der Seite. `Engine…` beschreibt die Ausgabe des Swift-Moduls (web/engine), der Rest die Anzeige.

export type Truth = "true" | "false" | "unknown";

export interface EngineCriterion {
  id: string;
  met: Truth;
  cause: "missing_info" | "not_formalizable" | "unreviewed" | null;
  core: Truth | null;
  missing: string[];
  conditions: { value: Truth; reason: string; assumed: boolean }[];
}

export interface EngineMatch {
  nct_id: string;
  status: "eligible" | "possibly_eligible" | "not_eligible" | "diagnosis_mismatch" | "area_mismatch";
  city: string | null;
  km: number | null;
  cohort: string | null;
  areas: string[];
  sites_km: (number | null)[];
  criteria: EngineCriterion[];
}

export type Topic =
  | "lung" | "breast" | "blood" | "nerves" | "heart" | "digestion" | "skin" | "kidneys" | "bones" | "senses" | "general";

export type Section = "possible" | "unlikely" | "otherArea";
export type Outcome = "met" | "notMet" | "open";

/** Was für alle drei Beispiele gleich ist. */
export interface Trial {
  id: string;
  title: string;
  acronym: string | null;
  topic: Topic;
  phase: string | null;
  kind: string | null;
  sponsor: string | null;
  updated: string;
  description: string;
  criteria: Record<string, CriterionText>;
  sites: { name: string; city: string; recruiting: boolean; status: string }[];
}

export interface CriterionText {
  exclusion: boolean;
  summary: string;
  /** Originaltext aus dem Register; fehlt bei Alters- und Geschlechtsangaben, die dort eigene Felder sind. */
  original: string | null;
}

/** Ergebnis eines Beispiels für eine Studie. */
export interface Match {
  id: string;
  section: Section;
  reason: string | null;
  city: string | null;
  km: number | null;
  cohort: string | null;
  sitesKm: (number | null)[];
  criteria: CriterionMatch[];
}

export interface CriterionMatch {
  id: string;
  outcome: Outcome;
  /** Nur bei `open`: fehlt eine Angabe, oder klärt es das Studienzentrum? */
  open: "information" | "centre" | null;
  reason: string;
  /** Einzelne geprüfte Bedingungen, wenn sie mehr sagen als `reason`. */
  details: { name: string | null; text: string }[];
}

export interface Result {
  matches: Match[];
  /** SHA-256 der Engine-Ausgabe. Damit vergleicht „Im Browser nachrechnen“. */
  digest: string;
}
