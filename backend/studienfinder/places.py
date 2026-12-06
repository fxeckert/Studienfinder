"""Orts- und Zentrumsnamen für die Anzeige (Ortsliste, Zentrumszeilen): kuratiert, ohne Raten.

ClinicalTrials.gov liefert die Ortsangaben deutscher Zentren gemischt: englische Exonyme („Cologne“, „Munich“),
ASCII-Umschrift („Giessen“, „Muenchen“), Tippfehler („Traunstrein“) und Zusätze („Augsburg, by“). Außerdem
geokodiert das Register nach dem Ortsnamen und trifft bei manchen Schreibweisen einen gleichnamigen kleinen Ort:
Zentren mit der Angabe „München“ liegen dort in Brandenburg, „Giesen“ (PLZ 35392) bei Hildesheim statt in Gießen.

Regeln:

* Nur ausdrücklich gelistete Schreibweisen werden ersetzt. Keine automatische ae/oe/ue-Ersetzung: Soest, Itzehoe,
  Bad Oeynhausen oder Bernkastel-Kues wären sonst falsch. Auch keine Formen, die selbst ein anderer Ort sind
  („Munster“ in der Heide, „Furth im Wald“).
* Schreibweisen, die zugleich ein anderer Ort sind (Giesen, Manheim), und mehrdeutige Namen (Frankfurt,
  Ludwigshafen) werden nur mit bestätigender PLZ umgeschrieben; „Frankfurt“ ohne PLZ zusätzlich über eine passende
  Koordinate. Sonst bleibt der Name, wie er ist.
* Vierstellige PLZ bekommen die verlorene führende Null nur mit Bestätigung: Der Ort liegt sicher in einer
  Leitregion 0x, oder ein anderes Zentrum desselben Orts hat genau diese fünfstellige PLZ. Sonst bleibt die Angabe,
  wie sie ist („3075 Göttingen“ hat eine andere Ziffer verloren, 03075 wäre Cottbus), und fehlt in der Ortsliste.
* Zentrumsnamen bleiben wie im Register (keine Übersetzung). Entfernt werden nur Registerreste („/ID# 252973“,
  „( Site 0696)“, „_Site n. 276001“), doppelte Leerzeichen, Satzzeichen am Rand und am Ende wiederholte Orts-,
  PLZ- und Landesangaben, die in der Zentrumszeile ohnehin stehen. Umschriebene Umlaute werden nur in ganzen
  Wörtern einer kuratierten Liste zurückgeführt („Klinikum der Universitaet Muenchen“ → „Klinikum der Universität
  München“, ``FACILITY_WORDS``). Die Liste stammt aus den Zentrumsnamen deutscher Zentren im Registerbestand vom
  04.12.2026 und enthält nur eindeutige deutsche Wörter. Nicht darin: Eigennamen, die es in beiden Schreibweisen
  gibt („Mueller“, „Goethe“, „Boehringer“, „Huyssens“), Orte, die mit ae/oe/ue richtig geschrieben sind (Soest,
  Itzehoe, Bad Oeynhausen, Hamm-Heessen), Formen, die selbst ein anderer Ort sind („Munster“), englische Wörter
  („Paediatrics“, „Haematology“) und „ss“ außerhalb von Straße und Groß- in Ortsnamen („Schlossberg“, „Esslingen“).
* Koordinaten werden für einige Städte mit bekannten Fehlzuordnungen gegen einen Referenzpunkt geprüft. Der
  Referenzpunkt wird nie veröffentlicht: Eine unplausible Koordinate wird durch den Mittelwert der plausiblen
  Registerkoordinaten desselben Orts ersetzt oder, wenn es keine gibt, entfernt.
"""

from __future__ import annotations

import re
from collections.abc import Collection, Iterable

from .matching.engine import haversine_km

# Höchstabstand einer Registerkoordinate vom Referenzpunkt bzw. vom Mittelpunkt ihres Orts.
PLAUSIBLE_KM = 30.0

# Schreibweise (casefold) → deutscher Name. Gilt ohne weitere Bedingung; keine dieser Schreibweisen ist selbst
# der Name eines anderen deutschen Orts.
CITY_NAMES: dict[str, str] = {
    # Exonyme
    "cologne": "Köln",
    "munich": "München",
    "münich": "München",
    "nuremberg": "Nürnberg",
    "hanover": "Hannover",
    "brunswick": "Braunschweig",
    "hamelin": "Hameln",
    "guelders": "Geldern",
    "rothenburg upon tauber": "Rothenburg ob der Tauber",
    "saint ingbert": "Sankt Ingbert",
    # ASCII-Umschrift (ae/oe/ue/ss) und weggefallene Umlaute
    "koeln": "Köln",
    "koln": "Köln",
    "muenchen": "München",
    "munchen": "München",
    "duesseldorf": "Düsseldorf",
    "dusseldorf": "Düsseldorf",
    "nuernberg": "Nürnberg",
    "nurnberg": "Nürnberg",
    "wuerzburg": "Würzburg",
    "wurzburg": "Würzburg",
    "tuebingen": "Tübingen",
    "tubingen": "Tübingen",
    "luebeck": "Lübeck",
    "lubeck": "Lübeck",
    "goettingen": "Göttingen",
    "gottingen": "Göttingen",
    "saarbruecken": "Saarbrücken",
    "saarbrucken": "Saarbrücken",
    "muenster": "Münster",
    "giessen": "Gießen",
    "moenchengladbach": "Mönchengladbach",
    "monchengladbach": "Mönchengladbach",
    "osnabrueck": "Osnabrück",
    "osnabruck": "Osnabrück",
    "loerrach": "Lörrach",
    "lorrach": "Lörrach",
    "fuerth": "Fürth",
    "guetersloh": "Gütersloh",
    "lueneburg": "Lüneburg",
    "luedenscheid": "Lüdenscheid",
    "luenen": "Lünen",
    "boeblingen": "Böblingen",
    "goeppingen": "Göppingen",
    "goerlitz": "Görlitz",
    "dueren": "Düren",
    "huerth": "Hürth",
    "koethen": "Köthen",
    "wuerselen": "Würselen",
    "nuertingen": "Nürtingen",
    "neumuenster": "Neumünster",
    "ueberlingen": "Überlingen",
    "ibbenbueren": "Ibbenbüren",
    "buedelsdorf": "Büdelsdorf",
    "waldmuenchen": "Waldmünchen",
    "schwaebisch hall": "Schwäbisch Hall",
    "schwaebisch gmuend": "Schwäbisch Gmünd",
    "muelheim an der ruhr": "Mülheim an der Ruhr",
    "ruesselsheim am main": "Rüsselsheim am Main",
    # Schreibweisen von Frankfurt, die den Main nennen
    "frankfurt am main": "Frankfurt am Main",
    "frankfurt a. main": "Frankfurt am Main",
    "frankfurt a.main": "Frankfurt am Main",
    "frankfurt a.m.": "Frankfurt am Main",
    "frankfurt a. m.": "Frankfurt am Main",
    "frankfurt/m.": "Frankfurt am Main",
    "frankfurt/main": "Frankfurt am Main",
    # Zusätze und Abkürzungen eindeutiger Orte
    "mainz a. rhein": "Mainz",
    "homburg/saar": "Homburg",
    "weiden in der oberpfalz": "Weiden in der Oberpfalz",
    # Tippfehler und Kodierungsschäden aus dem Registerbestand (jeweils über die PLZ der Zentren geprüft)
    "traunstrein": "Traunstein",
    "goettigen": "Göttingen",
    "kaiserslauten": "Kaiserslautern",
    "manhheim": "Mannheim",
    "regensburgs": "Regensburg",
    "onsabrück": "Osnabrück",
    "stralstund": "Stralsund",
    "bremenhaven": "Bremerhaven",
    "möchengladbach": "Mönchengladbach",
    "wessenfels": "Weißenfels",
    "hohenstein-ernsttahl": "Hohenstein-Ernstthal",
    "ludwighafen am rhein": "Ludwigshafen am Rhein",
    "grohansdorf": "Großhansdorf",
    "g tersloh": "Gütersloh",
    "l rrach": "Lörrach",
    "m nnerstadt": "Münnerstadt",
    "r sselsheim": "Rüsselsheim am Main",
}

# Schreibweisen, die selbst ein anderer Ort oder mehrdeutig sind: nur bei passender PLZ (Präfix) umschreiben.
CITY_NAMES_BY_ZIP: dict[str, tuple[tuple[tuple[str, ...], str], ...]] = {
    "giesen": ((("3539",), "Gießen"),),  # Giesen (31180) bei Hildesheim ist eine eigene Gemeinde
    "manheim": ((("681", "682", "6830"), "Mannheim"),),  # Manheim (50170) ist ein Ortsteil von Kerpen
    "frankfurt": ((("60", "6592", "6593"), "Frankfurt am Main"), (("1523",), "Frankfurt (Oder)")),
    "ludwigshafen": ((("670",), "Ludwigshafen am Rhein"),),  # nicht Ludwigshafen am Bodensee (78351)
}

# Mehrdeutige Namen ohne PLZ: Auflösung, wenn die Registerkoordinate nahe genau einem Kandidaten liegt.
CITY_NAMES_BY_COORDINATES: dict[str, tuple[str, ...]] = {
    "frankfurt": ("Frankfurt am Main", "Frankfurt (Oder)"),
}

# Grobe Stadtmittelpunkte, nur zur Plausibilitätsprüfung von Registerkoordinaten (nie veröffentlicht). Nur Städte,
# bei denen das Register nachweislich falsche Orte trifft oder deren Varianten ein anderer Ort sind.
REFERENCE_POINTS: dict[str, tuple[tuple[float, float], ...]] = {
    "Köln": ((50.94, 6.96),),
    "München": ((48.14, 11.58),),
    "Nürnberg": ((49.45, 11.08),),
    "Hannover": ((52.37, 9.74),),
    "Gießen": ((50.58, 8.68),),
    "Mannheim": ((49.49, 8.47),),
    "Ludwigshafen am Rhein": ((49.48, 8.44),),
    "Frankfurt am Main": ((50.11, 8.68),),
    "Frankfurt (Oder)": ((52.34, 14.55),),
    "Frankfurt": ((50.11, 8.68), (52.34, 14.55)),  # nicht aufgelöst: eine der beiden Städte
}

# Orte, deren PLZ ausnahmslos in einer Leitregion 0x liegen (normalisierter Name → Leitregion). Eine vierstellige
# PLZ, die mit vorangestellter Null in dieser Leitregion liegt, hat dort sicher die führende Null verloren: Fehlt eine
# andere Ziffer, beginnt der Rest mit 0 und ergibt aufgefüllt „00…“, also keine gültige PLZ. Nur Orte mit sicher
# bekanntem PLZ-Bereich; nicht „Halle“ (auch Halle (Westf.), 33790) – dort hilft nur ein bestätigendes Zentrum.
LEADING_ZERO_ZIP_AREAS: dict[str, str] = {
    "Dresden": "01",  # 01067–01328, 0146x
    "Großenhain": "01",  # 01558
    "Leipzig": "04",  # 04103–04357
    "Altenburg": "04",  # 04600
    "Torgau": "04",  # 04860
    "Halle (Saale)": "06",  # 06108–06132
    "Dessau": "06",  # 06842–06849
    "Dessau-Roßlau": "06",  # 06842–06862
    "Quedlinburg": "06",  # 06484
    "Weißenfels": "06",  # 06667
    "Gera": "07",  # 07545–07557
    "Jena": "07",  # 07743–07751
    "Saalfeld": "07",  # 07318
    "Saalfeld/Saale": "07",
    "Zwickau": "08",  # 08056–08067
    "Chemnitz": "09",  # 09111–09247
}
_LEADING_ZERO_BY_FOLD = {k.casefold(): v for k, v in LEADING_ZERO_ZIP_AREAS.items()}
_FIVE_DIGITS = re.compile(r"\d{5}")

# Landes- und Länderangaben, die hinter einem Komma am Ortsnamen hängen („Augsburg, by“).
_REGION_SUFFIX = re.compile(
    r"\s*,\s*(?:germany|deutschland|by|bayern|bw|baden-württemberg|nrw|nordrhein-westfalen|hessen|niedersachsen"
    r"|sachsen|sachsen-anhalt|thüringen|rheinland-pfalz|saarland|schleswig-holstein|mecklenburg-vorpommern)\s*$",
    re.IGNORECASE,
)

# Registerreste am Ende eines Zentrumsnamens (Sponsor-Standortnummern).
_FACILITY_NOISE = (
    re.compile(r"\s*/\s*ID\s*#\s*\d+\s*$", re.IGNORECASE),  # „Universitaetsklinikum Giessen /ID# 252973“
    re.compile(r"\s+ID\s*#\s*\d+\s*$", re.IGNORECASE),  # „… ID# 252973“
    re.compile(r"\s*\(\s*Site\s*#?\s*\d+\s*\)\s*$", re.IGNORECASE),  # „HELIOS Kliniken Schwerin ( Site 0694)“
    re.compile(r"\s*_Site(?:\s*n\.)?\s*\d+\s*$", re.IGNORECASE),  # „Klifeck GmbH_Site n. 276001“
)
_COUNTRY = {"germany", "deutschland"}
_ZIP_CITY_TAIL = re.compile(r"(?:DE?-\s?)?(\d{5})\s+(.+)", re.IGNORECASE)

# Ganze Wörter in Zentrumsnamen: Registerschreibweise (klein) → deutsche Schreibweise (klein). Groß- und
# Kleinschreibung übernimmt die Ersetzung Buchstabe für Buchstabe aus dem Register („UNIVERSITAETSKLINIKUM“ →
# „UNIVERSITÄTSKLINIKUM“, „AoeR“ → „AöR“). Jeder Eintrag unterscheidet sich nur durch umschriebene (ae/oe/ue/ss)
# oder weggefallene Umlaute bzw. ß und den Akzent in „Charité“ (Test ``test_facility_words_are_transliterations``).
# Ermittelt aus den Zentrumsnamen aller deutschen Zentren im Registerbestand vom 04.12.2026 (7.735 Namen).
FACILITY_WORDS: dict[str, str] = {
    # Universität (mit ae und mit weggefallenem Umlaut)
    "universitaet": "universität",
    "universitaets": "universitäts",  # „Universitaets - Kinderklinik“
    "universitaetsklinikum": "universitätsklinikum",
    "universitaetsklinik": "universitätsklinik",
    "universitaetskliniken": "universitätskliniken",
    "universitaetsmedizin": "universitätsmedizin",
    "universitaetshautklinik": "universitätshautklinik",
    "universitaetskinderklinik": "universitätskinderklinik",
    "universitaeres": "universitäres",
    "universitaeren": "universitären",
    "universitat": "universität",
    "universitats": "universitäts",
    "universitatsklinikum": "universitätsklinikum",
    "universitatsklinik": "universitätsklinik",
    "universitatsmedizin": "universitätsmedizin",
    "universitatskinderklinik": "universitätskinderklinik",
    "fakultaet": "fakultät",
    "charite": "charité",
    # Präposition, Träger und Rechtsform
    "fuer": "für",
    "fur": "für",
    "staedtisches": "städtisches",
    "stadtisches": "städtisches",
    "gemeinnuetzige": "gemeinnützige",
    "oeffentlichen": "öffentlichen",
    "aoer": "aör",  # Anstalt öffentlichen Rechts
    "koer": "kör",  # Körperschaft öffentlichen Rechts
    "traeger": "träger",
    "traegergesellschaft": "trägergesellschaft",
    "brueder": "brüder",
    "bruederkrankenhaus": "brüderkrankenhaus",
    "bruederkrankenhauses": "brüderkrankenhauses",
    "borromaeerinnen": "borromäerinnen",
    "muehlenkreis": "mühlenkreis",
    "muehlenkreiskliniken": "mühlenkreiskliniken",
    "ueberoertliche": "überörtliche",
    "berufsausuebungsgemeinschaft": "berufsausübungsgemeinschaft",
    "betriebsstaette": "betriebsstätte",
    "selbststaendige": "selbstständige",
    "fachaerzte": "fachärzte",
    "hautaerzte": "hautärzte",
    "nervenfachaerztliche": "nervenfachärztliche",
    # Fachgebiete
    "haematologie": "hämatologie",
    "hamatologie": "hämatologie",
    "haematologisch": "hämatologisch",
    "haematologische": "hämatologische",
    "haematologiepraxis": "hämatologiepraxis",
    "haemato-onkologie": "hämato-onkologie",  # nur mit „Onkologie“: „Haemato-Oncology“ ist englisch
    "haemostaseologie": "hämostaseologie",
    "haemophilie": "hämophilie",
    "paediatrie": "pädiatrie",
    "paediatrische": "pädiatrische",
    "gynaekologie": "gynäkologie",
    "gynaekologische": "gynäkologische",
    "gynaekologisches": "gynäkologisches",
    "gefaesschirurgie": "gefäßchirurgie",
    "gefaesszentrum": "gefäßzentrum",
    "kardiovaskulaeres": "kardiovaskuläres",
    "interdisziplinaere": "interdisziplinäre",
    "entzuendliche": "entzündliche",
    "ernaehrung": "ernährung",
    "fruehrehabilitation": "frührehabilitation",
    "praeventive": "präventive",
    "pruefungen": "prüfungen",
    "oedeme": "ödeme",
    # Orte und Ortsteile in Zentrumsnamen (Städte zusätzlich aus CITY_NAMES, siehe unten)
    "muenchner": "münchner",
    "luebecker": "lübecker",
    "neukoelln": "neukölln",
    "koepenick": "köpenick",
    "ruettenscheid": "rüttenscheid",
    "grosshadern": "großhadern",
    "grosshansdorf": "großhansdorf",
    "doelau": "dölau",
    "rehbruecke": "rehbrücke",
    "moelln": "mölln",
    "zweibruecken": "zweibrücken",
    "schwaebisch": "schwäbisch",
    "gmuend": "gmünd",
    "allgaeu": "allgäu",
    "rhoen": "rhön",
    "markgraeferland": "markgräferland",
    "kurfuerstendamm": "kurfürstendamm",
    # Straßen (Zentrumsangaben, die nur aus der Anschrift bestehen)
    "strasse": "straße",
    **{f"{stem}strasse": f"{stem}straße" for stem in (
        "beethoven", "biedermann", "bocholder", "calwer", "feulgen", "liebig", "mai", "munckel", "opern",
        "ranke", "schierghofer", "taxis",
    )},
    "lohmuehlenstrasse": "lohmühlenstraße",
}
_UMLAUT_BASE = {"ä": "a", "ö": "o", "ü": "u"}


def _restore_word(found: str, target: str) -> str:
    """``found`` (ein Wort in Registerschreibweise) in die Schreibweise ``target`` (klein) überführen; Groß- und
    Kleinschreibung je Buchstabe wie im Register. Passt ``found`` nicht Buchstabe für Buchstabe als Umschrift zu
    ``target``, bleibt es unverändert."""
    out: list[str] = []
    i = 0
    for ch in target:
        if i >= len(found):
            return found
        if ch in _UMLAUT_BASE:
            base = _UMLAUT_BASE[ch]
            if found[i].lower() != base:
                return found
            step = 2 if found[i + 1:i + 2].lower() == "e" else 1
            out.append(ch.upper() if found[i].isupper() else ch)
        elif ch == "ß":
            if found[i:i + 2].lower() != "ss":
                return found
            step = 2
            out.append(found[i:i + 2] if found[i:i + 2].isupper() else ch)  # Versalien: „STRASSE“ bleibt
        elif ch == "é":
            if found[i].lower() != "e":
                return found
            step = 1
            out.append("É" if found[i].isupper() else ch)
        else:
            if found[i].lower() != ch:
                return found
            step = 1
            out.append(found[i])
        i += step
    return "".join(out) if i == len(found) else found


def _city_words() -> dict[str, str]:
    """Einwortige Städte aus ``CITY_NAMES``, die sich nur durch die Umschrift unterscheiden („muenchen“, „koeln“,
    „dusseldorf“, „giessen“). Exonyme und Tippfehler („cologne“, „goettigen“) gehören nicht dazu."""
    out = {}
    for key, name in CITY_NAMES.items():
        target = name.lower()  # nicht casefold: das machte aus „ß“ wieder „ss“
        if re.fullmatch(r"[a-z]+", key) and target != key and _restore_word(key, target) == target:
            out[key] = target
    return out


_FACILITY_WORD_MAP = {**_city_words(), **FACILITY_WORDS}
_FACILITY_WORD_RE = re.compile(
    r"(?<!\w)(" + "|".join(re.escape(k) for k in sorted(_FACILITY_WORD_MAP, key=len, reverse=True)) + r")(?!\w)",
    re.IGNORECASE,
)


def restore_facility_umlauts(text: str) -> str:
    """Umschriebene Umlaute in Zentrumsnamen zurückführen, nur für ganze Wörter aus ``FACILITY_WORDS`` und den
    umschriebenen Städten aus ``CITY_NAMES`` („Klinikum der Universitaet Muenchen“ → „Klinikum der Universität
    München“). Alles andere bleibt wie im Register („Bad Oeynhausen“, „Mueller“, „Munster“)."""
    def replace(m: re.Match[str]) -> str:
        target = _FACILITY_WORD_MAP.get(m.group(0).lower())
        return _restore_word(m.group(0), target) if target else m.group(0)

    return _FACILITY_WORD_RE.sub(replace, text)


def _clean_spaces(text: str) -> str:
    return re.sub(r"\s+", " ", text).strip()


def _centres(n: int) -> str:
    return f"{n} Zentrum" if n == 1 else f"{n} Zentren"


def normalize_zip(zip_code: str | None, city: str | None = None, confirmed: Collection[str] = ()) -> str | None:
    """PLZ ohne Leerzeichen und Länderpräfix („D-30625“ → „30625“). Eine vierstellige PLZ bekommt die führende Null
    nur, wenn das bestätigt ist: Der (normalisierte) Ort liegt in einer Leitregion 0x (``LEADING_ZERO_ZIP_AREAS``,
    „4277“ in Leipzig → „04277“) oder ``confirmed`` – die fünfstelligen PLZ anderer Zentren desselben Orts – enthält
    genau diese PLZ. Sonst und in allen anderen Fällen bleibt die Angabe unverändert („3075“ in Göttingen)."""
    if zip_code is None:
        return None
    z = re.sub(r"\s+", "", str(zip_code))
    z = re.sub(r"^DE?-", "", z, flags=re.IGNORECASE)
    if re.fullmatch(r"\d{4}", z):
        padded = "0" + z
        area = _LEADING_ZERO_BY_FOLD.get(city.casefold()) if city else None
        if padded in confirmed or (area is not None and padded.startswith(area)):
            z = padded
    return z or None


def five_digit_zips_by_city(sites: Iterable[dict]) -> dict[str, set[str]]:
    """Fünfstellige PLZ je Ort (Schlüssel: Ortsname casefold) – Bestätigung für ``normalize_zip``."""
    out: dict[str, set[str]] = {}
    for s in sites:
        if s.get("city") and _FIVE_DIGITS.fullmatch(s.get("zip") or ""):
            out.setdefault(s["city"].casefold(), set()).add(s["zip"])
    return out


def normalize_city(city: str | None, zip_code: str | None = None, lat: float | None = None,
                   lon: float | None = None) -> str | None:
    """Deutscher Anzeigename eines Orts. Unbekannte Namen bleiben (bis auf Leerzeichen) unverändert."""
    if city is None:
        return None
    name = _REGION_SUFFIX.sub("", _clean_spaces(city))
    if not name:
        return None
    key = name.casefold()
    if key in CITY_NAMES:
        return CITY_NAMES[key]
    if key in CITY_NAMES_BY_ZIP:
        z = normalize_zip(zip_code)
        if z:
            for prefixes, target in CITY_NAMES_BY_ZIP[key]:
                if z.startswith(prefixes):
                    return target
        elif key in CITY_NAMES_BY_COORDINATES and lat is not None and lon is not None:
            near = [t for t in CITY_NAMES_BY_COORDINATES[key] if _near_reference(t, lat, lon)]
            if len(near) == 1:
                return near[0]
    return name


def city_variants(name: str) -> set[str]:
    """Alle bekannten Schreibweisen (casefold) eines deutschen Ortsnamens, einschließlich des Namens selbst."""
    folded = name.casefold()
    variants = {folded}
    variants.update(k for k, v in CITY_NAMES.items() if v.casefold() == folded)
    variants.update(k for k, rules in CITY_NAMES_BY_ZIP.items() for _, v in rules if v.casefold() == folded)
    return variants


def _redundant_tail(tail: str, cities: set[str], zip_code: str | None) -> bool:
    folded = tail.casefold()
    if folded in _COUNTRY or folded in cities:
        return True
    if zip_code and folded == zip_code:
        return True
    m = _ZIP_CITY_TAIL.fullmatch(tail)
    return bool(m and zip_code and m.group(1) == zip_code and m.group(2).casefold() in cities)


def clean_facility(facility: str | None, city: str | None = None, raw_city: str | None = None,
                   zip_code: str | None = None) -> str | None:
    """Zentrumsname wie im Register, ohne Registerreste und ohne am Ende wiederholte Orts-/PLZ-/Landesangabe;
    umschriebene Umlaute nur in kuratierten ganzen Wörtern zurückgeführt (``restore_facility_umlauts``)."""
    if facility is None:
        return None
    original = _clean_spaces(facility)
    name = original
    changed = True
    while changed:
        changed = False
        for pattern in _FACILITY_NOISE:
            stripped = pattern.sub("", name)
            if stripped != name and stripped.strip(" ,;/-–"):
                name, changed = stripped, True
    # Satzzeichen: kein Leerzeichen vor dem Komma, eines danach (außer zwischen Ziffern), leere Glieder weg.
    name = re.sub(r"\s+,", ",", name)
    name = re.sub(r",(?:\s*,)+", ",", name)
    name = re.sub(r"(?<!\d),(?=\S)|(?<=\d),(?=[^\d\s])", ", ", name)
    name = name.strip(" ,;/-–")
    cities: set[str] = set()
    for c in (city, raw_city):
        if c and c.strip():
            cities |= city_variants(_clean_spaces(c))
    zip_norm = normalize_zip(zip_code)
    while "," in name:
        head, tail = name.rsplit(",", 1)
        head = head.strip(" ,;/-–")
        if not head or not _redundant_tail(tail.strip(), cities, zip_norm):
            break
        name = head
    result = name or original
    return restore_facility_umlauts(result) if result else None


def normalize_site(site: dict, known_zips: dict[str, set[str]] | None = None) -> dict:
    """Anzeigefelder eines Zentrums vereinheitlichen (Ort, PLZ, Zentrumsname); übrige Felder unverändert.
    ``known_zips`` (``five_digit_zips_by_city``) bestätigt vierstellige PLZ über andere Zentren desselben Orts."""
    zip_code = normalize_zip(site.get("zip"))
    city = normalize_city(site.get("city"), zip_code, site.get("lat"), site.get("lon"))
    if city:
        zip_code = normalize_zip(zip_code, city, (known_zips or {}).get(city.casefold(), ()))
    facility = clean_facility(site.get("facility"), city=city, raw_city=site.get("city"), zip_code=zip_code)
    return {**site, "facility": facility, "city": city, "zip": zip_code}


def repair_site_zips(sites: Iterable[dict]) -> list[str]:
    """Vierstellige PLZ normalisierter Zentren (in place) um die führende Null ergänzen, wenn ein anderes Zentrum
    desselben Orts genau diese fünfstellige PLZ hat. Was danach nicht fünfstellig ist, wird ausgeblendet (zip = None)
    und erscheint nur als Hinweis in der Release-Ausgabe. Gibt Hinweise für die Release-Ausgabe zurück."""
    sites = list(sites)
    known = five_digit_zips_by_city(sites)
    unresolved: dict[tuple[str, str], int] = {}
    for s in sites:
        z = s.get("zip")
        if not z or _FIVE_DIGITS.fullmatch(z):
            continue
        city = s.get("city") or ""
        fixed = normalize_zip(z, city, known.get(city.casefold(), ()))
        if fixed and not _FIVE_DIGITS.fullmatch(fixed):
            unresolved[(city, fixed)] = unresolved.get((city, fixed), 0) + 1
            fixed = None  # eine geratene oder verstümmelte PLZ wäre irreführender als keine
        s["zip"] = fixed
    return [f"{city or 'ohne Ort'}: PLZ „{z}“ nicht fünfstellig und nicht bestätigt – ausgeblendet, "
            f"nicht in der Ortsliste ({_centres(n)})" for (city, z), n in sorted(unresolved.items())]


# --------------------------------------------------------------------------- Koordinaten


def _near_reference(city: str, lat: float, lon: float) -> bool:
    return any(haversine_km(lat, lon, rlat, rlon) <= PLAUSIBLE_KM for rlat, rlon in REFERENCE_POINTS[city])


def is_plausible(city: str | None, lat: float | None, lon: float | None) -> bool:
    """False nur, wenn es für den (normalisierten) Ort einen Referenzpunkt gibt und die Koordinate weit davon liegt."""
    if lat is None or lon is None or city not in REFERENCE_POINTS:
        return True
    return _near_reference(city, lat, lon)


def _mean(points: list[tuple[float, float]], digits: int) -> tuple[float, float]:
    return (round(sum(p[0] for p in points) / len(points), digits), round(sum(p[1] for p in points) / len(points), digits))


def repair_site_coordinates(sites: Iterable[dict]) -> list[str]:
    """Unplausible Registerkoordinaten (normalisierte Zentren, in place) durch den Mittelwert der plausiblen
    Registerkoordinaten desselben Orts ersetzen; gibt es keine, Koordinaten entfernen. Fehlende Koordinaten bleiben
    fehlend. Gibt Hinweise für die Release-Ausgabe zurück."""
    sites = list(sites)
    good: dict[str, list[tuple[float, float]]] = {}
    bad: list[dict] = []
    for s in sites:
        if s.get("lat") is None or s.get("lon") is None or not s.get("city"):
            continue
        if is_plausible(s["city"], s["lat"], s["lon"]):
            good.setdefault(s["city"], []).append((s["lat"], s["lon"]))
        else:
            bad.append(s)
    changes: dict[tuple, int] = {}
    for s in bad:
        old = (s["lat"], s["lon"])
        new = _mean(good[s["city"]], 5) if good.get(s["city"]) else (None, None)
        s["lat"], s["lon"] = new
        changes[(s["city"], old, new)] = changes.get((s["city"], old, new), 0) + 1
    notes = []
    for (city, old, new), n in sorted(changes.items(), key=lambda kv: (kv[0][0], str(kv[0][1]))):
        target = f"ersetzt durch {new[0]}, {new[1]}" if new[0] is not None else "entfernt (keine plausible Angabe)"
        notes.append(f"{city}: Registerkoordinate {old[0]}, {old[1]} liegt nicht am Ort – {target} ({_centres(n)})")
    return notes


def places_from_sites(sites: Iterable[dict], notes: list[str] | None = None) -> list[dict]:
    """Ortsliste: ein Eintrag je normalisiertem Ort mit mittlerer Koordinate der plausiblen Zentrumskoordinaten und
    allen fünfstelligen PLZ der Zentren dieses Orts (nicht bestätigte vierstellige fehlen, siehe ``normalize_zip``;
    über ein anderes Zentrum bestätigte sind ohnehin enthalten). Ein Ort ohne plausible Koordinate fehlt. Orte, deren Koordinaten
    sich ohne Referenzpunkt widersprechen, werden ausgelassen (mit Hinweis), statt eine erfundene Mitte zu
    veröffentlichen."""
    acc: dict[str, dict] = {}
    for raw in sites:
        s = normalize_site(raw)
        name, lat, lon = s.get("city"), s.get("lat"), s.get("lon")
        if not name:
            continue
        a = acc.setdefault(name.casefold(), {"name": name, "points": [], "zips": set()})
        if lat is not None and lon is not None and is_plausible(name, lat, lon):
            a["points"].append((lat, lon))
        if _FIVE_DIGITS.fullmatch(s.get("zip") or ""):
            a["zips"].add(s["zip"])
    out = []
    for a in acc.values():
        if not a["points"]:
            continue
        lat, lon = _mean(a["points"], 4)
        spread = max(haversine_km(lat, lon, p[0], p[1]) for p in a["points"])
        if spread > PLAUSIBLE_KM:
            if notes is not None:
                notes.append(f"{a['name']}: Zentrumskoordinaten liegen bis {spread:.0f} km auseinander – nicht in der Ortsliste")
            continue
        out.append({"name": a["name"], "lat": lat, "lon": lon, "zips": sorted(a["zips"])})
    return sorted(out, key=lambda p: p["name"].casefold())
