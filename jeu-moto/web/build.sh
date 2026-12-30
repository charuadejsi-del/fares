#!/bin/sh
# Exporte la version navigateur : web/build.sh <dossier de sortie>   (a lancer depuis jeu-moto/)
set -e
OUT=${1:-build/site}; T=$(mktemp -d); rm -rf "$OUT"; mkdir -p "$OUT" "$T/m" "$T/p"
godot --headless --path . --export-release "Web" "$T/m/index.html" >"$T/m.log" 2>&1 || { tail -20 "$T/m.log"; exit 1; }
godot --headless --path . --export-release "WebPC" "$T/p/index.html" >"$T/p.log" 2>&1 || { tail -20 "$T/p.log"; exit 1; }
test -s "$T/m/index.wasm"; cp "$T/m/index.html" "$T/m/index.js" "$T/m/index.wasm" "$T/m/index.icon.png" "$OUT/"; cp "$T"/m/index.audio*.js "$OUT/"
gzip -9 -c "$T/m/index.pck" >"$OUT/mobile.pck.gz"; gzip -9 -c "$T/p/index.pck" >"$OUT/pc.pck.gz"
V=$(cat "$OUT/index.html" "$OUT/index.js" "$OUT/mobile.pck.gz" | cksum | cut -d' ' -f1)
printf 'window.DZ_VERSION="%s";window.DZ_SIZE={"mobile.pck.gz":%s,"pc.pck.gz":%s};\n' "$V" "$(wc -c <"$OUT/mobile.pck.gz")" "$(wc -c <"$OUT/pc.pck.gz")" >"$OUT/version.js"
rm -rf "$T"; ls -la "$OUT"
