#!/bin/sh
#  check-store-readiness.sh
#  Studienfinder
#
#  Store-Prüfung für Archive (Product › Archive, ACTION=install). Läuft als Build-Phase „Store-Bereitschaft prüfen“
#  des Targets Studienfinder, nur bei Install-Builds („For install builds only“). Normale Builds – Debug, Release,
#  auch `xcodebuild build` für das eigene iPhone – überspringen die Prüfung.
#
#  Fehler (brechen das Archiv ab):
#  • Katalog-Konfiguration: Die App verwendet `CatalogConfiguration.development`, die Symbole `developmentKeyID` /
#    `developmentPublicKeyBase64` oder den Entwicklungsschlüssel selbst (key_id, Base64) außerhalb von `#if DEBUG` –
#    in den App-Quellen oder als Schlüssel einer anderen Konfiguration in StudienfinderAppKit.
#  • Start-Snapshot: Studienfinder/Resources/Snapshot/manifest.json ist mit dem Entwicklungsschlüssel signiert.
#  • Vorlagen-Platzhalter in ausgelieferten Quellen und Ressourcen (Liste: PLACEHOLDERS unten), z. B.
#    „[support@domain]“, „[Straße und Hausnummer eintragen]“, „PLATZHALTER – vor der Veröffentlichung ersetzen“.
#  Warnung (kein Abbruch): Die Katalog-Konfiguration hat keine baseURL (nil oder leer).
#
#  Geprüft werden Studienfinder/ (nur Textdateien; aus Resources/Snapshot nur NOTICE.txt und manifest.json), Config/,
#  StudienfinderAppKit/Sources/, StudienfinderKit/Sources/StudienfinderCore/ und die Build-Einstellungen in
#  Studienfinder.xcodeproj/project.pbxproj (dort stehen die Info.plist-Texte INFOPLIST_KEY_*, Anzeigename, Bundle-ID).
#  In Swift zählen Zeilenkommentare (`//`) und Code in `#if DEBUG` nicht, weil beides nicht im Release-Build landet.
#  Blockkommentare (`/* */`) werden mitgeprüft.
#  Ausgabe im Xcode-Format „error: …“ / „warning: …“; Exit-Code 1 bei Fehlern.
#
#  Test-Archive (TestFlight intern, Ad Hoc, Development) brauchen ebenfalls Product › Archive. Solange Entwicklungs-
#  schlüssel und Platzhalter bewusst noch drin sind, meldet die Prüfung mit STUDIENFINDER_STORE_CHECK=WARN alles nur
#  als Warnung (laut, mit dem Hinweis, das Archiv nicht im App Store einzureichen) und bricht nicht ab:
#      xcodebuild archive … STUDIENFINDER_STORE_CHECK=WARN
#  oder in Xcode: Target Studienfinder › Build Settings › + › Add User-Defined Setting STUDIENFINDER_STORE_CHECK = WARN
#  (steht dann in project.pbxproj; nach dem Test-Archiv wieder entfernen). Andere Werte (z. B. NO) gelten beim
#  Archivieren nicht: Die Prüfung läuft dann streng, mit einer Warnung zum ignorierten Wert.
#
#  Sandbox (ENABLE_USER_SCRIPT_SANDBOXING = YES): Die Sandbox gibt nur ausdrücklich genannte Pfade frei, bei Ordnern
#  nicht deren Inhalt. Deshalb nennt check-store-readiness.xcfilelist jeden gelesenen Ordner und jede gelesene Datei.
#  Nach neuen, umbenannten oder gelöschten Dateien die Liste neu erzeugen (sonst bricht das Archiv mit Hinweis ab):
#      ios/Scripts/check-store-readiness.sh --update-filelist
#  Nicht lesbare Dateien gelten als Fehler, damit die Prüfung nie unbemerkt leer durchläuft.
#
#  Direkt aufrufen:    ACTION=install ios/Scripts/check-store-readiness.sh
#  Im Build erzwingen: xcodebuild build … DEPLOYMENT_POSTPROCESSING=YES STUDIENFINDER_STORE_CHECK=YES (oder =WARN)

set -u
export LC_ALL=C

if [ -z "${SRCROOT:-}" ]; then
    SRCROOT=$(cd "$(dirname "$0")/.." && pwd) || exit 1
fi

APP_DIR="$SRCROOT/Studienfinder"
SNAPSHOT_DIR="$APP_DIR/Resources/Snapshot"
CONFIG_DIR="$SRCROOT/Config"
APPKIT_DIR="$SRCROOT/StudienfinderAppKit/Sources"
CORE_DIR="$SRCROOT/StudienfinderKit/Sources/StudienfinderCore"
CATALOG_CONFIG_REL="StudienfinderAppKit/Sources/Catalog/CatalogConfiguration.swift"
MANIFEST_REL="Studienfinder/Resources/Snapshot/manifest.json"
NOTICE_REL="Studienfinder/Resources/Snapshot/NOTICE.txt"
PROJECT_REL="Studienfinder.xcodeproj/project.pbxproj"
FILELIST_REL="Scripts/check-store-readiness.xcfilelist"

# Geprüfte Textdateien: alles unter den Quellordnern außer dem Start-Snapshot, aus diesem nur die Texte mit
# sichtbarem Inhalt (NOTICE.txt, manifest.json mit app_status/notices). Weitere Argumente gehen an find, z. B. -print
# oder -exec. Fehlt eine der beiden Snapshot-Dateien, meldet find einen Fehler (Exit-Code ≠ 0).
find_text_files() {
    find "$APP_DIR" "$CONFIG_DIR" "$APPKIT_DIR" "$CORE_DIR" "$SRCROOT/$NOTICE_REL" "$SRCROOT/$MANIFEST_REL" \
        -path "$SNAPSHOT_DIR" -prune -o \
        -type f \( -name '*.swift' -o -name '*.json' -o -name '*.plist' -o -name '*.xcprivacy' -o -name '*.strings' \
            -o -name '*.stringsdict' -o -name '*.xcstrings' -o -name '*.txt' -o -name '*.md' -o -name '*.html' \
            -o -name '*.entitlements' \) "$@"
}

# Einträge der Sandbox-Dateiliste: dieses Skript, die Liste selbst, die Projektdatei, alle durchsuchten Ordner und
# alle geprüften Dateien – sortiert, ohne Dubletten, relativ zu $(SRCROOT).
filelist_entries() {
    {
        find "$APP_DIR" "$CONFIG_DIR" "$APPKIT_DIR" "$CORE_DIR" -path "$SNAPSHOT_DIR" -prune -o -type d -print
        find_text_files -print
        printf '%s\n' "$SRCROOT/Scripts/check-store-readiness.sh" "$SRCROOT/$FILELIST_REL" "$SRCROOT/$PROJECT_REL" \
            "$SRCROOT/$MANIFEST_REL" "$SRCROOT/$NOTICE_REL"
    } | awk -v root="$SRCROOT/" '{ if (index($0, root) == 1) print "$(SRCROOT)/" substr($0, length(root) + 1) }' \
      | sort -u
}

if [ "${1:-}" = "--update-filelist" ]; then
    entries=$(filelist_entries) || exit 1
    printf '%s\n' "$entries" > "$SRCROOT/$FILELIST_REL" || exit 1
    echo "Dateiliste aktualisiert: ios/$FILELIST_REL ($(printf '%s\n' "$entries" | wc -l | tr -d ' ') Einträge)"
    exit 0
fi

# Modus: strict = Fehler brechen ab, warn = Test-Archiv (nur Warnungen), skip = keine Prüfung.
# Archive laufen als ACTION=install; „archive“ steht nur in `xcodebuild -showBuildSettings archive`.
STORE_CHECK="${STUDIENFINDER_STORE_CHECK:-}"
IGNORED_SETTING=""
case "${ACTION:-}" in
    install | archive)
        case "$STORE_CHECK" in
            WARN) MODE=warn ;;
            "" | YES) MODE=strict ;;
            *) MODE=strict; IGNORED_SETTING="$STORE_CHECK" ;;
        esac
        ;;
    *)
        case "$STORE_CHECK" in
            YES) MODE=strict ;;
            WARN) MODE=warn ;;
            *) MODE=skip ;;
        esac
        ;;
esac
if [ "$MODE" = "skip" ]; then
    echo "Store-Prüfung übersprungen (ACTION=${ACTION:-nicht gesetzt}); sie läuft nur beim Archivieren."
    exit 0
fi

# Platzhalter (wörtlich), getrennt durch „|“. Dazu kommt jede Klammer der Form „[… eintragen]“ / „[… ergänzen]“.
# In der App stehen derzeit (Studienfinder/DesignSystem/Wording.swift, Features/Info/LegalPlaceholderViews.swift):
# „PLATZHALTER – vor der Veröffentlichung ersetzen“, „[support@domain]“, „[Rechtsträger eintragen]“,
# „[Straße und Hausnummer eintragen]“, „[PLZ und Ort eintragen]“, „[Geschäftsführung eintragen]“,
# „[Registergericht und Registernummer eintragen]“, „[Name und Anschrift eintragen]“,
# „[Rechtsgrundlage und Details ergänzen]“, „[Anbieter, Speicherdauer der Server-Protokolle eintragen]“,
# „[Hinweis auf Apples Datenschutz ergänzen]“, „[Auskunft, Berichtigung, Löschung, … ergänzen]“.
PLACEHOLDERS='[domain]|@domain]|[support@|[kontakt@|[Firma|[Straße|[Rechtsträger|PLATZHALTER'

# Bekannter Entwicklungsschlüssel, falls er sich nicht aus CatalogConfiguration.swift lesen lässt.
KNOWN_DEV_KEY_ID="cffc6e50eb114e7a"
KNOWN_DEV_PUBLIC_KEY="lUazFXr+yMhamz5EC0yYwfRKYrFeRwLdwhVfIjxBgVU="

ERRORS=0
TEST_ARCHIVE_NOTE="Dieses Archiv NICHT zur App-Store-Prüfung einreichen – nur für TestFlight intern, Ad Hoc oder Development."

# Befundzeilen mit „error:“ werden im Test-Archiv-Modus (warn) zu „warning: [Test-Archiv] …“.
emit() {
    if [ "$MODE" = "warn" ]; then
        printf '%s\n' "$1" | sed 's/^error: /warning: [Test-Archiv] /'
    else
        printf '%s\n' "$1"
    fi
}

error() {
    emit "error: $*"
    ERRORS=$((ERRORS + 1))
}

warning() {
    printf 'warning: %s\n' "$*"
}

# Gibt Befundzeilen aus und zählt die „error:“-Zeilen.
report() {
    [ -n "$1" ] || return 0
    emit "$1"
    found=$(printf '%s\n' "$1" | grep -c '^error:')
    ERRORS=$((ERRORS + found))
}

finish() {
    if [ "$ERRORS" -gt 0 ] && [ "$MODE" = "warn" ]; then
        warning "Store-Prüfung: $ERRORS Problem(e), wegen STUDIENFINDER_STORE_CHECK=WARN nur als Warnung gemeldet. $TEST_ARCHIVE_NOTE"
        exit 0
    fi
    if [ "$ERRORS" -gt 0 ]; then
        printf 'error: Store-Prüfung fehlgeschlagen: %s Problem(e). Dieses Archiv ist nicht für den App Store geeignet (Prüfung: ios/Scripts/check-store-readiness.sh). Für ein reines Test-Archiv (TestFlight intern, Ad Hoc, Development): STUDIENFINDER_STORE_CHECK=WARN.\n' "$ERRORS"
        exit 1
    fi
    echo "Store-Prüfung bestanden."
    exit 0
}

echo "Store-Prüfung (ACTION=${ACTION:-nicht gesetzt}, Modus ${MODE}) in $SRCROOT"
if [ "$MODE" = "warn" ]; then
    warning "Test-Archiv (STUDIENFINDER_STORE_CHECK=WARN): Die Store-Prüfung meldet Probleme nur als Warnung und bricht nicht ab. $TEST_ARCHIVE_NOTE"
fi
if [ -n "$IGNORED_SETTING" ]; then
    warning "STUDIENFINDER_STORE_CHECK=$IGNORED_SETTING gilt beim Archivieren nicht; die Store-Prüfung läuft vollständig. Für ein reines Test-Archiv: STUDIENFINDER_STORE_CHECK=WARN."
fi

for dir in "$APP_DIR" "$CONFIG_DIR" "$APPKIT_DIR" "$CORE_DIR"; do
    if ! ls "$dir" >/dev/null 2>&1; then
        error "Ordner nicht lesbar: $dir – die Store-Prüfung ist so nicht möglich."
    fi
done
[ "$ERRORS" -eq 0 ] || finish

# MARK: Sandbox-Dateiliste aktuell?
#
# Fehlt eine Datei in der Liste, verweigert die Sandbox das Lesen. Der Vergleich nennt die Ursache vorab.

EXPECTED_FILELIST=$(filelist_entries 2>/dev/null)
if ! CURRENT_FILELIST=$(cat "$SRCROOT/$FILELIST_REL" 2>/dev/null); then
    error "Sandbox-Dateiliste nicht lesbar: ios/$FILELIST_REL"
    finish
fi
if [ "$EXPECTED_FILELIST" != "$CURRENT_FILELIST" ]; then
    error "Sandbox-Dateiliste ios/$FILELIST_REL ist veraltet (Dateien neu, umbenannt oder gelöscht). Neu erzeugen mit: ios/Scripts/check-store-readiness.sh --update-filelist"
    { printf '%s\n' "$CURRENT_FILELIST"; echo "--- erwartet ---"; printf '%s\n' "$EXPECTED_FILELIST"; } | awk '
        $0 == "--- erwartet ---" { second = 1; next }
        !second { listed[$0] = 1; next }
        { wanted[$0] = 1; if (!($0 in listed)) print "  fehlt in der Liste: " $0 }
        END { for (entry in listed) if (!(entry in wanted)) print "  nicht mehr vorhanden: " entry }
    ' | head -n 20
    finish
fi

# MARK: Entwicklungsschlüssel aus CatalogConfiguration.swift

if CONFIG_TEXT=$(cat "$SRCROOT/$CATALOG_CONFIG_REL" 2>/dev/null); then
    DEV_KEY_ID=$(printf '%s\n' "$CONFIG_TEXT" \
        | sed -n 's#.*developmentKeyID[[:space:]]*=[[:space:]]*"\([0-9A-Fa-f]*\)".*#\1#p' | head -n 1)
    DEV_PUBLIC_KEY=$(printf '%s\n' "$CONFIG_TEXT" \
        | sed -n 's#.*developmentPublicKeyBase64[[:space:]]*=[[:space:]]*"\([A-Za-z0-9+/=]*\)".*#\1#p' | head -n 1)
else
    error "Katalog-Konfiguration nicht lesbar: $CATALOG_CONFIG_REL"
    DEV_KEY_ID=""
    DEV_PUBLIC_KEY=""
fi
[ -n "$DEV_KEY_ID" ] || DEV_KEY_ID="$KNOWN_DEV_KEY_ID"
[ -n "$DEV_PUBLIC_KEY" ] || DEV_PUBLIC_KEY="$KNOWN_DEV_PUBLIC_KEY"

# MARK: Ausgelieferter Code und Ressourcen
#
# Eine Zeile je Quelltextzeile: Pfad (relativ zu SRCROOT) TAB Zeile TAB Art TAB Text.
# Art: S = Swift (ohne Zeilenkommentar, ohne `#if DEBUG`), D = Definition von `CatalogConfiguration.development`
# in CatalogConfiguration.swift, R = andere Ressource (unverändert), P = Build-Einstellung aus project.pbxproj.
#
# D reicht von `static let/var development` bis zum Ende des Ausdrucks: über Zeilenumbrüche nach `=` oder nach der
# Typangabe hinweg, bis sich die erste geöffnete Klammer ((, {, [; außerhalb von "…") wieder schließt. Endet die
# Definition nicht erkennbar (offen bis zur nächsten static-Deklaration oder zum Dateiende), gelten ihre Zeilen als
# normaler Code (S) – lieber Fehlalarm als Lücke.

SCAN_AWK='
function trim(s) { sub(/\r$/, "", s); sub(/^[[:blank:]]+/, "", s); sub(/[[:blank:]]+$/, "", s); return s }
function skipping(   i) { for (i = 1; i <= depth; i++) if (skip[i]) return 1; return 0 }
function count(s, ch,   n, i) { n = 0; for (i = 1; i <= length(s); i++) if (substr(s, i, 1) == ch) n++; return n }
function flush(as,   i) { for (i = 1; i <= nbuf; i++) print bufrel[i] "\t" bufln[i] "\t" as "\t" buf[i]; nbuf = 0; indev = 0 }
FNR == 1 {
    if (indev) flush("S")
    rel = FILENAME
    if (index(rel, root) == 1) rel = substr(rel, length(root) + 1)
    swift = (rel ~ /\.swift$/)
    depth = 0; indev = 0; nbuf = 0
}
END { if (indev) flush("S") }
!swift { print rel "\t" FNR "\tR\t" $0; next }
{
    line = $0
    t = trim(line)
    if (t ~ /^#if([[:blank:](!]|$)/) {
        cond = trim(substr(t, 4)); sub(/[[:blank:]]*\/\/.*$/, "", cond)
        depth++
        if (cond == "DEBUG") { kind[depth] = "debug"; skip[depth] = 1 }
        else if (cond == "!DEBUG") { kind[depth] = "release"; skip[depth] = 0 }
        else { kind[depth] = "other"; skip[depth] = 0 }
        next
    }
    if (t ~ /^#else/) { if (depth > 0) skip[depth] = (kind[depth] == "release"); next }
    if (t ~ /^#endif/) { if (depth > 0) depth--; next }
    if (skipping()) next
    sub(/(^|[[:blank:]])\/\/.*$/, "", line)
    if (line !~ /[^[:blank:]]/) next
    # Eine weitere static-Deklaration gehört nie zur Definition: Abschnitt abbrechen, Zeilen als Code prüfen.
    if (indev && line ~ /(^|[^A-Za-z0-9_])static[[:blank:]]+(let|var|func)[[:blank:]]/) flush("S")
    if (rel == devfile && !indev && line ~ /static[[:blank:]]+(let|var)[[:blank:]]+development[[:blank:]]*([:={]|$)/) {
        indev = 1; nbuf = 0; level = 0; opened = 0; assigned = 0
    }
    if (indev) {
        nbuf++; buf[nbuf] = line; bufln[nbuf] = FNR; bufrel[nbuf] = rel
        bare = line; gsub(/"([^"\\]|\\.)*"/, "\"\"", bare)
        o = count(bare, "(") + count(bare, "{") + count(bare, "[")
        level += o - count(bare, ")") - count(bare, "}") - count(bare, "]")
        if (o > 0) opened = 1
        if (index(bare, "=") > 0) assigned = 1
        # Ende: erste Klammer wieder geschlossen, oder Zuweisung ohne Klammer, die nicht mit „=“ weitergeht.
        if (opened ? level <= 0 : (assigned && bare !~ /=[[:blank:]]*$/)) flush("D")
        next
    }
    print rel "\t" FNR "\tS\t" line
}
'

# Build-Einstellungen (Abschnitt XCBuildConfiguration) aus project.pbxproj, Art P. Mit GENERATE_INFOPLIST_FILE
# stehen sichtbare Info.plist-Texte (INFOPLIST_KEY_NSFaceIDUsageDescription, INFOPLIST_KEY_CFBundleDisplayName …)
# nur hier, nicht in Config/Info.plist.
PROJECT_AWK='
/\/\* Begin XCBuildConfiguration section \*\// { section = 1; next }
/\/\* End XCBuildConfiguration section \*\// { section = 0; next }
section && /[^[:blank:]]/ { line = $0; sub(/^[[:blank:]]+/, "", line); print rel "\t" FNR "\tP\t" line; seen++ }
END { if (!seen) exit 3 }
'

CODE=$(find_text_files -exec awk -v root="$SRCROOT/" -v devfile="$CATALOG_CONFIG_REL" "$SCAN_AWK" {} +)
SCAN_STATUS=$?
PROJECT_CODE=$(awk -v rel="$PROJECT_REL" "$PROJECT_AWK" "$SRCROOT/$PROJECT_REL" 2>/dev/null)
PROJECT_STATUS=$?

if [ "$SCAN_STATUS" -ne 0 ]; then
    error "Quellen konnten nicht vollständig gelesen werden (Exit-Code $SCAN_STATUS) – Store-Prüfung unvollständig. In der Build-Sandbox: Dateiliste neu erzeugen mit ios/Scripts/check-store-readiness.sh --update-filelist"
fi
if [ "$PROJECT_STATUS" -ne 0 ]; then
    error "Build-Einstellungen nicht lesbar oder leer: $PROJECT_REL (Exit-Code $PROJECT_STATUS) – Store-Prüfung unvollständig."
fi
case "$CODE" in
    *"Studienfinder/App/"*) ;;
    *) error "Keine App-Quellen gefunden unter $APP_DIR – Store-Prüfung unvollständig." ;;
esac
case "$CODE" in
    *"$CATALOG_CONFIG_REL"*) ;;
    *) error "Katalog-Konfiguration nicht gefunden: $CATALOG_CONFIG_REL – Store-Prüfung unvollständig." ;;
esac
case "$CODE" in
    *"$NOTICE_REL"*) ;;
    *) error "Quellen- und Lizenzhinweise nicht gefunden: $NOTICE_REL – Store-Prüfung unvollständig." ;;
esac
[ "$ERRORS" -eq 0 ] || finish
CODE=$(printf '%s\n%s\n' "$CODE" "$PROJECT_CODE")

# MARK: 1. Entwicklungsschlüssel in der Katalog-Konfiguration

# Das Snapshot-Manifest nennt seine key_id selbst; das prüft Abschnitt 2 mit eigener Meldung.
DEV_FINDINGS=$(printf '%s\n' "$CODE" | awk -v id="$DEV_KEY_ID" -v key="$DEV_PUBLIC_KEY" -v devfile="$CATALOG_CONFIG_REL" \
    -v manifest="$MANIFEST_REL" '
BEGIN { FS = "\t" }
{
    rel = $1; ln = $2; art = $3
    code = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", code)
    literal = (index(code, id) > 0 || index(code, key) > 0)
}
art == "D" || rel == manifest { next }
rel == devfile && code ~ /static[[:blank:]]+(let|var)[[:blank:]]+development(KeyID|PublicKeyBase64)[[:blank:]]*[:=]/ { next }
{
    symbol = 0
    if (art == "S" && (rel ~ /^Studienfinder\// || rel ~ /^StudienfinderAppKit\/Sources\/Catalog\//))
        symbol = (code ~ /(^|[^A-Za-z0-9_])development(KeyID|PublicKeyBase64)?([^A-Za-z0-9_]|$)/)
    if (!symbol && !literal) next
    gsub(/^[[:blank:]]+|[[:blank:]]+$/, "", code)
    printf "error: Store-Build nutzt den Entwicklungsschlüssel des Katalogs (key_id %s). Für den Store eine Produktionskonfiguration mit eigenem Schlüssel verwenden, die Entwicklung nur unter #if DEBUG. Fundstelle %s:%s: %s\n", id, rel, ln, code
}
')
report "$DEV_FINDINGS"

# MARK: 2. Start-Snapshot mit Entwicklungsschlüssel signiert

if SNAPSHOT_KEY_IDS=$(sed -n 's#.*"key_id"[[:space:]]*:[[:space:]]*"\([^"]*\)".*#\1#p' "$SRCROOT/$MANIFEST_REL" 2>/dev/null); then
    SNAPSHOT_KEY_ID=$(printf '%s\n' "$SNAPSHOT_KEY_IDS" | tail -n 1)
    if [ -z "$SNAPSHOT_KEY_ID" ]; then
        error "Start-Snapshot ohne key_id: $MANIFEST_REL"
    elif [ "$SNAPSHOT_KEY_ID" = "$DEV_KEY_ID" ]; then
        error "Start-Snapshot ist mit dem Entwicklungsschlüssel signiert (key_id $DEV_KEY_ID): $MANIFEST_REL – vor dem Store-Release mit dem Produktionsschlüssel neu erzeugen."
    fi
else
    error "Start-Snapshot fehlt oder ist nicht lesbar: $MANIFEST_REL"
fi

# MARK: 3. Vorlagen-Platzhalter

PLACEHOLDER_FINDINGS=$(printf '%s\n' "$CODE" | awk -v list="$PLACEHOLDERS" '
BEGIN { FS = "\t"; n = split(list, fixed, "|") }
{
    rel = $1; ln = $2
    code = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", code)
    found = ""
    for (i = 1; i <= n; i++) if (index(code, fixed[i]) > 0) found = found (found == "" ? "" : ", ") "„" fixed[i] "“"
    if (match(code, /\[[^]"]*(eintragen|ergänzen)\]/)) found = found (found == "" ? "" : ", ") "„" substr(code, RSTART, RLENGTH) "“"
    if (found == "") next
    gsub(/^[[:blank:]]+|[[:blank:]]+$/, "", code)
    printf "error: Vorlagen-Platzhalter %s in ausgelieferter Datei, vor dem Store-Release ersetzen. Fundstelle %s:%s: %s\n", found, rel, ln, code
}
')
report "$PLACEHOLDER_FINDINGS"

# MARK: 4. baseURL (nur Warnung)
#
# Sucht in Swift-Code außerhalb von `.development` nach `CatalogConfiguration(` mit dem Argument `baseURL:`.
# Ausgabe: Anzahl mit Wert, Anzahl mit nil/leer, Fundstellen mit nil/leer.

BASEURL_RESULT=$(printf '%s\n' "$CODE" | awk '
BEGIN { FS = "\t"; pending = 0; withValue = 0; withoutValue = 0; where = "" }
$3 != "S" { next }
{
    code = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", code)
    if (pending > 0) { buffer = buffer " " code; pending-- }
    else if (code ~ /CatalogConfiguration\(/ && code !~ /init\(/) { buffer = code; pending = 6; at = $1 ":" $2 }
    else next
    p = index(buffer, "baseURL:")
    if (p == 0) next
    value = substr(buffer, p + 8); sub(/^[[:blank:]]+/, "", value)
    if (value ~ /^nil([^A-Za-z0-9_]|$)/ || value ~ /^URL\(string:[[:blank:]]*""[[:blank:]]*\)/) { withoutValue++; where = where " " at }
    else withValue++
    pending = 0; buffer = ""
}
END { printf "%d\t%d\t%s\n", withValue, withoutValue, where }
')
BASEURL_WITH=$(printf '%s\n' "$BASEURL_RESULT" | cut -f 1)
BASEURL_WITHOUT=$(printf '%s\n' "$BASEURL_RESULT" | cut -f 2)
BASEURL_WHERE=$(printf '%s\n' "$BASEURL_RESULT" | cut -f 3)
# Wählt die App selbst `.development` (ohne baseURL)?
APP_SELECTS_DEVELOPMENT=$(printf '%s\n' "$CODE" | awk '
BEGIN { FS = "\t" }
$3 == "S" && $1 ~ /^Studienfinder\// {
    code = $0; sub(/^[^\t]*\t[^\t]*\t[^\t]*\t/, "", code)
    if (code ~ /(^|[^A-Za-z0-9_])development([^A-Za-z0-9_]|$)/) { print "ja"; exit }
}
')

if [ -n "$APP_SELECTS_DEVELOPMENT" ]; then
    warning "Katalog ohne baseURL (nil): Die Entwicklungskonfiguration hat keine baseURL. Die App kann den Studienkatalog nicht aktualisieren und zeigt nur den mitgelieferten Start-Snapshot, bis er abläuft."
elif [ "${BASEURL_WITHOUT:-0}" -gt 0 ]; then
    warning "Katalog ohne baseURL (nil oder leer) bei${BASEURL_WHERE}: Die App kann den Studienkatalog nicht aktualisieren und zeigt nur den mitgelieferten Start-Snapshot, bis er abläuft."
elif [ "${BASEURL_WITH:-0}" -eq 0 ]; then
    warning "Keine Katalog-Konfiguration mit baseURL gefunden (baseURL = nil): Die App kann den Studienkatalog nicht aktualisieren und zeigt nur den mitgelieferten Start-Snapshot, bis er abläuft."
fi

finish
