# Studienfinder – Ergebnisbericht Stufe 1

Stand: 04.12.2026 · Grundlage: Prototyp in `backend/`, Architektur in [`docs/architektur.md`](architektur.md)

## Kurzfassung

- **Die Pipeline läuft durchgehend.** Der Ingest holt 2.879 rekrutierende CT.gov-Studien mit deutschem Standort. Davon bleiben 2.586 übrig, weil der Status pro Zentrum zählt (293 Studien rekrutieren in Deutschland gar nicht). 25 gemischte Studien sind per Claude Opus 5.5 strukturiert, ohne einen einzigen Fehlschlag. Die Matching-Engine ordnet drei fiktive Profile erklärbar ein.
- **Qualität:** Alle 394 Kriterien wurden manuell nach Rubrik geprüft. 81,5 % sind korrekt, 14,7 % ungenau, schlimmstenfalls unnötig „offen“. 3,8 % waren zunächst als *major* eingestuft, also mit falschem **sicheren** Ergebnis für einen plausiblen Patienten. Zwei unabhängige Gegenprüfer pro Befund bestätigen davon **8 (2,0 %)**, verteilt auf **7 von 25 Studien**. Kein Spiegelstrich wurde vergessen, kein Kriterium erfunden. Fast alle schweren Fehler entstehen an einer Stelle: Das LLM markiert ein Kriterium als „vollständig“, obwohl sein Code oder seine Therapieklasse breiter oder enger ist als der Text. Eine blinde Zweitbewertung von 8 Studien stimmt in 89,5 % der Urteile überein (κ = 0,65).
- **Formalisierbarkeit:** 39 % der Kriterien sind vollständig maschinenprüfbar, 37 % teilweise, 25 % gar nicht (Einwilligung, Prüfarzt-Urteil, „angemessene Organfunktion“). Die App wird also nie „passend“ sagen können, sondern „möglicherweise passend, offen sind …“. Das ist so gewollt.
- **Kosten:** im Mittel 0,23 $ pro Studie (Opus 5.5, effort high). Der Vollbestand kostet einmalig **≈ 520–600 $**, über die Batch API **≈ 260–300 $**. Laufend fallen nur Änderungen an, geschätzt 20–65 $ pro Monat.
- **Demo und Prüfung haben zehn Engine-Fehler aufgedeckt, alle behoben und mit Tests abgesichert.** Darunter „aktivierende EGFR-Mutation“ ohne Exon-19-Deletion, Ribociclib als „PARP-Hemmer“, ein Koronar-Register beim ALS-Patienten, ein ignoriertes Therapie-Setting (adjuvant ≠ metastasiert). Die Engine ist ebenso fehleranfällig wie das LLM und braucht dieselbe Testdisziplin.
- **Empfehlung Stufe 2:** Regelformat v0.2 (Kohortenkatalog, feinere Therapieklassen, Beispiel- vs. vollständige Wirkstofflisten). Danach Eval-Set aus den 25 geprüften Studien, damit Modell- und Prompt-Wahl messbar werden, dann der Vollbestand per Batch. Parallel dazu die Swift-Engine mit gemeinsamer Konformitäts-Testsuite.

## 1. Was steht

| Baustein | Ergebnis | Ort |
|---|---|---|
| Architektur | Datenquellen, Dedup, Regelformat, Profil, Matching, Stack, Hosting, Regulatorik | `docs/architektur.md` |
| CT.gov-Ingest | 2.879 Studien, 15.916 deutsche Zentren, Status pro Zentrum, Rohdaten mit Datum, SQLite | `backend/studienfinder/ingest/`, `store.py` |
| Dedup-Grundlage | Registernummern formatbasiert erkannt (NCT, EU CT, EudraCT, DRKS, UTN), Cluster per Union-Find | `backend/studienfinder/ids.py` |
| Regelformat v0.1.0 | JSON-Schema plus Validierung; union-freies Transportformat für das LLM | `schema/criteria-rules.schema.json`, `rules_schema.py` |
| LLM-Strukturierung | 25 Studien, 394 Kriterien, 0 Fehlschläge, 0 Fallbacks | `backend/data/structured/` |
| Qualitätsprüfung | automatische Metriken, 25 Prüfbögen, manuelle Prüfung durch 4 unabhängige Prüfer nach Rubrik, Gegenprüfung jedes *major*-Befunds durch 2 Skeptiker, blinde Zweitbewertung von 8 Studien | `backend/data/evaluation/` |
| Matching-Engine | dreiwertige Logik, Terminologie-Abgleich, Relevanzfilter, Ranking, 27 Tests | `backend/studienfinder/matching/`, `backend/tests/` |
| Demo | 3 fiktive Profile (NSCLC EGFR+, Mamma HR+/HER2-low gBRCA2, ALS) | `backend/data/evaluation/matching-demo*.md` |

**Unterwegs gelernt: Grammatik-Limit bei Structured Outputs.** Das typisierte Regelformat (zehn Bedingungsarten als `anyOf`, viele nullable Felder) lehnt die API mit „compiled grammar is too large“ ab. Dokumentiert sind höchstens 16 Felder mit Union-Typ. Die Lösung ist ein flaches Transportformat ohne Unions. Der Code wandelt es in das typisierte Regelformat um und validiert es. Die App sieht nur das Regelformat (Details in Architektur, Abschnitt 4.1).

## 2. Qualität der LLM-Strukturierung

### 2.1 Stichprobe und Vorgehen

25 rekrutierende Studien, geschichtet mit festem Seed:

| Schicht | Anzahl |
|---|---|
| NSCLC | 5 |
| Mammakarzinom | 4 |
| sonstige Onkologie | 4 |
| ALS | 3 |
| andere seltene Erkrankungen | 3 |
| Sonstige | 6 |

Die Kriterientexte sind im Mittel 2.453 Zeichen lang (Bestand: 2.082), zusammen 61.319 Zeichen.

- **Modell und Einstellungen:** Claude Opus 5.5, effort `high`, Structured Outputs, gecachter System-Prompt (8.884 Tokens inklusive Schema), server-seitiger Fallback.
- **Automatisch geprüft:** Schema und Plausibilität, Wortgetreue des Originaltexts, Abdeckung der Spiegelstriche, Code-Formate, LOINC-Prüfziffer.
- **Manuell geprüft:** alle 394 LLM-Kriterien in 4 Batches. Jeder Batch ging an einen eigenen Prüf-Agenten, der unabhängig vom Erzeuger und von den anderen arbeitete. Grundlage waren eine feste Rubrik (`data/evaluation/manual-review-rubric.md`) und Prüfbögen mit Quelltext und Regeln nebeneinander.
  - Urteil *major* heißt: Ein plausibler Patient bekäme ein falsches **sicheres** Ergebnis.
  - Urteil *minor* heißt: ungenau, schlimmstenfalls unnötig „offen“.
  - Einschränkung: Die Prüfer sind ebenfalls KI. Für die Freigabe braucht es eine Prüfung durch medizinisches Fachpersonal (siehe Stufe 2).

### 2.2 Automatische Metriken

| Metrik | Wert |
|---|---|
| Studien ohne Fehlschlag | 25 / 25 (kein Refusal, kein Abbruch, kein Fallback) |
| Kriterien | 394 (Ø 16 pro Studie), davon 51 kohortenspezifisch |
| vollständig / teilweise / nicht formalisierbar | 38,6 % / 36,8 % / 24,6 % |
| Wortgetreue `original_text` < 0,9 | **0** Kriterien (keine erfundenen Kriterien) |
| Abdeckung der Spiegelstriche | **98,9 %**. Die 5 fehlenden sind Überschriften oder Altersangaben, die S1 abdeckt. |
| Plausibilitätsbefunde | 1 (`between` ohne Obergrenze) |
| LOINC-Prüfziffer / LOINC passt zum Analyt | alle 22 gültig / 0 Widersprüche |
| Diagnose-Bedingungen ohne Code | 67 von 232 (29 %). Das ist erlaubt, macht diese Bedingungen aber zu „unbekannt“. |
| Codes | ICD-10-GM 183, ATC 48, LOINC 22, ICD-O-3 11, ORPHA 5 |

**Formalisierbarkeit nach Kategorie** (Anteil vollständig, teilweise, gar nicht):

| Kategorie | n | vollständig | teilweise | nicht |
|---|---|---|---|---|
| Leistungsstatus (ECOG/KPS) | 17 | 82 % | 0 % | 18 % |
| Biomarker | 19 | 63 % | 32 % | 5 % |
| Klinische Messwerte | 27 | 63 % | 22 % | 15 % |
| Krankheitsstatus/Stadium | 30 | 60 % | 30 % | 10 % |
| Labor | 22 | 55 % | 14 % | 32 % |
| Grunderkrankung | 36 | 53 % | 47 % | 0 % |
| Vortherapie | 55 | 40 % | 51 % | 9 % |
| Begleiterkrankung | 71 | 24 % | 58 % | 18 % |
| Begleitmedikation | 21 | 19 % | 57 % | 24 % |
| Einwilligung, Allergie, Sonstiges | 44 | 0 % | 2 % | 98 % |

Die Kategorien, auf die es beim Matching ankommt (Diagnose, Biomarker, Stadium, ECOG, Labor), sind überwiegend prüfbar. Schwach sind Begleiterkrankungen und Begleitmedikation. Dort stehen Formulierungen wie „klinisch relevante Herzerkrankung, z. B. …“ oder „starke CYP3A4-Inhibitoren“. Labor fällt zu einem Drittel auf „nicht“, weil viele Studien nur „angemessene Organfunktion laut Protokoll“ schreiben.

### 2.3 Manuelle Prüfung

Die Prüfung lief in drei Schritten:

1. **Erstprüfung:** alle 394 Kriterien, 4 Prüfer mit je einem Batch.
2. **Gegenprüfung:** Jeder *major*-Befund ging an zwei Skeptiker, die ihn widerlegen sollten.
   - Der eine prüfte die Bedeutung des Quelltexts.
   - Der andere konstruierte einen konkreten Patienten und rechnete ihn mit der aktuellen Engine durch.

   *major* bleibt nur, wenn beide so urteilen.
3. **Blinde Zweitbewertung:** 8 Studien mit 133 Kriterien, bewertet von einem weiteren Prüfer ohne Kenntnis der Erstbewertung.

| Urteil | Erstprüfung | nach Gegenprüfung |
|---|---|---|
| korrekt | 321 (81,5 %) | 322 (81,7 %) |
| ungenau (*minor*) | 58 (14,7 %) | 63 (16,0 %) |
| falsches sicheres Ergebnis (*major*) | 15 (3,8 %) | **8 (2,0 %)** in 7 Studien |
| strittig | – | 1 (NCT06667076 E2) |

**Gegenprüfung:** Von 15 Befunden wurden 8 bestätigt, 5 auf *minor* herabgestuft, einer als korrekt eingestuft, einer bleibt strittig. Fünf der sieben Entlastungen beruhen darauf, dass die Engine inzwischen vorsichtiger auswertet:

- Eingriffe ohne Code: „Major surgery“, „Beckenbestrahlung“ und „Hysterektomie“ zählen nicht mehr als jede beliebige OP.
- Eine einzelne Kohorte wird nicht mehr erzwungen.

Die Regeln selbst bleiben dort ungenau, sie ergeben jetzt aber „offen“ statt eines falschen sicheren Ergebnisses. Alle 8 bestätigten Fehler wirken auch mit der aktuellen Engine.

**Zweitbewertung:**

- Die Urteile stimmen in 89,5 % der Fälle überein, Cohens κ = 0,65.
- Bei der Frage „Fehler ja/nein“ liegt die Übereinstimmung bei 90,2 %.
- *major*-Befunde: Die Erstprüfung fand 7, die Zweitbewertung 6, davon decken sich 5.
- Neu benannt wurde NCT07413939 I4 („Anti-HER2-Therapie“ nur als grobe Klasse `targeted_therapy`). Der Fehler ist vom selben Typ wie der bestätigte I6. Die Fehlerrate liegt also eher bei 2–2,5 % als darunter.

**Nach Kategorie** (Stand nach Gegenprüfung):

| Kategorie | n | korrekt | *minor* | *major* |
|---|---|---|---|---|
| Labor, klinische Messwerte, Leistungsstatus | 66 | **100 %** | 0 | 0 |
| Einwilligung, Allergie, Lebensstil, Sonstiges | 48 | 94 % | 3 | 0 |
| Biomarker | 19 | 79 % | 4 | 0 |
| Krankheitsstatus/Stadium | 30 | 87 % | 3 | 1 |
| Grunderkrankung | 36 | 81 % | 4 | **3** |
| Vortherapie | 55 | 64 % | 17 | **2** (+1 strittig) |
| Begleiterkrankung | 71 | 72 % | 19 | 1 |
| Begleitmedikation | 21 | 71 % | 6 | 0 |
| Infektion, Reproduktion, Studienteilnahme, Demografie | 48 | 83 % | 7 | 1 |

**Nach Formalisierungsgrad:** 6 der 8 *major* betreffen Kriterien, die das LLM als „vollständig“ markiert hat (4 % von 152), 2 „teilweise“ (1 % von 145), keines „nicht formalisierbar“ (0 von 97). Die Kennzeichnung „teilweise/nicht“ funktioniert also als Sicherheitsnetz. Gefährlich ist die Selbstüberschätzung bei „vollständig“.

**Häufigste Fehlertypen** (Erstprüfung, alle Schweregrade, Mehrfachnennung):

| Fehlertyp | Anzahl |
|---|---|
| falsche Bedingungsart oder falsches Feld | 17 |
| „vollständig“ zu Unrecht | 15 |
| fehlende Bedingung | 12 |
| falscher oder zu breiter Code | 9 |
| falsche Restlogik (and/or) | 8 |
| Selbstauskunftsfrage unpassend | 8 |
| Kohorte falsch | 7 |
| Zeitfenster falsch | 4 |
| Schwellenwert oder Einheit | 1 |

Die Logik (all/any, Negation, Polung der Ausschlüsse) ist fast fehlerfrei: einmal falsche Logik, keine einzige invertierte Ausschlussregel.

### 2.4 Was sauber erfasst wird

- **Zahlen, Einheiten, Schwellen:** Labor, Messwerte und ECOG/KPS sind in allen 66 Kriterien korrekt. Das gilt auch für ULN-Faktoren, Clearance-Grenzen und LOINC-Codes, die alle Prüfziffern bestehen. Ein Prüfer nennt die Aufteilung der Laborwerte bei NCT06201234 „vorbildlich“.
- **Ausschlüsse werden nicht invertiert:** Ausschlusskriterien beschreiben den Zustand, die Negation steht nur dort, wo der Text verneint. Die Restlogik bei „z. B. / einschließlich“ ist meist richtig (`or`).
- **Kohorten, wenn die Studie sie klar benennt:** Die Teile A/B/C bei NCT06119581, die Kohorten 1–3 vs. 4 bei NCT06429176 und A–K/O/P vs. L/M/N bei NCT06324357 sind sauber getrennt.
- **Codes:** Mehrere Studien sind laut Prüfern ohne einen falschen Code, darunter NCT07220564, NCT05633654 und NCT07413939 (C50, C79.3, L01FD03/04, B01AA). ATC-Codes sind fast durchweg richtig.
- **Zustände statt Therapien, wo es klappt:** Tracheostoma und Liquor-Shunt sind bei NCT06351592 korrekt als Zustand codiert.
- **Nicht Prüfbares ehrlich markiert:** Alle 97 „nicht formalisierbaren“ Kriterien sind ohne schweren Fehler. Die Selbstauskunftsfragen sind fast immer richtig gepolt und verständlich.

### 2.5 Was nicht formalisierbar ist und so bleiben soll

- **Einwilligung, Bereitschaft, Verhütung, Protokolltreue:** Sie werden zu Ja/Nein-Fragen der Selbstauskunft (Beispiel: „Können Sie Kapseln schlucken?“).
- **Prüfarzt-Urteil, Lebenserwartung, „angemessene Organfunktion“ ohne Zahlen:** Das klärt das Studienzentrum.
- **Rechenregeln**, z. B. ALSFRS-R-Verlust ≥ 0,33 Punkte pro Monat seit Symptombeginn: Das LLM hat sie als `score OTHER` erfasst, die Engine meldet „unbekannt“. In Stufe 2 können sie als abgeleitete Werte formalisiert werden.
- **Pharmakologische Eigenschaften** („starke CYP3A4-Hemmer“, „QT-verlängernde Medikamente“): Die ATC-Klassifikation bildet sie nicht ab. In Stufe 2 kommen Wirkstofflisten pro Eigenschaft ins Backend.

### 2.6 Typische Fehler

Die 8 bestätigten schweren Fehler lassen sich vier Mustern zuordnen:

| Muster | Fälle | Beispiel und Folge |
|---|---|---|
| **Code zu breit oder zu eng, trotzdem „vollständig“** | NCT06696183 I1, NCT06128629 I1, NCT06119581 E3 | AML nur als C92.0: Bei monozytärer AML (C92.5, C93.0), häufig bei FLT3/NPM1, wird die Studie fälschlich als „nicht relevant“ ausgeblendet. Kardiale ATTR-Amyloidose nur als E85: Eine AL-Amyloidose gilt als „erfüllt“. Meningeosis als C79.3 „beliebiger Status“: Behandelte Hirnmetastasen, laut Text erlaubt, schließen sicher aus. |
| **Histologie fehlt, trotzdem „vollständig“** | NCT04928846 I4 | „Nicht-plattenepitheliales NSCLC“ nur als C34: Ein Plattenepithelkarzinom gilt als erfüllt. Das Beispiel im System-Prompt modelliert „non-squamous NSCLC“ selbst so, der Fehler ist also angelernt. |
| **Therapiegruppe gröber als der Text** | NCT07413939 I6, NCT05384626 I8 | „Kein TKI“ in einer HER2-Studie nur als `targeted_therapy`: Die Klasse umfasst auch Trastuzumab und T-DM1, also schließt das Kriterium praktisch alle Zielpatientinnen aus. „Kein ALK-gerichtetes Prüfpräparat“ als jedes beliebige Prüfpräparat. |
| **Kohorten- oder Zeitbezug verloren** | NCT05384626 I1, NCT05254171 E9 | Pseudo-Kohorte „All cohorts except …“: Die Altersgrenze ≥ 18 gilt dadurch nie, eine 13-Jährige erscheint als passend. „Thrombose während des Screenings“ ohne Zeitbezug: Eine bekannte, antikoagulierte Thrombose (bei Pankreaskarzinom häufig) schließt sicher aus. |

Typische *minor*-Fehler, die nur Treffer kosten:

- **Zustände als Therapie erfasst:** „Ernährung über PEG“ als Therapie `other` statt als Zustand Z93.1.
- **Wirkstoffklassen ohne Wirkstoffe:** csDMARD, „Kortison-Injektionen“, „starke CYP3A4-Hemmer“.
- **Felder zweckentfremdet:** Körperregion in `setting`, Testverfahren in `variant`.
- **Codes etwas breiter als das Label:** Z94, H40.2, Z99.1.

Die Engine macht daraus „offen“, nicht „falsch“.

**Folgerungen für Prompt v2:**

1. „Vollständig“ nur, wenn Code und Klasse den Text genau abdecken; sonst „teilweise“ mit Rest `and`.
2. Histologie als ICD-O-3-Morphologie oder als Rest.
3. Gruppen, die enger als die Enum-Klasse sind (TKI, CDK4/6, PARP, Anti-HER2, Aromatasehemmer), nur mit Wirkstoffliste oder ATC-Ebene 4.
4. Kohorten aus einem Katalog statt freier Strings.
5. Zeitbezüge wie „während des Screenings“ als eigenes Zeitfenster.
6. Das irreführende Beispiel „non-squamous NSCLC“ korrigieren.

### 2.7 Engine-Fehler, die Demo und Prüfung aufgedeckt haben (behoben)

| Befund | Wirkung | Korrektur |
|---|---|---|
| „aktivierende EGFR-Mutation“ wörtlich mit „Exon-19-Deletion“ verglichen | Ausschluss greift nicht, Patientin fälschlich passend | Variantenklassen-Tabellen; unbekannte Klassen ergeben „unbekannt“ statt „nein“ |
| Wirkstoffe genannt, keiner trifft, grobe Klasse trifft (Ribociclib als „PARP-Hemmer“) | fälschlicher Ausschluss | nur „unbekannt“ |
| nicht codierter Eingriff (Magenbypass) trifft jede OP | fälschlicher Ausschluss der idealen Kandidatin (Elacestrant + Olaparib) | nur generische Eingriffe zählen sicher; Zeitfenster zuerst |
| „anderes Malignom“ (C00–C97) trifft die eigene Tumorerkrankung | fast jede Onkologie-Studie schlösse ihre Zielpatienten aus | Primärdiagnose und Metastasen (C77–C79) ausgenommen |
| `more_than_ago` bei laufender Therapie als Auswaschphase gelesen | „stabile Riluzol-Dosis ≥ 4 Wochen“ = nein | bei `timing: current` gilt Mindestdauer |
| Pseudo-Kohorte ohne Diagnose gewinnt | ALK-Studie für Brustkrebs- und ALS-Profil „möglicherweise passend“ | Kohorte muss die Erkrankung festlegen |
| Studien ohne prüfbare Diagnoseregel sind nie „nicht relevant“ | ALS-Patient sieht Koronar-Register und Peritonealkarzinose-Studie | MeSH-Krankheitsbereich als Vorfilter; Relevanz über den prüfbaren Kern |
| `setting` der Therapie ignoriert (Hinweis aus der Prüfung) | adjuvante Chemotherapie zählt als „Vortherapie im metastasierten Stadium“ | Setting-Gruppen (fortgeschritten / früh); passt das Setting nicht, zählt die Therapie nicht, fehlt es im Profil, ergibt sich „unbekannt“ |
| einzige benannte Kohorte immer erzwungen (Prüfung) | „Stage 1“ verlangt Messbarkeit, Patientinnen für „Stage 2“ fälschlich ausgeschlossen | bei nur einer Kohorte auch „nur gemeinsame Kriterien“ als Weg zulassen |
| „Major surgery“ als generischer OP-Begriff (Prüfung) | Portanlage oder Biopsie schließt aus | „major“ ist kein generisches Label; nur „Surgery“, „Operation“ o. Ä. zählt als jede OP |

Dazu kamen kleinere Korrekturen: HER2-low ist nicht HER2-positiv. Bei „nicht erfüllt“ nennt die Erklärung jetzt die ausschlaggebende Bedingung. Studien mit bestätigter Diagnose ranken vor solchen ohne Diagnosebezug.

## 3. Matching-Demo

Stichtag 04.12.2026, 25 Studien. Vollständige Ausgabe mit Begründung pro Kriterium: `backend/data/evaluation/matching-demo-verbose.md`.

| Profil (fiktiv) | Angezeigt | Ausgeblendet | Bewertung |
|---|---|---|---|
| **P1** NSCLC, EGFR Exon 19 del, Erstlinie, ECOG 1 | 1. **Amivantamab + Lazertinib** (EGFR-NSCLC): möglicherweise passend, 5 von 11 erfüllt, Rest klärt das Zentrum<br>2. Koronar-OCT-Register (wegen Hypertonie im Profil)<br>3–5. drei NSCLC-Studien *nicht passend*, jeweils mit richtigem Grund: Studie verlangt Vortherapie / KRAS G12C / keine EGFR-Mutation | 20 | fachlich richtig; das Register ist Rauschen des groben Bereichsfilters |
| **P2** Mamma HR+/HER2-low, gBRCA2, Progress unter CDK4/6 | 1. **Elacestrant + Olaparib** (HR+/HER2−, BRCA): möglicherweise passend; ideale Kandidatin<br>2. ALK-Basket-Kohorte (ALK nicht getestet ⇒ offen; formal korrekt)<br>3. TNBC-Studie *nicht passend* (metastasiert, gBRCA) | 22 | fachlich richtig, auch die Studien für HER2-positiv sind korrekt ausgeblendet |
| **P3** ALS sporadisch, Riluzol, SVC 78 % | 1. **Pridopidin Phase 3**, 2. **PEG-Ernährung bei ALS**: beide möglicherweise passend<br>3. Gang- und Gleichgewichtstraining bei Ataxie/Parkinson (Ataxie ohne Code ⇒ offen) | 22 | richtig; die SOD1-Studie ist korrekt ausgeblendet (SOD1 Wildtyp) |

Die Erklärung je Studie unterscheidet:

- „Sie erfüllen X von Y“
- *offen*, weil eine Angabe im Profil fehlt (mit konkretem Feld, z. B. „Biomarker PD-L1“)
- *klärt das Studienzentrum*
- *Selbstauskunft*: Ja/Nein-Fragen
- *nicht erfüllt*, mit der ausschlaggebenden Bedingung
- nächstes **rekrutierendes** Zentrum mit Entfernung

## 4. Kosten

**Gemessen (25 Studien, Opus 5.5, effort high):**

- 5,73 $ gesamt, dazu rund 0,30 $ für Schema-Proben und einen Fehlversuch. Das sind im Mittel **0,229 $ pro Studie**, Median-Dauer 66 s, längste 230 s.
- Die Kosten bestehen zu ~97 % aus **Output-Tokens** (Ø 11.134 inklusive Denken). System-Prompt und Schema kommen aus dem Cache (8.884 Tokens zu 0,20 $/M, also 0,002 $ pro Studie).
- Kosten wachsen linear mit der Textlänge: 0,082 $ + 0,060 $ je 1.000 Zeichen Kriterientext.

**Hochrechnung auf den Bestand** (Längenverteilung aller Studien):

| Variante | 2.879 Studien (alle) | 2.586 (sichtbar) | Status |
|---|---|---|---|
| Opus 5.5, effort high, Standard-API | **595 $** | 524 $ | gemessen und hochgerechnet |
| dasselbe über **Batch API** (−50 %) | **298 $** | 262 $ | Preis laut Preisliste |
| Opus 5.5, effort medium | ≈ 350–450 $ (Batch ≈ 175–225 $) | | geschätzt, nicht gemessen |
| Sonnet 5.5 (2 $/10 $ pro Mio. Tokens) | ≈ 300 $ (Batch ≈ 150 $) | | geschätzt bei gleicher Tokenzahl; Qualität ungeprüft |

**Laufend:** Neu strukturiert werden nur neue Studien und solche mit geändertem `criteria_hash`. Angenommen 3–10 % des Bestands pro Monat (gemessen wird ab Stufe 2), sind das **≈ 20–65 $ pro Monat** im Standard- oder 10–35 $ im Batch-Betrieb. Hinzu kommen Hosting unter 30 € pro Monat und Auslieferung: Der komprimierte Katalog hat ≈ 5,3 MB, ein Paket im Mittel 3,5 KB gzip.

**Empfehlung:** Den Vollbestand über die Batch API rechnen. Vorher Sonnet 5.5 und Opus effort medium gegen die 25 geprüften Studien messen (≈ 3 $). Nur wenn die Major-Rate nicht steigt, auf das günstigere Modell wechseln. Die Größenordnung (einmalig einige hundert Dollar, laufend zweistellig) entscheidet nicht über das Projekt.

## 5. Risiken

| Risiko | Einschätzung nach Stufe 1 | Gegenmaßnahme |
|---|---|---|
| **Falscher Ausschluss oder Einschluss** durch LLM-Fehler | 2,0 % der Kriterien (bestätigt) liefern ein falsches sicheres Ergebnis, betroffen sind 7 von 25 Studien. Schwerpunkt sind Grunderkrankung und Vortherapie, also genau die Kriterien, die über Treffer und Ausblenden entscheiden. Die Prüfer sind KI, κ 0,65. | Regelformat v0.2, Prompt v2, Eval-Set als Regressionstest, Codes gegen Kataloge prüfen, Review-Warteschlange; in der App immer Originaltext und Begründung zeigen |
| **Engine-Fehler** | Zehn in Demo und Prüfung gefunden; sie wirken wie LLM-Fehler, und mehrere LLM-Ungenauigkeiten sind nur dank der Engine harmlos | Konformitäts-Testsuite (Python ↔ Swift), Fallsammlung aus jeder Fehlermeldung, Profil-Fixtures pro Indikation |
| **Viele „offen“** | 25 % nicht formalisierbar, 29 % der Diagnosen ohne Code | „möglicherweise passend“ ehrlich kommunizieren; Selbstauskunft-Checkliste; Kontaktvorlage für die offenen Punkte |
| **Geschlossene Welt** | Ausschlüsse gelten nur als „nein“, wenn der Patient Diagnosen und Therapien als vollständig bestätigt | UX: kurze Pflichtabfragen (Hirnmetastasen, HIV/Hepatitis, Schwangerschaft) als verneinte Diagnosen speichern |
| **Kohortenstruktur** | Pseudo-Kohorten aus dem LLM | Kohortenkatalog pro Studie im Regelformat v0.2 |
| **API-/Grammatik-Grenzen** | Structured Outputs hat harte Schema-Limits | Transport- und Regelformat getrennt; Proben-Anfrage in der CI |
| **Datenlücken** | nur CT.gov; EU-Industriestudien (CTIS) und akademische DRKS-Studien fehlen | Stufe 2: CTIS-Adapter; DRKS über ICTRP/BfArM klären |
| **Medizinprodukt** | unverändert: eher nicht, wenn die Zweckbestimmung Information bleibt | Zweckbestimmung schriftlich fixieren, BfArM-Abgrenzungsanfrage vorbereiten |

## 6. Vorschlag Stufe 2

In dieser Reihenfolge, weil jeder Schritt den nächsten absichert:

1. **Regelformat v0.2 und Prompt v2** (1–2 Wochen):
   - Kohortenkatalog pro Studie; Kriterien verweisen auf Kohorten-IDs.
   - Wirkstofflisten als „vollständig“ oder „Beispiele“ markiert. Gruppen enger als die Klasse brauchen ATC-Ebene 4 oder feinere Klassen (CDK4/6, PARP, EGFR-TKI, Anti-HER2, Aromatasehemmer, PD-(L)1).
   - Zustände wie PEG oder Tracheostoma als Diagnose mit Z-Code.
   - Abgeleitete Werte (ALSFRS-R-Verlauf, Kreatinin-Clearance nach Cockcroft-Gault).
   - Kennzeichen „anderes Malignom“ statt der Engine-Heuristik.
   - Prompt-Regeln aus der Prüfung (Abschnitt 2.6): „vollständig“ nur bei exakter Abdeckung durch Code und Klasse, Histologie über ICD-O-3, Zeitbezug „während des Screenings“, korrigiertes NSCLC-Beispiel.
   - Optional ein zweiter, günstiger LLM-Durchlauf als Kritiker nur für „vollständig“-Kriterien mit Diagnose- oder Therapiebezug. Dort liegen 6 der 8 schweren Fehler.
2. **Eval-Set und Modellwahl** (≈ 1 Woche, wenige Dollar):
   - Die 25 Studien mit ihren Prüfurteilen werden zum Goldstandard, eine medizinische Fachkraft sichtet die *major*-Befunde.
   - Jede Prompt- oder Schemaänderung läuft dagegen.
   - Sonnet 5.5 und Opus medium gegen Opus high messen.
3. **Backend-Validierung:** ICD-10-GM, Alpha-ID, ATC, LOINC und ORPHA als Tabellen; Codes prüfen, Hierarchien vorberechnen. Review-Warteschlange für `confidence: low`, teilweise formalisierte Diagnosekriterien und Codes außerhalb des Katalogs.
4. **Vollbestand per Batch API** (≈ 260–300 $), dann nächtlicher Diff-Lauf über `criteria_hash`. Manifest und gzip-Pakete auf Object Storage (Hetzner), Änderungsrate messen.
5. **EU CTIS-Adapter und Dedup in der Praxis:** CT.gov ↔ CTIS über EU-CT-Nummern zusammenführen; DRKS-Zugang klären.
6. **iOS:**
   - Swift-Paket `StudienfinderCore` als Port der Engine, mit gemeinsamer Konformitäts-Testsuite (Fixtures, Regelpakete, erwartete Ergebnisse als JSON).
   - Prototyp der Profilerfassung: geführt pro Indikation, Alpha-ID-Suche, Vollständigkeits-Bestätigung.
7. **Regulatorik:** Zweckbestimmung und Formulierungsleitfaden schriftlich; Abgrenzungsanfrage beim BfArM vorbereiten; einen medizinischen Fachbeirat für Review und Haftungsfragen gewinnen.
