"""Tests der Matching-Logik mit handgeschriebenen Regeln (unabhängig vom LLM)."""

import datetime as dt
import json

import pytest

from studienfinder.config import FIXTURES_DIR
from studienfinder.matching.engine import (
    TV, Evaluator, evaluate_criterion, icd_matches, stage_matches, t_and, t_not, t_or,
)

REF = dt.date(2026, 12, 4)


def profile(name: str) -> dict:
    return json.loads((FIXTURES_DIR / "patients" / f"{name}.json").read_text())


def crit(type_="inclusion", conditions=(), logic="all", form="full", remainder=None, category="other"):
    return {
        "id": "X1", "type": type_, "cohort": None, "original_text": "", "summary_de": "", "category": category,
        "formalizability": form, "logic": logic, "conditions": list(conditions), "remainder_logic": remainder,
        "not_formalized_reason": None if form == "full" else "other", "patient_question_de": None, "confidence": "high",
    }


def obs(analyte, comparator, value, unit, value_high=None):
    return {"kind": "observation", "negated": False, "label": analyte, "analyte": analyte, "loinc": None,
            "comparator": comparator, "value": value, "value_high": value_high, "unit": unit}


def cond(codes, status="active", negated=False, tw=None):
    return {"kind": "condition", "negated": negated, "label": "x", "codes": codes, "clinical_status": status, "time_window": tw}


def therapy(cls, substances=(), atc=(), timing="prior", tw=None, lines=None, outcome="any", negated=False):
    return {"kind": "therapy", "negated": negated, "label": cls, "therapy_class": cls, "substances": list(substances),
            "atc_codes": list(atc), "timing": timing, "time_window": tw,
            "lines_comparator": lines[0] if lines else None, "lines_value": lines[1] if lines else None,
            "setting": None, "outcome": outcome}


def run(p, c):
    return evaluate_criterion(Evaluator(p, REF), c)


def test_kleene():
    T, F, U = TV.TRUE, TV.FALSE, TV.UNKNOWN
    assert t_and([T, U]) is U and t_and([F, U]) is F and t_and([T, T]) is T
    assert t_or([F, U]) is U and t_or([T, U]) is T and t_or([F, F]) is F
    assert t_not(U) is U and t_not(T) is F


def test_icd_hierarchy_and_ranges():
    assert icd_matches("C34", "C34.1")
    assert not icd_matches("C34.3", "C34.1")
    assert icd_matches("C00-C97", "C50.4")
    assert not icd_matches("C00-C97", "D05.1")


def test_stage_matching():
    assert stage_matches("III", "IIIB")
    assert stage_matches("IV", "IVA")
    assert not stage_matches("I", "IV")
    assert not stage_matches("IIIB", "IIIA")
    assert stage_matches("M1", "M1b")


def test_exclusion_is_inverted_and_refuted_condition_counts():
    p = profile("P1-nsclc-egfr")
    c = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "C79.3", "display": ""}])])
    r = run(p, c)
    assert r.met is TV.TRUE  # Hirnmetastasen ausdrücklich verneint → Ausschluss greift nicht


def test_closed_world_only_with_completeness():
    p = profile("P1-nsclc-egfr")
    hiv = crit("exclusion", [cond([{"system": "ICD-10-GM", "code": "B20-B24", "display": "HIV"}], status="any")])
    assert run(p, hiv).met is TV.TRUE
    assert run(p, hiv).conditions[0].assumed
    p["completeness"]["conditions"] = False
    r = run(p, hiv)
    assert r.met is TV.UNKNOWN and r.unknown_cause == "fehlende_angabe"


def test_primary_diagnosis_with_histology_axis():
    p = profile("P1-nsclc-egfr")
    nsclc = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C34", "display": ""},
                                   {"system": "ICD-O-3-M", "code": "8140/3", "display": ""}])])
    assert run(p, nsclc).met is TV.TRUE
    squamous = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C34", "display": ""},
                                      {"system": "ICD-O-3-M", "code": "8070/3", "display": ""}])])
    assert run(p, squamous).met is TV.UNKNOWN  # ohne Morphologie-Hierarchie keine sichere Aussage
    breast = crit(conditions=[cond([{"system": "ICD-10-GM", "code": "C50", "display": ""}])])
    assert run(p, breast).met is TV.FALSE


def test_unit_conversion_and_uln():
    p = profile("P2-mamma-hr-pos")  # Hb 8.1 mmol/L ≈ 13.0 g/dL; AST 48 U/L bei ONG 35
    assert run(p, crit(conditions=[obs("hemoglobin", "ge", 9, "g/dL")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("hemoglobin", "ge", 14, "g/dL")])).met is TV.FALSE
    assert run(p, crit(conditions=[obs("ast", "le", 2.5, "xULN")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("ast", "le", 1.0, "xULN")])).met is TV.FALSE
    assert run(p, crit(conditions=[obs("platelets", "ge", 100000, "/uL")])).met is TV.TRUE
    assert run(p, crit(conditions=[obs("hba1c", "lt", 8, "%")])).met is TV.UNKNOWN


def test_ecog_karnofsky_mapping():
    p = profile("P1-nsclc-egfr")  # ECOG 1 ≈ KPS 70–80
    kps = lambda op, v: crit(conditions=[{"kind": "score", "negated": False, "label": "KPS", "scale": "KARNOFSKY",
                                          "comparator": op, "value": v, "value_high": None}])
    assert run(p, kps("ge", 70)).met is TV.TRUE
    assert run(p, kps("ge", 80)).met is TV.UNKNOWN
    assert run(p, kps("ge", 90)).met is TV.FALSE


def test_therapy_classes_washout_and_lines():
    p = profile("P2-mamma-hr-pos")
    # Vorherige CDK4/6-Inhibitor-Therapie über ATC-Präfix
    assert run(p, crit(conditions=[therapy("targeted_therapy", atc=["L01EF"])])).met is TV.TRUE
    # Ausschluss: Chemotherapie innerhalb 4 Wochen → letzte Chemo 2019 → Ausschluss greift nicht
    chemo_recent = crit("exclusion", [therapy("chemotherapy", tw={"relation": "within_past", "amount": 4, "unit": "weeks", "reference": "first_dose"})])
    assert run(p, chemo_recent).met is TV.TRUE
    # Auswaschphase endokrine Therapie ≥ 4 Wochen: Letrozol bis 30.09.2026 → erfüllt
    washout = crit(conditions=[therapy("endocrine_therapy", tw={"relation": "more_than_ago", "amount": 4, "unit": "weeks", "reference": "first_dose"})])
    assert run(p, washout).met is TV.TRUE
    # „Keine vorherige Immuntherapie“ (negiert) → keine im Profil, Therapien vollständig → erfüllt
    assert run(p, crit(conditions=[therapy("immunotherapy", negated=True)])).met is TV.TRUE
    # Mindestens 2 Linien systemischer Therapie
    assert run(p, crit(conditions=[therapy("systemic_anticancer_therapy", lines=("ge", 2))])).met is TV.TRUE
    # Progress unter CDK4/6-Inhibitor
    assert run(p, crit(conditions=[therapy("specific_substance", substances=["ribociclib"], outcome="progressed")])).met is TV.TRUE


def test_partial_remainder_logic():
    p = profile("P1-nsclc-egfr")
    infection = cond([{"system": "ICD-10-GM", "code": "A41", "display": "Sepsis"}])
    # Ausschluss „aktive Infektion, die i.v.-Antibiotika erfordert“: Kern nicht erfüllt → Rest egal
    r = run(p, crit("exclusion", [infection], form="partial", remainder="and"))
    assert r.met is TV.TRUE
    # Ausschluss „schwere Herzerkrankung, z. B. … oder andere“: Kern nein → Rest offen
    r = run(p, crit("exclusion", [infection], form="partial", remainder="or"))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "nicht_formalisierbar"


def test_biomarkers_receptor_vs_gene():
    p = profile("P2-mamma-hr-pos")
    bm = lambda marker, result, variant=None: crit(conditions=[{
        "kind": "biomarker", "negated": False, "label": marker, "marker": marker, "result": result,
        "variant": variant, "comparator": None, "value": None, "unit": None}])
    assert run(p, bm("HR", "positive")).met is TV.TRUE
    assert run(p, bm("HER2", "negative")).met is TV.TRUE  # HER2-low zählt als HER2-negativ (ASCO/CAP)
    assert run(p, bm("HER2", "low")).met is TV.TRUE
    assert run(p, bm("ESR1", "mutated")).met is TV.FALSE  # ER-positiv (IHC) ≠ ESR1-Mutation
    assert run(p, bm("BRCA2", "mutated")).met is TV.TRUE
    p1 = profile("P1-nsclc-egfr")
    assert run(p1, bm("EGFR", "mutated", "exon 19 deletion or L858R")).met is TV.TRUE
    assert run(p1, bm("EGFR", "mutated", "exon 20 insertion")).met is TV.FALSE
    assert run(p1, bm("ALK", "fusion_rearrangement")).met is TV.FALSE


def test_not_formalizable_is_unknown():
    p = profile("P3-als")
    r = run(p, crit(form="none"))
    assert r.met is TV.UNKNOWN and r.unknown_cause == "nicht_formalisierbar"


@pytest.mark.parametrize("code,ok", [("718-7", True), ("2160-0", True), ("1975-2", True), ("718-8", False), ("abc", False)])
def test_loinc_check_digit(code, ok):
    from studienfinder.terminology import loinc_check_digit_ok
    assert loinc_check_digit_ok(code) is ok


def test_registry_id_classification():
    from studienfinder.ids import classify_id
    assert classify_id("2025-521398-15") == [("eu_ct", "2025-521398-15-00")]
    assert classify_id("2015-001234-56") == [("eudract", "2015-001234-56")]
    assert classify_id("DRKS00039775") == [("drks", "DRKS00039775")]
    assert ("nct", "NCT01234567") in classify_id("see NCT01234567")
