"""Tests für den Registerimport: Abruf mit Wiederholung, Rohdaten, Normalisierung und Ablage in SQLite. Ohne Netz."""

import json

import httpx
import pytest

from studienfinder import store
from studienfinder.ingest import ctgov

NCT = "NCT00000001"


def location(status="RECRUITING", country="Germany", **extra):
    return {"facility": "Klinik", "city": "Berlin", "country": country, **({"status": status} if status else {}), **extra}


def study(nct_id=NCT, locations=(), secondary=(), **eligibility):
    return {
        "protocolSection": {
            "identificationModule": {"nctId": nct_id, "briefTitle": "Titel", "secondaryIdInfos": list(secondary)},
            "statusModule": {"overallStatus": "RECRUITING"},
            "eligibilityModule": eligibility,
            "contactsLocationsModule": {"locations": list(locations)},
        }
    }


@pytest.fixture
def registry(monkeypatch):
    """Ersetzt das Register: liefert die vorgegebenen Antworten der Reihe nach, merkt sich Anfragen und Wartezeiten."""

    class Registry:
        def __init__(self):
            self.answers, self.requests, self.sleeps = [], [], []

        def handle(self, request):
            self.requests.append(request)
            answer = self.answers.pop(0)
            if isinstance(answer, Exception):
                raise answer
            return answer

    reg = Registry()
    real_client = httpx.Client
    monkeypatch.setattr(ctgov.httpx, "Client", lambda **kw: real_client(transport=httpx.MockTransport(reg.handle), **kw))
    monkeypatch.setattr(ctgov.time, "sleep", reg.sleeps.append)
    return reg


def page(*ids, token=None):
    body = {"totalCount": 2, "studies": [study(i) for i in ids]}
    return httpx.Response(200, json={**body, "nextPageToken": token} if token else body)


# --------------------------------------------------------------------------- Abruf


def test_fetch_follows_page_tokens_and_keeps_raw_pages(registry, tmp_path):
    (tmp_path / "page-009.json").write_text('{"studies": [{"alt": true}]}')  # Rest eines früheren Laufs
    registry.answers = [page("NCT1", token="weiter"), page("NCT2")]
    assert ctgov.fetch_pages(tmp_path) == tmp_path

    assert [r.url.params.get("pageToken") for r in registry.requests] == [None, "weiter"]
    assert {r.url.params["filter.overallStatus"] for r in registry.requests} == {"RECRUITING"}
    ids = [s["protocolSection"]["identificationModule"]["nctId"] for s in ctgov.iter_raw_studies(tmp_path)]
    assert ids == ["NCT1", "NCT2"]
    meta = json.loads((tmp_path / "meta.json").read_text())
    assert (meta["pages"], meta["total_count"]) == (2, 2)


@pytest.mark.parametrize("failure", [httpx.Response(408), httpx.Response(429), httpx.Response(503), httpx.ConnectError("weg")])
def test_fetch_retries_temporary_failures(registry, tmp_path, failure):
    registry.answers = [failure, page("NCT1")]
    ctgov.fetch_pages(tmp_path)
    assert len(registry.requests) == 2
    assert registry.sleeps == [1]


def test_fetch_gives_up_after_five_attempts(registry, tmp_path):
    registry.answers = [httpx.Response(503) for _ in range(5)]
    with pytest.raises(httpx.HTTPStatusError):
        ctgov.fetch_pages(tmp_path)
    assert registry.sleeps == [1, 2, 4, 8]


@pytest.mark.parametrize("status", [400, 404])
def test_fetch_does_not_retry_permanent_failures(registry, tmp_path, status):
    registry.answers = [httpx.Response(status), page("NCT1")]
    with pytest.raises(httpx.HTTPStatusError):
        ctgov.fetch_pages(tmp_path)
    assert len(registry.requests) == 1
    assert registry.sleeps == []


# --------------------------------------------------------------------------- Rohdaten


def test_aborted_fetch_is_not_used_as_latest_raw_data(registry, tmp_path, monkeypatch):
    monkeypatch.setattr(ctgov, "RAW_DIR", tmp_path)
    complete, aborted = tmp_path / "2026-12-04", tmp_path / "2026-12-05"
    registry.answers = [page("NCT1")]
    ctgov.fetch_pages(complete)
    registry.answers = [page("NCT1", token="weiter"), httpx.Response(400)]
    with pytest.raises(httpx.HTTPStatusError):
        ctgov.fetch_pages(aborted)
    assert ctgov.latest_raw_dir() == complete


def test_aborted_second_fetch_on_same_day_is_not_used(registry, tmp_path, monkeypatch):
    monkeypatch.setattr(ctgov, "RAW_DIR", tmp_path)
    day = tmp_path / "2026-12-05"
    registry.answers = [page("NCT1"), httpx.Response(400)]
    ctgov.fetch_pages(day)
    with pytest.raises(httpx.HTTPStatusError):
        ctgov.fetch_pages(day)
    with pytest.raises(FileNotFoundError, match="studienfinder ingest"):
        ctgov.latest_raw_dir()


# --------------------------------------------------------------------------- Normalisierung


def test_only_a_recruiting_german_site_makes_a_trial_visible():
    t = ctgov.normalize_study(study(locations=[
        location("RECRUITING", country="France"), location("NOT_YET_RECRUITING"), location(None),
    ]))
    assert (t["n_sites_de"], t["n_recruiting_sites_de"], t["n_unknown_status_sites_de"]) == (2, 0, 1)
    assert t["overall_status"] == "RECRUITING"
    assert t["visible"] is False
    assert ctgov.normalize_study(study(locations=[location()]))["visible"] is True


def test_normalize_keeps_site_position_and_filled_contact_fields():
    site = location(geoPoint={"lat": 52.5, "lon": 13.4}, contacts=[{"name": "A", "phone": "", "email": "a@example.org"}])
    [s] = ctgov.normalize_study(study(locations=[site]))["sites_de"]
    assert (s["lat"], s["lon"], s["contacts"]) == (52.5, 13.4, [{"name": "A", "email": "a@example.org"}])


def test_normalize_accepts_a_study_with_nothing_but_its_number():
    t = ctgov.normalize_study({"protocolSection": {"identificationModule": {"nctId": NCT}}})
    assert t["nct_id"] == NCT
    assert t["visible"] is False
    assert t["eligibility"]["criteria_text"] == ""
    assert t["eligibility"]["criteria_hash"] is None
    assert t["eligibility"]["min_age_years"] is None


def test_criteria_hash_ignores_surrounding_space_but_not_changed_text():
    hashes = [ctgov.normalize_study(study(eligibilityCriteria=c))["eligibility"]["criteria_hash"] for c in ("A\n", " A", "B")]
    assert hashes[0] == hashes[1] != hashes[2]


@pytest.mark.parametrize(("raw", "years"), [
    ("18 Years", 18.0), ("1 Year", 1.0), ("6 Months", 0.5), ("2 weeks", 0.038), ("30 Days", 0.082), ("N/A", None), ("", None), (None, None),
])
def test_parse_age_years(raw, years):
    assert ctgov.parse_age_years(raw) == years


# --------------------------------------------------------------------------- Ablage


@pytest.fixture
def con(tmp_path, monkeypatch):
    monkeypatch.setattr(store, "TRIALS_JSONL", tmp_path / "trials.jsonl")
    con = store.connect(tmp_path / "db" / "test.sqlite")
    yield con
    con.close()


def test_store_replaces_the_whole_stock(con, tmp_path):
    first = [ctgov.normalize_study(study(i, [location()])) for i in ("NCT2", "NCT1")]
    second = [ctgov.normalize_study(study("NCT3", [location()])), ctgov.normalize_study(study("NCT4"))]
    store.replace_all(con, first, tmp_path, 2)
    assert [t["nct_id"] for t in store.load_trials(con)] == ["NCT1", "NCT2"]

    assert store.replace_all(con, second, tmp_path, 2) == {"n_trials": 2, "n_visible": 1}
    assert store.load_trials(con) == second
    assert store.load_trials(con, visible_only=True) == second[:1]
    assert con.execute("SELECT nct_id FROM sites").fetchall() == [("NCT3",)]
    assert [json.loads(line) for line in store.TRIALS_JSONL.read_text().splitlines()] == second


def test_store_keeps_the_old_stock_if_the_import_fails(con, tmp_path):
    old = [ctgov.normalize_study(study("NCT1", [location()]))]
    store.replace_all(con, old, tmp_path, 1)
    twice = ctgov.normalize_study(study("NCT2"))
    with pytest.raises(store.sqlite3.IntegrityError):
        store.replace_all(con, [twice, twice], tmp_path, 2)
    assert store.load_trials(con) == old


def test_duplicate_clusters_finds_shared_registry_numbers(con, tmp_path):
    eudract = [{"id": "2020-001234-56", "type": "EUDRACT_NUMBER"}]
    trials = [ctgov.normalize_study(study(i, secondary=eudract)) for i in ("NCT00000001", "NCT00000002")]
    trials.append(ctgov.normalize_study(study("NCT00000003")))
    store.replace_all(con, trials, tmp_path, 3)
    [(_, value, ids)] = store.duplicate_clusters(con)
    assert value == "2020-001234-56"
    assert sorted(ids) == ["NCT00000001", "NCT00000002"]
