"""Matching-Demo: fiktive Testpatienten gegen die strukturierte Stichprobe.

Gibt eine erklärbare Trefferliste aus und schreibt sie zusätzlich als Markdown nach
``data/evaluation/matching-demo.md``.
"""

from __future__ import annotations

import datetime as dt
import json

from ..config import EVAL_DIR, FIXTURES_DIR, STRUCTURED_DIR
from ..sample import load_sample
from .engine import TV, TrialMatch, match_trial, rank

SYMBOL = {TV.TRUE: "✓", TV.FALSE: "✗", TV.UNKNOWN: "?"}
REF_DATE = dt.date(2026, 12, 4)  # fester Stichtag, damit die Demo reproduzierbar bleibt


def load_profiles(ids: list[str] | None = None) -> list[dict]:
    profiles = [json.loads(p.read_text()) for p in sorted((FIXTURES_DIR / "patients").glob("*.json"))]
    assert all(p.get("fictional") for p in profiles), "Nur fiktive Profile verwenden!"
    return [p for p in profiles if not ids or p["id"] in ids]


def load_rule_sets() -> dict[str, dict]:
    out = {}
    for f in sorted(STRUCTURED_DIR.glob("NCT*.json")):
        data = json.loads(f.read_text())
        if data.get("ok"):
            out[data["nct_id"]] = data["rule_set"]
    return out


def explain(m: TrialMatch, verbose: bool = False) -> list[str]:
    n = len(m.results)
    met = m.count(TV.TRUE)
    unknown = [r for r in m.results if r.met is TV.UNKNOWN]
    missing = [r for r in unknown if r.unknown_cause == "fehlende_angabe"]
    center = [r for r in unknown if r.unknown_cause == "nicht_formalisierbar"]
    failed = [r for r in m.results if r.met is TV.FALSE]
    lines = [f"[{m.status}] {m.nct_id} – {m.title[:95]}"]
    if m.cohort:
        lines.append(f"    Beste passende Kohorte: {m.cohort}")
    summary = f"    Sie erfüllen {met} von {n} Kriterien"
    if missing:
        summary += f"; offen: {', '.join(r.criterion['summary_de'] for r in missing[:4])}"
        if len(missing) > 4:
            summary += f" (+{len(missing) - 4})"
    lines.append(summary)
    if center:
        examples = "; ".join(r.criterion["summary_de"] for r in center[:3])
        lines.append(f"    Klärt das Studienzentrum ({len(center)}): {examples}{' …' if len(center) > 3 else ''}")
    if failed:
        for r in failed[:3]:
            reason = next((c.reason for c in r.conditions if c.value is not TV.UNKNOWN), "")
            lines.append(f"    Nicht erfüllt: {r.criterion['summary_de']} – {reason}")
    if missing:
        fields = sorted({f for r in missing for f in r.missing})
        if fields:
            lines.append(f"    Im Profil ergänzen: {', '.join(fields[:6])}")
    questions = [r.criterion.get("patient_question_de") for r in center if r.criterion.get("patient_question_de")]
    if questions:
        lines.append(f"    Selbstauskunft ({len(questions)} Fragen), z. B.: {questions[0]}")
    if m.nearest_site:
        s = m.nearest_site
        lines.append(f"    Nächstes rekrutierendes Zentrum: {s['facility']} ({s['city']}), ca. {s['km']} km")
    if verbose:
        for r in m.results:
            c = r.criterion
            assumed = " (angenommen)" if any(x.assumed for x in r.conditions) else ""
            detail = "; ".join(x.reason for x in r.conditions) or (c.get("not_formalized_reason") or "")
            lines.append(f"      {SYMBOL[r.met]} {c['id']:<4} {c['summary_de'][:60]:<60} {detail[:110]}{assumed}")
    return lines


def run_demo(patient_ids: list[str] | None = None, verbose: bool = False) -> None:
    rule_sets = load_rule_sets()
    if not rule_sets:
        raise SystemExit("Keine strukturierten Regelpakete gefunden – zuerst `studienfinder structure` ausführen.")
    trials = {t["nct_id"]: t for t in load_sample()}
    out: list[str] = [f"# Matching-Demo (Stichtag {REF_DATE.isoformat()}, {len(rule_sets)} strukturierte Studien)", ""]
    for profile in load_profiles(patient_ids):
        matches = rank([match_trial(profile, trials[nct], rs, REF_DATE) for nct, rs in rule_sets.items() if nct in trials])
        header = f"## {profile['id']}: {profile['description_de']}"
        print("\n" + header)
        out += [header, "", "```"]
        shown = [m for m in matches if m.status != "nicht relevant"]
        hidden = len(matches) - len(shown)
        for m in shown:
            block = explain(m, verbose)
            print("\n".join(block))
            out += block + [""]
        tail = f"({hidden} weitere Studien ausgeblendet: Grunderkrankung passt nicht)"
        print(tail)
        out += [tail, "```", ""]
    EVAL_DIR.mkdir(parents=True, exist_ok=True)
    (EVAL_DIR / ("matching-demo-verbose.md" if verbose else "matching-demo.md")).write_text("\n".join(out))
