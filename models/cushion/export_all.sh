#!/bin/bash
# Rebuild everything: envelope -> cradle per preset -> STL + preview.png.
# Fails on any OpenSCAD WARNING/ERROR. Run after ANY change to data/ or tools/.
set -euo pipefail
shopt -s nullglob
cd "$(dirname "$0")"
OSC=${OPENSCAD:-OpenSCAD}
mkdir -p out scratch

check() {  # $1 = log file
  if grep -E "WARNING:|ERROR:" "$1"; then echo "FAILED (see $1)"; exit 1; fi
}

python3 tools/model.py
python3 tools/proxy.py scratch/figure_proxy.scad
$OSC -o scratch/figure_proxy.stl --export-format binstl --backend=manifold scratch/figure_proxy.scad > scratch/proxy.log 2>&1
check scratch/proxy.log

presets=$(python3 -c "import json; print(' '.join(json.load(open('data/cradle_presets.json'))['presets']))")
for p in $presets; do
  d="out/$p"
  mkdir -p "$d"
  python3 tools/cradle.py "$p" "$d"
  $OSC -o "$d/cradle.stl" --export-format binstl --backend=manifold "$d/cradle.scad" > "$d/export.log" 2>&1
  check "$d/export.log"
  grep "ECHO:" "$d/export.log" || true
  # preview: cradle alone (left) and with the rough figure proxy (right)
  cat > scratch/preview_$p.scad <<SCAD
color("SkyBlue") import("../$d/cradle.stl");
translate([75,0,0]) { color("SkyBlue") import("../$d/cradle.stl"); color("Ivory") import("figure_proxy.stl"); }
SCAD
  $OSC -o "$d/preview.png" --render --imgsize=3000,2000 --colorscheme=Tomorrow --projection=p \
    --camera=30,40,0,45,0,10,260 --backend=manifold scratch/preview_$p.scad > scratch/preview.log 2>&1
  check scratch/preview.log
  for f in "$d"/*; do
    case "$(basename "$f")" in cradle.scad|cradle.stl|export.log|preview.png) ;; *) echo "STRAY: $f";; esac
  done
  echo "  -> $d/cradle.stl, $d/preview.png"
done
for d in out/*/; do
  name=$(basename "$d"); case " $presets " in *" $name "*) ;; *) echo "STRAY folder (not a preset): $d";; esac
done
