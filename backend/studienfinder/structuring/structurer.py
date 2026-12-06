"""Strukturierung der Kriterien per Claude API (Structured Outputs).

- Modell: ``claude-opus-5-5`` mit adaptivem Denken (bei diesem Modell immer aktiv) und
  explizitem ``effort`` (Standard hier: ``high``; das Modell-Default wäre ``medium``).
- Structured Output über ``output_config.format`` garantiert schema-konformes JSON.
- Server-seitiger Fallback (``fallbacks: "default"``) springt ein, falls ein Sicherheits-
  klassifikator eine Anfrage fälschlich ablehnt (medizinische Texte können das auslösen).
- Der System-Prompt wird gecacht (identisch für alle Studien).
- Der API-Key kommt aus ``ANTHROPIC_API_KEY`` (Umgebung oder ``backend/.env``), nie aus dem Code.
"""

from __future__ import annotations

import concurrent.futures as cf
import datetime as dt
import json
import sys
import time
from pathlib import Path

import anthropic
from dotenv import load_dotenv

from ..config import BACKEND_DIR, STRUCTURED_DIR
from ..rules_schema import (
    SCHEMA_VERSION,
    from_transport,
    llm_transport_schema,
    validate_rule_set,
    write_schema_file,
)
from ..sample import load_sample
from .prompt import PROMPT_VERSION, SYSTEM_PROMPT, build_user_message

MODEL = "claude-opus-5-5"
FALLBACK_BETA = "server-side-fallback-2026-07-01"
MAX_TOKENS = 64000

# Preise Claude Opus 5.5 (USD pro 1 Mio. Tokens, Stand Skill-Cache 2026-11-03)
PRICE_INPUT = 4.00
PRICE_OUTPUT = 20.00
PRICE_CACHE_WRITE = 4.00 * 1.25
PRICE_CACHE_READ = 0.20


def _client() -> anthropic.Anthropic:
    """Zugangsdaten in der Reihenfolge des SDK: ANTHROPIC_API_KEY (Umgebung oder backend/.env),
    ANTHROPIC_AUTH_TOKEN oder ein per `ant auth login` angelegtes Profil."""
    load_dotenv(BACKEND_DIR / ".env", override=False)
    try:
        return anthropic.Anthropic(max_retries=4)
    except Exception as e:  # noqa: BLE001 – SDK findet keinerlei Zugangsdaten (Fehlertyp je nach Version)
        print(
            f"Keine Zugangsdaten für die Claude API gefunden ({e}).\n"
            "Entweder einmalig `ant auth login` ausführen (Browser-Anmeldung an der Claude Console)\n"
            "oder backend/.env anlegen (Vorlage: backend/.env.example) mit ANTHROPIC_API_KEY=sk-ant-...",
            file=sys.stderr,
        )
        sys.exit(2)


def cost_usd(usage: dict) -> float:
    return (
        usage.get("input_tokens", 0) * PRICE_INPUT
        + usage.get("output_tokens", 0) * PRICE_OUTPUT
        + usage.get("cache_creation_input_tokens", 0) * PRICE_CACHE_WRITE
        + usage.get("cache_read_input_tokens", 0) * PRICE_CACHE_READ
    ) / 1_000_000


def _age_text(raw: str | None, years: float | None) -> str:
    """Altersangabe wie im Register („18 Years“); fehlt die Rohangabe (vor dem Feld ``minimum_age`` normalisierte
    Daten), dieselbe Schreibweise aus dem Jahreswert."""
    if raw and raw.strip():
        return raw.strip()
    return f"{years:g} Years"


def registry_field_text(elig: dict, kind: str) -> str:
    """Originaltext eines Kriteriums aus den strukturierten Registerfeldern: Feldname und Wert in der Schreibweise
    von ClinicalTrials.gov („Minimum Age: 18 Years; Maximum Age: 80 Years“, „Sex: Female“). Kein erfundener
    Platzhalter: Diese Kriterien stehen nicht im Kriterientext, sondern in eigenen Registerfeldern."""
    if kind == "age":
        parts = []
        if elig.get("min_age_years") is not None:
            parts.append(f"Minimum Age: {_age_text(elig.get('minimum_age'), elig['min_age_years'])}")
        if elig.get("max_age_years") is not None:
            parts.append(f"Maximum Age: {_age_text(elig.get('maximum_age'), elig['max_age_years'])}")
        return "; ".join(parts)
    if kind == "sex":
        return f"Sex: {str(elig['sex']).capitalize()}"
    raise ValueError(kind)


def registry_criteria(trial: dict, llm_criteria: list[dict]) -> list[dict]:
    """Deterministische Kriterien aus den strukturierten Registerfeldern (Alter, Geschlecht).

    Nur ergänzt, wenn das LLM keine eigene Bedingung dieser Art aus dem Text erzeugt hat. ``original_text`` nennt
    Feld und Wert aus dem Register (``registry_field_text``); erkennbar sind diese Kriterien an der ID S1/S2 und
    der Kategorie ``demographics``. Ältere Regelpakete (auch der Start-Snapshot vom 04.12.2026) tragen dort noch
    die Platzhalter „Registry: age limits“ bzw. „Registry: sex = …“. Anzeigen erkennen diese Kriterien deshalb über
    ID und Kategorie, nicht über den Text, und zeigen sie nicht als Originaltext des Kriterientexts.
    """
    elig = trial["eligibility"]
    kinds = {cond["kind"] for c in llm_criteria for cond in c.get("conditions", []) if not c.get("cohorts")}
    out: list[dict] = []
    lo, hi = elig.get("min_age_years"), elig.get("max_age_years")
    if "age" not in kinds and (lo is not None or hi is not None):
        if lo is not None and hi is not None:
            cond = {"kind": "age", "negated": False, "comparator": "between", "value": lo, "value_high": hi, "unit": "years"}
            summary = f"Alter {lo:g}–{hi:g} Jahre"
        elif lo is not None:
            cond = {"kind": "age", "negated": False, "comparator": "ge", "value": lo, "value_high": None, "unit": "years"}
            summary = f"Mindestalter {lo:g} Jahre"
        else:
            cond = {"kind": "age", "negated": False, "comparator": "le", "value": hi, "value_high": None, "unit": "years"}
            summary = f"Höchstalter {hi:g} Jahre"
        out.append(_registry_criterion("S1", registry_field_text(elig, "age"), summary, cond))
    if "sex" not in kinds and elig.get("sex") in ("FEMALE", "MALE"):
        value = elig["sex"].lower()
        cond = {"kind": "sex", "negated": False, "values": [value]}
        out.append(_registry_criterion("S2", registry_field_text(elig, "sex"), "Nur Frauen" if value == "female" else "Nur Männer",
                                       cond))
    return out


def _registry_criterion(cid: str, text: str, summary: str, cond: dict) -> dict:
    return {
        "id": cid, "type": "inclusion", "cohorts": [], "original_text": text, "summary_de": summary,
        "category": "demographics", "formalizability": "full", "logic": "all", "conditions": [cond],
        "remainder_logic": None, "not_formalized_reason": None, "patient_question_de": None, "confidence": "high",
        "review_status": "unreviewed",
    }


def structure_trial(client: anthropic.Anthropic, trial: dict, effort: str) -> dict:
    t0 = time.monotonic()
    with client.beta.messages.stream(
        model=MODEL,
        max_tokens=MAX_TOKENS,
        betas=[FALLBACK_BETA],
        fallbacks="default",
        system=[{"type": "text", "text": SYSTEM_PROMPT, "cache_control": {"type": "ephemeral"}}],
        messages=[{"role": "user", "content": build_user_message(trial)}],
        output_config={"effort": effort, "format": {"type": "json_schema", "schema": llm_transport_schema()}},
    ) as stream:
        message = stream.get_final_message()
        request_id = getattr(stream, "request_id", None) or getattr(message, "_request_id", None)
    duration = time.monotonic() - t0

    usage = {
        k: getattr(message.usage, k, 0) or 0
        for k in ("input_tokens", "output_tokens", "cache_creation_input_tokens", "cache_read_input_tokens")
    }
    fallback_ran = any(getattr(it, "type", None) == "fallback_message" for it in (message.usage.iterations or []))
    meta = {
        "request_id": request_id,
        "model_requested": MODEL,
        "model_served": message.model,
        "fallback_ran": fallback_ran,
        "effort": effort,
        "stop_reason": message.stop_reason,
        "duration_s": round(duration, 1),
        "usage": usage,
        "cost_usd": round(cost_usd(usage), 4),
    }
    if message.stop_reason == "refusal":
        meta["stop_details"] = str(getattr(message, "stop_details", None))
        return {"nct_id": trial["nct_id"], "ok": False, "error": "refusal", "meta": meta}
    if message.stop_reason == "max_tokens":
        return {"nct_id": trial["nct_id"], "ok": False, "error": "max_tokens", "meta": meta}

    text = next(b.text for b in message.content if b.type == "text")
    structured, conversion_notes = from_transport(json.loads(text))
    llm_criteria = structured["criteria"]
    criteria = registry_criteria(trial, llm_criteria) + llm_criteria
    rule_set = {
        "schema_version": SCHEMA_VERSION,
        "nct_id": trial["nct_id"],
        "criteria_hash": trial["eligibility"]["criteria_hash"],
        "generator": {
            "model": message.model,
            "effort": effort,
            "prompt_version": PROMPT_VERSION,
            "generated_at": dt.datetime.now(dt.UTC).isoformat(timespec="seconds"),
        },
        "cohorts": structured["cohorts"],
        "criteria": criteria,
        "trial_notes": structured["trial_notes"],
    }
    issues = conversion_notes + validate_rule_set(rule_set)
    return {"nct_id": trial["nct_id"], "ok": True, "rule_set": rule_set, "validation_issues": issues, "meta": meta}


def structure_sample(only: list[str] | None = None, force: bool = False, effort: str = "high", workers: int = 5,
                     out_dir: Path | None = None) -> None:
    """out_dir: Ziel für Probeläufe (z. B. data/structured-v2), damit der freigegebene Stand unberührt bleibt."""
    target = out_dir or STRUCTURED_DIR
    write_schema_file()
    client = _client()
    target.mkdir(parents=True, exist_ok=True)
    trials = load_sample()
    if only:
        trials = [t for t in trials if t["nct_id"] in set(only)]
    todo = [t for t in trials if force or not (target / f"{t['nct_id']}.json").exists()]
    print(f"{len(todo)} von {len(trials)} Studien zu strukturieren (Modell {MODEL}, effort={effort}, Prompt {PROMPT_VERSION}) → {target}")
    if not todo:
        return

    def run(trial: dict) -> dict:
        try:
            result = structure_trial(client, trial, effort)
        except anthropic.APIStatusError as e:
            result = {"nct_id": trial["nct_id"], "ok": False, "error": f"API {e.status_code}: {e.message[:300]}", "meta": {}}
        except anthropic.APIConnectionError as e:
            result = {"nct_id": trial["nct_id"], "ok": False, "error": f"Verbindung: {e}", "meta": {}}
        except (json.JSONDecodeError, StopIteration) as e:
            result = {"nct_id": trial["nct_id"], "ok": False, "error": f"Antwort nicht lesbar: {e}", "meta": {}}
        except anthropic.AnthropicError as e:
            result = {"nct_id": trial["nct_id"], "ok": False, "error": f"Zugangsdaten: {e}", "meta": {}}
        except TypeError as e:  # SDK: "Could not resolve authentication method"
            if "authentication method" not in str(e):
                raise
            result = {"nct_id": trial["nct_id"], "ok": False, "error": "Zugangsdaten: keine gefunden", "meta": {}}
        (target / f"{trial['nct_id']}.json").write_text(json.dumps(result, ensure_ascii=False, indent=2))
        m = result.get("meta", {})
        status = "ok" if result["ok"] else f"FEHLER ({result['error']})"
        n_crit = len(result.get("rule_set", {}).get("criteria", []))
        print(
            f"  {trial['nct_id']}: {status}; {n_crit} Kriterien; {m.get('duration_s', '-')} s; "
            f"in={m.get('usage', {}).get('input_tokens', '-')} out={m.get('usage', {}).get('output_tokens', '-')} "
            f"cache_r={m.get('usage', {}).get('cache_read_input_tokens', '-')}; ${m.get('cost_usd', '-')}"
        )
        return result

    # Erste Anfrage allein, damit der System-Prompt im Cache liegt, bevor die parallelen starten.
    results = [run(todo[0])]
    err = results[0].get("error") or ""
    if err.startswith(("API 401", "API 403", "Zugangsdaten")) or "credit balance" in err:
        (target / f"{todo[0]['nct_id']}.json").unlink(missing_ok=True)
        sys.exit(
            f"Abbruch: {err}\n"
            "Zugangsdaten: `ant auth login` oder ANTHROPIC_API_KEY in backend/.env; Guthaben: Claude Console → Billing."
        )
    with cf.ThreadPoolExecutor(max_workers=workers) as pool:
        results += list(pool.map(run, todo[1:]))
    total = sum(r.get("meta", {}).get("cost_usd", 0) for r in results)
    print(f"Fertig: {sum(r['ok'] for r in results)}/{len(results)} erfolgreich, Kosten ca. ${total:.2f}")
