"""Das Kriterien-Regelformat (Version siehe ``SCHEMA_VERSION``).

Dieses Modul ist die einzige Quelle der Wahrheit für das Format. Daraus entstehen:
- das JSON-Schema für Claude Structured Outputs (``llm_output_schema``),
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
from .terminology import ANALYTE_KEYS, THERAPY_CLASSES

SCHEMA_VERSION = "0.1.0"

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
CODE_SYSTEMS = ["ICD-10-GM", "ICD-O-3-M", "SNOMED-CT", "ORPHA", "MeSH", "OTHER"]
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
        "relation": _enum(["within_past", "more_than_ago"]),
        "amount": _s("number"),
        "unit": _enum(TIME_UNITS),
        "reference": _enum(["enrollment", "first_dose", "randomization", "diagnosis", "other"]),
    },
    "Zeitbezug. within_past = Ereignis liegt höchstens amount zurück; more_than_ago = liegt mindestens amount zurück (Auswaschphase).",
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
    }, "Diagnose/Erkrankung (Grunderkrankung oder Komorbidität). active = derzeit bestehend; any = jemals/Vorgeschichte."),
    "stage": _kind("stage", {
        "label": _s("string"), "system": _enum(STAGE_SYSTEMS), "values": {"type": "array", "items": _s("string")},
    }, "Stadium nach einem Klassifikationssystem; values = zulässige Stadien (z. B. ['III','IV'])."),
    "disease_status": _kind("disease_status", {
        "label": _s("string"), "status": _enum(DISEASE_STATUSES),
    }, "Krankheitsstatus der Grunderkrankung (metastasiert, rezidiviert, messbar nach RECIST …)."),
    "biomarker": _kind("biomarker", {
        "label": _s("string"), "marker": _s("string"), "result": _enum(BIOMARKER_RESULTS), "variant": STR_OR_NULL,
        "comparator": _enum(COMPARATORS, nullable=True), "value": NUM_OR_NULL, "unit": STR_OR_NULL,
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
        "cohort": _s(["string", "null"], description="Kohorte/Teil, für den das Kriterium gilt; null = alle Teilnehmenden."),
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
    }
)


def llm_output_schema() -> dict:
    """Schema der Antwort, die Claude per Structured Output liefern muss."""
    return {
        "type": "object",
        "properties": {
            "criteria": {"type": "array", "items": {"$ref": "#/$defs/criterion"}},
            "trial_notes": _s("string", description="Hinweise zur Studie insgesamt (z. B. Kohortenstruktur, Unklarheiten). Leer, wenn keine."),
        },
        "required": ["criteria", "trial_notes"],
        "additionalProperties": False,
        "$defs": {
            "criterion": CRITERION,
            "code": CODE,
            "time_window": TIME_WINDOW,
            **CONDITION_KINDS,
        },
    }


def rule_set_schema() -> dict:
    """Schema des Regelpakets pro Studie, wie es die App herunterlädt."""
    llm = llm_output_schema()
    return {
        "$schema": "https://json-schema.org/draft/2020-12/schema",
        "$id": f"https://studienfinder.example/schema/criteria-rules/{SCHEMA_VERSION}",
        "title": "Studienfinder – strukturierte Ein- und Ausschlusskriterien einer Studie",
        "type": "object",
        "properties": {
            "schema_version": {"type": "string", "const": SCHEMA_VERSION},
            "nct_id": _s("string"),
            "criteria_hash": _s("string", description="SHA-256-Präfix des Quelltextes; ändert er sich, wird neu strukturiert."),
            "generator": _obj({"model": _s("string"), "effort": _s("string"), "generated_at": _s("string")}),
            "criteria": llm["properties"]["criteria"],
            "trial_notes": _s("string"),
        },
        "required": ["schema_version", "nct_id", "criteria_hash", "generator", "criteria", "trial_notes"],
        "additionalProperties": False,
        "$defs": llm["$defs"],
    }


def write_schema_file() -> None:
    RULES_SCHEMA_PATH.parent.mkdir(parents=True, exist_ok=True)
    RULES_SCHEMA_PATH.write_text(json.dumps(rule_set_schema(), ensure_ascii=False, indent=2) + "\n")


# --------------------------------------------------------------------------- Validierung

ICD10_RE = re.compile(r"^[A-Z]\d{2}(\.[0-9A-Z]{1,2})?(-[A-Z]\d{2}(\.[0-9A-Z]{1,2})?)?$")
ATC_RE = re.compile(r"^[A-Z](\d{2}([A-Z]([A-Z](\d{2})?)?)?)?$")
ICDO_RE = re.compile(r"^\d{4}/\d$")


def validate_rule_set(rule_set: dict) -> list[str]:
    """Schema- und Plausibilitätsprüfung. Gibt eine Liste von Befunden zurück (leer = ok)."""
    from .terminology import loinc_check_digit_ok

    issues: list[str] = []
    validator = jsonschema.Draft202012Validator(rule_set_schema())
    for err in validator.iter_errors(rule_set):
        issues.append(f"schema: {'/'.join(map(str, err.absolute_path))}: {err.message[:160]}")
    seen: set[str] = set()
    for c in rule_set.get("criteria", []):
        cid = c.get("id", "?")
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
            if cond.get("kind") == "observation" and cond.get("loinc") and not loinc_check_digit_ok(cond["loinc"]):
                issues.append(f"{cid}: LOINC {cond['loinc']} mit falscher Prüfziffer")
            for code in cond.get("codes", []):
                sysname, value = code.get("system"), code.get("code", "")
                if sysname == "ICD-10-GM" and not ICD10_RE.match(value):
                    issues.append(f"{cid}: ICD-10-GM-Code unplausibel: {value}")
                if sysname == "ORPHA" and not value.replace("ORPHA:", "").isdigit():
                    issues.append(f"{cid}: ORPHA-Code unplausibel: {value}")
                if sysname == "ICD-O-3-M" and not ICDO_RE.match(value):
                    issues.append(f"{cid}: ICD-O-3-Morphologie unplausibel: {value}")
            for atc in cond.get("atc_codes", []):
                if not ATC_RE.match(atc):
                    issues.append(f"{cid}: ATC-Code unplausibel: {atc}")
    return issues
