#!/bin/bash
# Baut die Module der Engine für den Browser nach modul/: StudienfinderWeb.wasm für die Seite und
# StudienfinderWebSuite.wasm für die gemeinsamen Testfälle. Läuft auf Linux (x86_64) mit Docker, etwa fünf Minuten.
set -euo pipefail
cd "$(dirname "$0")/../.."

# `swift sdk install` prüft die Prüfsumme und installiert, stürzt danach auf Linux aber beim Beenden ab (Exit 134).
# Entscheidend ist deshalb, ob das SDK danach in der Liste steht.
docker run --rm -v "$PWD:/quelle" -w /quelle swift:6.4.4 bash -euc '
  swift sdk install https://download.swift.org/swift-6.4.4-release/wasm-sdk/swift-6.4.4-RELEASE/swift-6.4.4-RELEASE_wasm.artifactbundle.tar.gz \
    --checksum 01e9c7af493f398d545050d5279901fff0fd9f3d0bd2fb345fd5ea862063a734 || true
  swift sdk list | grep -x swift-6.4.4-RELEASE_wasm
  swift build --package-path web/engine --swift-sdk swift-6.4.4-RELEASE_wasm -c release -Xswiftc -Osize'

# wasm-opt macht aus gut 19 MB je Modul gut 8 MB, gepackt übertragen sind es gut 3 MB.
werkzeug=$(mktemp -d)
curl -fsSL -o "$werkzeug/binaryen.tar.gz" https://github.com/WebAssembly/binaryen/releases/download/version_134.a/binaryen-version_134.a-x86_64-linux.tar.gz
echo "1d36402f83ccef82f7d53ed5cc4a1f55b73b4e9e141e469397cdcdc33d46f6dd  $werkzeug/binaryen.tar.gz" | sha256sum -c
tar -xzf "$werkzeug/binaryen.tar.gz" -C "$werkzeug" --strip-components=1
mkdir -p modul
for datei in web/engine/.build/out/Products/Release-webassembly-wasm32/*.wasm; do
  "$werkzeug/bin/wasm-opt" -Oz --strip-debug --strip-producers --strip-target-features "$datei" -o "modul/$(basename "$datei")"
  ls -la "$datei" "modul/$(basename "$datei")"
done
