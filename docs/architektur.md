# Studienfinder – Architektur (Stufe 1)

Stand: 04.12.2026 · Status: Entwurf, validiert durch den Pipeline-Prototyp in `backend/`

## 1. Leitprinzip

> **Das Patientenprofil verlässt nie das Gerät.**

Gesundheitsdaten sind besondere Kategorien nach DSGVO Art. 9. Statt sie zu schützen, während wir sie verarbeiten, verarbeiten wir sie gar nicht:

- Das **Backend** kennt nur öffentliche Studiendaten. Es lädt die Register, dedupliziert und lässt die Freitext-Kriterien jeder Studie **einmal** von einem LLM in maschinenprüfbare Regeln übersetzen.
- Die **App** lädt den *vollständigen* Regelkatalog (alle sichtbaren Studien) und prüft ihn lokal gegen das verschlüsselt gespeicherte Profil.
- Der Download ist für alle Nutzer identisch, also verrät nicht einmal die Anfrage etwas über die Erkrankung. Ein gefilterter Download („nur Onkologie“) würde genau das tun.

```
 Register (öffentlich)             Backend (EU, ohne Nutzerdaten)                     iPhone
 ┌──────────────────┐   nightly   ┌──────────────────────────────────────┐  HTTPS   ┌──────────────────────────┐
 │ ClinicalTrials.gov│──────────▶│ Ingest → Normalisierung → Dedup       │  GET     │ Regelkatalog (Cache)     │
 │ EU CTIS           │──────────▶│ → Diff (criteria_hash)                │────────▶│ + Profil (verschlüsselt) │
 │ DRKS / WHO ICTRP  │─ ─ ─ ─ ─ ▶│ → LLM-Strukturierung (nur Änderungen) │ statisch │ → Matching (offline)     │
 └──────────────────┘            │ → Validierung → Regelpaket + Manifest │  (CDN)   │ → Erklärung, Karte,      │
                                  └──────────────────────────────────────┘          │   Kontakt-Vorlage         │
                                     Claude API: nur öffentliche Texte              └──────────────────────────┘
```

Es gibt **keinen** Endpunkt, der Nutzerdaten annimmt. Das Backend ist eine Batch-Pipeline, die statische Dateien veröffentlicht.

## 2. Datenquellen und Ingest

| Quelle | Zugang | Umfang (04.12.2026) | Rolle |
|---|---|---|---|
| **ClinicalTrials.gov** API v2 | offiziell, JSON, kein Key | 2.879 rekrutierende Studien mit Standort DE | Primärquelle Stufe 1 (implementiert) |
| **EU CTIS** | `POST /ctis-public-api/search`, **inoffiziell** | 4.335 Studien mit DE (alle Status) | Stufe 2; wichtig für EU-Industriestudien |
| **DRKS** | keine API, JSF-Formular mit CSV/WHO-XML-Export | unbekannt | Stufe 2/3; viele akademische DE-Studien nur dort |

**ClinicalTrials.gov (implementiert, `backend/studienfinder/ingest/ctgov.py`).** Die Abfrage lautet `query.locn=Germany&filter.overallStatus=RECRUITING`, mit `pageSize=1000`, also 3 Seiten in rund 7 s. Rohdaten werden unverändert und mit Datum abgelegt (`data/raw/ctgov/<datum>/`). So bleibt jede Normalisierung reproduzierbar, ohne neu zu laden.

- **Status pro Standort statt Gesamtstatus.** Von 2.879 Studien mit Gesamtstatus RECRUITING haben nur **2.586** mindestens ein deutsches Zentrum mit Status `RECRUITING`. Die übrigen **293 (10 %)** würden mit dem Gesamtstatus fälschlich angezeigt. Davon sind 212 in Deutschland „noch nicht rekrutierend“; die App kann sie später als „bald“ markieren.
- Unter den deutschen Zentren (15.916, davon 99 % mit Geokoordinaten) sind 12.347 rekrutierend, 2.103 noch nicht rekrutierend, 417 zurückgezogen, 557 aktiv ohne Rekrutierung usw. Für Karte und Kontakt-Vorlage zählen nur rekrutierende Zentren.
- **Normalisiertes Format:** Registernummern, Titel, Studientyp und Phase, Bedingungen mit MeSH-Begriffen, Interventionen, Sponsor, Kriterientext samt `criteria_hash` (SHA-256-Präfix), strukturierte Felder (Alter, Geschlecht), deutsche Zentren mit Status, Geo und Kontakt, Flag `visible`.
- **Ablage:** SQLite im Prototyp (`trials`, `registry_ids`, `sites`, `ingest_runs`), 1:1 übertragbar auf PostgreSQL. Snapshot-Semantik: Was nicht mehr rekrutiert, fällt beim nächsten Lauf heraus.
- **Strukturierung nur bei Änderung:** Ändert sich `criteria_hash` nicht, wird das vorhandene Regelpaket wiederverwendet. Neu strukturiert werden nur neue oder geänderte Kriterientexte, schätzungsweise wenige Prozent pro Woche.

Die Kriterientexte sind im Median 1.257 Zeichen lang, das 90-%-Quantil liegt bei 4.860 und das Maximum bei 20.071 Zeichen. 35 % der Studien sind Beobachtungsstudien. Für Patienten sind sie oft relevant (Register, Kohorten), haben aber vage Kriterien.

**EU CTIS (Stufe 2).**
- Die Schnittstelle ist undokumentiert, kann sich jederzeit ändern und hat keine Nutzungszusage. Daher gehört sie in einen eigenen Adapter mit Contract-Tests und Alarm bei Schemaänderung.
- Der Status wird pro Mitgliedstaat geführt, also gibt es einen deutschen Status. Kriterien liegen als Liste vor, nicht als Fließtext (leichteres Splitten). Standorte haben keine Geokoordinaten; die Geocodierung erfolgt über eine PLZ-Tabelle.

**DRKS (Konzept).** Es gibt drei Wege:
1. **WHO ICTRP** als Sekundärquelle. ICTRP aggregiert DRKS und EU-Register; Verfügbarkeit und Lizenz des Exports sind zu prüfen.
2. Automatisierter CSV/XML-Export über das JSF-Formular. Das ist fragil; vorher Nutzungsbedingungen klären.
3. Direkte Anfrage beim BfArM, das das DRKS betreibt, nach einem Datenzugang.

DRKS-Kriterien sind oft deutsch. Das LLM verarbeitet beides; das Regelformat bleibt sprachneutral codiert.

## 3. Deduplizierung über Register hinweg

Dieselbe Studie steht oft in mehreren Registern. Schlüssel sind die **Sekundär-IDs**:

| Typ | Format | Erkennung (`backend/studienfinder/ids.py`) |
|---|---|---|
| NCT | `NCT` + 8 Ziffern | Regex |
| EU CT (CTIS) | `JJJJ-5NNNNN-NN-00` | Regex; mittlere Gruppe beginnt mit 5, Jahr ≥ 2022; fehlendes `-00` wird ergänzt |
| EudraCT | `JJJJ-NNNNNN-NN` | Regex (Vorgänger von CTIS) |
| DRKS | `DRKS` + 8 Ziffern | Regex, führende Nullen normalisiert |
| WHO UTN | `U1111-NNNN-NNNN` | Regex |

**Dem Typfeld wird nicht vertraut, nur dem Format.** Dieselbe EU-CT-Nummer steht in ClinicalTrials.gov mal als `CTIS`, mal als `REGISTRY` oder `OTHER`, mal mit, mal ohne Suffix. Im aktuellen Bestand tragen 824 Studien eine EU-CT-Nummer, 109 eine EudraCT- und 28 eine DRKS-Nummer.

**Verfahren:**
1. Alle Registernummern normalisieren; die Tabelle `registry_ids` (Typ, Wert, Studie) ist der Index.
2. Cluster per Union-Find über gemeinsame IDs bilden. Jeder Cluster bekommt eine stabile interne ID, die die App als Schlüssel sieht.
3. **Eine gemeinsame ID heißt nicht automatisch „identisch“.** Im Bestand zeigen zwei EU-CT-Nummern auf je zwei NCT-Einträge: ein Masterprotokoll mit Substudie (Lilly, ALS) und zwei Schwesterstudien desselben Sponsors (Azafaros). Daher gilt:
   - Gleiche NCT- oder DRKS-Nummer über Register hinweg wird verschmolzen.
   - Eine EU-CT-Nummer, die auf mehrere NCT-Einträge zeigt, ergibt *verwandte* Studien und wird nicht verschmolzen.
4. **Zusammenführen der Felder:**
   - Status je deutschem Zentrum: jüngste Aktualisierung gewinnt.
   - Kriterientext: aus dem Register mit der jüngsten Änderung.
   - Konflikte (z. B. CTIS „beendet“, CT.gov „rekrutierend“) werden konservativ aufgelöst: im Zweifel als „Status unklar“ markieren statt anzeigen.
5. Einträge ohne Querverweis: unscharfer Abgleich (Titelähnlichkeit, Sponsor, Phase, Intervention). Kandidaten nur zur manuellen Prüfung, nie automatisch verschmelzen.

## 4. Das Kriterien-Schema (Regelformat v0.1.0)

Quelle der Wahrheit: `backend/studienfinder/rules_schema.py`. Daraus wird das JSON-Schema `schema/criteria-rules.schema.json` erzeugt. Es ist die Vorlage für die Swift-Codable-Typen und prüft jedes Regelpaket vor der Veröffentlichung. Das LLM füllt ein eigenes, flacheres **Transportformat** aus (siehe 4.1).

### 4.1 Aufbau

```
Regelpaket (pro Studie)
 ├─ schema_version, nct_id, criteria_hash, generator{model, effort, generated_at}
 └─ criteria[]                    ← ein Kriterium = ein Spiegelstrich im Register
     ├─ id (I1…, E1…, S1/S2 = aus Registerfeldern)   type: inclusion | exclusion
     ├─ cohort (null = alle)      original_text (wortgetreu)   summary_de (laienverständlich)
     ├─ category                  confidence: high | medium | low
     ├─ formalizability: full | partial | none
     ├─ logic: all | any          remainder_logic: and | or   (nur bei partial)
     ├─ not_formalized_reason     patient_question_de (Selbstauskunft)
     └─ conditions[]              ← atomare, prüfbare Aussagen (eine Ebene, nicht rekursiv)
```

**Bewusst flach:** Ein Kriterium enthält Bedingungen, die mit `all` oder `any` verknüpft sind, aber keine tieferen Bäume. Das hat zwei Gründe. Structured Outputs unterstützt keine rekursiven Schemas. Und die Einheit, die der Patient versteht, ist der Spiegelstrich („11 von 13 Kriterien erfüllt“). Was tiefer verschachtelt ist, wird auf mehrere Kriterien verteilt oder als `partial` markiert.

**Transportformat vs. Regelformat.** Structured Outputs übersetzt das Schema in eine Grammatik, und die hat harte Grenzen: höchstens 16 Felder mit Union-Typ (`anyOf` oder nullable) und eine interne Größengrenze. Das typisierte Regelformat (zehn Bedingungsarten als `anyOf`, viele nullable Felder) scheitert daran mit „compiled grammar is too large“. Deshalb gibt es zwei Formate:
- **Transport (LLM):** ein einziges flaches Bedingungsobjekt mit *allen* Feldern aller Arten, ohne jede Union. Leere Werte sind `""`, `"none"` oder `[]`, Schwellen eine Liste `[wert]` bzw. `[von, bis]`. Das Schema kompiliert sicher (geprüft mit einer Minimalanfrage), kostet aber rund 8.900 Tokens System-Prompt plus Schema, die gecacht werden.
- **Regel (App):** typisiert und mit `null`. `from_transport()` wandelt um, danach prüft `validate_rule_set()` gegen das kanonische Schema. Was nicht umwandelbar ist (z. B. `between` mit nur einer Zahl), landet als Befund im Ergebnis statt stillschweigend im Paket.

Die App sieht das Transportformat nie. Ändern sich die Grammatik-Limits, kann das LLM-Format nachziehen, ohne dass sich das Regelformat ändert.

**Bedingungen beschreiben den Text, nicht das Ergebnis.** Bei Ausschlusskriterien wird nicht invertiert. „Aktive Hirnmetastasen“ (Ausschluss) wird zur Bedingung *Hirnmetastasen, aktiv*; die Engine kehrt um. `negated` steht nur, wo der Text selbst verneint („keine vorherige systemische Therapie“). So muss das LLM keine doppelten Verneinungen auflösen, die häufigste Fehlerquelle.

### 4.2 Bedingungsarten und Codierung

| `kind` | Inhalt | Codierung |
|---|---|---|
| `age`, `sex` | Alter (Vergleich, Einheit), Geschlecht | – (zusätzlich deterministisch aus Registerfeldern als S1/S2) |
| `condition` | Diagnose/Komorbidität, `clinical_status` active/any/resolved, Zeitfenster | **ICD-10-GM** (hierarchisch, Bereiche wie `C00-C97`), **ICD-O-3-M** (Histologie), **ORPHA** (seltene Erkrankungen), **SNOMED CT** (nur wenn sicher) |
| `stage` | Stadium mit System (UICC/AJCC, TNM, FIGO, Ann Arbor, ISS …) und zulässigen Werten | Systemwerte (`IIIB`, `M1`) |
| `disease_status` | metastasiert, lokal fortgeschritten, rezidiviert, refraktär, messbar (RECIST) … | Enum |
| `biomarker` | Marker + Befund (positiv/mutiert/Wildtyp/amplifiziert/low …), Variante, Schwelle | **HGNC**-Gensymbole für Genveränderungen; ER/PR/HR/HER2/PD-L1 für Rezeptor-/Proteinstatus, *bewusst getrennt* (ER-positiv ≠ ESR1-Mutation) |
| `observation` | Labor, Vitalwerte, Messungen; Vergleich, Schwelle, Einheit; Vielfache der Normgrenze `xULN`/`xLLN` | **Analyt-Schlüssel** aus festem Katalog (45 Analyte) + **LOINC** + **UCUM**-Einheit |
| `score` | ECOG, Karnofsky, NYHA, ALSFRS-R, EDSS, MMSE … | Enum der Skala |
| `therapy` | Therapieklasse (hierarchisch), Wirkstoffe (INN), Timing prior/current, Zeitfenster, Anzahl Linien, Ansprechen (Progress unter …) | **ATC** (Präfix-Hierarchie, Version ab 2024) |
| `reproductive_status` | schwanger, stillend, gebärfähig, postmenopausal | Enum |

- **Zeitbezüge:** `time_window {relation: within_past | more_than_ago, amount, unit, reference}`. „Innerhalb der letzten 6 Monate“ wird `within_past 6 months`. „Mindestens 4 Wochen seit letzter Chemotherapie“ wird `more_than_ago 4 weeks`, mit Auswasch-Semantik: Das ist auch erfüllt, wenn nie eine Chemotherapie gegeben wurde. Bei `timing: current` bedeutet dasselbe Fenster dagegen Mindestdauer („stabile Riluzol-Dosis seit ≥ 4 Wochen“): Die laufende Therapie muss vor dem Fenster begonnen haben.
- **Schwellenwerte:** Vergleichsoperatoren `lt le gt ge eq between`. Die Engine rechnet in die kanonische Einheit je Analyt um (z. B. Hb mmol/L → g/dL, Kreatinin µmol/L → mg/dL, Thrombozyten /µL → 10⁹/L, HbA1c mmol/mol → %).
- **Kontrollierte Vokabulare statt Freitext:** Für Analyte, Therapieklassen, Skalen und Status wählt das LLM aus Enums. Das macht das Matching robust: Ob das LLM für Hämoglobin LOINC 718-7 oder 30313-1 wählt, ist egal, der Schlüssel `hemoglobin` ist eindeutig.

### 4.3 Was sich nicht formalisieren lässt und wie wir damit umgehen

- **`none`**, z. B.:
  - Einwilligung und Bereitschaft, Verhütung, Protokolltreue
  - Prüfarzt-Einschätzung, Lebenserwartung
  - „angemessene Organfunktion“ ohne Zahlen, „klinisch relevante“ Erkrankung
  - Laborwerte „wie im Protokoll definiert“

  Diese Kriterien werden immer als „klärt das Studienzentrum“ angezeigt.
- **`partial`** mit `remainder_logic`: Ein prüfbarer Kern plus ein Rest, der mit UND oder ODER verknüpft ist.
  - Beispiel UND: „Aktive Infektion, die i.v.-Antibiotika erfordert“. Der Kern ist notwendig, aber nicht hinreichend.
  - Beispiel ODER: „Schwere Herzerkrankung, z. B. Infarkt < 6 Monate, NYHA III/IV *oder andere*“. Der Kern ist hinreichend, aber nicht notwendig.

  Nur so kann die Engine aus einem Teilergebnis korrekt schließen: Kern nein bei UND heißt sicher nein; Kern ja bei ODER heißt sicher ja; alles andere ist offen.
- **Selbstauskunft:** Kann der Patient einen Aspekt selbst beantworten („Können Sie Tabletten schlucken?“), erzeugt das LLM eine Ja/Nein-Frage. Die App macht daraus eine Checkliste je Studie.
- **Grenzen des Formats v0.1:**
  - Mehrstufige Verschachtelung
  - Rechenregeln wie ALSFRS-R-Verlust pro Monat oder Cockcroft-Gault
  - Pharmakologische Eigenschaften („starke CYP3A4-Inhibitoren“), weil ATC das nicht abbildet. Lösung in Stufe 2: Wirkstofflisten pro Eigenschaft im Backend.
  - Kohortenstrukturen werden nur einstufig abgebildet (`cohort` = Name). In der Praxis entstehen dadurch Pseudo-Kohorten („All cohorts except 2f“). v0.2 braucht einen Kohortenkatalog pro Studie, auf den Kriterien per ID verweisen.
  - Therapieklassen sind teils zu grob („TKI“ ⊂ `targeted_therapy` trifft auch CDK4/6-Hemmer). v0.2 fordert für engere Gruppen Wirkstoffe oder ATC-Ebene 4 und unterscheidet vollständige Wirkstofflisten von Beispielen.

### 4.4 Qualitätssicherung der LLM-Ausgabe

- **Vorab:** Structured Output (garantiert schema-gültiges JSON) und System-Prompt mit Konventionen und Beispielen.
- **Automatisch danach:**
  - Plausibilitätsprüfung: ICD-10-, ATC- und ORPHA-Format, **LOINC-Prüfziffer**, LOINC passt zum Analyt
  - Wortgetreue von `original_text` gegen die Quelle (fängt erfundene Kriterien)
  - Abdeckung aller Spiegelstriche (fängt vergessene Kriterien)
- **Stichprobenprüfung (Stufe 1):** Prüfbögen mit Quelltext und Regeln nebeneinander (`evaluate` erzeugt sie), Urteil pro Kriterium nach fester Rubrik (`backend/data/evaluation/manual-review-rubric.md`): korrekt, kleiner Fehler oder großer Fehler (falsches *sicheres* Ergebnis). Ergebnisse stehen im Ergebnisbericht.
- **Später (Stufe 2):**
  - Die geprüften Studien werden zum Eval-Set. Jede Prompt-, Schema- oder Modelländerung läuft dagegen.
  - Codes gegen die amtlichen Kataloge prüfen (ICD-10-GM, Alpha-ID, ORPHA, LOINC, ATC)
  - Kriterien mit `confidence: low` und teilweise formalisierte Diagnosekriterien in eine Review-Warteschlange für medizinisches Fachpersonal

## 5. Patientenprofil auf dem Gerät

**Speicherung:** FHIR-R4-Ressourcen in einem lokalen Bundle. So ist ein späterer Import aus ePA oder Labor-Apps ohne Formatbruch möglich. Für das Matching wird daraus eine flache **Matching-Sicht** abgeleitet; das ist das Format der Testprofile in `backend/fixtures/patients/`.

| Profilteil | FHIR-Ressource | Matching-Sicht |
|---|---|---|
| Alter, Geschlecht | `Patient.birthDate`, `gender` | `birth_date`, `sex` |
| Diagnosen inkl. ausdrücklich verneinter | `Condition` (code, clinicalStatus, **verificationStatus = refuted**, onset, stage) | `conditions[]` mit ICD-10-GM (+ ICD-O-3, ORPHA, SNOMED-Vorfahren), `stages[]`, `disease_status{}` |
| Biomarker | `Observation` (Genomics-Profil) | `biomarkers[]` (Marker, Befund, Variante, Wert) |
| Laborwerte/Vitalwerte | `Observation` (LOINC, valueQuantity, **referenceRange**, effectiveDateTime) | `observations[]` inkl. `ref_low/ref_high` (für ×ONG-Vergleiche) |
| Leistungsstatus/Scores | `Observation` (z. B. LOINC 89247-1 ECOG) | `scores[]` |
| Vortherapien | `MedicationStatement`, `Procedure` (+ Linie, Setting, Ansprechen als Extension) | `therapies[]` mit Klassen, INN, ATC, Zeitraum |
| Schwangerschaft/Menopause | `Observation` | `reproductive{}` |
| Vollständigkeit | App-spezifisch | `completeness{conditions, therapies}` |
| Wohnort | nur PLZ-Schwerpunkt aus mitgelieferter Tabelle | `home{lat, lon}` |

- **Erfassung:**
  - Diagnosesuche über laienverständliche deutsche Begriffe (**Alpha-ID** zu ICD-10-GM), dazu Stadium und Biomarker als geführte Formulare je Erkrankung.
  - Laborwerte manuell oder per Foto des Befunds mit **On-Device-OCR** (Vision-Framework).
  - HealthKit nur für Alter, Geschlecht, Größe und Gewicht. Klinische Befunde (Health Records) gibt es in Deutschland nicht. Die ePA ist für Dritt-Apps derzeit nicht als Schnittstelle offen; das bleibt eine spätere Option.
- **Schutz:**
  - Datei-Schutzklasse *Complete*, Schlüssel im Keychain, App-Sperre per Face ID
  - vom iCloud-Backup ausgeschlossen (verschlüsseltes Export-Backup nur auf Wunsch)
  - keine Analytics- oder Crash-SDKs von Drittanbietern

## 6. Matching auf dem Gerät

Referenzimplementierung: `backend/studienfinder/matching/engine.py`. Reine Funktionen, später 1:1 als Swift-Paket `StudienfinderCore`.

1. **Dreiwertige Logik (Kleene):** `erfüllt` / `nicht erfüllt` / `unbekannt`.
   - UND: ein Nein ergibt Nein; alle Ja ergeben Ja; sonst unbekannt.
   - ODER entsprechend; NICHT(unbekannt) bleibt unbekannt.
   - Ausschlusskriterium: erfüllt = NICHT(Bedingungen).
   - `partial`: Kern ∧ unbekannt (UND-Rest) bzw. Kern ∨ unbekannt (ODER-Rest).
   - `none`: unbekannt.
2. **Offene vs. geschlossene Welt.** Fehlt eine Diagnose oder Therapie im Profil, gilt sie nur als „nicht vorhanden“, wenn der Patient den Abschnitt als vollständig bestätigt hat. Sonst wäre jedes Ausschlusskriterium „unbekannt“, und das Matching wäre nutzlos. Solche Schlüsse werden als *angenommen* markiert. Wichtige Ausschlüsse (Hirnmetastasen, HIV, Hepatitis, Schwangerschaft) fragt die App ausdrücklich ab und speichert sie als verneinte Diagnosen (`refuted`), also als belegtes Nein.
3. **Terminologie-Abgleich:**
   - ICD-10-GM hierarchisch per Präfix und Bereich, ORPHA exakt.
   - SNOMED CT nur über vorab im Backend berechnete Hierarchien. Ohne sie zählt nur ein exakter Treffer als positiver Beleg.
   - Histologie (ICD-O-3) ist eine eigene Achse und wird mit UND verknüpft.
   - „Anderes Malignom“: Steht ein breiter Tumorbereich (z. B. `C00-C97`) in einem Kriterium, das nicht die Grunderkrankung beschreibt, zählen die eigene Primärdiagnose und ihre Metastasen (C77–C79) nicht mit. Sonst schlösse fast jede Onkologie-Studie ihre eigenen Zielpatienten aus.
   - ATC per Präfix. Therapieklassen hierarchisch: Checkpoint-Inhibitor ⊂ Immuntherapie ⊂ systemische Tumortherapie; ATC L01FF wird zur Klasse Checkpoint-Inhibitor.
   - Nennt ein Kriterium Wirkstoffe oder ATC-Codes und keiner trifft, ist ein bloßer Klassentreffer nur *unbekannt*. Sonst wäre Ribociclib („zielgerichtet“) ein „PARP-Hemmer“. Dasselbe gilt für nicht codierte Eingriffe: „Magenbypass“ und „Brust-OP“ sind beide `surgery`. Nur generische Angaben wie „größere Operation“ zählen jede OP. Das Zeitfenster wird vorher angewandt, eine OP von 2019 erfüllt „OP in den letzten 4 Wochen“ also sicher nicht.
   - Variantenklassen: „aktivierende/sensitivierende EGFR-Mutation“ wird über kleine Tabellen aufgelöst (Exon-19-Deletion und L858R sind aktivierend). Was nicht gelistet ist, bleibt *unbekannt*, statt wörtlich verglichen und verneint zu werden.
   - Konkrete Varianten: Ein *Nein* gibt es nur, wenn beide Seiten in einer erkannten Schreibweise stehen (Austausch wie L858R oder G719X mit X = beliebig, Deletion/Insertion wie E746_A750del, Exon-Ereignis wie „exon 19 deletion“; für EGFR werden Deletionen/Insertionen über die Exon-Grenzen zugeordnet). Freitext, „Andere Mutation“, cDNA-Angaben, Verneinungen („without T790M“) und eine geforderte Herkunft (Keimbahn/somatisch), die das Profil nicht nennt, bleiben *unbekannt*.
   - HER2-low gilt nicht als HER2-positiv, wohl aber als HER2-negativ (ASCO/CAP).
   - ECOG ↔ Karnofsky über Intervall-Abbildung (ECOG 1 ≙ KPS 70–80). „KPS ≥ 80“ bei ECOG 1 ist daher *unbekannt*, nicht *nein*.
4. **Veraltete Werte:** Labor- und Score-Werte, die älter als 180 Tage sind, zählen als unbekannt („bitte aktualisieren“).
5. **Kohorten:** Die gemeinsamen Kriterien werden mit der *besten* Kohorte kombiniert (wenigste Nein, dann wenigste Unbekannt).
6. **Relevanz und Status je Studie:**
   - **nicht relevant**, wird ausgeblendet:
     - Der prüfbare Kern eines Einschlusskriteriums der Kategorie Grunderkrankung ist verneint. Das gilt auch, wenn ein nicht prüfbarer Rest („Verdacht auf …“) das Kriterium formal offen ließe.
     - Oder der **Krankheitsbereich** passt nicht. Die Studie bringt MeSH-Oberbegriffe aus dem Register mit (z. B. *Neoplasms*, *Nervous System Diseases*), das Profil ICD-10-Kapitel seiner aktiven Diagnosen. Haben beide keinen Bereich gemeinsam, ist die Studie nicht relevant. Ist eine Seite unbekannt, wird nicht gefiltert. Ohne diesen Vorfilter sah ein ALS-Patient ein Koronar-Register und eine Peritonealkarzinose-Studie, weil deren Kriterien die Erkrankung nicht prüfbar festlegen.
   - **Kohorten** zählen nur, wenn sie die Grunderkrankung festlegen, sofern die gemeinsamen Kriterien das nicht tun. Sonst gewinnt eine „Kohorte“, die bloß eine Altersgrenze ändert.
   - **nicht passend**: Ein anderes Kriterium ist nicht erfüllt. Die Studie wird mit Grund angezeigt, z. B. „Thrombozyten zu niedrig“.
   - **möglicherweise passend**: kein Nein, aber offene Punkte.
   - **passend**: alles erfüllt (selten, weil fast jede Studie nicht formalisierbare Kriterien hat). Nie bei leerer oder unlesbarer Kriterienliste: Dann ist die Studie „möglicherweise passend“ mit dem Hinweis „Kriterien der Studie nicht automatisch prüfbar“. Ein Kriterium ohne Bedingungen gilt als nicht formalisierbar.
7. **Ranking:** Status, dann *Diagnose bestätigt* (eine Grunderkrankungs-Regel trifft das Profil positiv), dann Anteil erfüllter Kriterien, dann Entfernung zum nächsten *rekrutierenden* Zentrum (Haversine, auf dem Gerät). Ohne die zweite Stufe stünde ein Register mit „1 von 2 Kriterien“ vor einer passenden Therapiestudie mit „5 von 11“.
8. **Erklärung:** „Sie erfüllen 11 von 13 Kriterien; offen: ECOG-Status, HbA1c < 8 %.“ Offene Punkte werden getrennt nach
   - *fehlende Angaben*: Der Patient kann sie ergänzen; die App zeigt das konkrete Feld.
   - *klärt das Studienzentrum*: nicht formalisierbar.
   - *Selbstauskunft*: Ja/Nein-Fragen.

**Aufwand:** Bei rund 2.600 Studien mit je etwa 20 Kriterien ergeben sich ~50.000 Bedingungsprüfungen, auf einem iPhone weit unter einer Sekunde. Gemessen: Ein Regelpaket ist im Mittel 13,9 KB groß (gzip 3,5 KB, maximal 9 KB). Hochgerechnet auf die 2.586 sichtbaren Studien ergibt das rund **5,3 MB** komprimiert. Das ist als Erstdownload unkritisch, danach kommen nur Änderungen. Aktualisiert wird per Manifest mit Versionen und Hashes, die App lädt nur geänderte Pakete.

**Kontakt-Vorlage:** Sie wird auf dem Gerät erzeugt. Der Patient wählt selbst, welche Angaben hineinkommen, und versendet sie über seine eigene Mail-App. Das Backend sieht davon nichts.

## 7. Stack und Hosting

| Baustein | Wahl | Begründung |
|---|---|---|
| Pipeline | **Python 3.12+**, `httpx`, `anthropic`-SDK, `jsonschema`; Orchestrierung als nächtlicher Job (systemd-Timer oder GitHub Actions) | Datenverarbeitung, LLM-SDK und Prototyp in einer Sprache; kein Server-Framework nötig, da kein Nutzer-API |
| Datenhaltung Backend | **PostgreSQL** (Prototyp: SQLite, gleiches Schema) | Versionierung der Regelpakete, Review-Status, Terminologie-Tabellen, JSONB |
| LLM | **Claude Opus 5.5** (`claude-opus-5-5`), Structured Outputs, gecachter System-Prompt, server-seitiger Fallback bei Fehl-Ablehnungen; Vollbestand über **Batch API** (−50 %) | beste Extraktionsqualität; verarbeitet nur öffentliche Texte, also unkritisch nach DSGVO |
| Auslieferung | **statische Dateien**: Manifest + gzip-komprimierte Regelpakete in einem Object Storage mit CDN | keine Angriffsfläche für Nutzerdaten, praktisch unbegrenzt skalierbar, Cent-Beträge |
| iOS-App | **Swift 6, SwiftUI**, SwiftData oder GRDB mit Dateischutz, MapKit, CryptoKit/Keychain, LocalAuthentication, Vision (OCR) | rein native Bordmittel, keine Dritt-SDKs |
| Matching-Kern | Swift-Paket `StudienfinderCore` + **Konformitäts-Testsuite**: gleiche Fixtures, Regelpakete und erwartete Ergebnisse als JSON laufen in Python-CI und XCTest | stellt sicher, dass Referenz- und Geräte-Engine identisch entscheiden |
| Terminologien | ICD-10-GM und Alpha-ID (BfArM), ORPHAcodes (CC BY 4.0), LOINC (freie Lizenz, dt. Übersetzung), ATC (BfArM/WIdO), SNOMED CT (nationale Lizenz über BfArM) | amtliche deutsche Kataloge; Hierarchien und Teilmengen werden im Backend vorberechnet und mit der App ausgeliefert |

**Hosting-Empfehlung:**
- **Hetzner Cloud (Deutschland)**: kleine VM für Pipeline und PostgreSQL, ca. 10 € pro Monat.
- **Hetzner Object Storage** für die Regelpakete, ca. 5 € pro Monat. Optional davor ein EU-CDN (z. B. Bunny.net).
- Alles in der EU, auch wenn keine Nutzerdaten anfallen. Server-Logs (IP-Adressen beim Download) werden nach 7 Tagen gelöscht.
- Laufende Kosten ohne LLM liegen unter 30 € pro Monat.

## 8. Regulatorik

**Medizinprodukt (MDR 2017/745)?** Software ist ein Medizinprodukt, wenn ihre **Zweckbestimmung** medizinisch ist und sich auf einzelne Patienten bezieht (Diagnose, Prognose, Therapie …). Die Prüfschritte nach MDCG 2019-11 ergeben:

- Die App verarbeitet patientenindividuelle Daten über eine einfache Suche hinaus (Regelabgleich). Damit sind die ersten Prüfschritte bereits „ja“.
- Entscheidend ist daher der Zweck. Bleibt er **Informationsvermittlung**, ist die App **eher kein Medizinprodukt**. Gemeint ist: öffentlich zugängliche Studien anhand der Angaben des Nutzers vorsortieren und den Kontakt zum Zentrum erleichtern. Die Eignung stellt ausschließlich das Studienzentrum fest.
- Ein Restrisiko bleibt. Fiele die App unter die MDR, wäre sie nach Regel 11 mindestens Klasse IIa, mit Benannter Stelle, QMS und klinischer Bewertung.
- Empfehlung: die Zweckbestimmung früh schriftlich fixieren und eine **Abgrenzungsanfrage beim BfArM** (§ 6 MPDG) erwägen, bevor die App öffentlich wird.

**Vermeiden, weil es die Zweckbestimmung kippen kann:**
- Therapieempfehlungen oder Formulierungen wie „Diese Studie ist die beste Behandlung für Sie“, Aussagen zu Wirksamkeit oder Nutzen
- Ranking nach erwartetem Behandlungserfolg
- verbindliche Eignungsaussagen („Sie sind geeignet“). Stattdessen „möglicherweise passend“ und „das Zentrum prüft“.
- klinische Interpretation von Werten („Ihre Leberwerte sind zu hoch, Sie sollten …“)
- Ableiten von Diagnosen oder Prognosen aus Daten (auch nicht aus HealthKit)
- Dringlichkeitsaussagen

**Weitere Pflichten:**
- **Neutralität:** keine bezahlte Platzierung durch Sponsoren und keine Vermittlungsprämien. Das ist eine Frage der Glaubwürdigkeit; bei bezahlter Platzierung droht zudem eine Einordnung als Werbung für Prüfpräparate (HWG).
- **Haftungsklarheit:** sichtbare Hinweise, dass die Daten aus öffentlichen Registern stammen, maschinell aufbereitet und möglicherweise unvollständig sind.

**DSGVO:**
- Da Profil und Matching ausschließlich lokal laufen und der Anbieter keinen Zugriff hat, verarbeitet der Anbieter insoweit keine Gesundheitsdaten.
- Trotzdem gilt Privacy by Design (Art. 25): keine Drittanbieter-SDKs, Logs ohne Inhalte, Kontaktaufnahme über die Mail-App des Nutzers.
- Empfohlen sind eine freiwillige Datenschutz-Folgenabschätzung als Nachweis und eine klare Datenschutzerklärung.
- Lokales Speichern auf dem Gerät für den vom Nutzer gewünschten Dienst ist nach § 25 Abs. 2 TDDDG zulässig.

## 9. Risiken (Auswahl)

| Risiko | Gegenmaßnahme |
|---|---|
| Fehler in der Matching-Engine (wirken wie LLM-Fehler) | Konformitäts-Testsuite Python ↔ Swift, jede gefundene Fehlentscheidung wird ein Testfall (Stufe 1 fand zehn solche Fälle) |
| LLM-Fehlinterpretation führt zu falschem Ausschluss | konservative Prompt-Regeln, `partial`/`none` statt erfundener Struktur, Qualitätsmetriken, Review-Warteschlange; App zeigt „nicht passend“ immer mit Begründung und Originaltext |
| Halluzinierte Codes | amtliche Kataloge im Backend prüfen; ICD-10 hat Vorrang vor SNOMED, solange keine Hierarchie vorliegt |
| CTIS-Schnittstelle ändert sich oder wird gesperrt | eigener Adapter, Contract-Tests, CT.gov bleibt tragfähige Basis |
| DRKS-Lücke (akademische Studien) | ICTRP prüfen, BfArM anfragen, sonst kuratierter Import |
| Status veraltet | nächtlicher Ingest, Status pro Zentrum, Hinweis „Stand vom …“ |
| Einstufung als Medizinprodukt | Zweckbestimmung, Formulierungsleitfaden, Abgrenzungsanfrage |
| Profilerfassung zu aufwendig (Patienten kennen Codes nicht) | Alpha-ID-Suche, geführte Formulare je Erkrankung, Befund-OCR auf dem Gerät |
