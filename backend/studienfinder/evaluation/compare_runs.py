"""Vergleich eines Probelaufs (z. B. Prompt v2) mit dem geprüften Stand der Stufe 1.

Ohne API-Kosten: liest ``data/structured`` (Stufe 1, nach v0.2 migriert), die manuellen Prüfurteile
(``data/evaluation/manual-review/*.json``), die Gegenprüfung der schweren Befunde
(``data/evaluation/major-verification.json``) und den Probelauf (z. B. ``data/structured-v2``).

Ausgabe: Kennzahlen auf der Konsole und ``data/evaluation/<run>-comparison.md`` mit allen Kriterien, die in
Stufe 1 als minor/major/disputed bewertet wurden – alt und neu nebeneinander, als Grundlage für die erneute
Prüfung. Zusätzlich: Statusänderungen der Matching-Demo für die drei fiktiven Profile.
"""

from __future__ import annotations

import collections
import datetime as dt
import difflib
import json
import re
from pathlib import Path

from ..config import EVAL_DIR, FIXTURES_DIR, STRUCTURED_DIR
from ..matching.engine import STATUS_DE, match_trial
from ..sample import load_sample

PSEUDO_COHORT = re.compile(r"\b(except|all cohorts|all parts|außer|alle kohorten)\b", re.I)
REF = dt.date(2026, 12, 4)


def _norm(s: str) -> str:
    return re.sub(r"\s+", " ", s or "").strip().lower()


def _load_run(d: Path) -> dict[str, dict]:
    out = {}
    for f in sorted(d.glob("NCT*.json")):
        data = json.loads(f.read_text())
        if data.get("ok") and data.get("rule_set"):
            out[data["nct_id"]] = data
    return out


def _verdicts() -> dict[tuple[str, str], dict]:
    v: dict[tuple[str, str], dict] = {}
    for f in sorted((EVAL_DIR / "manual-review").glob("*.json")):
        for t in json.loads(f.read_text())["trials"]:
            for c in t["criteria"]:
                v[(t["nct_id"], c["id"])] = {"verdict": c["verdict"], "error_types": c.get("error_types", []), "note": c.get("note", "")}
    mv = EVAL_DIR / "major-verification.json"
    if mv.exists():
        for f in json.loads(mv.read_text())["findings"]:
            key = (f["nct_id"], f["id"])
            if key in v:
                v[key]["final"] = f["final"]
    return v


def _match_criterion(old: dict, new_criteria: list[dict]) -> dict | None:
    target = _norm(old["original_text"])
    best, score = None, 0.0
    for c in new_criteria:
        r = difflib.SequenceMatcher(None, target, _norm(c["original_text"])).ratio()
        if r > score:
            best, score = c, r
    return best if score >= 0.85 else None


def _cond_short(c: dict) -> str:
    k = c["kind"]
    neg = "NICHT " if c.get("negated") else ""
    if k == "condition":
        codes = ",".join(x["code"] for x in c.get("codes", []))
        extra = []
        if c.get("histology_include"):
            extra.append("hist+" + "/".join(c["histology_include"]))
        if c.get("histology_exclude"):
            extra.append("hist−" + "/".join(c["histology_exclude"]))
        if c.get("other_malignancy"):
            extra.append("anderes Malignom")
        if c.get("time_window"):
            tw = c["time_window"]
            extra.append(f"{tw['relation']} {tw.get('amount')} {tw.get('unit')}")
        return f"{neg}condition[{codes or '–'}] {' '.join(extra)} „{c.get('label', '')}“"
    if k == "therapy":
        subs = ",".join(c.get("substances", []))
        return (f"{neg}therapy[{c['therapy_class']}; {subs or '–'}; scope={c.get('substances_scope')}; {c.get('timing')}"
                f"{'; ' + c['time_window']['relation'] if c.get('time_window') else ''}] „{c.get('label', '')}“")
    if k == "biomarker":
        return f"{neg}biomarker[{c['marker']} {c['result']} {c.get('variant') or ''}] „{c.get('label', '')}“"
    return f"{neg}{k} „{c.get('label', '')}“"


def _crit_block(c: dict | None, cohorts: dict[str, str]) -> list[str]:
    if c is None:
        return ["  (kein passendes Kriterium im Lauf)"]
    coh = ", ".join(cohorts.get(k, k) for k in c.get("cohorts", [])) or "alle"
    head = f"  {c['id']} · {c['category']} · {c['formalizability']}"
    if c["formalizability"] != "full":
        head += f" (Rest {c.get('remainder_logic')})"
    lines = [head + f" · Logik {c['logic']} · Kohorte: {coh}", f"  „{c['summary_de']}“"]
    lines += [f"  - {_cond_short(x)}" for x in c["conditions"]]
    return lines


def _stats(run: dict[str, dict]) -> dict:
    form = collections.Counter()
    form_risky = collections.Counter()
    hist = fine = scope = pseudo = cohorts = 0
    for data in run.values():
        rs = data["rule_set"]
        cohorts += len(rs.get("cohorts", []))
        pseudo += sum(1 for k in rs.get("cohorts", []) if PSEUDO_COHORT.search(k["label"]))
        for c in rs["criteria"]:
            if c["id"].startswith("S"):
                continue
            form[c["formalizability"]] += 1
            if c["category"] in ("primary_diagnosis", "prior_therapy"):
                form_risky[c["formalizability"]] += 1
            for x in c["conditions"]:
                hist += bool(x.get("histology_include") or x.get("histology_exclude"))
                fine += x.get("kind") == "therapy" and x.get("therapy_class") in {
                    "pd1_pdl1_inhibitor", "ctla4_inhibitor", "egfr_tki", "alk_tki", "her2_tki", "her2_targeted",
                    "anti_her2_antibody", "cdk46_inhibitor", "parp_inhibitor", "aromatase_inhibitor", "antiestrogen"}
                scope += x.get("substances_scope") in ("exhaustive", "examples")
    n = sum(form.values()) or 1
    nr = sum(form_risky.values()) or 1
    cost = sum(d.get("meta", {}).get("cost_usd", 0) or 0 for d in run.values())
    return {"trials": len(run), "criteria": sum(form.values()),
            "formalizability_pct": {k: round(100 * v / n, 1) for k, v in sorted(form.items())},
            "full_pct_diagnosis_therapy": round(100 * form_risky["full"] / nr, 1),
            "histology_conditions": hist, "fine_therapy_conditions": fine, "substances_scope_set": scope,
            "cohorts": cohorts, "pseudo_cohorts": pseudo, "cost_usd": round(cost, 2),
            "validation_issues": sum(len(d.get("validation_issues", [])) for d in run.values())}


def compare(run_dir: Path) -> dict:
    run_dir = run_dir if run_dir.is_absolute() else Path.cwd() / run_dir
    old, new = _load_run(STRUCTURED_DIR), _load_run(run_dir)
    verdicts = _verdicts()
    so, sn = _stats(old), _stats(new)
    print("Kennzahl                        Stufe 1 (v1→v0.2)   Probelauf")
    for k in so:
        print(f"  {k:30} {json.dumps(so[k], ensure_ascii=False):>20}   {json.dumps(sn[k], ensure_ascii=False)}")

    md = [f"# Vergleich Probelauf `{run_dir.name}` mit Stufe 1", "", f"Erzeugt {dt.date.today().isoformat()}.", "",
          "| Kennzahl | Stufe 1 | Probelauf |", "|---|---|---|"]
    md += [f"| {k} | {so[k]} | {sn[k]} |" for k in so]
    md += ["", "## Kriterien mit Befund in Stufe 1 (alt → neu)", ""]
    indicator = collections.Counter()
    for (nct, cid), v in sorted(verdicts.items()):
        if v["verdict"] == "correct" or nct not in old or nct not in new:
            continue
        o = next((c for c in old[nct]["rule_set"]["criteria"] if c["id"] == cid), None)
        if o is None:
            continue
        n_ = _match_criterion(o, new[nct]["rule_set"]["criteria"])
        oc = {k["id"]: k["label"] for k in old[nct]["rule_set"].get("cohorts", [])}
        nc = {k["id"]: k["label"] for k in new[nct]["rule_set"].get("cohorts", [])}
        final = v.get("final")
        tag = f"{v['verdict']}{' / Gegenprüfung: ' + final if final else ''}"
        md += [f"### {nct} {cid} – {tag} ({', '.join(v['error_types']) or '–'})", "", f"> {o['original_text'][:400]}", "",
               f"Prüfnotiz: {v['note'][:600]}", "", "Alt:", *_crit_block(o, oc), "", "Neu:", *_crit_block(n_, nc), ""]
        if "overclaimed_full" in v["error_types"]:
            indicator["overclaimed_full: neu nicht mehr full" if n_ and n_["formalizability"] != "full" else "overclaimed_full: weiter full"] += 1
        if final == "major":
            indicator["major (bestätigt) mit Änderung" if n_ and _crit_block(n_, nc) != _crit_block(o, oc) else "major (bestätigt) unverändert"] += 1

    md += ["## Matching-Demo: Statusänderungen", ""]
    trials = {t["nct_id"]: t for t in load_sample()}
    changes = 0
    for pf in sorted((FIXTURES_DIR / "patients").glob("*.json")):
        p = json.loads(pf.read_text())
        for nct in sorted(set(old) & set(new)):
            a = match_trial(p, trials[nct], old[nct]["rule_set"], REF)
            b = match_trial(p, trials[nct], new[nct]["rule_set"], REF)
            if a.status != b.status:
                changes += 1
                md.append(f"- {p['id']} × {nct}: {STATUS_DE[a.status]} → {STATUS_DE[b.status]}")
    if not changes:
        md.append("- keine")
    out = EVAL_DIR / f"{run_dir.name}-comparison.md"
    out.write_text("\n".join(md) + "\n")
    print(f"Indikatoren: {dict(indicator)}; Statusänderungen Demo: {changes}")
    print(f"Bericht: {out}")
    return {"old": so, "new": sn, "indicators": dict(indicator), "status_changes": changes}
