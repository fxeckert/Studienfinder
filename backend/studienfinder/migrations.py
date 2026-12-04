"""Migration von Regelpaketen zwischen Formatversionen (deterministisch, ohne LLM).

v0.1.0 → v0.2.0:
- ``cohort`` (freier String) → Kohortenkatalog ``cohorts`` + ``criterion.cohorts`` (IDs). Pseudo-Kohorten aus
  v0.1 („All cohorts except …“) bleiben als eigene Kohorten erhalten; die Engine fängt sie weiter über die
  Regel „Kohorte muss die Erkrankung festlegen“ ab. Erst Prompt v2 erzeugt echte Kataloge.
- ICD-O-3-Morphologie → eigene Histologie-Kategorien (``histology_include``); SNOMED CT/MeSH entfallen.
- „anderes Malignom“: bisher Engine-Heuristik, jetzt explizit ``other_malignancy`` (dieselbe Regel).
- Therapie: ``substances_scope = unspecified`` (entspricht dem v0.1-Verhalten).
- Biomarker: neues Feld ``value_high`` (Bereiche wie „PD-L1 1–49 %“).
- ``review_status = unreviewed``.
"""

from __future__ import annotations

import copy

from .rules_schema import SCHEMA_VERSION
from .terminology import ICDO3_TO_HISTOLOGY


def _is_broad_neoplasm_range(code: str) -> bool:
    c = code.strip().upper().replace(" ", "")
    if "-" not in c:
        return False
    lo, hi = c.split("-", 1)
    return lo[:1] == "C" and lo[:3] != hi[:3]


def migrate_condition_v01(cond: dict, category: str) -> tuple[dict, list[str]]:
    notes: list[str] = []
    c = copy.deepcopy(cond)
    if c["kind"] == "condition":
        keep, hist = [], []
        for code in c.get("codes", []):
            system = code.get("system")
            if system in ("ICD-10-GM", "ORPHA", "OTHER"):
                keep.append(code)
            elif system == "ICD-O-3-M":
                h = ICDO3_TO_HISTOLOGY.get(code["code"])
                if h:
                    hist.append(h)
                else:
                    notes.append(f"ICD-O-3 {code['code']} ohne Zuordnung entfernt")
            else:
                notes.append(f"{system} {code.get('code')} entfernt (nicht auslieferbar)")
        c["codes"] = keep
        c["other_malignancy"] = category != "primary_diagnosis" and any(
            x.get("system") == "ICD-10-GM" and _is_broad_neoplasm_range(x["code"]) for x in keep)
        c["histology_include"] = sorted(set(hist), key=hist.index)
        c["histology_exclude"] = []
    elif c["kind"] == "therapy":
        c["substances_scope"] = "unspecified"
    elif c["kind"] == "biomarker":
        c["value_high"] = None  # v0.1 kannte keine Obergrenze bei Biomarkern
        if c.get("comparator") == "between":
            notes.append(f"Biomarker {c.get('marker')}: Bereich ohne Obergrenze (v0.1) – Regel bleibt als Befund markiert")
    return c, notes


def migrate_rule_set_v01(rule_set: dict) -> tuple[dict, list[str]]:
    """Gibt (Regelpaket v0.2, Hinweise) zurück."""
    if rule_set.get("schema_version") == SCHEMA_VERSION:
        return rule_set, []
    if rule_set.get("schema_version") != "0.1.0":
        raise ValueError(f"unbekannte Ausgangsversion {rule_set.get('schema_version')}")
    notes: list[str] = []
    labels: list[str] = []
    for c in rule_set["criteria"]:
        if c.get("cohort") and c["cohort"] not in labels:
            labels.append(c["cohort"])
    cohorts = [{"id": f"C{i + 1}", "label": lab, "description_de": ""} for i, lab in enumerate(labels)]
    by_label = {k["label"]: k["id"] for k in cohorts}
    criteria = []
    for c in rule_set["criteria"]:
        new = {k: v for k, v in c.items() if k != "cohort"}
        new["cohorts"] = [by_label[c["cohort"]]] if c.get("cohort") else []
        conds = []
        for cond in c.get("conditions", []):
            mc, n = migrate_condition_v01(cond, c["category"])
            conds.append(mc)
            notes += [f"{c['id']}: {x}" for x in n]
        new["conditions"] = conds
        new["review_status"] = "unreviewed"
        # Reihenfolge der Felder wie im Schema
        criteria.append({
            "id": new["id"], "type": new["type"], "cohorts": new["cohorts"], "original_text": new["original_text"],
            "summary_de": new["summary_de"], "category": new["category"], "formalizability": new["formalizability"],
            "logic": new["logic"], "conditions": new["conditions"], "remainder_logic": new.get("remainder_logic"),
            "not_formalized_reason": new.get("not_formalized_reason"),
            "patient_question_de": new.get("patient_question_de"), "confidence": new["confidence"],
            "review_status": new["review_status"],
        })
    gen = dict(rule_set["generator"])
    gen.setdefault("prompt_version", "v1")
    gen["migrated_from"] = "0.1.0"
    out = {
        "schema_version": SCHEMA_VERSION, "nct_id": rule_set["nct_id"], "criteria_hash": rule_set["criteria_hash"],
        "generator": gen, "cohorts": cohorts, "criteria": criteria, "trial_notes": rule_set.get("trial_notes", ""),
    }
    return out, notes


def migrate_profile_v01(profile: dict) -> dict:
    """Testprofile: ICD-O-3 → ``histology``, SNOMED CT entfernen."""
    p = copy.deepcopy(profile)
    for pc in p.get("conditions", []):
        hist = None
        keep = []
        for code in pc.get("codes", []):
            if code.get("system") == "ICD-O-3-M":
                hist = hist or ICDO3_TO_HISTOLOGY.get(code["code"])
            elif code.get("system") in ("ICD-10-GM", "ORPHA", "OTHER"):
                keep.append(code)
        pc["codes"] = keep
        if hist and not pc.get("histology"):
            pc["histology"] = hist
    return p
