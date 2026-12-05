"""Konformitätssuite Python ↔ Swift: erwartete Ergebnisse der Referenz-Engine als JSON.

``uv run studienfinder conformance`` schreibt nach ``conformance/`` (Repo-Wurzel):

    trials.json            Studien + Regeln genau so, wie sie im Release-Paket stehen (Eingabe für beide Engines)
    profiles/*.json        fiktive Profile: 3 Fixtures, gezielte Varianten, deterministisch zufällige Profile
    match-cases.json       pro (Profil, Studie[, ohne Herabstufung]): Status, Kohorte, Ergebnis je Kriterium und
                           Bedingung inkl. deutscher Begründung, nächstes Zentrum
    ranking-cases.json     Reihenfolge der Studien pro Profil (rank)
    criterion-cases.json   alle Kriterienauswertungen, die die pytest-Suite ausführt (Profil, Kriterium, Ergebnis)
    unit-cases.json        Einzelfunktionen (ICD, Stadium, Variante, ATC-Klassen, Einheiten, Kleene)

Die Swift-Engine muss alle Fälle exakt reproduzieren (auch die Begründungstexte). Stichtag: 2026-12-04.
"""

from __future__ import annotations

import copy
import datetime as dt
import json
import random
from pathlib import Path

from .config import FIXTURES_DIR, REPO_DIR
from .matching import engine
from .matching.engine import TV, CondResult, CriterionResult, TrialMatch, match_trial, rank
from .publish import collect

OUT_DIR = REPO_DIR / "conformance"
REF = dt.date(2026, 12, 4)
SEED = 20261204


# --------------------------------------------------------------------------- Serialisierung


def tv(v: TV | None) -> str | None:
    return None if v is None else v.name.lower()


def ser_cond(r: CondResult) -> dict:
    return {"value": tv(r.value), "reason": r.reason, "missing": r.missing, "assumed": r.assumed}


def ser_crit(r: CriterionResult) -> dict:
    return {"id": r.criterion["id"], "met": tv(r.met), "unknown_cause": r.unknown_cause, "core": tv(r.core),
            "conditions": [ser_cond(c) for c in r.conditions]}


def ser_match(m: TrialMatch) -> dict:
    return {"nct_id": m.nct_id, "status": m.status, "cohort": m.cohort, "relevance_note": m.relevance_note,
            "nearest_site": m.nearest_site, "diagnosis_confirmed": m.diagnosis_confirmed,
            "results": [ser_crit(r) for r in m.results]}


# --------------------------------------------------------------------------- Profile


def _fixture(name: str) -> dict:
    return json.loads((FIXTURES_DIR / "patients" / f"{name}.json").read_text())


def _variant(base: dict, vid: str, desc: str, fn) -> dict:
    p = copy.deepcopy(base)
    fn(p)
    p["id"], p["description_de"] = vid, f"FIKTIV. Variante: {desc}"
    return p


def targeted_profiles() -> list[dict]:
    p1, p2, p3 = _fixture("P1-nsclc-egfr"), _fixture("P2-mamma-hr-pos"), _fixture("P3-als")
    out = [p1, p2, p3]

    def incomplete(p):
        p["completeness"] = {"conditions": False, "therapies": False}

    def no_histology(p):
        p["conditions"][0].pop("histology", None)

    def alk(p):
        for b in p["biomarkers"]:
            if b["marker"] == "EGFR":
                b.update(result="wildtype", variant=None)
            if b["marker"] == "ALK":
                b.update(result="fusion_rearrangement", variant="EML4-ALK")

    def squamous(p):
        p["conditions"][0]["histology"] = "squamous_cell_carcinoma"

    def sclc(p):
        p["conditions"][0]["histology"] = "small_cell_carcinoma"

    def osimertinib(p):
        p["therapies"].append({"label": "Osimertinib", "therapy_classes": ["targeted_therapy"], "substances": ["osimertinib"],
                               "atc_codes": ["L01EB04"], "start_date": "2026-11-01", "line": 1, "setting": "metastatic",
                               "outcome": "progressed"})

    def brain_mets(p):
        for c in p["conditions"]:
            if any(x["code"].startswith("C79.3") for x in c["codes"]):
                c.update(verification="confirmed", clinical_status="active", onset_date="2026-11-20")
                c.pop("abatement_date", None)

    def young_male(p):
        p.update(sex="male", birth_date="1998-03-01")
        p["reproductive"] = {}

    def her2_pos(p):
        for b in p["biomarkers"]:
            if b["marker"] == "HER2":
                b.update(result="positive", variant="IHC 3+")

    def no_brca(p):
        p["biomarkers"] = [b for b in p["biomarkers"] if b["marker"] != "BRCA2"]

    def ecog2_old_labs(p):
        p["scores"] = [{"scale": "ECOG", "value": 2, "date": "2026-11-28"}]
        for o in p["observations"]:
            o["date"] = "2025-01-01"

    def no_home(p):
        p.pop("home", None)

    def no_riluzole(p):
        p["therapies"] = [t for t in p["therapies"] if "riluzole" not in t.get("substances", [])]

    def late_onset(p):
        for c in p["conditions"]:
            c["onset_date"] = "2020-01-01"

    def peritoneal(p):
        # Darmkrebs mit Peritonealkarzinose: erfüllt alle Kriterien des Registers NCT04108936 (Status „passend“)
        p["conditions"] = [
            {"label": "Adenokarzinom des Sigmas", "primary": True,
             "codes": [{"system": "ICD-10-GM", "code": "C18.7", "display": "Bösartige Neubildung: Colon sigmoideum"}],
             "clinical_status": "active", "verification": "confirmed", "onset_date": "2026-03-01", "histology": "adenocarcinoma",
             "stages": [{"system": "UICC_AJCC", "value": "IVB"}], "disease_status": {"metastatic": True}},
            {"label": "Peritonealkarzinose",
             "codes": [{"system": "ICD-10-GM", "code": "C78.6",
                        "display": "Sekundäre bösartige Neubildung des Retroperitoneums und des Peritoneums"}],
             "clinical_status": "active", "verification": "confirmed", "onset_date": "2026-10-01"},
        ]
        p["biomarkers"], p["therapies"] = [], []

    def minimal(p):
        keep = {"id", "fictional", "description_de", "birth_date", "sex"}
        for k in list(p):
            if k not in keep:
                p.pop(k)
        p["completeness"] = {"conditions": False, "therapies": False}
        p["conditions"], p["biomarkers"], p["observations"], p["scores"], p["therapies"] = [], [], [], [], []

    out += [
        _variant(p1, "V01-p1-unvollstaendig", "P1, Diagnosen/Therapien nicht als vollständig bestätigt", incomplete),
        _variant(p1, "V02-p1-ohne-histologie", "P1 ohne Histologie", no_histology),
        _variant(p1, "V03-p1-alk", "P1 mit ALK-Fusion statt EGFR", alk),
        _variant(p1, "V04-p1-plattenepithel", "P1 mit Plattenepithelkarzinom", squamous),
        _variant(p1, "V05-p1-kleinzellig", "P1 mit kleinzelligem Karzinom", sclc),
        _variant(p1, "V06-p1-osimertinib", "P1 mit Progress unter Osimertinib", osimertinib),
        _variant(p1, "V07-p1-hirnmetastasen", "P1 mit aktiven Hirnmetastasen", brain_mets),
        _variant(p1, "V08-p1-junger-mann", "P1 als 28-jähriger Mann", young_male),
        _variant(p1, "V09-p1-ohne-wohnort", "P1 ohne Wohnort", no_home),
        _variant(p2, "V10-p2-her2-positiv", "P2 HER2-positiv", her2_pos),
        _variant(p2, "V11-p2-ohne-brca", "P2 ohne BRCA2-Befund", no_brca),
        _variant(p2, "V12-p2-unvollstaendig", "P2 nicht vollständig bestätigt", incomplete),
        _variant(p2, "V13-p2-ecog2-alte-labore", "P2 mit ECOG 2 und veralteten Laborwerten", ecog2_old_labs),
        _variant(p2, "V14-p2-hirnmetastasen", "P2 mit aktiven Hirnmetastasen", brain_mets),
        _variant(p3, "V15-p3-ohne-riluzol", "P3 ohne Riluzol", no_riluzole),
        _variant(p3, "V16-p3-spaeter-beginn", "P3 mit Erkrankungsbeginn 2020", late_onset),
        _variant(p3, "V17-p3-unvollstaendig", "P3 nicht vollständig bestätigt", incomplete),
        _variant(p1, "V18-minimal", "nur Geburtsdatum und Geschlecht", minimal),
        _variant(p1, "V19-peritonealkarzinose", "Darmkrebs mit Peritonealkarzinose (alle Kriterien eines Registers erfüllt)",
                 peritoneal),
    ]
    return out


def random_profiles(n: int, seed: int = SEED) -> list[dict]:
    """Deterministisch zufällige Profile aus Bausteinen der Fixtures und der Regelpakete (Differentialtest)."""
    rng = random.Random(seed)
    fixtures = [_fixture(f) for f in ("P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als")]
    conds = [c for f in fixtures for c in f["conditions"]]
    extra_conds = [
        {"label": "Typ-2-Diabetes", "codes": [{"system": "ICD-10-GM", "code": "E11.9", "display": ""}], "clinical_status": "active",
         "verification": "confirmed", "onset_date": "2018-05-01"},
        {"label": "Herzinsuffizienz", "codes": [{"system": "ICD-10-GM", "code": "I50.1", "display": ""}], "clinical_status": "active",
         "verification": "confirmed", "onset_date": "2024-03-01"},
        {"label": "Chronische Hepatitis B", "codes": [{"system": "ICD-10-GM", "code": "B18.1", "display": ""}], "clinical_status": "active",
         "verification": "confirmed"},
        {"label": "HIV", "codes": [{"system": "ICD-10-GM", "code": "B20-B24", "display": ""}], "verification": "refuted"},
        {"label": "Melanom 2012", "codes": [{"system": "ICD-10-GM", "code": "C43.5", "display": ""}], "clinical_status": "resolved",
         "verification": "confirmed", "onset_date": "2012-04-01", "abatement_date": "2012-09-01", "histology": "melanoma"},
        {"label": "Pneumonie", "codes": [{"system": "ICD-10-GM", "code": "J18.9", "display": ""}], "clinical_status": "active",
         "verification": "confirmed", "onset_date": "2026-11-28"},
        {"label": "Interstitielle Lungenerkrankung", "codes": [{"system": "ICD-10-GM", "code": "J84.1", "display": ""}],
         "clinical_status": "resolved", "verification": "confirmed", "onset_date": "2023-01-01", "abatement_date": "2023-06-01"},
        {"label": "ALS", "codes": [{"system": "ICD-10-GM", "code": "G12.2", "display": ""}, {"system": "ORPHA", "code": "ORPHA:803", "display": ""}],
         "clinical_status": "active", "verification": "confirmed", "onset_date": "2025-11-01"},
    ]
    therapies = [t for f in fixtures for t in f["therapies"]] + [
        {"label": "Pembrolizumab", "therapy_classes": ["immunotherapy"], "substances": ["pembrolizumab"], "atc_codes": ["L01FF02"],
         "start_date": "2025-01-10", "end_date": "2025-12-01", "setting": "metastatic", "outcome": "progressed", "line": 1},
        {"label": "Carboplatin/Pemetrexed", "therapy_classes": ["chemotherapy"], "substances": ["carboplatin", "pemetrexed"],
         "atc_codes": ["L01XA02", "L01BA04"], "start_date": "2026-01-05", "end_date": "2026-05-01", "setting": "metastatic", "line": 2},
        {"label": "Olaparib", "therapy_classes": ["targeted_therapy"], "substances": ["olaparib"], "atc_codes": ["L01XK01"],
         "start_date": "2026-10-01", "setting": "metastatic"},
        {"label": "Trastuzumab deruxtecan", "therapy_classes": ["antibody_drug_conjugate"], "substances": ["trastuzumab deruxtecan"],
         "atc_codes": ["L01FD04"], "start_date": "2024-02-01", "end_date": "2024-11-01", "setting": "metastatic", "outcome": "intolerant"},
        {"label": "Prednisolon", "therapy_classes": ["systemic_corticosteroids"], "substances": ["prednisolone"], "atc_codes": ["H02AB06"],
         "start_date": "2026-11-15"},
        {"label": "Bestrahlung Thorax", "therapy_classes": ["radiotherapy"], "start_date": "2026-11-10", "end_date": "2026-11-25"},
        {"label": "Edaravon", "therapy_classes": ["specific_substance"], "substances": ["edaravone"], "atc_codes": ["N07XX14"],
         "start_date": "2026-02-01"},
    ]
    biomarkers = [b for f in fixtures for b in f["biomarkers"]] + [
        {"marker": "PD-L1", "result": "positive", "value": 60, "unit": "%"},
        {"marker": "PD-L1", "result": "positive", "value": 10, "unit": "%"},
        {"marker": "KRAS", "result": "mutated", "variant": "G12C"},
        {"marker": "MSI", "result": "high"},
        {"marker": "MET", "result": "amplified"},
        {"marker": "HER2", "result": "positive", "variant": "IHC 3+"},
        {"marker": "SOD1", "result": "mutated", "variant": "A4V"},
    ]
    observations = [o for f in fixtures for o in f["observations"]] + [
        {"analyte": "hemoglobin", "value": 8.5, "unit": "g/dL", "date": "2026-11-30"},
        {"analyte": "creatinine_clearance", "value": 42, "unit": "mL/min", "date": "2026-11-30"},
        {"analyte": "egfr", "value": 75, "unit": "mL/min/{1.73_m2}", "date": "2026-11-30"},
        {"analyte": "qtc", "value": 480, "unit": "ms", "date": "2026-11-30"},
        {"analyte": "bilirubin_total", "value": 2.1, "unit": "mg/dL", "date": "2026-11-30", "ref_high": 1.2},
    ]
    scores = [
        {"scale": "ECOG", "value": 0, "date": "2026-11-28"}, {"scale": "ECOG", "value": 1, "date": "2026-11-28"},
        {"scale": "ECOG", "value": 2, "date": "2026-11-28"}, {"scale": "KARNOFSKY", "value": 70, "date": "2026-11-28"},
        {"scale": "ALSFRS_R", "value": 38, "date": "2026-11-20"},
    ]
    homes = [{"city": "Köln", "lat": 50.9375, "lon": 6.9603}, {"city": "Berlin", "lat": 52.52, "lon": 13.405},
             {"city": "München", "lat": 48.1374, "lon": 11.5755}, {"city": "Hamburg", "lat": 53.5511, "lon": 9.9937}, None]
    stages = [[{"system": "UICC_AJCC", "value": v}] for v in ("IIIA", "IIIB", "IVA", "IVB", "IV", "II")]
    out = []
    for i in range(n):
        primary = copy.deepcopy(rng.choice([c for c in conds if c.get("primary")]))
        if rng.random() < 0.5:
            primary["stages"] = rng.choice(stages)
        if rng.random() < 0.3:
            primary["histology"] = rng.choice(["adenocarcinoma", "squamous_cell_carcinoma", "small_cell_carcinoma",
                                               "non_small_cell_carcinoma_nos", "ductal_carcinoma", "lobular_carcinoma", "other", None])
        others = rng.sample(conds + extra_conds, k=rng.randint(0, 4))
        p = {
            "id": f"R{i + 1:02d}-zufall", "fictional": True, "description_de": "FIKTIV. Deterministisch zufälliges Profil",
            "birth_date": f"{rng.randint(1940, 2006)}-{rng.randint(1, 12):02d}-{rng.randint(1, 28):02d}",
            "sex": rng.choice(["female", "male"]),
            "completeness": {"conditions": rng.random() < 0.6, "therapies": rng.random() < 0.6},
            "conditions": [primary] + [copy.deepcopy(c) for c in others if not c.get("primary")],
            "biomarkers": copy.deepcopy(rng.sample(biomarkers, k=rng.randint(0, 5))),
            "observations": copy.deepcopy(rng.sample(observations, k=rng.randint(0, 6))),
            "scores": [copy.deepcopy(rng.choice(scores))] if rng.random() < 0.8 else [],
            "therapies": copy.deepcopy(rng.sample(therapies, k=rng.randint(0, 4))),
            "reproductive": rng.choice([{}, {"pregnant": False, "breastfeeding": False}, {"childbearing_potential": True, "pregnant": False},
                                        {"postmenopausal": True}]),
        }
        # doppelte Biomarker entfernen (erster gewinnt), damit Profile plausibel bleiben
        seen, bms = set(), []
        for b in p["biomarkers"]:
            if b["marker"] not in seen:
                seen.add(b["marker"])
                bms.append(b)
        p["biomarkers"] = bms
        home = rng.choice(homes)
        if home:
            p["home"] = home
        out.append(p)
    return out


# --------------------------------------------------------------------------- Einzelfunktionen

# Zusätzliche Variantenschreibweisen (Austausch mit X, Dreibuchstabencode, Deletion/Insertion auf Proteinebene,
# Verneinung, Herkunft), die in den Regelpaketen und Profilen (noch) nicht vorkommen
VARIANT_PROBES_RULE = ["G719X", "V600", "without T790M", "non-V600", "germline", "somatic or germline", "E746_A750del",
                       "exon 19", "exon 20 insertion", "p.Leu858Arg", "T790M", "R1443*", "exon 14 skipping or D1010H"]
VARIANT_PROBES_PROFILE = ["G719A", "G719X", "E746_A750del", "L747_P753delinsS", "D770_N771insSVD", "A767_V769dup",
                          "Y772_A775dup", "other", "T790M", "V600E", "V600K", "somatic", "germline", "p.Leu858Arg",
                          "exon 19", "exon 19 deletions", "D1010H", "c.3028+1G>T", "R1443*", "ctDNA: keine Mutation"]


def unit_cases(trials: list[dict], profiles: list[dict]) -> dict:
    from . import terminology as term

    rule_codes = sorted({code["code"] for t in trials for c in t["rules"]["criteria"] for cond in c["conditions"]
                         for code in cond.get("codes", []) if code["system"] == "ICD-10-GM"})
    prof_codes = sorted({code["code"] for p in profiles for c in p.get("conditions", []) for code in c.get("codes", [])
                         if code["system"] == "ICD-10-GM"} | {"C34.1", "C50.4", "D05.1", "C79.3", "C78.7", "G12.2", "Z93.1", "C77.0"})
    icd = [{"criterion": a, "profile": b, "result": engine.icd_matches(a, b)} for a in rule_codes for b in prof_codes]
    secondary = [{"code": c, "result": engine.is_secondary_neoplasm(c)} for c in rule_codes + prof_codes]
    stage_vals = ["0", "I", "IA", "IB", "II", "IIA", "IIB", "III", "IIIA", "IIIB", "IIIC", "IV", "IVA", "IVB", "M0", "M1", "M1a",
                  "M1b", "M1c", "T1", "T2", "T3", "T4", "N0", "N1", "N2", "N3", "A", "B", "C"]
    stages = [{"criterion": a, "profile": b, "result": engine.stage_matches(a, b)} for a in stage_vals for b in stage_vals]
    variants_rule = sorted({cond["variant"] for t in trials for c in t["rules"]["criteria"] for cond in c["conditions"]
                            if cond.get("kind") == "biomarker" and cond.get("variant")})
    markers_rule = sorted({cond["marker"] for t in trials for c in t["rules"]["criteria"] for cond in c["conditions"]
                           if cond.get("kind") == "biomarker"})
    prof_variants = sorted({b.get("variant") or "" for p in profiles for b in p.get("biomarkers", [])} |
                           {"exon 19 deletion", "L858R", "exon 20 insertion", "T790M", "G12C", "V600E", "amplification",
                            "exon 14 skipping", "germline, pathogenic", ""})
    variant_classes = ["activating mutation", "sensitizing mutation", "common mutation", "pathogenic germline mutation"]

    def variant_case(marker: str, v: str, pv: str) -> dict:
        alts = [a.strip().lower() for a in __import__("re").split(r"\bor\b|,|/|;", v) if a.strip()]
        return {"marker": term.normalize_marker(marker), "alts": alts, "profile_variant": pv.lower(),
                "result": tv(engine.variant_satisfies(term.normalize_marker(marker), alts, pv.lower()))}

    variant_cases = [variant_case(marker, v, pv)
                     for marker in sorted(set(markers_rule) | {"EGFR", "KRAS", "BRAF", "MET", "BRCA1", "BRCA2", "ALK"})
                     for v in variants_rule + variant_classes for pv in prof_variants]
    # Zusatzschreibweisen nur für Marker, bei denen sie vorkommen (sonst wächst die Datei unnötig)
    probe_profile = sorted(set(VARIANT_PROBES_PROFILE) - set(prof_variants))
    for marker in ("EGFR", "ERBB2", "BRAF", "MET", "BRCA1"):
        variant_cases += [variant_case(marker, v, pv) for v in VARIANT_PROBES_RULE for pv in prof_variants + probe_profile]
        variant_cases += [variant_case(marker, v, pv) for v in variants_rule + variant_classes for pv in probe_profile]
    atcs = sorted({a for t in trials for c in t["rules"]["criteria"] for cond in c["conditions"] for a in cond.get("atc_codes", [])} |
                  {a for p in profiles for t in p.get("therapies", []) for a in t.get("atc_codes", [])} |
                  {"L01EB04", "L01EH03", "L01FD04", "L01FD03", "L01FF02", "L01FX04", "L01EF02", "L02BG04", "L02BA03", "L01XK01",
                   "L01ED01", "L01EA01", "L01XC", "L01FD01"})
    atc_cases = [{"atc": a, "classes": sorted(term.classes_from_atc([a]))} for a in atcs]
    closure = [{"classes": [c], "closure": sorted(term.therapy_class_closure({c}))} for c in term.THERAPY_CLASSES]
    markers = sorted(set(markers_rule) | {b["marker"] for p in profiles for b in p.get("biomarkers", [])} |
                     {"HER-2", "her2", "PD-L1", "PDL1", "ERBB2", "estrogen receptor", "HR", "MSI-H", "dMMR"})
    marker_cases = [{"marker": m, "normalized": term.normalize_marker(m)} for m in markers]
    unit_obs = []
    for t in trials:
        for c in t["rules"]["criteria"]:
            for cond in c["conditions"]:
                if cond.get("kind") == "observation" and cond.get("unit") not in ("xULN", "xLLN"):
                    unit_obs.append((cond["analyte"], cond["value"], cond["unit"]))
    for p in profiles:
        for o in p.get("observations", []):
            unit_obs.append((o["analyte"], o["value"], o.get("unit")))
    conv = []
    for analyte, value, unit in sorted(set(unit_obs), key=str):
        key = term.analyte_key(analyte) if hasattr(term, "analyte_key") else analyte
        try:
            res = term.to_canonical(key, value, unit)
        except Exception as e:  # noqa: BLE001
            res = f"error:{type(e).__name__}"
        conv.append({"analyte": analyte, "value": value, "unit": unit, "result": res})
    units = sorted({u for _, _, u in unit_obs if u} | {"10^9/L", "x10*9/L", "G/L", "/µL", "µmol/l", "mmol/l", "g/l"})
    unit_norm = [{"unit": u, "normalized": term.normalize_unit(u)} for u in units]
    T, F, U = "true", "false", "unknown"
    vals = [TV.TRUE, TV.FALSE, TV.UNKNOWN]
    kleene = {
        "not": [{"a": tv(a), "result": tv(engine.t_not(a))} for a in vals],
        "and": [{"a": tv(a), "b": tv(b), "result": tv(engine.t_and([a, b]))} for a in vals for b in vals],
        "or": [{"a": tv(a), "b": tv(b), "result": tv(engine.t_or([a, b]))} for a in vals for b in vals],
        "empty": {"and": tv(engine.t_and([])), "or": tv(engine.t_or([]))},
    }
    assert {T, F, U} >= {x["result"] for x in kleene["and"]}
    settings = sorted({cond.get("setting") or "" for t in trials for c in t["rules"]["criteria"] for cond in c["conditions"]
                       if cond.get("kind") == "therapy"} | {t.get("setting") or "" for p in profiles for t in p.get("therapies", [])})
    setting_cases = [{"text": s, "groups": sorted(engine.setting_groups(s))} for s in settings]
    dates = ["2026", "2026-11", "2026-11-28", "2019-02-10", "", "unbekannt", "2026-02-30"]
    date_cases = [{"text": d, "result": (lambda r: r.isoformat() if r else None)(engine.parse_date(d))} for d in dates]
    areas = [{"code": c, "areas": sorted(engine.icd_areas(c))} for c in prof_codes + rule_codes]
    return {"icd_matches": icd, "is_secondary_neoplasm": secondary, "stage_matches": stages, "variant_satisfies": variant_cases,
            "classes_from_atc": atc_cases, "therapy_class_closure": closure, "normalize_marker": marker_cases,
            "to_canonical": conv, "normalize_unit": unit_norm, "kleene": kleene, "setting_groups": setting_cases,
            "parse_date": date_cases, "icd_areas": areas}


# --------------------------------------------------------------------------- Kriterienfälle aus der pytest-Suite

_RECORDED: list[dict] = []


def pytest_configure(config):  # pytest-Plugin: zeichnet jede Kriterienauswertung der Testsuite auf
    original = engine.evaluate_criterion

    def recording(ev, crit):
        res = original(ev, crit)
        _RECORDED.append({"profile": copy.deepcopy(ev.p), "ref_date": ev.ref.isoformat(),
                          "downgrade_unreviewed": ev.downgrade_unreviewed, "criterion": copy.deepcopy(crit),
                          "expected": ser_crit(res)})
        return res

    engine.evaluate_criterion = recording


def record_criterion_cases(backend_dir: Path) -> list[dict]:
    import pytest

    _RECORDED.clear()
    code = pytest.main(["-q", "-p", "studienfinder.conformance", str(backend_dir / "tests"), "-p", "no:cacheprovider"])
    if code != 0:
        raise RuntimeError("pytest-Suite schlägt fehl – keine Konformitätsfälle")
    seen, out = set(), []
    for r in _RECORDED:
        k = json.dumps(r, sort_keys=True, ensure_ascii=False)
        if k not in seen:
            seen.add(k)
            out.append(r)
    return out


# --------------------------------------------------------------------------- Erzeugen


def _dump(path: Path, obj, compact: bool = False) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    text = json.dumps(obj, ensure_ascii=False, sort_keys=True, separators=(",", ":")) if compact else \
        json.dumps(obj, ensure_ascii=False, indent=1, sort_keys=True)
    path.write_text(text + "\n")


def generate(n_random: int = 40) -> dict:
    from .config import BACKEND_DIR

    trials, problems = collect()
    if problems:
        raise RuntimeError(f"Release-Gate: {problems}")
    profiles = targeted_profiles() + random_profiles(n_random)
    for f in (OUT_DIR / "profiles").glob("*.json"):
        f.unlink()
    for p in profiles:
        _dump(OUT_DIR / "profiles" / f"{p['id']}.json", p)
    _dump(OUT_DIR / "trials.json", trials)

    cases, ranking = [], []
    base_ids = {"P1-nsclc-egfr", "P2-mamma-hr-pos", "P3-als"}
    for p in profiles:
        matches = []
        for t in trials:
            m = match_trial(p, t, t["rules"], REF)
            matches.append(m)
            cases.append({"profile": p["id"], "nct_id": t["nct_id"], "ref_date": REF.isoformat(), "downgrade_unreviewed": True,
                          "expected": ser_match(m)})
            if p["id"] in base_ids:
                m2 = match_trial(p, t, t["rules"], REF, downgrade_unreviewed=False)
                cases.append({"profile": p["id"], "nct_id": t["nct_id"], "ref_date": REF.isoformat(), "downgrade_unreviewed": False,
                              "expected": ser_match(m2)})
        ranking.append({"profile": p["id"], "ref_date": REF.isoformat(), "order": [m.nct_id for m in rank(matches)]})
    _dump(OUT_DIR / "match-cases.json", cases, compact=True)
    _dump(OUT_DIR / "ranking-cases.json", ranking)
    crit_cases = record_criterion_cases(BACKEND_DIR)
    _dump(OUT_DIR / "criterion-cases.json", crit_cases, compact=True)
    units = unit_cases(trials, profiles)
    _dump(OUT_DIR / "unit-cases.json", units)
    statuses: dict[str, int] = {}
    for c in cases:
        statuses[c["expected"]["status"]] = statuses.get(c["expected"]["status"], 0) + 1
    return {"profiles": len(profiles), "trials": len(trials), "match_cases": len(cases), "criterion_cases": len(crit_cases),
            "unit_cases": sum(len(v) if isinstance(v, list) else 1 for v in units.values()), "statuses": statuses}
