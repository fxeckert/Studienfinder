"""Ingest von ClinicalTrials.gov (API v2): rekrutierende Studien mit Standort Deutschland.

Ablauf:
1. ``fetch_pages``: alle Seiten der Suche laden und unverändert als Rohdaten ablegen
   (``data/raw/ctgov/<datum>/page-NNN.json``). Damit ist jeder Lauf reproduzierbar und
   die Normalisierung kann ohne erneuten Download wiederholt werden.
2. ``normalize_study``: in ein schlankes, registerunabhängiges Format überführen.
   Wichtig: Der Gesamtstatus ``RECRUITING`` heißt nicht, dass jedes deutsche Zentrum
   rekrutiert. Maßgeblich ist der Status pro Standort (``locations[].status``).
   Studien ohne rekrutierendes deutsches Zentrum werden markiert und nicht angezeigt.
"""

from __future__ import annotations

import datetime as dt
import hashlib
import json
import re
import time
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import httpx

from ..config import CTGOV_API, RAW_DIR
from ..ids import collect_registry_ids

SEARCH_PARAMS = {
    "query.locn": "Germany",
    "filter.overallStatus": "RECRUITING",
    "countTotal": "true",
    "pageSize": "1000",
    "format": "json",
    # Ergebnisse (resultsSection) brauchen wir nicht; spart Volumen.
    "fields": "protocolSection,derivedSection",
}

RECRUITING_SITE_STATUSES = {"RECRUITING"}


def fetch_pages(out_dir: Path | None = None, pause_s: float = 0.5) -> Path:
    """Lädt alle Ergebnisseiten und speichert sie roh. Gibt das Verzeichnis zurück."""
    stamp = dt.date.today().isoformat()
    out_dir = out_dir or RAW_DIR / stamp
    out_dir.mkdir(parents=True, exist_ok=True)
    # meta.json entsteht zuletzt und kennzeichnet einen vollständigen Abruf (siehe latest_raw_dir).
    (out_dir / "meta.json").unlink(missing_ok=True)
    for old in out_dir.glob("page-*.json"):
        old.unlink()

    params = dict(SEARCH_PARAMS)
    page = 0
    total = None
    with httpx.Client(timeout=120, headers={"User-Agent": "studienfinder-prototype/0.1"}) as client:
        while True:
            resp = _get_with_retry(client, params)
            data = resp.json()
            if total is None:
                total = data.get("totalCount")
            page += 1
            (out_dir / f"page-{page:03d}.json").write_text(json.dumps(data, ensure_ascii=False))
            print(f"  Seite {page}: {len(data.get('studies', []))} Studien (gesamt laut API: {total})")
            token = data.get("nextPageToken")
            if not token:
                break
            params["pageToken"] = token
            time.sleep(pause_s)

    meta = {
        "source": CTGOV_API,
        "params": SEARCH_PARAMS,
        "fetched_at": dt.datetime.now(dt.UTC).isoformat(timespec="seconds"),
        "total_count": total,
        "pages": page,
    }
    (out_dir / "meta.json").write_text(json.dumps(meta, indent=2))
    return out_dir


def _get_with_retry(client: httpx.Client, params: dict, attempts: int = 5) -> httpx.Response:
    for i in range(attempts):
        try:
            resp = client.get(CTGOV_API, params=params)
            resp.raise_for_status()
            return resp
        except (httpx.TransportError, httpx.HTTPStatusError) as err:
            # Andere Fehler (z. B. 400, 404) bleiben auch beim nächsten Versuch bestehen.
            temporary = not isinstance(err, httpx.HTTPStatusError) or _is_temporary(err.response.status_code)
            if i == attempts - 1 or not temporary:
                raise
            time.sleep(2 ** i)
    raise RuntimeError("unreachable")


def _is_temporary(status_code: int) -> bool:
    return status_code in (408, 429) or status_code >= 500


def iter_raw_studies(raw_dir: Path) -> Iterator[dict]:
    for page_file in sorted(raw_dir.glob("page-*.json")):
        yield from json.loads(page_file.read_text()).get("studies", [])


def latest_raw_dir() -> Path:
    """Jüngster vollständiger Abruf. Ein abgebrochener enthält nur einen Teil der Studien und zählt nicht."""
    dirs = sorted(p.parent for p in RAW_DIR.glob("*/meta.json"))
    if not dirs:
        raise FileNotFoundError("Keine vollständigen Rohdaten gefunden – zuerst `studienfinder ingest` ausführen.")
    return dirs[-1]


# --------------------------------------------------------------------------- Normalisierung

_AGE_RE = re.compile(r"^\s*(\d+(?:\.\d+)?)\s*(year|month|week|day|hour|minute)s?\s*$", re.IGNORECASE)
_AGE_FACTORS = {"year": 1.0, "month": 1 / 12, "week": 1 / 52.1775, "day": 1 / 365.25, "hour": 1 / 8766, "minute": 1 / 525960}


def parse_age_years(raw: str | None) -> float | None:
    if not raw:
        return None
    m = _AGE_RE.match(raw)
    if not m:
        return None
    return round(float(m.group(1)) * _AGE_FACTORS[m.group(2).lower()], 3)


def criteria_hash(text: str) -> str:
    return hashlib.sha256(text.strip().encode("utf-8")).hexdigest()[:16]


def normalize_study(study: dict) -> dict[str, Any]:
    ps = study.get("protocolSection", {})
    ident = ps.get("identificationModule", {})
    status = ps.get("statusModule", {})
    design = ps.get("designModule", {})
    elig = ps.get("eligibilityModule", {})
    conds = ps.get("conditionsModule", {})
    sponsor = ps.get("sponsorCollaboratorsModule", {})
    desc = ps.get("descriptionModule", {})
    arms = ps.get("armsInterventionsModule", {})
    contacts = ps.get("contactsLocationsModule", {})
    browse = study.get("derivedSection", {}).get("conditionBrowseModule", {})

    nct_id = ident["nctId"]
    sites_de = []
    for loc in contacts.get("locations", []):
        if loc.get("country") != "Germany":
            continue
        geo = loc.get("geoPoint") or {}
        sites_de.append(
            {
                "facility": loc.get("facility"),
                "city": loc.get("city"),
                "zip": loc.get("zip"),
                "state": loc.get("state"),
                "status": loc.get("status"),  # kann fehlen → "unbekannt"
                "lat": geo.get("lat"),
                "lon": geo.get("lon"),
                "contacts": [
                    {k: c.get(k) for k in ("name", "role", "phone", "email") if c.get(k)}
                    for c in loc.get("contacts", [])
                ],
            }
        )
    recruiting_de = [s for s in sites_de if s["status"] in RECRUITING_SITE_STATUSES]
    unknown_de = [s for s in sites_de if not s["status"]]

    criteria_text = (elig.get("eligibilityCriteria") or "").strip()
    return {
        "nct_id": nct_id,
        "registry_ids": collect_registry_ids(
            nct_id, ident.get("secondaryIdInfos", []), (ident.get("orgStudyIdInfo") or {}).get("id")
        ),
        "title": ident.get("briefTitle"),
        "official_title": ident.get("officialTitle"),
        "acronym": ident.get("acronym"),
        "overall_status": status.get("overallStatus"),
        "start_date": (status.get("startDateStruct") or {}).get("date"),
        "last_update": (status.get("lastUpdatePostDateStruct") or {}).get("date"),
        "study_type": design.get("studyType"),
        "phases": design.get("phases", []),
        "conditions": conds.get("conditions", []),
        "keywords": conds.get("keywords", []),
        "mesh_terms": [m["term"] for m in browse.get("meshes", [])],
        "mesh_ancestors": [m["term"] for m in browse.get("ancestors", [])],
        "interventions": [
            {"type": i.get("type"), "name": i.get("name")} for i in arms.get("interventions", [])
        ],
        "sponsor": (sponsor.get("leadSponsor") or {}).get("name"),
        "sponsor_class": (sponsor.get("leadSponsor") or {}).get("class"),
        "brief_summary": desc.get("briefSummary"),
        "eligibility": {
            "criteria_text": criteria_text,
            "criteria_hash": criteria_hash(criteria_text) if criteria_text else None,
            "sex": elig.get("sex"),
            "min_age_years": parse_age_years(elig.get("minimumAge")),
            "max_age_years": parse_age_years(elig.get("maximumAge")),
            # Registerangaben wie geliefert („18 Years“, „6 Months“): Quelle für den Originaltext der
            # Alterskriterien (structurer.registry_criteria), nicht für die Auswertung
            "minimum_age": elig.get("minimumAge"),
            "maximum_age": elig.get("maximumAge"),
            "healthy_volunteers": elig.get("healthyVolunteers"),
            "std_ages": elig.get("stdAges", []),
        },
        "central_contacts": [
            {k: c.get(k) for k in ("name", "role", "phone", "email") if c.get(k)}
            for c in contacts.get("centralContacts", [])
        ],
        "sites_de": sites_de,
        "n_sites_de": len(sites_de),
        "n_recruiting_sites_de": len(recruiting_de),
        "n_unknown_status_sites_de": len(unknown_de),
        # Sichtbar in der App nur, wenn mindestens ein deutsches Zentrum rekrutiert.
        "visible": len(recruiting_de) > 0,
        "source": "ctgov",
    }
