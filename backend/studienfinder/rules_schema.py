"""Das Kriterien-Regelformat (Version siehe ``SCHEMA_VERSION``).

Dieses Modul ist die einzige Quelle der Wahrheit für das Format. Daraus entstehen:
- das union-freie Transportschema für Claude Structured Outputs (``llm_transport_schema``),
- die Datei ``schema/criteria-rules.schema.json``, die später auch die iOS-App nutzt
  (Swift-Codable-Typen werden daraus abgeleitet),
- die Validierung der LLM-Ausgabe (``validate_rule_set``).

Grundprinzipien (Details in docs/architektur.md):
- Ein *Kriterium* entspricht einem Spiegelstrich im Register und ist die Einheit, die der
  Patient sieht („11 von 13 Kriterien erfüllt“).
- Ein Kriterium besteht aus *Bedingungen* (atomare, maschinenprüfbare Aussagen), die mit
  ``all`` oder ``any`` verknüpft sind. Bewusst **nicht rekursiv**: Structured Outputs
  unterstützt keine rekursiven Schemas, und eine Ebene reicht für >95 % der Kriterien.
- Bedingungen beschreiben den Sachverhalt so, wie er im Text steht. Bei Ausschluss-
  kriterien wird *nicht* invertiert; das macht die Matching-Engine.
- Was sich nicht formalisieren lässt, wird ehrlich als ``none``/``partial`` markiert und
  bekommt wenn möglich eine Selbstauskunftsfrage für den Patienten.
"""

from __future__ import annotations

import json
import re
from typing import Any

import jsonschema

from .config import RULES_SCHEMA_PATH
from .terminology import ANALYTE_KEYS, HISTOLOGY_VALUES, THERAPY_CLASSES

SCHEMA_VERSION = "0.2.0"

COMPARATORS = ["lt", "le", "gt", "ge", "eq", "between"]
CATEGORIES = [
    "demographics", "primary_diagnosis", "disease_stage_status", "biomarker", "prior_therapy",
    "concomitant_medication", "laboratory", "clinical_measurement", "performance_functional_status",
    "comorbidity", "infection", "reproductive", "allergy_intolerance", "consent_compliance",
    "study_participation", "lifestyle_substance", "other",
]
NOT_FORMALIZED_REASONS = [
    "investigator_judgment", "consent_or_willingness", "protocol_procedure_or_logistics",
    "vague_or_subjective", "requires_clinical_assessment", "too_complex", "insufficient_information", "other",
]
# v0.2: nur Codesysteme, die die App ausliefern darf. Histologie über eigene Kategorien (HISTOLOGY_VALUES),
# SNOMED CT erst mit Affiliate-Lizenz (docs/app-aufbau.md, Abschnitt 7).
CODE_SYSTEMS = ["ICD-10-GM", "ORPHA", "OTHER"]
SUBSTANCES_SCOPES = ["exhaustive", "examples", "unspecified"]
REVIEW_STATUSES = ["unreviewed", "confirmed", "corrected"]
STAGE_SYSTEMS = [
    "UICC_AJCC", "TNM_T", "TNM_N", "TNM_M", "ANN_ARBOR", "FIGO", "ISS_RISS", "BCLC", "BARCELONA", "RAI_BINET",
    "GLEASON_ISUP", "CHILD_PUGH_CLASS", "CKD_STAGE", "GOLD", "OTHER",
]
DISEASE_STATUSES = [
    "metastatic", "locally_advanced", "advanced", "unresectable", "recurrent_or_relapsed", "refractory",
    "progressive", "measurable_disease", "evaluable_disease", "newly_diagnosed", "in_remission",
    "symptomatic", "other",
]
BIOMARKER_RESULTS = [
    "positive", "negative", "mutated", "wildtype", "amplified", "fusion_rearrangement", "overexpressed",
    "low", "high", "deleted", "other",
]
SCORE_SCALES = [
    "ECOG", "KARNOFSKY", "LANSKY", "NYHA", "ALSFRS_R", "EDSS", "MMSE", "MOCA", "CDR", "CHILD_PUGH_SCORE",
    "MELD", "HAMD", "MADRS", "PHQ9", "CHA2DS2_VASC", "MRC_DYSPNEA", "OTHER",
]
REPRODUCTIVE_STATUSES = ["pregnant", "breastfeeding", "childbearing_potential", "postmenopausal"]
TIME_UNITS = ["days", "weeks", "months", "years"]


def _s(t: str | list[str], **kw: Any) -> dict:
    return {"type": t, **kw}


def _enum(values: list[str], nullable: bool = False) -> dict:
    if nullable:
        return {"anyOf": [{"type": "string", "enum": values}, {"type": "null"}]}
    return {"type": "string", "enum": values}


def _obj(props: dict[str, dict], description: str | None = None) -> dict:
    out = {"type": "object", "properties": props, "required": list(props), "additionalProperties": False}
    if description:
        out["description"] = description
    return out


NUM_OR_NULL = _s(["number", "null"])
STR_OR_NULL = _s(["string", "null"])

TIME_WINDOW = _obj(
    {
        "relation": _enum(["within_past", "more_than_ago", "at_screening"]),
        "amount": _s("number"),
        "unit": _enum(TIME_UNITS),
        "reference": _enum(["enrollment", "first_dose", "randomization", "screening", "diagnosis", "other"]),
    },
    "Zeitbezug. within_past = Ereignis liegt höchstens amount zurück; more_than_ago = liegt mindestens amount zurück "
    "(Auswaschphase; bei laufender Therapie: Mindestdauer); at_screening = Ereignis tritt beim Screening neu auf "
    "(amount wird ignoriert).",
)
TIME_WINDOW_OR_NULL = {"anyOf": [{"$ref": "#/$defs/time_window"}, {"type": "null"}]}

CODE = _obj(
    {"system": _enum(CODE_SYSTEMS), "code": _s("string"), "display": _s("string")},
)


def _kind(name: str, props: dict[str, dict], description: str) -> dict:
    return _obj({"kind": {"type": "string", "const": name}, "negated": _s("boolean"), **props}, description)


CONDITION_KINDS = {
    "age": _kind("age", {
        "comparator": _enum(COMPARATORS), "value": _s("number"), "value_high": NUM_OR_NULL,
        "unit": _enum(["years", "months"]),
    }, "Alter des Patienten."),
    "sex": _kind("sex", {"values": {"type": "array", "items": _enum(["female", "male"])}}, "Biologisches Geschlecht."),
    "condition": _kind("condition", {
        "label": _s("string"),
        "codes": {"type": "array", "items": {"$ref": "#/$defs/code"}},
        "clinical_status": _enum(["active", "any", "resolved"]),
        "time_window": TIME_WINDOW_OR_NULL,
        "other_malignancy": _s("boolean", description="true = „anderes/zweites Malignom“: eigene Grunderkrankung und ihre Metastasen zählen nicht."),
        "histology_include": {"type": "array", "items": _enum(HISTOLOGY_VALUES), "description": "Gewebeart muss eine davon sein (leer = egal)."},
        "histology_exclude": {"type": "array", "items": _enum(HISTOLOGY_VALUES), "description": "Gewebeart darf keine davon sein."},
    }, "Diagnose/Erkrankung (Grunderkrankung oder Komorbidität). active = derzeit bestehend; any = jemals/Vorgeschichte."),
    "stage": _kind("stage", {
        "label": _s("string"), "system": _enum(STAGE_SYSTEMS), "values": {"type": "array", "items": _s("string")},
    }, "Stadium nach einem Klassifikationssystem; values = zulässige Stadien (z. B. ['III','IV'])."),
    "disease_status": _kind("disease_status", {
        "label": _s("string"), "status": _enum(DISEASE_STATUSES),
    }, "Krankheitsstatus der Grunderkrankung (metastasiert, rezidiviert, messbar nach RECIST …)."),
    "biomarker": _kind("biomarker", {
        "label": _s("string"), "marker": _s("string"), "result": _enum(BIOMARKER_RESULTS), "variant": STR_OR_NULL,
        "comparator": _enum(COMPARATORS, nullable=True), "value": NUM_OR_NULL, "value_high": NUM_OR_NULL,
        "unit": STR_OR_NULL,
    }, "Molekularer/immunhistochemischer Marker. marker = HGNC-Gensymbol oder etablierter Name (PD-L1, HER2, MSI, TMB)."),
    "observation": _kind("observation", {
        "label": _s("string"), "analyte": _enum(ANALYTE_KEYS), "loinc": STR_OR_NULL,
        "comparator": _enum(COMPARATORS), "value": _s("number"), "value_high": NUM_OR_NULL, "unit": _s("string"),
    }, "Laborwert, Vitalparameter oder Messung. unit in UCUM; 'xULN'/'xLLN' für Vielfache der Norm-Ober-/Untergrenze."),
    "score": _kind("score", {
        "label": _s("string"), "scale": _enum(SCORE_SCALES), "comparator": _enum(COMPARATORS),
        "value": _s("number"), "value_high": NUM_OR_NULL,
    }, "Leistungsstatus oder klinischer Score (ECOG, Karnofsky, NYHA als 1–4, ALSFRS-R …)."),
    "therapy": _kind("therapy", {
        "label": _s("string"), "therapy_class": _enum(THERAPY_CLASSES),
        "substances": {"type": "array", "items": _s("string")},
        "atc_codes": {"type": "array", "items": _s("string")},
        "substances_scope": _enum(SUBSTANCES_SCOPES),
        "timing": _enum(["prior", "current", "prior_or_current"]),
        "time_window": TIME_WINDOW_OR_NULL,
        "lines_comparator": _enum(COMPARATORS, nullable=True), "lines_value": NUM_OR_NULL,
        "setting": STR_OR_NULL,
        "outcome": _enum(["any", "progressed", "intolerant", "responded"]),
    }, "Vor- oder Begleittherapie (Medikamente, Bestrahlung, OP, Transplantation). substances = INN-Namen."),
    "reproductive_status": _kind("reproductive_status", {
        "status": _enum(REPRODUCTIVE_STATUSES),
    }, "Schwangerschaft, Stillzeit, Gebärfähigkeit, Postmenopause."),
}

CRITERION = _obj(
    {
        "id": _s("string", description="I1, I2 … für Einschluss, E1, E2 … für Ausschluss (Reihenfolge wie im Text)."),
        "type": _enum(["inclusion", "exclusion"]),
        "cohorts": {"type": "array", "items": _s("string"), "description": "IDs aus dem Kohortenkatalog, für die das Kriterium gilt; leer = alle Teilnehmenden."},
        "original_text": _s("string", description="Wortgetreuer Text des Spiegelstrichs aus dem Register."),
        "summary_de": _s("string", description="Kurze, laienverständliche deutsche Fassung (max. ~12 Wörter)."),
        "category": _enum(CATEGORIES),
        "formalizability": _enum(["full", "partial", "none"]),
        "logic": _enum(["all", "any"]),
        "conditions": {"type": "array", "items": {"anyOf": [{"$ref": f"#/$defs/{k}"} for k in CONDITION_KINDS]}},
        "remainder_logic": _enum(["and", "or"], nullable=True),
        "not_formalized_reason": _enum(NOT_FORMALIZED_REASONS, nullable=True),
        "patient_question_de": STR_OR_NULL,
        "confidence": _enum(["high", "medium", "low"]),
        "review_status": _enum(REVIEW_STATUSES),
    }
)

COHORT = _obj({
    "id": _s("string", description="Kurz-ID, z. B. C1."),
    "label": _s("string", description="Name wie im Register (z. B. „Part B“, „Cohort 4“)."),
    "description_de": _s("string", description="Kurze deutsche Beschreibung, wer in diese Kohorte gehört."),
})


def canonical_output_schema() -> dict:
    """Typisiertes Regelformat (Kriterienliste), wie es App und Engine verwenden."""
    return {
        "type": "object",
        "properties": {
            "cohorts": {"type": "array", "items": {"$ref": "#/$defs/cohort"}},
            "criteria": {"type": "array", "items": {"$ref": "#/$defs/criterion"}},
            "trial_notes": _s("string", description="Hinweise zur Studie insgesamt (z. B. Kohortenstruktur, Unklarheiten). Leer, wenn keine."),
        },
        "required": ["cohorts", "criteria", "trial_notes"],
        "additionalProperties": False,
        "$defs": {
            "cohort": COHORT,
            "criterion": CRITERION,
            "code": CODE,
            "time_window": TIME_WINDOW,
            **CONDITION_KINDS,
        },
    }


def rule_set_schema() -> dict:
    """Schema des Regelpakets pro Studie, wie es die App herunterlädt."""
    llm = canonical_output_schema()
    return {
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        "$id": f"https://studienfinder.example/schema/criteria-rules/{SCHEMA_VERSION}",
        "title": "Studienfinder – strukturierte Ein- und Ausschlusskriterien einer Studie",
        "type": "object",
        "properties": {
            "schema_version": {"type": "string", "const": SCHEMA_VERSION},
            "nct_id": _s("string"),
            "criteria_hash": _s("string", description="SHA-256-Präfix des Quelltextes; ändert er sich, wird neu strukturiert."),
            "generator": _obj({"model": _s("string"), "effort": _s("string"), "generated_at": _s("string"),
                               "prompt_version": _s("string"), "migrated_from": STR_OR_NULL}),
            "cohorts": llm["properties"]["cohorts"],
            "criteria": llm["properties"]["criteria"],
            "trial_notes": _s("string"),
        },
        "required": ["schema_version", "nct_id", "criteria_hash", "generator", "cohorts", "criteria", "trial_notes"],
        "additionalProperties": False,
        "$defs": llm["$defs"],
    }


def write_schema_file() -> None:
    RULES_SCHEMA_PATH.parent.mkdir(parents=True, exist_ok=True)
    RULES_SCHEMA_PATH.write_text(json.dumps(rule_set_schema(), ensure_ascii=False, indent=2) + "\n")


# --------------------------------------------------------------------------- LLM-Transportformat
#
# Structured Outputs kompiliert das Schema zu einer Grammatik. Grenzen laut Doku: max. 16 Parameter
# mit Union-Typ (anyOf / nullable) und eine interne Größengrenze. Das typisierte Format oben (10-fache
# anyOf über die Bedingungsarten + nullable Felder) überschreitet sie. Deshalb füllt das LLM ein
# flaches Transportformat OHNE Unions: leere Werte sind "", "none" oder []. ``from_transport``
# überführt es verlustfrei in das typisierte Regelformat, das anschließend validiert wird.

NONE = "none"


def _enum_n(values: list[str], description: str | None = None) -> dict:
    out = {"type": "string", "enum": [*values, NONE]}
    if description:
        out["description"] = description
    return out


def _arr(item: dict, description: str) -> dict:
    return {"type": "array", "items": item, "description": description}


TRANSPORT_CONDITION = _obj({
    "kind": {"type": "string", "enum": list(CONDITION_KINDS)},
    "negated": _s("boolean"),
    "label": _s("string", description="Short precise English label of this condition."),
    "codes": _arr({"$ref": "#/$defs/code"}, "kind=condition: diagnosis codes; otherwise []."),
    "comparator": _enum_n(COMPARATORS, "kinds age/biomarker/observation/score: comparison operator; otherwise none."),
    "numbers": _arr(_s("number"), "Threshold(s) for comparator: [value] or [low, high] for between; otherwise []."),
    "unit": _s("string", description="age: years|months; observation: UCUM or xULN/xLLN; biomarker: unit of the threshold; otherwise \"\"."),
    "allowed_values": _arr(_s("string"), "kind=sex: female/male; kind=stage: allowed stages; otherwise []."),
    "clinical_status": _enum_n(["active", "any", "resolved"], "kind=condition only."),
    "other_malignancy": _s("boolean", description="kind=condition: true if this means ANOTHER/second malignancy (the trial's own disease and its metastases do not count); otherwise false."),
    "histology_include": _arr(_enum(HISTOLOGY_VALUES), "kind=condition: required histology (any of); [] if not restricted."),
    "histology_exclude": _arr(_enum(HISTOLOGY_VALUES), "kind=condition: histologies that are NOT allowed; [] if none."),
    "time_window": _arr({"$ref": "#/$defs/time_window"}, "kinds condition/therapy: zero or one time window."),
    "stage_system": _enum_n(STAGE_SYSTEMS, "kind=stage only."),
    "disease_status": _enum_n(DISEASE_STATUSES, "kind=disease_status only."),
    "marker": _s("string", description="kind=biomarker: marker name; otherwise \"\"."),
    "biomarker_result": _enum_n(BIOMARKER_RESULTS, "kind=biomarker only."),
    "variant": _s("string", description="kind=biomarker: specific variant(s) or \"\"."),
    "analyte": _enum_n(ANALYTE_KEYS, "kind=observation only."),
    "loinc": _s("string", description="kind=observation: LOINC code if certain, else \"\"."),
    "score_scale": _enum_n(SCORE_SCALES, "kind=score only."),
    "therapy_class": _enum_n(THERAPY_CLASSES, "kind=therapy only."),
    "substances": _arr(_s("string"), "kind=therapy: lowercase INN names; otherwise []."),
    "atc_codes": _arr(_s("string"), "kind=therapy: ATC codes if certain; otherwise []."),
    "substances_scope": _enum_n(SUBSTANCES_SCOPES, "kind=therapy with substances/atc_codes: exhaustive = complete list; examples = 'such as'; unspecified = unclear. none if no substances."),
    "timing": _enum_n(["prior", "current", "prior_or_current"], "kind=therapy only."),
    "lines_comparator": _enum_n(COMPARATORS, "kind=therapy: comparator for the number of prior lines."),
    "lines_count": _arr(_s("number"), "kind=therapy: [number of lines] if lines_comparator is set, else []."),
    "setting": _s("string", description="kind=therapy: treatment setting (e.g. metastatic, adjuvant) or \"\"."),
    "outcome": _enum_n(["any", "progressed", "intolerant", "responded"], "kind=therapy: response to that therapy."),
    "reproductive_status": _enum_n(REPRODUCTIVE_STATUSES, "kind=reproductive_status only."),
})

TRANSPORT_CRITERION = _obj({
    "id": CRITERION["properties"]["id"],
    "type": _enum(["inclusion", "exclusion"]),
    "cohort_ids": _arr(_s("string"), "IDs from the trial's cohort catalog this criterion applies to; [] if it applies to all participants."),
    "original_text": CRITERION["properties"]["original_text"],
    "summary_de": CRITERION["properties"]["summary_de"],
    "category": _enum(CATEGORIES),
    "formalizability": _enum(["full", "partial", "none"]),
    "logic": _enum(["all", "any"]),
    "conditions": {"type": "array", "items": {"$ref": "#/$defs/condition"}},
    "remainder_logic": _enum_n(["and", "or"], "Only for formalizability=partial; otherwise none."),
    "not_formalized_reason": _enum_n(NOT_FORMALIZED_REASONS, "For partial/none; none if full."),
    "patient_question_de": _s("string", description="German yes/no self-assessment question or \"\"."),
    "confidence": _enum(["high", "medium", "low"]),
})


def llm_transport_schema() -> dict:
    """Union-freies Schema für Claude Structured Outputs."""
    return {
        "type": "object",
        "properties": {
            "cohorts": _arr({"$ref": "#/$defs/cohort"}, "Complete catalog of the trial's cohorts/parts/arms that have different eligibility; [] if eligibility is the same for everybody."),
            "criteria": {"type": "array", "items": {"$ref": "#/$defs/criterion"}},
            "trial_notes": _s("string", description="Remarks on the trial as a whole (cohort structure, ambiguities); \"\" if none."),
        },
        "required": ["cohorts", "criteria", "trial_notes"],
        "additionalProperties": False,
        "$defs": {"cohort": COHORT, "criterion": TRANSPORT_CRITERION, "condition": TRANSPORT_CONDITION, "code": CODE,
                  "time_window": TIME_WINDOW},
    }


def _none(v):
    return None if v in ("", NONE) else v


def _condition_from_transport(t: dict) -> dict:
    k = t["kind"]
    nums = t.get("numbers") or []
    value = nums[0] if nums else None
    value_high = nums[1] if len(nums) > 1 else None
    tw = (t.get("time_window") or [None])[0]
    base = {"kind": k, "negated": bool(t.get("negated"))}
    if k == "age":
        return {**base, "comparator": _none(t["comparator"]) or "ge", "value": value if value is not None else 0,
                "value_high": value_high, "unit": t.get("unit") if t.get("unit") in ("years", "months") else "years"}
    if k == "sex":
        return {**base, "values": [v for v in t.get("allowed_values", []) if v in ("female", "male")]}
    if k == "condition":
        return {**base, "label": t["label"], "codes": [c for c in t.get("codes", []) if c.get("system") in CODE_SYSTEMS],
                "clinical_status": _none(t.get("clinical_status")) or "any", "time_window": tw,
                "other_malignancy": bool(t.get("other_malignancy")),
                "histology_include": list(t.get("histology_include") or []),
                "histology_exclude": list(t.get("histology_exclude") or [])}
    if k == "stage":
        return {**base, "label": t["label"], "system": _none(t.get("stage_system")) or "OTHER", "values": t.get("allowed_values", [])}
    if k == "disease_status":
        return {**base, "label": t["label"], "status": _none(t.get("disease_status")) or "other"}
    if k == "biomarker":
        return {**base, "label": t["label"], "marker": t.get("marker") or t["label"],
                "result": _none(t.get("biomarker_result")) or "other", "variant": _none(t.get("variant")),
                "comparator": _none(t.get("comparator")), "value": value, "value_high": value_high,
                "unit": _none(t.get("unit"))}
    if k == "observation":
        return {**base, "label": t["label"], "analyte": _none(t.get("analyte")) or "other", "loinc": _none(t.get("loinc")),
                "comparator": _none(t.get("comparator")) or "eq", "value": value if value is not None else 0,
                "value_high": value_high, "unit": t.get("unit") or ""}
    if k == "score":
        return {**base, "label": t["label"], "scale": _none(t.get("score_scale")) or "OTHER",
                "comparator": _none(t.get("comparator")) or "eq", "value": value if value is not None else 0, "value_high": value_high}
    if k == "therapy":
        lines = t.get("lines_count") or []
        return {**base, "label": t["label"], "therapy_class": _none(t.get("therapy_class")) or "other",
                "substances": t.get("substances", []), "atc_codes": t.get("atc_codes", []),
                "substances_scope": _none(t.get("substances_scope")) or "unspecified",
                "timing": _none(t.get("timing")) or "prior", "time_window": tw,
                "lines_comparator": _none(t.get("lines_comparator")) if lines else None,
                "lines_value": lines[0] if lines and _none(t.get("lines_comparator")) else None,
                "setting": _none(t.get("setting")), "outcome": _none(t.get("outcome")) or "any"}
    if k == "reproductive_status":
        return {**base, "status": _none(t.get("reproductive_status")) or "pregnant"}
    raise ValueError(f"unbekannte Bedingungsart {k}")


def from_transport(output: dict) -> tuple[dict, list[str]]:
    """Transportformat → typisiertes Regelformat. Gibt ({cohorts, criteria, trial_notes}, Umwandlungsbefunde) zurück."""
    notes: list[str] = []
    criteria = []
    cohorts = [{"id": c["id"], "label": c["label"], "description_de": c.get("description_de", "")}
               for c in output.get("cohorts", [])]
    for c in output["criteria"]:
        conds = []
        for t in c.get("conditions", []):
            try:
                conds.append(_condition_from_transport(t))
            except (KeyError, ValueError) as e:
                notes.append(f"{c['id']}: Bedingung nicht umwandelbar ({e})")
            if t["kind"] in ("age", "observation", "score") and not t.get("numbers"):
                notes.append(f"{c['id']}: {t['kind']} ohne Schwellenwert")
            if t.get("comparator") == "between" and len(t.get("numbers") or []) < 2:
                notes.append(f"{c['id']}: between mit weniger als zwei Zahlen")
        criteria.append({
            "id": c["id"], "type": c["type"], "cohorts": list(c.get("cohort_ids") or []),
            "original_text": c["original_text"], "summary_de": c["summary_de"], "category": c["category"],
            "formalizability": c["formalizability"], "logic": c["logic"], "conditions": conds,
            "remainder_logic": _none(c.get("remainder_logic")),
            "not_formalized_reason": _none(c.get("not_formalized_reason")),
            "patient_question_de": _none(c.get("patient_question_de")),
            "confidence": c["confidence"],
            "review_status": "unreviewed",
        })
    return {"cohorts": cohorts, "criteria": criteria, "trial_notes": output.get("trial_notes", "")}, notes


# --------------------------------------------------------------------------- Validierung

ICD10_RE = re.compile(r"^[A-Z]\d{2}(\.[0-9A-Z]{1,2})?(-[A-Z]\d{2}(\.[0-9A-Z]{1,2})?)?$")
ATC_RE = re.compile(r"^[A-Z](\d{2}([A-Z]([A-Z](\d{2})?)?)?)?$")


def validate_rule_set(rule_set: dict) -> list[str]:
    """Schema- und Plausibilitätsprüfung. Gibt eine Liste von Befunden zurück (leer = ok)."""
    from .terminology import loinc_check_digit_ok

    issues: list[str] = []
    validator = jsonschema.Draft202012Validator(rule_set_schema())
    for err in validator.iter_errors(rule_set):
        issues.append(f"schema: {'/'.join(map(str, err.absolute_path))}: {err.message[:160]}")
    seen: set[str] = set()
    cohort_ids = [k.get("id") for k in rule_set.get("cohorts", [])]
    if len(set(cohort_ids)) != len(cohort_ids):
        issues.append("Kohortenkatalog: doppelte IDs")
    for c in rule_set.get("criteria", []):
        cid = c.get("id", "?")
        for k in c.get("cohorts", []):
            if k not in cohort_ids:
                issues.append(f"{cid}: Kohorte {k} fehlt im Katalog")
        if cid in seen:
            issues.append(f"{cid}: doppelte ID")
        seen.add(cid)
        form = c.get("formalizability")
        conds = c.get("conditions", [])
        if form == "none" and conds:
            issues.append(f"{cid}: formalizability=none, aber Bedingungen vorhanden")
        if form in ("full", "partial") and not conds:
            issues.append(f"{cid}: formalizability={form}, aber keine Bedingungen")
        if form == "partial" and not c.get("remainder_logic"):
            issues.append(f"{cid}: partial ohne remainder_logic")
        if form != "full" and not c.get("not_formalized_reason"):
            issues.append(f"{cid}: Grund für Nicht-Formalisierung fehlt")
        for cond in conds:
            if cond.get("comparator") == "between" and cond.get("value_high") is None:
                issues.append(f"{cid}: between ohne value_high")
            if cond.get("lines_comparator") == "between":  # Regelformat hat keine Obergrenze für die Linienzahl
                issues.append(f"{cid}: lines_comparator between ohne Obergrenze (Engine: unbekannt)")
            if cond.get("kind") == "observation" and cond.get("loinc") and not loinc_check_digit_ok(cond["loinc"]):
                issues.append(f"{cid}: LOINC {cond['loinc']} mit falscher Prüfziffer")
            for code in cond.get("codes", []):
                sysname, value = code.get("system"), code.get("code", "")
                if sysname == "ICD-10-GM" and not ICD10_RE.match(value):
                    issues.append(f"{cid}: ICD-10-GM-Code unplausibel: {value}")
                if sysname == "ORPHA" and not value.replace("ORPHA:", "").isdigit():
                    issues.append(f"{cid}: ORPHA-Code unplausibel: {value}")
            for atc in cond.get("atc_codes", []):
                if not ATC_RE.match(atc):
                    issues.append(f"{cid}: ATC-Code unplausibel: {atc}")
            if cond.get("kind") == "condition" and not cond.get("codes") and (cond.get("histology_include") or cond.get("histology_exclude")) \
                    and c.get("category") != "primary_diagnosis":
                issues.append(f"{cid}: Histologie ohne Diagnosecode außerhalb der Grunderkrankung")
    return issues
