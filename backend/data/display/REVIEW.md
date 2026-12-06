# Kurztexte: Durchsicht

Gilt für `backend/data/display/texts_de.json` (25 Einträge, `origin` "ai_generated", `review_status` "unreviewed", `prompt_version` "texts-v1").
Geprüfter Dateistand: sha256 `9fe6a654b5bca823d2cfa80337be323e0e168c03beeffc271b6b40865aed21ed`.
Regeln: `docs/ui-weg-bauplan.md` Abschnitt 8.5, `docs/ui-leitplanken.md`.
Start-Snapshot mit diesem Dateistand (Release 1, Datenstand 2026-12-04, Schlüssel `cffc6e50eb114e7a`, 25 Studien mit
Kurztext): `manifest.json` sha256 `accdbbbc8002c6b30935a008c44bf937d219c9547a7bac1fc0addc75c768b786`.
Am 06.12.2026 neu erzeugt, weil Zentrumsnamen jetzt Umlaute tragen („Universität“ statt „Universitaet“). Die
Kurztexte und dieser Dateistand sind unverändert. Vorheriges Manifest: sha256 `c7df25fc07285c31445280c68d4edf56d315d49c45921d40b7b6a824cb9226c9`.

## Agenten-Gegenprüfung (2026-12-05)

- Fünf unabhängige Prüf-Agenten haben je fünf Einträge gegen das Register gelesen: Treue zur Quelle, Verbote, Verständlichkeit, irreführende Verkürzung. Quelle waren die fünf Registerfelder (`title`, `official_title`, `brief_summary`, `conditions`, `interventions`) aus `backend/data/sample/<NCT>.json`.
- Jeden Änderungsvorschlag hat der Bearbeiter selbst an der Quelle bewertet und nur berechtigte Fälle übernommen. Bei geänderten Einträgen ist `generator.generated_at` auf den Zeitpunkt der Änderung gesetzt.
- `studienfinder texts check` danach: 25 Texte ohne Befund.
- Das ist keine menschliche und keine fachlich-medizinische Prüfung (siehe letzter Abschnitt).
- Ergebnis: 16 ok, 9 geändert.

### NCT04108936 (CRS/HIPEC)

- Kurztitel: „Operation und Chemotherapie bei Bauchfellkrebs“ (46 Zeichen)
- Einzeiler: „Beobachtet über längere Zeit, wie sich Operation und erwärmte Chemotherapie im Bauchraum (HIPEC) auswirken.“ (107 Zeichen)
- source_hash: `71efaff47a472af2`
- Agenten-Gegenprüfung: geändert
  - Kurztitel vorher: „Operation und HIPEC bei Bauchfellkrebs“
  - Einzeiler vorher: „Beobachtet über längere Zeit, wie sich Operation und HIPEC bei Bauchfellkrebs auswirken.“
  - Grund: Der Kurztitel wiederholte mit „HIPEC“ einen Teil des Akronyms „CRS/HIPEC“, das schon in der Kennungszeile steht (8.5), und „HIPEC“ ist für Laien nicht verständlich. Der Einzeiler löst die Abkürzung auf (hypertherme intraperitoneale Chemotherapie = erwärmte Chemotherapie im Bauchraum); das ist kein neuer Inhalt. „bei Bauchfellkrebs“ steht wegen der Längengrenze nur noch im Kurztitel.
- Hinweise für die menschliche Durchsicht:
  - „Bauchfellkrebs“ für „Peritoneal Carcinomatosis“: meist Absiedlungen anderer Tumoren im Bauchfell.
  - Beobachtungsstudie, daher beginnt der Einzeiler mit „Beobachtet“; kein „behandelt“.

### NCT04928846

- Kurztitel: „Telisotuzumab Vedotin bei Lungenkrebs (c-Met)“ (45 Zeichen)
- Einzeiler: „Vergleicht Telisotuzumab Vedotin mit Docetaxel bei vorbehandeltem Lungenkrebs mit c-Met-Überexpression.“ (103 Zeichen)
- source_hash: `4c0d476552c049ff`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „nicht-plattenepithelial“ und „EGFR-Wildtyp“ fehlen (Länge; „Lungenkrebs“ für NSCLC wie im Muster 8.5).
  - „(c-Met)“ im Kurztitel; der Einzeiler stellt mit „Überexpression“ klar, dass keine MET-Mutation gemeint ist.

### NCT05254171 (ASPIRE)

- Kurztitel: „SBP-101 bei Bauchspeicheldrüsenkrebs“ (36 Zeichen)
- Einzeiler: „Vergleicht SBP-101 mit Placebo, jeweils mit Nab-Paclitaxel und Gemcitabine, bei Bauchspeicheldrüsenkrebs.“ (105 Zeichen)
- source_hash: `ba181431874cec91`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Stadium (metastasiert, für diese Erkrankung unbehandelt) fehlt, passt nicht in 110 Zeichen.
  - Das Register nennt für SBP-101 keinen INN; der Code ist nach 8.5 zulässig.

### NCT05384626

- Kurztitel: „Neladalkib bei ALK-positiven Tumoren“ (36 Zeichen)
- Einzeiler: „Untersucht Neladalkib bei fortgeschrittenen ALK-positiven soliden Tumoren, darunter Lungenkrebs.“ (96 Zeichen)
- source_hash: `586c63ed7da38619`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Untersucht Neladalkib bei fortgeschrittenem ALK-positivem Lungenkrebs und anderen soliden Tumoren.“
  - Grund: Durch die Beugung bezogen sich „fortgeschritten“ und „ALK-positiv“ nur auf den Lungenkrebs, die „anderen soliden Tumoren“ standen ohne ALK-Bedingung da. Laut Register gilt beides für alle Tumoren.
- Hinweise für die menschliche Durchsicht:
  - Midazolam, Repaglinid und Itraconazol gehören zur Wechselwirkungs-Teilstudie, kein Vergleichsarm („Untersucht“ ist richtig).

### NCT05633654

- Kurztitel: „Sacituzumab Govitecan nach Brustkrebs-OP (TNBC)“ (47 Zeichen)
- Einzeiler: „Vergleicht Sacituzumab Govitecan und Pembrolizumab mit Therapie nach Arztwahl bei Resttumor nach Vortherapie.“ (109 Zeichen)
- source_hash: `367318f6b5ebbc9e`
- Agenten-Gegenprüfung: geändert
  - Kurztitel vorher: „Sacituzumab Govitecan nach Brustkrebs-Operation“
  - Einzeiler vorher: „Vergleicht Sacituzumab Govitecan und Pembrolizumab mit Therapie nach Arztwahl bei triple-negativem Brustkrebs.“
  - Grund: Im Kurztitel, der in Entdecken und auf der Merkliste allein steht, fehlte die Unterform triple-negativ; die anderen Brustkrebsstudien tragen ihre Unterform in Klammern. Der Einzeiler sagte nicht, dass nur Menschen mit verbliebenem Tumor nach Vorbehandlung und Operation teilnehmen („Residual Invasive Disease After Surgery and Neoadjuvant Therapy“). „triple-negativ“ ausgeschrieben passt nicht in 50 Zeichen, daher „TNBC“.
- Hinweise für die menschliche Durchsicht:
  - „TNBC“ ist ein Fachkürzel und wird nirgends ausgeschrieben. Alternative: Einzeiler „… mit Therapie nach Arztwahl bei triple-negativem Resttumor.“ (109 Zeichen); dann fehlt „nach Vortherapie“.
  - Vergleichsarm „Therapie nach Arztwahl“ = Pembrolizumab mit oder ohne Capecitabine.

### NCT05786196 (MAGIC)

- Kurztitel: „Kanaloplastik bei Grünem Star“ (29 Zeichen)
- Einzeiler: „Vergleicht zwei Geräte für eine alleinige Kanaloplastik bei leichtem bis mittelschwerem Offenwinkelglaukom.“ (107 Zeichen)
- source_hash: `e5d88da77e948fdf`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Vergleicht zwei Geräte für eine alleinige Kanaloplastik bei leichtem bis mittlerem Offenwinkelglaukom.“
  - Grund: Stil (Prüferhinweis übernommen): „mittelschwer“ ist die übliche deutsche Entsprechung von „moderate“; „leichtem bis mittlerem Offenwinkelglaukom“ war unüblich. Inhalt unverändert.
- Hinweise für die menschliche Durchsicht:
  - Markennamen der Geräte (iTrack Advance, OMNI) bewusst weggelassen („zwei Geräte“).

### NCT06119581 (SUNRAY-01)

- Kurztitel: „Olomorasib bei Lungenkrebs (KRAS G12C)“ (38 Zeichen)
- Einzeiler: „Vergleicht Olomorasib mit Placebo, je mit Pembrolizumab und teils Chemotherapie, bei KRAS-G12C-Lungenkrebs.“ (107 Zeichen)
- source_hash: `8d080dce929d3187`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Vergleicht Olomorasib mit Placebo, jeweils mit Pembrolizumab, bei Lungenkrebs mit KRAS-G12C-Mutation.“
  - Grund: Der Registertitel lautet „With or Without Chemotherapy“, und laut official_title bekommen im zweiten Studienteil beide Arme zusätzlich Pemetrexed und Platin. Der alte Einzeiler wirkte wie eine Studie ganz ohne Chemotherapie und nannte den Vergleichsarm unvollständig.
- Hinweise für die menschliche Durchsicht:
  - Erstbehandlung und fortgeschrittenes Stadium fehlen (Länge).

### NCT06128629

- Kurztitel: „NTLA-2001 bei ATTR-Amyloidose am Herzen“ (39 Zeichen)
- Einzeiler: „Vergleicht eine Einzeldosis NTLA-2001 mit Placebo bei ATTR-Amyloidose mit Herzmuskelerkrankung.“ (95 Zeichen)
- source_hash: `29260eee2012ee81`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „ATTR“ bleibt ein Fachkürzel, für diese Erkrankung kaum vermeidbar.
  - Das Register nennt nur den Code NTLA-2001, keinen INN.

### NCT06142760 (AIM-C1)

- Kurztitel: „MR-geführte Bestrahlung bei Gebärmutterhalskrebs“ (48 Zeichen)
- Einzeiler: „Untersucht eine täglich KI-angepasste Bestrahlung mit wöchentlicher MRT bei Gebärmutterhalskrebs.“ (97 Zeichen)
- source_hash: `1f96eb011fd2ae33`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Rahmen Radiochemotherapie und „lokal fortgeschritten“ fehlen; „täglich KI-angepasst“ und „wöchentliche MRT“ stehen so im official_title.

### NCT06201234 (ELEMENT)

- Kurztitel: „Elacestrant und Olaparib bei Brustkrebs (BRCA)“ (46 Zeichen)
- Einzeiler: „Vergleicht Olaparib mit oder ohne Elacestrant bei HR-positivem, HER2-negativem Brustkrebs mit BRCA-Mutation.“ (108 Zeichen)
- source_hash: `c239d8b925730e20`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Stadium (fortgeschritten oder metastasiert) fehlt (Länge, wie im Muster 8.5).
  - „HR-positiv“ ist ein Fachbegriff, nach 8.5 zulässig, weil sich die Brustkrebsstudien darin unterscheiden.

### NCT06302777 (MAIN-IMAGE)

- Kurztitel: „Bildgebungsregister bei koronarer Herzkrankheit“ (47 Zeichen)
- Einzeiler: „Erfasst Ablagerungen in Bildern der Herzkranzgefäße und deren Zusammenhang mit Herzereignissen.“ (95 Zeichen)
- source_hash: `3a7004b87224fb33`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „Herzereignisse“ ist etwas vage; die Quelle nennt Herzinfarkt und das Fortschreiten der Gefäßverkalkung.
  - Register ohne Intervention, daher beginnt der Einzeiler mit „Erfasst“.

### NCT06324357

- Kurztitel: „Zongertinib bei HER2-positiven Krebserkrankungen“ (48 Zeichen)
- Einzeiler: „Untersucht Zongertinib allein und kombiniert bei HER2-positivem Brust-, Magen-, Speiseröhren- oder Darmkrebs.“ (109 Zeichen)
- source_hash: `c08e99cf92d961aa`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Stadium (gestreut, nicht operabel) und das Ziel Dosisfindung fehlen (Länge).

### NCT06351592 (GOALS)

- Kurztitel: „ALN-SOD bei ALS (SOD1)“ (22 Zeichen)
- Einzeiler: „Prüft erstmals am Menschen die Sicherheit von ALN-SOD gegenüber Placebo bei ALS mit SOD1-Mutation.“ (98 Zeichen)
- source_hash: `1a2e34b00f1b90e2`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „erstmals am Menschen“ = „First in Human“ aus der Quelle; „Sicherheit“ als Studienziel ist erlaubt.
  - „ALS (SOD1)“ folgt dem Klammermuster; der Einzeiler schreibt „SOD1-Mutation“ aus.

### NCT06429176

- Kurztitel: „SPL84 bei Mukoviszidose (3849+10kb C->T)“ (40 Zeichen)
- Einzeiler: „Vergleicht inhaliertes SPL84 mit Placebo bei Mukoviszidose mit der Mutation 3849+10kb C->T.“ (91 Zeichen)
- source_hash: `e1fb3816b7e71b3e`
- Agenten-Gegenprüfung: geändert
  - Kurztitel vorher: „SPL84 bei Mukoviszidose“
  - Grund: Der Kurztitel nannte die ganze Erkrankung, die Studie nimmt aber nur Menschen mit der Mutation 3849+10kb C->T auf. Der Kurztitel steht auf den Karten allein; die Mutation steht jetzt in Klammern wie bei den anderen genetischen Teilgruppen.
- Hinweise für die menschliche Durchsicht:
  - „->“ wie im Register (ASCII-Pfeil); VoiceOver liest die Zeichen einzeln vor.

### NCT06617884

- Kurztitel: „Gangtraining zu Hause bei Parkinson und Ataxie“ (46 Zeichen)
- Einzeiler: „Vergleicht zwei Trainingshäufigkeiten für Gang und Gleichgewicht mit einer Gruppe ohne Zusatztraining.“ (102 Zeichen)
- source_hash: `c922fa461b01232b`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „Trainingshäufigkeiten“ entspricht „Different Training Frequencies“; Kontrollgruppe ohne Zusatztraining ist genannt.

### NCT06667076 (COPERNICUS)

- Kurztitel: „Amivantamab-Kombinationen bei Lungenkrebs (EGFR)“ (48 Zeichen)
- Einzeiler: „Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei Lungenkrebs mit EGFR-Mutation.“ (95 Zeichen)
- source_hash: `9c17aab9330cac27`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „lokal fortgeschritten oder metastasiert“ und „häufige EGFR-Mutationen“ fehlen (Länge).

### NCT06696183 (SEQUENCE)

- Kurztitel: „Gilteritinib bei akuter myeloischer Leukämie“ (44 Zeichen)
- Einzeiler: „Prüft Gilteritinib mit Venetoclax und Azacitidine bei AML mit FLT3-Mutation, wenn intensive Chemo ausscheidet.“ (110 Zeichen)
- source_hash: `5a6635e2c2298083`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Untersucht Gilteritinib mit Venetoclax und Azacitidine bei AML mit FLT3-Mutation ohne intensive Therapie.“
  - Grund: „ohne intensive Therapie“ ließ sich als „bisher nicht intensiv behandelt“ lesen. Laut Register geht es um Menschen, für die intensive Chemotherapie nicht infrage kommt („Ineligible for Intensive Treatment“). „Prüft“ statt „Untersucht“ wegen der Längengrenze (jetzt 110 Zeichen).
- Hinweise für die menschliche Durchsicht:
  - „neu diagnostiziert“ fehlt (würde das Muster \bneue?[nrsm]?\b auslösen und passt nicht mehr hinein).
  - „Chemo“ ist umgangssprachlich.

### NCT06767514 (HARMONi-7)

- Kurztitel: „Ivonescimab bei Lungenkrebs (hohes PD-L1)“ (41 Zeichen)
- Einzeiler: „Vergleicht Ivonescimab mit Pembrolizumab als Erstbehandlung bei metastasiertem Lungenkrebs mit hohem PD-L1.“ (107 Zeichen)
- source_hash: `1af420323ff34904`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „hohes PD-L1“ ist ein Fachbegriff, nach der Klammerregel 8.5 zulässig (mehrere Lungenkrebsstudien).

### NCT06877143 (PEGASUS)

- Kurztitel: „Kalorienreiche Sondenernährung bei ALS“ (38 Zeichen)
- Einzeiler: „Vergleicht kalorienreiche mit bedarfsgerechter Ernährung über eine PEG-Sonde bei ALS.“ (85 Zeichen)
- source_hash: `96a2b5b4cb21417a`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „PEG-Sonde“ ist Fachjargon; Vergleichsarm ist isokalorisch, daher zu Recht kein „Placebo“.

### NCT07137598

- Kurztitel: „Afimkibart bei rheumatoider Arthritis“ (37 Zeichen)
- Einzeiler: „Vergleicht Afimkibart mit Placebo bei rheumatoider Arthritis nach Vorbehandlung mit TNF- oder JAK-Hemmern.“ (106 Zeichen)
- source_hash: `88b0549a573604b5`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - „mittelschwer bis schwer“ fehlt; „nach Vorbehandlung“ verkürzt „unzureichendes Ansprechen oder Unverträglichkeit“ (genauere Fassung wäre 131 Zeichen).

### NCT07220564 (VOYAGER2)

- Kurztitel: „Inno8 bei Hämophilie A“ (22 Zeichen)
- Einzeiler: „Untersucht steigende Dosen von Inno8 (NNC0442-0344) zum Einnehmen bei Hämophilie A.“ (83 Zeichen)
- source_hash: `b8bfd936cbbc9f37`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Das Register nennt die Intervention „NNC0442-0344 A“, der Einzeiler schreibt „NNC0442-0344“ (wie im Muster 8.5). Zu entscheiden: genau wie im Register oder Code weglassen.

### NCT07322003 (PREVAiLS)

- Kurztitel: „Pridopidine bei ALS“ (19 Zeichen)
- Einzeiler: „Vergleicht Pridopidine mit Placebo bei Erwachsenen mit ALS.“ (59 Zeichen)
- source_hash: `38ee0091e0d1c020`
- Agenten-Gegenprüfung: ok

### NCT07412756 (RENEW-MDD-1)

- Kurztitel: „Brenipatide bei Depression“ (26 Zeichen)
- Einzeiler: „Vergleicht Brenipatide mit Placebo, jeweils zusätzlich zur Standardbehandlung, bei Depression.“ (94 Zeichen)
- source_hash: `9a8438f2f57cb03a`
- Agenten-Gegenprüfung: ok
- Hinweise für die menschliche Durchsicht:
  - Das Studienziel (Rückfall hinauszögern) wird nicht genannt. Eine Fassung mit „zur Rückfallvorbeugung“ wurde nicht übernommen, weil sie als Wirkungsversprechen gelesen werden kann.

### NCT07413939 (BREnnA)

- Kurztitel: „RO7771950 bei Brustkrebs (HER2-positiv)“ (39 Zeichen)
- Einzeiler: „Prüft RO7771950 gegen Tucatinib, je mit Trastuzumab und Capecitabine, bei fortgeschrittenem HER2-Brustkrebs.“ (108 Zeichen)
- source_hash: `a369825f2a489d9d`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Vergleicht RO7771950 mit Tucatinib, jeweils mit Trastuzumab und Capecitabine, bei HER2-positivem Brustkrebs.“
  - Grund: Der Einzeiler nannte allgemein HER2-positiven Brustkrebs; das Register beschränkt die Studie auf vorbehandelten, nicht operablen, lokal fortgeschrittenen oder metastasierten Brustkrebs. Wer im Frühstadium ist, hätte sich angesprochen fühlen können. „Prüft … gegen“ statt „Vergleicht … mit“ wegen der Länge; der Vergleichsarm bleibt genannt.
- Hinweise für die menschliche Durchsicht:
  - „vorbehandelt“ passt nicht mehr hinein; „HER2-Brustkrebs“ nach dem Muster „EGFR-Lungenkrebs“, der Kurztitel sagt „HER2-positiv“.

### NCT07422480 (ELRiSE MDS)

- Kurztitel: „Elritercept bei Blutarmut durch MDS“ (35 Zeichen)
- Einzeiler: „Vergleicht Elritercept mit Epoetin Alfa bei transfusionsbedürftiger Blutarmut durch Niedrigrisiko-MDS.“ (102 Zeichen)
- source_hash: `019f3ad8fb0e01d4`
- Agenten-Gegenprüfung: geändert
  - Einzeiler vorher: „Vergleicht Elritercept mit Epoetin Alfa bei Blutarmut durch MDS mit niedrigerem Risiko.“
  - Grund: „mit niedrigerem Risiko“ ließ sich als Eigenschaft der Behandlung lesen (vergleichende Sicherheitsaussage); gemeint ist die Risikogruppe des MDS („Lower Risk“). Außerdem fehlte, dass nur transfusionsbedürftige Erwachsene teilnehmen („Who Need Regular Blood Transfusions“).

## Menschliche Durchsicht: offen

Release-Tor vor einem Store-Release mit Kurztexten (Bauplan 8.5 Schritt 4, 13.2 P6 und PI, Entscheidung E5 a).

- Eine benannte Person liest alle 25 Kurztitel und Einzeiler gegen das Register: Treue zur Quelle, Verbote, Verständlichkeit. Die Hinweise oben nennen die Stellen, die eine genaue Prüfung brauchen.
- Sie hält hier fest: ihren Namen, das Datum und je NCT „unverändert“ oder „geändert: …“. Jede Änderung danach braucht `studienfinder texts check` ohne Befund und einen neu erzeugten Snapshot.
- `review_status` bleibt auch danach "unreviewed", weil diese Durchsicht keine fachlich-medizinische Prüfung ist. Die App kennzeichnet die Texte ohnehin als „Kurztext von KI erstellt“.
- Bis dahin ist der Start-Snapshot mit diesen Texten nur ein Entwicklungsstand und nicht für ein Store-Release freigegeben.

Name: noch niemand benannt. Datum: offen.

| NCT | Ergebnis der menschlichen Durchsicht |
|---|---|
| NCT04108936 | offen |
| NCT04928846 | offen |
| NCT05254171 | offen |
| NCT05384626 | offen |
| NCT05633654 | offen |
| NCT05786196 | offen |
| NCT06119581 | offen |
| NCT06128629 | offen |
| NCT06142760 | offen |
| NCT06201234 | offen |
| NCT06302777 | offen |
| NCT06324357 | offen |
| NCT06351592 | offen |
| NCT06429176 | offen |
| NCT06617884 | offen |
| NCT06667076 | offen |
| NCT06696183 | offen |
| NCT06767514 | offen |
| NCT06877143 | offen |
| NCT07137598 | offen |
| NCT07220564 | offen |
| NCT07322003 | offen |
| NCT07412756 | offen |
| NCT07413939 | offen |
| NCT07422480 | offen |
