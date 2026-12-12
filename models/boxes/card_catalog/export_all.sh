#!/usr/bin/env bash
# Export box, lid and inlay STLs for every preset in rounded_box.json (the one
# list of presets). File names come from the preset names:
#   "short full" -> short_full_box.stl, short_full_lid.stl, short_full_inlay.stl
#
# usage: ./export_all.sh [outdir] [format]
#   outdir  default: this folder
#   format  default: binstl (asciistl for scratch/verify/compare.py)
#
# Run it after ANY change to rounded_box.scad or rounded_box.json, so no
# exported file is ever stale. Exits non-zero if any export fails or warns.
set -euo pipefail
shopt -s nullglob

HERE=$(cd "$(dirname "$0")" && pwd)
OUT=${1:-$HERE}
FORMAT=${2:-binstl}
mkdir -p "$OUT"

OPENSCAD=${OPENSCAD:-$HOME/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD}
if [ ! -x "$OPENSCAD" ]; then
    OPENSCAD=$(command -v openscad || command -v OpenSCAD || true)
fi
[ -n "$OPENSCAD" ] || { echo "OpenSCAD not found; set OPENSCAD=/path/to/openscad" >&2; exit 1; }

presets=()
while IFS= read -r p; do presets+=("$p"); done < <(
    python3 -c 'import json, sys
for name in json.load(open(sys.argv[1]))["parameterSets"]: print(name)' "$HERE/rounded_box.json")
[ ${#presets[@]} -gt 0 ] || { echo "No presets in rounded_box.json" >&2; exit 1; }

fail=0
written=()
for preset in "${presets[@]}"; do
    slug=$(printf '%s' "$preset" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/_/g; s/^_+|_+$//g')
    for part in box lid inlay; do
        name="${slug}_${part}.stl"
        written+=("$name")
        if log=$("$OPENSCAD" -o "$OUT/$name" --export-format "$FORMAT" --backend=manifold \
                    -p "$HERE/rounded_box.json" -P "$preset" -D "part=\"$part\"" \
                    "$HERE/rounded_box.scad" 2>&1) \
           && ! grep -qE 'WARNING:|ERROR:' <<<"$log"; then
            echo "ok    $name"
        else
            echo "FAIL  $name  (preset \"$preset\")"
            grep -E 'WARNING:|ERROR:' <<<"$log" | sed 's/^/      /' || true
            fail=1
        fi
    done
done

# STLs here that no preset produces (renamed or deleted presets) - report only
for f in "$OUT"/*.stl; do
    b=$(basename "$f")
    case " ${written[*]} " in *" $b "*) ;; *) echo "stray $b  (no preset makes this; delete if old)";; esac
done

exit $fail
