"""Orts- und Zentrumsnamen: deutsche Namen, PLZ-gebundene Zuordnungen, Registerreste, Ortsliste ohne Dubletten."""

import pytest

from studienfinder.places import (
    CITY_NAMES,
    CITY_NAMES_BY_ZIP,
    clean_facility,
    is_plausible,
    normalize_city,
    normalize_site,
    normalize_zip,
    places_from_sites,
    repair_site_coordinates,
    repair_site_zips,
)
from studienfinder.publish import places_from_trials

MUNICH = (48.13743, 11.57549)  # Registerkoordinate für „Munich“
MUENCHEN_BRANDENBURG = (51.60698, 13.31243)  # Registerkoordinate für „München“ (falscher Ort)
FRANKFURT_MAIN = (50.11552, 8.68417)
FRANKFURT_ODER = (52.34714, 14.55062)
FRANKFURT_WRONG = (49.68333, 10.53333)  # Registerkoordinate für „Frankfurt“ (weder Main noch Oder)
GIESSEN = (50.58727, 8.67554)
GIESEN_HILDESHEIM = (52.19716, 9.8989)


# --------------------------------------------------------------------------- Ortsnamen


@pytest.mark.parametrize("raw, expected", [
    ("Cologne", "Köln"), ("Munich", "München"), ("Nuremberg", "Nürnberg"), ("Hanover", "Hannover"),
    ("Brunswick", "Braunschweig"), ("Hamelin", "Hameln"), ("Münich", "München"),
    ("Koeln", "Köln"), ("Muenchen", "München"), ("Duesseldorf", "Düsseldorf"), ("Wuerzburg", "Würzburg"),
    ("Tuebingen", "Tübingen"), ("Luebeck", "Lübeck"), ("Goettingen", "Göttingen"), ("Saarbruecken", "Saarbrücken"),
    ("Muenster", "Münster"), ("Giessen", "Gießen"), ("Moenchengladbach", "Mönchengladbach"),
    ("Osnabrueck", "Osnabrück"), ("Loerrach", "Lörrach"), ("Fuerth", "Fürth"),
    ("Traunstrein", "Traunstein"), ("Frankfurt a.M.", "Frankfurt am Main"), ("Frankfurt/M.", "Frankfurt am Main"),
    ("Homburg/Saar", "Homburg"), ("Weiden in Der Oberpfalz", "Weiden in der Oberpfalz"),
])
def test_exonyms_ascii_forms_and_typos_become_german(raw, expected):
    assert normalize_city(raw) == expected


def test_lookup_ignores_case_whitespace_and_region_suffix():
    assert normalize_city("  COLOGNE ") == "Köln"
    assert normalize_city("Bad   Berka") == "Bad Berka"
    assert normalize_city("Augsburg, by") == "Augsburg"
    assert normalize_city("Bonn, Germany") == "Bonn"
    assert normalize_city(None) is None
    assert normalize_city("   ") is None


@pytest.mark.parametrize("name", [
    "Soest", "Itzehoe", "Bad Oeynhausen", "Bernkastel-Kues", "Uelzen", "Coesfeld", "Moers", "Oer-Erkenschwick",
    "Munster",  # Munster (Heidekreis) ist ein eigener Ort, nicht Münster
    "Furth im Wald", "Halle", "Halle (Saale)", "Frankfurt (Oder)", "Berlin-Spandau", "Möser",
])
def test_no_generic_umlaut_replacement_and_unknown_names_unchanged(name):
    assert normalize_city(name) == name


def test_giesen_and_manheim_only_with_matching_zip():
    assert normalize_city("Giesen", "35392") == "Gießen"
    assert normalize_city("Giesen", "31180") == "Giesen"  # Gemeinde Giesen bei Hildesheim
    assert normalize_city("Giesen") == "Giesen"
    assert normalize_city("Giesen", None, *GIESEN_HILDESHEIM) == "Giesen"
    assert normalize_city("Manheim", "68165") == "Mannheim"
    assert normalize_city("Manheim", "50170") == "Manheim"  # Ortsteil von Kerpen
    assert normalize_city("Ludwigshafen", "67059") == "Ludwigshafen am Rhein"
    assert normalize_city("Ludwigshafen", "78351") == "Ludwigshafen"  # am Bodensee


def test_frankfurt_resolved_only_by_zip_or_coordinate():
    assert normalize_city("Frankfurt", "60590") == "Frankfurt am Main"
    assert normalize_city("Frankfurt", "65929") == "Frankfurt am Main"  # Höchst
    assert normalize_city("Frankfurt", "15230") == "Frankfurt (Oder)"
    assert normalize_city("Frankfurt", None, *FRANKFURT_MAIN) == "Frankfurt am Main"
    assert normalize_city("Frankfurt", None, *FRANKFURT_ODER) == "Frankfurt (Oder)"
    # nicht entscheidbar: bleibt „Frankfurt“
    assert normalize_city("Frankfurt") == "Frankfurt"
    assert normalize_city("Frankfurt", None, *FRANKFURT_WRONG) == "Frankfurt"
    assert normalize_city("Frankfurt", "61352", *FRANKFURT_MAIN) == "Frankfurt"  # PLZ widerspricht: nicht raten
    assert normalize_city("Frankfurt (Oder)", "60590") == "Frankfurt (Oder)"  # ausdrücklicher Name bleibt


def test_tables_are_consistent_and_idempotent():
    targets = set(CITY_NAMES.values()) | {t for rules in CITY_NAMES_BY_ZIP.values() for _, t in rules}
    for target in targets:
        assert normalize_city(target) == target, target
    for key in list(CITY_NAMES) + list(CITY_NAMES_BY_ZIP):
        assert key == key.casefold() and key == " ".join(key.split()), key
    assert not set(CITY_NAMES) & set(CITY_NAMES_BY_ZIP)


@pytest.mark.parametrize("raw, expected", [
    ("04277", "04277"), ("D-30625", "30625"), (" 50 677 ", "50677"), ("80-952", "80-952"),
    ("4277", "4277"),  # ohne Ort keine Bestätigung: nicht auffüllen
    (None, None), ("", None),
])
def test_normalize_zip(raw, expected):
    assert normalize_zip(raw) == expected


@pytest.mark.parametrize("raw, city, expected", [
    # Leitregion 0x sicher bekannt: die verlorene Ziffer kann nur die führende Null sein
    ("4277", "Leipzig", "04277"), ("7548", "Gera", "07548"), ("1307", "Dresden", "01307"),
    ("1558", "Großenhain", "01558"), ("9116", "chemnitz", "09116"),
    # fehlt eine andere Ziffer, ergibt Auffüllen „00…“ bzw. eine fremde Leitregion: unverändert lassen
    ("0427", "Leipzig", "0427"), ("3075", "Leipzig", "3075"),
    # Orte außerhalb der Leitregion 0: eine andere Ziffer fehlt, 0-Auffüllen wäre falsch (03075 ist Cottbus)
    ("3075", "Göttingen", "3075"), ("1054", "Erlangen", "1054"), ("7303", "Göppingen", "7303"),
    ("9224", "Amberg", "9224"), ("1220", "Steglitz", "1220"), ("3245", "Bad Oeynhausen", "3245"),
    ("2669", "Tübingen", "2669"), ("0000", "Hannover", "0000"),
    ("6120", "Halle", "6120"),  # mehrdeutig (Halle (Westf.)): nur über ein bestätigendes Zentrum
    ("1307", "Sachsen", "1307"),  # Landesname statt Ort
])
def test_four_digit_zip_padded_only_when_city_confirms_it(raw, city, expected):
    assert normalize_zip(raw, city) == expected


def test_four_digit_zip_padded_when_another_site_of_the_city_has_it():
    assert normalize_zip("6120", "Halle", {"06120", "06108"}) == "06120"
    assert normalize_zip("3075", "Göttingen", {"37075"}) == "3075"
    assert normalize_zip("1054", "Erlangen", {"91054"}) == "1054"  # nur exakt „0“ + PLZ zählt


# --------------------------------------------------------------------------- Zentrumsnamen


@pytest.mark.parametrize("raw, expected", [
    ("Universitaetsklinikum Giessen /ID# 252973", "Universitaetsklinikum Giessen"),
    ("Dermakulm /Id# 277864", "Dermakulm"),
    ("Klinikum Kassel ID# 240142", "Klinikum Kassel"),
    ("HELIOS Kliniken Schwerin ( Site 0694)", "HELIOS Kliniken Schwerin"),
    ("Klifeck GmbH_Site n. 276001", "Klifeck GmbH"),
    ("MECS research GmbH_Site 276001", "MECS research GmbH"),
    ("  Klinikum   Kassel  ", "Klinikum Kassel"),
    ("Fetscherstraße ,74", "Fetscherstraße, 74"),
    ("Haus 1,5", "Haus 1,5"),
    ("Uniklinik Bonn -", "Uniklinik Bonn"),
    ("Albert-Schweitzer-Campus 1, Building A1,", "Albert-Schweitzer-Campus 1, Building A1"),
    ("Charité (CCM), Psychiatrie, , Charitéplatz 1", "Charité (CCM), Psychiatrie, Charitéplatz 1"),
    # Registertext bleibt sonst unverändert: keine Übersetzung, keine Umlaut-Ersetzung
    ("Asklepios Fachkliniken Muenchen-Gauting", "Asklepios Fachkliniken Muenchen-Gauting"),
    ("Frankfurt University Hospital", "Frankfurt University Hospital"),
    # nur Registerrest, nichts anderes: lieber den Text behalten als leer anzeigen
    ("Investigational Site Number : 2760001", "Investigational Site Number : 2760001"),
    ("Site 123", "Site 123"),
])
def test_clean_facility_strips_registry_noise_only(raw, expected):
    assert clean_facility(raw) == expected


def test_clean_facility_strips_redundant_trailing_location():
    assert clean_facility("University Hospital Bonn, Bonn, Germany", city="Bonn") == "University Hospital Bonn"
    assert clean_facility("Charité University, Berlin, Germany", city="Berlin") == "Charité University"
    assert clean_facility("Henricistraße 92, 45136 Essen, Germany", city="Essen", zip_code="45136") == "Henricistraße 92"
    assert clean_facility("Elisabethenstr. 19, 88212 Ravensburg", city="Ravensburg", zip_code="88212") == "Elisabethenstr. 19"
    # Ort in anderer Schreibweise als die Zentrumszeile (Register: „Cologne“, Anzeige: „Köln“)
    assert clean_facility("St. Elisabeth Krankenhaus, Cologne", city="Köln") == "St. Elisabeth Krankenhaus"
    assert clean_facility("Klinik am See, Koeln", city="Köln", raw_city="Cologne") == "Klinik am See"


def test_clean_facility_keeps_non_redundant_parts():
    lub = "Universitaetsklinikum Schleswig-Holstein, Campus Luebeck"
    assert clean_facility(lub, city="Lübeck") == lub
    assert clean_facility("Medical School Hannover, ALS Centre", city="Hannover") == "Medical School Hannover, ALS Centre"
    # PLZ am Ende passt nicht zur Zentrums-PLZ: Information, nicht redundant
    assert clean_facility("Elisabethenstr. 19, 88212 Ravensburg", city="Ravensburg", zip_code="88214") == \
        "Elisabethenstr. 19, 88212 Ravensburg"
    assert clean_facility("Bonn", city="Bonn") == "Bonn"
    assert clean_facility(None) is None


def test_normalize_site_is_idempotent_and_keeps_other_fields():
    raw = {"facility": "Universitaetsklinikum Giessen /ID# 252973", "city": "Giesen", "zip": "35392",
           "status": "RECRUITING", "lat": GIESEN_HILDESHEIM[0], "lon": GIESEN_HILDESHEIM[1], "contacts": [{"name": "x"}]}
    site = normalize_site(raw)
    assert (site["facility"], site["city"], site["zip"]) == ("Universitaetsklinikum Giessen", "Gießen", "35392")
    assert site["status"] == "RECRUITING" and site["contacts"] == [{"name": "x"}]
    assert (site["lat"], site["lon"]) == GIESEN_HILDESHEIM  # Koordinaten repariert erst repair_site_coordinates
    assert normalize_site(site) == site
    assert raw["city"] == "Giesen"  # Eingabe unverändert


def test_normalize_site_keeps_unconfirmed_four_digit_zip_as_written():
    site = normalize_site({"facility": "Universitätsmedizin Göttingen", "city": "Goettingen", "zip": "3075"})
    assert (site["city"], site["zip"]) == ("Göttingen", "3075")
    assert normalize_site({"city": "Leipzig", "zip": "4277"})["zip"] == "04277"
    assert normalize_site({"city": "Halle", "zip": "6120"}, {"halle": {"06120"}})["zip"] == "06120"


def test_repair_site_zips_uses_same_city_and_reports_the_rest():
    sites = [{"city": "Halle", "zip": "6120"}, {"city": "Halle", "zip": "06120"}, {"city": "Halle", "zip": "6110"},
             {"city": "Göttingen", "zip": "3075"}, {"city": "Göttingen", "zip": "37075"},
             {"city": "Erlangen", "zip": "1054"}, {"city": "Erlangen", "zip": "1054"}, {"city": "Bonn", "zip": None}]
    notes = repair_site_zips(sites)
    assert [s["zip"] for s in sites] == ["06120", "06120", None, None, "37075", None, None, None]
    assert len(notes) == 3
    assert notes[0].startswith("Erlangen:") and "„1054“" in notes[0] and notes[0].endswith("(2 Zentren)")
    assert notes[1].startswith("Göttingen:") and notes[1].endswith("(1 Zentrum)")
    assert notes[2].startswith("Halle:") and "„6110“" in notes[2]


# --------------------------------------------------------------------------- Koordinaten und Ortsliste


def test_plausibility_only_where_a_reference_exists():
    assert is_plausible("München", *MUNICH)
    assert not is_plausible("München", *MUENCHEN_BRANDENBURG)
    assert not is_plausible("Gießen", *GIESEN_HILDESHEIM)
    assert not is_plausible("Frankfurt", *FRANKFURT_WRONG)
    assert is_plausible("Frankfurt", *FRANKFURT_ODER)
    assert is_plausible("Gauting", *MUENCHEN_BRANDENBURG)  # kein Referenzpunkt: keine Aussage
    assert is_plausible("München", None, None)


def test_repair_site_coordinates_uses_same_city_from_other_sites():
    sites = [
        {"city": "München", "lat": MUNICH[0], "lon": MUNICH[1]},
        {"city": "München", "lat": MUENCHEN_BRANDENBURG[0], "lon": MUENCHEN_BRANDENBURG[1]},
        {"city": "München", "lat": MUENCHEN_BRANDENBURG[0], "lon": MUENCHEN_BRANDENBURG[1]},
        {"city": "Frankfurt", "lat": FRANKFURT_WRONG[0], "lon": FRANKFURT_WRONG[1]},
        {"city": "Traunstein", "lat": None, "lon": None},
        {"city": "Gauting", "lat": 48.06919, "lon": 11.37703},
    ]
    notes = repair_site_coordinates(sites)
    assert [(s["lat"], s["lon"]) for s in sites] == [MUNICH, MUNICH, MUNICH, (None, None), (None, None), (48.06919, 11.37703)]
    assert len(notes) == 2
    assert notes[0].startswith("Frankfurt:") and "entfernt" in notes[0] and notes[0].endswith("(1 Zentrum)")
    assert notes[1].startswith("München:") and notes[1].endswith("(2 Zentren)")


def _trial(*sites):
    return {"sites_de": [dict(zip(("facility", "city", "zip", "lat", "lon"), s, strict=True)) for s in sites]}


def test_places_merge_variants_into_one_german_entry():
    trials = [
        _trial(("A", "Munich", "80637", *MUNICH), ("B", "Cologne", "50937", 50.93333, 6.95)),
        _trial(("C", "München", "80336", *MUENCHEN_BRANDENBURG), ("D", "Muenchen", None, *MUNICH),
               ("E", "Köln", "50677", 50.93333, 6.95)),
        _trial(("F", "Giesen", "35392", *GIESEN_HILDESHEIM), ("G", "Giessen", "35392", *GIESSEN),
               ("H", "Frankfurt", "60590", *FRANKFURT_WRONG), ("I", "Frankfurt am Main", "65929", *FRANKFURT_MAIN),
               ("J", "Frankfurt", None, *FRANKFURT_WRONG), ("K", "Leipzig", "4277", 51.33962, 12.37129),
               ("L", "Leipzig", "04277", 51.33962, 12.37129), ("M", "Traunstrein", "83278", None, None)),
    ]
    places = {p["name"]: p for p in places_from_trials(trials)}
    assert set(places) == {"München", "Köln", "Gießen", "Frankfurt am Main", "Leipzig"}
    # Koordinate: Mittel der plausiblen Zentren; die falsch geokodierten zählen nicht, ihre PLZ schon
    assert places["München"] == {"name": "München", "lat": 48.1374, "lon": 11.5755, "zips": ["80336", "80637"]}
    assert places["Köln"]["zips"] == ["50677", "50937"]
    assert places["Gießen"] == {"name": "Gießen", "lat": 50.5873, "lon": 8.6755, "zips": ["35392"]}
    assert places["Frankfurt am Main"] == {"name": "Frankfurt am Main", "lat": 50.1155, "lon": 8.6842, "zips": ["60590", "65929"]}
    assert places["Leipzig"]["zips"] == ["04277"]


def test_places_leave_out_unconfirmed_four_digit_zips():
    sites = [{"city": "Göttingen", "zip": "3075", "lat": 51.54, "lon": 9.94},
             {"city": "Göttingen", "zip": "37075", "lat": 51.55, "lon": 9.94},
             {"city": "Erlangen", "zip": "1054", "lat": 49.6, "lon": 11.0},
             {"city": "Gera", "zip": "7548", "lat": 50.88, "lon": 12.08},
             {"city": "Halle", "zip": "6120", "lat": 51.5, "lon": 11.95}]
    places = {p["name"]: p["zips"] for p in places_from_sites(sites)}
    # „03075“ (Cottbus) taucht bei Göttingen nicht auf; Erlangen bleibt ohne PLZ, aber in der Liste
    assert places == {"Göttingen": ["37075"], "Erlangen": [], "Gera": ["07548"], "Halle": []}


def test_places_mean_of_consistent_sites_and_conflicts_left_out():
    sites = [{"city": "Bad Berka", "zip": "99437", "lat": 50.9, "lon": 11.28},
             {"city": "Bad Berka", "zip": "99438", "lat": 50.9002, "lon": 11.2804},
             # „Neustadt“ ohne Referenzpunkt, Koordinaten 300 km auseinander: keine erfundene Mitte
             {"city": "Neustadt", "zip": None, "lat": 49.35, "lon": 8.14},
             {"city": "Neustadt", "zip": None, "lat": 51.03, "lon": 14.22}]
    notes: list[str] = []
    places = places_from_sites(sites, notes)
    assert places == [{"name": "Bad Berka", "lat": 50.9001, "lon": 11.2802, "zips": ["99437", "99438"]}]
    assert len(notes) == 1 and notes[0].startswith("Neustadt:")
