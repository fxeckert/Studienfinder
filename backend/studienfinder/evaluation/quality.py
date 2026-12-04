"""Automatische Qualitätsmetriken der LLM-Strukturierung + Kostenhochrechnung.

Ergänzt die manuelle Stichprobenprüfung (data/evaluation/manual-review.json). Gemessen wird:
- Schema-/Plausibilitätsbefunde (``validate_rule_set``)
- Formalisierungsgrad (full/partial/none) und Kategorien
- Wortgetreue: Steht ``original_text`` wirklich so in der Quelle? (fängt Halluzinationen)
- Abdeckung: Wurde jeder Spiegelstrich der Quelle in ein Kriterium übernommen?
- Code-Plausibilität (ICD-10-Format, ATC-Format, LOINC-Prüfziffer, LOINC passt zum Analyt)
- Tokens, Dauer, Kosten → lineare Hochrechnung auf den Gesamtbestand
"""

from __future__ import annotations

import collections
import difflib
import json
import re
import statistics

from .. import store
from ..config import EVAL_DIR, STRUCTURED_DIR
from ..sample import load_sample
from ..structuring.structurer import cost_usd
from ..terminology import LOINC_TO_ANALYTE

BULLET_RE = re.compile(r"^\s*(?:[*\-•]|\d{1,2}[.)]|[a-z][.)]|\([a-z0-9]{1,3}\))\s+(.*)$", re.IGNORECASE)
HEADING_RE = re.compile(r"(inclusion|exclusion|key inclusion|key exclusion)\s+criteria", re.IGNORECASE)
AGE_ONLY_RE = re.compile(r"^(age|aged|participants? (must be|aged)|patients? aged|male or female|adults?)\b.{0,60}(years?|age)", re.IGNORECASE)


def _norm(s: str) -> str:
    s = s.replace("\\", "")
    s = re.sub(r"[^\w%<>=≥≤.]+", " ", s.lower())
    return re.sub(r"\s+", " ", s).strip()


def source_bullets(text: str) -> list[str]:
    bullets = []
    for line in text.splitlines():
        m = BULLET_RE.match(line)
        if not m:
            continue
        body = m.group(1).strip()
        if len(body) < 8 or HEADING_RE.search(body) and len(body) < 40:
            continue
        bullets.append(body)
    if not bullets:  # Fließtext ohne Spiegelstriche
        bullets = [l.strip() for l in text.splitlines() if l.strip() and not HEADING_RE.search(l)]
    return bullets


def fidelity(original: str, source_norm: str) -> float:
    o = _norm(original)
    if not o:
        return 0.0
    if o in source_norm:
        return 1.0
    sm = difflib.SequenceMatcher(None, source_norm, o, autojunk=False)
    blocks = sm.get_matching_blocks()
    return sum(b.size for b in blocks) / len(o)


def covered(bullet: str, originals: list[str]) -> bool:
    b = _norm(bullet)
    for o in originals:
        on = _norm(o)
        if not on:
            continue
        if b in on or on in b:
            return True
        if difflib.SequenceMatcher(None, b, on, autojunk=False).ratio() >= 0.8:
            return True
    return False


ISSUE_KEYWORDS = ["schema", "LOINC", "ICD-10-GM", "ATC", "ORPHA", "ICD-O-3", "partial ohne", "Grund für",
                  "between", "doppelte", "formalizability"]


def _issue_type(issue: str) -> str:
    return next((k for k in ISSUE_KEYWORDS if k in issue), "sonstige")


def run_evaluation() -> dict:
    sample = {t["nct_id"]: t for t in load_sample()}
    per_trial = []
    agg = collections.Counter()
    form = collections.Counter()
    form_by_cat = collections.defaultdict(collections.Counter)
    kinds = collections.Counter()
    confidence = collections.Counter()
    reasons = collections.Counter()
    code_systems = collections.Counter()
    issue_types = collections.Counter()
    low_fidelity: list[tuple[str, str, float]] = []
    uncovered_all: list[tuple[str, str]] = []
    loinc_mismatch: list[tuple[str, str, str]] = []
    errors = []

    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        data = json.loads(f.read_text())
        nct = data["nct_id"]
        trial = sample.get(nct)
        if not data.get("ok") or trial is None:
            errors.append((nct, data.get("error")))
            continue
        crits = [c for c in data["rule_set"]["criteria"] if not c["id"].startswith("S")]
        src = trial["eligibility"]["criteria_text"]
        src_norm = _norm(src)
        fids = [fidelity(c["original_text"], src_norm) for c in crits]
        for c, fi in zip(crits, fids):
            if fi < 0.9:
                low_fidelity.append((nct, c["id"], round(fi, 2)))
        bullets = source_bullets(src)
        originals = [c["original_text"] for c in crits]
        unc = [b for b in bullets if not covered(b, originals)]
        unc_real = [b for b in unc if not AGE_ONLY_RE.match(b)]  # reine Altersangaben deckt S1 ab
        uncovered_all += [(nct, b) for b in unc_real]

        for c in crits:
            form[c["formalizability"]] += 1
            form_by_cat[c["category"]][c["formalizability"]] += 1
            confidence[c["confidence"]] += 1
            if c.get("not_formalized_reason"):
                reasons[c["not_formalized_reason"]] += 1
            for cond in c["conditions"]:
                kinds[cond["kind"]] += 1
                for code in cond.get("codes", []):
                    code_systems[code["system"]] += 1
                if cond["kind"] == "observation":
                    if cond.get("loinc"):
                        code_systems["LOINC"] += 1
                        mapped = LOINC_TO_ANALYTE.get(cond["loinc"])
                        if mapped and mapped != cond["analyte"]:
                            loinc_mismatch.append((nct, cond["loinc"], f"{cond['analyte']}≠{mapped}"))
                if cond["kind"] == "therapy":
                    code_systems["ATC"] += len(cond.get("atc_codes", []))
                if cond["kind"] == "condition" and not cond.get("codes"):
                    agg["conditions_without_codes"] += 1
                if cond["kind"] == "condition":
                    agg["conditions_total"] += 1
        for issue in data.get("validation_issues", []):
            issue_types[_issue_type(issue)] += 1
        meta = data["meta"]
        per_trial.append({
            "nct_id": nct,
            "stratum": trial.get("sample_stratum"),
            "criteria_chars": len(src),
            "n_criteria": len(crits),
            "n_full": sum(c["formalizability"] == "full" for c in crits),
            "n_partial": sum(c["formalizability"] == "partial" for c in crits),
            "n_none": sum(c["formalizability"] == "none" for c in crits),
            "n_cohort_specific": sum(1 for c in crits if c.get("cohort")),
            "fidelity_min": round(min(fids), 2) if fids else None,
            "bullets": len(bullets),
            "uncovered": len(unc_real),
            "validation_issues": len(data.get("validation_issues", [])),
            "input_tokens": meta["usage"]["input_tokens"] + meta["usage"]["cache_read_input_tokens"] + meta["usage"]["cache_creation_input_tokens"],
            "output_tokens": meta["usage"]["output_tokens"],
            "duration_s": meta["duration_s"],
            "cost_usd": meta["cost_usd"],
            "fallback_ran": meta.get("fallback_ran"),
        })

    n_crit = sum(form.values())
    total_bullets = sum(t["bullets"] for t in per_trial)
    total_uncovered = sum(t["uncovered"] for t in per_trial)
    report = {
        "n_trials_ok": len(per_trial),
        "errors": errors,
        "n_criteria": n_crit,
        "formalizability": dict(form),
        "formalizability_pct": {k: round(100 * v / n_crit, 1) for k, v in form.items()} if n_crit else {},
        "formalizability_by_category": {k: dict(v) for k, v in sorted(form_by_cat.items())},
        "not_formalized_reasons": dict(reasons.most_common()),
        "confidence": dict(confidence),
        "condition_kinds": dict(kinds.most_common()),
        "code_systems": dict(code_systems.most_common()),
        "conditions_without_codes": f"{agg['conditions_without_codes']}/{agg['conditions_total']}",
        "loinc_analyte_mismatch": loinc_mismatch,
        "validation_issue_types": dict(issue_types.most_common()),
        "fidelity_below_0_9": low_fidelity,
        "coverage": {"bullets": total_bullets, "uncovered": total_uncovered,
                     "pct": round(100 * (1 - total_uncovered / total_bullets), 1) if total_bullets else None},
        "uncovered_bullets": uncovered_all,
        "per_trial": per_trial,
        "cost": cost_projection(per_trial),
    }
    EVAL_DIR.mkdir(parents=True, exist_ok=True)
    (EVAL_DIR / "auto-metrics.json").write_text(json.dumps(report, ensure_ascii=False, indent=2))
    _print(report)
    return report


def cost_projection(per_trial: list[dict]) -> dict:
    """Lineare Regression Kosten ~ Kriterienlänge, angewandt auf die Längenverteilung des Bestands."""
    if len(per_trial) < 3:
        return {}
    xs = [t["criteria_chars"] for t in per_trial]
    ys = [t["cost_usd"] for t in per_trial]
    outs = [t["output_tokens"] for t in per_trial]
    mx, my = statistics.fmean(xs), statistics.fmean(ys)
    sxx = sum((x - mx) ** 2 for x in xs)
    b = sum((x - mx) * (y - my) for x, y in zip(xs, ys)) / sxx if sxx else 0.0
    a = my - b * mx
    con = store.connect()
    pop_all = store.load_trials(con)
    lengths_all = [len(t["eligibility"]["criteria_text"]) for t in pop_all]
    lengths_vis = [len(t["eligibility"]["criteria_text"]) for t in pop_all if t["visible"]]
    proj_all = sum(max(a + b * x, min(ys)) for x in lengths_all)
    proj_vis = sum(max(a + b * x, min(ys)) for x in lengths_vis)
    return {
        "model": "claude-opus-5-5",
        "sample_mean_cost_usd": round(my, 4),
        "sample_mean_output_tokens": round(statistics.fmean(outs)),
        "sample_mean_criteria_chars": round(mx),
        "population_mean_criteria_chars": round(statistics.fmean(lengths_all)),
        "regression": {"intercept_usd": round(a, 5), "usd_per_1000_chars": round(b * 1000, 5)},
        "projection_all_trials_usd": round(proj_all, 2),
        "projection_visible_trials_usd": round(proj_vis, 2),
        "projection_all_trials_batch_usd": round(proj_all / 2, 2),
        "n_all": len(lengths_all),
        "n_visible": len(lengths_vis),
    }


def _print(r: dict) -> None:
    print(f"Strukturierte Studien: {r['n_trials_ok']}  (Fehler: {len(r['errors'])})")
    print(f"Kriterien gesamt: {r['n_criteria']}")
    print(f"  Formalisierbarkeit: {r['formalizability']}  →  {r['formalizability_pct']} %")
    print(f"  Gründe (partial/none): {r['not_formalized_reasons']}")
    print(f"  Konfidenz: {r['confidence']}")
    print(f"  Bedingungsarten: {r['condition_kinds']}")
    print(f"  Codesysteme: {r['code_systems']}; Diagnosen ohne Code: {r['conditions_without_codes']}")
    print(f"  Plausibilitätsbefunde: {r['validation_issue_types']}")
    print(f"  LOINC passt nicht zum Analyt: {r['loinc_analyte_mismatch']}")
    print(f"  Wortgetreue < 0,9: {len(r['fidelity_below_0_9'])} Kriterien {r['fidelity_below_0_9'][:8]}")
    cov = r["coverage"]
    print(f"  Abdeckung Spiegelstriche: {cov['pct']} % ({cov['uncovered']} von {cov['bullets']} nicht zugeordnet)")
    c = r["cost"]
    if c:
        print(
            f"Kosten Stichprobe: Ø ${c['sample_mean_cost_usd']}/Studie, Ø {c['sample_mean_output_tokens']} Output-Tokens, "
            f"Ø {c['sample_mean_criteria_chars']} Zeichen (Bestand Ø {c['population_mean_criteria_chars']})"
        )
        print(
            f"Hochrechnung {c['n_all']} Studien: ${c['projection_all_trials_usd']} "
            f"(Batch −50 %: ${c['projection_all_trials_batch_usd']}); nur sichtbare {c['n_visible']}: ${c['projection_visible_trials_usd']}"
        )


def summarize_manual_review() -> dict:
    """Fasst die manuellen Prüfurteile (data/evaluation/manual-review/*.json) zusammen."""
    review_dir = EVAL_DIR / "manual-review"
    files = sorted(review_dir.glob("*.json")) if review_dir.exists() else []
    if not files:
        return {}
    sample = {t["nct_id"]: t for t in load_sample()}
    structured = {}
    for f in STRUCTURED_DIR.glob("NCT*.json"):
        d = json.loads(f.read_text())
        if d.get("ok"):
            structured[d["nct_id"]] = {c["id"]: c for c in d["rule_set"]["criteria"]}
    verdicts = collections.Counter()
    by_form = collections.defaultdict(collections.Counter)
    by_stratum = collections.defaultdict(collections.Counter)
    by_category = collections.defaultdict(collections.Counter)
    by_conf = collections.defaultdict(collections.Counter)
    error_types = collections.Counter()
    major_examples, missed = [], []
    for f in files:
        for t in json.loads(f.read_text())["trials"]:
            nct = t["nct_id"]
            crits = structured.get(nct, {})
            missed += [(nct, b) for b in t.get("missed_bullets", [])]
            for r in t["criteria"]:
                c = crits.get(r["id"])
                if c is None or r["id"].startswith("S"):
                    continue
                v = r["verdict"]
                verdicts[v] += 1
                by_form[c["formalizability"]][v] += 1
                by_category[c["category"]][v] += 1
                by_conf[c["confidence"]][v] += 1
                by_stratum[sample.get(nct, {}).get("sample_stratum", "?")][v] += 1
                if v != "correct":
                    error_types.update(r.get("error_types", []))
                if v == "major":
                    major_examples.append({"nct_id": nct, "id": r["id"], "error_types": r.get("error_types", []), "note": r.get("note", "")})
    n = sum(verdicts.values())
    out = {
        "n_reviewed_criteria": n,
        "verdicts": dict(verdicts),
        "verdicts_pct": {k: round(100 * v / n, 1) for k, v in verdicts.items()} if n else {},
        "by_formalizability": {k: dict(v) for k, v in by_form.items()},
        "by_confidence": {k: dict(v) for k, v in by_conf.items()},
        "by_stratum": {k: dict(v) for k, v in sorted(by_stratum.items())},
        "by_category": {k: dict(v) for k, v in sorted(by_category.items())},
        "error_types": dict(error_types.most_common()),
        "missed_bullets": missed,
        "major": major_examples,
    }
    (EVAL_DIR / "manual-review-summary.json").write_text(json.dumps(out, ensure_ascii=False, indent=2))
    print(f"Manuelle Prüfung: {n} Kriterien → {out['verdicts_pct']} %; Fehlertypen {out['error_types']}; vergessene Spiegelstriche {len(missed)}")
    return out
