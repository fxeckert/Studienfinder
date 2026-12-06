# App Store Connect – Eingaben für Studienfinder (Entwurf)

Stand 06.12.2026 (nach dem UI-Umbau „Weg“). Alle Platzhalter in `[eckigen Klammern]` füllt der Rechtsträger aus. Texte sind an den Formulierungsleitfaden (`docs/ios-app-spec.md`, Abschnitt 1) und die Leitplanken (`docs/ui-leitplanken.md`) gebunden: keine Aussagen über Eignung, Wirkung oder Nutzen, keine Scores, Prozente oder Ampelfarben bei Ergebnissen.

## 1. App-Informationen

| Feld | Wert |
|---|---|
| Name (≤ 30) | Studienfinder – Klinische Studien *(29 Zeichen; Markenrecherche DPMA/EUIPO vorher)* |
| Untertitel (≤ 30) | Studien in Deutschland finden *(29)* |
| Primäre Kategorie | Medizin |
| Sekundäre Kategorie | – (keine; „Gesundheit und Fitness“ würde nichts beitragen) |
| Primärsprache | Deutsch |
| Bundle-ID | `de.studienfinder.app` *(Platzhalter, an die Domain anpassen)* |
| SKU | `studienfinder-ios-1` |
| Preis | kostenlos, keine In-App-Käufe, keine Werbung |
| Verfügbarkeit | zunächst nur Deutschland (Studien mit deutschen Zentren, deutsche Oberfläche) |
| Copyright | © 2026 [Rechtsträger] |
| Inhalte Dritter | Ja: öffentliche Registerdaten von ClinicalTrials.gov (U.S. NLM), Nutzung nach deren Bedingungen, Quelle und Verarbeitung in der App offengelegt |
| Support-URL | https://[domain]/support |
| Marketing-URL | https://[domain] |
| Datenschutz-URL | https://[domain]/datenschutz |

## 2. Beschreibungstexte

**Werbetext (≤ 170, jederzeit änderbar):**
Finden Sie öffentlich registrierte klinische Studien mit Zentren in Deutschland – anhand Ihrer eigenen Angaben, die Ihr iPhone nie verlassen.

**Beschreibung (≤ 4000):**

Studienfinder hilft Ihnen, einen Überblick über rekrutierende klinische Studien mit Studienzentren in Deutschland zu bekommen.

So funktioniert es:
• Sie beantworten Schritt für Schritt kurze Fragen zu Ihrer Diagnose, Ihren Befunden und bisherigen Behandlungen – geführt für Lungenkrebs, Brustkrebs und ALS, für andere Erkrankungen über eine Diagnosenliste. „Weiß nicht“ ist immer eine gültige Antwort, und Sie können jederzeit später weitermachen.
• Die App vergleicht Ihre Angaben mit den Ein- und Ausschlusskriterien der Studien und ordnet sie ein: „Möglicherweise passend“, „Wahrscheinlich nicht passend“ (mit Begründung) oder „Anderer Krankheitsbereich“.
• Zu jeder Studie sehen Sie, welche Kriterien nach Ihren Angaben erfüllt sind, welche nicht und welche offen bleiben – immer mit dem Originaltext aus dem Register.
• Sie sehen die rekrutierenden Zentren mit Entfernung zu Ihrem Wohnort und können eine Nachricht an das Studienteam vorbereiten. Was darin steht, bestimmen Sie.
• Studien, über die Sie sprechen möchten, setzen Sie auf Ihre Merkliste. Die App stellt daraus Fragen fürs Arztgespräch zusammen; die Liste können Sie teilen oder drucken.

Ihre Daten bleiben bei Ihnen:
• Kein Konto, keine Anmeldung, keine Werbung, kein Tracking.
• Ihr Profil wird verschlüsselt nur auf diesem iPhone gespeichert. Der Abgleich läuft vollständig auf dem Gerät.
• Die App lädt nur die öffentlichen Studiendaten herunter – ohne jede Angabe über Sie.

Wichtig zu wissen:
• Studienfinder ist ein Informationswerkzeug. Ob Sie an einer Studie teilnehmen können und ob das für Sie sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt.
• Die Studiendaten stammen von ClinicalTrials.gov. Die Kriterien wurden mit Unterstützung künstlicher Intelligenz in prüfbare Regeln übersetzt. Diese Aufbereitung kann Fehler enthalten; die App zeigt deshalb immer den Originaltext und den Datenstand.
• Die deutschen Kurztitel und Kurzbeschreibungen der Studien sind von KI erstellt und so gekennzeichnet. Maßgeblich ist der Originaltext aus dem Register.
• Die App ersetzt keine ärztliche Beratung.

Zum Ausprobieren gibt es drei fiktive Beispielprofile.

**Schlüsselwörter (≤ 100, kommagetrennt, ohne Leerzeichen):**
`klinische Studie,Studie,Lungenkrebs,Brustkrebs,ALS,Onkologie,Krebs,Therapiestudie,Studienzentrum,Patient`
*(98 Zeichen; keine Markennamen Dritter, keine Wirkstoffnamen.)*

**Neuerungen (Version 1.0.0):** Erste Version.

## 3. Altersfreigabe (Fragebogen)

| Frage | Antwort |
|---|---|
| Medizinische oder behandlungsbezogene Informationen | **Häufig** |
| Alle übrigen Inhaltskategorien (Gewalt, Sexualität, Glücksspiel, Drogen …) | Keine |
| Uneingeschränkter Webzugang | Nein (nur Links zum Register in Safari) |
| Nutzergenerierte Inhalte / Kommunikation zwischen Nutzern | Nein |
| Werbung | Nein |
| Ergebnis | wird von Apple berechnet, voraussichtlich **16+** |

## 4. Erklärung zum regulierten Medizinprodukt

Antwort: **Nein** – begründet durch die schriftliche Zweckbestimmung (`docs/regulatorik/zweckbestimmung.md`) und, sobald vorhanden, die Statusentscheidung des BfArM. Bis zur Entscheidung des BfArM bleibt ein Restrisiko (siehe `docs/app-aufbau.md`, Abschnitt 6).

## 5. App-Datenschutz („Datenschutz-Etikett“)

**„Keine Daten erfasst“** – nur zulässig, wenn alle Bedingungen erfüllt sind:
1. Das CDN speichert keine Zugriffs-Logs mit IP-Adressen über die Auslieferung hinaus (Logs aus oder IP sofort gekürzt) – vertraglich und in der CDN-Konfiguration prüfen.
2. Keine Analyse-, Absturz- oder Werbe-SDKs (erfüllt: keine Drittanbieter-Abhängigkeiten).
3. Apple-Bordmittel (App Analytics, Absturzberichte) laufen nur mit Einwilligung über das System und zählen nach Apples Definition nicht als Erfassung durch den Entwickler.
4. Support-Mails: Nutzer schreiben freiwillig aus ihrer Mail-App. Nach Apples Kriterien für optionale Angaben voraussichtlich nicht angabepflichtig – vor der Einreichung in der App-Store-Connect-Hilfe „App privacy details“ nochmals prüfen; im Zweifel „Kontaktinformationen – E-Mail-Adresse – App-Funktionalität – nicht mit Identität verknüpft“ angeben.

Tracking: **Nein**. Privacy Manifest: `ios/Studienfinder/Resources/PrivacyInfo.xcprivacy`.

## 6. Export-Compliance

`ITSAppUsesNonExemptEncryption = NO` (in `ios/Config/Info.plist`). Begründung: Die App nutzt nur vom Betriebssystem bereitgestellte Kryptografie (CryptoKit: AES-GCM für das lokale Profil und den Export, Ed25519 zur Prüfung der Datensignatur; Keychain; HTTPS über URLSession). Verschlüsselung dient ausschließlich dem Schutz eigener Daten des Nutzers und der Integritätsprüfung, nicht der Kommunikation mit Dritten. Das fällt unter die Ausnahmen (Kategorie 5 Teil 2, Note 3/„exempt“). Vor der Einreichung mit der App-Store-Connect-Frage „Does your app use encryption?“ abgleichen; bei Unsicherheit „Ja – nur ausgenommene Verschlüsselung“ wählen.

## 7. DSA-Händlerstatus

Als UG/GmbH: **Händler (Trader)**. Öffentlich angezeigt werden Anschrift, Telefonnummer und E-Mail-Adresse des Rechtsträgers. Diese Angaben müssen mit dem Impressum übereinstimmen.

## 8. Screenshots

Pflichtgrößen 6,9" (iPhone 17 Pro Max) und – ab April 2027 – iPhone Duo. Inhalt nur mit **fiktiven** Profilen; die FIKTIV-Leiste bleibt sichtbar (Beispielprofil bzw. „Testdaten – keine echten Patientendaten“ bei den Eigenes-Profil-Screens). Vorlage sind die Screenshots aus `docs/ui-weg-bauplan.md` 12.3 (`docs/screenshots/ui-weg/`); für den Store werden sie in den Pflichtgrößen neu erzeugt.

Voraussetzungen:
- Der Engine-Fix MAIN-IMAGE ist umgesetzt (Ticket mit Priorität vor den Store-Screenshots, Bauplan 14.1 R1). Bis dahin zeigt `06-entdecken` die Studie NCT06302777 fälschlich unter „Möglicherweise passend“ und wird im Store nicht verwendet.
- Die menschliche Durchsicht der KI-Kurztexte ist abgeschlossen (`backend/data/display/REVIEW.md`), weil die Kurztitel in den Screenshots groß zu sehen sind.

Reihenfolge:
1. Entdecken (Beispiel Lungenkrebs, `06-entdecken`) mit Abschnitten, Datenstand und Pflicht-Hinweis
2. Studie (`07-studie`) mit neutralen Kacheln „offen / erfüllt / nicht erfüllt“ und KI-Kennzeichnung
3. Mein Weg (`04-mein-weg`) mit den fünf Stationen
4. Eine Frage (`05-frage`) mit Antwortkarten und „Weiß nicht“
5. Merkliste mit „Fragen fürs Arztgespräch“ (`09-merkliste`)
6. Datenschutz-Seite aus dem Onboarding (`03-onboarding-daten`, „Ihre Daten bleiben bei Ihnen“)

Bildunterschriften (ohne Versprechen): „Studien mit Zentren in Deutschland“, „Jedes Kriterium mit Originaltext“, „Schritt für Schritt eingeben“, „Eine Frage nach der anderen“, „Fürs Arztgespräch merken“, „Ihre Daten bleiben auf dem iPhone“.

## 9. App-Review-Informationen

- Anmeldung erforderlich: **Nein**.
- Kontakt: [Name, Telefon, E-Mail des Rechtsträgers].
- Notizen: siehe `docs/store/review-notes.txt` (Englisch, < 4000 Byte).
- Anhang (optional): Bildschirmaufnahme des Ablaufs mit Beispielprofil.

## 10. TestFlight

- Interner Test: sofort nach dem ersten Upload.
- Externer Test (Patientenorganisation, 2–3 Studienzentren): benötigt Beta-App-Review; Beschreibung „Was soll getestet werden?“:
  „Bitte probieren Sie die Beispielprofile und – wenn Sie möchten – ein eigenes Profil aus. Uns interessiert vor allem: Sind die Fragen und Begründungen verständlich? Fehlen Angaben im Profil? Wirkt eine Einordnung oder ein Kurztitel falsch? Melden Sie Auffälligkeiten über ‚Info › Fehler melden‘ – bitte ohne Gesundheitsdaten.“
- Beta-Feedback-E-Mail: [support@domain].
