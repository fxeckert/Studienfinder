# Bauplan: UI-Umbau Richtung B „Weg“

Stand 05.12.2026, Basis-Commit `4453ea1`, überarbeitet nach drei Gutachten (Leitplanken, Machbarkeit, Vollständigkeit; Abgleich in Abschnitt 15). Verbindlich für alle Umsetzungs-Agenten. Grundlagen:

- `docs/ui-leitplanken.md`
- `docs/regulatorik/zweckbestimmung.md`
- `docs/ios-app-spec.md` §1 (Formulierungsleitfaden)
- die Mockups B-Weg 1–5
- fünf Leserberichte: App-Gerüst, Profil, Ergebnisse, Daten, Mockups

Wo dieser Plan von einem Mockup abweicht, gilt der Plan. Die Gründe stehen in 1.3.

## 0 Lesehilfe

**Pfade und Pakete**
- Pfade ohne Präfix beziehen sich auf `ios/`.
- `App/…`, `DesignSystem/…`, `Features/…`, `Resources/…` meinen `ios/Studienfinder/…`.
- Zeilennummern beziehen sich auf den Stand `4453ea1`.
- P0 … P6 und PI sind die Arbeitspakete aus Abschnitt 13. Jede Datei gehört genau einem Paket. Eine Datei, die einem anderen Paket gehört, wird nicht angefasst.

**Mockups**
- Sie liegen flüchtig im Scratchpad: `/private/tmp/claude-501/s/779851169203/scratchpad/ui-canvas/project/B-Weg-{1-Start,2-Frage,3-Profil,4-Ergebnisse,5-Studie}.dc.html`, die PNGs unter `…/scratchpad/bweg-render/`.
- Alles, was daraus gebraucht wird, steht in diesem Dokument: Farben, Maße, SVG-Pfade, Texte. Der Plan ist ohne Scratchpad umsetzbar.
- Die Mockups setzen Nunito, die App nutzt SF Pro Rounded. Die Zeilen brechen deshalb anders um.

**Leserberichte:** Sie liegen nicht im Repo. Verweise wie „Profil-Bericht Risiko 6“ oder „Ergebnis-Bericht §4“ nennen nur die Herkunft einer Entscheidung. Alles, was für die Umsetzung nötig ist, steht in diesem Plan.

**Fiktive Beispielprofile** (`Resources/ExampleProfiles/`) – die einzigen Personendaten im ganzen Umbau:

| ID | Person | Geburtsdatum | Ort | Erkrankung |
|---|---|---|---|---|
| P1 `P1-nsclc-egfr` | Frau A. | 14.06.1965 | Köln | Lungenkrebs |
| P2 `P2-mamma-hr-pos` | Frau B. | 03.02.1972 | Frankfurt am Main | Brustkrebs |
| P3 `P3-als` | Herr C. | 30.09.1968 | München | ALS |

**Echte Zahlen statt Mock-Zahlen.** Python-Referenz, Snapshot 04.12.2026, Stichtag 05.12.2026:
- P1 hat die Abschnitte 2 / 13 / 10. Der Mock zeigt 1 / 4 / 10.
- Unter den 2 möglicherweise passenden Studien ist MAIN-IMAGE. Das ist ein bekanntes Engine-Problem und nicht Teil dieses Umbaus.
- COPERNICUS (NCT06667076) bei P1:
  - Kacheln 6 offen / 5 erfüllt / 0 nicht erfüllt
  - offene Kriterien: 2 „Können Sie beantworten“, 4 „Klärt das Studienzentrum“
  - nächstes rekrutierendes Zentrum: Stuttgart, ca. 288 km. Die Angabe „Köln · ca. 1 km“ im Mock ist falsch.

---

## 1 Ziel und Nicht-Ziele

### 1.1 Ziel

Die App wird so umgebaut, wie Richtung B es beschreibt: freundlich, fast spielerisch, mit wenig Text pro Screen und vielen flachen Illustrationen. Die Grenzen der Zweckbestimmung (Informationswerkzeug, kein Medizinprodukt) und der Leitplanken gelten weiter.

Messbare Ziele:
1. **Profil als Weg.** Ein „Weg“ mit 5 Stationen ersetzt die Formularliste: Über Sie, Erkrankung, Befunde, Therapien, Wohnort.
   - Am Ende steht der Zielknoten „Bereit fürs Arztgespräch“.
   - Pro Screen gibt es genau eine Frage mit großen Antwortkarten. „Weiß nicht“ ist gleichwertig.
   - Mit „Später weiter“ kann man jederzeit aufhören, ohne bestätigte Antworten zu verlieren.
2. **Tabs:** Mein Weg, Entdecken, Merkliste, Info. Die Einstellungen öffnet das Zahnrad auf „Mein Weg“.
3. **Entdecken** zeigt den Status nur in neutralen Abschnittsköpfen (Symbol + Text + Zahl).
   - Studienkarten mit Organ-Piktogramm, deutschem Kurztitel (KI-markiert), Kennung, „n Kriterien offen“ bzw. Grund, Ort und Merken.
   - Keine Ampel, kein Score.
4. **Studie** mit Kurztitel, Einzeiler und „Originaltext“ einen Tipp entfernt. Darunter:
   - drei gleich gewichtete Kacheln
   - „Können Sie beantworten“ und „Klärt das Studienzentrum“
   - „Mehr erfahren“ für alle Details
5. **Merkliste** mit „Fragen fürs Arztgespräch“ und „Liste teilen oder drucken“. Im Beispielmodus ist das Teilen gesperrt.
6. **Kein Funktionsverlust.** Jede heutige Funktion bleibt erreichbar:
   - jedes Profilfeld (Tabelle 5.9)
   - Kontakt-Vorlage mit allen Schutzmechanismen
   - Zentren und Karte
   - Export/Import
   - App-Sperre
   - Katalog-Banner und „Katalog aktualisieren“ (inkl. Pull-to-Refresh)
   - Originaltexte
   - Info: Methodik, Über die Daten, Quellen und Lizenzen, Impressum, Datenschutz, **Fehler melden**, Einstellungen-Link (Inventar 4.10)
7. **Barrierefreiheit:** Dynamic Type bis AX5, Kontrast AA, VoiceOver vollständig, Querformat und iPhone Duo.

### 1.2 Nicht-Ziele

- **Engine-Fix MAIN-IMAGE** (NCT06302777 erscheint bei P1 als „Möglicherweise passend“).
  - Ursache laut Daten-Bericht: Der Bereichsfilter zählt jede aktive Begleiterkrankung, bei P1 Bluthochdruck I10.90 → Cardiovascular (`engine.py:1075`, `MatchingEngine.swift:110`).
  - Dafür gibt es ein eigenes Ticket. Python, Swift und `conformance/` bleiben in diesem Umbau unverändert.
- **Keine Änderung an StudienfinderCore-Logik:** `MatchingEngine.rank` (`MatchingEngine.swift:149–162`), Evaluator, Konformitätserwartungen, Regelformat und `rule_schema_version` bleiben, wie sie sind. In Core kommt nur das passive Datenfeld `TrialEntry.displayTexts` dazu (Abschnitt 8).
- **Kein neues Feld im Engine-/Exportformat `Profile`.** Neue Zustände kommen nur in `StoredState` (Abschnitt 7).
- **Kein Nutzer-Backend, keine Konten, keine Serverdaten** (v1; Memory „Studienfinder ohne Nutzer-Backend“).
- **Kein Druck- oder Bindungsmechanismus:** keine Streaks, Erinnerungen, Mitteilungen, Abzeichen, Punkte, Countdowns.
- **Die deutschen Kurztexte werden hier nicht geschrieben.** Das macht Paket P6 nach den Regeln in 8.5. P5 baut nur Format und Pipeline.
- **Engine-Lücken:** grobe Stadien („IV“ gegen „IVA“), NYHA-Eingabe sowie die Katalogdiagnosen I26, Z94, I80/I82 und G45 kommen als Follow-up-Tickets (14.3).
  - Grund: Das sind Änderungen an Engine bzw. Katalog mit eigenem Prüfbedarf. Sie haben nichts mit der Oberfläche zu tun und würden die Konformitätssuite berühren.
- **Kein Nachbau der schwebenden Tab-Leiste ab iOS 26** (installiertes SDK: iOS 27.0). Die native Leiste bleibt, nur die Farben werden gesetzt.
  - Grund: Ein eigener Nachbau verliert Systemverhalten (VoiceOver-Rotor, große Schrift im Tab-Popover, Tastatur).

### 1.3 Abweichungen vom Mockup (entschieden)

| Nr | Mockup | Entscheidung | Grund |
|---|---|---|---|
| A1 | „6 Punkte offen“ (S4 Z. 52) | „6 Kriterien offen“ | „Punkte“ klingt nach Score oder Belohnung (Leitplanken Z. 22, 25) |
| A2 | Banner-Kurzform „Eignung prüft nur das Studienzentrum“ / „Stand 04.12.2026 · KI-aufbereitet“ | Titel „Die Eignung prüft nur das Studienzentrum“, Unterzeile „Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext“, **auf jeder Ergebnis- und Detailseite in voller Form** (keine Kompaktvariante, Regel 6.0) | Erfüllt Spec §1 Z. 20 und Zweckbestimmung §5 Z. 30 wörtlich, also keine Änderung an Spec oder Zweckbestimmung nötig; kostet eine Zeile. Überall das Datumsformat „Stand: …“ mit Doppelpunkt (`Wording.dataAsOf`, Wording.swift:32) |
| A3 | Haus-Symbol steht für das Studienzentrum (S1 Z. 95, S4 Z. 27, S5 Z. 53) | Zentrum: `building.2.fill` auf Sonnenkreis; das Haus nur noch für „Wohnort“ | Doppelbelegung vermeiden |
| A4 | „Wahrscheinlich nicht passend (4) – alle anzeigen“ mit 1 Karte | Alle Karten sichtbar, kompakte Karte | Das Onboarding sagt zu: nichts verstecken (`Wording.Onboarding.limitsVisible`, Wording.swift:90). „Anderer Krankheitsbereich“ bleibt eingeklappt wie heute |
| A5 | Fortschrittsleiste S2 | Die Leiste zeigt die Fragen der aktuellen Station; Stationen gibt es nur auf „Mein Weg“ | Passt zu „Frage 2 von 4“ |
| A6 | Weg endet bei Wohnort (S3 Z. 55) | Zielknoten „Bereit fürs Arztgespräch“ | Leitplanken Z. 15, Brief |
| A7 | NCT-Nummer fehlt im Studie-Kopf | Kennungszeile „COPERNICUS · NCT06667076 · Kurztext von KI erstellt“ | Wird fürs Arztgespräch und für den Betreff der Kontakt-Vorlage gebraucht |
| A8 | Grund als freie Paraphrase („nicht bei EGFR-Mutation“) | `summaryDe` des entscheidenden Kriteriums wörtlich (6.3) | Keine neue KI-Interpretationsebene |
| A9 | Katalog-Banner fehlen in S4 | `CatalogBanners` (DesignSystem/Banner.swift) bleiben, unter dem Pflicht-Banner | App-Review 2.5.2, eingeschränkter Betrieb |
| A10 | Radio ohne ausgewählten Zustand | Spezifiziert in 2.4 (`AnswerCard`) | — |
| A11 | Studie mit eigenem Profil nicht gemockt | Untere Leiste mit zwei Knöpfen: „Fürs Arztgespräch merken“ (primär, wechselt zu „Gemerkt“) und „Kontakt aufnehmen“ (sekundär); „Mehr erfahren“ als Listenzeile. Das Lesezeichen in der Werkzeugleiste gibt es nur im Beispielmodus (dort belegt `StartOwnProfileButton` die Leiste) | Auftrag verlangt beide Knöpfe; die Leitplanken stellen das Arztgespräch vor das Studienzentrum (Z. 15). Da „Mehr erfahren“ eine Listenzeile ist, bleiben zwei Knöpfe |
| A12 | Onboarding nur Seite 1 von 3 | Drei vollständige Seiten (4.2) | Pflichtinhalte: kein Medizinprodukt, Arzt, kein Backup, „Ich habe verstanden“ |
| A13 | Feste Höhen, 3-Spalten-Raster, Hero 318 pt | Überall `minHeight`; ab AX-Größen VStack; Hero verkleinerbar bzw. ausgeblendet | Dynamic Type, Querformat, Spec §0 |
| A14 | Tab-Leiste flach mit #3F5767 inaktiv | Native `TabView`; inaktive Farbe inkSecondary über `UITabBarAppearance` | Systemgrau hat nur 3,26:1 |
| A15 | „Kurztext KI-übersetzt“ | Vorschlag „Kurztext von KI erstellt“ (offene Entscheidung E2) | Es ist eine Verdichtung, keine Übersetzung |
| A16 | Mock-Daten (Köln 1 km, 1/4/10) | Nicht übernehmen; das Layout muss n Karten tragen | Echte Engine-Werte, siehe 0 |

---

## 2 Design-System

Alle neuen Dateien liegen unter `DesignSystem/` und gehören P0. Danach sind sie eingefroren. Ein Feature-Paket, das eine Variante braucht, baut sie lokal in seinem Feature-Ordner und meldet sie für PI zur Übernahme.

### 2.1 Farb-Tokens

**Ort der Tokens:** neue Datei `DesignSystem/Tokens/Palette.swift`.
- Alle Tokens sind `static let` vom Typ `Color`.
- Sie werden mit dem vorhandenen Helfer `Color(light:dark:)` gebaut (Theme.swift:58).
- Kontraste nach WCAG 2.x sind im Mock-Bericht berechnet.

```swift
enum Palette {
    static let ink            = Color(light: 0x102A3A, dark: 0xEAF2F5)
    static let inkSecondary   = Color(light: 0x3F5767, dark: 0xA8BEC8)
    static let accent         = Color(light: 0x0A5C86, dark: 0x7CC4F0)
    static let accentPressed  = Color(light: 0x084A6C, dark: 0xA3D6F5)
    static let onAccent       = Color(light: 0xFFFFFF, dark: 0x0B1F26)
    static let teal           = Color(light: 0x1F8A87, dark: 0x3FB5AF)
    static let onTeal         = Color(light: 0xFFFFFF, dark: 0x0D1B24)
    static let tealLight      = Color(light: 0x4FB3A6, dark: 0x6FCDC2)
    static let doneText       = Color(light: 0x0B5F63, dark: 0x72D8CB)
    static let sun            = Color(light: 0xFFC94A, dark: 0xFFC94A)
    static let onSun          = Color(light: 0x102A3A, dark: 0x102A3A)
    static let sunHalo        = Color(light: 0xFFE6A0, dark: 0x4A4122)
    static let sand           = Color(light: 0xFFF4D6, dark: 0x3A3015)
    static let page           = Color(light: 0xF4F9FA, dark: 0x0D1B24)
    static let pageGradientTop = Color(light: 0xE6F4F7, dark: 0x10242F)
    static let card           = Color(light: 0xFFFFFF, dark: 0x152833)
    static let tile           = Color(light: 0xE3F0F7, dark: 0x1B3442)
    static let pictoTile      = Color(light: 0xE6F4F7, dark: 0x1B3442)
    static let sky            = Color(light: 0xD9EFF6, dark: 0x16303D)
    static let border         = Color(light: 0xD5E6EB, dark: 0x2C4654)
    static let ring           = Color(light: 0x5E8794, dark: 0x86A9B5)
    static let track          = Color(light: 0xB9D3DB, dark: 0x35505E)
    static let pathOpen       = Color(light: 0x9DB8C2, dark: 0x5F7F8C)
    static let disabledFill   = Color(light: 0xC9DCE3, dark: 0x22394A)
    static let disabledLabel  = Color(light: 0x2E4452, dark: 0xA8BEC8)
    static let warning        = Color(light: 0x9A4D00, dark: 0xFFB36B) // nur Systemwarnungen, nie Studienstatus
    enum Illustration {
        static let lung       = Color(light: 0x9CCBE3, dark: 0x9CCBE3)
        static let path       = Color(light: 0xF7E7B8, dark: 0x5E5435)
        static let pathDash   = Color(light: 0xFFFFFF, dark: 0xCFC3A0)
        static let hillBack   = Color(light: 0xBFE6DC, dark: 0x1E4A45)
        static let hillMid    = Color(light: 0x8FD3C6, dark: 0x25625A)
        static let hillFront  = Color(light: 0x4FB3A6, dark: 0x2F7E73)
        static let treeA      = Color(light: 0x2E8F8A, dark: 0x3FA39C)
        static let treeB      = Color(light: 0x3BA597, dark: 0x5BBFB2)
        static let brown      = Color(light: 0x6B4F3A, dark: 0x8A6A50)
        static let skin       = Color(light: 0xA86B4C, dark: 0xA86B4C)
        static let hairGrey   = Color(light: 0xE3E8EC, dark: 0xE3E8EC)
        static let clothesBlue = Color(light: 0x0A5C86, dark: 0x3D8DBF)
        static let paper      = Color(light: 0xFFFFFF, dark: 0xDCE8ED) // Gesicht des Begleiters, Papier
        static let cloud      = Color(light: 0xFFFFFF, dark: 0xFFFFFF) // Deckkraft dunkel 0,18 über `cloudOpacity`
        static let stroke     = Color(light: 0x0A5C86, dark: 0x7CC4F0) // Linien in Icons auf sky/page/card/tile
        static let strokeInk  = Color(light: 0x102A3A, dark: 0xEAF2F5) // Linien auf sky/page/card/tile/Hügeln
        static let inkOnLight = Color(light: 0x102A3A, dark: 0x102A3A) // Linien/Punkte auf hellen Flächen (Regel 3.2)
        static let strokeOnLight = Color(light: 0x0A5C86, dark: 0x0A5C86) // Icon-Linien auf hellen Flächen
        static let docLine    = Color(light: 0x9DB8C2, dark: 0x5F7F8C)
    }
}
```

**Kontraste Text** (Mindestwert 4,5:1):

| Token | Hell | Dunkel |
|---|---|---|
| ink | auf page 13,98 · card 14,85 · sand 13,55 · tile 12,78 · sky 12,46 · sun 9,69 | auf page 15,44 · card 13,39 · tile 11,46 · sand 11,48 |
| inkSecondary | page 7,14 · card 7,58 · sand 6,92 · tile 6,52 · sky 6,36 | page 9,06 · card 7,85 · tile 6,72 · sand 6,73 |
| accent | page 6,85 · card 7,27 · pictoTile 6,46 | page 9,18 · card 7,96 · tile 6,81 |
| onAccent auf accent | 7,27 (gedrückt 9,52) | 8,89 (gedrückt 10,90) |
| doneText | page 6,99 · card 7,42 | page 10,34 · card 8,96 |
| disabledLabel auf disabledFill | 7,18 | 6,20 |
| onSun auf sun | 9,69 | 9,69 |

**Nicht-Text** (Mindestwert 3:1):
- teal: hell 3,92 auf page, 4,16 auf Weiß; dunkel 7,04
- ring: hell 3,68 / 3,91; dunkel 6,97
- onTeal auf teal: hell 4,16, dunkel 7,04
- Bewusst unter 3:1, weil reine Deko oder zusätzlich als Text kodiert:
  - border 1,28
  - track 1,48
  - pathOpen 1,96
  - Sonnenrahmen der aktuellen Station 1,53 (Zustand steht zusätzlich im Chip „Sie sind hier“)
  - tealLight 2,24
  - lung 1,55 (die Bronchien in accent tragen das Motiv)

**Farbregeln**
1. **Textfarben:** ink, inkSecondary, accent, doneText, onAccent, onSun, onTeal, disabledLabel. teal, tealLight, ring, track, pathOpen und border sind nie Textfarbe.
2. **Status ist neutral.** Abschnittsköpfe, Status-Chip und Kacheln nutzen ink/inkSecondary/accent. Es gibt keine Status-Grün/Orange/Rot-Paare (Leitplanken Z. 27).
3. **`Theme.Colors` bleibt als Kompatibilitätsschicht** (Theme.swift:27–53, P0 ändert die Werte, nicht die Namen):

| Name | neu |
|---|---|
| `possible`, `unlikely`, `otherArea` | `Palette.ink` |
| `open` | `Palette.inkSecondary` |
| `info` | `Palette.accent` |
| `warning` | `Palette.warning` |
| `secondaryText` | `Palette.inkSecondary` |
| `groupedBackground` | `Palette.page` |
| `cardBackground` | `Palette.card` |
| `onAccent` | `Palette.onAccent` |
| `shieldBackground` | `Palette.page` |

   PI entfernt die Statusnamen, wenn sie niemand mehr nutzt.
4. **Akzentfarbe des Systems:** `Resources/Assets.xcassets/AccentColor.colorset/Contents.json` wird von #1A6E8A/#5CC8DE auf #0A5C86/#7CC4F0 umgestellt (P0).
5. **Hintergründe:** Die Seite ist `Palette.page`, nicht `systemGroupedBackground`. Listen mit `.scrollContentBackground(.hidden)` + `.background(Palette.page)`.

### 2.2 Typografie

**Schriftart**
- `.fontDesign(.rounded)` wird an drei Stellen gesetzt:
  - an der Wurzel in `RootView.body` (RootView.swift:34) – P0
  - im eigenen Hosting-Controller des Privacy-Shields (PrivacyShield.swift:109, `ShieldRootView`) – P0
  - im `LockScreenView` (AppLock.swift:183) – **P1** (AppLock.swift gehört P1, 13.3)
- Sheets erben die Environment-Werte. Alerts und das Teilen-Sheet bleiben Systemschrift.

**Stile** – neue Datei `DesignSystem/Tokens/Typography.swift`, nur mit Text-Styles, damit Dynamic Type immer gilt:

```swift
enum Typo {
    static let display      = Font.title.bold()                 // „Mein Weg“, „Studien entdecken“, Start-H1 (+ .tracking(-0.3))
    static let question     = Font.title2.bold()                // Fragetitel
    static let trialTitle   = Font.title2.bold()                // Studientitel
    static let tileNumber   = Font.title2.bold()                // Zahl in Kachel
    static let answerTitle  = Font.title3.bold()                // Antwortkarte, „2 von 5 Stationen“
    static let button       = Font.headline.bold()              // Primärbutton, Stationstitel, Markenname, CTA
    static let body         = Font.body                         // Fließtext (+ .lineSpacing(2))
    static let cardTitle    = Font.callout.bold()               // Kartentitel, Abschnittstitel, Listenzeile, Leistenknöpfe
    static let link         = Font.callout.weight(.semibold)    // Textlink
    static let secondary    = Font.subheadline                  // Sprechblase, Unterzeilen, Einzeiler, Hinweise
    static let bannerTitle  = Font.subheadline.bold()
    static let meta         = Font.subheadline.weight(.semibold) // „6 Kriterien offen“, Ort, Stationsstatus, Chips
    static let chip         = Font.subheadline.weight(.medium)
    static let badge        = Font.subheadline.bold()           // Zahl-Badge, „Originaltext“
    static let footnote     = Font.footnote                     // Kennungszeile, Banner-Unterzeile
    static let hereChip     = Font.footnote.bold()              // „Sie sind hier“
    static let fictional    = Font.caption.bold()               // FIKTIV (+ .tracking(0.6))
    static let aiTag        = Font.caption.bold()
}
```

**Gewichte:** Nunito 800 → `.bold`, 700 → `.semibold`, 600 → `.medium`. Nie `.heavy`.

**Dynamic Type bis AX5:**
- Kein `.dynamicTypeSize(...)`-Deckel in der App. Ausnahme ist die native Tab-Leiste; dort regelt das System.
- Alle Höhen sind `minHeight`.
- Mehrzeilige Texte bekommen `.fixedSize(horizontal: false, vertical: true)`.
- Umbruchregeln je Komponente stehen in 11.2.

**Illustrationsgrößen:**
- Größen mit `@ScaledMetric(relativeTo:)`, gedeckelt mit `min(wert, deckel)`:
  - Antwort-Piktogramm 68 rel. `.title3`, Deckel 96
  - Karten-Piktogramm 52 rel. `.callout`, Deckel 72
  - Stations-Icon 56 rel. `.headline`, Deckel 72
- Dekorative Szenen skalieren mit der Breite. Ab `dynamicTypeSize.isAccessibilitySize` werden sie ausgeblendet oder auf eine Höhe von 96 begrenzt (11.2).

### 2.3 Abstände, Radien, Rahmen, Tippflächen

**`Theme.Spacing`** (Theme.swift:11–19) wird um `s6 = 6`, `s10 = 10`, `s14 = 14`, `s18 = 18` ergänzt. Die bestehenden Namen bleiben: xxs 2, xs 4, s 8, m 12, l 16, xl 24, xxl 32.
- Seitenrand horizontal: 16
- Karteninnenabstand: 12
- Abstand zwischen Antwortkarten: 12
- Abstand zwischen Listenzeilen: 8
- Kachelraster: 8

**Neu in Theme.swift:**
```swift
enum Radius { static let hero: CGFloat = 28, progressCard: CGFloat = 24, station: CGFloat = 22, card: CGFloat = 20,
              button: CGFloat = 18, bar: CGFloat = 16, tile: CGFloat = 14, fictional: CGFloat = 8, aiTag: CGFloat = 5 }
enum Stroke { static let hairline: CGFloat = 1, answer: CGFloat = 2, fictional: CGFloat = 1.5 }
enum MinHeight { static let tap: CGFloat = 44, primary: CGFloat = 56, bar: CGFloat = 52, listRow: CGFloat = 56,
                 cta: CGFloat = 64, tile: CGFloat = 72, station: CGFloat = 84, answer: CGFloat = 92 }
```
- `Theme.cornerRadius` (12) und `minTapTarget` (44) bleiben.
- `cardStyle()` (Theme.swift:86) wird auf `Palette.card`, 1 pt `Palette.border` und Radius `card` umgestellt. Die Signatur bleibt, weil 7 Dateien sie nutzen.

**Rahmen:**
- 1 pt `border`: Karten, Chips, runde Knöpfe, Listenzeilen, Badges, obere Kante der unteren Leiste
- 2 pt `border`: Antwortkarte
- 2 pt `sun`: aktuelle Station
- 2 pt `accent`: Sekundärknopf
- 1,5 pt `ink` gestrichelt `[4,3]`: FIKTIV
- 1 pt `inkSecondary`: KI-Tag

**Schatten:** nur auf der aktuellen Station, `.shadow(color: Palette.ink.opacity(0.08), radius: 7, x: 0, y: 4)`. Im Dunkelmodus kein Schatten.

### 2.4 Komponenten

**Regeln für alle Komponenten**
- Eine Datei pro Komponente unter `DesignSystem/Components/`.
- Alle Texte kommen als Parameter oder aus `Wording`. Keine Komponente liest Gesundheitsdaten selbst.
- Ausnahme: `StartOwnProfileButton` und `exampleProfileMarker`. Beide brauchen das `AppModel`, wie heute.

| Datei | Signatur | Aufbau und Verhalten |
|---|---|---|
| `PrimaryButtonStyle.swift` | `struct PrimaryButtonStyle: ButtonStyle { enum Size { case regular, bar }; var size: Size = .regular }` · `extension ButtonStyle where Self == PrimaryButtonStyle { static var primary: Self; static var primaryBar: Self }` | **regular:** volle Breite, minHeight 56, Radius 18, Fläche accent, Label `Typo.button` in onAccent. **bar:** minHeight 52, Radius 16, `Typo.cardTitle`. **Gedrückt:** accentPressed. **Deaktiviert:** disabledFill/disabledLabel. Die alten `PrimaryActionButtonStyle`/`.primaryAction` (Theme.swift:101–138) werden zu Weiterleitungen auf `.primary` |
| `SecondaryButtonStyle.swift` | `struct SecondaryButtonStyle: ButtonStyle { var fullWidth = false }` · `static var secondary`, `static var secondaryFullWidth` | minHeight 52, Innenabstand 0/14, 2 pt accent, Radius 16, Fläche card, Label accent `Typo.cardTitle`. `SecondaryActionButtonStyle` (Theme.swift:123) leitet auf `.secondaryFullWidth` weiter; `role` wird durchgereicht |
| `TextLinkButtonStyle.swift` | `struct TextLinkButtonStyle: ButtonStyle { var small = false }` · `static var textLink`, `static var textLinkSmall` | accent, `Typo.link` (small: `Typo.badge`), minHeight 44, `contentShape(Rectangle())`. Mit `@Environment(\.accessibilityShowButtonShapes)` zusätzlich unterstrichen |
| `RoundIconButton.swift` | `RoundIconButton(systemImage: String, accessibilityLabel: String, isSelected: Bool? = nil, action: @escaping () -> Void)` | 44×44, Kreis card, 1 pt border, Icon accent 20 pt. Bei `isSelected != nil` meldet er den Trait `.isSelected` und wechselt auf das Symbol `…​.fill`. `.accessibilityShowsLargeContentViewer` mit Symbol und Label (für Werkzeugleisten). Haptik 2.5 |
| `AnswerCard.swift` | `AnswerCard(title: String, subtitle: String? = nil, pictogram: AnswerPictogram.Kind? = nil, selection: AnswerCard.Selection = .single, isSelected: Bool, isEnabled: Bool = true, action: @escaping () -> Void)`; `enum Selection { case single, multiple }` | HStack (Abstand 14, Innenabstand 12, minHeight 92), card, 2 pt border, Radius 20. Inhalt: Piktogramm 68 · VStack (Titel `Typo.answerTitle`, Unterzeile `Typo.secondary` inkSecondary) · Auswahlmarke 24 mit Rand 6. **Unausgewählt:** Ring 2 pt `ring` (single) bzw. Rundquadrat r 6 (multiple). **Ausgewählt:** Kartenrahmen 2 pt accent; Marke gefüllt accent mit card-Punkt r 5 (single) bzw. Haken in onAccent (multiple). **Gedrückt:** scale 0,98 (nicht bei Reduce Motion). VoiceOver: ein Element, Label „Titel, Unterzeile“, Trait `.isButton` + `.isSelected` |
| `TriStateRow.swift` | `TriStateRow(title: String, subtitle: String? = nil, value: TriState?, deselectHint: String? = nil, idPrefix: String, onSelect: @escaping (TriState) -> Void)`; `enum TriState: String, Hashable, Sendable { case yes, no, unknown }` | Für Matrixfragen (Infektionen, ALS-Hilfsmittel) und Notizen. Titel `Typo.cardTitle`, darunter drei gleich breite Knöpfe „Ja“, „Nein“, „Weiß nicht“ (minHeight 44, Kapsel; ausgewählt: Fläche accent + onAccent und Haken-Symbol). Ab AX-Größen stehen die Knöpfe untereinander. IDs `{idPrefix}.yes/.no/.unknown`. **VoiceOver:** Container `.accessibilityElement(children: .contain)` mit Label = Titel; die Knöpfe heißen nur „Ja“, „Nein“, „Weiß nicht“ (die lange Frage wird nicht wiederholt), Trait `.isSelected`; auf dem gewählten Knopf der Hinweis `deselectHint` (bei Notizen „Erneut tippen entfernt die Notiz“) |
| `QuestionProgressBar.swift` | `QuestionProgressBar(total: Int, current: Int, label: String)` (current 0-basiert) | Breite flexibel, Höhe 30. Bei `total ≤ 8` Knoten bei x = 15 + i·(w−30)/(n−1). **erledigt:** r 11 teal mit Haken (onTeal). **aktuell:** r 13 sun, 2 pt ink, Mittelpunkt r 4 ink. **offen:** r 10 card mit gestricheltem Ring `ring` `[4,4]`. Spur gestrichelt `track`, erledigtes Segment teal 4 pt. Bei `total > 8` eine durchgehende Spur mit teal-Anteil und nur dem aktuellen Knoten. Darunter (Abstand 6) das Label `Typo.meta` inkSecondary, z. B. „Station Befunde · Frage 2 von 4“. Grafik `accessibilityHidden`, das Label trägt die Information |
| `CompanionBubble.swift` | `CompanionBubble(_ text: String)` | HStack unten ausgerichtet, Abstand 10. Links `CompassCompanion(size: .large)` 54×62, rechts die Blase: card, 1 pt border, `UnevenRoundedRectangle(topLeadingRadius: 18, bottomLeadingRadius: 6, bottomTrailingRadius: 18, topTrailingRadius: 18)`, Innenabstand 10/14, `Typo.secondary` ink. Figur `accessibilityHidden`, die Blase ist normaler Text |
| `StationRow.swift` | `StationRow(title: String, glyph: StationIcon.Glyph, state: StationRow.State, position: StationRow.Position, action: @escaping () -> Void)`; `enum State: Equatable { case done, current(remaining: Int), open(detail: String), locked(detail: String), example }`; `enum Position { case first, middle, last }` | minHeight 84. Links eine 88 pt breite Pfadspalte mit dem Segment `PathColumnSegment` (3.2 D4): bis zur aktuellen Station teal 4 pt, danach `pathOpen` 3 pt `[2,7]`. Icon 56 (`StationIcon`), Titel `Typo.button`, Statuszeile `Typo.meta`. **done:** Haken 14 + „Erledigt“ in doneText. **current:** card, 2 pt sun, Radius 22, Schatten, Chip „Sie sind hier“ (sun, `Typo.hereChip` onSun) + „Noch {n} Fragen“ (bei n = 1 „Noch 1 Frage“), Chevron ink, `.accessibilityValue("Sie sind hier")`. **open/locked:** gestrichelter Kreis 14 inkSecondary + „Offen · {detail}“. **example:** Chip „Beispiel“ (1 pt ink gestrichelt, wie FIKTIV). Ganze Zeile ist ein Button. VoiceOver nach 11.3: Label „Station {Titel}“, Wert = Statuszeile (z. B. „Sie sind hier, noch 3 Fragen“), Hinweis „Öffnet den Steckbrief“ |
| `ProgressCard.swift` | `ProgressCard(title: String, text: String, showsIllustration: Bool = true)` | minHeight 118, Radius 24, Fläche sky, `PathProgressScene` rechts (`accessibilityHidden`). Textblock links mit Innenabstand 18, maximal 200 breit (ab AX volle Breite, Szene ausgeblendet): Titel `Typo.answerTitle`, Text `Typo.secondary` inkSecondary |
| `InfoChip.swift` | `InfoChip(systemImage: String, text: String)` | Kapsel card, 1 pt border, Innenabstand 6/12, Icon 16 accent, Text `Typo.chip` inkSecondary. Mehrere Chips umbrechen in einem `FlowLayout` (gleiche Datei, `struct FlowLayout: Layout`, Abstand 8) |
| `MandatoryNoticeBanner.swift` | `MandatoryNoticeBanner(dataAsOf: CalendarDate?)` · `struct MandatoryNoticeSheet: View { init(dataAsOf: CalendarDate?) }` (holt das Modell über `@Environment(AppModel.self)`) | Button, minHeight 56, Innenabstand 6/12, Abstand 10, Radius 16, Fläche sand. Links Icon 28 (sun-Kreis mit `building.2.fill` in onSun). Titel `Wording.Notice.title` (`Typo.bannerTitle`), Unterzeile `Wording.Notice.subtitle(dataAsOf)` (`Typo.footnote` inkSecondary), rechts `info.circle` 18 ink. Tippen öffnet `MandatoryNoticeSheet` (`.presentationDetents([.medium, .large])`, Inhalt 6.1). **Keine Kompaktvariante:** Titel und Unterzeile stehen auf jeder Seite (Spec §1 Z. 20, Zweckbestimmung §5 Z. 30). ID `notice.mandatory`. VoiceOver: ein Element „{Titel}. {Unterzeile}“, Hinweis „Öffnet weitere Hinweise“ |
| `SectionHeader.swift` | `SectionHeader(section: ResultSection, count: Int, style: SectionHeader.Style = .plain, onInfo: (() -> Void)? = nil)`; `enum Style { case plain, disclosure(isExpanded: Binding<Bool>) }` | HStack (Abstand 10, Rand 16/0/8): `SectionStatusSymbol(section)` 36, Titel `Typo.cardTitle`, Badge (Kapsel card, 1 pt border, Innenabstand 0/9, `Typo.badge`), optional `info.circle` (44er Tippfläche, Label „Erklärung zu {Titel}“). Trait `.isHeader`, VoiceOver-Label „{Titel}, {n} Studien“ (bei 1 „1 Studie“). **disclosure:** Button, minHeight 56, card, 1 pt border, Radius 18, Chevron 14×10 inkSecondary, Wert „eingeklappt/ausgeklappt“. IDs vergibt der Aufrufer (`results.section.<section>`) |
| `TrialCard.swift` | `TrialCard(model: TrialCardModel, showsStatusChip: Bool = false, save: TrialCard.SaveControl?)`; `struct SaveControl { let isSaved: Bool; let toggle: () -> Void }` | card, 1 pt border, Radius 20, Innenabstand 12, VStack (Abstand 8). **Kopf:** `OrganPictogram(topic)` 52 · Titel `Typo.cardTitle` (bei englischem Rückfall `Text(registryEnglish:)`) · Kennungszeile `Typo.footnote` inkSecondary + `AITag` (nur wenn `isAIText`); rechts 36 frei. **Fuß:** `Typo.meta` inkSecondary, links Fußtext, rechts `PlaceLine`. **Variante Grund:** Grundzeile in ink, maximal 3 Zeilen, ohne Ort. Optional `StatusChip` (nur wenn `section != nil`). **Footer `.evaluating`:** „Wird ausgewertet …“ ohne Status und ohne Ort. Merken als `RoundIconButton("bookmark")` oben rechts (top 4, trailing 4), **außerhalb** des Link-Labels überlagert. Der Aufrufer legt die Karte in `NavigationLink(value: TrialRoute)` mit `.buttonStyle(.plain)` in ein `LazyVStack`, nicht in eine `List` (Konflikt der Tippflächen). VoiceOver: Link-Element mit dem Label `model.accessibilityText` (ein `Text`, kein `String`: der Titel geht beim englischen Rückfall als `Text(registryEnglish:)` hinein, damit das Sprachattribut erhalten bleibt; Muster 11.3); der Merken-Knopf ist ein eigenes Element mit „{Kennung} merken“ / „{Kennung} von der Merkliste entfernen“ |
| `AITag.swift` | `AITag()` | Text „KI“, Innenabstand 0/5, 1 pt inkSecondary, Radius 5, `Typo.aiTag`. `accessibilityHidden(true)`; die Information steht im Label der Karte |
| `FictionalBadge.swift` | `FictionalBadge(personLine: String? = nil)` | „FIKTIV“ mit Innenabstand 2/8, 1,5 pt ink gestrichelt, Radius 8, `Typo.fictional`; daneben (Abstand 8) die Personenzeile `Typo.secondary` inkSecondary, z. B. „Frau A., 61, Lungenkrebs“. VoiceOver: „Fiktives Beispielprofil – keine echten Patientendaten. {Personenzeile}“ |
| `CriteriaTiles.swift` | `CriteriaTiles(counts: CriteriaCounts, onSelect: ((CriterionTileKind) -> Void)? = nil)` | Raster aus 3 gleichen Spalten (Abstand 8), ab AX ein VStack. Kachel: minHeight 72, Innenabstand 10, Radius 16, Fläche tile, kein Rahmen. Inhalt: `CriteriaTileSymbol(kind)` 24 + Zahl `Typo.tileNumber` ink, darunter Label „offen“ / „erfüllt“ / „nicht erfüllt“ `Typo.meta` inkSecondary. Alle drei gleich gestaltet. Mit `onSelect` ist jede Kachel ein Button. Label „{n} Kriterien offen“; bei n = 1 „1 Kriterium offen“. Darüber die Überschrift „Kriterien nach Ihren Angaben“ (`.isHeader`) |
| `ListRowLabel.swift` | `ListRowLabel(title: String, subtitle: String? = nil, count: Int? = nil, countLabel: String? = nil, symbol: RowSymbol.Kind? = nil, systemImage: String? = nil, isDone: Bool? = nil)` | Label für `Button`/`NavigationLink`. minHeight 56, Innenabstand 0/14/0/8, Abstand 10, card, 1 pt border, Radius 18. Icon 40, Titel `Typo.cardTitle`, optional Unterzeile `Typo.secondary` inkSecondary, Badge ohne Fläche (`Typo.badge`), Chevron 10×16 inkSecondary. `isDone == true`: Haken `StationStatusIcon(.done)` + Wert „erledigt“. VoiceOver-Label „{Titel}, {countLabel}“, z. B. „Können Sie beantworten, 2 Kriterien“; ohne `countLabel` „{Titel}, {n}“ |
| `StatusChip.swift` | `StatusChip(section: ResultSection)` | Kapsel card, 1 pt border, Innenabstand 4/10/4/6, `SectionStatusSymbol(section, small: true)` 20 + Titel `Typo.meta` ink. VoiceOver: ein Element „Status: {Titel}“ |
| `PlaceLine.swift` | `PlaceLine(text: String, action: (() -> Void)? = nil)` · `extension PlaceLine { static func text(trial: TrialEntry?, match: TrialMatch?) -> String }` | SF `mappin` 12 in accent + Text `Typo.meta`, Abstand 4. Nicht `location.fill`, weil das GPS suggeriert. Mit `action` ein Button mit minHeight 44 und `contentShape(Rectangle())`. **`text(trial:match:)`** (eingefroren, von P3 und P4 genutzt): `match.nearestSite` vorhanden → „{city} · {ResultsFormat.distance(km:)}“, z. B. „Stuttgart · ca. 288 km“; sonst rekrutierende Zentren (`trial.sitesDe.filter(RuleCodes.isRecruiting)`) „{n} Zentren in Deutschland“ / „1 Zentrum in Deutschland“; 0 → „Kein rekrutierendes Zentrum in Deutschland“ |
| `BottomActionBar.swift` | `extension View { func bottomActionBar<Bar: View>(@ViewBuilder _ bar: () -> Bar) -> some View }` · `struct ActionBarScrollView<Content: View, Bar: View>: View { init(@ViewBuilder content: () -> Content, @ViewBuilder bar: () -> Bar) }` | Leiste: Fläche card, 1 pt border oben, Innenabstand 10/16, HStack (Abstand 10); ab AX ein VStack. `bottomActionBar` legt sie per `.safeAreaInset(edge: .bottom)` an. **`ActionBarScrollView`** ist der Standard für alle scrollenden Screens mit Leiste: normal `ScrollView` + `bottomActionBar`; bei `verticalSizeClass == .compact` **und** AX-Größe steht die Leiste am Ende des Scrollinhalts, damit sie den Inhalt nicht verdeckt. Wo dieser Plan „`bottomActionBar`“ sagt, ist diese Leiste gemeint |
| `PageDots.swift` | `PageDots(count: Int, current: Int)` | aktiv 22×8 accent, inaktiv 8×8 `ring`, Radius 4, Abstand 6. VoiceOver „Seite {n} von {count}“ |
| `BrandHeader.swift` | `BrandHeader()` | `AppLogo` 30 + „Studienfinder“ `Typo.button`, Abstand 10, minHeight 32 |
| `EmptyStateView.swift` | `EmptyStateView<Art: View>(title: String, text: String?, actionTitle: String? = nil, action: (() -> Void)? = nil, @ViewBuilder illustration: () -> Art)` | Zentriert, Illustration höchstens 160 hoch (ab AX ausgeblendet), Titel `Typo.answerTitle`, Text `Typo.secondary`, Knopf `.primary` |
| `StartOwnProfileButton.swift` | `StartOwnProfileButton(model: AppModel, style: StartOwnProfileButton.Style = .secondary)`; `enum Style { case secondary, primary, primaryBar, ctaCard }` | **Verschoben** aus `Features/Profile/Views/ProfileComponents.swift:106–125`; Logik und Rückfrage (`confirmationDialog`) unverändert, ID `profile.startOwnProfile` bleibt. Die Texte ziehen mit nach `Wording.StartOwnProfile` (bisher `ProfileWording.startOwnProfileTitle/Message`, ProfileWording.swift:31–33, P2-Datei); neue Rückfrage-Nachricht: „Das Beispielprofil wird geschlossen, gemerkte Studien und Notizen des Beispiels werden verworfen. Sie beginnen mit einem leeren Profil, das verschlüsselt nur auf diesem iPhone gespeichert wird.“ **ctaCard:** minHeight 64, Innenabstand 6/14/6/6, Radius 18, Fläche pictoTile, `CTAScene` 64×52, Text accent `Typo.button` „Eigenes Profil anlegen“, Chevron accent |
| `ExampleProfileMarker.swift` | `extension View { func exampleProfileMarker(_ isActive: Bool) -> some View }` | **Verschoben** aus RootView.swift:161–176 zusammen mit `ExampleProfileStrip` (:130–159); die Signatur bleibt. **Bleibt eine gepinnte Leiste** (`safeAreaBar(edge: .top)` ab iOS 26, sonst `safeAreaInset`, wie heute), **nicht** in der Navigationsleiste: Sie wächst mit Dynamic Type und verdrängt den Seitentitel nicht. Neuer Inhalt: `FictionalBadge` + Text „{examplePersonLine} – keine echten Patientendaten“ (z. B. „Frau A., 61, Lungenkrebs – keine echten Patientendaten“); ab AX-Größen Kurzform „FIKTIV · Frau A.“ (wie heute `exampleBannerShort`). Bei der DEBUG-Fixture (4.8) „Testdaten – keine echten Patientendaten“. Person aus `@Environment(AppModel.self)`. Fläche page, untere Kante 1 pt border. VoiceOver immer der volle Text. ID `banner.exampleProfile`. Aufrufer übergeben immer `model.showsFictionalMarker` (4.7) |
| `SFCard.swift` | `extension View { func sfCard(radius: CGFloat = Theme.Radius.card, padding: CGFloat = Theme.Spacing.m) -> some View }` | Fläche card, 1 pt border |

**Weitere Änderungen, die P0 in bestehenden Dateien macht:**
- **`Text(registryEnglish:)`** zieht aus `Features/Results/ResultsComponents.swift:112–119` nach `DesignSystem/Text+Registry.swift`. Grund: SitesView, TrialDetail, ResultsView, CriterionViews und ContactView nutzen es, und das sind Dateien zweier Pakete (P3, P4).
- **`ResultSection`** (StatusBadge.swift:13–59):
  - `systemImage` wird neutral: `possible` → `doc.text.magnifyingglass`, `unlikely` → `minus.circle`, `otherArea` → `map`
  - `color` wird `Palette.ink`
  - Neu: `var symbolKind: SectionStatusSymbol.Kind`
- **`StatusBadge`** (StatusBadge.swift:61–84): neutrale Darstellung wie `StatusChip`. Die API bleibt (AppModel, Methodology, TrialDetail und ResultsView nutzen ihn).
- **`CriterionBadge`** (StatusBadge.swift:86–117): Glyphen aus `CriteriaTileSymbol` (Haken / Minus / Fragezeichen am Dokument) in ink, Text unverändert. Kein Grün, Orange oder Gelb mehr.
- **`DisclaimerFooter`** (StatusBadge.swift:150–177): Die API bleibt. Er zeigt nun `MandatoryNoticeBanner(dataAsOf:)` und darunter den Fehlerhinweis. Das ist der Rückfall für Info und Methodik.
- **`NoticeBanner`/`CatalogBanners`** (Banner.swift): Flächen card/sand, Radius 16, Symbole unverändert.

### 2.5 Haptik und Animation

**Gemeinsame Hilfen** in der neuen Datei `DesignSystem/Tokens/Motion.swift`:

```swift
enum Motion {
    static func standard(_ reduceMotion: Bool) -> Animation? { reduceMotion ? nil : .easeOut(duration: 0.25) }
    static func questionTransition(_ reduceMotion: Bool) -> AnyTransition {
        reduceMotion ? .opacity : .asymmetric(insertion: .move(edge: .trailing).combined(with: .opacity),
                                              removal: .move(edge: .leading).combined(with: .opacity))
    }
    /// Reine Entscheidung, testbar ohne UI (`MotionTests`, 12.1): Fehler-Haptik immer, Bestätigungen nur ohne Reduce Motion.
    static func feedbackEnabled(isError: Bool, reduceMotion: Bool) -> Bool { isError || !reduceMotion }
}
extension View { func pressScale(_ isPressed: Bool) -> some View } // 0,98, nur ohne Reduce Motion
extension View {
    /// Haptik für Eingabe-Bestätigungen; liest `accessibilityReduceMotion` und ist dann aus (Leitplanken Z. 14).
    func gentleFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View
}
```

| Ereignis | Haptik | Animation (ohne „Bewegung reduzieren“) | Mit „Bewegung reduzieren“ |
|---|---|---|---|
| Antwortkarte wählen | `.gentleFeedback(.selection, trigger:)` | Rahmen/Marke 0,25 s, Druck 0,98 | sofort, kein Skalieren, keine Haptik |
| „Weiter“ gespeichert | `.gentleFeedback(.success, trigger:)` nur am Stationsende, sonst keine | Fragewechsel `Motion.questionTransition` | Überblenden, keine Haptik |
| Station erledigt (`StationDoneView`) | `.gentleFeedback(.success, …)` | Haken zeichnet sich (trim 0 → 1, 0,4 s), Pfadsegment füllt sich | statisch, keine Haptik |
| „Mein Weg“ erscheint | – | erledigtes Pfadsegment zeichnet sich einmal (0,6 s), nur beim ersten Erscheinen pro Sitzung | statisch |
| Merken an/aus | `.gentleFeedback(.impact(weight: .light), trigger:)` | Symbolwechsel `.contentTransition(.symbolEffect(.replace))` | ohne Effekt, keine Haptik |
| Speicherfehler | `.sensoryFeedback(.error, trigger:)` (bleibt auch mit „Bewegung reduzieren“: Sie meldet einen Fehler, keine Bestätigung) | – | – |
| Disclosure auf/zu | – | `withAnimation(Motion.standard)` | sofort |

**Verboten:**
- Konfetti, Partikel, Dauerschleifen, pulsierende Elemente, Zähler, die hochzählen
- Haptik bei Ergebnissen (Status, Zahlen)
- Animationen, die einen Status feiern

Belohnt wird nur das Erledigen der Eingabe (Leitplanken Z. 10–11).

---

## 3 Illustrationen

### 3.1 SwiftUI-Code statt SVG-Assets

**Alle Illustrationen und Piktogramme werden als SwiftUI-Code gebaut** (`Shape`, `Canvas`). Gründe:
1. **Farben je Element mit Hell/Dunkel.** Jedes Teil nutzt ein `Palette`-Token, das selbst zwischen Hell und Dunkel umschaltet. Ein SVG im Asset-Katalog ist dagegen entweder einfarbig (Template) oder fest eingefärbt. Für den Dunkelmodus bräuchte es pro Datei eine zweite Variante, und eine Farbänderung müsste man in N Dateien nachziehen.
2. **Größe passt sich an.** Größe und Ausblenden folgen Dynamic Type und Layout (`@ScaledMetric`, `isAccessibilitySize`, `ViewThatFits`).
3. **Weniger Abschreibfehler.** Die Pfaddaten der Mockups werden über `Path(svg:)` (3.2) **wörtlich** übernommen.
4. **Prüfbar ohne Werkzeuge.** Der Parser ist modulgetestet, die Szenen lassen sich in Previews prüfen. Es braucht keine externen Werkzeuge und keine Lizenzfragen.
5. **Barrierefreiheit an einer Stelle:** `.accessibilityHidden(true)` steckt in jeder Illustration selbst.

**Einzige Ausnahme: das Tab-Symbol „Mein Weg“** als SVG-Imageset (D14).
- Grund: `Tab(_:image:value:)` braucht eine Bildressource. Die Tab-Leiste färbt sie als Template selbst ein.
- Entdecken, Merkliste und Info nutzen SF Symbols: `safari`, `bookmark`, `info.circle`. Die Leiste wählt die gefüllte Variante selbst.

Das App-Icon bleibt unverändert (Follow-up 14.3).

### 3.2 Infrastruktur (P0, Ordner `DesignSystem/Illustrations/`)

**`SVGPath.swift`** – `extension Path { init(svg: String) }`
- Befehle: M L H V C S Q T A Z, jeweils groß (absolut) und klein (relativ). Die Mockups nutzen nur absolute Befehle.
- Kommas und Leerzeichen trennen. Zahlen auch in der Form `-1.5e-3`.
- Bögen (A) werden nach SVG 1.1 Anhang F.6.5 in einen Mittelpunkt umgerechnet und in Bézier-Segmente zerlegt.
- Ungültige Eingabe ergibt einen leeren Pfad; in DEBUG zusätzlich `assertionFailure`.

**`ViewBoxShape.swift`** – `struct ViewBoxShape: Shape { let viewBox: CGRect; let svg: String }`
- Skaliert per aspect-fit in das `rect`.
- Wird für einzelne Glyphen genutzt, wenn sie als Shape mit `.fill`/`.stroke` gebraucht werden.

**`IllustrationDrawing.swift`** – Helfer für `GraphicsContext` in Viewbox-Koordinaten:
```swift
extension GraphicsContext {
    mutating func fill(svg: String, _ color: Color)
    mutating func stroke(svg: String, _ color: Color, width: CGFloat, dash: [CGFloat] = [], cap: CGLineCap = .round, join: CGLineJoin = .round)
    mutating func circle(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color)
    mutating func ring(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ color: Color, width: CGFloat, dash: [CGFloat] = [])
    mutating func rect(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, rx: CGFloat = 0, _ color: Color)
}
struct ViewBoxCanvas: View {   // Canvas mit festem Seitenverhältnis, scaleBy auf die Viewbox, optional Zuschnitt
    init(width: CGFloat, height: CGFloat, clipRadius: CGFloat? = nil, draw: @escaping (inout GraphicsContext) -> Void)
}
```
- `Canvas` löst `Color` gegen die Environment der View auf.
- P0 prüft in der Galerie (`IllustrationGallery`, unten) in Hell und Dunkel, dass die dynamischen `Palette`-Farben umschalten. Falls nicht, liest die Szene `@Environment(\.colorScheme)` und zeichnet mit `Color(uiColor: UIColor(...).resolvedColor(with:))`.

**`IllustrationGallery.swift`** (nur `#if DEBUG`): Liste aller Szenen und Piktogramme D1–D16 mit Namen, Launch-Argument `-uiTestingGallery` (4.8) zeigt sie statt der App. Daraus erzeugt PI die Galerie-Screenshots in Hell und Dunkel (12.3) – das prüfbare Artefakt der P0-Abnahme.

**`Palette.Illustration`** (2.1) ist die einzige Farbquelle der Szenen.
- Hex-Werte im Folgenden sind die **hellen** Werte, der Name des Tokens steht dahinter.
- Im Dunkelmodus gelten die dunklen Werte des Tokens. Weiß wird dort zu `card`, auf Papier und im Gesicht des Begleiters zu `paper`.
- **Linien auf hellen Flächen** (Flächen in `sun`, `sunHalo`, `paper`, `cloud` und Weiß/paper): Linien und Punkte in `strokeInk` werden dort **immer** mit `inkOnLight` (#102A3A in beiden Modi), Linien in `stroke` mit `strokeOnLight` (#0A5C86) gezeichnet. Sonst stünden sie im Dunkelmodus hell auf hell (strokeInk dunkel #EAF2F5 auf sun 1,35:1, auf paper #DCE8ED fast unsichtbar). `strokeInk`/`stroke` bleiben nur auf sky, page, card, tile und Hügeln. Die Element-Specs unten nennen die Helltöne; diese Regel geht ihnen vor. Betroffen sind u. a.: D1 Sprechblase 2 (Zeilen) und Gesicht des Begleiters, D2 Augen und Lächeln, D3 Blase sun, D4 Glyphen im Zustand current, `findings`-Dokument, `home`-Pin, `goal`-Blase 2, D5 `unknown` (Dokument und „?“), `search`, `shield`, `brain`, `ruler`, `testTube`, `listCheck`, `listOpen`, `numberCard`, `pill`, `calendar`, `calendarCheck`, D6 `kopfNerven`, `knochenGelenke`, `augeOhr`, `allgemein`, D15 Motive. Für Gelb gilt dasselbe wie bisher: `onSun`.

### 3.3 Inventar

Für alle Einträge gilt: Datei unter `DesignSystem/Illustrations/`, eigentümer P0, `accessibilityHidden(true)`.

**D1 `StartLandscape.swift`** – `struct StartLandscape: View`
- viewBox 358×318, Zuschnitt Rundrechteck r 28. Der Weg ragt bis y 330 und wird abgeschnitten.
- Verwendung: Onboarding Seite 1 als Hero, Seitenverhältnis 358:318.
- Elemente in Zeichenreihenfolge:
  - Himmel `rect 0 0 358 318` sky
  - Sonne `circle 304 48 r34` sunHalo, darauf `circle 304 48 r22` sun
  - Wolke 1 (cloud): Kreise (70,86) r13, (88,79) r17, (106,88) r11 + `rect 57 86 60 13 rx6.5`
  - Wolke 2 (cloud, Deckkraft 0,8): (190,48) r9, (203,43) r12 + `rect 181 47 34 10 rx5`
  - hinterer Hügel hillBack: `M0 192C60 158 120 158 180 182S300 168 358 158V318H0Z`
  - Bank brown: `rect 236 170 38 5 rx2.5`, Beine `rect 240 175 3 9`, `rect 267 175 3 9`
  - Person 1: `rect 238 154 12 17 rx6` sun, Kopf (244,147) r6 skin
  - Person 2: `rect 260 154 12 17 rx6` clothesBlue, Kopf (266,147) r6 brown
  - Sprechblase 1 (Weiß/paper): `rect 214 116 34 22 rx10`, Spitze `M224 137L222 145L232 137Z`, Punkte teal r2.4 bei (223,127), (231,127), (239,127)
  - Sprechblase 2 sun: `rect 258 106 38 24 rx11`, Spitze `M282 129L286 137L276 129Z`, Zeilen `M266 115H288M266 121H281` stroke strokeInk 2.2
  - mittlerer Hügel hillMid: `M0 232C80 198 160 204 220 222S320 220 358 208V318H0Z`
  - vorderer Hügel hillFront: `M0 272C100 248 220 256 358 264V318H0Z`
  - Weg path, rundes Linienende, drei Teile:
    - `M168 330C172 300 246 296 238 268` Breite 28
    - `M238 268C232 248 198 238 214 218` Breite 16
    - `M214 218C226 202 254 198 254 184` Breite 9
    - Strichelung pathDash 2, `[5,7]`: `M168 330C172 300 246 296 238 268C232 248 198 238 214 218C226 202 254 198 254 186`
  - Bäume (Stamm brown):
    - `rect 58 214 4 16` + Krone (60,208) r12 treeA
    - `rect 94 206 4 14` + Krone (96,201) r9 treeB
    - `rect 318 222 4 16` + Krone (320,216) r12 treeA
  - Wegweiser: Pfosten `rect 104 238 5 44 rx2` clothesBlue; Schild `M109 242H142L150 249L142 256H109Z` sun; Schild `M104 262H76L68 268L76 274H104Z` paper
  - Wanderer:
    - Beine `M197 296L191 314`, `M205 296L212 313` stroke strokeInk 5
    - Rucksack `rect 181 266 11 22 rx4` sun
    - Körper `rect 188 262 22 38 rx10` clothesBlue
    - Arm `M207 272L215 288` stroke skin 4
    - Kopf (200,251) r10 skin
    - Haar `M190 250A10 10 0 0 1 210 249Q200 244 190 250Z` hairGrey – ältere Person
  - Begleiter klein: Raute `M152 262L157 270L152 274L147 270Z` sun; Ring (152,290) r16 teal; Gesicht (152,291) r11 paper; Augen (148,289), (156,289) r1.8 strokeInk; Lächeln `M148 294Q152 297 156 294` stroke strokeInk 1.6
- Variante `ConversationScene` (gleiche Datei): zeichnet nur Himmel, Sonne, Wolke 2, hinteren Hügel, Bank, Personen, Sprechblasen und mittleren Hügel, verschoben um (−170, −30), viewBox 188×170. Verwendung: Onboarding Seite 2, „Bereit fürs Arztgespräch“.

**D2 `CompassCompanion.swift`** – `struct CompassCompanion: View { enum Size { case large, small, tiny }; init(size: Size = .large) }`
- **large** (viewBox 54×62, mit Lächeln): Raute `M27 2L33 12L27 17L21 12Z` sun; Ring (27,38) r22 teal; Gesicht (27,39) r15 paper; Augen (22,37), (32,37) r2.2 strokeInk; Lächeln `M22 43Q27 47 32 43` stroke 2.
- **small** (aus S3, ohne Lächeln, auf eigene viewBox 12×22 normiert): Raute `M252 84L256 90L252 93L248 90Z`; Ring (252,104) r11; Gesicht (252,105) r7.5; Augen (249.5,104), (254.5,104) r1.3. Ursprung um (−240, −82) verschoben.
- **tiny** (aus S4): Raute `M22 18L25 23L22 25L19 23Z`; Ring (22,33) r8; Gesicht (22,33.5) r5.5; Augen (20,33), (24,33) r1.1.
- Der Begleiter ist abstrakt: keine Ärztin, kein Arzt, keine Kleidung, kein Stethoskop.

**D3 `PathProgressScene.swift`** – viewBox 358×118, rechts in `ProgressCard`; die Karte schneidet links ab.
- Sonne (246,26) r12 sun
- Hügel `M170 118C220 82 280 70 358 82V118Z` hillBack
- Hügel `M226 118C262 98 312 92 358 100V118Z` hillMid
- Weg `M206 120C238 104 268 106 296 84` stroke path 7; Strichelung derselbe Pfad pathDash 1.6 `[4,5]`
- Blase paper `rect 276 56 26 17 rx8`, Spitze `M283 72L281 78L289 72Z`, Punkte (283,64.5), (289,64.5), (295,64.5) r1.8 teal
- Blase sun `rect 298 44 28 18 rx8.5`, Spitze `M317 61L320 67L312 61Z`, Zeilen `M304 51H320M304 56H315` stroke strokeInk 1.8
- Begleiter small bei (252,104)

**D4 `StationIcon.swift`** – `struct StationIcon: View { enum Glyph { case person, clipboard, findings, therapies, home, goal }; enum State { case done, current, open }; init(_ glyph: Glyph, state: State) }`
- viewBox 56. Die Basis hängt vom Zustand ab:
  - done: Kreis (28,28) r28 teal, Glyphe in onTeal
  - current: Kreis r28 sun, Glyphe in inkOnLight/paper (Regel „Linien auf hellen Flächen“, 3.2)
  - open: Kreis r26.5 paper mit Ring `ring` 2 `[4,4]`, Glyphe in teal
- Glyphen (Mock-Zustand in Klammern; die anderen Zustände entstehen durch Umfärben):

| Glyphe | Mock-Zustand | Pfade |
|---|---|---|
| person | done | Kopf (28,22) r7; Körper `M15 41C17 31 39 31 41 41Z` |
| clipboard | done | Brett `rect 17 15 22 28 rx3`; Klammer `rect 23 12 10 6 rx2` sun; Zeilen `M21 25H35M21 31H35M21 37H29` stroke 2.2 in der Basisfarbe |
| findings | current | Dokument `rect 16 13 20 27 rx3` paper, stroke strokeInk 2; Zeilen `M20 21H32M20 27H28` stroke 2; Linse (34,35) r7 paper, stroke 2.4; Griff `M39 40L43 44` stroke 3 |
| therapies (Kalender) | open | `rect 16 17 24 22 rx4` ohne Füllung, stroke 2.2; `M16 24H40M22 14V20M34 14V20` stroke 2.2; Punkte (23,31), (30,31) r2 |
| home (Haus mit Pin) | open | Haus `M15 29L26 20L37 29V40H15Z` stroke 2.2, linejoin round; Pin `M38 12A6 6 0 0 1 44 18C44 23 38 28 38 28C38 28 32 23 32 18A6 6 0 0 1 38 12Z` sun, stroke strokeInk 1.6; Punkt (38,18) r2 strokeInk |
| goal (neu) | – | zwei Sprechblasen aus D1, auf 56 skaliert: Blase 1 `rect 12 18 20 13 rx6` paper + drei Punkte teal r1.5; Blase 2 `rect 26 12 20 14 rx6.5` sun + Zeilen strokeInk 1.6 |

- Zusätzlich in derselben Datei `StationStatusIcon` (14×14):
  - done: Haken `M2.5 7.5L5.5 10.5L11.5 3.5` doneText 2.2
  - open: Kreis (7,7) r5.2 inkSecondary 1.8 `[2.4,2]`
- Zusätzlich `PathColumnSegment(position:, isDone:)`, Spalte 88 breit, ein Abschnitt je Zeile (84 hoch):
  - erledigt: Bogen `M44 0C22 28 66 56 44 84` teal 4
  - offen: dieselbe Form pathOpen 3 `[2,7]`
  - Im Mock sind es durchgehende Pfade über alle Zeilen (`M44 42C22 70 66 98 44 126S22 182 44 210` erledigt, `M44 210C66 238 22 266 44 294S66 350 44 378` offen). Weil Zeilen mit großer Schrift verschieden hoch werden, wird der Pfad pro Zeile gezeichnet.

**D5 `AnswerPictogram.swift`** – `struct AnswerPictogram: View { enum Kind: String, CaseIterable; init(_ kind: Kind) }`
- viewBox 68, Kachel `rect 0 0 68 68 rx16` pictoTile.
- Stilregeln: Hauptfläche teal, zweite Fläche tealLight, Akzent sun, Linien auf Papier strokeInk, Strichstärke 2–2,4, Enden rund. Keine Konturen um Flächen, kein Rot, keine realistische Medizin.
- **Aus dem Mock (wörtlich):**
  - `spread` („Ja, ausgebreitet“): Strahlen `M34 34L15 18`, `M34 34L54 20`, `M34 34L48 54` stroke teal 2 `[3,3]`; Kern (34,34) r9 teal; Satelliten (15,18), (54,20), (48,54) r5.5 tealLight
  - `local` („Nein“): Kreis (34,34) r20 stroke teal 2 `[4,4]`; Kern r9 teal; Punkte (47,27), (22,43) r3.5 tealLight
  - `unknown` („Weiß nicht“, auf allen Weiß-nicht-Karten): `rect 18 12 28 38 rx4` paper, stroke stroke 2; Zeilen `M24 22H40M24 29H40M24 36H33` docLine 2.4; Kreis (46,47) r11 sun; „?“ zentriert bei x 46, Grundlinie 52,5, `.system(size: 15, weight: .bold, design: .rounded)` strokeInk
- **Neu** (Aufbau in viewBox 68):

| Kind | Aufbau |
|---|---|
| `yes` | Kern (34,34) r12 teal; Haken `M28 34L32.5 38.5L41 29` onTeal 2.6 |
| `no` | Kreis (34,34) r18 teal 2 `[4,4]`; Strich `M27 34H41` teal 2.6 |
| `calendar` | `rect 18 20 32 28 rx5` paper, stroke teal 2.2; `M18 29H50M26 15V23M42 15V23` teal 2.2; Punkte (27,38), (35,38) r2.4 teal |
| `personA` | Kopf (30,24) r8 teal; Körper `M16 52C18 38 42 38 44 52Z` teal; Zeichen ♀ als Pfad: Kreis (52,22) r5 stroke stroke 2 + `M52 27V35M48 31H56` stroke 2 |
| `personB` | Figur wie personA; Zeichen ♂: Kreis (50,26) r5 stroke 2 + `M54 22L59 17M55 17H59V21` stroke 2 |
| `personNeutral` | Figur wie personA in docLine, ohne Zeichen |
| `circleEmpty` | Kreis (34,34) r18 teal 2.4 `[4,4]` |
| `circleDot` | Kreis (34,34) r18 teal 2.4; Kern (34,38) r7 tealLight |
| `drop` | `M34 14C34 14 20 31 20 40A14 14 0 0 0 48 40C48 31 34 14 34 14Z` tealLight |
| `moon` | `M40 14A20 20 0 1 0 54 46A15 15 0 1 1 40 14Z` sun |
| `calendarCheck` | wie `calendar` (Rahmen, Kopfzeile, Ringe), statt der Punkte Haken `M27 39L32 44L41 34` teal 2.6. Ersetzt das frühere `sunset` (Sonnenuntergang las sich als „Lebensabend“, Leitplanken Z. 30–31) |
| `shield` | `M34 14L50 20V34C50 44 42 51 34 54C26 51 18 44 18 34V20Z` paper, stroke stroke 2 |
| `lungs` | Glyphe `lunge` aus D6, auf 68 skaliert (Faktor 1,3, zentriert) |
| `breast` | Glyphe `brust` aus D6, skaliert |
| `neuron` | Kern (34,34) r7 teal; Fortsätze `M34 27V16M40 31L50 24M40 38L50 46M28 38L18 46M28 31L18 24` teal 2.2; Endpunkte r3 tealLight |
| `search` | Linse (30,30) r12 paper, stroke strokeInk 2.4; Griff `M39 39L49 49` strokeInk 3.2 |
| `cellsA` | Kreise r6 tealLight bei (22,24), (36,22), (48,30), (26,40), (42,44); einer (36,22) teal |
| `cellsB` | 9 Kreise r3,2 teal im 3×3-Raster ab (22,22), Abstand 12 |
| `cellsC` | Ovale `M14 34C14 24 30 22 34 30C38 22 54 24 54 34C54 44 38 46 34 38C30 46 14 44 14 34Z` tealLight; Kern (34,34) r4 teal |
| `stage` | Treppe `M14 52H24V44H34V36H44V28H54` teal 2.6, linejoin round; Punkt (54,28) r3.5 sun |
| `brain` | Kopf `M24 52V44C18 40 16 32 20 25C24 17 36 13 44 19C50 23 52 31 48 37L51 43H45V52` paper, stroke stroke 2; Punkt (38,29) r4 teal |
| `ruler` | `rect 12 27 44 14 rx3` paper, stroke stroke 2; Striche `M20 27V33M28 27V35M36 27V33M44 27V35` stroke 1.8 |
| `dna` | Stränge `M22 14C46 26 22 42 46 54` teal 2.4, `M46 14C22 26 46 42 22 54` stroke 2.4; Sprossen `M27 22H41M27 46H41M30 34H38` docLine 2 |
| `testTube` | `rect 28 12 12 42 rx6` paper, stroke stroke 2; Füllung `rect 30 34 8 18 rx4` tealLight |
| `listCheck` | Dokument `rect 18 12 28 38 rx4` paper, stroke stroke 2; Zeilen docLine; Kreis (46,47) r11 teal; Haken `M41 47L44.5 50.5L51 43.5` onTeal 2.4 |
| `listOpen` | wie listCheck, Kreis (46,47) r11 paper, stroke ring 2 `[3,3]`; Plus `M46 42V52M41 47H51` stroke 2.2 |
| `shoeRun` | Schuh `M14 44H40C46 44 54 46 54 50V52H14Z` teal; Schaft `M18 44V32H30L34 40` teal 2.4; Tempostriche `M6 30H14M4 38H12` tealLight 2.4 |
| `shoeWalk` | Schuh wie shoeRun ohne Tempostriche |
| `house` | `M16 34L34 18L52 34V52H16Z` paper, stroke teal 2.4, linejoin round; Tür `rect 30 40 8 12 rx2` sun |
| `armchair` | Lehne `rect 18 18 32 22 rx6` tealLight; Sitz `rect 14 36 40 12 rx5` teal; Füße `M18 48V54M50 48V54` stroke 2.4 |
| `bed` | Gestell `M10 30V52M58 40V52M10 44H58` stroke 2.6; Matratze `rect 10 36 48 8 rx3` tealLight; Kissen `rect 14 28 14 8 rx3` paper, stroke stroke 1.6 |
| `numberCard` | `rect 14 18 40 32 rx6` paper, stroke stroke 2; Zeilen `M22 28H46M22 35H40M22 42H34` docLine 2.4 |
| `pill` | Kapsel `rect 16 27 36 14 rx7`, linke Hälfte teal, rechte paper mit stroke stroke 2; um −30° um (34,34) gedreht |
| `shieldPlus` | shield wie oben; Plus `M34 26V42M26 34H42` teal 3 |
| `housePin` | Glyphe `home` aus D4 (open-Färbung), auf 68 skaliert |
| `map` | Faltkarte aus D8 `map`, auf 68 skaliert |

**D6 `OrganPictogram.swift`** – `struct OrganPictogram: View { init(_ topic: TrialTopic, showsTile: Bool = true) }`
- viewBox 52, Kachel `rect 0 0 52 52 rx14` pictoTile.
- Die Glyphen sind ohne Kachel in derselben viewBox definiert und werden auch in D7 benutzt.
- **Aus dem Mock – `lunge`:**
  - Flügel lung:
    - `M22 17C15 17 10 27 10 35C10 40 13 42 17 41L22.5 39.5C23.5 39 24 38 24 37V20C24 18 23 17 22 17Z`
    - `M30 17C37 17 42 27 42 35C42 40 39 42 35 41L29.5 39.5C28.5 39 28 38 28 37V20C28 18 29 17 30 17Z`
  - Luftröhre `M26 9V23M26 22L19 29M26 22L33 29` stroke 2.8, Enden und Ecken rund
- **Neu:**
  - Leitplanke für alle: abstrakt, flach, keine roten Töne, kein Blut, keine Anatomie-Details.
  - `blut` ist bewusst eine Form in Palettenfarben (Leitplanken Z. 30).

| Topic | Aufbau (viewBox 52) |
|---|---|
| `brust` | Bogen `M12 30A14 14 0 0 0 40 30` stroke 3; Punkt (26,33) r3 stroke-Farbe; zwei kleine Bögen `M16 22Q20 18 24 22M28 22Q32 18 36 22` tealLight 2.4 |
| `blut` | drei überlappende Kreise (20,30) r9 tealLight, (32,30) r9 teal (Deckkraft 0,85), (26,20) r9 lung |
| `kopfNerven` | Kopfprofil `M18 42V35C13 31 12 24 15 19C19 12 29 9 35 14C40 18 41 24 38 29L40 34H35V42` paper, stroke stroke 2; Netz: Punkte (24,22), (31,20), (28,28) r2.2 teal, Linien dazwischen teal 1.4 |
| `herz` | `M26 40C26 40 12 31 12 22A7 7 0 0 1 26 19A7 7 0 0 1 40 22C40 31 26 40 26 40Z` teal; Glanz `M18 22A4 4 0 0 1 22 18` paper 2 |
| `verdauung` | `M20 12C20 20 14 22 14 30C14 38 22 42 30 40C38 38 40 30 34 26C30 23 30 18 32 12` stroke teal 4, rund; Punkt (32,12) r2.5 tealLight |
| `haut` | drei Wellen `M10 20Q18 15 26 20T42 20`, `M10 28Q18 23 26 28T42 28` teal 2.6, `M10 36Q18 31 26 36T42 36` tealLight 2.6 |
| `nierenUnterleib` | zwei Bohnen `M18 14C11 14 9 24 12 30C14 35 20 36 22 32C23 29 20 27 20 24C20 21 23 19 22 16C21 14 20 14 18 14Z` teal und gespiegelt um x = 26; Leitung `M22 32L26 40L30 32` stroke 2 |
| `knochenGelenke` | Knochen `M15 15A4 4 0 1 1 20 20L32 32A4 4 0 1 1 37 37A4 4 0 1 1 32 32` … als zwei Kreispaare (15,15)/(19,11) r4 und (37,37)/(33,41) r4 paper + Schaft `M18 18L34 34` paper 6, alles stroke stroke 2 |
| `augeOhr` | Auge `M8 26C14 16 38 16 44 26C38 36 14 36 8 26Z` paper, stroke stroke 2; Iris (26,26) r6 teal; Pupille (26,26) r2.5 strokeInk |
| `allgemein` | Kompassrose aus App-Logo: Kreis (26,26) r16 paper, stroke stroke 2; Raute `M26 12L30 26L26 40L22 26Z` teal; Mitte (26,26) r2.5 sun |

**D7 `TrialHeaderScene.swift`** – `struct TrialHeaderScene: View { init(topic: TrialTopic) }`
- viewBox 358×104, Zuschnitt rx 22.
- Elemente:
  - Fläche sky
  - Sonne (300,26) r13 sun
  - Wolken cloud: (58,28) r9, (70,23) r12, `rect 49 28 34 9 rx4.5`; (248,40) r7, (258,36) r9, `rect 241 40 26 7 rx3.5`
  - Hügel `M0 78C70 60 130 64 179 72S290 68 358 62V104H0Z` hillBack
  - Hügel `M0 92C90 80 250 82 358 88V104H0Z` hillMid
  - Bäume: `rect 54 74 3 12` + (55.5,70) r9 treeA; `rect 306 66 3 12` + (307.5,62) r9 treeB
  - Scheibe (179,48) r36 paper
- Darauf die Organ-Glyphe aus D6 (ohne Kachel), skaliert mit Faktor 1,35 und zentriert auf (179,48). Für `lunge` entspricht das den Mock-Pfaden S5 Z. 33–37.
- Ab AX-Größen auf eine Höhe von 72 begrenzt, im Querformat höchstens 25 % der Höhe.

**D8 `SectionStatusSymbol.swift`** – `struct SectionStatusSymbol: View { enum Kind { case lens, minus, map }; init(_ section: ResultSection, small: Bool = false) }`
- viewBox 40, angezeigt mit 36. Grundkreis (20,20) r19.5 card, stroke border.
- `lens` (Möglicherweise passend):
  - Dokument `rect 10 8 16 21 rx3` tile, stroke stroke 1.8
  - Zeilen `M14 14H22M14 18.5H19` stroke 1.8
  - Linse (25,24) r6 card, stroke strokeInk 2.2
  - Griff `M29.5 28.5L32.5 31.5` 2.8
- `minus` (Wahrscheinlich nicht passend): Dokument und Zeilen wie oben; Kreis (26,26) r7 card, stroke strokeInk 2.2; Strich `M22.5 26H29.5` 2.2.
- `map` (Anderer Krankheitsbereich):
  - Faltkarte `M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z` tile, stroke stroke 1.8, Ecken rund
  - Falz `M15 9.5V27M23 12V29.5` 1.8
  - Punkt (27,18) r2.6 strokeInk
- `small` (Status-Chip, 20 pt, ohne Grundkreis und ohne Zeilen): bei lens `rect 8 6 18 24 rx3` tile, stroke stroke 2.6; Linse (25,24) r7 card, stroke strokeInk 3; Griff `M30 29L34 33` 3.6. minus und map entsprechend ohne Grundkreis.

**D9 `CriteriaTileSymbol.swift`** – `struct CriteriaTileSymbol: View { init(_ kind: CriterionTileKind) }`
- viewBox 24.
- Basis: `rect 3 2 13 17 rx2` card, stroke inkSecondary 1.6; Zeilen `M6 7H13M6 10.5H10.5` 1.6; Kreis (17,17) r5.5 card, stroke 1.6.
- open: `M15.3 15.4C15.3 14.4 16.1 13.8 17 13.8C17.9 13.8 18.7 14.4 18.7 15.3C18.7 16.4 17 16.6 17 17.9` 1.5 + Punkt (17,19.9) r0.9
- met: `M14.6 17.2L16.3 18.9L19.4 15.3` 1.6
- notMet: `M14.5 17H19.5` 1.6
- Wird auch von `CriterionBadge` genutzt.

**D10 `RowSymbol.swift`** – `struct RowSymbol: View { enum Kind { case question, clipboard, info, sites, more }; init(_ kind: Kind) }`
- viewBox 40, Grundkreis wie D8.
- `question`:
  - `rect 8 10 24 17 rx7` tile, stroke stroke 1.8
  - Spitze `M14 26L12 32L20 27` gleiche Füllung und Kontur
  - `M17.6 16.2C17.6 14.8 18.7 14 20 14C21.3 14 22.4 14.8 22.4 16C22.4 17.6 20 17.8 20 19.6` strokeInk 2
  - Punkt (20,22.6) r1.2
- `clipboard`: Brett `rect 11 9 18 23 rx3` tile, stroke stroke 1.8; Klammer `rect 15.5 6.5 9 5 rx2` card, stroke strokeInk 1.8; Zeilen `M15 17H25M15 21.5H25M15 26H21` stroke 1.8
- neu:
  - `info`: SF `info` in stroke auf dem Grundkreis
  - `sites`: SF `building.2` auf dem Grundkreis
  - `more`: SF `ellipsis` auf dem Grundkreis

**D11 `CenterBadge.swift`** – Banner-Icon (A3): `ZStack { Circle().fill(Palette.sun); Image(systemName: "building.2.fill").font(.system(size: 13, weight: .bold)).foregroundStyle(Palette.onSun) }`, 28×28.

**D12 `CTAScene.swift`** – viewBox 64×52.
- `rect rx14` sky
- Sonne (50,13) r6 sun
- Hügel `M0 36C18 28 40 28 64 33V52H0Z` hillMid
- Weg `M12 52C16 44 34 44 40 32` path 6
- Begleiter tiny

**D13 `AppLogo.swift`** – viewBox 30.
- Kreis (15,15) r15 accent
- Pfad `M8 23C10 16 20 18 21 11` paper 2.4 `[3,3.5]`
- Punkt (21,9) r3.4 sun
- Auch im Privacy-Shield anstelle der Lupe (PrivacyShield.swift:145–161).

**D14 Tab-Symbol „Mein Weg“** (SVG-Imagesets, P0)
- Ordner:
  - `Resources/Assets.xcassets/tab-path.imageset/` (inaktiv)
  - `Resources/Assets.xcassets/tab-path-fill.imageset/` (aktiv)
- Jeweils `Contents.json` mit `"template-rendering-intent": "template"` und `"preserves-vector-representation": true`.
- `tab-path.svg` (viewBox 24): `<path d="M5 21C6 14 18 15 17 8" stroke="#000" stroke-width="2.4" stroke-dasharray="3 3" stroke-linecap="round" fill="none"/><circle cx="17" cy="6" r="3.4"/>`
- `tab-path-fill.svg`: `<path d="M5 21C6 14 18 15 17 8" stroke="#000" stroke-width="3.2" stroke-linecap="round" fill="none"/><circle cx="17" cy="6" r="4"/>`

**D15 `EmptyScene.swift`** – `struct EmptyScene: View { enum Kind { case discover, saved, path }; init(_ kind: Kind) }`
- viewBox 160×110, `rect rx18` sky, Hügel wie D7 (auf 160 Breite skaliert), Begleiter small links unten.
- Je nach Art ein Motiv auf der Scheibe (80,44) r26 paper:
  - discover: Linse wie D5 `search`
  - saved: Lesezeichen `M72 30H88V60L80 54L72 60Z` paper, stroke stroke 2
  - path: Weg wie D12

**D16 `StationDoneScene.swift`** – viewBox 200×120, für `StationDoneView` (P2).
- Hügel wie D3 (auf 200 skaliert)
- Weg mit Knoten: erledigter Knoten (60,70) r16 teal mit Haken onTeal, nächster Knoten (140,46) r14 card mit gestricheltem Ring `ring`
- Begleiter small bei (100,80)
- Kein Konfetti, keine Sterne.

---

## 4 Navigation

### 4.1 Struktur

```
RootView (App/RootView.swift)
├─ .loading      → LoadingView (CompassCompanion, ProgressView)
├─ .onboarding   → OnboardingView (P1, 3 Seiten)
├─ .ready        → MainTabView
│   ├─ Tab „Mein Weg“   (tab.path)     NavigationStack → MeinWegView (P2)          + Zahnrad toolbar.settings
│   ├─ Tab „Entdecken“  (tab.discover) NavigationStack → DiscoverView (P3)         + pendingTrialRoute
│   ├─ Tab „Merkliste“  (tab.saved)    NavigationStack → SavedListView (P3)
│   └─ Tab „Info“       (tab.info)     NavigationStack → InfoView (P1)
│   alle Stacks: navigationDestination(for: TrialRoute.self) → TrialDetailView (P4)
│   MainTabView: .sheet(item: $model.pathRequest) → PathQuestionSheet (P2; ohne onDismiss, 5.3)
├─ .disabled / .failed → AppStatusView (unverändert in der Logik)
├─ DEBUG `-uiTestingGallery` → IllustrationGallery (3.2)
└─ Wurzel: .sheet($model.isSettingsPresented) → SettingsView (P1); Alert; scenePhase
App-Sperre: AppLock + LockScreenView (Logik unverändert); PrivacyShield als eigenes UIWindow
```

### 4.2 Onboarding (P1; die Texte schreibt P0 in `Wording.Onboarding`)

**Grundregeln**
- `OnboardingView(model:)` behält die Signatur (OnboardingView.swift:14–15).
- Drei Seiten mit `PageDots` (`Seite n von 3`). Kein Wischen zwischen den Seiten, nur über die Knöpfe; „Zurück“ als runder Knopf oben links ab Seite 2.
- Damit lassen sich die Pflichtinhalte nicht überspringen.

**Seite 1 „Start“** (S1). Sie zeigt:
- `BrandHeader`
- Hero `StartLandscape`, Radius 28 (ab AX ausgeblendet, im Querformat höchstens 40 % der Höhe)
- Titel `Typo.display` „Studien finden – Schritt für Schritt“
- Text „Beantworten Sie kurze Fragen – die App gleicht Ihre Antworten mit den Kriterien von Studien in Deutschland ab.“ (statt „wir“, weil die App kein Gegenüber ist)
- Chips `InfoChip("lock.fill", "Bleibt auf diesem iPhone")` und `InfoChip("building.2.fill", "Eignung prüft nur das Studienzentrum")`

Knöpfe:
- „Los geht’s“ (`.primary`, ID `onboarding.next`) merkt sich die Wahl „eigenes Profil“ und geht zu Seite 2.
- Link „Erst ein fiktives Beispiel ansehen“ (`.textLink`, ID `onboarding.exampleFirst`) merkt sich „Beispiel P1“ und geht ebenfalls zu Seite 2.

Beide Wege führen über Seite 2 und 3 (A12). Damit löst sich auch die Mehrdeutigkeit von „Los geht’s“ aus Mock-Abweichung 8.

**Seite 2 „Gut zu wissen“** zeigt `ConversationScene` (Höhe ≤ 160, ab AX ausgeblendet), den Titel „Eine Vorauswahl – keine Empfehlung“ und einen Satz: „Ob eine Teilnahme möglich und sinnvoll ist, entscheiden allein das Studienzentrum und Ihre Ärztin oder Ihr Arzt.“

Drei Zeilen, jeweils Icon 28 + `Typo.secondary`:

| Icon | Text |
|---|---|
| `cross.case` | „Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112.“ |
| `doc.text.magnifyingglass` | „Studien aus ClinicalTrials.gov · {Wording.dataAsOf}“ |
| `exclamationmark.bubble` | „Eine KI hat die Kriterien aufbereitet. In einer Prüfung hatten rund 2 % einen schweren Fehler – deshalb sehen Sie auch Studien, die „Wahrscheinlich nicht passend“ sind, mit Grund.“ |

Die Fehlerquote steht damit ohne Tippen auf der Seite (Spec §5 Nr. 1, ios-app-spec.md:156); der Statusname bleibt wörtlich (Spec §1 Z. 19).

Dazu:
- Disclosure „Mehr erfahren“ mit den Volltexten `limitsSource`, `limitsDataAsOf`, `limitsAI`, `limitsVisible`, `doctorNote` (Wording.swift:85–96)
- Knopf „Weiter“ (`onboarding.next`)

**Seite 3 „Ihre Daten“**
- Titel „Ihre Daten bleiben bei Ihnen“
- Satz „Verschlüsselt auf diesem iPhone. Kein Konto, keine Werbung, keine Nutzungsanalyse – Ihre Angaben werden nicht übertragen.“ (deckt `privacyNoAccount`, Wording.swift:98)
- Zweiter Satz `Typo.secondary`: „Es gibt kein automatisches Backup. Sichern können Sie über „Profil exportieren“ in den Einstellungen.“ (Name wie `Wording.Settings.export`, Wording.swift:130)
- Überschrift „So beginnen Sie“

Darunter Auswahlkarten (`AnswerCard`, single):
- „Eigenes Profil anlegen“ / „Sie beantworten kurze Fragen“ (`onboarding.option.own`, Piktogramm `housePin`)
- je fiktivem Beispiel „Beispiel: {title}“ / „Erfundene Person – keine echten Patientendaten“ mit `FictionalBadge` (`onboarding.example.<id>`)

Die Vorauswahl folgt Seite 1: eigenes Profil bzw. P1.

Knöpfe:
- „Ich habe verstanden“ (`.primary`, ID `onboarding.confirm`), aktiv nur mit einer Auswahl, Accessibility-Hinweis `Wording.Onboarding.confirmSummary`. Er ruft `model.completeOnboarding(example:)` auf.
- Link „Sicherung wiederherstellen“ (`onboarding.restore`, `.profileImport` wie heute, OnboardingView.swift:54)

**Ziel nach dem Onboarding**
- Eigenes Profil → Tab „Mein Weg“ mit Knopf „Weg starten“. Der Fragenfluss startet nicht automatisch: Zuerst sieht man den Weg als Orientierung.
- Beispiel → Tab „Entdecken“.

`Wording.Onboarding.step(_:of:)` bleibt für VoiceOver. Die alten Seiten-Texte bleiben in `Wording`, bis PI aufräumt.

### 4.3 TabView

**Tabs und Ziele**
- 4 Tabs, Reihenfolge und Titel aus `Wording.Tabs`: „Mein Weg“, „Entdecken“, „Merkliste“, „Info“. Symbole: `tab-path`/`tab-path-fill` (Asset), `safari`, `bookmark`, `info.circle`.
- Tab-IDs `tab.path`, `tab.discover`, `tab.saved`, `tab.info`.
- `TrialRoute` ist in allen vier Stacks als Ziel registriert.
- `pendingTrialRoute` (UI-Tests, Screenshots) öffnet im Stack „Entdecken“.

**Darstellung**
- Neue Datei `DesignSystem/Tokens/TabBarStyle.swift`: `enum TabBarStyle { @MainActor static func apply() }`.
  - Setzt `UITabBarAppearance` mit Hintergrund card, oberer Linie border, inaktivem Icon/Titel inkSecondary und aktivem accent. Die Farben sind dynamische `UIColor`.
  - Aufruf in der **neuen** Methode `AppDelegate.application(_:didFinishLaunchingWithOptions:)` (P0). Heute gibt es sie nicht; StudienfinderApp.swift:30–35 ist die Tastatursperre `shouldAllowExtensionPointIdentifier`. Der Aufruf liegt damit vor dem Aufbau der Tab-Leiste; `UIApplicationDelegate` ist `@MainActor`.
- Ab iOS 26 (installiert: SDK 27.0) kann das System Teile davon übersteuern (Glass). Das ist akzeptiert, solange der Kontrast ≥ 3:1 bleibt (Prüfung in PI).

**Start-Tab nach `start()`:**

| Lage | Start-Tab |
|---|---|
| Beispiel | Entdecken |
| eigenes Profil ohne Grunderkrankung (`!model.hasPrimaryDisease`, 4.7) | Mein Weg |
| sonst | Entdecken |
| Launch-Argument | überschreibt |

### 4.4 Einstellungen (P1)

**Erreichbarkeit**
- Über das Zahnrad (`toolbar.settings`) auf „Mein Weg“. Das Zahnrad hängt RootView über `appNavigation(showsSettings: true)` an.
- Über die Zeile „Einstellungen“ im Info-Tab (bleibt, InfoView.swift:80–85; neu mit ID `info.settings`, 4.10). Wichtig im Beispielmodus, der auf „Entdecken“ startet.
- Zusätzlich über den Knopf „Einstellungen“ im `AppStatusView` (unverändert).
- Das Sheet hängt weiter an der Wurzel (RootView.swift:15–17), damit es auch im Zustand disabled/failed erreichbar ist (`Wording.App.disabledFooter`).

**Inhalt:** wie heute (SettingsView.swift), neu gestaltet mit `Palette.page`, Karten und `Typo`: Export mit Wiederherstellungscode, Import, App-Sperre, Warnung ohne Gerätecode, Katalogdaten, Aktualisieren inkl. Pull-to-Refresh, Alle Daten löschen. IDs nach 4.10.

**Neu:**
- Bei Beispielprofil gibt es einen Abschnitt „Beispielprofil“ mit:
  - „Anderes Beispiel ansehen“ (`settings.switchExample`) → `confirmationDialog` mit den anderen fiktiven Beispielen → `model.useExample(_:)`. Das ist der fehlende Aufrufer von AppModel.swift:340. `useExample` schließt das Sheet selbst (4.7).
  - `StartOwnProfileButton(style: .secondary)` (schließt das Sheet über `startOwnProfile`, 4.7).
- IDs `settings.done` und `settings.deleteAll` bleiben (heutiger UI-Test).
- **Texte von P1 außerhalb des Onboardings** stehen in eigenen Dateien: `Features/Settings/SettingsWording.swift` (z. B. „Anderes Beispiel ansehen“), `Features/Info/InfoWording.swift`; neue Texte des Sperrbildschirms direkt in `AppLock.swift`. `Wording.swift` gehört P0; P1 nutzt die vorhandenen `Wording.Settings.*`/`Wording.Lock.*` nur lesend.

### 4.5 Beispielmodus (überall)

**Grundregel FIKTIV:** **Jeder** Screen mit Profil- oder Studieninhalt setzt `.exampleProfileMarker(model.showsFictionalMarker)` – die Wurzeln der vier Tabs, jede gepushte View in allen vier Stacks und jedes Sheet mit Profil- oder Studienbezug (Leitplanken Z. 38). Ausdrücklich: MeinWegView, StationSummaryView, ProfileOverviewView („Alle Angaben“), ProfileSectionEditor/ProfileHomeEditor (der vorhandene `ProfileExampleNotice` in `ProfileForm`, ProfileComponents.swift:27–30, bleibt zusätzlich), DiscoverView, TrialDetailView, TrialMoreView, CriteriaListView, CriterionDetailView, AnswerableView, CenterClarifiesView, SitesView, ContactSitePickerView und ContactView (im Beispielmodus nur über Deep-Link oder State-Restoration erreichbar; ContactView.swift:19 sperrt den Versand weiter), OriginalTextSheet, SavedListView, DoctorQuestionsView, SavedListShareView, ReadyForDoctorView, PathQuestionSheet (für die DEBUG-Fixture, 4.8). Die Leiste ersetzt die bisherigen Inline-Badges; ein Screen hat genau ein Element `banner.exampleProfile`. Im Beispielmodus erscheint der Titel inline, weil iOS 26 über einer `safeAreaBar` keinen großen Titel zeichnet (heute schon so, RootView.swift:111–128).

| Ort | Regel |
|---|---|
| Mein Weg | Kein Fragenfluss, auch nicht deaktiviert. Stationen mit Chip „Beispiel“, keine Fortschrittszahl, kein Zielknoten. FIKTIV-Leiste (Grundregel), Fortschrittskarte mit „Fiktives Beispiel“ / „Nur zum Ansehen – keine echten Patientendaten.“ (5.1). Tippen auf eine Station öffnet den schreibgeschützten Steckbrief (5.2). Hauptknopf `StartOwnProfileButton(style: .primaryBar)` in der unteren Leiste |
| Entdecken | FIKTIV-Leiste mit „Frau A., 61, Lungenkrebs – keine echten Patientendaten“; am Ende `StartOwnProfileButton(style: .ctaCard)` |
| Studie | Untere Leiste nur `StartOwnProfileButton(style: .primaryBar)`. Merken über das Lesezeichen in der Werkzeugleiste (E3). Kein „Kontakt aufnehmen“, auch nicht unter „Zentren“. „Im Profil ergänzen“ deaktiviert mit `ResultsWording.exampleMissingInfoIntro` |
| Kontakt | Nicht erreichbar. Die Sperre in `ContactView` (ContactView.swift:19–20, 38–63) bleibt zusätzlich bestehen |
| Merkliste | Merken erlaubt (Entscheidung E3, Vorschlag). FIKTIV-Leiste; „Liste teilen oder drucken“ ist deaktiviert mit „Mit eigenem Profil verfügbar“. Ein Profilwechsel leert die Liste (7.1) |
| Notizen (Selbstauskunft) | Erlaubt wie heute (nur lokal, beim Wechsel verworfen) |
| Zentren | `tel:`/`mailto:`-Links ohne Inhalt bleiben (keine Profildaten); „Anfrage an dieses Zentrum“ ausgeblendet |
| Beispiel wechseln | Einstellungen → „Anderes Beispiel ansehen“ |

Die Personenzeile entsteht im AppModel aus einer festen Tabelle plus dem Alter aus `birthDate` zum Stichtag `refDate` (4.7). P1 1965-06-14 → am 05.12.2026 „61“.

### 4.6 App-Sperre und Privacy-Shield

- **Logik unverändert:** `AppLock.swift` (`appLockEnabled`, Face ID/Gerätecode, `unlock()`, `setEnabled`) und `PrivacyShield.swift` (eigenes UIWindow `.alert + 1`, VoiceOver ausgeblendet, Tastatur schließen). Tastatursperre und abgeschaltete State-Restoration im AppDelegate (StudienfinderApp.swift:30–44) bleiben.
- **P0, PrivacyShield.swift:**
  - `ShieldRootView` (:128–142) bekommt `.fontDesign(.rounded)`, `.tint(Palette.accent)` und den Hintergrund `Palette.page`.
  - `PrivacyShieldView` (:145–161) zeigt `AppLogo` 56 + „Studienfinder“ statt der Lupe.
- **P1, AppLock.swift:** `LockScreenView` (:183–224) in neuer Optik mit `AppLogo`, Titel, `.primary`-Knopf „Entsperren“ und `.fontDesign(.rounded)` (2.2). Die ID `lock.unlock` bleibt.

### 4.7 Änderungen an AppModel und neuen gemeinsamen Typen (nur P0)

**Neue Datei `App/SharedTypes.swift`** (P0, danach eingefroren). `AppTab` zieht aus AppModel.swift:56–60 hierher:

```swift
enum AppTab: Hashable, Sendable { case path, discover, saved, info }

enum PathStation: String, CaseIterable, Identifiable, Hashable, Sendable {
    case aboutYou, disease, findings, therapies, home
    var id: String { rawValue }
    var title: String            // „Über Sie“, „Erkrankung“, „Befunde“, „Therapien“, „Wohnort“
    var glyph: StationIcon.Glyph // person, clipboard, findings, therapies, home
}

struct PathRequest: Identifiable, Hashable, Sendable {
    enum Target: Hashable, Sendable {
        case resume                 // nächste offene Frage des Wegs (Fortsetzpunkt zuerst)
        case station(PathStation)   // erste offene Frage der Station, sonst ihre erste Frage
        case question(String)       // genau diese Frage (Frage-ID aus 5.4)
        case missingLabel(String)   // fehlende Angabe der Engine → Frage-ID über PathQuestionMap, sonst Detail-Editor
    }
    let id: UUID
    let target: Target
    /// true: nur diese Frage plus ihre abhängigen Folgefragen, dann schließen (Aufruf aus Studie/Steckbrief)
    let singleQuestion: Bool
}

enum SelfAssessmentNote: String, CaseIterable, Sendable { case yes, no, unknown }

struct SavedTrialItem: Identifiable, Sendable {
    let nctId: String
    let trial: TrialEntry?   // nil = nicht mehr im Datenbestand
    let match: TrialMatch?
    var id: String { nctId }
}
```

**`App/AppModel.swift`:**

| Stelle | Änderung |
|---|---|
| :56–60 | `AppTab` entfernen (jetzt in SharedTypes) |
| :63–73 `ExampleProfile` | neue Felder `let personName: String` („Frau A.“) und `let diseaseShort: String` („Lungenkrebs“) |
| :609–630 `loadExamples` | feste Tabelle P1 → („Frau A.“, „Lungenkrebs“), P2 → („Frau B.“, „Brustkrebs“), P3 → („Herr C.“, „ALS“) |
| :145 | `var selectedTab: AppTab = .discover` |
| nach :152 | `var pathRequest: PathRequest?` |
| :265–314 `start()` | nach dem Laden Start-Tab nach 4.3 |
| :332 `completeOnboarding(example:)` | `selectedTab = example == nil ? .path : .discover` |
| :340 `useExample` | `.discover`; dazu `resetNavigation()` (unten) |
| :346 `startOwnProfile` | `.path`; dazu `resetNavigation()` |
| :428 `deleteAllData` | `.path` statt `.results`; dazu `resetNavigation()` |
| :457 `importProfile` | nach Erfolg `.path`; `pathRequest = nil`, `pendingTrialRoute = nil`. Das Einstellungen-Sheet schließt P1 erst nach der Erfolgsmeldung (`importSuccess`) |
| :378 `openProfile(focus:)` | bleibt als Hülle: mit `focus` → `openPath(.missingLabel(focus), singleQuestion: true)`, ohne → `selectedTab = .path`. `profileFocus`/`consumeProfileFocus` blieben zunächst für „Alle Angaben“. Nachtrag Korrekturrunde: `openProfile(focus:)`, `profileFocus` und `consumeProfileFocus` sind entfernt; nichts setzte den Fokus mehr |
| :471–493 `applyLaunchScenario` | neue Szenarien (4.8); der Studien-Sprung (:486) setzt `.discover` statt `.results` |
| :580–595 `makeState`/`makeEmptyState` | neue `StoredState`-Felder bleiben leer (Standardwerte); ein Profilwechsel leert damit Merkliste, Notizen und Fortschritt |
| neu, privat | `resetNavigation()`: `pathRequest = nil`, `pendingTrialRoute = nil`, `isSettingsPresented = false`. Sonst bliebe ein offenes Frage-Sheet oder das Einstellungen-Sheet über einem ausgetauschten Profil stehen |

**Neue Mitglieder in AppModel:**

```swift
// Abgeleitet
var questionFlow: QuestionFlowState { state?.questionFlow ?? QuestionFlowState() }
var savedTrialIDs: [String] { state?.savedTrialIDs ?? [] }        // neueste zuerst
var savedItems: [SavedTrialItem]                                   // aus savedTrialIDs, trialIndex, matchIndex
func isSaved(_ nctId: String) -> Bool
var currentExample: ExampleProfile?        // examples.first { $0.id == state.profile.id }, nur wenn isExample
                                           // (ID statt Profilgleichheit: übersteht geänderte Beispiel-JSONs; eigenes Profil hat "eigenes-profil", AppModel.swift:604–606)
var exampleShortName: String?              // „Frau A.“
var examplePersonLine: String?             // „Frau A., 61, Lungenkrebs“ (Alter aus birthDate zu refDate)
var isFixtureProfile: Bool                 // DEBUG: mit -uiTestingOwnFixture geladen; Release: immer false
var showsFictionalMarker: Bool             // isExampleProfile || isFixtureProfile – Parameter für .exampleProfileMarker (4.5)
var hasPrimaryDisease: Bool                // Self.hasPrimaryDisease(profile); gemeinsames Prädikat für Start-Tab (4.3),
                                           // Entdecken-Leerzustand (6.2) und PathProgress (5.6)
static func hasPrimaryDisease(_ profile: Profile) -> Bool
                                           // profile.conditions.contains { $0.primary == true && $0.verification != "refuted" }
func selfAssessmentNote(nctId: String, criterionId: String) -> SelfAssessmentNote?

// Navigation
func openPath(_ target: PathRequest.Target, singleQuestion: Bool = false)   // ignoriert bei Beispielprofil
// Kein pathSheetDidClose(): sheet(item:) setzt pathRequest beim Schließen selbst auf nil; Pausieren beim Wischen regelt P2 (5.3).

// Fragenfluss (eine commit-Operation je Aufruf; rematch nur, wenn sich das Profil ändert)
func recordAnswer(questionID: String, gateAnswer: String? = nil, resumeAt nextQuestionID: String?,
                  invalidating: Set<String> = [],
                  mutate: ((inout Profile) -> Void)? = nil) async
func recordPlaceAnswer(_ place: Place?, questionID: String, resumeAt nextQuestionID: String?) async
func pauseQuestionFlow(resumeAt questionID: String?) async                  // nur Flow-Zustand, rematch: false

// Merkliste
func toggleSaved(_ nctId: String) async     // vorn einfügen bzw. entfernen; rematch: false
func removeSaved(_ nctId: String) async

// Notizen
func setSelfAssessmentNote(nctId: String, criterionId: String, note: SelfAssessmentNote?) async
```

**Pflichtverhalten von `recordAnswer`:**
- **Abbruch** ohne Schreiben, wenn `state` nil ist oder `isExample` gilt.
- **Profil:** `let before = state.profile`; `mutate` anwenden.
- **Flow-Zustand:**
  - zuerst `invalidating`: diese IDs aus `answeredQuestionIDs` und `gateAnswers` entfernen (Erkrankungswechsel, 5.4 `disease.primary`)
  - `questionFlow.markAnswered(questionID)` (sortiert, ohne Duplikate)
  - `gateAnswer` gesetzt → `gateAnswers[questionID] = gateAnswer`
  - `resumeQuestionID = nextQuestionID`
- **Speichern:** `await commit(newState, rematch: newState.profile != before)`.
- `recordPlaceAnswer` setzt zusätzlich `placeName` und `profile.home` wie `setPlace` (AppModel.swift:361–367). `rematch` ist true, wenn sich der Ort ändert.

**Notizen:**
- `setSelfAssessmentNote`:
  - `.yes`/`.no` → `selfAssessment[nct][crit] = true/false` und aus `selfAssessmentUnknown` entfernen
  - `.unknown` → `selfAssessment[nct][crit]` entfernen und in `selfAssessmentUnknown[nct]` aufnehmen (sortiert)
  - `nil` → beides entfernen
  - leere Maps entfernen; `rematch: false`
- `setSelfAssessment(nctId:criterionId:answer:)` (:369) bleibt als Hülle: `true`/`false` → `.yes`/`.no`, `nil` → `nil`.

`DEBUG`-Hilfe für Modultests: `static func makeForTesting(directory: URL) -> AppModel`. Sie baut `CatalogStore` und `ProfileStore` mit Unterordnern von `directory` und `InMemoryKeyStore()` über den vorhandenen Init mit injizierten Stores (AppModel.swift:167–180), analog zu `forCurrentLaunch()` (:184–198), mit `cleansUpOrphanedKey: false`.

**Testlauf im Host erkennen (P0, StudienfinderApp.swift):** Das Unit-Test-Bundle startet die echte App als Host. Ohne Vorkehrung liefert `forCurrentLaunch()` dann `AppModel()` mit Keychain und echtem Speicher (:184–185), und `.task { await model.start() }` läuft mit. Deshalb unter `#if DEBUG`: Ist `ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil`, baut `forCurrentLaunch()` ein Modell wie im UI-Test-Zweig (temporärer Speicher, `InMemoryKeyStore`), und `start()` wird nicht aufgerufen. Die Tests bauen ihre Modelle selbst über `makeForTesting`.

### 4.8 Launch-Argumente (`App/LaunchArguments.swift`, P0)

| Argument | Wirkung |
|---|---|
| `-uiTesting`, `-StudienfinderResetData`, `-uiTestingExample <id>`, `-uiTestingSettings` | unverändert |
| `-uiTestingTab <weg\|entdecken\|merkliste\|info>` | Start-Tab. Alte Werte `results` → entdecken und `profile` → weg bleiben als Aliase (`AppTab.init(launchValue:)`, :98–107) |
| `-uiTestingTrial <NCT…\|first>` | öffnet die Studie im Tab Entdecken. `first` = erste Studie in `sections.possible`. Für Screenshots immer eine feste NCT verwenden (NCT06667076), weil `first` bei P1 von MAIN-IMAGE abhängt |
| `-uiTestingSaved <NCT,NCT,…>` neu | legt die Merkliste vorab an (Reihenfolge wie angegeben) |
| `-uiTestingQuestion <frage-id>` neu | öffnet nach dem Start `PathQuestionSheet` mit `.question(id)` (`singleQuestion: false`) |
| `-uiTestingOwnFixture <beispiel-id>` neu | lädt die Daten des fiktiven Beispiels als **eigenes** Profil (`isExample = false`). Nur für UI-Tests und Screenshots der Eigenes-Profil-Screens (Kontakt, Fragenfluss, Merkliste teilen); die Daten bleiben fiktiv. Setzt `isFixtureProfile = true`: Alle Screens zeigen die FIKTIV-Leiste mit „Testdaten – keine echten Patientendaten“ (4.5), damit auch diese Screenshots als fiktiv erkennbar sind (Leitplanken Z. 5, 38; docs/store/app-store-connect.md:92) |
| `-uiTestingOnboardingPage <1\|2\|3>` neu | Startseite des Onboardings (Screenshots); `LaunchArgument.onboardingPage: Int?`, ausgewertet von P1 |
| `-uiTestingAppearance <light\|dark>` neu | setzt `.preferredColorScheme` an der Wurzel (RootView, Screenshots 13–15). Für Dynamic Type genügt das System-Argument `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` (AX5) |
| `-uiTestingCatalogState <expired\|incomplete\|degraded\|disabled\|failed>` neu | überschreibt in DEBUG die abgeleiteten Werte, die `CatalogBanners` (Banner.swift:112–131) und `AppStatusView` lesen: `isCatalogExpired`, `isCatalogIncomplete`/`missingTrialCount`, `degradedMessage`, `phase = .disabled/.failed` (mit festen Testtexten). Für Screenshots und Audit der Fehlerzustände (12.3) |
| `-uiTestingGallery` neu | RootView zeigt `IllustrationGallery` (3.2) statt der App |
| `-uiTestingLocked` neu | `ShieldRootView` (PrivacyShield.swift:128–142, P0) zeigt das Shield-Fenster mit `LockScreenView` wie im gesperrten Zustand, ohne die Sperre wirklich zu aktivieren. Nur für Screenshot und Audit des Sperrbildschirms (12.3) |

`LaunchScenario` bekommt die Felder `savedIDs: [String]`, `questionID: String?`, `ownFixtureID: String?`, `onboardingPage: Int?`, `appearance: ColorScheme?`, `catalogState: CatalogTestState?`, `showsGallery: Bool` und `showsLockScreen: Bool`.

Release-Builds ignorieren alles (`#if DEBUG`, :45–62). Neue Bezeichner dürfen nie das Wort `development` enthalten; die Store-Prüfung sucht danach (check-store-readiness.sh:333).

### 4.9 RootView (`App/RootView.swift`, P0)

**`body`** (:34–47): Der Phasen-Switch bleibt. Dazu kommen `.fontDesign(.rounded)`, `.tint(Palette.accent)` und `.background(Palette.page)`.

**`MainTabView`** (:61–95) wird neu geschrieben:
```swift
TabView(selection: $model.selectedTab) {
    Tab(Wording.Tabs.path, image: model.selectedTab == .path ? "tab-path-fill" : "tab-path", value: AppTab.path) {
        NavigationStack { MeinWegView(model: model).appNavigation(showsSettings: true) }
    }
    .accessibilityIdentifier("tab.path")
    Tab(Wording.Tabs.discover, systemImage: "safari", value: AppTab.discover) {
        NavigationStack {
            DiscoverView(model: model)
                .appNavigation(showsSettings: false)
                .navigationDestination(item: $model.pendingTrialRoute) { TrialDetailView(model: model, nctId: $0.nctId) }
        }
    }
    .accessibilityIdentifier("tab.discover")
    Tab(Wording.Tabs.saved, systemImage: "bookmark", value: AppTab.saved) {
        NavigationStack { SavedListView(model: model).appNavigation(showsSettings: false) }
    }
    .accessibilityIdentifier("tab.saved")
    Tab(Wording.Tabs.info, systemImage: "info.circle", value: AppTab.info) {
        NavigationStack { InfoView(model: model).appNavigation(showsSettings: false) }
    }
    .accessibilityIdentifier("tab.info")
}
.sheet(item: $model.pathRequest) { request in      // kein onDismiss: sheet(item:) setzt pathRequest selbst auf nil
    PathQuestionSheet(model: model, request: request)
}
```

**Verschiebungen**
- `ResultsTopBanners` und `resultsTopBanners` (:97–128) ziehen unverändert in den Platzhalter `Features/Discover/DiscoverView.swift`. Ab da gehören sie P3.
- `ExampleProfileStrip` (:130–159) und `exampleProfileMarker` (:161–176) ziehen nach `DesignSystem/Components/ExampleProfileMarker.swift` (2.4) und gehören P0.

**`AppNavigationModifier`** (:178–212) → `appNavigation(showsSettings: Bool)`: Das Ziel `TrialRoute` gilt immer, das Zahnrad nur bei `showsSettings`.

**Übrige Views**
- `LoadingView` (:216–226): `CompassCompanion(size: .large)` + `ProgressView` + Text.
- `AppStatusView` (:230–335): neue Optik, Logik und Knöpfe unverändert.

### 4.10 Info-Tab und Einstellungen: Inventar (P1)

Jede Zeile bleibt erreichbar; die IDs sind die Grundlage der P1-Abnahme (`InfoSettingsUITests`, 12.2).

| Funktion | Ort | ID |
|---|---|---|
| Pflicht-Banner (`DisclaimerFooter`, InfoView.swift:31) | Info, oben | `notice.mandatory` |
| Methodik (Abschnitt Reihenfolge nach E1, Standard 6.2 `.distance`) | Info → `MethodologyView(model:)` | `info.methodology` (bleibt) |
| Über die Daten (inkl. gesperrte Studien) | Info → `AboutDataView` | `info.aboutData` (bleibt) |
| Quellen und Lizenzen (NOTICE) | Info → `LicensesView` | `info.licenses` (bleibt) |
| Impressum | Info → `ImprintView` | `info.imprint` (neu) |
| Datenschutz | Info → `PrivacyPolicyView` | `info.privacy` (neu) |
| Fehler melden (`ProblemReport.mailtoURL`, keine Profildaten) | Info | `info.reportProblem` (bleibt) |
| Einstellungen | Info → Sheet | `info.settings` (neu) |
| Datenstand, Version | Info | – (Text) |
| Export mit Wiederherstellungscode | Einstellungen | `settings.export`, `export.recoveryCode` |
| Import | Einstellungen | `settings.import`, `import.code`, `import.confirm` |
| App-Sperre / Warnung ohne Gerätecode | Einstellungen | `settings.appLock`, `settings.noPasscodeWarning` |
| Katalog aktualisieren (auch Pull-to-Refresh) | Einstellungen | `settings.refresh` / `settings.refreshUnavailable` |
| Anderes Beispiel ansehen | Einstellungen (nur Beispiel) | `settings.switchExample` (neu) |
| Alle Daten löschen | Einstellungen | `settings.deleteAll`, `settings.deleteAll.confirm` |
| Fertig | Einstellungen | `settings.done` |

---

## 5 „Mein Weg“ und Fragenfluss (P2)

**Dateien von P2**
- Neu: `Features/Path/**`
- Geändert: `Features/Profile/**`

**Eingefrorene Einstiege** (Platzhalter von P0; die Signaturen dürfen sich nicht ändern):
- `MeinWegView(model: AppModel)`
- `PathQuestionSheet(model: AppModel, request: PathRequest)`
- `PathProgress(profile:flow:placeName:isExample:)`
- `PathQuestionMap.questionID(forMissingLabel:profile:) -> String?`

### 5.1 Screen „Mein Weg“ (`Features/Path/MeinWegView.swift`)

**Aufbau von oben nach unten** (ScrollView, Hintergrund page, Seitenrand 16, ID `path.view`):
1. Großer Titel „Mein Weg“ (`.navigationTitle`, `.large`). Das Zahnrad setzt RootView.
2. Nur im Beispielmodus bzw. mit DEBUG-Fixture: FIKTIV-Leiste über `.exampleProfileMarker(model.showsFictionalMarker)` (4.5).
3. `ProgressCard`:
   - eigenes Profil: Titel „{n} von 5 Stationen“, Text „Je mehr Sie angeben, desto weniger bleibt offen.“
   - Beispiel: Titel „Fiktives Beispiel“, Text „Nur zum Ansehen – keine echten Patientendaten.“
4. Fünf `StationRow` in der Reihenfolge Über Sie, Erkrankung, Befunde, Therapien, Wohnort (IDs `path.station.<rawValue>`). Status nach 5.6:

| Zustand | Statuszeile |
|---|---|
| erledigt | „Erledigt“ |
| aktuell | „Sie sind hier“ + „Noch {n} Fragen“ |
| offen | „Offen · {n} Fragen“; Wohnort: „Offen · für Entfernungen“ |
| gesperrt (Befunde, Therapien ohne Grunderkrankung) | „Offen · zuerst Erkrankung angeben“ |
| Beispiel | Chip „Beispiel“ |

5. Zielknoten `StationRow(title: „Bereit fürs Arztgespräch“, glyph: .goal, state: .open(detail: „Checkliste fürs Gespräch“), position: .last)` (ID `path.goal`) → push `ReadyForDoctorView(model:)` (P3). Im Beispielmodus entfällt er.
6. Hauptknopf in `bottomActionBar` (ID `path.continue`):

| Lage | Knopf | Aktion |
|---|---|---|
| noch nichts beantwortet | „Weg starten“ | `openPath(.resume)` |
| es gibt ein `.resume`-Ziel (5.6) | „Weiter bei {Station des Ziels}“ | `openPath(.resume)` |
| alle 5 erledigt (`completedCount == 5`) | „Bereit fürs Arztgespräch“ | push `ReadyForDoctorView` |
| Beispiel | `StartOwnProfileButton(style: .primaryBar)` | – |

**P0-Platzhalter** (damit P1 und P3 ihre UI-Tests ohne P2 grün bekommen): hüllt `ProfileOverviewView` ein (ID `path.view`) und hat schon den Knopf `path.continue` („Weg starten“ → `openPath(.resume)`; im Beispiel `StartOwnProfileButton`) und – nur ohne Beispiel – die Zeile `path.goal` (→ push `ReadyForDoctorView`-Platzhalter mit ID `ready.view`). P2 ersetzt den Rumpf, IDs und Ziele bleiben.

7. Textlink „Alle Angaben ansehen“ (ID `path.allDetails`) → push `ProfileOverviewView(model:)`. Der Titel dort heißt neu „Alle Angaben“.

**Tippen auf eine Station** → push `StationSummaryView(model:station:)` (5.2).

### 5.2 Steckbrief je Station (`Features/Path/StationSummaryView.swift`)

**Kopf:** `StationIcon(glyph, state)` 72, Titel `Typo.display`, Satz je Station:

| Station | Satz |
|---|---|
| Über Sie | „Viele Studien haben Alters- oder Geschlechtsgrenzen.“ |
| Erkrankung | „Studien suchen meist Menschen mit einer bestimmten Erkrankung.“ |
| Befunde | „Befunde wie Stadium und Biomarker prüfen viele Studien.“ |
| Therapien | „Viele Studien fragen nach Vorbehandlungen.“ |
| Wohnort | „Nur für die Entfernung zu Studienzentren.“ |

**Liste:** eine Zeile (`ListRowLabel`) je anwendbarer Frage. Links das Kurzlabel aus 5.4, rechts die aktuelle Antwort als Text aus dem Profil, z. B. „14.06.1965“, „Ja“, „Weiß nicht“ oder „Noch offen“.
- Eigenes Profil: Tippen → `openPath(.question(id), singleQuestion: true)`.
- Beispiel: Zeilen ohne Chevron und nicht tippbar.

**Knopf:**
- „Fragen beantworten“, wenn noch nichts beantwortet ist; sonst „Weiter mit Frage {k}“. Beides `openPath(.station(s))`.
- Ist die Station erledigt: Sekundärknopf „Noch einmal durchgehen“.
- Gesperrte Station: Hinweis „Zuerst die Erkrankung angeben.“ + Knopf „Erkrankung angeben“ → `openPath(.question("disease.primary"), singleQuestion: true)`.

**Abschnitt „Mehr angeben“:** Links (`ListRowLabel`) auf die passenden Detail-Editoren `ProfileSectionEditor(model:section:)`. Darüber bleiben alle Felder erreichbar, auch die ohne eigene Frage:

| Station | Detail-Editoren (`ProfileSection`) |
|---|---|
| Über Sie | `.basics`, `.reproductive`, `.exclusions` (Schwangerschaft/Stillzeit) |
| Erkrankung | `.diagnosis`, `.otherConditions`, `.exclusions` (Infektionen), `.completeness` |
| Befunde | `.diagnosis` (Stadium, Verlauf, Orte, ALSFRS), `.biomarkers`, `.labs`, `.performance`, `.exclusions` (Hirnmetastasen) |
| Therapien | `.therapies`, `.completeness` |
| Wohnort | `.home` |

Im Beispielmodus sind die Editoren schreibgeschützt (heutiges `isReadOnly`, ProfileSectionEditor.swift:114, 134). Deshalb zeigt der Steckbrief auch Werte, die keine Frage abdeckt, z. B. bei P1 die Bezeichnung „Adenokarzinom der Lunge, Oberlappen“, TNM „M1b“ und LOINC-Codes. Gerade deshalb trägt der Steckbrief die FIKTIV-Leiste (4.5).

### 5.3 Frage-Screen (`Features/Path/PathQuestionSheet.swift`, `PathQuestionScreen.swift`, `PathFlowController.swift`)

**Rahmen**
- Sheet `.presentationDetents([.large])`, Wischen zum Schließen erlaubt (= „Später weiter“).
- Innen ein `NavigationStack` für Unterlisten.
- Zustand in `@MainActor @Observable final class PathFlowController`:
  - `request`, `currentQuestionID`, `history: [String]`
  - Auswahl des aktuellen Screens, `isSaving`
  - `didFinish: Bool` – wird vor jedem regulären Schließen gesetzt („Später weiter“ nach dem Pausieren, „Fertig“, „Zu Mein Weg“)
- **Wischen zum Schließen (R12):** `PathQuestionSheet` hängt an den äußeren Container (nicht an Unterlisten des inneren Stacks) `.onDisappear { if !controller.didFinish { Task { await model.pauseQuestionFlow(resumeAt: controller.currentQuestionID) } } }`. RootView braucht dafür keinen Hook; `sheet(item:)` setzt `pathRequest` selbst auf nil. Während `isSaving` ist das Wischen gesperrt (`.interactiveDismissDisabled(controller.isSaving)`).
- Berechnung über `PathQuestionCatalog` (5.4) mit `PathContext(profile:flow:placeName:)`, jeweils aus dem aktuellen `model.state`.

**Aufbau** (ID `question.view`):
1. **Kopfzeile:** links `RoundIconButton("chevron.left", „Zurück“)` (ID `question.back`; fehlt auf der ersten Frage des Aufrufs); rechts Textlink „Später weiter“ (ID `question.later`).
2. **Fortschritt:** `QuestionProgressBar(total: n, current: i, label: „Station {Titel} · Frage {i+1} von {n}“)` (ID `question.progress`). n = anwendbare Fragen der Station, neu berechnet nach jedem „Weiter“.
3. `CompanionBubble(Begleitsatz)`.
4. **Frage:** Titel `Typo.question` (Trait `.isHeader`, ID `question.title`), darunter optional der Hinweis `Typo.secondary` inkSecondary.
5. **Antworten:**
   - `AnswerCard`s, Abstand 12, IDs `answer.<frage-id>.<option-id>`
   - oder die Spezialeingabe der Frage: Datum, Zahl, Matrix, Liste
   - **Options-IDs** (Konstanten im Katalog, P2): Die Ausweg-Karte heißt **immer** `unknown` („Weiß nicht“, „Möchte ich nicht angeben“, „Keinen Ort angeben“, „Keine Werte zur Hand“, „Nicht getestet oder weiß nicht“, „Weiß nicht genau“). Ja/Nein heißen `yes`/`no`, „Keine davon“/„Keines davon“/„Keine weiteren Erkrankungen“ heißen `none`, übrige Karten tragen einen sprechenden Namen in lowerCamelCase (z. B. `female`, `stageIV`, `ecog2`). Matrixzeilen: `answer.<frage-id>.<zeile>.<yes|no|unknown>` (über `TriStateRow(idPrefix:)`). Ausgenommen ist nur der Listen-Screen `therapies.list` (Ausweg ist „Weiter“ ohne Eintrag).
   - **Datumseingabe ohne Rad:** volles Datum mit `DatePicker` im Stil `.compact` (Systemfeld mit Kalender, per Tippen und VoiceOver bedienbar); Monat/Jahr mit zwei `Picker` im Stil `.menu` (Monat, Jahr absteigend). Ein Rad verlangt genaues Ziehen und ist für Menschen mit motorischen Einschränkungen (z. B. ALS) schwer bedienbar. Wo dieser Plan „Rad“ sagt, ist diese Eingabe gemeint.
   - **Geschützte Eingaben:** Gesundheitsdaten-Felder mit `.healthDataInput()` (HealthDataInput.swift:20); Suchfelder immer `.searchable` + `.healthDataSearch()` (:28; schaltet Rechtschreibprüfung und QuickType ab, wie ProfileSectionEditor.swift:249); Freitext immer `ProtectedTextField`/`ProtectedTextEditor` (:195, :263; Kopieren nur lokal mit Ablauf).
6. **Hinweiskasten** (sand, Radius 16, `Typo.secondary`, nur bei Bedarf): Löschhinweise, Mischstand, Stadium IV.
7. **Leiste:** `bottomActionBar { Button(„Weiter“).buttonStyle(.primary) }` (ID `question.next`). Gesperrt, solange nichts gewählt ist oder eine Eingabe ungültig ist. Auf der letzten Frage des Aufrufs heißt der Knopf im Weg und beim Durchgehen „Station abschließen“ (danach „Station … erledigt“), in der Einzelfrage „Fertig“ (`PathFlowController.nextButtonTitle`, Korrekturrunde).

**`StationDoneView`** (`Features/Path/StationDoneView.swift`) nach der letzten Frage einer Station im Fluss-Modus:
- `StationDoneScene`
- Titel „Station {Titel} erledigt“, Text „Ihre Angaben sind gespeichert.“
- Haptik `.gentleFeedback(.success, …)`
- „Weiter zu {nächste Station}“ (`.primary`, nur wenn es eine nicht gesperrte nächste Station gibt) und Textlink „Zu Mein Weg“
- Nur wenn `completedCount == 5`: Titel „Alle Stationen erledigt“, Knopf „Zu Mein Weg“. (Nicht „vollständig“ – das Wort ist für die Vollständigkeitsbestätigung reserviert.)
- **Sonderfall Erkrankung ohne Grunderkrankung** (letzte Frage der Station beantwortet, aber `disease.primary` mit „Weiß nicht“): kein „erledigt“. Titel „Erkrankung noch offen“, Text „Ohne Erkrankung bleiben Befunde und Therapien gesperrt.“, Knöpfe „Erkrankung angeben“ (→ `disease.primary`) und „Weiter zu Wohnort“ bzw. Textlink „Zu Mein Weg“. Keine Haptik.
- Keine Belohnung, kein Hinweis auf Ergebnisse.

**VoiceOver-Fokus nach „Weiter“:** auf den Begleitsatz (`@AccessibilityFocusState`). Die visuelle Reihenfolge Begleitsatz → Fragetitel → Hinweis → Antworten ist zugleich die Lesereihenfolge; der Begleitsatz wird so nicht übersprungen.

### 5.4 Fragenkatalog (`Features/Path/Model/PathQuestionCatalog.swift`)

**Datentypen**
```swift
struct PathContext { let profile: Profile; let flow: QuestionFlowState; let placeName: String?
    var diseaseKind: ProfileDiseaseKind? ; var tumorKind: ProfileTumorKind ; var lungType: ProfileLungCancerType
    func status(_ key: String) -> Bool? ; func gate(_ id: String) -> String? }
struct PathQuestion: Identifiable {
    let id: String; let station: PathStation; let shortLabel: String
    let isApplicable: (PathContext) -> Bool
    let hasStoredValue: (PathContext) -> Bool          // „gilt als beantwortet“ ohne Flow-Eintrag
    let dependents: [String]                          // Folgefragen für den Einzelfrage-Modus
    let answerText: (PathContext) -> String           // für den Steckbrief
}
enum PathQuestionCatalog { static let ordered: [PathQuestion]; static func question(_ id: String) -> PathQuestion?
    static func applicable(_ station: PathStation, _ ctx: PathContext) -> [PathQuestion] }
```

**Darstellung**
- Je Frage gibt es eine eigene View in `Features/Path/Questions/`: `<FrageID>QuestionView.swift` bzw. gemeinsame Views für gleiche Formen: `YesNoUnknownQuestionView`, `MarkerQuestionView`, `TriStateMatrixQuestionView`.
- Sie liefern dem Controller eine `PendingAnswer` mit `gateAnswer`, `mutate`-Closure und optionalem Hinweis.
- Gesundheitsdaten-Eingabefelder nutzen `.healthDataInput()` (DesignSystem/HealthDataInput.swift:20).

**Schreibregel:** Jede Antwort schreibt über den vorhandenen Entwurf.
- `var d = <Draft>(profile: profile); <setzen>; d.apply(to: &profile)` innerhalb von `model.recordAnswer(...) { profile in … }`.
- Ausnahmen:
  - Wohnort über `recordPlaceAnswer`
  - Ja/Nein-Diagnosen über `ProfileCodedQuestion.apply(_:to:)` (ProfileCodes.swift:123–143)

**Legende:** „Bed.“ = Bedingung. „Beantw.“ = gilt ohne Flow-Eintrag als beantwortet, wenn … zutrifft. Piktogramme = `AnswerPictogram.Kind`. „Weiß nicht“ hat überall das Piktogramm `unknown`.

#### Station 1 „Über Sie“ (`aboutYou`) – Frau oder ohne Angabe: 4 Fragen, Mann: 2

**`about.birth`** – Kurzlabel „Geburtsdatum“ · Bed. immer · Beantw. `birthDate != nil`
- Frage: „Wann sind Sie geboren?“ · Begleiter: „Viele Studien haben Altersgrenzen.“
- Karte „Datum wählen“ (`calendar`) klappt darunter `DatePicker` im Stil `.compact` auf (Bereich 01.01.1900 … Stichtag; 5.3 „Datumseingabe ohne Rad“). Startwert: gespeichertes Datum, sonst 01.01.1960 – nur angezeigt, nicht gespeichert.
- Karte „Möchte ich nicht angeben“ (`personNeutral`, Options-ID `unknown`) → nil.
- Schreibt `ProfileBasicsDraft.birthDate` = `YYYY-MM-DD`.
- Ein gespeichertes Teildatum (`YYYY`, `YYYY-MM`) erscheint als vorausgewählte Karte „Gespeichert: {Text}“ und bleibt, bis das Datum geändert wird (Profil-Bericht Risiko 6). Offene Entscheidung E4: nur Monat und Jahr.

**`about.sex`** – „Geschlecht“ · immer · `sex != nil` · Folgefragen pregnancy, childbearing
- Frage: „Welches biologische Geschlecht haben Sie?“ · Begleiter: „Manche Studien sind nur für Frauen oder nur für Männer.“
- Karten:
  - „Weiblich“ (`personA`) → `"female"`
  - „Männlich“ (`personB`) → `"male"`
  - „Möchte ich nicht angeben“ (`personNeutral`) → nil
  - ein anderer gespeicherter Wert → vierte Karte „Gespeichert: {Wert}“, vorausgewählt, bleibt erhalten
- Schreibt `ProfileBasicsDraft.sex`.

**`about.pregnancy`** – „Schwangerschaft und Stillzeit“ · Bed. `sex != "male"` · Beantw. `pregnant != nil || breastfeeding != nil`
- Frage: „Sind Sie derzeit schwanger oder stillen Sie?“ · Begleiter: „Viele Studien schließen eine Schwangerschaft aus.“

| Karte | Piktogramm | Schreibt (`ProfileExclusionsDraft`) | vorausgewählt bei |
|---|---|---|---|
| „Nein, beides nicht“ | `circleEmpty` | pregnant = false, breastfeeding = false | (false, false) |
| „Ich bin schwanger“ | `circleDot` | pregnant = true; breastfeeding unverändert | pregnant = true, breastfeeding ≠ true |
| „Ich stille“ | `drop` | breastfeeding = true; pregnant unverändert | breastfeeding = true, pregnant ≠ true |
| „Weiß nicht“ | `unknown` | beide nil | (nil, nil) und Frage beantwortet |

- Alle anderen Kombinationen, z. B. (true, true) oder (false, nil), sind ein Mischstand nach Regel R6.

**`about.childbearing`** – „Schwangerschaft möglich“ · `sex != "male"` · `childbearingPotential != nil`
- Frage: „Könnten Sie derzeit schwanger werden?“ · Begleiter: „Dann verlangen Studien oft eine sichere Verhütung.“

| Karte | Unterzeile | Piktogramm | Schreibt (`ProfileReproductiveDraft`) |
|---|---|---|---|
| „Ja, das ist möglich“ | – | `moon` | childbearingPotential = true, postmenopausal = false |
| „Nein, die Wechseljahre liegen hinter mir“ | „seit mindestens 12 Monaten keine Regelblutung“ | `calendarCheck` | childbearingPotential = false, postmenopausal = true |
| „Nein, aus einem anderen Grund“ | „z. B. nach einer Operation“ | `shield` | childbearingPotential = false; postmenopausal unverändert |
| „Weiß nicht“ | – | `unknown` | childbearingPotential = nil; postmenopausal unverändert |

- Vorauswahl:
  - cbp true → Ja
  - cbp false und post true → Wechseljahre
  - cbp false und post ≠ true → anderer Grund
  - cbp nil und Frage beantwortet → Weiß nicht

#### Station 2 „Erkrankung“ (`disease`) – NSCLC 7 Fragen, SCLC 6, Brust 6, ALS 6, Blutkrebs 5–6, andere solide Tumoren 6, andere Erkrankung ohne Krebs 5, Erkrankung unbekannt 4

**`disease.primary`** – „Erkrankung“ · immer · Beantw. Grunderkrankung vorhanden (`diseaseKind != nil`) · Folgefragen alle `disease.*`
- Frage: „Welche Erkrankung steht bei Ihnen im Mittelpunkt?“ · Begleiter: „Danach richten sich die nächsten Fragen.“
- Karten:
  - „Lungenkrebs“ (`lungs`) → `setKind(.lungCancer)`
  - „Brustkrebs“ (`breast`) → `.breastCancer`
  - „ALS“ / „Amyotrophe Lateralsklerose“ (`neuron`) → `.als`
  - „Andere Erkrankung“ / „aus einer Liste wählen“ (`search`) → öffnet `DiagnosisPickerSheet`: Gruppen aus `ProfileDiagnosisCatalog.groups` (ProfileDiagnosisCatalog.swift:123–198) mit Suche über Name und Synonyme. Wiederverwendung der Auswahl aus ProfileDiagnosisForm.swift. Nach der Wahl: `setKind(.other)` + `selectEntry(entry)`; die Karte zeigt „Andere Erkrankung: {Name}“.
  - „Weiß nicht“ / „Später ergänzen“ → schreibt nichts
- Schreibt `ProfileDiagnosisDraft` → `apply`.
- **Wechsel einer gespeicherten Grunderkrankung** erst nach `confirmationDialog`:
  - Titel „Erkrankung wechseln?“
  - Text „Stadium, Gewebeart, Verlauf, Beginn, Metastasen-Orte und die Angabe zu Hirnmetastasen der bisherigen Erkrankung werden entfernt. Biomarker und Behandlungen bleiben unter „Alle Angaben“ erhalten.“
  - Knöpfe „Wechseln“ / „Abbrechen“
  - **Warum ein eigener Reset nötig ist:** `setKind` setzt nur histology, stage, lungType und otherCode/otherName zurück (ProfileDiagnosisDraft.swift:169–179). `applyPrimary` übernimmt aber `onsetDate` (:268) und über `updatedDiseaseStatus` die alten Status-Antworten (:300–306) in die neue Grunderkrankung, und bei einem Ziel ohne Krebs läuft `applyMetastasisSites` nicht (:231–234), sodass C79.x-Einträge stehen bleiben. Bei Lunge → ALS würde das Diagnosedatum des Krebses zum ALS-Beginn.
  - **Umsetzung (P2, in `Features/Profile/Model/ProfileDiagnosisDraft.swift`):** neue Methode `mutating func resetForDiseaseChange()` – alle Status-Schlüssel auf `.unknown`, `onsetDate = nil`, Metastasen-Orte leeren, `brainMetastases = .unknown`. Der Fragenfluss ruft sie nach der Bestätigung vor `setKind`/`selectEntry` auf. Weil `apply` bei einem Ziel ohne Krebs die Orte nicht anfasst, entfernt der Schreibblock C77–C79 (einschließlich C79.3) dann ausdrücklich über `ProfileCodedQuestion.brainMetastases.apply(.unknown, …)` und das Entfernen der Ortseinträge.
  - Im selben `recordAnswer` werden über `invalidating:` (4.7) die Flow-Einträge der krankheitsabhängigen Fragen gelöscht, damit sie neu gefragt werden: `disease.lungType`, `.histology`, `.onset`, `.course`, `.hemaResponse`, `.alsAids`, alle `findings.*` außer `findings.labs` und `findings.ecog`, `therapies.alsMeds`. Die Liste steht als `PathQuestionCatalog.diseaseDependentIDs` im Katalog.
  - **R7** gilt für `disease.primary` nur, wenn die Erkrankung gleich bleibt; beim Wechsel ersetzt dieser Reset die Konsistenz-Vorstufe.
- „Weiß nicht“ trägt die Frage in `answeredQuestionIDs` ein und setzt den Fortsetzpunkt auf die nächste Frage. Für Fortschritt und `.resume` zählt `disease.primary` ohne Grunderkrankung aber **weiter als offen** (5.6). Die Station bleibt offen, Befunde und Therapien bleiben gesperrt.

**`disease.lungType`** – „Art des Lungenkrebses“ · Bed. `diseaseKind == .lungCancer` · Beantw. `lungType != .unknown`
- Frage: „Welche Art von Lungenkrebs steht im Befund?“ · Begleiter: „Studien unterscheiden die Formen genau.“
- Karten:
  - „Nicht-kleinzellig (NSCLC)“ / „häufigste Form, z. B. Adenokarzinom“ (`cellsA`)
  - „Kleinzellig (SCLC)“ (`cellsB`)
  - „Anderer Lungentumor“ / „z. B. Karzinoid“ (`cellsC`)
  - „Weiß nicht“
- Schreibt `ProfileDiagnosisDraft.setLungType(_:)` (:182–196).

**`disease.histology`** – „Gewebeart“ · Beantw. `histology != nil`
- Bed.: (Lunge und Art ∈ {NSCLC, anderer Tumor}) oder Brust oder (andere Erkrankung und `tumorKind == .solidTumor`). Bei SCLC setzt `setLungType` die Gewebeart selbst.
- Frage: „Welche Gewebeart steht im Befund?“ · Begleiter: „Zum Beispiel „Adenokarzinom“ – das steht oft im Arztbrief.“
- Karten aus `draft.histologyOptions` (ProfileDiagnosisDraft.swift:142), Namen über `ProfileHistology.name`; Piktogramme `cellsA`/`cellsB`/`cellsC` reihum.
  - NSCLC: „Adenokarzinom“, „Plattenepithelkarzinom“, „Anderer Untertyp“ (öffnet die übrigen Werte aus `ProfileHistology.lungNonSmallCell`), „Steht nicht im Befund oder weiß nicht“ → `non_small_cell_carcinoma_nos`, **nicht nil**. Sonst ginge „nicht-kleinzellig“ verloren (ProfileDiagnosisForm.swift:211–216).
  - Brust und andere: alle Optionen; „Weiß nicht“ → nil.
  - Bei mehr als 5 Optionen: die ersten 4 + „Weitere anzeigen“.
  - Ein fremder gespeicherter Wert → zusätzliche Karte „Gespeichert: {Name}“.

**`disease.onset`** – „Beginn“ · Bed. ALS oder andere Erkrankung ohne Krebs: `diseaseKind != nil && tumorKind == .nonCancer` · Beantw. `onsetDate != nil`
- Wichtig: `tumorKind` liefert auch bei `kind == nil` `.nonCancer` (ProfileDiagnosisDraft.swift:99), und `apply` bricht bei `kind == nil` ab (:229). Ohne die Prüfung auf `diseaseKind` erschiene die Frage nach „Weiß nicht“ bei der Erkrankung, und die Eingabe ginge still verloren.
- Frage:
  - ALS: „Wann begannen die ersten Beschwerden?“ · Begleiter „ALS-Studien fragen nach der Zeit seit Beginn.“
  - sonst: „Seit wann haben Sie die Erkrankung?“ · Begleiter „Manche Studien fragen nach der Dauer.“
- Karte „Monat und Jahr wählen“ (`calendar`) → Rad Monat/Jahr, schreibt `YYYY-MM` (die Engine liest das als 15. des Monats, `MatchingEngine.parseDate`). „Weiß nicht“ → nil.
- Schreibt `ProfileDiagnosisDraft.onsetDate`.
- Bei Krebs nur im Detail-Editor, weil die Angabe im aktuellen Katalog wirkungslos ist (Profil-Bericht §3 Nr. 13).

**`disease.course`** – „Verlauf“ · Bed. `tumorKind ∈ {solidTumor, hematologic}` · Beantw. `newly_diagnosed != nil || recurrent_or_relapsed != nil`
- Frage: „Wie ist der Stand der Erkrankung?“ · Begleiter: „Manche Studien suchen neu Erkrankte, andere Menschen nach einem Rückfall.“

| Karte | Piktogramm | Schreibt (`setAnswer` auf `disease_status`) |
|---|---|---|
| „Neu festgestellt, noch unbehandelt“ | `calendar` | newly_diagnosed = true, recurrent_or_relapsed = false |
| „Nach einer Behandlung zurückgekehrt“ | `spread` | recurrent_or_relapsed = true, newly_diagnosed = false |
| „In Behandlung, kein Rückfall“ | `local` | beide false |
| „Weiß nicht“ | `unknown` | beide Schlüssel entfernt |

- (true, true) ist ein Mischstand.

**`disease.hemaResponse`** – „Ansprechen“ · Bed. `tumorKind == .hematologic && newly_diagnosed != true` · Beantw. `in_remission != nil || refractory != nil`
- Frage: „Wie hat die Erkrankung auf die letzte Behandlung angesprochen?“ · Begleiter: „Studien fragen oft nach dem Ergebnis der letzten Behandlung.“
- Karten:
  - „Keine Krankheitszeichen mehr (Remission)“ (`circleEmpty`) → in_remission = true, refractory = false
  - „Hat nicht angesprochen“ (`spread`) → refractory = true, in_remission = false
  - „Teilweise oder anders“ (`local`) → beide false
  - „Weiß nicht“ → beide entfernt

**`disease.otherConditions`** – „Weitere Erkrankungen“ · immer · Beantw. `ProfileConditionsDraft.count(in:) > 0`
- Frage: „Haben Sie noch andere Erkrankungen?“ · Begleiter: „Manche Studien schließen bestimmte Erkrankungen aus.“
  - Bewusst **nicht** „Je mehr …“: Begleiterkrankungen erweitern die Krankheitsbereiche (Profil-Bericht Risiko 10).
- Listen-Screen:
  - **Schnellauswahl** (`AnswerCard`, `.multiple`, ohne Piktogramm) mit Namen aus dem Katalog: Bluthochdruck I10.90, Diabetes Typ 2 E11.90, Früherer Herzinfarkt I25.29, Koronare Herzkrankheit (KHK) I25.9, Herzschwäche (Herzinsuffizienz) I50.9, Lungenfibrose J84.1, Chronische Nierenerkrankung N18.9, Leberzirrhose K74.6
  - darunter die schon gespeicherten weiteren Erkrankungen als ausgewählte Karten
  - Knopf „Weitere suchen“ → `DiagnosisPickerSheet` ohne die Grunderkrankung (Suche mit `.healthDataSearch()`)
  - **gleich große Ausweg-Karten** (exklusiv zur Schnellauswahl): „Keine weiteren Erkrankungen“ (`circleEmpty`, ID `none`) und „Weiß nicht“ (`unknown`). Beide schreiben nichts und tragen die Frage als beantwortet ein. „Keine weiteren Erkrankungen“ ist nur wählbar, wenn keine weitere Erkrankung gespeichert ist (sonst deaktiviert mit Unterzeile „Gespeicherte Erkrankungen erst entfernen“).
- Abwählen einer gespeicherten Erkrankung nur nach Rückfrage „{Name} entfernen?“. Status und Datum nur im Detail-Editor.
- Schreibt `ProfileConditionsDraft.add(_:)` / `remove(id:)`.
- „Weiter“ ist immer aktiv; eine leere Liste ist erlaubt.

**`disease.infections`** – „Infektionen“ · immer · Beantw. mindestens eine Zeile ≠ unknown
- Frage: „Haben Sie eine dieser Infektionen?“ · Begleiter: „Viele Studien fragen danach. Eine Impfung zählt nicht.“
- Eingabe:
  - oben `AnswerCard` „Keine davon“ (`shieldPlus`) – setzt alle drei auf Nein
  - darunter drei `TriStateRow`: „HIV-Infektion“, „Hepatitis B“, „Hepatitis C“
- Schreibt `ProfileExclusionsDraft.setAnswer(_:for:)` für `.hiv`, `.hepatitisB`, `.hepatitisC` (Nein = `verification: refuted`; Weiß nicht = Eintrag entfernt).
- Eine Zeile ohne Auswahl bleibt unverändert. Diese Matrix bildet jeden Mischstand ab.

**`disease.alsAids`** – „Hilfsmittel“ · Bed. ALS · Beantw. mindestens eine Zeile ≠ unknown
- Frage: „Nutzen Sie eines dieser Hilfsmittel?“ · Begleiter: „ALS-Studien fragen oft danach.“
- Eingabe: „Keines davon“ + `TriStateRow` „Ernährungssonde (PEG)“, „Tracheostoma“, „Dauerhafte Beatmung“.
- Schreibt `ProfileCodedQuestion.gastrostomy/.tracheostomy/.ventilation.apply`.
- Bildet P3 ab (Tracheostoma Nein, die anderen beiden offen).

**`disease.conditionsComplete`** – „Vollständigkeit Erkrankungen“ · immer, letzte Frage der Station · Beantw. `completeness.conditions == true`
- Frage: „Haben Sie damit alle Ihre Erkrankungen genannt?“ · Begleiter: „Dann wertet die App Erkrankungen, die fehlen, als „nicht vorhanden“.“
- Hinweis: „Nur bestätigen, wenn alle bekannten Erkrankungen eingetragen sind.“
- Karten:
  - „Ja, vollständig“ (`listCheck`) → `completeness.conditions = true`
  - „Noch nicht alle“ (`listOpen`) → false
  - „Weiß nicht“ → false
- Schreibt den neuen getrennten `ProfileCompletenessDraft` (5.7).

#### Station 3 „Befunde“ (`findings`) – gesperrt ohne Grunderkrankung

Anzahl: NSCLC metastasiert 14 (13 bei neu festgestellt), NSCLC nicht metastasiert 15, Brust metastasiert 16, ALS 6, Blutkrebs 2, andere solide Tumoren 7–9, andere Erkrankung 1. Mit „Nein“ beim Biomarker-Test fallen die Marker-Fragen weg (NSCLC metastasiert dann 9).

**`findings.stage`** – „Stadium“ · Bed. `tumorKind == .solidTumor` · Beantw. `stage != nil`
- Frage: „Welches Stadium steht in Ihrem Arztbrief?“ · Begleiter: „Zum Beispiel „Stadium IVA“ oder „UICC IV“.“
- Karten „Stadium I“, „Stadium II“, „Stadium III“, „Stadium IV“ (Brust zusätzlich „Stadium 0“), Piktogramm `stage`. Antippen klappt die Unterstufen als Chips auf (`ProfileStages`, ProfileDiagnosisCatalog.swift:284–293).
  - **Lunge:** nur Unterstufen wählbar (Profil-Bericht Risiko 11). Dazu der Chip „IV, Unterstufe nicht bekannt“ → stage nil und `metastatic = true` mit Hinweiskasten „Stadium IV heißt: Metastasen in anderen Körperteilen. Das wird übernommen.“
  - **Brust/andere:** auch die Gruppe ist wählbar, wenn sie in der Liste steht.
  - „Weiß nicht“ → nil. Ein fremder gespeicherter Wert → Karte „Gespeichert: {Wert}“.
- Schreibt `ProfileDiagnosisDraft.stage` (+ `setAnswer(.yes, for: "metastatic")`).

**`findings.metastatic`** – „Metastasen“ · solid · Beantw. `metastatic != nil` · Folgefragen sites, locallyAdvanced, unresectable
- Frage (S2): „Hat sich der Krebs in andere Körperteile ausgebreitet?“
- Hinweis: „z. B. Knochen, Leber – im Befund „Metastasen““ · Begleiter: „Viele Studien fragen danach.“
- Karten:
  - „Ja“ / „an andere Stellen im Körper“ (`spread`) → true
  - „Nein“ / „nur Ursprungsort oder nahe Lymphknoten“ (`local`) → false
  - „Weiß nicht“ / „Bleibt offen, später ergänzen“ → Schlüssel entfernt
- **Abgeleitetes Ja** (`showsDerivedMetastaticAnswer`, ProfileDiagnosisDraft.swift:123): „Ja“ ist vorausgewählt mit der Unterzeile „aus Ihren Angaben übernommen“. Gespeichert wird erst mit „Weiter“.
- **Nein/Weiß nicht bei gespeicherten Orten:** Hinweiskasten „Diese Orte werden entfernt: {Namen}.“ (`metastasisSitesDiscardedOnSave`, :117).

**`findings.sites`** – „Orte der Metastasen“ · Bed. `metastatic == true` · Beantw. mindestens ein Ort gespeichert
- Frage: „Wo wurden Metastasen gefunden?“ · Begleiter: „Manche Studien fragen nach bestimmten Orten.“
- Hinweis: „Mehrere Antworten möglich. Nach dem Gehirn fragt die nächste Frage.“
- 8 kompakte Karten (`.multiple`, ohne Piktogramm, minHeight 56) aus `ProfileMetastasisSite.all` (ProfileDiagnosisCatalog.swift:314–323) + „Weiß nicht genau“ (exklusiv). Sind Orte gespeichert, kommt dazu der Hinweis „Gespeicherte Orte werden entfernt.“
- Schreibt `ProfileDiagnosisDraft.setSite(_:selected:)`.

**`findings.brain`** – „Hirnmetastasen“ · solid · Beantw. Antwort ≠ unknown
- Frage: „Wurden Metastasen im Gehirn festgestellt?“ · Begleiter: „Viele Studien fragen danach – auch nach bereits behandelten Hirnmetastasen.“
- Karten „Ja“ (`brain`), „Nein“ (`no`), „Weiß nicht“.
- Schreibt `ProfileCodedQuestion.brainMetastases.apply` (C79.3). Dasselbe Feld wie im Editor „Pflichtfragen“.

**`findings.locallyAdvanced`** – „Lokal fortgeschritten“ · Bed. solid und `metastatic != true`
- Frage: „Ist der Tumor in Nachbargewebe oder nahe Lymphknoten gewachsen?“
- Hinweis: „Im Arztbrief: „lokal fortgeschritten““ · Begleiter: „Manche Studien suchen genau diese Situation.“
- Karten Ja (`yes`) / Nein (`no`) / Weiß nicht → `locally_advanced`.

**`findings.unresectable`** – „Operation möglich“ · Bed. solid und `metastatic != true`
- Frage: „Kann der Tumor operiert werden?“ · Begleiter: „Manche Studien suchen Menschen, bei denen keine Operation möglich ist.“
- Karten:
  - „Ja, eine Operation ist möglich“ (`yes`) → `unresectable = false`
  - „Nein, nicht operabel“ (`no`) → true
  - „Weiß nicht“ → entfernt

**`findings.measurable`** – „Messbare Herde“ · solid
- Frage: „Gibt es Tumorherde, die man in Bildern messen kann?“
- Hinweis: „Im Arztbrief oft „messbar nach RECIST““ · Begleiter: „Viele Studien setzen das voraus.“
- Karten Ja (`ruler`) / Nein (`no`) / Weiß nicht → `measurable_disease`.

**`findings.progressive`** – „Zuletzt gewachsen“ · Bed. solid und `newly_diagnosed != true`
- Frage: „Ist die Erkrankung zuletzt gewachsen?“
- Hinweis: „z. B. größer oder mit neuen Herden in der letzten Untersuchung“ · Begleiter: „Manche Studien fragen nach dem Verlauf seit der letzten Behandlung.“
- Karten Ja (`spread`) / Nein (`local`) / Weiß nicht → `progressive`.

**`findings.molecularTested`** – „Biomarker-Test“ (Weiche) · Bed. Lunge oder Brust · Beantw. Weichenwert gesetzt oder ein geführter Marker gespeichert
- Frage: „Wurde Ihr Tumor auf Biomarker untersucht?“
- Hinweis: „z. B. EGFR oder HER2 – steht im Befund der Molekularpathologie“ · Begleiter: „Viele Studien richten sich nach Biomarkern.“
- Karten „Ja“ (`dna`), „Nein“ (`no`), „Weiß nicht“ → `gateAnswer` "yes"/"no"/"unknown".
- Schreibt keine Profildaten; „Nein“ löscht nichts.
- Vorauswahl: der gespeicherte Weichenwert, sonst „Ja“, wenn ein geführter Marker gespeichert ist.

**`findings.geneTested`** – wie oben für ALS
- Frage: „Wurde ein ALS-Gentest gemacht?“
- Hinweis: „z. B. SOD1 oder C9orf72“ · Begleiter: „Manche ALS-Studien richten sich nach Genveränderungen.“

**`findings.marker.<MARKER>`** – Kurzlabel = `marker.title` · Beantw. Marker gespeichert
- Bed.: Weiche = "yes" oder Marker gespeichert. Eine Frage je geführtem Marker aus `ProfileBiomarkerCatalog.guidedMarkers(for:)` (ProfileBiomarkerCatalog.swift:116), in Katalogreihenfolge:
  - Lunge: EGFR, ALK, ROS1, KRAS, PD-L1 (5)
  - Brust: ER, PR, HER2, BRCA1, BRCA2, PIK3CA, ESR1 (7)
  - ALS: SOD1, C9orf72, FUS (3)
- Frage: „Was steht zu {marker.title} im Befund?“ · Hinweis: `marker.help`.
- Begleiter:
  - Lunge: „Viele Lungenkrebs-Studien fragen danach.“
  - Brust: „Viele Brustkrebs-Studien fragen danach.“
  - ALS: „Manche ALS-Studien fragen danach.“
- Karten: `marker.choices` mit den Titeln aus dem Katalog, kompakt ohne Piktogramm, + „Nicht getestet oder weiß nicht“.
- Zusatzfelder unter der gewählten Karte:
  - `.percentDeterminesResult` (PD-L1): Zahl 0–100 %, „Weiter“ gesperrt, bis die Zahl gültig ist
  - `.optionalPercent` (ER/PR): Zahl optional
  - `.variantText`: Freitext optional
- Schreibt `ProfileBiomarkerDraft.setState(_:for:)`.
  - „Nicht getestet oder weiß nicht“ entfernt den geführten Eintrag.
  - War vorher etwas gespeichert, kommt zuerst der Hinweiskasten „Der gespeicherte Befund wird entfernt.“

**`findings.labs`** – „Laborwerte“ · Bed. Grunderkrankung vorhanden · Beantw. mindestens ein Wert gespeichert
- Frage: „Haben Sie Werte aus Ihrem letzten Befund?“
- Begleiter: „Studien prüfen oft einzelne Laborwerte.“ · Hinweis: „Werte, die älter als 6 Monate sind, berücksichtigt die App nicht.“
- Listen-Screen:
  - Zeilen für die Pflichtwerte der Erkrankung (`requiredLabKeys`, ProfileOverviewSummary.swift:202–216), gespeicherte Werte zuerst
  - Tippen → Sheet mit `ProfileLabEntryFields` (ProfileLabsForm.swift:98–152)
  - „Weiteren Wert hinzufügen“ → `ProfileAddLabSheet` (:157–208)
  - veraltete Werte mit `ProfileWording.labOutdated`
  - Ausweg als **gleich große** `AnswerCard` „Keine Werte zur Hand“ (`unknown`, ID `unknown`): schreibt nichts, trägt die Frage als beantwortet ein; nur wählbar, solange kein neuer Wert in diesem Screen eingetragen ist
- Knopf: „Weiter“ (gesperrt bei einem Eintrag ohne Wert, Text `labValueMissing`). Der frühere Textlink „Ohne Laborwerte weiter“ entfällt zugunsten der Karte.
- Schreibt `ProfileLabsDraft`.

**`findings.ecog`** – „Alltag (ECOG)“ · Bed. `tumorKind ∈ {solidTumor, hematologic}` · Beantw. ECOG gespeichert
- Frage: „Wie sehr schränkt die Erkrankung Ihren Alltag ein?“ · Begleiter: „Fast alle Krebsstudien fragen danach. Im Arztbrief steht dafür oft „ECOG“.“

| Karte | Unterzeile | Piktogramm | ECOG |
|---|---|---|---|
| „Voll aktiv“ | „ECOG 0 · keine Einschränkungen im Alltag“ | `shoeRun` | 0 |
| „Leichte Arbeit geht“ | „ECOG 1 · Anstrengendes nicht mehr“ | `shoeWalk` | 1 |
| „Selbstversorgung geht“ | „ECOG 2 · Arbeiten nicht; mehr als den halben Tag auf den Beinen“ | `house` | 2 |
| „Oft im Bett oder Sessel“ | „ECOG 3 · mehr als den halben Tag; Selbstversorgung eingeschränkt“ | `armchair` | 3 |
| „Ganz auf Hilfe angewiesen“ | „ECOG 4 · an Bett oder Sessel gebunden“ | `bed` | 4 |
| „Weiß nicht“ | – | `unknown` | entfernt |

- Schreibt `ProfilePerformanceDraft.ecog`. Bei einer Änderung wird das Datum heute; ändern lässt es sich im Detail-Editor.
- Die Piktogramme zeigen keine leidenden Menschen (Leitplanken Z. 30).

**`findings.alsfrs`** – „ALSFRS-R“ · Bed. ALS · Beantw. Wert gespeichert
- Frage: „Wie hoch ist Ihr ALSFRS-R-Wert?“ · Begleiter: „Ihre ALS-Ambulanz kennt den Wert. Er liegt zwischen 0 und 48.“
- Karte „Wert eingeben“ (`numberCard`) → Zahl 0–48 + „Stand vom“ (Monat/Jahr). „Weiß nicht“ → Wert entfernt.
- **Datum:** Bei gespeichertem Wert steht „Stand vom“ auf dem gespeicherten `alsfrsDate`; „heute“ ist nur bei einer Neueingabe vorbelegt. `alsfrsDate` wird nur geschrieben, wenn der Wert neu ist oder Monat/Jahr geändert wurde. Sonst würde „Weiter“ ohne Änderung ein volles Datum wie „2026-10-17“ durch den aktuellen Monat ersetzen und einen alten Wert frisch wirken lassen (R10, R17; `setALSFRS` setzt das Datum selbst nur bei nil, ProfileDiagnosisDraft.swift:213–215).
- Schreibt `ProfileDiagnosisDraft.setALSFRS` (+ `alsfrsDate` nach der Datumsregel).
- „Weiter“ ist bei ungültiger Zahl gesperrt. Das behebt nebenbei Profil-Bericht Risiko 7 im Fluss.

#### Station 4 „Therapien“ (`therapies`) – gesperrt ohne Grunderkrankung

Anzahl: Krebs 4 (3 ohne Vorbehandlung), ALS 5 (4 ohne Vorbehandlung).

**`therapies.treated`** – „Behandelt“ (Weiche) · immer · Beantw. Weiche gesetzt oder Therapien vorhanden
- Frage: „Wurde Ihre Erkrankung schon behandelt?“
- Hinweis: „Auch eine Operation oder Bestrahlung zählt.“ · Begleiter: „Viele Studien fragen nach Vorbehandlungen.“
- Karten „Ja“ (`pill`), „Nein, noch nicht“ (`circleEmpty`), „Weiß nicht“ → "yes"/"no"/"unknown".
- „Nein“ bei gespeicherten Therapien → Dialog „Sie haben schon Behandlungen eingetragen. Sie bleiben gespeichert.“ mit den Knöpfen „Verstanden“ und „Ansehen“ (→ `therapies.list`). Es wird nie gelöscht.

**`therapies.list`** – „Behandlungen“ · Bed. Weiche = "yes" oder Therapien vorhanden · Beantw. Therapien vorhanden
- Frage: „Welche Behandlungen hatten oder haben Sie?“ · Begleiter: „Tragen Sie jede Behandlung einzeln ein – das steht meist im Arztbrief.“
- Listen-Screen:
  - Karten je Linie (`effectiveLabel`, `periodText`, ProfileTherapiesDraft.swift:60–146)
  - Knopf „Behandlung hinzufügen“ → `TherapyAddFlow` (Sheet, 5 Schritte, jeder mit „Überspringen“; Wirkstoffsuche mit `.healthDataSearch()`, freie Namen über `ProtectedTextField`):
    1. „Welche Art von Behandlung?“ – Karten mit Feinauswahl, Titel aus `ProfileTherapyCatalog.classes` (:39–70):
       - „Chemotherapie“ → `chemotherapy`
       - „Immuntherapie“ → `pd1_pdl1_inhibitor`, `ctla4_inhibitor`, `bispecific_antibody`, `cell_therapy`, „Art nicht bekannt“ = `immunotherapy`
       - „Zielgerichtete Therapie“ / „gegen ein Merkmal des Tumors“ → `egfr_tki`, `alk_tki`, `tyrosine_kinase_inhibitor`, `anti_her2_antibody`, `her2_tki`, `antibody_drug_conjugate`, `cdk46_inhibitor`, `parp_inhibitor`, `targeted_therapy`
       - „Hormon- oder Antihormontherapie“ → `aromatase_inhibitor`, `antiestrogen`, `endocrine_therapy`
       - „Operation“ → `surgery`
       - „Bestrahlung“ → `radiotherapy`
       - „Stammzelltransplantation“ → `autologous_…`, `allogeneic_…`, `stem_cell_transplant`
       - „Andere oder nicht bekannt“ → `systemic_anticancer_therapy`, `investigational_agent`, `specific_substance`, `gene_therapy`, `other`
    2. „Welche Wirkstoffe?“ – Suche in `ProfileTherapyCatalog.substances`, freie Namen erlaubt
    3. „Wann?“ – Beginn Monat/Jahr; Schalter „Läuft noch“, sonst Ende Monat/Jahr
    4. „In welcher Situation?“ – `ProfileTherapyCatalog.settings` (:216) + „Nicht bekannt“; Linie (Zahl) nur bei „metastasiert“
    5. „Wie ist es verlaufen?“ – `ProfileTherapyCatalog.outcomes` (:228) + „Nicht bekannt“
  - „Behandlung speichern“ → `recordAnswer(questionID: "therapies.list", resumeAt: "therapies.list") { ProfileTherapiesDraft … append }`
  - Tippen auf eine Karte → Sheet mit `ProfileTherapyLineFields` (ProfileTherapiesForm.swift:102; P2 macht die Struktur `internal`) und den Knöpfen „Sichern“ und „Entfernen“ (mit Rückfrage)
- „Weiter“ ist immer aktiv.

**`therapies.alsMeds`** – „ALS-Medikamente“ · Bed. ALS · Beantw. Riluzol oder Edaravon vorhanden
- Frage: „Nehmen Sie Riluzol oder Edaravon?“ · Begleiter: „ALS-Studien fragen oft danach.“
- Karten (`.multiple`): „Riluzol“, „Edaravon“ (`pill`); „Keines davon“ und „Weiß nicht“ sind exklusiv.
- Schreibt `ProfileDiagnosisDraft.alsMedicationsToAdd` (ergänzt nur, :240–246).
- Ein schon vorhandenes Medikament ist ausgewählt und gesperrt, Unterzeile „steht schon unter Behandlungen“. Abwählen entfernt nichts.

**`therapies.comedication`** – „Regelmäßige Medikamente“ · immer · Beantw. eine dieser Klassen läuft
- Frage: „Nehmen Sie eines dieser Medikamente regelmäßig?“ · Begleiter: „Manche Studien schließen diese Medikamente aus.“
- Karten (`.multiple`, `pill`):
  - „Blutverdünner“ / „Gerinnungshemmer, z. B. Apixaban oder Phenprocoumon“ → `anticoagulants`
  - „Kortison“ / „als Tabletten oder Infusion“ → `systemic_corticosteroids`
  - „Immunsuppressiva“ / „z. B. nach einer Organtransplantation“ → `immunosuppressants`
  - „Keines davon“ und „Weiß nicht“ (exklusiv)
- Schreibt: Für jede neu gewählte Klasse ohne laufende Linie dieser Klasse kommt eine laufende Linie dazu (`classes: [klasse]`, `isOngoing: true`, Bezeichnung = Klassentitel).
- Abwählen einer gespeicherten Klasse entfernt nichts. Unterzeile „Entfernen unter „Alle Angaben““.

**`therapies.complete`** – „Vollständigkeit Behandlungen“ · immer, letzte Frage der Station · Beantw. `completeness.therapies == true`
- Frage: „Haben Sie alle Behandlungen und regelmäßigen Medikamente genannt?“
- Begleiter: „Dann wertet die App fehlende Vorbehandlungen als „nicht vorhanden“.“ · Hinweis: „Auch Medikamente, die Sie regelmäßig nehmen, zählen dazu.“
  - Wichtig, weil sonst Ausschlüsse wegen Begleitmedikation als erfüllt gelten (Profil-Bericht Risiko 9).
- Karten „Ja, vollständig“ (`listCheck`) → true; „Noch nicht alle“ (`listOpen`) → false; „Weiß nicht“ → false.
- Vorauswahl (gilt auch für `disease.conditionsComplete`): nur bei gespeichertem `true` („Ja, vollständig“); bei `false` oder nil **keine** Vorauswahl, weil „Noch nicht alle“ und „Weiß nicht“ beide `false` schreiben (Ausnahme von R2, siehe 14.1 R5).

#### Station 5 „Wohnort“ (`home`) – 1 Frage

**`home.place`** – „Wohnort“ · immer · Beantw. `placeName != nil`
- Frage: „Wo wohnen Sie ungefähr?“ · Begleiter: „Nur für die Entfernung zu Studienzentren. Ihr Standort wird nicht abgefragt.“
- Suchfeld für Ort oder Postleitzahl über `model.places` (Logik wie ProfileSectionEditor.swift:262–273, `.searchable` + `.healthDataSearch()`), Treffer als kompakte Karten, dazu die Karte „Keinen Ort angeben“ (ID `unknown`) → nil.
- Ohne Ortsliste der Text `ProfileWording.homeUnavailable`.
- Schreibt `model.recordPlaceAnswer`.

**Zusammenfassung Fragen je Station** (anwendbar, ohne „Mehr angeben“):

| Station | NSCLC metastasiert (P1-ähnlich) | Brust metastasiert | ALS | Mann / Frau |
|---|---|---|---|---|
| Über Sie | 4 | 4 | 2 (P3 männlich) | 2 / 4 |
| Erkrankung | 7 | 6 | 6 | – |
| Befunde | 13–14 (9 ohne Marker) | 16 (9 ohne Marker) | 6 (3 ohne Gentest) | – |
| Therapien | 3–4 | 3–4 | 4–5 | – |
| Wohnort | 1 | 1 | 1 | – |

### 5.5 Regeln für Antworten und Speichern

**Darstellung**
- **R1 Eine Frage pro Screen.** Ausnahmen, weil sich die Daten nicht als Einzelfrage abbilden lassen (Profil-Bericht §5):
  - die Listen-Screens `disease.otherConditions`, `findings.labs`, `therapies.list`, `home.place`
  - die Matrix-Screens `disease.infections`, `disease.alsAids`
  Sie bleiben ein Screen mit einer Überschrift.
- **R2 Gespeicherte Antworten sind vorausgewählt.** Mit einer Vorauswahl ist „Weiter“ sofort aktiv. Ausnahme: die beiden Vollständigkeitsfragen (Vorauswahl nur bei gespeichertem `true`, 5.4).

**Speichern**
- **R3** Jedes „Weiter“ ist genau ein `model.recordAnswer(...)` (4.7): Profil, beantwortete ID und Fortsetzpunkt in **einer** verschlüsselten Schreiboperation über `commit` (AppModel.swift:527–539).
- **R4** „Weiter“ ohne Änderung schreibt nur den Flow-Zustand (`mutate: nil` → `rematch: false`).
- **R5 „Weiß nicht“** schreibt nil bzw. entfernt den Wert nur, wenn die Karte aktiv gewählt wurde. „Weiß nicht“ selbst wird nie im Profil gespeichert; der Fortschritt kommt aus `answeredQuestionIDs`.
- **R6 Mischstände** (gespeicherte Werte, die keine Karte abbildet):
  - keine Vorauswahl
  - Hinweiskasten „Ihre bisherigen Angaben passen auf keine Karte: {Kurzfassung}. Wählen Sie neu oder bearbeiten Sie sie unter „Alle Angaben“.“
  - Link auf den passenden `ProfileSectionEditor`
  - Bloßes Ansehen schreibt nie.

**Schutz vor ungewolltem Löschen**
- **R7 Konsistenz-Vorstufe.** Bevor eine Frage über `ProfileDiagnosisDraft.apply` schreibt (`disease.primary` ohne Wechsel der Erkrankung, `disease.lungType`, `.histology`, `.onset`, `.course`, `.hemaResponse`, alle `findings.*` außer brain, labs, ecog, marker, sowie `therapies.alsMeds`, das über `alsMedicationsToAdd` ebenfalls `apply` nutzt, ProfileDiagnosisDraft.swift:240–246), prüft der Controller `ProfileDiagnosisDraft(profile:).hasUnsavedAdjustments` (ProfileDiagnosisDraft.swift:129). Ist es wahr, zeigt er zuerst `findings.metastatic` mit dem passenden Hinweis. Sonst würde das `apply` einer fremden Frage abgeleitete Antworten still übernehmen oder Orte still löschen.
- **R8 Löschhinweise vor „Weiter“:** Metastasen-Orte, gespeicherter Biomarker-Befund, Abwählen einer weiteren Erkrankung. Außerdem immer, wenn „Weiß nicht“ einen gespeicherten Wert ersetzen würde: Hinweiskasten „Ihre bisherige Angabe „{Wert}“ wird entfernt.“
- **R9 Ungültige Zahlen oder Texte sperren „Weiter“.** Fehlertexte: `ProfileWording.numberInvalid`, `numberOutOfRange`, `pdl1ValueMissing` (ProfileWording.swift:56–57, 109).
- **R10 Nie still vorbelegen.** Daten- und Zahlenräder speichern erst mit „Weiter“.

**Navigation im Fluss**
- **R11 „Zurück“** geht zur vorherigen anwendbaren Frage aus `history` und schreibt nichts.
- **R12 „Später weiter“** und Wischen führen zu `pauseQuestionFlow(resumeAt: aktuelleFrage)`.
  - Die nicht bestätigte Auswahl auf dem aktuellen Screen wird verworfen.
  - Bestätigte Antworten sind schon gespeichert.
  - Das Sheet schließt; „Mein Weg“ zeigt „Weiter bei {Station}“.
- **R13** Nach der letzten anwendbaren Frage einer Station im Fluss-Modus kommt `StationDoneView`, danach die nächste Station.
- **R14 Einzelfrage-Modus** (`singleQuestion: true`, aus Steckbrief oder Studie): Nach „Weiter“ folgen nur die neu anwendbaren Fragen aus `dependents`; danach schließt das Sheet. Kein `StationDoneView`.

**Fehler und Sonderfälle**
- **R15 Speicherfehler:** das bestehende Alert aus `commit` (AppModel.swift:536–538). Die Frage bleibt stehen; keine Erfolgs-Haptik.
- **R16 Beispielprofil:** `openPath` tut nichts. Öffnet sich das Sheet trotzdem, zeigt es nur „Im Beispielprofil nicht verfügbar.“ + `StartOwnProfileButton`.
- **R17 Unveränderte Entwürfe ändern nichts.** Jeder genutzte Entwurf muss `apply` auf ein unverändertes Profil ohne Änderung ausführen. P2 sichert das mit je einem Modultest (12.1).

### 5.6 Fortschritt (`Features/Path/Model/PathProgress.swift`)

**Signatur** (eingefroren):
```swift
struct PathProgress: Equatable {
    struct Station: Identifiable, Equatable {
        let station: PathStation; let applicableIDs: [String]; let answeredIDs: Set<String>
        let isLocked: Bool
        var remaining: Int { applicableIDs.count - applicableIDs.filter(answeredIDs.contains).count }
        var isDone: Bool
        var id: PathStation { station }
    }
    let stations: [Station]          // immer 5, in Wegreihenfolge
    var completedCount: Int          // erledigte Stationen 0…5
    var nextStation: PathStation?    // erste nicht erledigte, nicht gesperrte Station
    var resumeQuestionID: String?    // Ziel von .resume (Regel unten); nil = nichts offen
    var hasAnyAnswer: Bool
    init(profile: Profile, flow: QuestionFlowState, placeName: String?, isExample: Bool)
}
```

**Regeln**
- Eine Frage ist beantwortet, wenn ihre ID in `flow.answeredQuestionIDs` steht **oder** `hasStoredValue` zutrifft.
- **Ausnahme `disease.primary`:** Ohne Grunderkrankung (`!AppModel.hasPrimaryDisease(profile)`, 4.7) zählt die Frage als **unbeantwortet**, auch wenn ihre ID nach „Weiß nicht“ in `answeredQuestionIDs` steht. Sonst stünde nach allen übrigen Fragen der Station „Noch 0 Fragen“ bei einer nicht erledigten Station, und `.resume` liefe ins Leere.
- Eine Station ist gesperrt, wenn sie Befunde oder Therapien ist und es keine Grunderkrankung gibt.
- Eine Station ist erledigt, wenn sie nicht gesperrt ist und `remaining == 0` gilt (bei Erkrankung folgt daraus durch die Ausnahme, dass eine Grunderkrankung vorhanden ist).
- „Noch n Fragen“ ist `remaining` der aktuellen Station. Die Zahl ändert sich mit den Antworten (z. B. Metastasen Ja → +1 Frage Orte).
- **Fortsetzen (`.resume`, `resumeQuestionID`):** zuerst `flow.resumeQuestionID`, falls anwendbar und unbeantwortet. Sonst die erste unbeantwortete anwendbare Frage der Stationen in Wegreihenfolge, gesperrte Stationen übersprungen. Gibt es keine und ist `completedCount == 5`, erscheint `StationDoneView` mit „Alle Stationen erledigt“. Den Fall „keine offene Frage, aber nicht alles erledigt“ gibt es durch die Ausnahme oben nicht mehr.
- **Im Beispielmodus** sind alle Stationen `.example`, `completedCount` wird nicht angezeigt.

**Platzhalter in P0:** dieselbe Signatur mit grober Ableitung aus `ProfileOverviewSummary` (Model/ProfileOverviewSummary.swift). P2 ersetzt nur den Rumpf.

### 5.7 Detail-Editoren bleiben (Wiederverwendung)

**Rolle:** `ProfileOverviewView` (Views/ProfileOverviewView.swift) wird zu „Alle Angaben“.
- Erreichbar über „Mein Weg“ → „Alle Angaben ansehen“ und über die Steckbriefe.
- Sie enthält alle 11 `ProfileSection`s in neuer Optik (`ListRowLabel`, `Palette`). Die fünf Abschnitte, die einer Station entsprechen (Über Sie, Wohnort, Erkrankung, Befunde, Therapien), tragen das Stationssymbol aus „Mein Weg“ (`ProfileSection.stationGlyph`, `RowSymbol.station`; Korrekturrunde), die übrigen ihr SF-Symbol.
- Im Beispielmodus: FIKTIV-Leiste (4.5), und der heutige `ProfileExampleNotice` oben in der Liste (ProfileOverviewView.swift:38–42) **bleibt**.
- Die IDs `profile.section.<raw>` bleiben. Der frühere Sprung über `profileFocus` ist entfernt (Korrekturrunde): fehlende Angaben öffnet `PathNavigator` als Einzelfrage oder Editor.
- Die Editoren behalten ihre Logik (`ProfileFormScreen`, ProfileSectionEditor.swift:87–193).

**Änderungen in P2:**
1. **`ProfileCompletenessDraft`** (Model/ProfileDrafts.swift:177–192) wird getrennt: `var conditionsConfirmed: Bool`, `var therapiesConfirmed: Bool`.
   - `apply` schreibt nur Geändertes: `Completeness(conditions:therapies:)`; ist `completeness` nil, ist der andere Wert false.
   - Der Editor „Vollständigkeit“ zeigt zwei Schalter: „Meine Erkrankungen sind vollständig“ und „Meine Behandlungen und regelmäßigen Medikamente sind vollständig“, jeweils mit dem Fußtext aus `ProfileWording.completenessFooter`, angepasst.
   - `isConfirmedComplete` (ProfileOverviewSummary.swift:86) zeigt „teilweise“, wenn nur eines bestätigt ist.
2. **`ProfileTherapyLineFields`** (Views/ProfileTherapiesForm.swift:102): `private` → `internal`, damit `therapies.list` sie nutzen kann.
3. **Zahlenfelder:** `ProfileNumberField` (Views/ProfileComponents.swift:395–405) meldet Gültigkeit über `@Binding var isValid: Bool`. `canSave` von Diagnose und Biomarkern berücksichtigt das. Das behebt Profil-Bericht Risiko 7, das heute schon besteht: Ungültige Zahlen löschen gespeicherte Werte.
4. **`StartOwnProfileButton`** ist in P0 aus ProfileComponents.swift:106–125 ausgezogen. P2 nutzt die DesignSystem-Version. `ProfileWording.startOwnProfileTitle/Message` bleiben bis PI ungenutzt stehen.
5. **`ProfileDiagnosisDraft.resetForDiseaseChange()`** neu (5.4 `disease.primary`).
6. **`ProfileSection.forMissingLabel`** (`Features/Profile/ProfileSection.swift:101–155`) bleibt und dient als Rückfall von `PathQuestionMap`.

### 5.8 Fehlende Angaben der Engine → Frage (`Features/Path/Model/PathQuestionMap.swift`)

**Signatur:** `enum PathQuestionMap { static func questionID(forMissingLabel label: String, profile: Profile) -> String? }`
- Grundlage ist `ProfileSection.forMissingLabel(label, profile:)`; danach wird innerhalb des Abschnitts verfeinert.
- Liefert nil, wenn die Frage für das Profil nicht anwendbar ist. `PathQuestionSheet` öffnet dann `ProfileSectionEditor(model:section:)` für den Abschnitt (Rückfall).

| Abschnitt / Engine-Text | Frage-ID |
|---|---|
| **zuerst:** Präfix „Details zu “ (Status oder Zeitraum eines Profileintrags unklar, engine.py:327, Evaluator.swift:227) | nil → Detail-Editor des Abschnitts aus `forMissingLabel` (`.diagnosis`, `.exclusions` oder `.otherConditions`, ProfileSection.swift:111–113, 158–170). Keine Frage kann Status und Datum eines Eintrags bearbeiten |
| `.basics`: „Geburtsdatum“ / „Geschlecht“ | `about.birth` / `about.sex` |
| `.exclusions`: „schwanger“, „stillend“, pregnan/breastfeed/lactat/schwanger/stillzeit | `about.pregnancy` |
| `.exclusions`: brain/cns/hirnmetasta/leptomening | `findings.brain` (nur solide) |
| `.exclusions`: hiv/hepatitis/hbv/hcv | `disease.infections` |
| `.reproductive`: „gebärfähig“, „postmenopausal“ | `about.childbearing` |
| `.diagnosis`: „Grunderkrankung“, Stichwörter der Grunderkrankung | `disease.primary` |
| `.diagnosis`: „Gewebeart (Histologie)“ | `disease.histology` |
| `.diagnosis`: „Stadium (…)“ | `findings.stage` |
| `.diagnosis`: Statustext (Rückweg über `Terminology.diseaseStatusDE`): metastatic | `findings.metastatic` |
| … locally_advanced / unresectable / measurable_disease / progressive | `findings.locallyAdvanced` / `.unresectable` / `.measurable` / `.progressive` |
| … newly_diagnosed / recurrent_or_relapsed | `disease.course` |
| … refractory / in_remission | `disease.hemaResponse` |
| … advanced / evaluable_disease / symptomatic | nil (das UI verwaltet diese Schlüssel heute nicht; bleibt Detail-Editor, Follow-up 14.3) |
| `.diagnosis`: Metastasen-Stichwörter | `findings.sites`, wenn metastatic = true, sonst `findings.metastatic` |
| `.diagnosis`: ALS-Hilfsmittel-Stichwörter | `disease.alsAids` |
| `.diagnosis`: „ALSFRS“, TRICALS/ENCALS | `findings.alsfrs` |
| `.biomarkers`: „Biomarker X“, „Variante X“, „Messwert X“ | `findings.marker.X`, wenn X für die Erkrankung geführt ist, sonst nil |
| `.biomarkers`: „Hormonrezeptorstatus (ER/PR)“ | `findings.marker.ER` |
| `.labs` | `findings.labs` |
| `.performance` (ECOG/Karnofsky) | `findings.ecog` |
| `.therapies`: „Vortherapien“, „Therapiebeginn“ | `therapies.treated` (mit Folgefragen) |
| `.otherConditions` (ohne „Details zu“) | `disease.otherConditions` |

Tests: Goldtabelle aller `missing`-Texte, die die Engine für P1–P3 über die 25 Snapshot-Studien liefert, plus mindestens ein „Details zu …“-Fall → nil (12.1).

### 5.9 Kein Feld wird unerreichbar

| Profilfeld (`Profile`, Core) | Frage | Detail-Editor |
|---|---|---|
| `birthDate` (auch Teildatum) | `about.birth` | Basisdaten |
| `sex` (auch fremde Werte) | `about.sex` | Basisdaten |
| `reproductive.pregnant`, `.breastfeeding` | `about.pregnancy` | Pflichtfragen |
| `reproductive.childbearingPotential`, `.postmenopausal` | `about.childbearing` | Schwangerschaft und Wechseljahre |
| Grunderkrankung (Code, Bezeichnung) | `disease.primary` | Erkrankung |
| `histology` | `disease.lungType`, `disease.histology` | Erkrankung |
| `stages` | `findings.stage` | Erkrankung |
| `onsetDate` | `disease.onset` (ALS, andere) | Erkrankung (alle) |
| `disease_status` (9 verwaltete Schlüssel) | `disease.course`, `disease.hemaResponse`, `findings.metastatic`/`.locallyAdvanced`/`.unresectable`/`.measurable`/`.progressive` | Erkrankung |
| `disease_status` advanced/evaluable_disease/symptomatic | – | heute schon nicht editierbar, bleibt unverändert erhalten (Follow-up) |
| Metastasen-Orte (C77–C79 außer C79.3) | `findings.sites` | Erkrankung |
| Hirnmetastasen C79.3 | `findings.brain` | Pflichtfragen, Erkrankung |
| HIV, Hepatitis B/C | `disease.infections` | Pflichtfragen |
| PEG, Tracheostoma, Beatmung | `disease.alsAids` | Erkrankung (ALS) |
| weitere Erkrankungen (Status, Beginn, Ende) | `disease.otherConditions` (hinzufügen/entfernen) | Weitere Erkrankungen (alles) |
| geführte Biomarker inkl. %, IHC/ISH, Variante | `findings.marker.*` | Biomarker |
| freie Biomarker | – | Biomarker |
| Laborwerte (Wert, Einheit, Datum, Normgrenzen) | `findings.labs` | Laborwerte |
| ECOG (Wert, Datum) | `findings.ecog` (Datum heute) | Leistungsstatus |
| ALSFRS-R (Wert, Datum) | `findings.alsfrs` | Erkrankung (ALS) |
| andere Skalen (Karnofsky usw.) | – | heutiger Stand, unverändert erhalten |
| Therapien (Klassen, Wirkstoffe, ATC, Zeitraum, laufend, Situation, Linie, Verlauf, Bezeichnung) | `therapies.list` | Therapien |
| Riluzol/Edaravon | `therapies.alsMeds` (ergänzen) | Therapien (entfernen) |
| Begleitmedikation-Klassen | `therapies.comedication` (ergänzen) | Therapien |
| `completeness.conditions` / `.therapies` | `disease.conditionsComplete` / `therapies.complete` | Vollständigkeit (zwei Schalter) |
| `home` + `placeName` | `home.place` | Wohnort |

---

## 6 Entdecken, Studie, Unterseiten, Merkliste, Bereit (P3, P4)

**Zuständigkeit**

| Paket | Dateien |
|---|---|
| P3 | `Features/Discover/**`, `Features/Saved/**`, `Features/Ready/**` (alle neu); `Features/Results/ResultsView.swift` wird **gelöscht** (`TrialResultRow` entfällt) |
| P4 | `Features/Trial/**` (neu) und in `Features/Results/`: `TrialDetailView`, `CriterionViews`, `SelfAssessmentView`, `SitesView`, `ContactView`, `TrialMailComposeView`, `ResultsComponents`, `ResultsPresentation`, `ResultsWording` |

**Regeln über Paketgrenzen**
- P3 liest P4-Symbole nur: `CriterionPresentation`, `TrialMatchSummary`, `CriteriaCheckCoverage`, `ResultsFormat`, `RuleCodes`, `ResultsWording.*`.
- P4 darf ihre Werte und Texte ändern, aber keine Symbole entfernen oder umbenennen, die P3 nutzt (Liste in 13.4).
- Neue Texte von P3 stehen in `Features/Discover/DiscoverWording.swift`, `Features/Saved/SavedWording.swift` und `Features/Ready/ReadyWording.swift`.

**Gemeinsame Typen von P0** in den Komponenten-Dateien, danach eingefroren:
```swift
// DesignSystem/Components/TrialCard.swift
struct TrialCardModel: Identifiable, Equatable {
    enum Footer: Equatable { case openCount(Int, partial: Bool), noneOpen, notCheckable, reason(String), evaluating }
    let nctId: String
    let topic: TrialTopic
    let title: String            // TrialDisplay.title
    let titleIsEnglish: Bool     // true → Text(registryEnglish:)
    let identifier: String       // „COPERNICUS“ bzw. „NCT06667076“ (TrialDisplay.identifier)
    let identifierLine: String   // „COPERNICUS · NCT06667076“ bzw. „NCT06667076“
    let isAIText: Bool
    let section: ResultSection?  // nil = noch nicht ausgewertet (Merkliste nach Katalog-Update, 6.7)
    let footer: Footer
    let place: String?           // PlaceLine.text(trial:match:) (2.4)
    var id: String { nctId }
    /// VoiceOver-Label als Text (Sprachattribut des englischen Rückfalltitels bleibt erhalten):
    /// „{Titel}. {Kennung}. {Abschnitt}. {Fuß}. {Ort}.“ + „Kurztext von KI erstellt.“ bei isAIText
    var accessibilityText: Text
}
// DesignSystem/Components/CriteriaTiles.swift
struct CriteriaCounts: Equatable { var open: Int; var met: Int; var notMet: Int }
enum CriterionTileKind: String, CaseIterable, Hashable { case open, met, notMet }
```
Die Fabrik `TrialCardModel(trial: TrialEntry?, match: TrialMatch?)` (Ort über `PlaceLine.text(trial:match:)`, daher kein eigener Zentren-Parameter) schreibt P3 in `Features/Discover/TrialCardModel+Make.swift`. Grund: Sie braucht `TrialMatchSummary` und den Kurzgrund (6.3). Bei `match == nil` (der Eintrag ist im Katalog, aber noch nicht ausgewertet: `applyPhase` läuft vor `recompute`, AppModel.swift:309–310, ebenso nach einem Katalog-Update) liefert sie `section: nil`, `footer: .evaluating`, `place: nil`.

### 6.0 Pflicht-Banner auf jeder Ergebnis- und Detailseite (P3, P4)

**Regel:** Jeder Screen, der Studien, Einordnungen oder Kriterien zeigt, trägt das **volle** `MandatoryNoticeBanner(dataAsOf:)` ohne Tippen sichtbar (Spec §1 Z. 20, Zweckbestimmung §5 Z. 30, BfArM-Entwurf §2 Nr. 6): Entdecken, TrialDetailView, TrialMoreView, CriteriaListView, CriterionDetailView, AnswerableView, CenterClarifiesView, SitesView, ContactSitePickerView, ContactView, OriginalTextSheet, Merkliste, DoctorQuestionsView. Es gibt keine Kompaktvariante (2.4). Prüfung: UI-Tests je Seite (12.2).

### 6.1 Pflichthinweis-Sheet (`MandatoryNoticeSheet`, P0)

**Rahmen:** `NavigationStack`, Titel „Wichtige Hinweise“, Knopf „Fertig“ (ID `notice.done`), Haltepunkte `.medium`/`.large`, ID `notice.sheet`.

**Inhalt** (je Absatz Icon 28 + `Typo.body`, keine Abkürzungen):
1. `building.2.fill`: `Wording.eligibilityOnlyByCenter` + „. Die App zeigt eine Vorauswahl, keine Empfehlung.“
2. `sparkles`: `Wording.aiProcessed` + „. Deutsche Kurztitel und Einzeiler hat ebenfalls eine KI erstellt.“
3. `exclamationmark.bubble`: `Wording.errorHint`
4. `calendar`: `Wording.dataAsOf(dataAsOf)` + „ · Studien aus ClinicalTrials.gov“
5. `cross.case`: „Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112.“

**Links:**
- „Wie die App vorgeht“ → `MethodologyView(model:)` (MethodologyView.swift:10–11; gepusht im Sheet-Stack; die Signatur bleibt, 13.4). Das Modell holt das Sheet über `@Environment(AppModel.self)`.
- „Fehler melden“ → `ProblemReport.mailtoURL(…)` wie in InfoView.swift:106–118 (enthält keine Profildaten; 13.4). So ist die Meldung dort erreichbar, wo man einen Fehler sieht.

Damit steht der volle Pflichttext aus Spec §1 einen Tipp entfernt. Der Kern (Eignung, KI, Stand) steht ohne Tippen im Banner (A2, 6.0).

### 6.2 Entdecken (`Features/Discover/DiscoverView.swift`, P3)

**Signatur** (eingefroren): `DiscoverView(model: AppModel)`
- P0 legt sie als Platzhalter an. Inhalt: die bisherige `ResultsView`-Liste plus die verschobenen `ResultsTopBanners` (RootView.swift:97–128; `ExampleProfileStrip` geht nach DesignSystem, 2.4).
- P3 ersetzt den Inhalt komplett.

**Aufbau** (ScrollView + `LazyVStack`, Seitenrand 16, Abstand 12, ID `results.list` – die ID bleibt für den heutigen UI-Test):
1. Titel „Studien entdecken“ (`.large`; inline über der FIKTIV-Leiste und im Leerzustand ohne Erkrankung, Korrekturrunde: sonst klappt der große Titel beim Audit ein und verschiebt den Inhalt, 37).
2. FIKTIV: `.exampleProfileMarker(model.showsFictionalMarker)` an der View (4.5) – gepinnte Leiste, keine zusätzliche Inline-Badge (genau ein `banner.exampleProfile`).
3. `MandatoryNoticeBanner(dataAsOf: model.dataAsOf)` (ID `notice.mandatory`).
4. `CatalogBanners` (bisher `ResultsTopBanners`), nur wenn vorhanden, unter dem Pflicht-Banner (A9).
5. **Reihenfolge-Zeile** (`Typo.footnote` inkSecondary + `info.circle` als 44-pt-Knopf, ID `discover.orderInfo`). Text und Verhalten nach `DiscoverOrdering.current` (Datei `Features/Discover/DiscoverOrdering.swift`):

| Modus | Zeile | Sortierung je Abschnitt | Info-Sheet |
|---|---|---|---|
| `.distance` (E1 Variante A, **Standard**) | „Nach Entfernung sortiert“ | km des nächsten rekrutierenden Zentrums aufsteigend, ohne km zuletzt; ohne Wohnort nach Kurztitel (`localizedStandardCompare`) | „Innerhalb jedes Abschnitts nach Entfernung zum nächsten rekrutierenden Zentrum (Luftlinie). Ohne Wohnort alphabetisch. Die Reihenfolge ist keine Empfehlung.“ |
| `.engineRank` (E1 Variante B, nur nach ausdrücklicher Entscheidung) | „Reihenfolge“ | wie `model.sections` (Engine-`rank`, unverändert) | „Innerhalb jedes Abschnitts stehen zuerst Studien, deren automatisch ausgewertete Kriterien alle erfüllt sind, dann solche, deren Grunderkrankung laut Ihren Angaben übereinstimmt, dann nach Anteil erfüllter Kriterien und zuletzt nach Entfernung. Die Reihenfolge ist keine Empfehlung und sagt nichts darüber, ob eine Teilnahme möglich ist.“ |

   Die Zeile gehört zum ersten Abschnittskopf und steht ohne Stapelabstand direkt darüber (der Kopf gibt dort seinen oberen Rand ab; Abstand Text → Kopf höchstens 24 pt, UI-Test).
   Den Modus wechselt eine Konstante (`DiscoverOrdering.current = .distance`); beide Zweige sind getestet (12.1). Die Engine bleibt unverändert. Grund für den Standard: Der Engine-Rang sortiert nach Anteil erfüllter Kriterien und wirkt wie eine verdeckte Treffer-Rangfolge (Leitplanken Z. 21–22).
6. **Wohnort fehlt** (eigenes Profil, `profile.home == nil`): `ListRowLabel(title: „Wohnort angeben, um Entfernungen zu sehen“, symbol: .station(.home))` (ID `discover.addPlace`; Korrekturrunde: Haus-Pin der Station Wohnort statt SF `mappin`, derselbe Tropfen wie `PlacePin`) → `model.openPath(.question("home.place"), singleQuestion: true)`.
7. **Drei Abschnitte**, je `SectionHeader(section:count:onInfo:)` (ID `results.section.possible|unlikely|otherArea`):

| Abschnitt | Karten | leer | Info-Text (Sheet `.medium`) |
|---|---|---|---|
| possible | `TrialCard`, Fuß nach 6.3 | „Laut Ihren Angaben derzeit keine Studie möglicherweise passend.“ + bei unlikely > 0: „Die Gründe stehen bei den Studien unten.“ + Textlink „Angaben ansehen“ → `selectedTab = .path` | „Laut Ihren Angaben ist kein automatisch ausgewertetes Kriterium sicher nicht erfüllt. Offenes klärt das Studienzentrum.“ |
| unlikely | **alle** Karten sichtbar, Variante Grund (A4) | „Keine Studien in diesem Abschnitt.“ | „Laut Ihren Angaben ist mindestens ein Kriterium nicht erfüllt oder die Grunderkrankung passt wahrscheinlich nicht. Die Aufbereitung kann irren – deshalb bleiben diese Studien sichtbar.“ (deckt `diagnosisMismatch` ohne nicht erfülltes Kriterium ab, ResultsPresentation.swift:274–279; wie heute Wording.swift:57) |
| otherArea | nur wenn > 0; Kopf `style: .disclosure`, eingeklappt; Variante Grund | – | „Gehört laut Register zu einem anderen Krankheitsbereich als Ihre Diagnosen.“ |

   - Jede Karte: `NavigationLink(value: TrialRoute(nctId:)) { TrialCard(model:, save:) }.buttonStyle(.plain)`.
   - IDs: `results.row` am Link (bleibt) und zusätzlich `trialCard.<NCT>`. Der Merken-Knopf trägt `trialCard.save.<NCT>`.
   - `save` ruft `model.toggleSaved(nctId)` mit der Haptik „Merken an/aus“ aus 2.5. Im Beispielmodus gilt E3: Vorschlag erlaubt.
8. Beispiel: `StartOwnProfileButton(model:, style: .ctaCard)` am Ende.
9. **Querformat** (`verticalSizeClass == .compact`): Die Navigationsleiste mit dem Titel entfällt (`.toolbar(.hidden, for: .navigationBar)`; der Tab „Entdecken“ ist in der Tab-Leiste markiert, der Titel bleibt für den Zurück-Knopf gesetzt). So steht unter FIKTIV-Leiste, vollem Pflicht-Banner und erstem Abschnittskopf die erste Karte vollständig über der schwebenden Tab-Leiste (UI-Test `testDiscoverLandscapeShowsFirstCardAboveTabBar`).

**Leerzustände** (`EmptyStateView`, ID `discover.empty`):
- **Keine Grunderkrankung** (`!model.hasPrimaryDisease`, 4.7 – dasselbe Prädikat wie Start-Tab und Fortschritt; ersetzt die Bedingung „irgendeine nicht widerlegte Diagnose“ aus ResultsView.swift:45–47):
  - `EmptyScene`, Titel „Ihr Weg beginnt hier“, Text „Geben Sie zuerst Ihre Erkrankung an.“
  - Knopf „Weg starten“ → `selectedTab = .path; openPath(.question("disease.primary"))`
- **Wird ausgewertet:** `CompassCompanion(size: .large)` + `ProgressView` + „Studien werden ausgewertet …“
- **Keine Studien im Datenbestand:** Texte `noTrialsTitle`/`noTrialsText` (ResultsWording.swift:30–31)

### 6.3 Karten-Fuß und Kurzgrund (`Features/Discover/CardReason.swift`, P3)

**Fuß (Abschnitt possible)**
- `openCount(n)`: „{n} Kriterien offen“ bzw. „1 Kriterium offen“
- `partial`: Zusatz „, teils nicht prüfbar“
- `noneOpen` (0 offen, Abdeckung full): „Keine Kriterien offen“
- `notCheckable` (Abdeckung none): „Nicht automatisch prüfbar“
- Nie „0 von 0“, nie Prozent, nie „Punkte“ (A1).

**Kurzgrund (Abschnitte unlikely und otherArea)** – höchstens 3 Zeilen. `summaryDe` steht wörtlich (A8). Schnittstelle: `enum CardReason { enum Perspective { case you, me }; static func text(match: TrialMatch, criteria: [CriterionPresentation], perspective: Perspective = .you) -> String? }`. `.you` gilt für alle Screens, `.me` nur für den Teilen-Text (6.7), der in Ich-Form geschrieben ist.

| Lage (aus `match.status`, `CriterionPresentation`) | Text `.you` | Text `.me` |
|---|---|---|
| diagnosisMismatch mit Diagnose-Kriterium | „Sucht „{summary}“ – passt laut Ihren Angaben wahrscheinlich nicht zu Ihrer Grunderkrankung.“ (wie heute ResultsPresentation.swift:238) | „Sucht „{summary}“ – passt laut meinen Angaben wahrscheinlich nicht zu meiner Grunderkrankung.“ |
| diagnosisMismatch ohne Kriterium | „Die Grunderkrankung passt laut Ihren Angaben wahrscheinlich nicht.“ | „Die Grunderkrankung passt laut meinen Angaben wahrscheinlich nicht.“ |
| notEligible, erstes nicht erfülltes Kriterium ist Einschluss | „Einschlusskriterium laut Ihren Angaben nicht erfüllt: {summary}“ | „Einschlusskriterium laut meinen Angaben nicht erfüllt: {summary}“ |
| notEligible, Ausschluss | „Ausschlusskriterium trifft laut Ihren Angaben zu: {summary}“ (kein „Ausschluss“ allein – das liest sich als Urteil über die Person; heute ResultsPresentation.swift:168) | „Ausschlusskriterium trifft laut meinen Angaben zu: {summary}“ |
| mehrere nicht erfüllte | Zusatz „ (+{n} weitere)“ | ebenso |
| areaMismatch | „Gehört laut Register zu einem anderen Krankheitsbereich.“ | ebenso |

Test (12.1, `CardReasonTests`): jede Zeile in beiden Perspektiven; kein Text enthält „Ausschluss laut“ oder ein „Ihren“ in `.me`.

**Ort:** immer `PlaceLine.text(trial:match:)` (P0, 2.4, eingefroren). P3 und P4 rufen dieselbe Funktion auf; keine eigene Ortslogik in `CardReason`.

### 6.4 Studie (`Features/Results/TrialDetailView.swift`, P4)

**Rahmen**
- Signatur bleibt: `TrialDetailView(model: AppModel, nctId: String)`. Das Ziel `TrialRoute` gilt in allen Stacks.
- Navigationstitel „Studie“ (inline), ID `trialDetail.view` bleibt, `.exampleProfileMarker(model.showsFictionalMarker)` (4.5).
- `trialGone` bleibt (TrialDetailView.swift:12–20, Text gekürzt: „Nicht mehr im aktuellen Datenstand, z. B. weil sie beendet wurde.“); gemeinsamer Baustein `TrialGoneView` für alle Unterseiten (6.6).

**Aufbau ohne Tippen** (ScrollView, Seitenrand 16, Abstand 10; Korrekturrunde K17: vorher 14, Szene 56 statt 64 hoch, Status und Ort in einer Zeile in `Typo.metaCompact`, damit Kacheln und „Können Sie beantworten“ auf dem ersten Bildschirm stehen):
1. `TrialHeaderScene(topic:)` – höchstens 56 hoch, ab AX höchstens 72, im Querformat höchstens 25 % der Höhe.
2. **Kurztitel** `Typo.display` (`.isHeader`): `TrialDisplay.title(trial)`; beim englischen Rückfall mit `Text(registryEnglish:)`.
3. **Einzeiler** `Typo.body`, nur wenn vorhanden.
4. **Kennungszeile** `Typo.footnote` inkSecondary: „COPERNICUS · NCT06667076 · Kurztext von KI erstellt“. Der letzte Teil erscheint nur bei `isAIText`; Wortlaut nach E2.
   - Daneben Textlink „Originaltext“ (ID `trial.originalText`) → Sheet `OriginalTextSheet` (6.6).
5. **Zeile Status und Ort:** `StatusChip(section:compact: true)` + `PlaceLine(text: PlaceLine.text(trial:match:), compact: true, action:)` (eine Zeile, sonst untereinander) (ID `trial.sites`; Knopf mit minHeight 44 und `contentShape`, 2.4) → push `SitesView(model:nctId:)`.
6. `MandatoryNoticeBanner(dataAsOf:)`.
7. **Grundbox** (Fläche `tile`, Radius 16, kein Rahmen – dieselbe neutrale Fläche wie die Kacheln; **nicht** sand, weil Gelb nur bei negativem Status eine Ampel-Kodierung wäre; sand bleibt dem Pflicht-Banner und Hinweiskästen vorbehalten) nur bei unlikely/otherArea:
   - die ersten 2 Zeilen aus `DecisiveReasons.lines` (Texte nach 6.9)
   - bei mehr: Textlink „Warum diese Einordnung“ (ID `trial.allReasons`) → `TrialMoreView`, Abschnitt „Warum diese Einordnung“ mit **allen** Zeilen aus `DecisiveReasons.lines`. Keine Zahl im Link: `lines` enthält auch Zeilen ohne nicht erfülltes Kriterium („Die Grunderkrankung passt …“, „Die Studie sucht: …“ bei `coreRefuted`, ResultsPresentation.swift:276–283), die `CriteriaListView(filter: .notMet)` nicht zeigt.
8. **Abdeckung:**
   - partial: Zeile „Teilweise nicht automatisch prüfbar – maßgeblich ist der Originaltext.“
   - none: „Nicht automatisch prüfbar – maßgeblich ist der Originaltext.“ und **keine** Kacheln.
9. `CriteriaTiles(counts:onSelect:)` mit `open = count(.unknown)`, `met = count(.true)`, `notMet = count(.false)` → `CriteriaListView(filter:)`. IDs `trial.tile.open|met|notMet`. Bei COPERNICUS/P1: 6/5/0.
10. `ListRowLabel(title: „Können Sie beantworten“, count: a, countLabel: „{a} Kriterien“ bzw. „1 Kriterium“, symbol: .question)` (ID `trial.answerable`) → `AnswerableView`. Nur bei a > 0.
11. `ListRowLabel(title: „Klärt das Studienzentrum“, count: c, countLabel: „{c} Kriterien“ bzw. „1 Kriterium“, symbol: .clipboard)` (ID `trial.centerClarifies`) → `CenterClarifiesView`. Nur bei c > 0.
12. **Kohorte** (nur wenn sich die ID auflösen lässt): `match.cohort` ist eine ID (`String?`, StudienfinderCore/Results.swift:159). Auflösen wie heute (TrialDetailView.swift:117–121): `trial.rules.cohorts.first { $0.id == id }`. Zeile „Ausgewertet: Teilgruppe “ + `ResultsFormat.nonEmpty(cohort.descriptionDe)` (deutsch), sonst `Text(registryEnglish: cohort.label)` (`descriptionDe` ist ein nicht-optionaler String mit Standard "", TrialModels.swift:386–388) + `info.circle` → Sheet mit `cohortExplanation` („Die Studie hat Teilgruppen. Ausgewertet wird die mit den wenigsten nach Ihren Angaben nicht erfüllten Kriterien.“).
13. `ListRowLabel(title: „Mehr erfahren“, symbol: .more)` (ID `trial.more`) → `TrialMoreView`.

**Untere Leiste** (`ActionBarScrollView`, 2.4; A11):
- **eigenes Profil:** zwei Knöpfe nebeneinander, ab AX untereinander:
  - primär `Button(isSaved ? „Gemerkt“ : „Fürs Arztgespräch merken“).buttonStyle(.primaryBar)` (ID `trial.save`) → `model.toggleSaved(nctId)` mit der Haptik aus 2.5. Im Zustand „Gemerkt“ Symbol `bookmark.fill` vor dem Text, Trait `.isSelected`, VoiceOver-Hinweis „Erneut tippen entfernt die Studie von der Merkliste“.
  - sekundär `Button(„Kontakt aufnehmen“).buttonStyle(.secondary).actionBarSecondary()` (ID `trial.contact`; ab AX5 im Hochformat unter dem Inhalt statt in der Leiste, Korrekturrunde K15) → push `ContactSitePickerView`. Auch bei unlikely erreichbar, ohne Hervorhebung.
- **Beispiel:** nur `StartOwnProfileButton(style: .primaryBar)`. Kein Kontakt-Einstieg, auch nicht unter Zentren. Merken dann über die Werkzeugleiste: `RoundIconButton("bookmark", „Fürs Arztgespräch merken“ / „Von der Merkliste entfernen“, isSelected:)` (ID `trial.save`, gleiche ID wie der Knopf im eigenen Profil, damit der UI-Test in beiden Modi gleich tippt; E3).

### 6.5 Aufteilung der offenen Kriterien (`Features/Trial/Model/TrialCriteriaSplit.swift`, P4)

```swift
struct TrialCriteriaSplit {
    let missingLabels: [String]                    // eindeutige missing-Texte offener Kriterien, Reihenfolge des Auftretens
    let profileCriteria: [CriterionPresentation]   // offen, `if case .missingInfo = openReason` (missingInfo trägt [String],
                                                   // ResultsPresentation.swift:38–65; `== .missingInfo` kompiliert nicht)
    let noteCriteria: [CriterionPresentation]      // offen, patientQuestion != nil – unabhängig von openReason
    let centerCriteria: [CriterionPresentation]    // offen und weder in profileCriteria noch in noteCriteria
    var answerableCount: Int                       // |profileCriteria ∪ noteCriteria|, je Kriterium-ID einmal gezählt
    var centerCount: Int { centerCriteria.count }
    init(criteria: [CriterionPresentation])
}
```
- `profileCriteria` und `noteCriteria` dürfen sich überschneiden: Ein Kriterium mit fehlender Angabe **und** Frage steht in beiden Teilen der Seite „Können Sie beantworten“ (heute erscheint jedes offene Kriterium mit Frage in der Selbstauskunft, SelfAssessmentView.swift:14–17, auch bei `.missingInfo`; im Snapshot haben 184 von 418 Kriterien eine `patient_question_de`). So bleibt die Notiz möglich, auch im Beispielmodus, wo die Profilzeilen deaktiviert sind.
- Jedes offene Kriterium zählt genau einmal: entweder in `answerableCount` oder in `centerCount`. `answerableCount + centerCount == count(.unknown)` (Testinvariante).
- Die Einheit beider Zahlen ist „Kriterien“; so steht sie auch im Label (6.4 Nr. 10/11, VoiceOver „2 Kriterien“). `missingLabels` ist kürzer, wenn mehrere Kriterien dieselbe Angabe brauchen; die Seite sagt das (6.6).
- Die Zahlen beruhen nur auf der Engine-Auswertung. Notizen ändern sie nie.
- Erwartung (Test 12.1): COPERNICUS 2/4, HARMONi-7 9/3, ELEMENT 18/7 bei P1 (unverändert: Die Vereinigung umfasst dieselben Kriterien wie die frühere disjunkte Aufteilung). Zusätzlicher Fall in `TrialCriteriaSplitTests`: ein Kriterium mit `.missingInfo` **und** `patientQuestion` steht in beiden Listen und zählt einmal.

### 6.6 Unterseiten der Studie (P4, `Features/Trial/`)

**Gemeinsam für alle Unterseiten (P4):**
- Jede Unterseite zeigt oben das volle `MandatoryNoticeBanner(dataAsOf: model.dataAsOf)` (ID `notice.mandatory`, Regel 6.0) und setzt `.exampleProfileMarker(model.showsFictionalMarker)` (4.5).
- **`TrialGoneView`** (`Features/Trial/TrialGoneView.swift`, P4): gemeinsamer Zustand für jede Unterseite, wenn `model.trial(nctId)` oder der Match fehlt (Text wie 6.4 `trialGone`, ID `trial.gone`). TrialDetailView, AnswerableView, CenterClarifiesView, CriteriaListView, CriterionDetailView, TrialMoreView, SitesView, ContactSitePickerView, ContactView und OriginalTextSheet nutzen ihn.

**`AnswerableView(model:nctId:)`** – Titel „Können Sie beantworten“, ID `answerable.view`.
- Unterzeile „{a} Kriterien hängen von Angaben ab, die Sie machen können.“ (dieselbe Zahl wie in 6.4 Nr. 10).
- **Leerzustand** (a = 0, z. B. nachdem alle Angaben ergänzt sind): `EmptyStateView(title: „Keine Angaben mehr offen“, text: „Zu dieser Studie können Sie laut Ihren Angaben nichts mehr ergänzen. Offenes klärt das Studienzentrum.“)`, ID `answerable.empty`. Kein Haken, keine Belohnung.
- **Teil „Im Profil ergänzen“** (`SectionHeader`-Stil ohne Status; nur bei `missingLabels`):
  - Satz „Damit kann die App mehr Kriterien automatisch abgleichen. Bleibt auf diesem iPhone.“
  - Hinweis, wenn `missingLabels.count < profileCriteria.count`: „Eine Angabe kann mehrere Kriterien betreffen.“
  - je Label eine Zeile `ListRowLabel(title: label, systemImage: "plus.circle")` (IDs `answerable.profile.<i>`) → `model.openPath(.missingLabel(label), singleQuestion: true)`
  - Nach dem Speichern rechnet die Engine neu, und die Seite aktualisiert sich. Ist die Studie danach weg, gilt der `trialGone`-Zustand.
  - Beispiel: Zeilen deaktiviert, Text `exampleMissingInfoIntro` („Im Beispielprofil fehlen diese Angaben. Ergänzen geht nur im eigenen Profil.“) + `StartOwnProfileButton`.
- **Teil „Als Notiz beantworten“** (nur bei `noteCriteria`):
  - Satz „Nur eine Notiz für Sie – ändert die Auswertung nicht und bleibt auf diesem iPhone.“
  - Kein Zähler „{k} von {n} notiert“: Er wäre eine Fortschrittsanzeige auf einer Studienseite (Abnahme Tabelle 10, Zeile Fortschritt).
  - je Kriterium `TriStateRow(title: patientQuestion, value: note, deselectHint: „Erneut tippen entfernt die Notiz“, idPrefix: "answerable.note.<criterionId>", onSelect:)` → `model.setSelfAssessmentNote(...)`. Erneutes Tippen auf die gewählte Antwort setzt nil.
  - darunter Textlink „Kriterium ansehen“ → `CriterionDetailView`.
  - Die Zeile „Ihre Notiz: …“ (SelfAssessmentView.swift:55–58) entfällt sichtbar. VoiceOver meldet die Auswahl über `.isSelected`.
- **Teil „Frühere Notizen“** (eingeklappt, ID `answerable.formerNotes`): alle gespeicherten Notizen dieser Studie, deren Kriterium **nicht** in `noteCriteria` steht (nicht mehr offen, Kriterium entfallen oder Frage entfernt), mit „Notiz löschen“. Nicht in den Zahlen. So bleibt keine gespeicherte Notiz unsichtbar; das behebt auch die Altlast aus dem Ergebnis-Bericht §3.
- `SelfAssessmentView.swift` wird zu dieser Datei umgebaut oder gelöscht (P4 entscheidet). `SelfAssessmentChoice` bleibt nur, wenn noch genutzt.

**`CenterClarifiesView(model:nctId:)`** – Titel „Klärt das Studienzentrum“, ID `centerClarifies.view`.
- Satz „Diese Kriterien kann die App nicht automatisch abgleichen. Das kann nur das Studienzentrum klären.“ (kein Versprechen für Dritte)
- Zeilen: `summary` (`Typo.body`) + Grund `Typo.meta`:
  - notFormalizable: `notFormalizedReason` auf Deutsch (ResultsWording.swift:75–87), coreMet: „Prüfbarer Teil erfüllt, den Rest klärt das Studienzentrum.“
  - unreviewed: „Regel noch nicht fachlich geprüft“
- Tippen → `CriterionDetailView`.

**`CriteriaListView(model:nctId:filter: CriterionTileKind?)`** – Titel „Kriterien“, ID `criteria.view`.
- Unterzeile „{n} Kriterien · KI-aufbereitet“.
- Gruppen in der Reihenfolge nicht erfüllt / offen / erfüllt (`CriterionGroup.order`). Kopf mit `CriteriaTileSymbol` und Zahl; `filter` zeigt nur eine Gruppe, dazu den Textlink „Alle Kriterien“.
- Zeile: `CriterionBadge` + Ein-/Ausschluss + `summary` + **Begründung** als Unterzeile (`Typo.meta` inkSecondary, höchstens 2 Zeilen): bei erfüllt/nicht erfüllt `reasonText` (ResultsPresentation.swift:155–163), bei offen der Grund wie in CenterClarifiesView bzw. „Angabe fehlt: {label}“. Damit steht kein Befund ohne Begründung da (Spec §1 Z. 19). Tippen → `CriterionDetailView`.
- **Leerzustand** (0 Kriterien): `EmptyStateView(title: ResultsWording.noCriteria …)` wie heute (CriterionViews.swift:20–25), ID `criteria.empty`.
- Ersetzt `CriteriaGroupsView` (CriterionViews.swift:8–69).

**`CriterionDetailView(model:nctId:criterionId:)`** – Titel „Kriterium“, ID `criterion.view`.
- Übernimmt den Inhalt von `CriterionRowView` (CriterionViews.swift:72–145): Badge, Ein-/Ausschluss, Zusammenfassung, `outcomeExplanation`, „Begründung“ (`reasonText`), `unreviewedDetail`, `lowConfidence`.
- „Angabe ergänzen: {label}“ → `openPath(.missingLabel)`; im Beispiel deaktiviert.
- Originaltext (Englisch, `Text(registryEnglish:)`) und geprüfte Bedingungen (`ConditionLine.displayText`) sind sichtbar, nicht eingeklappt, weil diese Seite der Ort für Details ist.

**`TrialMoreView(model:nctId:)`** – Titel „Mehr erfahren“, ID `trialMore.view`.
1. `MandatoryNoticeBanner(dataAsOf:)` (voll, 6.0)
2. „Warum diese Einordnung“ (Anker für den Link aus 6.4 Nr. 7, ID `trialMore.reasons`): alle `DecisiveReasons.lines`, Kohorte mit `cohortExplanation` (Auflösung wie 6.4 Nr. 12)
3. `ListRowLabel` „Alle Kriterien“ (n) → `CriteriaListView(filter: nil)`
4. „Über die Studie“: Inhalt von `TrialAboutCard` (TrialDetailView.swift:171–210) – Studienart, Phase, Status im Register, Sponsor (gleich gewichtet, nicht hervorgehoben), Erkrankungen laut Register, offizieller Titel, Kurzbeschreibung als Disclosure
5. „Quelle“: Inhalt von `TrialSourceCard` (:215–256)
   - Register, NCT, „Zuletzt im Register aktualisiert“, Abrufdatum
   - `sourceProcessing` („Kriterien mit KI aus dem englischen Registertext aufbereitet. Maßgeblich ist der Originaltext.“)
   - Knopf „Im Register öffnen“ + Hinweis direkt darunter („Öffnet clinicaltrials.gov in Safari. Der Registerbetreiber (USA) sieht, welche Studie Sie aufrufen.“)
   - KI-Anmerkungen als Disclosure
6. `ListRowLabel` „Zentren“ → `SitesView`
7. Eigenes Profil: `ListRowLabel` „Kontakt aufnehmen“ → `ContactSitePickerView`

**`OriginalTextSheet(trial:isAIText:)`** – Sheet `.medium`/`.large`, Titel „Originaltext“, ID `originalText.view`.
- „Titel im Register“ (`Text(registryEnglish: trial.title)`)
- „Offizieller Titel“ (wenn anders)
- „Kurzbeschreibung“ (`briefSummary`, englisch, voll)
- „Erkrankungen laut Register“
- Registerknopf + US-Hinweis
- bei `isAIText`: „Kurztitel und Einzeiler hat eine KI aus diesen Texten erstellt. Maßgeblich ist der Originaltext.“

**`SitesView(model:nctId:)`** – Logik unverändert: Bezugspunkt `profile.home` ohne Standortzugriff, Luftlinie je Zentrum, Sortierung nach km (SitesView.swift:44–60), zentrale Kontakte, nicht rekrutierende Zentren eingeklappt, Karte erst nach Tippen (:148–175).
- Titel „Zentren“.
- `SiteCard` in neuer Optik mit `CenterBadge`.
- Link je Zentrum „Anfrage an dieses Zentrum“ → `ContactView(model:nctId:site:)`, nur bei eigenem Profil; im Beispiel ausgeblendet (heute SitesView.swift:194–198).
- `mapNotice` sichtbar über dem Knopf „Karte anzeigen“.
- `tel:`/`mailto:` ohne Inhalt bleiben auch im Beispiel.

**`ContactSitePickerView(model:nctId:)`** – Titel „Kontakt aufnehmen“, ID `contactPicker.view`.
- Frage „An wen soll die Anfrage gehen?“ (`Typo.question`).
- Karten (`AnswerCard`, kompakt, ohne Piktogramm, `CenterBadge` links):
  - rekrutierende Zentren nach Entfernung (Logik `SiteItem`, SitesView.swift:38–60): Titel `facility`, Unterzeile „{city} · ca. n km“
  - zuletzt „Allgemeine Anfrage an die Studie“ / „an die zentralen Kontakte aus dem Register“
- Tippen → push `ContactView(model:nctId:site:)` (`site` nil bei allgemein).
- IDs `contactPicker.site.<i>`, `contactPicker.general`.

**`ContactView`** – alle Schutzmechanismen bleiben unverändert:
  1. Beispielsperre: Hinweis statt Vorlage (ContactView.swift:19–20, 38–63)
  2. minimale Vorauswahl `defaultFields = [.diagnosis, .openCriteria]` (ContactComposer.swift:11), weitere Felder nur per Schalter (ContactView.swift:153–163)
  3. keine Eignungsaussage: offene Kriterien als Fragen, fester Schlusssatz (ContactComposer.swift:14–15, 135–150)
  4. bearbeitbare Vorschau ohne Teilen/Nachschlagen (ContactView.swift:222–235), Rückfrage vor dem Neuerstellen (:102–116, 236–247)
  5. kein Versand durch die App: Mail-Dialog oder `mailto:` (ContactView.swift:316–329, TrialMailComposeView.swift)
  6. EU-Hinweis (ContactComposer.swift:109–116, ContactView.swift:204–213)
  7. Adressprüfung sperrt das Senden (ContactView.swift:186–190, 259, 310–313; ContactComposer.swift:153–160)
  8. Kopieren nur lokal mit Ablauf nach 10 Minuten (ContactView.swift:332–336)
- Nur die Optik ändert sich (`Palette`, `Typo`, `bottomActionBar` für „In Mail-App öffnen“).
- Neue Texte in ResultsWording:
  - `contactIntro` → „Eine höfliche Anfrage, ob eine Teilnahme möglich ist. Sie wählen, was drinsteht.“
  - `contactPrivacyNotice` → „Die App sendet nichts. Sie senden selbst aus Ihrer Mail-App – bitte prüfen: Der Text enthält Gesundheitsangaben.“
  - `outsideEUNotice` → „Adresse möglicherweise außerhalb der EU – dort gilt die Datenschutz-Grundverordnung (DSGVO) unter Umständen nicht. Teilen Sie nur, was Sie möchten.“
  - `copied` → „Kopiert – nur auf diesem iPhone, nach 10 Minuten gelöscht.“
- Kein KI-Text geht an das Zentrum: Der Betreff enthält nur NCT-Nummer und Akronym (ContactComposer.swift:120–123), die Einleitung den Registertitel `trial.title` (:33). Der deutsche Kurztitel und der Einzeiler werden nirgends in die Vorlage übernommen (Test in 12.1).

### 6.7 Merkliste (`Features/Saved/SavedListView.swift`, P3)

**Signatur** (eingefroren): `SavedListView(model: AppModel)`. P0 legt einen Platzhalter an, der nur `model.savedItems` als Liste von NCT-Nummern zeigt.

**Aufbau** (ID `saved.list`):
1. Titel „Merkliste“.
2. FIKTIV: `.exampleProfileMarker(model.showsFictionalMarker)` (4.5), keine Inline-Badge.
3. `MandatoryNoticeBanner(dataAsOf:)` (voll, 6.0), darunter `CatalogBanners`.
4. **Leer:** `EmptyStateView` (`EmptyScene`), Titel „Noch nichts gemerkt“, Text „Tippen Sie bei einer Studie auf das Lesezeichen – dann landet sie hier.“, Knopf „Studien entdecken“ → `selectedTab = .discover` (ID `saved.empty`). Der Text nennt das Lesezeichen, weil es in beiden Modi auf jeder Karte steht; „Fürs Arztgespräch merken“ gibt es nur mit eigenem Profil (6.4, A11).
5. **Karten:** `TrialCard(model:, showsStatusChip: true, save:)` in der Reihenfolge von `savedTrialIDs` (zuletzt gemerkt zuerst; nie nach Status oder Zahlen). IDs `saved.card.<NCT>`.
   - Bei unlikely/otherArea zeigt die Karte den Kurzgrund.
   - **Wird ausgewertet** (`trial != nil`, `match == nil`; passiert kurz nach dem Start und nach einem Katalog-Update, weil `applyPhase` vor `recompute` läuft, AppModel.swift:309–310): Fabrik mit `match: nil` → Fuß „Wird ausgewertet …“, **kein** Status, kein Ort (6.0 TrialCardModel).
   - **Nicht mehr im Datenstand** (`trial == nil`): Karte mit `OrganPictogram(.allgemein)`, Titel = NCT, Text „Nicht mehr im aktuellen Datenstand“, Knopf „Entfernen“ (ID `saved.remove.<NCT>`) → `model.removeSaved`.
6. **Abschnitt „Fürs Arztgespräch“** (nur mit mindestens einer Karte):
   - `ListRowLabel(title: „Fragen fürs Arztgespräch“, count: q, countLabel: „{q} Fragen“)` (ID `saved.questions`) → `DoctorQuestionsView`
   - `ListRowLabel(title: „Liste teilen oder drucken“)` (ID `saved.share`) → `SavedListShareView`. Im Beispiel deaktiviert, mit der Unterzeile „Mit eigenem Profil verfügbar“: `Button {} label: { ListRowLabel(…, isLocked: true) }.buttonStyle(.lockedRow).disabled(true)`. Nicht `.plain`: Der Stil blendet deaktivierte Knöpfe zusätzlich ab, dann fällt der Kontrast von `disabledLabel` auf `disabledFill` von 7,18:1 auf rund 2,1–2,4:1.

**`DoctorQuestionsView(model:)`** (`Features/Saved/DoctorQuestionsView.swift`) – Titel „Fragen fürs Arztgespräch“, ID `doctorQuestions.view`.
- `MandatoryNoticeBanner(dataAsOf:)` (voll, 6.0) und `.exampleProfileMarker(model.showsFictionalMarker)`.
- Satz: „Aus den offenen Kriterien Ihrer gemerkten Studien – zum Besprechen mit Ihrer Ärztin oder Ihrem Arzt.“
- **Leer** (keine gemerkte Studie im Datenstand): `EmptyStateView` „Noch nichts gemerkt“ + Knopf „Studien entdecken“ (wie 6.7 Nr. 4), ID `doctorQuestions.empty`.
- Je gemerkter Studie im Datenstand:
  - Kopf: Kurztitel + Kennung + `AITag`; VoiceOver-Label des Kopfs „{Titel}. {Kennung}.“ + „Kurztext von KI erstellt.“ bei `isAIText` (der `AITag` ist `accessibilityHidden`)
  - `StatusChip(section:)`; bei unlikely/otherArea darunter der Kurzgrund `CardReason.text(…, perspective: .you)` (6.3), damit der Status nie ohne Grund steht (Spec §1 Z. 19). Bei `match == nil`: „Wird ausgewertet …“ ohne Status.
  - offene Kriterien als Kurztexte unter zwei Unterüberschriften, „Einschlusskriterien – bei mir erfüllt?“ und „Ausschlusskriterien – trifft das auf mich zu?“, alle sichtbar; eine Gruppe ohne Einträge entfällt. Auswahl, Reihenfolge und Zahl wie `ContactComposer.openCriterionQuestions(match)` (`OpenCriteriaSummaries`, Features/Saved/SavedListComposer.swift; gemeldet für PI: als öffentliche Funktion in ContactComposer). Der volle Fragewortlaut steht nur in Teilen, Drucken und Kontakt-Vorlage; die Fragezahl auf Merkliste und „Bereit“ bleibt `openCriterionQuestions(match).count`
  - eigene Notizen als „Ihre Notiz: {Ja|Nein|Weiß nicht} – {patientQuestion}“
  - ohne offene Kriterien: „Laut Ihren Angaben sind keine Kriterien offen.“ (keine Entwarnung wie „keine offenen Fragen“)
- Kein Freitext, keine Erinnerung.

**`SavedListShareView(model:)`** (`Features/Saved/SavedListShareView.swift`) – Titel „Liste teilen oder drucken“, ID `savedShare.view`.
- Guard: Beispielprofil → nur Hinweis + `StartOwnProfileButton`.
- **Leer** (keine gemerkte Studie): `EmptyStateView` „Noch nichts gemerkt“ + „Studien entdecken“, keine Knöpfe zum Teilen.
- Hinweis sichtbar oben (sand): „Der Text verlässt die App und lässt Rückschlüsse auf Ihre Erkrankung zu. Prüfen Sie ihn vorher.“
- Schalter „Einordnung mit Grund, Entfernungen und meine Notizen einfügen“, Standard **aus** (ID `saved.share.personal`).
- Vorschau des Texts: nicht bearbeitbar und **nicht auswählbar** (kein `.textSelection`; eine auswählbare Vorschau umginge das lokale Kopieren).
- Knöpfe: „Teilen“ (`.primaryBar`, ID `saved.share.send`) zeigt das Teilen-Menü des Systems über `ShareSheet.makeController(text:)` (`UIActivityViewController` mit `excludedActivityTypes = [.copyToPasteboard]`), **kein** `ShareLink`: Dessen Menü bietet bei Text immer „Kopieren“ an und schreibt dann in `UIPasteboard.general` ohne `.localOnly` und ohne Ablauf; „Drucken“ (`UIPrintInteractionController` + `UISimpleTextPrintFormatter`); „Kopieren“ nur über `PrivatePasteboard.copy(_:)` (HealthDataInput.swift:37, lokal, Ablauf 10 Minuten wie ContactView.swift:332–336).

**`SavedListComposer`** (`Features/Saved/SavedListComposer.swift`, rein, testbar):
```swift
enum SavedListComposer {
    static func text(items: [SavedTrialItem], dataAsOf: CalendarDate?, includePersonal: Bool,
                     notes: (String) -> [(question: String, note: SelfAssessmentNote)]) -> String
}
```

Vorlage (`{…}` = Platzhalter, `[…]` nur mit `includePersonal`). Der ganze Text steht in Ich-Form:
```
Studien zum Besprechen – Vorauswahl aus der App Studienfinder (Stand: {04.12.2026})
Die Auswahl beruht auf meinen eigenen Angaben und einer KI-Aufbereitung der Registertexte. Die Eignung prüft nur das Studienzentrum.

1. {Kennung} – {NCT}
Originaltitel: {title}
Kurztitel (von KI erstellt): {shortTitleDe}          ← nur wenn vorhanden; Wortlaut nach E2
[Einordnung: {Abschnittsname} – {Kurzgrund in Ich-Form}]   ← bei possible ohne Grund: „{Abschnittsname}“
Zentren in Deutschland: {n} rekrutierend[; nächstes: {facility}, {city} (ca. {km} km)]
Register: https://clinicaltrials.gov/study/{NCT}
Fragen:
- {openCriterionQuestions …}
[Meine Notizen:
- {Ja|Nein|Weiß nicht} – {patientQuestion}]
```
- Der Kurzgrund kommt aus `CardReason.text(…, perspective: .me)` („laut meinen Angaben“, 6.3). Bei unlikely/otherArea steht die Einordnung **nie** ohne Grund.
- Bei `match == nil`: Zeile „Einordnung“ entfällt auch mit Schalter; „Fragen“ entfällt.

**Begründung für den Standard:**
- **Was der Standardtext enthält:** keine direkten Profilwerte – keine Diagnose, kein Alter, keine Biomarker, keinen Ort, keine Notizen und keine Einordnung. Er enthält aber die Auswahl der Studien und die offenen Fragen aus dem Register; beides lässt Rückschlüsse auf die Erkrankung zu. Das sagt der Hinweis oben ausdrücklich; die Fragen bleiben im Standard, weil sie der Zweck der Liste sind.
- Einordnung, Kurzgrund und Entfernung verraten zusätzlich Gesundheitsangaben bzw. die Region. Deshalb stehen sie nur mit Opt-in im Text – nach dem Vorbild der bewusst minimalen Vorauswahl der Kontakt-Vorlage (`ContactComposer.defaultFields`, ContactComposer.swift:11).
- Studien ohne Datenstand erscheinen als „{NCT} – nicht mehr im aktuellen Datenstand“.
- Test (12.1, `SavedListComposerTests`): Standardtext mit P1 enthält keine Zeile „Einordnung“, keinen Diagnose-, Orts- oder Biomarkerwert aus dem Profil und kein „Ihren“; mit Schalter steht bei jeder unlikely/otherArea-Studie ein Grund.

### 6.8 Bereit fürs Arztgespräch (`Features/Ready/ReadyForDoctorView.swift`, P3)

**Signatur** (eingefroren): `ReadyForDoctorView(model: AppModel)`; Platzhalter von P0.

**Aufbau** (ID `ready.view`):
- `StationIcon(.goal, .open)` 72
- Titel „Bereit fürs Arztgespräch“, Satz „Eine Checkliste fürs Gespräch. Nichts davon ist Pflicht.“

**Checkliste** (`ListRowLabel`). Alles wird abgeleitet, nichts wird zusätzlich gespeichert. Einen Haken (`isDone`) bekommt **nur** die Weg-Zeile, weil sie für Eingaben steht; belohnt wird das Ausfüllen, nie ein Ergebnis (Leitplanken Z. 10–11):

| Zeile | Haken | sichtbar | Ziel |
|---|---|---|---|
| „Mein Weg: {n} von 5 Stationen“ | bei n = 5 (`isDone: true`), sonst `isDone: false` | immer | zurück zu „Mein Weg“ |
| „Merkliste“ mit `count: k`, `countLabel: „{k} Studien“` | **nie** (`isDone: nil`): Ob man eine Studie findet und merkt, ist ein Ergebnis | immer; bei k = 0 Unterzeile „Noch nichts gemerkt“ | `selectedTab = .saved` |
| „Fragen fürs Arztgespräch ({q})“ | – (nur Link) | nur bei k > 0 | `DoctorQuestionsView` |
| „Liste teilen oder drucken“ | – (nur Link) | nur bei k > 0 und eigenem Profil | `SavedListShareView` |

**Warum keine Haken bei den Links:** Ob man die Fragen gelesen oder geteilt hat, müsste gespeichert und beobachtet werden. Das wäre ein Bindungsmechanismus (Leitplanken, Nicht-Ziele 1.2) und eine zusätzliche Speicherung ohne Nutzen für die Auswertung. Wer keine passende Studie hat, bleibt so nicht dauerhaft „unvollständig“.

### 6.9 Kürzere Texte (P4 in `ResultsWording`/`ResultsPresentation`, P0 in `Wording`)

| Symbol (Datei:Zeile) | neu | Paket |
|---|---|---|
| `Wording.Status.possibleExplanation` (Wording.swift:56) | „Laut Ihren Angaben ist kein automatisch ausgewertetes Kriterium sicher nicht erfüllt. Offenes klärt das Studienzentrum.“ (nicht „geprüft“: Das kollidiert mit „fachlich geprüft“ und „Die Eignung prüft nur das Studienzentrum“) | P0 |
| `Wording.Status.unlikelyExplanation` (:57) | „Laut Ihren Angaben ist mindestens ein Kriterium nicht erfüllt oder die Grunderkrankung passt wahrscheinlich nicht. Die Aufbereitung kann irren – deshalb bleiben diese Studien sichtbar.“ (deckt `diagnosisMismatch` ohne nicht erfülltes Kriterium ab, ResultsPresentation.swift:274–279) | P0 |
| `Wording.Status.otherAreaExplanation` (:58) | „Gehört laut Register zu einem anderen Krankheitsbereich als Ihre Diagnosen.“ | P0 |
| `decisiveText` (ResultsPresentation.swift:166–170) | „Ausschlusskriterium trifft laut Ihren Angaben zu: …“ / „Einschlusskriterium laut Ihren Angaben nicht erfüllt: …“ (gleicher Wortlaut wie `CardReason` `.you`, 6.3) | P4 |
| `notFormalizable` (ResultsWording.swift:49) | „Klärt das Studienzentrum“ | P4 |
| `notFormalizableCoreMet` (:50–51) | „Prüfbarer Teil erfüllt, den Rest klärt das Studienzentrum.“ | P4 |
| `unreviewedDetail` (:53–54) | „Automatisch wäre „nicht erfüllt“ herausgekommen. Regeln zu Grunderkrankung und Vortherapien enthalten häufiger KI-Fehler; bis zur fachlichen Prüfung zählt diese Regel als offen.“ | P4 |
| `assumedNote` (:55) | „angenommen, da Sie Ihre Erkrankungen bzw. Behandlungen als vollständig bestätigt haben“ | P4 |
| `criteriaNotCheckable` (:59–61) | „Nicht automatisch prüfbar – maßgeblich ist der Originaltext.“ | P4 |
| `criteriaPartlyNotCheckable` (:62–63) | „Teilweise nicht automatisch prüfbar – maßgeblich ist der Originaltext.“ | P4 |
| `missingInfoIntro` (:68–69) | „Damit kann die App mehr Kriterien automatisch abgleichen. Bleibt auf diesem iPhone.“ | P4 |
| `selfAssessmentIntro` (:129–130) | „Nur eine Notiz für Sie – ändert die Auswertung nicht und bleibt auf diesem iPhone.“ | P4 |
| `lastUpdatePosted` (:141) | „Zuletzt im Register aktualisiert“ | P4 |
| `sitesNoPlace` (:155–156) | „Wohnort angeben, um nach Entfernung zu sortieren. Ihr Standort wird nicht abgefragt.“ | P4 |
| `mapNotice` (:160–161) | „Die Karte lädt Kacheln von Apple; Apple sieht den Ausschnitt.“ | P4 |

Die ausführlichen Texte bleiben als Info-Sheet bzw. auf der Kriterium-Seite erreichbar. Gekürzt wird nur die Stelle, die ohne Tippen sichtbar ist.

---

## 7 Persistenz (nur P0)

### 7.1 Neue Felder in `StoredState` (`StudienfinderAppKit/Sources/ProfileStore/StoredState.swift`)

```swift
public struct StoredState: Codable, Sendable, Equatable {
    // … bisherige Felder unverändert (profile, isExample, selfAssessment, placeName, updatedAt)
    /// Merkliste: NCT-Nummern, zuletzt gemerkt zuerst, ohne Duplikate.
    public var savedTrialIDs: [String]                         // "saved_trial_ids"
    /// Notiz „Weiß nicht“ zur Selbstauskunft: NCT → sortierte Kriterium-IDs (Ja/Nein stehen in selfAssessment).
    public var selfAssessmentUnknown: [String: [String]]       // "self_assessment_unknown"
    /// Fortschritt des Fragenflusses (keine Gesundheitsdaten außer Weichen-Antworten).
    public var questionFlow: QuestionFlowState                 // "question_flow"

    public init(profile: Profile, isExample: Bool = false, selfAssessment: [String: [String: Bool]] = [:],
                placeName: String? = nil, updatedAt: Date = Date(),
                savedTrialIDs: [String] = [], selfAssessmentUnknown: [String: [String]] = [:],
                questionFlow: QuestionFlowState = QuestionFlowState())
}

public struct QuestionFlowState: Codable, Sendable, Equatable {
    public var answeredQuestionIDs: [String]   // "answered_question_ids", sortiert, eindeutig
    public var gateAnswers: [String: String]   // "gate_answers": Frage-ID → "yes" | "no" | "unknown"
    public var resumeQuestionID: String?       // "resume_question_id"
    public init(answeredQuestionIDs: [String] = [], gateAnswers: [String: String] = [:], resumeQuestionID: String? = nil)
    public mutating func markAnswered(_ id: String)   // einfügen, sortieren, Duplikate vermeiden
    public func isAnswered(_ id: String) -> Bool
}
```
Neue Datei für `QuestionFlowState`: `ProfileStore/QuestionFlowState.swift`.

### 7.2 Decodieren: tolerant, ohne Versionssprung

**Muster:** Die neuen Schlüssel liest der Decoder mit `(try? container.decodeIfPresent(T.self, forKey: k)) ?? default`.
- Grund: `decodeIfPresent` wirft bei falschem Typ. Ohne `try?` würde daraus `.corrupt` (StoredState.swift:77–83), und das ganze Profil wäre unlesbar. Ein kaputtes Zusatzfeld darf nie das Profil kosten.
- `QuestionFlowState.init(from:)` liest jedes Feld genauso einzeln.

**Format und Container:** Das Container-Format „SFPR“, `supportedVersion` und das Exportformat bleiben unverändert.
- Ein altes Profil ohne die Schlüssel ergibt leere Standardwerte.
- `encode` schreibt die drei Schlüssel immer, auch leer. Das ist deterministisch und testbar.

**Bekannter Nachteil (14.1 R8):** Eine ältere App-Version ignoriert die Schlüssel beim Lesen und lässt sie beim nächsten Speichern weg. Bei einem Downgrade gehen also Merkliste, „Weiß nicht“-Notizen und Fortschritt verloren, das Profil nicht. Ein Downgrade ist im App Store nicht vorgesehen; das wird akzeptiert.

### 7.3 Lebenszyklus

| Ereignis | Merkliste | Notizen (beide Maps) | Fragenfluss |
|---|---|---|---|
| Antwort, Merken, Notiz | in derselben verschlüsselten Datei, `commit` (AppModel.swift:527–539) | ← | ← |
| Export / Import (ProfileStore.swift:92–113) | enthalten (ganzer `StoredState`) | enthalten | enthalten |
| `useExample` / `startOwnProfile` / Onboarding (`makeState`/`makeEmptyState`, AppModel.swift:580–595) | geleert | geleert | geleert |
| „Alle Daten löschen“ (`deleteAll`) | gelöscht | gelöscht | gelöscht |
| Katalog-Update entfernt Studie | bleibt; Anzeige „Nicht mehr im aktuellen Datenstand“ + Entfernen | bleibt, unsichtbar | – |
| Frage-ID existiert in neuer App-Version nicht mehr | – | – | wird ignoriert (Fortschritt zählt nur anwendbare IDs) |

**Texte zum neuen Datenumfang (P0 in `Wording`; `Wording.StartOwnProfile` siehe 2.4).** Heute nennen diese Texte nur Profil und Selbstauskünfte; künftig werden auch Merkliste, Notizen und Fortschritt gelöscht bzw. ersetzt:

| Symbol (Datei:Zeile) | neu |
|---|---|
| `deleteAllMessage` (Wording.swift:177) | „Ihr Profil, Ihre Merkliste, Ihre Notizen und Ihr Fortschritt werden von diesem iPhone gelöscht. Das lässt sich nicht rückgängig machen. Exportieren Sie Ihr Profil vorher, wenn Sie es behalten möchten.“ |
| `deleteAllFooter` (:178) | „Löscht Ihr Profil, Merkliste, Notizen, Fortschritt und den Schlüssel. Danach beginnt die App von vorn.“ |
| `importReplaceWarning` (:143) | „Ihr aktuelles Profil samt Merkliste, Notizen und Fortschritt auf diesem iPhone wird durch die Sicherung ersetzt.“ |
| `startOwnProfileMessage` (ProfileWording.swift:33) | zieht nach `Wording.StartOwnProfile.message` (2.4) mit dem neuen Text; P2 entfernt den alten Eintrag aus `ProfileWording` erst, wenn kein Aufrufer mehr besteht |

Test (12.1, `WordingTests`): Die drei Wording-Texte enthalten „Merkliste“ und „Notizen“.

**Regeln**
- **Frage-IDs sind ab dem ersten Release stabil.** Eine Umbenennung braucht einen Eintrag `PathQuestionCatalog.legacyIDs: [String: String]`, den `PathProgress` beim Lesen anwendet.
- **Nicht in `UserDefaults`:** Merkliste, Notizen und Fortschritt sind Gesundheits- bzw. Verhaltensdaten. Sie liegen verschlüsselt wie das Profil (Spec §6; AppModel.swift:39–40).

### 7.4 Tests (`StudienfinderAppKit/Tests/ProfileStoreTests/ProfileStoreTests.swift`, P0)

1. `plaintextIsSnakeCaseJSON` (:95): erwartete Schlüssel um `saved_trial_ids`, `self_assessment_unknown` und `question_flow` erweitern. `question_flow` hat die Schlüssel `answered_question_ids`, `gate_answers`, `resume_question_id`.
2. **Neu `legacyPayloadWithoutNewKeysLoads`:** handgeschriebenes JSON im heutigen Format → `load()` liefert leere Standardwerte, kein `.corrupt`.
3. **Neu `wrongTypesInNewKeysFallBackToDefaults`:**
   - `"saved_trial_ids": "x"`, `"self_assessment_unknown": []`, `"question_flow": 5`
   - `"question_flow": {"answered_question_ids": 1, "resume_question_id": "home.place"}` → nur `resumeQuestionID` gesetzt
   - in allen Fällen das Profil intakt
4. **Neu `newFieldsRoundTrip`:** speichern, laden, gleich; dasselbe über `exportEncrypted`/`importEncrypted`.
5. **Neu `markAnsweredKeepsSortedUnique`.**
6. **StudienfinderTests (App, 12.1):** `AppModel`-Tests für `recordAnswer` (eine Schreiboperation, rematch nur bei Profiländerung), `toggleSaved` (Reihenfolge, Duplikate), `setSelfAssessmentNote` (Übergänge yes/no/unknown/nil, leere Maps entfernt) und den Profilwechsel (leert alles).

---

## 8 Daten-Spur: deutsche Kurztitel und Einzeiler

### 8.1 Überblick und Pakete

| Teil | Paket | Inhalt |
|---|---|---|
| Swift-Modell und Anzeige-Logik | **P0** | `DisplayTexts` + `TrialEntry.displayTexts` (Core), `TrialDisplay.swift`, `TrialTopic.swift` (Catalog), Tests |
| Format und Pipeline im Backend | **P5** | `texts_de.json`-Format, `display_texts.py`, Änderungen in `publish.py`/`config.py`/`cli.py`, Python-Tests |
| Texte schreiben und Snapshot neu erzeugen | **P6** (nach P5) | 25 Einträge, Lint, Snapshot, `conformance/trials.json` |

**Ohne P6 funktioniert die App vollständig.** `TrialDisplay` fällt auf den englischen Registertitel zurück (`Text(registryEnglish:)`), und es gibt keinen Einzeiler und kein KI-Merkmal. P1–P4 sind also nicht von P6 abhängig.

**Versionsfragen:** Keine Versionsnummer wird angehoben (Daten-Bericht §2).
- Ein zusätzliches optionales Feld im Studieneintrag ignorieren alte Apps.
- `pack_format_version` und `rule_schema_version` bleiben, sonst würden alte Apps ausgesperrt (ReleaseAssembler.swift:142–147).
- Das Manifest bleibt unverändert; seine Signatur deckt die neuen Pakete über deren sha256 ab.

### 8.2 Quelle `backend/data/display/texts_de.json` (P5 legt Format und leere Datei an, P6 füllt sie)

```json
{"format_version": 1, "trials": {
  "NCT06667076": {
    "short_title_de": "…", "one_liner_de": "…",
    "origin": "ai_generated", "review_status": "unreviewed",
    "generator": {"model": "claude-opus-5-5", "prompt_version": "texts-v1", "generated_at": "2026-12-05T…+00:00"},
    "source_hash": "<sha256[:16] über title, official_title, brief_summary, conditions, interventions>"
  }}}
```
- Pfadkonstante `TEXTS_DE_PATH = DATA_DIR / "display" / "texts_de.json"` in `backend/studienfinder/config.py` (bei Z. 13–16).
- Die Datei ist versioniert (`.gitignore` schließt nur `data/raw`, `*.sqlite`, `trials.jsonl` aus).

### 8.3 Backend (P5)

**Neues Modul `backend/studienfinder/display_texts.py`**
- `source_hash(trial) -> str`: sha256 über die kanonische JSON-Form von `[title, official_title, brief_summary, conditions, interventions]`, die ersten 16 Hex-Zeichen. `interventions` gehört dazu, weil die Texte daraus schöpfen dürfen (8.5 „Treue zur Quelle“); sonst blieben veraltete Wirkstoffnamen unerkannt.
- `load_texts(path) -> dict[str, dict]`: Fehlt die Datei, ergibt das `{}`.
- `lint(entry) -> list[str]`: Regeln aus 8.5, maschinell prüfbar:
  - Kurztitel 15–50 Zeichen, Einzeiler 30–110 Zeichen
  - Einzeiler endet mit „.“ und enthält genau einen Satz
  - kein Zeilenumbruch, kein Emoji, kein „!“
  - verbotene Muster (Liste `FORBIDDEN_PATTERNS` in 8.5) ohne Beachtung der Groß- und Kleinschreibung: **Stamm-Regex** mit Wortgrenze nur am Anfang, damit Beugungen greifen („verbessert“, „wirksamer“); `%` als Zeichen ohne Wortgrenze
  - keine Anrede (`\b(Sie|Ihr|Ihre|Ihnen)\b`)
  - kein `sponsor` der Studie als Teilstring

**`publish.py`**
- `collect(only_ok=True, notes=None, texts_path: Path | None = TEXTS_DE_PATH)` (:192–224) holt je Studie den Text. Bei abweichendem `source_hash` oder Lint-Befund wird der Text weggelassen, mit Eintrag in `notes`. Kein Release-Stopp: Die App fällt auf den Originaltitel zurück. `texts_path=None` oder ein nicht vorhandener Pfad bedeutet „ohne Texte“. `conformance.py:27/416` ruft `collect()` mit dem Standard auf; die Engine ignoriert das Feld (Test unten).
- `trial_entry(trial, rule_set, texts=None)` (:130–171) setzt `"display_texts": {short_title_de, one_liner_de, origin, review_status, generator}` **nur**, wenn ein gültiger Text vorliegt. `source_hash` bleibt im Backend.
- `build_release(..., texts_path: Path | None = TEXTS_DE_PATH, data_as_of: str | None = None)` (:227): reicht `texts_path` an `collect` durch; `data_as_of or latest_ingest_date()` (:245). Grund für `data_as_of`: Heute kommt der Datenstand aus dem letzten `ingest_runs.run_at`, sonst aus `today()` (:181–189). Ein Ingest vor P6 würde ihn verschieben und CatalogStoreTests.swift:25 sowie den NOTICE-Text brechen.
- Standard ist die echte Datei, damit `studienfinder publish` ohne Zusatz die Texte enthält. Solange P6 die Datei nicht gefüllt hat, enthält sie nur Gerüste (leere Texte gelten als „fehlt“), die Pakete bleiben also ohne `display_texts`.
- `NOTICE_TEXT` (:62–64) ergänzen: „Deutsche Kurztitel und Einzeiler je Studie: KI-erstellt aus den Registertexten, nicht fachlich geprüft.“
- Docstring: Regel „additive optionale Felder ohne Versionssprung“.

**`cli.py`**
- `studienfinder publish` (:128–138, :192–199) bekommt `--texts PATH` (Standard `TEXTS_DE_PATH`), `--no-texts` (setzt `texts_path=None`) und `--data-as-of YYYY-MM-DD` (Standard: wie bisher aus der Datenbank) und reicht sie an `build_release` durch.
- `studienfinder texts check`: Lint und Hash-Status aller Einträge, Exit-Code ≠ 0 bei Befund.
- `studienfinder texts stub`: legt für Studien ohne Eintrag ein Gerüst mit aktuellem `source_hash` und leeren Texten an. Leere Texte gelten im Lint als „fehlt“ und werden nicht veröffentlicht.

**Kein Generator-Befehl über eine API in diesem Umbau.** Er bräuchte einen API-Schlüssel, eine Kostenfreigabe und schickt Registertexte an einen externen Dienst. Für die 25 Studien des Start-Snapshots schreibt P6 die Texte in der Session, mit derselben Herkunftsangabe. Ein Generator für spätere Katalog-Updates ist ein eigenes Ticket (14.3).

**Python-Tests** (`backend/tests/test_publish.py`, neu `backend/tests/test_display_texts.py`):
- Ohne Textdatei (Tests übergeben **ausdrücklich** `texts_path=tmp_path / "fehlt.json"` bzw. eine Datei mit `{"format_version": 1, "trials": {}}`, nie den Standard – der zeigt ab P6 auf die gefüllte Datei): genau die 21 bisherigen Schlüssel; Determinismus-Test :55–62 bleibt.
- **Neu `test_release_matches_ios_fixture_bytes`:** `build_release` ohne Texte mit `now=2026-12-04T23:58:47+00:00`, `sequence=1`, `data_as_of="2026-12-04"`; danach die `sha256` aller `packs` und `places` mit `ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release/manifest.json` vergleichen. Übersprungen (`pytest.skip`), wenn die Datenbank fehlt. Die NOTICE wird nicht verglichen, weil P5 `NOTICE_TEXT` absichtlich ändert. Erst dieser Test belegt „byte-identisch zu heute“; der vorhandene Test vergleicht nur zwei Läufe miteinander.
- Mit Textdatei: Schlüssel nur bei den betroffenen Studien, `origin == "ai_generated"`, `generator.model` gesetzt.
- Veralteter `source_hash` oder Lint-Befund: Text weggelassen, Eintrag in `notes`.
- `lint`: je Regel und je Muster aus `FORBIDDEN_PATTERNS` ein positiver und ein negativer Fall, ausdrücklich mit Beugungen („verbessert“, „wirksamer“, „Phase 3“, „50 %“, „kostenlose“).
- `source_hash` ändert sich, wenn sich nur `interventions` ändert.
- CLI: `publish --no-texts` und `--data-as-of` werden durchgereicht (Aufruf mit `tmp_path`).
- Die Engine ignoriert das Feld: `ser_match` (`conformance.py:50–53`) liefert für P1–P3 mit und ohne `display_texts` dasselbe.

### 8.4 Swift (P0)

**`StudienfinderCore/TrialModels.swift`**
```swift
public struct DisplayTexts: Codable, Sendable, Hashable {
    public var shortTitleDe: String?     // "short_title_de"
    public var oneLinerDe: String?       // "one_liner_de"
    public var origin: String?           // "origin"
    public var reviewStatus: String?     // "review_status"
    public var generator: Generator?     // vorhandene Struktur (TrialModels.swift:344)
    var jsonKeys = JSONKeyState()
    public init(shortTitleDe: String? = nil, oneLinerDe: String? = nil, origin: String? = nil,
                reviewStatus: String? = nil, generator: Generator? = nil)
}
```
- In `TrialEntry` kommt `public var displayTexts: DisplayTexts?` dazu:
  - Decodieren nach Z. 102: `displayTexts = try? c.opt("display_texts", &st)`
  - Kodieren nach Z. 128: `try c.put(displayTexts, "display_texts", st)`
  - Init-Parameter `displayTexts: DisplayTexts? = nil` als **letzter** Parameter. Die Aufrufe in ContactComposerTests.swift:30 und :57 bleiben gültig.
- Jedes Feld von `DisplayTexts` wird mit `try?` gelesen.
- Die Engine liest das Feld nicht. Konformität und `rank` bleiben unberührt (1.2).

**`StudienfinderAppKit/Sources/Catalog/TrialDisplay.swift`**
```swift
public enum TrialDisplay {
    public struct Heading: Equatable, Sendable { public let text: String; public let isEnglish: Bool; public let isAIText: Bool }
    public static func title(_ t: TrialEntry) -> Heading      // shortTitleDe (getrimmt, nicht leer) → title → officialTitle → nctId
    public static func oneLiner(_ t: TrialEntry) -> String?   // nur oneLinerDe; KEIN Rückfall auf brief_summary
    public static func isAIText(_ t: TrialEntry) -> Bool      // true, sobald ein Text aus displayTexts angezeigt wird (unabhängig von origin)
    public static func identifier(_ t: TrialEntry) -> String  // Akronym (getrimmt), sonst NCT (8 von 25 haben kein Akronym)
    public static func identifierLine(_ t: TrialEntry) -> String  // „COPERNICUS · NCT06667076“ bzw. „NCT06667076“
}
```

**Tests** (`StudienfinderAppKit/Tests/CatalogTests/TrialDisplayTests.swift`, `StudienfinderKit/Tests/StudienfinderCoreTests/ModelTests.swift`):
- Rückfall-Reihenfolge; Leerzeichen-Texte gelten als fehlend; `isAIText` nur bei Text aus `displayTexts`.
- Decodieren: `display_texts` fehlt, `null`, String statt Objekt (→ nil, die Studie bleibt), Teilobjekt, unbekannter innerer Schlüssel.
- Rundlauf mit Feld (`trialRoundTrip`, ModelTests.swift:56–70).
- `CatalogStoreTests`: Über `ReleaseBuilder.replacePack` (TestSupport.swift:107) werden `display_texts` und ein `"future_field"` eingefügt → 25 Studien, keine Issues.
- `RobustnessTests`: Status mit und ohne `display_texts` identisch.

**Verwendung in der App**

| Ort | Kurztitel | Einzeiler | KI-Merkmal |
|---|---|---|---|
| Entdecken, Merkliste (`TrialCard`) | ja | nein | `AITag` + VoiceOver „Kurztext von KI erstellt“ |
| Studie | ja | ja | Kennungszeile „· Kurztext von KI erstellt“ |
| Originaltext-Sheet | Hinweis | Hinweis | Satz in 6.6 |
| Merkliste teilen | „Kurztitel (von KI erstellt): …“ | nein | im Text |
| Kontakt-Vorlage | **nein**: Registertitel in der Einleitung (ContactComposer.swift:33), Betreff nur NCT und Akronym (:120–123) | nein | – |
| Fragen fürs Arztgespräch | ja (Kopf) | nein | `AITag` + VoiceOver „Kurztext von KI erstellt“ (6.7) |

### 8.5 Regeln für die Texte (P6, verbindlich)

**Kurztitel** (15–50 Zeichen)
- Nominalstil: Ansatz + Erkrankung, z. B. „{Wirkstoff} bei {Erkrankung}“ oder „{Verfahren} bei {Erkrankung}“.
- Wirkstoffe mit INN in der Schreibung des Registers. Codes wie „NNC0442-0344“ nur ohne INN.
- Das Akronym wird nicht wiederholt, es steht in der Kennungszeile.
- Erkrankung allgemeinverständlich auf Deutsch („Lungenkrebs“, „Brustkrebs“, „ALS“, „Bauchspeicheldrüsenkrebs“). Fachbegriff in Klammern nur, wenn Studien sich darin unterscheiden („EGFR“, „HER2-positiv“).

**Einzeiler** (30–110 Zeichen, genau ein Satz mit Punkt)
- Beginnt mit einem neutralen Verb im Präsens: „Untersucht“, „Vergleicht“, „Prüft“, „Beobachtet“, „Erfasst“.
- „Vergleicht“ nur, wenn das Register einen Vergleichsarm nennt. Vergleichsarm bzw. Placebo werden genannt („… mit Docetaxel“, „… oder Placebo“).
- Beobachtungsstudien und Register: „Beobachtet …“ / „Erfasst …“, nie „behandelt“.

**Verboten in beiden**
- Anrede (Sie/Ihr), Sponsor, Phase, Ergebnis- oder Wirksamkeitsaussagen („wirksam“, „verbessert“, „hilft“, „Heilung“)
- Werbung und Wertung („neu“, „innovativ“, „vielversprechend“, „beste“, „Top“, „Chance“, „empfohlen“, „einzigartig“, „Durchbruch“, „Hoffnung“, „erfolgreich“, „schonend“, „sicher“, „verträglich“)
- Anreize („kostenlos“, „gratis“, „Vergütung“, „Aufwandsentschädigung“)
- Eignung („geeignet“, „passt zu Ihnen“, „für Sie“)
- „%“, Ausrufezeichen, Emoji, Zeilenumbruch
- (Spec §1, Formulierungsleitfaden, Heilmittelwerberecht)

**`FORBIDDEN_PATTERNS`** (in `display_texts.py`, `re.IGNORECASE`; Wortgrenze nur vorn, damit Beugungen greifen; strenger als nötig ist unschädlich):
```python
FORBIDDEN_PATTERNS = [
    r"%", r"!", r"\bphase",
    r"\bwirksam", r"\bverbesser", r"\bhilf", r"\bhelf", r"\bheilung", r"\bheilt", r"\bheilen",
    r"\bneue?[nrsm]?\b", r"\binnovativ", r"\bvielversprech", r"\bbeste[nrms]?\b", r"\btop\b", r"\bchance",
    r"\bempf(oh|ehl)", r"\beinzigartig", r"\bdurchbruch", r"\bhoffnung", r"\berfolgreich", r"\bschonend",
    r"\bsicher\b", r"\bverträglich\b",           # „Sicherheit“/„Verträglichkeit“ als Studienziel bleiben erlaubt
    r"\bkostenlos", r"\bgratis\b", r"\bvergütung", r"\baufwandsentschädigung",
    r"\bgeeignet", r"\bpasst zu", r"\bfür sie\b",
]
```
`\bneue?[nrsm]?\b` endet bewusst mit Wortgrenze, damit „neuroendokrin“ oder „Neuroblastom“ nicht anschlagen; `\bwirksam` statt `\bwirks`, damit „Wirkstoff“ erlaubt bleibt.

**Treue zur Quelle:** Nur Inhalte aus `title`, `official_title`, `brief_summary`, `conditions`, `interventions`. Nichts ergänzen, was dort nicht steht.

**Muster** (Prüfstein, nicht verbindlich; P6 prüft gegen das Register):
- COPERNICUS NCT06667076
  - Kurztitel „Amivantamab-Kombinationen bei EGFR-Lungenkrebs“ (46 Zeichen)
  - Einzeiler „Untersucht Amivantamab mit Lazertinib oder mit Chemotherapie bei EGFR-Lungenkrebs.“ (84 Zeichen)

**Ablauf P6**
1. `studienfinder texts stub`.
2. Die 25 Einträge schreiben: `origin "ai_generated"`, `review_status "unreviewed"`, `generator {model, prompt_version "texts-v1", generated_at}`.
3. `studienfinder texts check` ohne Befund.
4. **Menschliche Durchsicht (Release-Tor, E5):** Eine in E5 benannte Person liest alle 25 Kurztitel und Einzeiler gegen das Register (Treue zur Quelle, Verbote, Verständlichkeit) und hält das Ergebnis in `backend/data/display/REVIEW.md` fest: Name, Datum, je NCT „unverändert“ oder „geändert: …“. Ohne vollständige Durchsicht kein Schritt 5. `review_status` bleibt `"unreviewed"`, weil diese Durchsicht keine fachlich-medizinische Prüfung ist; die App kennzeichnet die Texte ohnehin als „von KI erstellt“.
5. **Nur mit ausdrücklicher Freigabe der Nutzerin oder des Nutzers (E5)** den Start-Snapshot neu erzeugen. Der Befehl braucht `backend/secrets/dev-signing.key`; das Agenten-Team liest `backend/secrets/` nicht selbst. Entweder führt die Nutzerin oder der Nutzer den Block aus, oder sie gibt ihn ausdrücklich frei:
   ```sh
   cd backend
   rm -rf dist/snapshot
   uv run --offline studienfinder publish --out dist/snapshot --sequence 1 --generated-at 2026-12-04T23:58:47+00:00 \
       --texts data/display/texts_de.json --data-as-of 2026-12-04
   #   Ausgabe MUSS „Schlüssel cffc6e50eb114e7a“ zeigen (CatalogConfiguration.swift:27). Sonst abbrechen:
   #   load_or_create_dev_key legt bei fehlender Datei still einen NEUEN Schlüssel an (publish.py:88–98).
   rm -rf ../ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release
   cp -R dist/snapshot ../ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release
   rm ../ios/Studienfinder/Resources/Snapshot/*.json.gz ../ios/Studienfinder/Resources/Snapshot/manifest.* ../ios/Studienfinder/Resources/Snapshot/NOTICE.txt
   cp dist/snapshot/{manifest.json,manifest.sig,NOTICE.txt} dist/snapshot/packs/*.json.gz dist/snapshot/places/*.json.gz ../ios/Studienfinder/Resources/Snapshot/
   uv run --offline studienfinder conformance     # nur conformance/trials.json darf sich ändern (vorher/nachher shasum)
   uv run --offline pytest; (cd ../ios/StudienfinderKit && swift test); (cd ../ios/StudienfinderAppKit && swift test)
   for f in dist/snapshot/packs/*.json.gz; do gzip -dc "$f"; done | grep -c '"display_texts"'   # MUSS > 0 sein (25 erwartet)
   ```
6. **Prüfen:**
   - Die Pakete enthalten `display_texts` (Zählung oben = 25); sonst wurde ohne Texte veröffentlicht – abbrechen.
   - `data_as_of` bleibt 2026-12-04 (CatalogStoreTests.swift:25, festgelegt über `--data-as-of`); `sequence 1` und `generated-at` bleiben (CatalogStoreTests.swift:26–28, TestSupport.swift:32–33, RefreshTests.swift)
   - 25 Studien, 78 Orte
   - Die Snapshot-Dateinamen (sha256) ändern sich; Ressourcen mit neuen Namen fügt Xcode über den synchronisierten Ordner selbst hinzu (objectVersion 77). Die xcfilelist erneuert PI (13.2).

---

## 9 Organ-Piktogramm-Zuordnung (`TrialTopic`, P0)

### 9.1 Typ (`StudienfinderAppKit/Sources/Catalog/TrialTopic.swift`)

```swift
public enum TrialTopic: String, CaseIterable, Sendable, Hashable {
    case lunge, brust, blut, kopfNerven, herz, verdauung, haut, nierenUnterleib, knochenGelenke, augeOhr, allgemein
    public static func forTrial(_ trial: TrialEntry) -> TrialTopic
    public static func forICD(_ code: String) -> TrialTopic?      // nil = kein Organ (Allgemein-Block)
    public var accessibilityName: String                           // „Lunge“, „Brust“, …, „Allgemein“ (nur Tests/Debug; Bild ist dekorativ)
}
```
- Die Zeichnungen stehen in D6/D7 (`OrganPictogram`, `TrialHeaderScene`).
- Das Bild ist dekorativ und für VoiceOver ausgeblendet. Die Erkrankung steht im Titel.

### 9.2 Regel (deterministisch, gleiche Bereichslogik wie die Engine)

**1. Kandidaten aus `MatchingEngine.trialAreas(trial)`** (MatchingEngine.swift:168; Schnittmenge von `mesh_terms + mesh_ancestors` mit `EngineFn.meshAreas`, EngineFunctions.swift:611–620):

| MeSH-Bereich (exakter String) | Kandidat |
|---|---|
| Respiratory Tract Diseases | lunge |
| Cardiovascular Diseases | herz |
| Nervous System Diseases, Mental Disorders | kopfNerven |
| Hemic and Lymphatic Diseases | blut |
| Digestive System Diseases, Stomatognathic Diseases | verdauung |
| Urogenital Diseases, Female Urogenital Diseases and Pregnancy Complications, Male Urogenital Diseases | nierenUnterleib |
| Musculoskeletal Diseases | knochenGelenke |
| Eye Diseases, Otorhinolaryngologic Diseases | augeOhr |
| Neoplasms, Infections, Congenital…, Nutritional and Metabolic Diseases, Endocrine System Diseases, Immune System Diseases, Disorders of Environmental Origin, Wounds and Injuries, Chemically-Induced Disorders, Occupational Diseases | kein Kandidat |
| Skin and Connective Tissue Diseases | nur schwacher Hinweis (Schritt 4) |

**2. Brust:** Enthält ein Eintrag in `meshTerms` „Breast“ (Groß- und Kleinschreibung egal), ist `brust` ein Kandidat. Grund: Brust hängt in MeSH unter „Skin and Connective Tissue Diseases“.

**3. Entscheidung**
- genau ein Kandidat → dieses Topic
- mehrere Kandidaten → `allgemein` (kein falsches Organ bei Basket- oder Multiorgan-Studien)

**4. Keine Kandidaten**
- zuerst der **ICD-Rückfall:** Codes aus `rules.criteria` mit `type == "inclusion"`, `category == "primary_diagnosis"`, Bedingungen mit `kind == "condition"`, `negated != true`, `otherMalignancy != true`, jeweils `codes[].code`
- jeder Code → `forICD` (Tabelle 9.3); `nil` wird verworfen
- genau ein Topic → dieses, mehrere → `allgemein`
- danach: Skin-Hinweis vorhanden → `haut`
- sonst `allgemein`

### 9.3 ICD-10-GM-Blöcke (`forICD`; Vergleich über die ersten drei Zeichen)

| Block | Topic |
|---|---|
| C00–C26 | verdauung |
| C30–C39 | lunge |
| C40–C41 | knochenGelenke |
| C43–C44 | haut |
| C50 | brust |
| C51–C68 | nierenUnterleib |
| C69 | augeOhr |
| C70–C72 | kopfNerven |
| C81–C96 | blut |
| D50–D77 | blut |
| F, G | kopfNerven |
| H | augeOhr |
| I | herz |
| J | lunge |
| K | verdauung |
| L | haut |
| M | knochenGelenke |
| N, O | nierenUnterleib |
| übrige C, D00–D48, A, B, E, P, Q, R, S, T, Z | nil |

Dieselbe Tabelle nutzt „Mein Weg“ nicht für Anzeigen. Sie ist nur für Studien da. Grund: Ein Organ-Bild zur eigenen Diagnose brächte keinen Nutzen und wäre eine weitere Stelle, an der eine falsche Zuordnung auffällt.

### 9.4 Goldtabelle (Test `TrialTopicTests.goldTable`, alle 25 Studien des Snapshots)

| Topic | Studien |
|---|---|
| verdauung | NCT04108936, NCT05254171 |
| lunge | NCT04928846, NCT06119581, NCT06667076, NCT06767514; NCT05384626 (über ICD C34) |
| brust | NCT05633654, NCT06201234; NCT07413939 (keine MeSH-Daten, über ICD C50) |
| augeOhr | NCT05786196 |
| herz | NCT06128629, NCT06302777 |
| nierenUnterleib | NCT06142760 |
| allgemein | NCT06324357 (Brust + Verdauung), NCT06429176 (Lunge + Verdauung) |
| kopfNerven | NCT06351592, NCT06617884, NCT06877143, NCT07322003, NCT07412756 |
| blut | NCT06696183, NCT07220564, NCT07422480 |
| knochenGelenke | NCT07137598 |

- Der Test lädt die Studien aus `Tests/CatalogTests/Fixtures/release`.
- Weicht eine Studie ab, ist die Regel falsch umgesetzt. Die Tabelle wird nicht angepasst, außer eine Studie hat sich durch einen neuen Snapshot geändert (dann mit Begründung im Commit).

---

## 10 Leitplanken (`docs/ui-leitplanken.md`) → Umsetzung und Prüfung

| Z. | Leitplanke | Umsetzung im Plan | Prüfung (Abnahme) |
|---|---|---|---|
| 9 | Eine Frage pro Screen, große Karten, „Weiß nicht“ gleichwertig | 5.3, 5.4; `AnswerCard` minHeight 92; „Weiß nicht“ bzw. der Ausweg („Möchte ich nicht angeben“, „Keinen Ort angeben“, „Keine weiteren Erkrankungen“, „Keine Werte zur Hand“) als gleich große Karte; Options-ID-Konvention 5.3 (Ausweg immer `unknown`), Ausnahmen R1 | PathUITests (P2): jede Frage außer den Listen-Screens hat `answer.<id>.unknown`; `PathQuestionCatalogTests`: jede Einzelfrage hat eine Option `unknown`; Review |
| 10–11 | Fortschritt nur fürs Erledigen der Eingabe | `QuestionProgressBar`, `StationRow`, `ProgressCard` „n von 5 Stationen“; `StationDoneView` ohne Hinweis auf Ergebnisse; kein Notiz-Zähler (6.6); in „Bereit“ Haken nur für die Weg-Zeile, nie für gemerkte Studien (6.8) | Review: keine Fortschrittsanzeige in Entdecken/Studie/Unterseiten; `ReadyChecklistTests` (P3): Merkliste-Zeile hat nie `isDone` |
| 12–13 | Begleitfigur abstrakt, keine Autorität | `CompassCompanion` (D2), Sätze erklären nur, warum eine Angabe hilft | Review der Begleitsätze in 5.4 |
| 14 | Animation und Haptik abschaltbar | `Motion` + `gentleFeedback` (2.5): mit „Bewegung reduzieren“ keine Bewegung und keine Bestätigungs-Haptik; nur die Fehler-Haptik bleibt | `MotionTests` (P0, 12.1): `feedbackEnabled`, `standard`, `questionTransition`; Sichtprüfung 11.4 Nr. 5. Kein UI-Test (siehe 15, V9) |
| 15 | Merkliste, Fragen, Bereit-Checkliste | 6.7, 6.8 | DiscoverSavedUITests |
| 16–17 | Pro Screen eine Überschrift, höchstens ein kurzer Satz; Details hinter Tipp | Info-Sheets, „Mehr erfahren“, Kürzungen 6.9 | Screenshot-Review 12.3 |
| 21–22 | Keine Prozente, Scores, Sterne, Feiern; keine Sortierung nach Erfolgsaussicht | Fuß „n Kriterien offen“ (A1), keine Haptik bei Ergebnissen (2.5); Standard-Sortierung nach Entfernung (6.2, E1 Variante A), Erklärung immer per (i) | Modultest `CardReason`: kein „%“; `DiscoverOrderingTests`: Standard ist `.distance` |
| 23–24 | Keine Streaks, Erinnerungen, Countdowns, Ranglisten | keine Mitteilungen, kein Zeitbezug; Bereit-Checkliste ohne gespeicherte Haken (6.8) | `grep -r "UNUserNotificationCenter"` leer |
| 25–26 | Keine Belohnung für Preisgabe; nur sachlicher Nutzen | `ProgressCard`-Text „Je mehr Sie angeben, desto weniger bleibt offen.“; bewusst nicht bei Begleiterkrankungen (5.4) | Review |
| 27–28 | Keine Ampel; Status immer mit Text und Symbol | neutrale `SectionStatusSymbol`, `StatusChip`, `CriteriaTileSymbol` in ink (2.1 Regel 2, 2.4) | Kontrast- und Farbreview, Screenshots dunkel/hell |
| 29 | Keine Wirksamkeits- oder Werbesprache, kein Sponsor, kein Emoji | Textregeln 8.5 + `lint` mit `FORBIDDEN_PATTERNS` (Stamm-Regex); Sponsor nur gleich gewichtet in „Mehr erfahren“ | `studienfinder texts check`; benannte menschliche Durchsicht `backend/data/display/REVIEW.md` (P6, Release-Tor); Review |
| 30–31 | Keine realistische Medizin-Bildsprache; zugewandt | D5/D6 abstrakt, `blut` als Formen in Palettenfarben, ECOG ohne Leidende, `calendarCheck` statt `sunset` (3.3) | Review aller Illustrationen in der `IllustrationGallery` (3.2), Screenshots hell/dunkel (12.3) |
| 35–36 | „Eignung prüft nur das Studienzentrum“ ohne Tippen; Stand und KI höchstens einen Tipp entfernt | Volles `MandatoryNoticeBanner` (Titel + „Stand · Von KI aufbereitet“) auf Entdecken, Studie, Merkliste, DoctorQuestionsView und allen Studien-Unterseiten, keine Kompaktvariante (Regel 6.0); Sheet 6.1 | SmokeTests (Pflichthinweis im Detail); `TrialUITests.mandatoryNoticeOnEverySubpage` (P4) und `DiscoverSavedUITests.mandatoryNoticeOnSavedScreens` (P3), 12.2 |
| 37 | Statusnamen bleiben | `Wording.Status.*` unverändert, `SectionHeader`, `StatusChip`; Onboarding nennt den Statusnamen wörtlich (4.2) | `ResultSectionTitleTests` (P0, 12.1): Titel = `Wording.Status.*` |
| 38 | Beispiel überall FIKTIV, kein Versand | `exampleProfileMarker(model.showsFictionalMarker)` auf jedem Screen mit Profil- oder Studieninhalt (Grundregel 4.5), auch bei der DEBUG-Fixture (4.8); kein Kontakt-Einstieg, Teilen gesperrt | `ExampleModeUITests.fictionalMarkerEverywhere` (PI, 12.2); TrialUITests, DiscoverSavedUITests im Beispielmodus |
| 39 | Originaltext erreichbar | Studie → „Originaltext“; Kriterium → Originaltext sichtbar | TrialUITests `trial.originalText` |
| 43 | Kontrast AA, Dynamic Type, 44 pt | 2.1 Kontrasttabellen, 2.2, 2.3 `MinHeight` | `PaletteContrastTests` (12.1), Screenshots AX5, Accessibility Inspector |
| 44–45 | Illustrationen dekorativ, Information nie nur im Bild | alle Szenen `accessibilityHidden`, Piktogramme in Karten neben Text | Review VoiceOver-Durchgang (11.4) |
| 46 | Ansprache „Sie“ | alle Texte im Plan | Review |

---

## 11 Barrierefreiheit

### 11.1 Grundregeln (alle Pakete)

**Schrift und Größe**
- Nur `Typo`-Stile (Text-Styles). Keine festen Schriftgrößen und keine Höhe, die Text abschneidet.
- `.lineLimit(nil)` außer beim Kurzgrund (3 Zeilen; der volle Text steht in der Studie).

**Bedienung**
- Tippflächen ≥ 44×44 (`MinHeight.tap`). `RoundIconButton` und Info-Symbole sind echte Buttons mit Label; `PlaceLine` mit Aktion hat minHeight 44 und `contentShape` (2.4).
- `RoundIconButton` in Werkzeugleisten unterstützt den Large Content Viewer (`accessibilityShowsLargeContentViewer`), weil die Leiste nicht mit Dynamic Type wächst.
- `TextLinkButtonStyle` zeigt bei „Tastenformen“ (`accessibilityShowButtonShapes`) einen Rahmen bzw. eine Unterstreichung.
- Datumseingaben ohne Rad: `.compact` bzw. Menü-Picker (5.3), weil das Rad bei eingeschränkter Feinmotorik (ALS) schwer bedienbar ist.

**VoiceOver**
- Jede Komponente hat ein festgelegtes VoiceOver-Verhalten (2.4).
- Karten sind **ein** Element (Link) mit zusammengesetztem Label. Der Merken-Knopf ist ein eigenes Element.
- Überschriften (`.isHeader`): Screen-Titel, Fragetitel, Abschnittsköpfe, Kacheln-Überschrift, „Im Profil ergänzen“/„Als Notiz beantworten“.
- Auswahlzustand über `.isSelected`, nie nur über Farbe oder Symbol (`AnswerCard`, `TriStateRow`, `RoundIconButton`, Tabs).
- Fortschritt: `QuestionProgressBar` ist ein Element mit Label „Station Befunde, Frage 3 von 14“ und `accessibilityValue`.
- Nach „Weiter“ geht der Fokus auf den Begleitsatz der neuen Frage (`@AccessibilityFocusState`, 5.3); danach liest VoiceOver Fragetitel, Hinweis und Antworten in dieser Reihenfolge. Nach einem Speicherfehler geht er auf das Alert (System).

**Bewegung**
- Mit `accessibilityReduceMotion` werden Übergänge zu Überblendungen, es gibt keine Pfad-Animation und kein Federn (2.5).
- Bestätigungs-Haptik (`.selection`, `.impact`, `.success`) ist mit „Bewegung reduzieren“ aus (`gentleFeedback`, 2.5; Leitplanken Z. 14). Nur die Fehler-Haptik bleibt. Zusätzlich folgt alle Haptik der Systemeinstellung.

**Farbe und Kontrast**
- `colorSchemeContrast == .increased`: `border` → `strokeInk`, `inkSecondary` → `ink`. Das zentrale Mapping liegt in `Palette` (P0) über `@Environment(\.colorSchemeContrast)` in `cardStyle`/`sfCard` und den Komponenten.
- Transparenz reduzieren: Keine eigenen Materialien. Die Tab-Leiste regelt das System.

**Sprache:** Englische Registertexte immer mit `Text(registryEnglish:)` (Sprachattribut en-US für VoiceOver).

**Querformat**
- Inhalte in `readableContentWidth()` (bestehend).
- Szenen nach Höhe gedeckelt (D1 40 %, D7 25 %).
- Die untere Leiste bleibt am unteren Rand. Im Querformat (`verticalSizeClass == .compact`) bei AX-Größen wandert sie ans Ende des Scrollinhalts (`ActionBarScrollView`, 2.4), damit sie den Inhalt nicht verdeckt.

**iPhone Duo (zwei Displays):** Keine feste Breite und keine Annahme über das Seitenverhältnis. Alle Layouts reagieren auf `horizontalSizeClass`/Breite. PI prüft die Zustände geschlossen/halb offen/offen im Simulator, falls verfügbar.

### 11.2 Umbruchregeln ab AX-Größen (`dynamicTypeSize.isAccessibilitySize`)

| Komponente | Normal | ab AX1 |
|---|---|---|
| `AnswerCard` | HStack: Piktogramm 68 · Text · Radio | VStack: Piktogramm (Deckel 96) oben links, darunter Text; Radio oben rechts überlagert |
| `TriStateRow` | drei Knöpfe nebeneinander | untereinander (`ViewThatFits`) |
| `ExampleProfileMarker` | „{Person} – keine echten Patientendaten“ | Kurzform „FIKTIV · Frau A.“; VoiceOver weiter voller Text |
| `StationRow` | Pfadspalte 88 + Text | Pfadspalte 56 (Icon 48), Text mehrzeilig; Statuszeile unter den Titel |
| `ProgressCard` | Text links, Szene rechts | nur Text, volle Breite |
| `CriteriaTiles` | 3 Spalten | VStack, Kachel als Zeile (Symbol · Zahl · Label) |
| `TrialCard` | Fuß: Text links, Ort rechts | Fuß zweizeilig: Text, darunter Ort |
| `SectionHeader` | eine Zeile | Titel umbrechend, Badge hinter dem Titel im Fluss |
| `bottomActionBar` / `ActionBarScrollView` | HStack | VStack, volle Breite; im Querformat am Ende des Scrollinhalts |
| `StatusChip` + `PlaceLine` (Studie) | eine Zeile | untereinander |
| `CompanionBubble` | Figur 54 + Blase | Figur ausgeblendet, nur Blase |
| `InfoChip`-Reihe | `FlowLayout` | `FlowLayout` (bricht von selbst) |
| Szenen D1, D3, D7, D12, D15, D16 | sichtbar | ausgeblendet bzw. Höhe ≤ 72 (D7) |
| Onboarding-Seiten | fester Aufbau | ScrollView; Knöpfe in `bottomActionBar` |

### 11.3 VoiceOver-Labels (Beispiele, verbindlich im Muster)

| Element | Label | Wert/Hinweis |
|---|---|---|
| `StationRow` (aktuell) | „Station Erkrankung“ | Wert „Sie sind hier, noch 3 Fragen“; Hinweis „Öffnet den Steckbrief“ (gilt so auch für 2.4) |
| `StationRow` (gesperrt) | „Station Befunde“ | Wert „Offen, zuerst Erkrankung angeben“ (= Statuszeile aus 5.1) |
| `StationRow` (erledigt) | „Station Über Sie“ | Wert „Erledigt“ |
| `AnswerCard` | „{Titel}. {Unterzeile}“ | Trait `.isSelected`; Hinweis bei `.multiple`: „Mehrfachauswahl“ |
| `TrialCard` | `model.accessibilityText` (ein `Text`; der Titel beim englischen Rückfall als `Text(registryEnglish:)`), z. B. „Amivantamab-Kombinationen bei EGFR-Lungenkrebs. COPERNICUS. Möglicherweise passend. 6 Kriterien offen. Stuttgart, ca. 288 km. Kurztext von KI erstellt.“ | Trait `.isLink` |
| Merken | „COPERNICUS merken“ / „COPERNICUS von der Merkliste entfernen“ | `.isSelected` |
| Kachel | „6 Kriterien offen“ | Hinweis „Zeigt diese Kriterien“ |
| `StatusChip` | „Status: Möglicherweise passend“ | – |
| `SectionHeader` | „Möglicherweise passend, 3 Studien“ | Trait `.isHeader`; (i) eigenes Element „Erklärung zu Möglicherweise passend“ |
| `ListRowLabel` mit Zahl | „Können Sie beantworten, 2 Kriterien“ | Trait `.isButton` |
| `TriStateRow` | Container mit der Frage als Label; Knöpfe nur „Ja“, „Nein“, „Weiß nicht“ | `.isSelected`; Hinweis „Erneut tippen entfernt die Notiz“ |
| „Fürs Arztgespräch merken“ (Studie) | „Fürs Arztgespräch merken“ / „Gemerkt“ | `.isSelected`; Hinweis „Erneut tippen entfernt die Studie von der Merkliste“ |
| `ExampleProfileMarker` / `FictionalBadge` | „Fiktives Beispielprofil – keine echten Patientendaten. Frau A., 61, Lungenkrebs“ (Fixture: „Testdaten – keine echten Patientendaten“) | – |
| `MandatoryNoticeBanner` | „Die Eignung prüft nur das Studienzentrum. Stand: 04.12.2026 · Von KI aufbereitet – maßgeblich ist der Originaltext“ | Hinweis „Öffnet weitere Hinweise“ |

### 11.4 Abnahme Barrierefreiheit (PI)

1. Accessibility Inspector (Audit) auf allen Screens der Screenshot-Liste **einschließlich der Audit-Ergänzung 20–43 und 46** ohne Befund der Kategorien Kontrast, Tippfläche, abgeschnittener Text. Zusätzlich `XCUIApplication().performAccessibilityAudit()` in `ScreenshotTests` je Screen (Xcode 15+, `TEST_RUNNER_SF_A11Y_AUDIT=1`), Befunde als Testfehler. Die Galerie 44/45 ist kein App-Screen und wird nicht auditiert.
   - **Ausnahmen** (Review „barrierefreiheit-audit-ungefiltert“; der Handler gibt immer `true` zurück, gezählt wird nur, was keine Ausnahme ist; jede Ausnahme steht mit `A11Y-AUDIT-IGNORED` und Grund im Log):
     1. Kontrast oder „Text clipped“ an einem Inhaltselement, dessen Rahmen die tatsächliche Tab-Leiste (`app.tabBars.firstMatch.frame`) oder die untere Leiste (ID `actionBar`, BottomActionBar.swift) schneidet oder nicht ganz in `app.windows.firstMatch.frame` liegt. Die Zonen sind nicht nach oben erweitert; die Elemente der Leisten selbst (Tabs, Knöpfe) zählen.
     2. „Dynamic Type partially unsupported“ an Elementen in `app.navigationBars` und am „Fertig“ der Sheets (IDs `*.done`).
     3. **Fokus-Abschnitte statt großzügiger Zonen:** Abschnitte, die am Ort des Bildes an oder unter einer Leiste stehen (07/08/15: Kacheln, „Können Sie beantworten“, „Klärt das Studienzentrum“, „Mehr erfahren“; 09: „Liste teilen oder drucken“), scrollt der Test nach dem Bild mit `reveal()` in die Bildschirmmitte und prüft ihren Kontrast dort in einem eigenen Durchgang. Gezählt wird darin nur die Zeile des Abschnitts (der Rest ist im ersten Durchgang geprüft), und Kontrastbefunde des ersten Durchgangs in dieser Zeile gelten als ersetzt. Der Fokus-Durchgang prüft nur Kontrast: Die übrigen Audit-Teile setzen die Scroll-Ansicht nach oben zurück, Rahmen und gemessenes Bild passen dann nicht mehr zusammen.
     4. **Benannte Messartefakte** (Korrekturrunde nach der Schlussprüfung, `namedException(for:screen:image:)` in ScreenshotTests): je Prüfung, Element und Grund, so eng wie möglich gefasst. Kontrast-Ausnahmen gelten nur, wenn eine Pixelmessung im Bild des Durchgangs (hellstes gegen dunkelstes Pixel im Elementrahmen, WCAG-Formel) mindestens 4,5:1 ergibt; sonst zählt der Befund.
        - Kontrast an „FIKTIV“ (`FictionalBadge`, ink auf page, rechnerisch 13,9:1; 16 Screens).
        - Kontrast am Fließtext des Onboardings 01–03 (inkSecondary auf page, rechnerisch 7,1:1).
        - Kontrast an der Antwortkarte „Weiß nicht“ (05, 46; ein Element samt Piktogramm): Unter 3:1 liegen nur die Zeilen des dekorativen Dokument-Piktogramms (`Palette.Illustration.docLine`, 2,1:1, für VoiceOver verborgen). Die Pixelmessung gilt hier nur der Textfläche rechts vom Piktogramm (Text ink auf card, 14,8:1).
        - „Dynamic Type partially unsupported“ an Systemtextstilen ohne Begrenzung (keine `dynamicTypeSize`-Klammer, kein `minimumScaleFactor`): Kartenfuß „N Kriterien offen“, „Ort · ca. N km“ und Kurzgrund „Ausschlusskriterium trifft …“ (Typo.meta, wächst sichtbar in 17-entdecken-ax5), Abschnittskopf „Fürs Arztgespräch“ (09), Knopf „Hinweise ausblenden“ (41–43).
        - „Text clipped“ und „Dynamic Type partially unsupported“ an den Zeilen der Liste im Pflichthinweis-Sheet (24, mittlere Höhe; Typo.body mit vertikalem `fixedSize`, die Liste scrollt) und „Text clipped“ am Systemknopf „Fertig“ der Sheet-Leiste (`notice.done`); der Text steht im Bild vollständig.
     - **Stand Korrekturrunde** (Simulator iPhone 17 Pro, iOS 26.5): 45 von 46 auditierten Screens ohne Befund. Behoben statt ausgenommen: „Element has no description“ am Verlauf über den Onboarding-Knöpfen (jetzt ein `Canvas`), „Hit area is too small“ auf 01–03 (Seitenpunkte: VoiceOver-Rahmen 44 pt hoch, Layout unverändert), „Text clipped“ an „Ort · Entfernung“ (keine Zeilengrenze mehr in `PlaceLine`), Kontrast an „Ihr Weg beginnt hier“ (37, Titel inline). Offen: 24 meldet einmal „Text clipped“ ohne Element; ohne Element lässt sich der Befund keiner Ausnahme zuordnen, er zählt.
     - Beobachtung: Auf einem frisch angelegten Simulator kamen Kontrastbefunde zeitweise ohne Element (auch mit dem Stand vor der Korrekturrunde); nach einem Neustart des Simulators wieder mit Element. Ein roter Lauf mit vielen „Contrast failed – ohne Element“ ist deshalb erst nach einem Neustart des Simulators zu bewerten.
   - Nicht übernommen: eine Ausnahme für „Text clipped“ am Kurzgrund der Karten. Sie war für die frühere Begrenzung auf drei Zeilen gedacht; seit „UI-Weg Korrektur: Design-System“ hat der Kurzgrund keine Zeilengrenze mehr, ein abgeschnittener Kurzgrund wäre also ein echter Befund.
   - Ein echter Befund darf nie unter eine Ausnahme fallen, z. B. die gesperrten Formularzeilen auf 23-detail-editor (1,84:1, Follow-up 14.3 Nr. 8).
2. VoiceOver-Durchgang: Onboarding → Weg starten → 3 Fragen (Fokus landet auf dem Begleitsatz) → Später weiter → Steckbrief → Entdecken → Studie → „Fürs Arztgespräch merken“ → Können Sie beantworten (Notiz setzen und entfernen) → Merkliste → Fragen fürs Arztgespräch → Teilen-Hinweis. Englischer Rückfalltitel wird englisch vorgelesen.
3. AX5-Screenshots 16–18 ohne abgeschnittenen Text und ohne überlappende Elemente; FIKTIV-Leiste in der Kurzform.
4. Querformat-Screenshot 19; die untere Leiste steht bei AX im Querformat am Ende des Inhalts.
5. „Bewegung reduzieren“ an: keine Bewegungsanimation und keine Bestätigungs-Haptik (Sichtprüfung am Gerät; `MotionTests` decken die Entscheidung ab).
6. Manuell: Import mit Code-Eingabe (Einstellungen) mit Accessibility Inspector und VoiceOver.

---

## 12 Tests

### 12.1 Modultests

**Neues Testziel `StudienfinderTests`** (Unit-Test-Bundle, Host-App Studienfinder)
- P0 legt es in `project.pbxproj` an: synchronisierter Ordner `ios/StudienfinderTests/`, Swift Testing (`import Testing`), `@testable import Studienfinder`.
  - Build-Einstellungen des Testziels: `TEST_HOST = $(BUILT_PRODUCTS_DIR)/Studienfinder.app/$(BUNDLE_EXECUTABLE_FOLDER_PATH)/Studienfinder`, `BUNDLE_LOADER = $(TEST_HOST)`.
  - Im Schema „Studienfinder“ unter Test als **Testable** eingetragen (heute steht dort nur StudienfinderUITests).
- **Host-App im Testlauf:** Ein Unit-Bundle mit Host-App startet die echte App; ohne Vorkehrung liefe `AppModel.forCurrentLaunch()` mit KeychainKeyStore und echtem Speicher (AppModel.swift:184–185) und `.task { await model.start() }`. Deshalb erkennt `StudienfinderApp` (P0) unter `#if DEBUG` den Testlauf über `ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil`, nutzt dann einen temporären Speicher und überspringt `start()` (4.7).
- **AppModel in Tests:** über `AppModel.makeForTesting(...)` (4.7), das den vorhandenen Init AppModel.swift:167–180 mit injizierten Stores aufruft, z. B. `ProfileStore(directory: tmp, keyStore: InMemoryKeyStore())`.
- Jedes Paket legt seine Dateien in einen eigenen Unterordner. Wegen der synchronisierten Ordner ist dafür keine pbxproj-Änderung nötig.

| Paket | Ordner / Datei | Inhalt |
|---|---|---|
| P0 | `StudienfinderTests/App/AppModelFlowTests.swift` | `recordAnswer` (eine Schreiboperation, `rematch` nur bei Profiländerung, Abbruch im Beispiel; `invalidating` entfernt IDs aus `answeredQuestionIDs` und `gateAnswers`, bevor die neue ID markiert wird), `pauseQuestionFlow`, `toggleSaved`/`removeSaved`, `setSelfAssessmentNote`, Profilwechsel leert und setzt `pathRequest`, `pendingTrialRoute`, `isSettingsPresented` zurück (`useExample`, `startOwnProfile`, `deleteAllData`; bei `importProfile` nur `pathRequest` und `pendingTrialRoute`, 4.7), `selectedTab` nach `deleteAllData` = `.path`, `examplePersonLine` („Frau A., 61, Lungenkrebs“ zum 05.12.2026), `currentExample` über die ID (übersteht ein geändertes Beispiel-JSON), `hasPrimaryDisease` (primär + nicht widerlegt; nur Bluthochdruck ohne Grunderkrankung → false), `showsFictionalMarker` (Beispiel oder Fixture) |
| P0 | `StudienfinderTests/App/LaunchArgumentTests.swift` | Parsen der neuen Argumente inkl. Aliase `results`/`profile`, `-uiTestingCatalogState`, `-uiTestingGallery`, `-uiTestingLocked` |
| P0 | `StudienfinderTests/DesignSystem/PaletteContrastTests.swift` | WCAG-Kontrast aller Text-Paare aus 2.1 ≥ 4,5:1 und Nicht-Text-Paare ≥ 3:1, hell und dunkel, aus den Hex-Werten berechnet; ausdrücklich `inkOnLight`/`strokeOnLight` auf sun, sunHalo, paper, cloud in **beiden** Modi |
| P0 | `StudienfinderTests/DesignSystem/SVGPathTests.swift` | Befehle M/L/H/V/C/S/Q/T/A/Z absolut und relativ, Bogen-Umrechnung, ungültige Eingabe → leerer Pfad |
| P0 | `StudienfinderTests/DesignSystem/MotionTests.swift` | `Motion.feedbackEnabled` (Fehler immer, Bestätigung nur ohne Reduce Motion), `standard(true) == nil`, `questionTransition(true)` ist Überblendung |
| P0 | `StudienfinderTests/DesignSystem/PlaceLineTextTests.swift` | `PlaceLine.text(trial:match:)`: COPERNICUS/P1 „Stuttgart · ca. 288 km“; ohne Wohnort „{n} Zentren in Deutschland“, Singular „1 Zentrum …“; ohne Zentrum „Kein rekrutierendes Zentrum in Deutschland“; `match == nil` |
| P0 | `StudienfinderTests/DesignSystem/ResultSectionTitleTests.swift` | Titel von `ResultSection` = `Wording.Status.*` (Leitplanken Z. 37); neutrale Symbole; `Wording.Status.unlikelyExplanation` nennt die Grunderkrankung |
| P0 | `StudienfinderTests/DesignSystem/WordingTests.swift` | `deleteAllMessage`, `deleteAllFooter`, `importReplaceWarning`, `StartOwnProfile.message` nennen Merkliste und Notizen (7.3); Onboarding-Texte enthalten „Wahrscheinlich nicht passend“ wörtlich und „Profil exportieren“ |
| P0 | AppKit `ProfileStoreTests`, `TrialDisplayTests`, `TrialTopicTests`; Core `ModelTests` | 7.4, 8.4, 9.4 |
| P2 | `StudienfinderTests/Path/PathQuestionCatalogTests.swift` | Anwendbarkeit und Anzahl je Station für P1/P2/P3 und für Mann/Frau (Tabelle 5.4); jede Einzelfrage außer den Listen-Screens hat eine Option mit ID `unknown` (Konvention 5.3); `disease.onset` gilt nicht bei `diseaseKind == nil`; `diseaseDependentIDs` enthält genau die Liste aus 5.4 |
| P2 | `StudienfinderTests/Path/PathAnswerWriteTests.swift` | Tabellengetrieben: je Frage und Karte → erwartete Profiländerung; „Weiß nicht“ entfernt nur bei aktiver Wahl; R17 (unveränderter Entwurf ändert nichts) für alle genutzten Entwürfe, ausdrücklich `findings.alsfrs` mit gespeichertem Datum „2026-10-17“ (bleibt unverändert, solange Monat und Jahr nicht geändert werden); Mischstände erkannt (R6); NSCLC „steht nicht drin“ → `non_small_cell_carcinoma_nos`; **Erkrankungswechsel** Lunge → ALS mit gespeichertem Diagnosedatum: `onsetDate` und `status` leer, Metastasen-Orte (C79.x) und Hirnmetastasen-Angabe entfernt, Biomarker und Behandlungen bleiben, `diseaseDependentIDs` aus `answeredQuestionIDs` entfernt; `kind == nil` → keine onset-Frage, kein stiller Verlust |
| P2 | `StudienfinderTests/Path/PathProgressTests.swift` | beantwortet = ID **oder** Wert; Sperre ohne Grunderkrankung (`hasPrimaryDisease`); Station 2 erst mit Grunderkrankung erledigt; nach „Weiß nicht“ bei `disease.primary` zählt die Frage weiter als offen (`remaining ≥ 1`, `.resume` → `disease.primary`); „Alle Stationen erledigt“ nur bei `completedCount == 5`; `.resume`-Ziel |
| P2 | `StudienfinderTests/Path/PathQuestionMapTests.swift` | Goldtabelle: alle `missing`-Texte der Engine für P1–P3 über die 25 Studien → erwartete Frage-ID oder nil (Rückfall Editor); „Details zu …“ → nil, vor allen anderen Regeln |
| P2 | `StudienfinderTests/Path/CompletenessDraftTests.swift` | getrennte Schalter, `apply` schreibt nur Geändertes; Vorauswahl nur bei gespeichertem `true` |
| P3 | `StudienfinderTests/Discover/TrialCardModelTests.swift` | Fuß-Varianten, Ort über `PlaceLine.text`, kein „%“, kein „Punkte“; `match == nil` → `section == nil`, `.evaluating`, kein Ort; `accessibilityText` enthält die Kennung und bei `isAIText` „Kurztext von KI erstellt“ |
| P3 | `StudienfinderTests/Discover/CardReasonTests.swift` | jede Zeile aus 6.3 in `.you` und `.me`; kein „Ausschluss laut“; kein „Ihren“ in `.me` |
| P3 | `StudienfinderTests/Discover/DiscoverOrderingTests.swift` | Standard `DiscoverOrdering.current == .distance`; `.distance` sortiert, ohne km zuletzt, ohne Wohnort alphabetisch; `.engineRank` = Reihenfolge von `model.sections` |
| P3 | `StudienfinderTests/Saved/SavedListComposerTests.swift` | Standardtext ohne Einordnung, Kurzgrund, Entfernung, Notizen und ohne Diagnose-, Orts- oder Biomarkerwert des Profils; mit Opt-in bei jeder unlikely/otherArea-Studie Einordnung **mit** Grund in Ich-Form; `match == nil` ohne Einordnung; nicht mehr vorhandene Studie; kein Kontakt- oder Profiltext |
| P3 | `StudienfinderTests/Ready/ReadyChecklistTests.swift` | Weg-Zeile `isDone` nur bei 5 Stationen; Merkliste-Zeile nie `isDone`; Fragen- und Teilen-Zeile nur bei k > 0 |
| P4 | `StudienfinderTests/Trial/TrialCriteriaSplitTests.swift` | P1: COPERNICUS 2/4, HARMONi-7 9/3, ELEMENT 18/7; `answerableCount + centerCount == count(.unknown)`; Kriterium mit `.missingInfo` **und** Frage steht in beiden Listen und zählt einmal; Notizen ändern die Zahlen nicht |
| P4 | `StudienfinderTests/Trial/DecisiveTextTests.swift` | `decisiveText` liefert die Wortlaute aus 6.3 (`.you`) – Vergleich mit Literalen, nicht mit `CardReason` (P3), damit P4 ohne P3 grün wird; Kohorte: ID-Auflösung, `descriptionDe` leer → englisches Label |
| P4 | AppKit `Tests/ContactComposerTests/DisplayTextsNotInDraftTests.swift` (neu; die bestehende ContactComposerTests.swift bleibt unberührt) | Vorlage und Betreff enthalten weder `shortTitleDe` noch `oneLinerDe` (Studie mit `display_texts`) |
| P5 | `backend/tests/test_display_texts.py`, `test_publish.py` | 8.3 |

**Bestehende Suiten bleiben grün:**
- `swift test` in StudienfinderKit (inkl. Konformität und Python-Parität) und StudienfinderAppKit
- `uv run --offline pytest` im Backend

### 12.2 UI-Tests (`StudienfinderUITests/`)

**Gemeinsame Hilfen** `UITestSupport.swift` (P0, danach eingefroren):
- `launch(_ args: [String]) -> XCUIApplication`
- `element(_ id:, in:)`, `scrollUntilExists`, `scrollUntilHittable`, `scrollBack`
- `completeOnboarding(in:exampleID:)`: tippt `onboarding.next`, bis `onboarding.confirm` erscheint (höchstens 6×), damit sie mit dem alten und dem neuen Onboarding funktioniert
- `attachScreenshot(named:)`

| Datei | Paket | Tests |
|---|---|---|
| `SmokeTests.swift` | P0 (umgestellt) | (1) Onboarding mit Beispiel → `results.list`, `banner.exampleProfile`, `results.section.possible`/`unlikely` → `results.row` → `trialDetail.view` mit Pflichthinweis (Prädikat über `app.descendants(matching: .any)`, Label enthält „Die Eignung prüft nur das Studienzentrum“) → zurück über `app.navigationBars.buttons.element(boundBy: 0)`, also ohne Titel „Studiendetail“. (2) Eigenes Profil → `path.view` und `toolbar.settings` → `settings.done`/`settings.deleteAll`. Der Kontakt-Test (heute SmokeTests.swift:52–72) zieht nach `TrialUITests` (P4), weil P4 den Einstieg entfernt |
| `OnboardingUITests.swift` | P1 | 3 Seiten mit `PageDots`; „Erst ein fiktives Beispiel ansehen“ → Seite 3 mit P1 vorausgewählt → Entdecken; „Los geht’s“ → Seite 3 mit eigenem Profil → Mein Weg mit `path.continue` „Weg starten“ (liefert schon der P0-Platzhalter, 5.1; P1 hängt also nicht von P2 ab); `settings.switchExample` im Beispiel |
| `InfoSettingsUITests.swift` (neu) | P1 | tippt jede Zeile aus dem Inventar 4.10 an (`info.methodology`, `info.aboutData`, `info.licenses`, `info.imprint`, `info.privacy`, `info.reportProblem` nur auf Existenz, `info.settings` → `settings.done`) und prüft in den Einstellungen alle IDs aus 4.10 |
| `PathUITests.swift` | P2 | eigenes Profil: Weg starten → `answer.about.birth.unknown` („Möchte ich nicht angeben“) → `about.sex` „Weiblich“ → `question.later` → Mein Weg zeigt „Weiter bei Über Sie“ → fortsetzen landet auf `about.pregnancy`; Wischen schließt das Sheet und „Mein Weg“ setzt an derselben Frage fort (R12, 5.3); `-uiTestingQuestion findings.metastatic` mit Fixture: „Ja“ vorausgewählt; jede Einzelfrage des Wegs zeigt `answer.<id>.unknown` (Schleife über die angezeigten Fragen); Steckbrief → Einzelfrage → schließt nach „Fertig“; Beispiel: `path.continue` ist `profile.startOwnProfile`, kein Sheet |
| `DiscoverSavedUITests.swift` | P3 | `trialCard.save.NCT06667076` → Tab Merkliste zeigt `saved.card.NCT06667076`; Beispiel: `saved.share` deaktiviert; `-uiTestingOwnFixture`: Teilen zeigt den Hinweis „Der Text verlässt die App“ und den Schalter `saved.share.personal` aus; leere Merkliste zeigt `saved.empty`; `path.goal` → `ready.view` (Platzhalter von P0, 5.1; P3 hängt also nicht von P2 ab); **`mandatoryNoticeOnSavedScreens`:** `notice.mandatory` auf `results.list`, `saved.list`, `doctorQuestions.view` |
| `TrialUITests.swift` | P4 | Beispiel + `-uiTestingTrial NCT06667076`: Kacheln `trial.tile.*`, kein `trial.contact`, kein „Anfrage an dieses Zentrum“ unter `trial.sites`; `trial.answerable` → Notiz „Ja“ setzen → Knopf meldet `.isSelected`, Zahl in der Studie unverändert, erneutes Tippen entfernt die Notiz; `trial.originalText` → `originalText.view`; Fixture als eigenes Profil: `trial.save` wechselt zu „Gemerkt“, `trial.contact` → `contactPicker.view` → `contactPicker.general` → ContactView mit sichtbarem Datenschutzhinweis; **`mandatoryNoticeOnEverySubpage`:** Schleife über `trialDetail.view`, `trialMore.view`, `criteria.view`, `criterion.view`, `answerable.view`, `centerClarifies.view`, `sites.view`, `contactPicker.view`, `contact.view`, `originalText.view` – je Seite `notice.mandatory` vorhanden. P4 vergibt die IDs `sites.view` und `contact.view` neu (heute ohne View-ID) |
| `ExampleModeUITests.swift` (neu) | PI | **`fictionalMarkerEverywhere`:** im Beispielmodus alle vier Tabs und jede Unterseite (Steckbrief, Alle Angaben, ein Detail-Editor, Studie und alle Unterseiten aus `mandatoryNoticeOnEverySubpage`, Merkliste, Fragen fürs Arztgespräch, Bereit) – je Screen genau ein `banner.exampleProfile`; dasselbe mit `-uiTestingOwnFixture` (Fixture-Text). PI, weil der Test Screens aus P2, P3 und P4 abläuft |
| `ScreenshotTests.swift` | PI | 12.3 |

**Launch-Argumente** für alle Tests: 4.8 (immer `-uiTesting`, damit Speicher und App-Sperre isoliert sind).

### 12.3 Screenshot-Liste (`ScreenshotTests`, PI; Ablage `docs/screenshots/ui-weg/`)

| Nr | Name | Launch-Argumente (zusätzlich zu `-uiTesting`) | Aktion |
|---|---|---|---|
| 01 | `01-start` | `-uiTestingOnboardingPage 1` | – |
| 02 | `02-onboarding-wissen` | `-uiTestingOnboardingPage 2` | – |
| 03 | `03-onboarding-daten` | `-uiTestingOnboardingPage 3` | – |
| 04 | `04-mein-weg` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingTab weg` | – |
| 05 | `05-frage` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingQuestion disease.course` | – (Frage mit offener Folgefrage: „Frage 4 von 7“, Knopf „Weiter“; Korrekturrunde, vorher `findings.metastatic` mit „Fertig“) |
| 06 | `06-entdecken` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab entdecken` | – |
| 07 | `07-studie` | `-uiTestingExample P1-nsclc-egfr -uiTestingTrial NCT06667076` | – |
| 08 | `08-studie-eigenes-profil` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingTrial NCT06667076` | – |
| 09 | `09-merkliste` | `-uiTestingExample P1-nsclc-egfr -uiTestingSaved NCT06667076,NCT06767514 -uiTestingTab merkliste` | – |
| 10 | `10-bereit` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingSaved NCT06667076 -uiTestingTab weg` | `path.goal` tippen |
| 11 | `11-einstellungen` | `-uiTestingExample P1-nsclc-egfr -uiTestingSettings` | – |
| 12 | `12-info` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab info` | – |
| 13–15 | `13-mein-weg-dunkel`, `14-entdecken-dunkel`, `15-studie-dunkel` | wie 04/06/07 + `-uiTestingAppearance dark` | – |
| 16–18 | `16-frage-ax5`, `17-entdecken-ax5`, `18-studie-ax5` | wie 05/06/07 + `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL` | – |
| 19 | `19-entdecken-quer` | wie 06 | `XCUIDevice.shared.orientation = .landscapeLeft` |

**Audit-Ergänzung** (Screens, die 11.4 sonst nicht erreicht; Ablage `docs/screenshots/ui-weg/audit/`, nicht für Store/BfArM ausgewählt):

| Nr | Name | Launch-Argumente (zusätzlich zu `-uiTesting`) | Aktion |
|---|---|---|---|
| 20 | `20-steckbrief` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab weg` | Station „Erkrankung“ tippen |
| 21 | `21-station-erledigt` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingQuestion home.place` | „Station abschließen“ → `StationDoneView` |
| 22 | `22-alle-angaben` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab weg` | „Alle Angaben“ |
| 23 | `23-detail-editor` | wie 22 | Abschnitt „Erkrankung“ öffnen |
| 24 | `24-pflichthinweis` | wie 06 | `notice.mandatory` tippen |
| 25 | `25-originaltext` | wie 07 | `trial.originalText` |
| 26 | `26-kriterien` | wie 07 | `trial.tile.met` |
| 27 | `27-kriterium` | wie 26 | erste Zeile |
| 28 | `28-koennen-sie-beantworten` | wie 07 | `trial.answerable` |
| 29 | `29-klaert-zentrum` | wie 07 | `trial.centerClarifies` |
| 30 | `30-mehr-erfahren` | wie 07 | `trial.more` |
| 31 | `31-zentren` | wie 08 | `trial.sites` |
| 32 | `32-kontakt-auswahl` | wie 08 | `trial.contact` |
| 33 | `33-kontakt-vorlage` | wie 08 | `trial.contact` → `contactPicker.general` |
| 34 | `34-fragen-arztgespraech` | wie 09 | `saved.questions` |
| 35 | `35-teilen` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingSaved NCT06667076 -uiTestingTab merkliste` | `saved.share` |
| 36 | `36-merkliste-leer` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab merkliste` | – |
| 37 | `37-entdecken-ohne-erkrankung` | `-StudienfinderResetData` | Onboarding „Los geht’s“ → „Ich habe verstanden“ → Tab Entdecken (`discover.empty`) |
| 38 | `38-sperrbildschirm` | `-uiTestingLocked` | – |
| 39–40 | `39-status-disabled`, `40-status-failed` | `-uiTestingCatalogState disabled` bzw. `failed` | – |
| 41–43 | `41-banner-abgelaufen`, `42-banner-unvollstaendig`, `43-banner-eingeschraenkt` | `-uiTestingExample P1-nsclc-egfr -uiTestingTab entdecken -uiTestingCatalogState expired` bzw. `incomplete`/`degraded` | – |
| 46 | `46-einzelfrage` | `-uiTestingOwnFixture P1-nsclc-egfr -uiTestingTab weg` | Station „Erkrankung“ → Steckbrief → `summary.question.disease.course` (Einzelfrage: „Abbrechen“, „Station Erkrankung“ ohne Fortschritt, „Fertig“) |
| 44–45 | `44-galerie-hell`, `45-galerie-dunkel` | `-uiTestingGallery` (+ `-uiTestingAppearance dark`) | durchscrollen, je Bildschirmseite ein Bild; Ablage `docs/screenshots/ui-weg/p0/` (P0-Abnahme, 13.2), nur dort – `GalleryScreenshotTests` ist in `ScreenshotTests` aufgegangen |

**Hinweise**
- Feste NCT statt `first`, weil `first` bei P1 MAIN-IMAGE ist (1.2, 14.1 R1).
- 06 zeigt MAIN-IMAGE im Abschnitt „Möglicherweise passend“. Das ist für interne Reviews in Ordnung. Für die Store-Screenshots wird 06 erst nach dem Engine-Fix verwendet, sonst ausgetauscht.
- Eigenes-Profil-Screens (04, 05, 08, 10 und Audit 21, 31–33, 35, 46) laufen mit `-uiTestingOwnFixture` und zeigen deshalb die FIKTIV-Leiste „Testdaten – keine echten Patientendaten“ (4.8). Damit ist **jeder** Screenshot als fiktiv erkennbar (Leitplanken Z. 5, 38; docs/store/app-store-connect.md:92; BfArM-Entwurf Anlage 2). Für Store-Screenshots gilt zusätzlich `docs/store/`.
- Der Import mit Code-Eingabe ist nicht in der Liste: Er beginnt im System-Dateiauswahldialog außerhalb des App-Prozesses, den XCUITest nicht verlässlich bedienen kann. PI prüft ihn manuell (11.4 Nr. 6).

### 12.4 Store-Prüfung und Build

- **PI** führt `ios/Scripts/check-store-readiness.sh --update-filelist` aus, nachdem alle Pakete gemergt sind. Neue Ordner und Dateien machen die Liste sonst ungültig (check-store-readiness.sh:195), und das Archiv bricht ab.
  - Feature-Pakete fassen `Scripts/check-store-readiness.xcfilelist` **nicht** an (Merge-Konflikte). Einzige Ausnahme ist P0 für seine eigenen neuen Ordner, weil P0 zuerst gemergt wird.
- **Store-Prüfung ohne Archiv:** Ein Archiv braucht eine Signatur, `DEVELOPMENT_TEAM` ist leer (project.pbxproj:301). Deshalb ruft jede Abnahme das Skript direkt auf: `ACTION=install STUDIENFINDER_STORE_CHECK=WARN ios/Scripts/check-store-readiness.sh` (Nutzung check-store-readiness.sh:39). PI zusätzlich ohne `WARN`, damit Befunde fehlschlagen.
- **Verboten im Code:**
  - das Token `development` außerhalb von `#if DEBUG` (check-store-readiness.sh:333), auch in Bezeichnern und Kommentaren (strenger als das Skript, das `//`-Kommentare entfernt, :262 – unschädlich)
  - Platzhalter der Form „[… eintragen]“ / „[… ergänzen]“
- **Jedes Paket** baut vor dem Merge:
  - Ziel einmal ermitteln: `xcrun simctl list devices available | grep "iPhone 17 Pro"` → `<UDID>` (auf diesem Mac gibt es zwei Geräte mit diesem Namen; `name=` wäre mehrdeutig)
  - `xcodebuild -project ios/Studienfinder.xcodeproj -scheme Studienfinder -destination 'platform=iOS Simulator,id=<UDID>' CODE_SIGN_IDENTITY=- build test` (`CODE_SIGN_IDENTITY=-` signiert ad hoc; nötig für den Schlüsselbund im Simulator)
  - plus `swift test` in beiden Paketen, wenn es sie berührt
  - Swift 6 strict concurrency: keine neuen Warnungen.

---

## 13 Arbeitspakete (parallele Git-Worktrees)

### 13.1 Regeln

1. **Jede Datei gehört genau einem Paket** (Tabellen 13.3). Fremde Dateien werden nur gelesen. Braucht ein Paket eine Änderung an einer fremden Datei, meldet es sie dem Integrator (PI) und baut bis dahin lokal im eigenen Ordner nach.
2. **Gemeinsame Dateien ändert nur P0:** `App/AppModel.swift`, `App/RootView.swift`, `App/SharedTypes.swift`, `App/LaunchArguments.swift`, `App/StudienfinderApp.swift`, `App/PrivacyShield.swift`, `DesignSystem/Wording.swift`, `Studienfinder.xcodeproj/project.pbxproj` (inkl. Schema), `StoredState.swift`/`QuestionFlowState.swift` und alles unter `DesignSystem/`.
   - P0 legt dafür **alle** Haken an (vollständige Liste 13.5): AppModel-API (4.7), Launch-Argumente (4.8), Platzhalter mit eingefrorenen Signaturen und den IDs, die fremde UI-Tests brauchen, Texte in `Wording`, Testziel.
   - Danach sind diese Dateien bis PI eingefroren.
3. **Neue Dateien** legt jedes Paket nur in seinen eigenen Ordnern an. Wegen `PBXFileSystemSynchronizedRootGroup` (objectVersion 77) ist dafür keine pbxproj-Änderung nötig. Neue **Ordner** unter `Features/` sind erlaubt, wenn sie in 13.3 dem Paket gehören.
4. **Verschieben** von Code zwischen Paketen gibt es nur in P0 (siehe 2.4: `StartOwnProfileButton`, `exampleProfileMarker`, `Text(registryEnglish:)`, Banner).
5. **Merge-Reihenfolge:** P0 → P1, P2, P3, P4, P5 parallel (jeweils auf aktuellem `main` neu aufsetzen, volle Tests) → P6 nach P5 und nur mit E5 → PI zuletzt.
6. **Kein Commit enthält** `backend/.env`, `backend/secrets/` oder echte Patientendaten. Testdaten sind nur die fiktiven Beispielprofile P1–P3.

**Worktrees** (Branch-Namen verbindlich):
```sh
git worktree add ../sf-p0 -b ui-weg/p0-fundament
# nach Merge von P0:
git worktree add ../sf-p1 -b ui-weg/p1-onboarding-einstellungen
git worktree add ../sf-p2 -b ui-weg/p2-mein-weg
git worktree add ../sf-p3 -b ui-weg/p3-entdecken-merkliste
git worktree add ../sf-p4 -b ui-weg/p4-studie
git worktree add ../sf-p5 -b ui-weg/p5-daten-pipeline
# nach Merge von P5 und Freigabe E5:
git worktree add ../sf-p6 -b ui-weg/p6-kurztexte-snapshot
# zuletzt:
git worktree add ../sf-pi -b ui-weg/pi-integration
```

### 13.2 Pakete

#### P0 Fundament (zuerst, allein)

**Ziel:** Design-System, Illustrationen, Navigation und Persistenz stehen; alle Feature-Pakete können parallel bauen und ihre Abnahmen ohne ein anderes Feature-Paket bestehen; die App läuft mit Platzhaltern vollständig.

**Inhalt**
- 2 vollständig: Tokens (inkl. `inkOnLight`/`strokeOnLight`), Typo, Theme-Erweiterung, alle Komponenten (inkl. `PlaceLine.text`, `ActionBarScrollView`, `ExampleProfileMarker` als gepinnte Leiste), `Motion`/`gentleFeedback`, `StatusBadge`/`Banner`/`DisclaimerFooter` neutral, AccentColor. **Ausnahme:** `.fontDesign(.rounded)` im `LockScreenView` macht P1 (2.2)
- 3 vollständig: Infrastruktur, D1–D16 (mit `calendarCheck`), `IllustrationGallery` (DEBUG)
- 4.3 (inkl. `AppDelegate.application(_:didFinishLaunchingWithOptions:)` → `TabBarStyle.apply()`), 4.5 (Marker an allen P0-Screens und Platzhaltern), 4.6 (PrivacyShield), 4.7, 4.8, 4.9
- 6.1 (Pflicht-Sheet mit „Fehler melden“), 6.9 (nur `Wording.Status`)
- 7 vollständig, inkl. der Texte zum neuen Datenumfang (7.3)
- 8.4, 9 (Swift-Seite der Daten-Spur)
- `ContactComposer.openCriterionQuestions` → `public` (ContactComposer.swift:135)
- Platzhalter (Signaturen eingefroren, IDs für fremde UI-Tests schon vorhanden):
  - `MeinWegView`: hüllt `ProfileOverviewView` ein, ID `path.view`; dazu `path.continue` („Weg starten“ → `openPath(.resume)`) und `path.goal` → `ReadyForDoctorView` (5.1)
  - `PathQuestionSheet`: zeigt für `.missingLabel` den passenden `ProfileSectionEditor`, sonst `ProfileOverviewView`
  - `PathProgress` (grobe Ableitung über `hasPrimaryDisease`), `PathQuestionMap` (liefert nil)
  - `DiscoverView` (bisherige Liste + verschobene `ResultsTopBanners`), `SavedListView` (einfache Liste der NCT), `ReadyForDoctorView` (Titel + Text, ID `ready.view`)
- `Wording`: `Tabs`, `Notice`, `StartOwnProfile`, neue Texte von `Onboarding` (4.2), `Status` (6.9), Lösch- und Importtexte (7.3)
- Testziel `StudienfinderTests` mit TEST_HOST/BUNDLE_LOADER und Testable-Eintrag, Testlauf-Erkennung in `StudienfinderApp`, `AppModel.makeForTesting`, `UITestSupport.swift`, umgestellte `SmokeTests.swift`

**Abnahme**
- Build und alle Tests grün (inkl. `swift test` beider Pakete), Befehl nach 12.4.
- App startet mit 4 Tabs. Eigenes Profil ohne Grunderkrankung landet auf „Mein Weg“ (Platzhalter mit `path.continue` und `path.goal`), Beispiel auf „Entdecken“.
- Banner, FIKTIV-Leiste (auch mit `-uiTestingOwnFixture`) und Pflichthinweis sind sichtbar; Pflicht-Sheet mit „Wie die App vorgeht“ und „Fehler melden“.
- Illustrationen in Hell und Dunkel als prüfbares Artefakt: zwei Screenshots der `IllustrationGallery` (`-uiTestingGallery`, mit und ohne `-uiTestingAppearance dark`), abgelegt unter `docs/screenshots/ui-weg/p0/` (Ordner gehört P0 bis zum Merge, danach PI).
- `PaletteContrastTests`, `MotionTests`, `PlaceLineTextTests`, `WordingTests` grün.
- Checkliste 13.5 vollständig abgehakt.
- `check-store-readiness.sh --update-filelist` für die neuen Ordner ausgeführt; Store-Prüfung direkt mit `ACTION=install STUDIENFINDER_STORE_CHECK=WARN ios/Scripts/check-store-readiness.sh` ohne Fehler (12.4; ein Archiv geht ohne `DEVELOPMENT_TEAM` nicht).

#### P1 Onboarding, Einstellungen, Info, Sperrbildschirm

**Inhalt**
- 4.2 (3 Seiten, liest `LaunchArgument.onboardingPage`)
- 4.4 (Einstellungen, „Anderes Beispiel ansehen“, Erreichbarkeit auch über `info.settings`)
- 4.10 (Info-Inventar und Einstellungen mit allen IDs); Info-Tab und Unterseiten in neuer Optik; `MethodologyView`-Abschnitt zur Reihenfolge an E1 angleichen (Standard: Info-Text aus 6.2 Modus `.distance`)
- `LockScreenView` (4.6) mit `.fontDesign(.rounded)` (2.2)
- Neue Texte in `Features/Settings/SettingsWording.swift`, `Features/Info/InfoWording.swift`, Sperrtexte in `AppLock.swift`

**Nutzt:** `completeOnboarding(example:)`, `useExample`, `examples`, `StartOwnProfileButton`, Komponenten, `Wording.Onboarding`.

**Abnahme**
- `OnboardingUITests` und `InfoSettingsUITests` grün (ohne P2: `path.continue` kommt vom P0-Platzhalter).
- Pflichtinhalte von Seite 2/3 vollständig (kein Medizinprodukt, 112, Datenstand, KI mit „rund 2 %“ ohne Aufklapper, kein Backup mit „Profil exportieren“, keine Nutzungsanalyse, „Ich habe verstanden“).
- Alle IDs aus 4.10 sowie `onboarding.*` und `lock.unlock` vorhanden.
- Signaturen `MethodologyView(model:)`, `ProblemReport.mailtoURL(…)`, `AppVersion.display` unverändert (13.4).

#### P2 Mein Weg und Fragenfluss

**Inhalt:** 5 vollständig (Screen, Steckbrief, Frage-Sheet mit Pausieren beim Wischen, Katalog aller Fragen mit Options-IDs, Regeln R1–R17, Erkrankungswechsel mit `resetForDiseaseChange()` und `invalidating`, Fortschritt, `StationDoneView`, Detail-Editoren „Alle Angaben“ mit FIKTIV-Leiste, `PathQuestionMap` mit „Details zu …“ → nil, Vollständigkeit getrennt, `ProfileNumberField`-Gültigkeit, `ProfileTherapyLineFields` intern). `ProfileWording.startOwnProfile*` entfernen, sobald kein Aufrufer mehr besteht.

**Nutzt:** `recordAnswer(…invalidating:…)`, `recordPlaceAnswer`, `pauseQuestionFlow`, `openPath`, `pathRequest`, `questionFlow`, `hasPrimaryDisease`, `examplePersonLine`, `showsFictionalMarker`, Komponenten, Illustrationen D2–D5, D16.

**Liefert** (eingefrorene Signaturen): `MeinWegView(model:)`, `PathQuestionSheet(model:request:)`, `PathProgress(...)`, `PathQuestionMap.questionID(forMissingLabel:profile:)`.

**Abnahme**
- Modultests 12.1 (P2) und `PathUITests` grün.
- Erreichbarkeitstabelle 5.9 Zeile für Zeile manuell geprüft.
- Kein Profilfeld geht beim Durchklicken ohne Änderung verloren (R17-Tests, inkl. ALSFRS-Datum).
- Review geschützter Eingaben: jede Suche `.searchable` + `.healthDataSearch()`, jeder Freitext `ProtectedTextField`/`ProtectedTextEditor`, Zahlen/Datum mit `.healthDataInput()` (5.3).

#### P3 Entdecken, Merkliste, Bereit

**Inhalt:** 6.2, 6.3 (`CardReason` mit beiden Perspektiven), 6.7 (inkl. `DoctorQuestionsView` mit Status und Grund, Teilen mit Opt-in), 6.8; Löschen von `ResultsView.swift`; `DiscoverOrdering` mit beiden Modi, Standard `.distance`; Fabrik `TrialCardModel+Make.swift` mit `match: TrialMatch?`.

**Nutzt:** `model.sections`, `match(for:)`, `trial(for:)`, `savedItems`, `toggleSaved`, `removeSaved`, `selfAssessmentNote`, `openPath`, `hasPrimaryDisease`, `showsFictionalMarker`, `PlaceLine.text`, `TrialDisplay`, `TrialTopic`, `ContactComposer.openCriterionQuestions`, P4-Symbole nach 13.4 (nur lesen).

**Abnahme**
- Modultests 12.1 (P3) und `DiscoverSavedUITests` grün (ohne P2: `path.goal` kommt vom P0-Platzhalter).
- `SmokeTests` (IDs `results.*`) weiterhin grün.
- Im Beispielmodus kein Teilen.
- Standardtext von „Liste teilen“ ohne direkte Profilwerte und ohne Einordnung (Definition und Test 6.7).
- Review: Teilen-Vorschau nicht auswählbar, Kopieren nur über `PrivatePasteboard.copy` – auch das Teilen-Menü bietet kein „Kopieren“ (`ShareSheet.makeController`, Modultest auf `.copyToPasteboard`).

#### P4 Studie und Unterseiten

**Inhalt:** 6.0 (Banner auf allen Unterseiten), 6.4 (zwei Knöpfe, neutrale Grundbox, Kohorte über ID), 6.5, 6.6 (inkl. `TrialGoneView`, Leerzustände, Begründung in der Kriterienliste), Texte 6.9 (ResultsWording/ResultsPresentation); Navigationstitel „Studie“; Kontakt nur mit eigenem Profil über `ContactSitePickerView`; Selbstauskunft als „Als Notiz beantworten“; neue View-IDs `sites.view`, `contact.view`.

**Nutzt:** `openPath(.missingLabel, singleQuestion: true)`, `setSelfAssessmentNote`, `selfAssessmentNote`, `toggleSaved`, `isSaved`, `showsFictionalMarker`, `PlaceLine.text`, `TrialDisplay`, `TrialTopic`, Komponenten, D7–D11.

**Abnahme**
- Modultests 12.1 (P4) und `TrialUITests` grün, inkl. `mandatoryNoticeOnEverySubpage`.
- Schutzmechanismen 1–8 des Kontakts unverändert (Review gegen die Liste in 6.6).
- Kein Kontakt-Einstieg im Beispiel (auch nicht in Zentren).
- Alle Inhalte der heutigen Detailansicht erreichbar (Zuordnung in 6.4 und 6.6: Kopf, Gründe, Kohorte, Kriterien, fehlende Angaben, Selbstauskunft, Zentren, Kontakt, Über die Studie, Quelle).
- Symbole aus 13.4, die P0 und P3 lesen, unverändert.

#### P5 Daten-Pipeline (Backend)

**Inhalt:** 8.2 (Format + leere Datei, `TEXTS_DE_PATH`), 8.3 (`source_hash` mit `interventions`, Stamm-Lint, `collect`/`build_release` mit `texts_path` und `data_as_of`, CLI `--texts`/`--no-texts`/`--data-as-of`).

**Abnahme**
- `uv run --offline pytest` grün.
- Ohne Textdatei byte-identische Pakete: `test_release_matches_ios_fixture_bytes` vergleicht mit dem Fixture-Manifest (8.3); übersprungen nur ohne Datenbank, dann im Abnahmebericht vermerkt.
- `studienfinder texts check` meldet bei leerer Datei „0 Texte“ ohne Fehler.
- Kein Zugriff auf `backend/secrets/` nötig.

#### P6 Kurztexte und Snapshot (nach P5, nur mit E5)

**Inhalt:** 8.5 vollständig; 25 Einträge in `texts_de.json`; benannte menschliche Durchsicht in `backend/data/display/REVIEW.md`; Snapshot und Fixtures neu; `conformance/trials.json` neu.

**Abnahme**
- `texts check` ohne Befund.
- **Release-Tor:** `REVIEW.md` mit Name der in E5 benannten Person, Datum und einem Ergebnis je NCT für alle 25 Einträge; ohne das kein Snapshot.
- Ausgabe „Schlüssel cffc6e50eb114e7a“.
- `display_texts` in den entpackten Paketen gezählt: 25 (8.5 Nr. 5).
- `pytest` und beide `swift test` grün.
- Nur `conformance/trials.json` geändert (shasum-Vergleich).
- In der App zeigen Entdecken und Studie deutsche Kurztitel mit KI-Merkmal.

#### PI Integration (zuletzt)

**Inhalt**
- `check-store-readiness.sh --update-filelist`
- `ScreenshotTests.swift` + Screenshots 12.3 (inkl. Audit-Ergänzung 20–45), `ExampleModeUITests.swift`
- Abnahme Barrierefreiheit 11.4
- Kontrast der Tab-Leiste unter iOS-26-SDK (installiert: iOS 27.0; ≥ 3:1)
- gemeldete Komponenten-Varianten ins Design-System übernehmen
- ungenutzte Texte aus `Wording`/`ResultsWording` entfernen (z. B. alte Onboarding-Seiten, `noProfileAction`)
- Doku-Nachzug nach E6 (Liste in 14.2)

PI darf alle Dateien ändern, aber nur zur Integration und zum Aufräumen, nicht für neue Funktionen.

**Abnahme**
- Store-Prüfung direkt (12.4) **ohne** `WARN` grün; ein Archiv-Build erst, wenn ein `DEVELOPMENT_TEAM` eingetragen ist.
- Alle UI-Tests grün, Screenshots erzeugt, `fictionalMarkerEverywhere` grün.
- Vor einem Release mit Kurztexten: `REVIEW.md` vollständig (Release-Tor aus P6).
- Leitplanken-Tabelle 10 Spalte „Prüfung“ vollständig abgehakt.

### 13.3 Dateizuständigkeit

| Pfad | Paket |
|---|---|
| `ios/Studienfinder/App/AppModel.swift`, `RootView.swift`, `SharedTypes.swift` (neu), `LaunchArguments.swift`, `PrivacyShield.swift`, `StudienfinderApp.swift` | P0 |
| `ios/Studienfinder/App/AppLock.swift` | P1 |
| `ios/Studienfinder/DesignSystem/**` (inkl. `Tokens/`, `Components/`, `Illustrations/`, `Text+Registry.swift`, `Wording.swift`, `Theme.swift`, `StatusBadge.swift`, `Banner.swift`, `HealthDataInput.swift`) | P0 |
| `ios/Studienfinder/Resources/Assets.xcassets/AccentColor.colorset`, `tab-path.imageset`, `tab-path-fill.imageset` | P0 |
| `ios/Studienfinder/Resources/Snapshot/**` | P6 |
| `ios/Studienfinder/Resources/ExampleProfiles/**` | unverändert (niemand) |
| `ios/Studienfinder/Features/Onboarding/**`, `Features/Settings/**`, `Features/Info/**` | P1 |
| `ios/Studienfinder/Features/Path/**` (Platzhalter von P0 angelegt) | P2 |
| `ios/Studienfinder/Features/Profile/**` (nach der einmaligen Entnahme von `StartOwnProfileButton` durch P0) | P2 |
| `ios/Studienfinder/Features/Discover/**`, `Features/Saved/**`, `Features/Ready/**` (Platzhalter von P0) | P3 |
| `ios/Studienfinder/Features/Results/ResultsView.swift` (löschen) | P3 |
| `ios/Studienfinder/Features/Results/` übrige Dateien (nach der einmaligen Entnahme von `Text(registryEnglish:)` durch P0), `Features/Trial/**` (inkl. `TrialGoneView.swift`) | P4 |
| `ios/Studienfinder.xcodeproj/**` | P0 |
| `ios/StudienfinderTests/App/**`, `StudienfinderTests/DesignSystem/**` | P0 |
| `ios/StudienfinderTests/Path/**` | P2 |
| `ios/StudienfinderTests/Discover/**`, `StudienfinderTests/Saved/**`, `StudienfinderTests/Ready/**` | P3 |
| `ios/StudienfinderTests/Trial/**` | P4 |
| `ios/StudienfinderUITests/SmokeTests.swift`, `UITestSupport.swift` | P0 |
| `ios/StudienfinderUITests/OnboardingUITests.swift`, `InfoSettingsUITests.swift` (neu) / `PathUITests.swift` / `DiscoverSavedUITests.swift` / `TrialUITests.swift` | P1 / P2 / P3 / P4 |
| `ios/StudienfinderUITests/ScreenshotTests.swift`, `ExampleModeUITests.swift` (neu) | PI |
| `ios/StudienfinderKit/Sources/StudienfinderCore/TrialModels.swift`, `Tests/StudienfinderCoreTests/ModelTests.swift`, `RobustnessTests.swift` | P0 |
| `ios/StudienfinderAppKit/Sources/ProfileStore/StoredState.swift`, `QuestionFlowState.swift` (neu), `Sources/ContactComposer/ContactComposer.swift`, `Sources/Catalog/TrialDisplay.swift` (neu), `Sources/Catalog/TrialTopic.swift` (neu) | P0 |
| `ios/StudienfinderAppKit/Tests/ProfileStoreTests/**`, `Tests/CatalogTests/TrialDisplayTests.swift`, `TrialTopicTests.swift`, `CatalogStoreTests.swift` | P0 |
| `ios/StudienfinderAppKit/Tests/ContactComposerTests/DisplayTextsNotInDraftTests.swift` (neu; `ContactComposerTests.swift` und `Fixtures.swift` bleiben unberührt) | P4 |
| `ios/StudienfinderAppKit/Tests/CatalogTests/Fixtures/release/**` | P6 |
| `ios/Scripts/check-store-readiness.xcfilelist` | P0 (eigene Ordner), danach PI |
| `backend/studienfinder/display_texts.py` (neu), `publish.py`, `config.py`, `cli.py`, `backend/tests/test_display_texts.py` (neu), `test_publish.py` | P5 |
| `backend/data/display/texts_de.json` | P5 (Format, leer), danach P6 (Inhalt) |
| `backend/data/display/REVIEW.md` (neu) | P6 |
| `conformance/trials.json` | P6 |
| `docs/screenshots/ui-weg/p0/**` | P0 (Galerie-Abnahme), danach PI |
| `docs/screenshots/ui-weg/**` übrige (inkl. `audit/`) | PI |
| `docs/ios-app-spec.md`, `docs/app-aufbau.md`, `docs/regulatorik/zweckbestimmung.md`, `docs/regulatorik/bfarm-statusanfrage-entwurf.md`, `docs/store/app-store-connect.md`, `docs/store/review-notes.txt` | PI nach E6 (Liste in 14.2) |

### 13.4 Eingefrorene Schnittstellen

**Von P0, bis PI unverändert**
- `SharedTypes.swift`
- neue AppModel-Mitglieder (4.7)
- `StoredState`/`QuestionFlowState`
- `LaunchScenario`
- alle Signaturen aus 2.4 und 3.3
- `TrialCardModel`, `CriteriaCounts`, `CriterionTileKind`
- `TrialDisplay`, `TrialTopic`, `DisplayTexts`
- Platzhalter-Signaturen (5, 6.2, 6.7, 6.8)
- `UITestSupport`

**Symbole von P4, die P3 liest.** P4 darf sie nicht entfernen, umbenennen oder in der Bedeutung ändern; Textwerte darf P4 ändern:
- `CriterionPresentation`: `init(_:)`, `met`, `isExclusion`, `isPrimaryDiagnosisInclusion`, `summary`, `coreRefuted`, `patientQuestion`, `openReason`, `id`
- `TrialMatchSummary`: `init(_:)`, `section`, `openCount`, `coverage`
- `CriteriaCheckCoverage` (alle Fälle)
- `ResultsFormat.nonEmpty`, `ResultsFormat.distance(km:)`
- `RuleCodes.isRecruiting`
- `ResultsWording.noTrialsTitle`, `noTrialsText`, `matching`

**Symbole von P4, die P0 liest** (`PlaceLine.text`, 2.4): `ResultsFormat.distance(km:)`, `RuleCodes.isRecruiting` – schon in der Liste oben, gelten also auch für P0.

**Symbole von P1, die P0 liest** (`MandatoryNoticeSheet`, 6.1). P1 darf Inhalt und Optik ändern, nicht die Signaturen:
- `MethodologyView(model:)` (MethodologyView.swift:10–11)
- `ProblemReport.mailtoURL(appVersion:systemVersion:dataAsOf:release:)` (ProblemReport.swift:35)
- `AppVersion.display` (InfoView.swift:124)

**Symbole von P2, die andere lesen:** `ProfileSection` (unverändert), `ProfileSectionEditor(model:section:)` (Signatur bleibt; P0-Platzhalter und P4 nutzen sie nicht mehr direkt, nur noch `openPath`), `ProfileOverviewView` (Signatur bleibt; der P0-Platzhalter `MeinWegView` hüllt sie ein).

### 13.5 Checkliste „P0 enthält alle Hooks“

Jeder Eintrag ist eine Stelle, die ein späteres Paket braucht, aber nicht selbst anlegen darf. P0 hakt sie in der Abnahme ab.

| Hook | Wo (P0-Datei) | Gebraucht von |
|---|---|---|
| AppModel-API 4.7: `savedItems`, `isSaved`, `toggleSaved`, `removeSaved`, `currentExample` (über ID), `exampleShortName`, `examplePersonLine`, `isFixtureProfile`, `showsFictionalMarker`, `hasPrimaryDisease` (+ `static`), `selfAssessmentNote`, `setSelfAssessmentNote`, `openPath`, `pathRequest`, `pendingTrialRoute`, `recordAnswer(…invalidating:…)`, `recordPlaceAnswer`, `pauseQuestionFlow`, `questionFlow`, private `resetNavigation()` an allen Profilwechseln | `App/AppModel.swift` | P1–P4 |
| `AppModel.makeForTesting(...)` über den Init :167–180 | `App/AppModel.swift` | Modultests aller Pakete |
| Testlauf-Erkennung (`XCTestConfigurationFilePath`, DEBUG) | `App/StudienfinderApp.swift` | alle Modultests |
| `AppDelegate.application(_:didFinishLaunchingWithOptions:)` → `TabBarStyle.apply()` | `App/StudienfinderApp.swift` | Tab-Leiste (4.3) |
| `AppTab` mit `.path/.discover/.saved/.info`, `PathRequest`, `TrialRoute`, `SavedTrialItem` | `App/SharedTypes.swift` | P2–P4 |
| Launch-Argumente 4.8 inkl. `-uiTestingCatalogState`, `-uiTestingGallery`, `-uiTestingLocked`, `-uiTestingOwnFixture` (setzt `isFixtureProfile`) | `App/LaunchArguments.swift`, `App/RootView.swift`, `App/PrivacyShield.swift` | UI-Tests P1–P4, PI |
| `.sheet(item: $model.pathRequest)` ohne `onDismiss`, `.sheet(isPresented: $model.isSettingsPresented)` an der Wurzel, `-uiTestingAppearance` | `App/RootView.swift` | P2, P1 |
| Platzhalter `MeinWegView` mit `path.view`, `path.continue`, `path.goal`; `ReadyForDoctorView` mit `ready.view`; `PathQuestionSheet`, `PathProgress`, `PathQuestionMap`, `DiscoverView`, `SavedListView` | `Features/Path/`, `Features/Discover/`, `Features/Saved/`, `Features/Ready/` (danach Besitz P2/P3) | UI-Tests P1, P3 |
| Komponenten 2.4 inkl. `PlaceLine.text(trial:match:)`, `ActionBarScrollView`, `TriStateRow(…deselectHint:idPrefix:…)`, `ListRowLabel(…countLabel:…)`, `TrialCardModel` mit `section: ResultSection?`, `.evaluating`, `accessibilityText` | `DesignSystem/Components/` | P1–P4 |
| `ExampleProfileMarker` als gepinnte Leiste inkl. Fixture-Text | `DesignSystem/Components/ExampleProfileMarker.swift` | alle Screens (4.5) |
| `MandatoryNoticeBanner(dataAsOf:)` (ohne `compact`) und `MandatoryNoticeSheet` mit Methodik und „Fehler melden“ | `DesignSystem/Components/MandatoryNoticeBanner.swift` | P3, P4 |
| `Motion`, `gentleFeedback`, `Motion.feedbackEnabled` | `DesignSystem/Tokens/Motion.swift` | P2–P4 |
| `IllustrationGallery` (DEBUG), alle Szenen und Piktogramme 3.3 | `DesignSystem/Illustrations/` | P1–P4, PI |
| `Wording`: `Tabs`, `Notice`, `Onboarding`, `Status`, `StartOwnProfile`, Lösch-/Importtexte | `DesignSystem/Wording.swift` | P1–P4 |
| `StoredState`-Felder, `QuestionFlowState` | AppKit `ProfileStore/` | P2–P4 |
| `DisplayTexts`, `TrialDisplay`, `TrialTopic` | Core `TrialModels.swift`, AppKit `Catalog/` | P3, P4, P6 |
| `ContactComposer.openCriterionQuestions` `public` | AppKit `ContactComposer.swift` | P3 |
| Testziel `StudienfinderTests` (TEST_HOST, BUNDLE_LOADER, Testable), `UITestSupport.swift` | `project.pbxproj`, Schema, `StudienfinderUITests/` | alle Pakete |
| xcfilelist für neue P0-Ordner | `Scripts/check-store-readiness.xcfilelist` | Store-Prüfung |

---

## 14 Risiken und offene Entscheidungen

### 14.1 Risiken

| Nr | Risiko | Wirkung | Gegenmaßnahme im Plan | Rest |
|---|---|---|---|---|
| R1 | **MAIN-IMAGE** (NCT06302777, Koronar-Register) steht bei P1 unter „Möglicherweise passend“ | Auf dem neuen, aufgeräumten Entdecken-Screen fällt der Fehler stärker auf; Screenshots 06/14/17 zeigen ihn | Nicht-Ziel (1.2), eigenes Ticket mit Priorität vor Store-Screenshots; feste NCT in Tests (4.8) | bleibt bis zum Engine-Fix |
| R2 | „Weiß nicht“ löscht gespeicherte Werte | Datenverlust durch unbedachtes Tippen | R5 (nur bei aktiver Wahl), R8 (Hinweis „wird entfernt“), Vorauswahl gespeicherter Werte (R2) | gering |
| R3 | Mischstände aus dem heutigen Formular passen auf keine Karte | Falsche Vorauswahl würde beim „Weiter“ Daten überschreiben | R6: keine Vorauswahl, Hinweis, Link zum Detail-Editor; Tests 12.1 | gering |
| R4 | Wechsel der Grunderkrankung entfernt Stadium, Gewebeart, Verlauf, Beginn, Metastasen-Orte und die Hirnmetastasen-Angabe | ungewollter Verlust; ohne Reset gingen alte Werte in die neue Erkrankung über (`setKind` setzt `status`/`onsetDate` nicht zurück, ProfileDiagnosisDraft.swift:169–179; `applyPrimary` übernimmt sie, :268, :300–306) | Rückfrage nennt alle entfernten Angaben (5.4), `resetForDiseaseChange()` vor `apply`, `invalidating: diseaseDependentIDs` stellt die abhängigen Fragen neu; Biomarker und Behandlungen bleiben; Test Lunge → ALS (12.1) | gering |
| R5 | Vollständigkeit „Ja, vollständig“ wirkt stark: Die Engine wertet Fehlendes als „nicht vorhanden“ | mehr „erfüllt“/„nicht erfüllt“ durch Annahme | getrennte Fragen, Hinweis vor der Wahl, Vorauswahl **nur** bei gespeichertem `true` (sonst keine; gleiche Regel in 5.4 und R2), „Weiß nicht“ = nicht bestätigt; Kriterium zeigt „angenommen“ | mittel, Wortlaut im Usability-Test prüfen |
| R6 | Schnellauswahl Begleiterkrankungen erweitert die Krankheitsbereiche (Ursache von R1) | mehr Studien unter „Möglicherweise passend“, die fachlich nicht passen | kein „Je mehr …“-Satz an dieser Frage (5.4); Engine-Ticket R1 | bleibt bis zum Engine-Fix |
| R7 | iOS-26-Glass übersteuert die Tab-Leiste (installiertes SDK: iOS 27.0) | Kontrast der inaktiven Tabs unklar | native Leiste (1.2), Prüfung ≥ 3:1 in PI | gering |
| R8 | Downgrade auf eine ältere App-Version | Merkliste, „Weiß nicht“-Notizen, Fortschritt gehen beim Speichern verloren | tolerantes Decodieren (7.2), kein Profilverlust; Downgrade im Store nicht vorgesehen | akzeptiert |
| R9 | Signierschlüssel beim Snapshot | Fehlt `dev-signing.key`, entsteht still ein neuer Schlüssel, und die App lehnt den Snapshot ab | P6 nur mit E5; Ausgabe „Schlüssel cffc6e50eb114e7a“ ist Pflicht; Nutzerin oder Nutzer führt den Block selbst aus | gering |
| R10 | xcfilelist veraltet zwischen P0 und PI | Store-Prüfung bricht ab (check-store-readiness.sh:195) | Pakete prüfen mit `STUDIENFINDER_STORE_CHECK=WARN` direkt (12.4), keine Archive; P0 aktualisiert für eigene Ordner; PI erneuert | gering |
| R11 | Station „Befunde“ ist lang (NSCLC 13–15, Brust 16 Fragen) | Ermüdung, Abbruch | Weiche „Biomarker-Test“, „Später weiter“ jederzeit, „Noch n Fragen“, Fortsetzpunkt | mittel; Ausweg 14.2 E7 |
| R12 | Parallelarbeit: P4 ändert Symbole, die P3 liest | Build-Bruch beim Merge | Liste 13.4, Rebase auf `main` vor jedem Merge, volle Tests | gering |
| R13 | Gespeichertes Teildatum beim Geburtsdatum | Rad überschreibt „1965“ mit einem erfundenen Tag | Karte „Gespeichert: …“ bleibt, bis das Rad bewegt wird (5.4); E4 | gering |
| R14 | KI-Kurztexte sind sachlich falsch oder werblich; sie stehen als größte Überschrift (`Typo.display`) | Fehlinformation | Regeln + Stamm-`lint` (8.5), `source_hash` mit `interventions`, `review_status unreviewed`, KI-Merkmal, Originaltext einen Tipp entfernt, nie in der Kontakt-Vorlage; **benannte menschliche Durchsicht aller 25 Texte als Release-Tor** (`REVIEW.md`, P6/PI, E5) | gering bis mittel; keine fachlich-medizinische Prüfung (14.3 Nr. 7) |
| R15 | Neue KI-Verarbeitung (Kurztexte) ist in der Zweckbestimmung §4 nicht beschrieben | regulatorische Lücke | E6 vor Release | beschrieben im Entwurf 0.2 (06.12.2026, §4 Nr. 3); Freigabe durch den Rechtsträger offen |
| R16 | Statusschlüssel `advanced`, `evaluable_disease`, `symptomatic` sind nicht editierbar (heute schon) | Engine fragt danach, UI bietet keinen Weg | `PathQuestionMap` → nil → Detail-Editor; Follow-up | bleibt |
| R17 | Snapshot-Dateinamen ändern sich mit P6 | Xcode-Ressourcen und xcfilelist | synchronisierter Ordner; PI erneuert die Liste | gering |

### 14.2 Offene Entscheidungen (Nutzerin oder Nutzer)

| Nr | Frage | Vorschlag | Folgen der Entscheidung |
|---|---|---|---|
| **E1** | Reihenfolge in Entdecken: **A** nach Entfernung oder **B** Engine-Reihenfolge mit Erklärung | **A als Standard, bis entschieden ist.** B sortiert nach Anteil erfüllter Kriterien und wirkt wie eine verdeckte Treffer-Rangfolge (Leitplanken Z. 21–22); B nur nach ausdrücklicher Entscheidung | eine Konstante in `DiscoverOrdering` (P3); Info-Text 6.2; `MethodologyView` (P1); Zweckbestimmung §5 Z. 32 (E6). Die Engine bleibt in beiden Fällen unverändert |
| **E2** | Wortlaut des KI-Merkmals: „Kurztext von KI erstellt“ oder „KI-übersetzt“ | „Kurztext von KI erstellt“ – es ist eine Verdichtung, keine Übersetzung | Texte in Kennungszeile, VoiceOver-Label, Teilen-Vorlage, NOTICE |
| **E3** | Merken im Beispielmodus | erlauben: nur lokal, beim Profilwechsel verworfen, Teilen gesperrt; zeigt die Funktion beim Ausprobieren | bei „nein“: `trialCard.save`/`trial.save` im Beispiel ausblenden, Merkliste zeigt Hinweis |
| **E4** | Geburtsdatum: volles Datum oder nur Monat/Jahr | volles Datum mit „Möchte ich nicht angeben“. Grund: Altersgrenzen gelten am Stichtag. Monat/Jahr liest die Engine als 15. des Monats, das irrt an Altersgrenzen um bis zu 15 Tage. Der Datenschutzgewinn ist klein, weil alles lokal und verschlüsselt bleibt | bei „Monat/Jahr“: Rad Monat/Jahr, schreibt `YYYY-MM` (5.4 `about.birth`) |
| **E5** | (a) Wer liest die 25 KI-Kurztexte gegen das Register (benannte Person, Release-Tor 8.5 Nr. 4)? (b) Freigabe: Start-Snapshot mit `backend/secrets/dev-signing.key` neu signieren (P6) | (a) die Nutzerin oder der Nutzer selbst oder eine von ihr benannte Person; (b) Nutzerin oder Nutzer führt den Block aus 8.5 selbst aus oder gibt ihn ausdrücklich frei | ohne (a) oder (b): App ohne deutsche Kurztexte (Rückfall Registertitel), P1–P4 unberührt |
| **E6** | Doku-Nachzug (umgesetzt am 06.12.2026 in „UI-Weg Korrektur: Backend, Daten, Doku“; Freigabe der Regulatorik-Entwürfe offen) | nach Abschluss von P0–P4 in PI; die Freigabe der geänderten Zweckbestimmung und des BfArM-Entwurfs trifft der Rechtsträger | **`ios-app-spec.md`:** §1 nur Verweis auf die Leitplanken (keine Kurzform: das volle Banner erfüllt §1 Z. 19–20 wörtlich, A2, 6.0; die Kriterienliste zeigt die Begründung, 6.6), Z. 32 „Kriterien-Ampel“ → neutrale Kacheln, §2 (neue Ordner, Testziel), §3.2 (neue `StoredState`-Felder; Merkliste nicht in UserDefaults), §3.3 (`openCriterionQuestions` public), §4 (AppModel-API), §5 (Screens/Tabs; Nr. 1 „rund 2 %“ steht sichtbar auf Onboarding-Seite 2, 4.2), §8 (Tests). **`docs/app-aufbau.md`** 3.3. **`zweckbestimmung.md`:** §4 KI-Kurztexte als zusätzliche Aufbereitung, Fragenfluss mit abgeleiteten Antworten (z. B. „Stadium IV → metastasiert“, 5.4), Merkliste, Fragen fürs Arztgespräch, Teilen/Drucken; §5 Z. 32 Reihenfolge nach E1 (heute fehlt dort das Diagnose-Kriterium); Z. 30 bleibt (volles Banner). **`regulatorik/bfarm-statusanfrage-entwurf.md`:** §2 (Z. 21–30) Funktionsbeschreibung, Anlage 2 (Z. 44) neue Screenshots aus 12.3. **`store/app-store-connect.md`:** Z. 92–97 „Kriterien-Ampel“ und Screenshot-Reihenfolge. **`store/review-notes.txt`:** Z. 10 Ablauf und Knopfnamen („Weg starten“, „Fürs Arztgespräch merken“, „Kontakt aufnehmen“). Zuordnung: alles PI (13.3) |
| **E7** | Falls Usability-Tests Abbrüche in „Befunde“ zeigen: Station teilen in „Befunde“ und „Biomarker“ | erst nach Test entscheiden | `PathStation` bekommt einen sechsten Fall (P0-Datei, also in PI oder einem Nachfolge-Paket); Fragen-IDs bleiben stabil (7.3) |

### 14.3 Follow-up-Tickets (nicht Teil des Umbaus)

1. **Engine:** Bereichsfilter zählt jede aktive Begleiterkrankung (MAIN-IMAGE, `engine.py:1075`, `MatchingEngine.swift:110`). Python, Swift und `conformance/` gemeinsam.
2. **Engine/Katalog:** grobe Stadien („IV“ gegen „IVA“), NYHA-Eingabe, Katalogdiagnosen I26, Z94, I80/I82, G45.
3. **UI:** Fragen für `advanced`, `evaluable_disease`, `symptomatic` (R16) – erst nach Klärung, wie die Engine sie nutzt.
4. **Pipeline:** Generator-Befehl `studienfinder texts generate` für Katalog-Updates (API-Schlüssel, Kostenfreigabe, nur Registerdaten).
5. **App-Icon** im neuen Stil (D13 als Vorlage; Icon bleibt im Umbau unverändert, 3.1).
6. ~~**Wortlaut:** Methodik „ärztlich geprüft“ gegen Ergebnisse „fachlich geprüft“ vereinheitlichen~~ – erledigt in der Korrekturrunde nach der Schlussprüfung: überall „fachlich geprüft“ (Zweckbestimmung §5 Z. 46; InfoWording.swift).
7. **Kurztexte:** fachliche Durchsicht und `review_status` „confirmed“ einführen (Anzeige ändert sich dadurch nicht, `isAIText` bleibt).
8. **Barrierefreiheit:** Gesperrte Formularzeilen im Detail-Editor des Beispielprofils (Screenshot 23-detail-editor) haben nur 1,84:1 Kontrast. Echter Befund des Audits (11.4 Nr. 1), fällt unter keine Ausnahme. Stand Review-Integration: Das Beispielprofil zeigt auf 23 inzwischen die schreibgeschützte Ansicht (`ProfileReadOnlySection`), der Befund trat im Audit-Lauf nicht mehr auf. Offen bleibt, ob gesperrte Formularzeilen an anderer Stelle noch vorkommen; dann gilt der Befund weiter.
9. **Datenmodell und Engine: Behandlung „beendet, Ende unbekannt“.** Das Profil kennt nur `end_date` gesetzt oder fehlend; fehlend wertet die Engine als laufend (`engine.py` Zeitprüfung der Vortherapien, Swift-Port `Evaluator.timingOK`/`therapyWithin`). Wer das Ende nicht weiß, kann eine beendete Behandlung heute nur als laufend speichern; Ausschlusskriterien zu laufender Therapie können dann greifen. Übergang (Korrekturrunde): `TherapyAddFlow` speichert das nie still, sondern fragt „Läuft die Behandlung noch?“ (auch beim Überspringen von „Wann?“), ein ungefährer Monat reicht; der Editor unter „Alle Angaben“ zeigt den Hinweis. Vorschlag: Profilfeld `ongoing: Bool?` (oder `end_date: "unknown"`), Engine liest „beendet ohne Datum“ bei Zeitfenster-Kriterien als „offen“ statt „laufend“; Python, Swift und `conformance/` gemeinsam, eigenes Review (regulierte Abgleichslogik).

---

## 15 Gutachten-Abgleich

Geprüft wurde jeder Befund der drei Gutachten (Leitplanken L1–L26, Machbarkeit B1/W1–W8/K1–K13, Vollständigkeit V1–V15) am Code und an `docs/ui-leitplanken.md`. **Ergebnis: 63 Befunde, alle übernommen; 5 davon nur teilweise (L2, K8, V8, V9, V12), 0 ganz verworfen.** Verworfen wurden drei Teilaspekte (15.4).

### 15.1 Gutachten Leitplanken

| Nr | Verdikt | Umsetzung |
|---|---|---|
| L1 Pflichthinweise auf Unterseiten | übernommen | `compact` gestrichen (2.4), Regel 6.0, volles Banner auf allen Unterseiten und DoctorQuestionsView (6.6, 6.7), A2 und E6 widerspruchsfrei (1.3, 14.2), Tests je Seite (12.2) |
| L2 FIKTIV auf allen Screens | **teilweise** | Grundregel mit Liste (4.5), Marker auch an StationSummaryView, ProfileOverviewView, Editoren, CriterionDetail, CenterClarifies, DoctorQuestions, Ready, Kontakt-Screens; `fictionalMarkerEverywhere` (12.2). Verworfen: die Behauptung, die Detail-Editoren seien heute außer dem Wohnort unmarkiert (15.4) |
| L3 DoctorQuestionsView ohne Status | übernommen | StatusChip + Kurzgrund, Leertext „Laut Ihren Angaben sind keine Kriterien offen.“, VoiceOver mit KI-Hinweis, Banner und FIKTIV (6.7) |
| L4 „Ausschluss laut Ihren Angaben“ | übernommen | „Ausschlusskriterium trifft laut Ihren Angaben zu: …“ (6.3, 6.9) |
| L5 Erklärung „Wahrscheinlich nicht passend“ | übernommen | Text mit Grunderkrankung (6.2, 6.9); geprüft: `diagnosisMismatch` ohne nicht erfülltes Kriterium über `coreRefuted` (ResultsPresentation.swift:274–279) |
| L6 Kurzgrund `diagnosisMismatch` | übernommen | eingeschränkte Fassung wie ResultsPresentation.swift:238 (6.3) |
| L7 Teilen-Vorlage | übernommen | Einordnung nur mit Opt-in und immer mit Grund, Ich-Form über `CardReason.Perspective.me`, ehrlicher Hinweis, Beleg `ContactComposer.defaultFields` (6.3, 6.7) |
| L8 Bereit belohnt Ergebnis | übernommen | Merkliste-Zeile ohne Haken (6.8), Test (12.1) |
| L9 „Fürs Arztgespräch merken“ als Text | übernommen | zwei Knöpfe in der unteren Leiste (A11, 6.4) |
| L10 Standard-Reihenfolge | übernommen | `.distance` als Standard bis E1 (6.2, 14.2) |
| L11 FIKTIV in der Navigationsleiste | übernommen | gepinnte Leiste mit `FictionalBadge`, AX-Kurzform (2.4, 11.2) |
| L12 Fixture-Screenshots ohne FIKTIV | übernommen | Variante „Marker in DEBUG“: `isFixtureProfile` → FIKTIV-Leiste „Testdaten – …“ (4.7, 4.8, 12.3) |
| L13 KI-Kurztitel ohne Freigabe-Tor | übernommen | benannte Durchsicht `REVIEW.md` als Release-Tor (8.5, 13.2 P6/PI, E5), `FORBIDDEN_PATTERNS` als Stamm-Regex (8.5), `interventions` im `source_hash` (8.2, 8.3) |
| L14 E6 unvollständig | übernommen | E6 erweitert und PI zugeordnet (14.2, 13.3); Spec §1 Z. 19 durch Begründung in der Kriterienliste erfüllt (6.6), Spec §5 Nr. 1 durch sichtbare Fehlerquote (4.2) |
| L15 Statusname abgewandelt | übernommen | 4.2 Seite 2 |
| L16 „geprüft“, fehlendes „laut Ihren Angaben“ | übernommen | 6.2, 6.4 Nr. 12, 6.6, 6.9 |
| L17 weitere Texte | übernommen | 4.2, 5.2, 5.4 (histology, brain), 5.6 („Alle Stationen erledigt“), 6.6 (DSGVO ausgeschrieben), 6.9 (`unreviewedDetail`, `assumedNote`) |
| L18 Grundbox in Sand | übernommen | Fläche `tile` (6.4 Nr. 7) |
| L19 Striche auf Sonnengelb dunkel | übernommen | statt nur `onSun` die festen Tokens `inkOnLight`/`strokeOnLight` für alle hellen Flächen (sun, sunHalo, paper, cloud), Regel in 3.2, Kontrasttest (12.1) |
| L20 „Weiß nicht“ nicht gleichwertig | übernommen | gleich große Karten bei `disease.otherConditions` und `findings.labs` (5.4) |
| L21 Notiz-Zähler | übernommen | gestrichen (6.6), Tabelle 10 präzisiert |
| L22 Vorauswahl Vollständigkeit | übernommen | nur bei gespeichertem `true` (5.4, 5.5, R5) |
| L23 VoiceOver | übernommen | TrialCard-Label als `Text` mit Kennung, StatusChip, SectionHeader, ListRowLabel-Einheit, StationRow einheitlich, TriStateRow-Container, Fokus auf Begleitsatz (2.4, 5.3, 6.0, 11.1, 11.3) |
| L24 Bedienung und Layout | übernommen | PlaceLine 44 pt + `contentShape`, `ActionBarScrollView`, TextLink mit Tastenformen, Large Content Viewer, Datum `.compact`/Menü statt Rad (2.4, 5.3, 11.1) |
| L25 Haptik bei Reduce Motion | übernommen | `gentleFeedback`, nur Fehler-Haptik bleibt (2.5, 11.1, Tabelle 10) |
| L26 Piktogramm `sunset` | übernommen | `calendarCheck` (3.3) |

### 15.2 Gutachten Machbarkeit

| Nr | Verdikt | Umsetzung |
|---|---|---|
| B1 Paketabhängigkeiten in Tests | übernommen | P0-Platzhalter mit `path.continue`/`path.goal` und `ready.view` (5.1, 13.2), `PlaceLine.text(trial:match:)` eingefroren in P0 (2.4, 6.3, 6.4); `DecisiveTextTests` vergleicht mit Literalen statt mit P3-Code (12.1); Hook-Checkliste 13.5 |
| W1 „Weiß nicht“ bei `disease.primary` | übernommen | zählt ohne Grunderkrankung als offen, `.resume` und „Alle Stationen erledigt“ nur bei 5 (5.1, 5.6), Test (12.1) |
| W2 `disease.onset` ohne Erkrankung, R7 | übernommen | Bedingung `diseaseKind != nil && tumorKind == .nonCancer` (5.4), R7 um `disease.primary` und `therapies.alsMeds` ergänzt (5.5), Test (12.1) |
| W3 Erkrankungswechsel | übernommen | Variante „ehrlich zurücksetzen“: `resetForDiseaseChange()` (status, onsetDate, Metastasen-Orte, Hirnmetastasen), Dialog nennt alles, `invalidating: diseaseDependentIDs` (5.4, 5.7, R4), Test Lunge → ALS (12.1) |
| W4 ALSFRS-Datum | übernommen | Datum nur bei Änderung oder Neueingabe (5.4), R17-Test (12.1) |
| W5 Textdatei im Snapshot | übernommen | `TEXTS_DE_PATH` als Standard in `collect`/`build_release`, CLI `--texts`/`--no-texts`, Tests mit ausdrücklichem Pfad, Zählprüfung im P6-Block (8.2, 8.3, 8.5) |
| W6 Byte-Identität, `data_as_of` | übernommen | Test gegen das Fixture-Manifest (ohne NOTICE, die P5 absichtlich ändert), `--data-as-of 2026-12-04` (8.3, 8.5) |
| W7 Testziel und Befehl | übernommen | TEST_HOST/BUNDLE_LOADER, Testable, Testlauf-Erkennung, `makeForTesting`, Befehl mit `id=<UDID>` und `CODE_SIGN_IDENTITY=-` (4.7, 12.1, 12.4) |
| W8 Wischen zum Schließen | übernommen | `pathSheetDidClose` gestrichen, `.onDisappear` mit `controller.didFinish` (4.7, 4.9, 5.3) |
| K1 AppModel-Tabelle | übernommen | :428 → `.path`, :486 → `.discover` (4.7) |
| K2 Ablageort P1-Texte | übernommen | `SettingsWording.swift`, `InfoWording.swift`, Sperrtexte in AppLock.swift (4.4, 13.2) |
| K3 `didFinishLaunching` | übernommen | `application(_:didFinishLaunchingWithOptions:)` neu (4.3, 13.5) |
| K4 `InfoView()` | übernommen | `InfoView(model: model)` (4.9) |
| K5 `UnevenRoundedRectangle` | übernommen | korrekte Parameter (2.4) |
| K6 Kohorte | übernommen | ID-Auflösung, `nonEmpty(descriptionDe)`, sonst englisches Label (6.4 Nr. 12) |
| K7 `openReason == .missingInfo` | übernommen | `if case .missingInfo = openReason` (6.5) |
| K8 Zähler „Können Sie beantworten“ | **teilweise** | Abweichung bestätigt; gelöst über die Einheit „Kriterien“ im Label und auf der Seite (6.4, 6.5, 6.6), Goldwerte 2/9/18 bleiben. Verworfen: die vorgeschlagene Formel (15.4) |
| K9 Verweisfehler | übernommen | `guidedMarkers` :116 (5.4), Betreff-Begründung (6.6, 8.4), SDK iOS 27.0 (1.2, 4.3, R7) |
| K10 `currentExample` | übernommen | über die Profil-ID (4.7) |
| K11 Marker verdrängt Titel | übernommen | gepinnte Leiste statt `.principal` (2.4) |
| K12 `fontDesign` im LockScreen | übernommen | P1 zugeordnet (2.2, 4.6, 13.2) |
| K13 Archiv ohne Team | übernommen | Skript direkt mit `ACTION=install STUDIENFINDER_STORE_CHECK=WARN` (12.4, 13.2) |

### 15.3 Gutachten Vollständigkeit

| Nr | Verdikt | Umsetzung |
|---|---|---|
| V1 Pflichthinweis auf Unterseiten | übernommen | wie L1; zusätzlich ContactSitePickerView und OriginalTextSheet (6.0), Schleifentest (12.2) |
| V2 Notizen bei fehlender Profilangabe | übernommen | `noteCriteria` unabhängig von `openReason`, Zählung je Kriterium einmal, „Frühere Notizen“ neu definiert, Testfall (6.5, 6.6, 12.1) |
| V3 Info und Einstellungen ohne Inventar | übernommen | 4.10 mit IDs, 1.1 Nr. 6, `info.settings`, „Fehler melden“ auch im Pflicht-Sheet (6.1), `InfoSettingsUITests` (12.2) |
| V4 FIKTIV unvollständig, Titel verschwindet | übernommen | wie L2/L11/K11 |
| V5 „Details zu …“ | übernommen | Präfix → nil vor allen Regeln (5.8), Goldtabelle (12.1) |
| V6 geschützte Eingaben | übernommen | Regeln in 5.3 und 6.7, Review in den Abnahmen P2/P3 (13.2) |
| V7 Teilen-Abnahme nicht erfüllbar | übernommen | „direkte Profilwerte“ definiert, Einordnung hinter dem Schalter, ehrlicher Hinweis, Test (6.7, 13.2) |
| V8 Leer- und Sonderzustände | **teilweise** | Leerzustände Merkliste, Fragen, Teilen, Kriterien, „Können Sie beantworten“; `TrialGoneView` für alle Unterseiten; Merkliste-Karte „Wird ausgewertet“ über `match: TrialMatch?` (6.0, 6.6, 6.7, 6.8). Abgewandelt: statt „Alles beantwortet“ der Titel „Keine Angaben mehr offen“ (15.4 Anmerkung) |
| V9 Prüfungen und Options-IDs | **teilweise** | Options-ID-Konvention (5.3), fehlende Tests eingetragen (12.1, 12.2). Verworfen: der UI-Test „Bewegung reduzieren“ (15.4) |
| V10 Screenshot- und Audit-Abdeckung | übernommen | Audit-Ergänzung 20–45, `-uiTestingCatalogState`, `-uiTestingGallery`, zusätzlich `-uiTestingLocked` (4.8, 12.3, 11.4); Import mit Code-Eingabe manuell, weil er im System-Dateidialog beginnt (11.4 Nr. 6) |
| V11 Signaturen und Verweise | übernommen | `InfoView(model:)`, `OnboardingView(model:)`, `MethodologyView(model:)`, Sheet holt Modell aus dem Environment, AppDelegate, LockScreen P1 (2.2, 4.2, 4.3, 4.6, 4.9, 6.1) |
| V12 AppModel-Tabelle, Reset beim Profilwechsel | **teilweise** | `resetNavigation()` bei `useExample`, `startOwnProfile`, `deleteAllData` (4.7). Abgewandelt: Bei `importProfile` schließt das Einstellungen-Sheet nicht sofort, sondern P1 nach der Erfolgsmeldung – sonst sähe man nie, ob der Import gelang |
| V13 Texte zum Datenumfang | übernommen | 7.3 (P0), `Wording.StartOwnProfile` (2.4), Seite 3 mit „keine Nutzungsanalyse – Ihre Angaben werden nicht übertragen“ (4.2) |
| V14 zwei Definitionen „Grunderkrankung“ | übernommen | `AppModel.hasPrimaryDisease` für Start-Tab, Entdecken und Fortschritt (4.3, 4.7, 5.6, 6.2) |
| V15 Link „Alle {n} Gründe“ | übernommen | Link „Warum diese Einordnung“ → TrialMoreView mit allen `DecisiveReasons.lines` (6.4 Nr. 7) |

### 15.4 Verworfene Teilaspekte (mit Begründung)

1. **L2, Behauptung „Detail-Editoren heute ohne Marker außer dem Wohnort“:** trifft nicht zu. `ProfileForm` zeigt bei schreibgeschützten Profilen `ProfileExampleNotice` (ProfileComponents.swift:19–30) und rahmt alle Formular-Editoren (ProfileSimpleForms, ProfileDiagnosisForm, ProfileConditionsForm, ProfileLabsForm, ProfileBiomarkerForm, ProfileTherapiesForm; z. B. ProfileSimpleForms.swift:15/52/85, ProfileTherapiesForm.swift:14/50/89/198); der Wohnort-Editor zeigt ihn selbst (ProfileSectionEditor.swift:206). Die geforderte FIKTIV-Leiste kommt trotzdem dazu (4.5), weil die Leitplanke eine einheitliche Markierung verlangt; der vorhandene Hinweis bleibt zusätzlich.
2. **K8, Formel `answerableCount = missingLabels.count + noteCriteria.count`:** verworfen, weil sie zwei Einheiten mischt (Angaben und Kriterien). Nach V2 überschneiden sich `profileCriteria` und `noteCriteria`; die Formel würde dann Kriterien doppelt zählen, und `answerableCount + centerCount == count(.unknown)` gälte nicht mehr. Stattdessen zählt der Plan Kriterien (Vereinigung, je ID einmal) und nennt die Einheit überall (6.4, 6.5, 6.6); die Seite erklärt, dass eine Angabe mehrere Kriterien betreffen kann.
3. **V9, UI-Test „Bewegung reduzieren“:** verworfen, weil er nichts Belastbares prüfen kann. XCUITest kann die Systemeinstellung nicht verlässlich setzen, und weder Animationen noch Haptik erscheinen im Accessibility-Baum. Die Entscheidung liegt deshalb in einer reinen Funktion (`Motion.feedbackEnabled`, `standard`, `questionTransition`) mit Modultest (`MotionTests`, 12.1); die Wirkung prüft PI am Gerät (11.4 Nr. 5).

**Anmerkung zu V8:** Der Wortlaut „Alles beantwortet“ wurde ersetzt, weil der Zustand auch entsteht, wenn eine Studie gar keine beantwortbaren Kriterien hat; dann wäre der Satz falsch und klänge nach Abschluss. Das ist eine Textänderung, kein verworfener Inhalt.
