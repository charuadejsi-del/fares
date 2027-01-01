#!/bin/sh
# Exporte la version navigateur : web/build.sh <dossier de sortie>   (a lancer depuis jeu-moto/)
set -e
case "$(godot --version)" in 4.7*) ;; *) echo "Godot 4.7 attendu, trouve : $(godot --version)"; exit 1;; esac      # une autre version abime le cache d'import (pilote sans squelette)
OUT=${1:-build/site}; T=$(mktemp -d); rm -rf "$OUT"; mkdir -p "$OUT" "$T/m" "$T/p"
godot --headless --path . --export-release "Web" "$T/m/index.html" >"$T/m.log" 2>&1 || { tail -20 "$T/m.log"; exit 1; }
godot --headless --path . --export-release "WebPC" "$T/p/index.html" >"$T/p.log" 2>&1 || { tail -20 "$T/p.log"; exit 1; }
test -s "$T/m/index.wasm"; cp "$T/m/index.html" "$T/m/index.js" "$T/m/index.wasm" "$T/m/index.icon.png" "$OUT/"; cp "$T"/m/index.audio*.js "$OUT/"
cp assets/cover.jpg "$OUT/"      # image derriere la barre de chargement
gzip -9 -c "$T/m/index.pck" >"$OUT/mobile.pck.gz"; gzip -9 -c "$T/p/index.pck" >"$OUT/pc.pck.gz"
V=$(cat "$OUT/index.html" "$OUT/index.js" "$OUT/mobile.pck.gz" "$OUT/pc.pck.gz" | cksum | cut -d' ' -f1)
SM=$(wc -c <"$OUT/mobile.pck.gz"); SP=$(wc -c <"$OUT/pc.pck.gz"); NM=0; NP=0
FM=$(wc -c <"$T/m/index.pck"); FP=$(wc -c <"$T/p/index.pck")      # tailles decompressees : la page reserve la memoire une seule fois
sed -i 's/FS\.writeFile(path,new Uint8Array(buffer))}/FS.writeFile(path,new Uint8Array(buffer),{canOwn:true})}/' "$OUT/index.js"; grep -q 'canOwn:true})}' "$OUT/index.js"      # le paquet n'est pas recopie : 130 Mo de moins au demarrage
# taille de l'image et place des doigts : demandees a la page, qui tourne le jeu quand le telephone reste debout
sed -i 's/width=Math\.floor(window\.innerWidth\*scale);height=Math\.floor(window\.innerHeight\*scale)/const dzE=window.dzEcran();width=Math.floor(dzE[0]*scale);height=Math.floor(dzE[1]*scale)/; s/computePosition:function(evt,rect){const canvas=GodotConfig\.canvas;/computePosition:function(evt,rect){const canvas=GodotConfig.canvas;if(window.dzPose){return window.dzPose(evt,canvas)}/' "$OUT/index.js"
grep -q 'window.dzEcran()' "$OUT/index.js"; grep -q 'window.dzPose(evt,canvas)' "$OUT/index.js"
for k in mobile pc; do split -b 45000000 -a 2 -d "$OUT/$k.pck.gz" "$T/$k."; i=0; for f in "$T/$k".[0-9][0-9]; do mv "$f" "$OUT/$k.pck.gz.$i"; i=$((i+1)); done; rm "$OUT/$k.pck.gz"; [ $k = pc ] && NP=$i || NM=$i; done
printf 'window.DZ_VERSION="%s";window.DZ_SIZE={"mobile.pck.gz":%s,"pc.pck.gz":%s};window.DZ_PARTS={"mobile.pck.gz":%s,"pc.pck.gz":%s};window.DZ_FULL={"mobile.pck.gz":%s,"pc.pck.gz":%s};\n' "$V" "$SM" "$SP" "$NM" "$NP" "$FM" "$FP" >"$OUT/version.js"
rm -rf "$T"; ls -la "$OUT"
