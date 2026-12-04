"""Prüfbögen für die manuelle Qualitätsprüfung: Quelltext und erzeugte Regeln nebeneinander.

Ein Bogen pro Studie (Markdown) unter data/evaluation/review-sheets/. Die Bedingungen werden kompakt
dargestellt (nur belegte Felder), damit Prüfende jede Regel gegen den Originalwortlaut halten können.
"""

from __future__ import annotations

import json

from ..config import EVAL_DIR, STRUCTURED_DIR
from ..sample import load_sample

SHEETS_DIR = EVAL_DIR / "review-sheets"


def _cond(c: dict) -> str:
    skip = {"kind", "negated", "label"}
    parts = [f"{k}={json.dumps(v, ensure_ascii=False)}" for k, v in c.items() if k not in skip and v not in (None, [], "") and v is not False]
    neg = "NICHT " if c.get("negated") else ""
    return f"{neg}{c['kind']} „{c.get('label', '')}“ " + ", ".join(parts)


def render(trial: dict, data: dict) -> str:
    rs = data["rule_set"]
    out = [
        f"# {trial['nct_id']}: {trial['title']}",
        "",
        f"Schicht: {trial.get('sample_stratum')} · Erkrankungen (Register): {', '.join(trial['conditions'])}",
        f"Registerfelder: Geschlecht {trial['eligibility']['sex']}, Alter {trial['eligibility']['min_age_years']}–{trial['eligibility']['max_age_years']}",
        "",
        "## Quelltext",
        "",
        "```text",
        trial["eligibility"]["criteria_text"],
        "```",
        "",
        f"## Erzeugte Regeln ({len(rs['criteria'])})",
        "",
        f"Kohortenkatalog: {'; '.join(f'{k['id']} = {k['label']}' for k in rs.get('cohorts', [])) or '–'}",
        f"Hinweise des Modells: {rs.get('trial_notes') or '–'}",
        f"Automatische Befunde: {'; '.join(data.get('validation_issues', [])) or '–'}",
        "",
    ]
    for c in rs["criteria"]:
        head = f"### {c['id']} · {c['type']} · {c['category']} · {c['formalizability']}"
        if c["formalizability"] != "full":
            head += f" ({c['not_formalized_reason']}, Rest: {c['remainder_logic']})"
        head += f" · Logik {c['logic']} · Konfidenz {c['confidence']}"
        if c.get("cohorts"):
            labels = {k["id"]: k["label"] for k in rs.get("cohorts", [])}
            head += " · Kohorte " + ", ".join(f"„{labels.get(k, k)}“" for k in c["cohorts"])
        out += [head, "", f"> {c['original_text']}", "", f"- Zusammenfassung: {c['summary_de']}"]
        if c.get("patient_question_de"):
            out.append(f"- Selbstauskunft: {c['patient_question_de']}")
        for cond in c["conditions"]:
            out.append(f"- {_cond(cond)}")
        out.append("")
    return "\n".join(out)


def write_sheets() -> list[str]:
    SHEETS_DIR.mkdir(parents=True, exist_ok=True)
    sample = {t["nct_id"]: t for t in load_sample()}
    written = []
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        data = json.loads(f.read_text())
        if not data.get("ok") or data["nct_id"] not in sample:
            continue
        (SHEETS_DIR / f"{data['nct_id']}.md").write_text(render(sample[data["nct_id"]], data))
        written.append(data["nct_id"])
    return written
