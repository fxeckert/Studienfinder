"""Registernummern erkennen und normalisieren (Grundlage der Deduplizierung).

Sekundär-IDs sind in den Registern uneinheitlich erfasst: Dieselbe EU-CT-Nummer steht
mal als Typ ``CTIS``, mal als ``REGISTRY`` oder ``OTHER``, mal mit, mal ohne das
Suffix ``-00``. Deshalb wird nicht dem Typfeld vertraut, sondern dem Format.

Formate:
- NCT:     ``NCT`` + 8 Ziffern                         (ClinicalTrials.gov)
- EU CT:   ``JJJJ-5NNNNN-NN-NN``                       (CTIS, seit 2022/2023)
- EudraCT: ``JJJJ-NNNNNN-NN``                          (Vorgänger von CTIS)
- DRKS:    ``DRKS`` + 8 Ziffern                        (Deutsches Register Klinischer Studien)
- UTN:     ``U1111-NNNN-NNNN``                         (WHO Universal Trial Number)
"""

from __future__ import annotations

import re

NCT_RE = re.compile(r"\bNCT\d{8}\b", re.IGNORECASE)
DRKS_RE = re.compile(r"\bDRKS\s?0*(\d{1,8})\b", re.IGNORECASE)
# EU CT und EudraCT teilen sich das Präfix JJJJ-NNNNNN-NN. EU-CT-Nummern haben als
# mittlere Gruppe eine 5xxxxx-Nummer und ein (oft weggelassenes) zweistelliges Suffix.
EU_PATTERN_RE = re.compile(r"\b((?:19|20)\d{2})-(\d{6})-(\d{2})(?:-(\d{2}))?\b")
UTN_RE = re.compile(r"\bU1111-\d{4}-\d{4}\b", re.IGNORECASE)


def classify_id(raw: str) -> list[tuple[str, str]]:
    """Gibt alle in ``raw`` erkannten Registernummern als (Typ, normalisierte ID) zurück."""
    found: list[tuple[str, str]] = []
    if not raw:
        return found
    for m in NCT_RE.finditer(raw):
        found.append(("nct", m.group(0).upper()))
    for m in DRKS_RE.finditer(raw):
        found.append(("drks", f"DRKS{int(m.group(1)):08d}"))
    for m in UTN_RE.finditer(raw):
        found.append(("utn", m.group(0).upper()))
    for m in EU_PATTERN_RE.finditer(raw):
        year, middle, check, suffix = m.groups()
        if int(year) >= 2022 and middle.startswith("5"):
            found.append(("eu_ct", f"{year}-{middle}-{check}-{suffix or '00'}"))
        else:
            found.append(("eudract", f"{year}-{middle}-{check}"))
    return found


def collect_registry_ids(nct_id: str, secondary_infos: list[dict], org_study_id: str | None) -> dict[str, list[str]]:
    """Sammelt alle normalisierten Registernummern einer Studie, gruppiert nach Typ."""
    ids: dict[str, set[str]] = {"nct": {nct_id}}
    candidates = [info.get("id", "") for info in secondary_infos]
    if org_study_id:
        candidates.append(org_study_id)
    for raw in candidates:
        for id_type, value in classify_id(raw):
            ids.setdefault(id_type, set()).add(value)
    return {k: sorted(v) for k, v in sorted(ids.items())}
