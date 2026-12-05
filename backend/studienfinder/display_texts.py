"""Deutsche Kurztitel und Einzeiler je Studie (Anzeigetexte für die App, Bauplan UI-Weg 8.2–8.5).

Quelle ist ``data/display/texts_de.json`` (versioniert)::

    {"format_version": 1, "trials": {
      "NCT06667076": {
        "short_title_de": "…", "one_liner_de": "…",
        "origin": "ai_generated", "review_status": "unreviewed",
        "generator": {"model": "…", "prompt_version": "texts-v1", "generated_at": "2026-12-05T…+00:00"},
        "source_hash": "<sha256[:16] über title, official_title, brief_summary, conditions, interventions>"
      }}}

Die Texte dürfen nur aus den fünf Registerfeldern schöpfen, über die ``source_hash`` gebildet wird. Ändert sich
eines davon, ist der Text veraltet und wird nicht veröffentlicht (die App fällt dann auf den Registertitel zurück).
``lint`` prüft die maschinell prüfbaren Regeln aus 8.5; Inhaltstreue und Verständlichkeit prüft ein Mensch.
``source_hash`` bleibt im Backend, in die Pakete gehen nur Texte und Herkunftsangaben (``public_texts``).
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import re
import unicodedata
from pathlib import Path

FORMAT_VERSION = 1
PROMPT_VERSION = "texts-v1"
SOURCE_FIELDS = ("title", "official_title", "brief_summary", "conditions", "interventions")
LIST_FIELDS = ("conditions", "interventions")
ENTRY_KEYS = ("short_title_de", "one_liner_de", "origin", "review_status", "generator", "source_hash")
GENERATOR_KEYS = ("model", "prompt_version", "generated_at")
PUBLIC_KEYS = ("short_title_de", "one_liner_de", "origin", "review_status", "generator")

ALLOWED_ORIGINS = ("ai_generated",)
ALLOWED_REVIEW_STATUS = ("unreviewed",)  # „confirmed“ kommt erst mit einer fachlichen Durchsicht (Follow-up)

SHORT_TITLE_LEN = (15, 50)
ONE_LINER_LEN = (30, 110)
START_VERBS = ("Untersucht", "Vergleicht", "Prüft", "Beobachtet", "Erfasst")
OBSERVATIONAL_START_VERBS = ("Beobachtet", "Erfasst")
OBSERVATIONAL_FORBIDDEN = re.compile(r"\bbehandel", re.IGNORECASE)  # Beobachtungsstudien behandeln nicht

# Verbotene Muster (8.5): ohne Beachtung der Groß-/Kleinschreibung, Wortgrenze nur vorn, damit Beugungen greifen
# („verbessert“, „wirksamer“). Strenger als nötig ist unschädlich. „Sicherheit“/„Verträglichkeit“ als Studienziel
# bleiben erlaubt; \bneue?[nrsm]?\b endet mit Wortgrenze, damit „neuroendokrin“ nicht anschlägt; \bwirksam statt
# \bwirks, damit „Wirkstoff“ erlaubt bleibt.
FORBIDDEN_PATTERNS = [
    r"%", r"!", r"\bphase",
    r"\bwirksam", r"\bverbesser", r"\bhilf", r"\bhelf", r"\bheilung", r"\bheilt", r"\bheilen",
    r"\bneue?[nrsm]?\b", r"\binnovativ", r"\bvielversprech", r"\bbeste[nrms]?\b", r"\btop\b", r"\bchance",
    r"\bempf(oh|ehl)", r"\beinzigartig", r"\bdurchbruch", r"\bhoffnung", r"\berfolgreich", r"\bschonend",
    r"\bsicher\b", r"\bverträglich\b",
    r"\bkostenlos", r"\bgratis\b", r"\bvergütung", r"\baufwandsentschädigung",
    r"\bgeeignet", r"\bpasst zu", r"\bfür sie\b",
]
_FORBIDDEN = [(p, re.compile(p, re.IGNORECASE)) for p in FORBIDDEN_PATTERNS]

# Anrede: Groß-/Kleinschreibung zählt, sonst schlügen „sie“ (dritte Person) und „ihr“ an. Gebeugte Formen
# (Ihren, Ihrem, Ihrer, Ihres) sind ergänzt.
ADDRESS_PATTERN = re.compile(r"\b(Sie|Ihr|Ihre[nmrs]?|Ihnen)\b")

# Allgemeine Wörter in Sponsorennamen, die allein keinen Sponsor verraten (Vergleich nach casefold).
SPONSOR_GENERIC_WORDS = frozenset("""
    and the for of und der die das des von für
    inc llc ltd plc gmbh corp co kg ag sa nv bv spa srl
    company corporation incorporated limited holding holdings group gruppe
    university universität universitaet universitätsklinikum universitaetsklinikum universitätsmedizin
    hospital hospitals klinikum klinik kliniken krankenhaus clinic clinics clinical medical medicine medizin
    medizinische medizinisches medizinischen hochschule fakultät faculty school college
    research development forschung forschungs institute institut center centre zentrum
    foundation stiftung association gesellschaft network netzwerk society
    national international german germany deutsche deutsches deutschland european europe
    cancer oncology onkologie pharma pharmaceutical pharmaceuticals therapeutics sciences science
    health healthcare biotech biotechnology bio trials trial study studies technische technical
""".split())

_LINE_BREAKS = ("\n", "\r", " ", " ", "\x0b", "\x0c", "\x85")
_EMOJI_RANGES = ((0x1F000, 0x1FAFF), (0x2600, 0x27BF), (0x2B00, 0x2BFF), (0x1F1E6, 0x1F1FF))
_EMOJI_CHARS = frozenset("️‍⃣")

FIELD_LABELS = {"short_title_de": "Kurztitel", "one_liner_de": "Einzeiler"}


# --------------------------------------------------------------------------- Quelle


def source_hash(trial: dict) -> str:
    """SHA-256 (erste 16 Hex-Zeichen) über die kanonische JSON-Form der fünf Registerfelder, aus denen die Texte
    schöpfen dürfen. ``interventions`` gehört dazu, damit veraltete Wirkstoffnamen auffallen. Fehlende Listen zählen
    wie leere, damit Registerdaten und Paketeintrag denselben Wert ergeben."""
    values = [(trial.get(k) or []) if k in LIST_FIELDS else trial.get(k) for k in SOURCE_FIELDS]
    raw = json.dumps(values, ensure_ascii=False, separators=(",", ":"), sort_keys=True, allow_nan=False)
    return hashlib.sha256(raw.encode()).hexdigest()[:16]


# --------------------------------------------------------------------------- Datei


def empty_document() -> dict:
    return {"format_version": FORMAT_VERSION, "trials": {}}


def load_document(path: Path | None) -> dict:
    """Ganze Textdatei. Fehlt sie (oder ist ``path`` None), ergibt das ein leeres Dokument. Ein unbekanntes Format
    ist ein Fehler (``ValueError``), kein stilles „ohne Texte“."""
    if path is None or not Path(path).exists():
        return empty_document()
    try:
        doc = json.loads(Path(path).read_text(encoding="utf-8"))
    except json.JSONDecodeError as e:
        raise ValueError(f"{path}: kein gültiges JSON ({e})") from e
    if not isinstance(doc, dict) or doc.get("format_version") != FORMAT_VERSION or not isinstance(doc.get("trials"), dict):
        raise ValueError(f"{path}: erwartet {{\"format_version\": {FORMAT_VERSION}, \"trials\": {{…}}}}")
    return doc


def load_texts(path: Path | None) -> dict[str, dict]:
    """Einträge je NCT-Nummer; fehlt die Datei, ergibt das ``{}``."""
    return load_document(path)["trials"]


def dump_document(doc: dict) -> str:
    """Kanonische Schreibweise: Studien nach NCT sortiert, Schlüssel je Eintrag in fester Reihenfolge, UTF-8."""
    trials = {}
    for nct in sorted(doc.get("trials", {})):
        entry = doc["trials"][nct]
        if isinstance(entry, dict):
            ordered = {k: entry[k] for k in ENTRY_KEYS if k in entry}
            if isinstance(ordered.get("generator"), dict):
                gen = ordered["generator"]
                ordered["generator"] = {k: gen[k] for k in GENERATOR_KEYS if k in gen} | {
                    k: v for k, v in gen.items() if k not in GENERATOR_KEYS}
            ordered |= {k: v for k, v in entry.items() if k not in ENTRY_KEYS}
            entry = ordered
        trials[nct] = entry
    out = {"format_version": doc.get("format_version", FORMAT_VERSION), "trials": trials}
    return json.dumps(out, ensure_ascii=False, indent=2) + "\n"


def write_document(path: Path, doc: dict) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(dump_document(doc), encoding="utf-8")


def stub_entry(trial: dict) -> dict:
    """Gerüst mit aktuellem ``source_hash`` und leeren Texten (leere Texte gelten als „fehlt“)."""
    return {
        "short_title_de": "", "one_liner_de": "",
        "origin": ALLOWED_ORIGINS[0], "review_status": ALLOWED_REVIEW_STATUS[0],
        "generator": {"model": "", "prompt_version": PROMPT_VERSION, "generated_at": ""},
        "source_hash": source_hash(trial),
    }


def add_stubs(doc: dict, trials: list[dict]) -> list[str]:
    """Legt für Studien ohne Eintrag ein Gerüst an. Vorhandene Einträge bleiben unverändert (auch ein veralteter
    ``source_hash``, damit die Abweichung sichtbar bleibt). Gibt die neu angelegten NCT-Nummern zurück."""
    added = []
    for t in sorted(trials, key=lambda t: t["nct_id"]):
        if t["nct_id"] not in doc["trials"]:
            doc["trials"][t["nct_id"]] = stub_entry(t)
            added.append(t["nct_id"])
    return added


# --------------------------------------------------------------------------- Prüfung


def _text(entry: dict, key: str) -> str:
    v = entry.get(key)
    return v if isinstance(v, str) else ""


def is_stub(entry: object) -> bool:
    return isinstance(entry, dict) and not _text(entry, "short_title_de").strip() and not _text(entry, "one_liner_de").strip()


def _has_emoji(text: str) -> bool:
    for ch in text:
        cp = ord(ch)
        if ch in _EMOJI_CHARS or unicodedata.category(ch) == "So" or any(lo <= cp <= hi for lo, hi in _EMOJI_RANGES):
            return True
    return False


def _sponsor_hits(text: str, sponsor: str | None) -> list[str]:
    """Sponsor als Teilstring (ganzer Name) oder ein kennzeichnendes Wort daraus als ganzes Wort."""
    if not sponsor or not sponsor.strip():
        return []
    folded = text.casefold()
    if sponsor.strip().casefold() in folded:
        return [sponsor.strip()]
    hits = []
    for word in re.findall(r"[^\W\d_]+", sponsor):
        if len(word) >= 3 and word.casefold() not in SPONSOR_GENERIC_WORDS and \
                re.search(rf"(?<!\w){re.escape(word.casefold())}(?!\w)", folded):
            hits.append(word)
    return hits


def lint(entry: dict, trial: dict | None = None) -> list[str]:
    """Maschinell prüfbare Regeln aus 8.5 für Kurztitel und Einzeiler. ``trial`` (Registerdaten) ergänzt die Prüfung
    auf Sponsor, Akronym und Beobachtungsstudie. Leere Texte gelten als „fehlt“."""
    if not isinstance(entry, dict):
        return ["Eintrag ist kein Objekt"]
    trial = trial or {}
    findings: list[str] = []
    for key, (lo, hi) in (("short_title_de", SHORT_TITLE_LEN), ("one_liner_de", ONE_LINER_LEN)):
        label = FIELD_LABELS[key]
        value = entry.get(key)
        if value is not None and not isinstance(value, str):
            findings.append(f"{label} ist kein Text")
            continue
        text = value or ""
        if not text.strip():
            findings.append(f"{label} fehlt")
            continue
        if text != text.strip():
            findings.append(f"{label}: Leerraum am Anfang oder Ende")
        if not lo <= len(text) <= hi:
            findings.append(f"{label}: {len(text)} Zeichen (erlaubt {lo}–{hi})")
        if any(b in text for b in _LINE_BREAKS):
            findings.append(f"{label}: Zeilenumbruch")
        if _has_emoji(text):
            findings.append(f"{label}: Emoji oder Bildzeichen")
        for pattern, rx in _FORBIDDEN:
            m = rx.search(text)
            if m:
                findings.append(f"{label}: verbotenes Muster {pattern} („{m.group(0)}“)")
        m = ADDRESS_PATTERN.search(text)
        if m:
            findings.append(f"{label}: Anrede („{m.group(0)}“)")
        for hit in _sponsor_hits(text, trial.get("sponsor")):
            findings.append(f"{label}: Sponsor genannt („{hit}“)")
        if key == "short_title_de":
            acronym = (trial.get("acronym") or "").strip()
            if len(acronym) >= 3 and re.search(rf"(?<!\w){re.escape(acronym.casefold())}(?!\w)", text.casefold()):
                findings.append(f"{label}: wiederholt das Akronym („{acronym}“)")
        else:
            findings.extend(_one_liner_findings(text, observational=trial.get("study_type") == "OBSERVATIONAL"))
    return findings


def _one_liner_findings(text: str, *, observational: bool) -> list[str]:
    findings = []
    body = text.strip()
    if not body.endswith(".") or body.endswith(".."):
        findings.append("Einzeiler endet nicht mit genau einem Punkt")
    # Genau ein Satz: kein Satzzeichen mit folgendem Leerraum vor dem Schlusspunkt, kein Fragezeichen/Semikolon.
    # Abkürzungen wie „z. B.“ schlagen dabei an – im Einzeiler unerwünscht.
    if re.search(r"[.?!…]\s", body[:-1]) or re.search(r"[?;…]", body):
        findings.append("Einzeiler: mehr als ein Satz oder Satzzeichen „?“, „;“, „…“")
    first = body.split(" ", 1)[0].rstrip(",")
    allowed = OBSERVATIONAL_START_VERBS if observational else START_VERBS
    if first not in allowed:
        findings.append(f"Einzeiler beginnt nicht mit {' / '.join(allowed)} („{first}“)")
    if observational:
        m = OBSERVATIONAL_FORBIDDEN.search(text)
        if m:
            findings.append(f"Einzeiler: Beobachtungsstudie „behandelt“ nicht („{m.group(0)}“)")
    return findings


def metadata_findings(entry: dict) -> list[str]:
    """Herkunftsangaben: origin, review_status und generator {model, prompt_version, generated_at}."""
    if not isinstance(entry, dict):
        return ["Eintrag ist kein Objekt"]
    findings = []
    if entry.get("origin") not in ALLOWED_ORIGINS:
        findings.append(f"origin muss {' oder '.join(ALLOWED_ORIGINS)} sein")
    if entry.get("review_status") not in ALLOWED_REVIEW_STATUS:
        findings.append(f"review_status muss {' oder '.join(ALLOWED_REVIEW_STATUS)} sein")
    gen = entry.get("generator")
    if not isinstance(gen, dict):
        return [*findings, "generator fehlt"]
    for k in GENERATOR_KEYS:
        if not isinstance(gen.get(k), str) or not gen[k].strip():
            findings.append(f"generator.{k} fehlt")
    stamp = gen.get("generated_at")
    if isinstance(stamp, str) and stamp.strip():
        try:
            parsed = dt.datetime.fromisoformat(stamp)
        except ValueError:
            parsed = None
        if parsed is None or parsed.tzinfo is None:
            findings.append("generator.generated_at ist kein ISO-8601-Zeitpunkt mit Zeitzone")
    return findings


def hash_finding(entry: dict, trial: dict) -> str | None:
    stored = entry.get("source_hash") if isinstance(entry, dict) else None
    current = source_hash(trial)
    if not stored:
        return "source_hash fehlt"
    if stored != current:
        return f"source_hash veraltet (Eintrag {stored}, Register {current})"
    return None


def findings(entry: dict, trial: dict) -> list[str]:
    """Alle Befunde eines Eintrags: Hash-Status, Herkunftsangaben, Lint. Leer heißt: darf veröffentlicht werden."""
    if not isinstance(entry, dict):
        return ["Eintrag ist kein Objekt"]
    found = [f for f in [hash_finding(entry, trial)] if f]
    return found + metadata_findings(entry) + lint(entry, trial)


def public_texts(entry: dict) -> dict:
    """Was in das Paket geht (``source_hash`` bleibt im Backend)."""
    gen = entry["generator"]
    return {
        "short_title_de": entry["short_title_de"],
        "one_liner_de": entry["one_liner_de"],
        "origin": entry["origin"],
        "review_status": entry["review_status"],
        "generator": {k: gen[k] for k in GENERATOR_KEYS},
    }
