# Antrag auf Entscheidung über die Einstufung als Medizinprodukt (§ 6 Abs. 2 MPDG) – Entwurf

> Entwurf zur Prüfung durch den Rechtsträger und anwaltliche Durchsicht; nicht versenden ohne Freigabe durch den Rechtsträger. Stand 06.12.2026: Funktionsbeschreibung und Anlage 2 an den UI-Umbau „Weg“ angepasst (Zweckbestimmung, Entwurf 0.2). Formvorgaben, Formular und Gebühren vorab auf der Website des BfArM prüfen (Abteilung Medizinprodukte, „Abgrenzung und Klassifizierung“); dort ist ggf. ein Online-Formular zu verwenden. Platzhalter in `[eckigen Klammern]`.

**An:** Bundesinstitut für Arzneimittel und Medizinprodukte (BfArM), Abteilung Medizinprodukte, Kurt-Georg-Kiesinger-Allee 3, 53175 Bonn
**Von:** [Rechtsträger, Anschrift, Ansprechperson, E-Mail, Telefon]
**Datum:** [ ]

**Betreff:** Antrag auf Entscheidung über die Einstufung des Produkts „Studienfinder“ (Software-App für iOS) nach § 6 Abs. 2 MPDG

Sehr geehrte Damen und Herren,

wir beantragen eine Entscheidung darüber, ob es sich bei der nachfolgend beschriebenen Software um ein Medizinprodukt im Sinne von Art. 2 Nr. 1 der Verordnung (EU) 2017/745 handelt.

## 1. Produkt

- Bezeichnung: Studienfinder, Version 1.0 (iOS-App, kostenlos, Vertrieb über den Apple App Store in Deutschland)
- Hersteller/Anbieter: [Rechtsträger]
- Zweckbestimmung: siehe Anlage 1 (vollständiger Wortlaut). Kurzfassung: „Informations- und Vermittlungsdienst zu öffentlich registrierten klinischen Studien. Die Software ordnet Registerangaben anhand selbst eingegebener Angaben vor; ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und die behandelnde Ärztin bzw. der behandelnde Arzt.“

## 2. Funktionsbeschreibung

1. Die App enthält öffentlich zugängliche Registerdaten von ClinicalTrials.gov zu rekrutierenden Studien mit Zentren in Deutschland (Titel, Kurzbeschreibung, Zentren, Kontakte, Ein- und Ausschlusskriterien).
2. Die Freitext-Kriterien werden vom Anbieter vorab mit Unterstützung eines KI-Sprachmodells in maschinenlesbare Regeln übersetzt. Dabei werden keine personenbezogenen Daten verarbeitet. Nicht eindeutig prüfbare Kriterien werden als „offen“ gekennzeichnet.
3. Zusätzlich erstellt der Anbieter vorab je Studie mit Unterstützung eines KI-Sprachmodells einen deutschen Kurztitel und einen Einzeiler.
   - Grundlage sind nur Registerangaben, ohne personenbezogene Daten.
   - Feste, maschinell geprüfte Regeln schließen Eignungs-, Wirksamkeits- und Werbeaussagen aus. Vor einem Release liest eine benannte Person die Texte gegen das Register.
   - Die App kennzeichnet sie als „Kurztext von KI erstellt“, der Originaltext ist einen Tipp entfernt.
4. Nutzerinnen und Nutzer geben freiwillig Angaben zu Diagnose, Befunden und Vorbehandlungen ein: Schritt für Schritt (eine Frage je Bildschirm, „Weiß nicht“ jederzeit möglich) oder in einer Übersicht.
   - Folgt eine Antwort aus einer früheren Angabe (z. B. Stadium IV → metastasiert), übernimmt die App sie sichtbar und nennt die Herleitung.
   - Die Angaben bleiben auf dem Gerät.
5. Eine deterministische, fest programmierte Logik vergleicht die Angaben mit den Regeln und zeigt je Studie, welche Kriterien nach den Angaben erfüllt, nicht erfüllt oder offen sind – jeweils mit Originaltext und Begründung.
   - Die Studien werden in „möglicherweise passend“, „wahrscheinlich nicht passend“ (mit Grund, sichtbar) und „anderer Krankheitsbereich“ gruppiert.
   - Innerhalb jeder Gruppe sortiert die App nach Entfernung zum nächsten rekrutierenden Zentrum, nicht nach Erfolgsaussicht. Ergebnisse erscheinen ohne Scores, Prozente oder Ampelfarben.
6. Die App zeigt rekrutierende Zentren mit Entfernung und kann eine Nachricht an das Studienteam vorbereiten, die die Nutzerin bzw. der Nutzer selbst versendet.
7. Studien lassen sich merken.
   - Aus den offenen Kriterien der gemerkten Studien stellt die App „Fragen fürs Arztgespräch“ zusammen.
   - Die Liste lässt sich als Text teilen oder drucken. Persönliche Angaben enthält sie nur, wenn die Nutzerin bzw. der Nutzer sie ausdrücklich einschaltet.
8. Die App gibt keine Diagnose, Therapieempfehlung, Prognose oder Aussage über Nutzen und Risiken. Sie weist auf jeder Ergebnis- und Detailseite darauf hin, dass die Eignung nur das Studienzentrum prüft.

Screenshots: Anlage 2. Methodik und gemessene Fehlerquoten der Regelaufbereitung: Anlage 3.

## 3. Unsere Einschätzung

Wir gehen davon aus, dass die Software **kein Medizinprodukt** ist:
- Ihr Zweck ist die Bereitstellung, Suche und Ordnung öffentlicher Informationen über klinische Studien und die Erleichterung der Kontaktaufnahme (vgl. MDCG 2019-11, Abschnitt 3.3 und Entscheidungsbaum: Software, die nur Daten speichert, archiviert, kommuniziert oder einfach sucht, ist kein Medizinprodukt).
- Sie dient nicht der Diagnose, Verhütung, Überwachung, Vorhersage, Prognose, Behandlung oder Linderung einer Krankheit; die Teilnahme an einer Studie wird ausschließlich durch das Studienzentrum nach eigener ärztlicher Prüfung entschieden.
- Die Vorordnung wendet veröffentlichte Kriterien auf selbst eingegebene Angaben an, ohne eigene medizinische Bewertung der Person.

Uns ist bewusst, dass die personenbezogene Vorordnung als Unterstützung einer Entscheidung über den Zugang zu einer Behandlung verstanden werden könnte. Daher bitten wir um eine verbindliche Entscheidung.

## 4. Anlagen

1. Zweckbestimmung (Dokumentversion [ ])
2. Screenshots der App (Stand UI-Umbau „Weg“, `docs/screenshots/ui-weg/` Nr. 01–19: Onboarding, Mein Weg, Frage, Entdecken, Studie, Merkliste, Bereit fürs Arztgespräch, Einstellungen, Info; Dunkelmodus, große Schrift, Querformat).
   - Alle Inhalte sind fiktiv. Jeder Screenshot mit Profil- oder Studieninhalt trägt die FIKTIV-Leiste (Beispielprofil oder „Testdaten – keine echten Patientendaten“).
   - Vor dem Versand neu erzeugen, wenn sich Zentrumsnamen oder die Engine geändert haben (z. B. nach dem Engine-Fix MAIN-IMAGE).
3. Methodik und Qualitätsbericht der Regelaufbereitung (Stufe 1: 25 Studien, 394 Kriterien; Qualitäts-Gate mit ärztlicher Prüfung vor dem Start)
4. Store-Beschreibung (Entwurf)
5. Formulierungsleitfaden

Für Rückfragen stehen wir gern zur Verfügung. Wir bitten um Mitteilung der anfallenden Gebühr vor Bearbeitung.

Mit freundlichen Grüßen
[Name, Funktion]
