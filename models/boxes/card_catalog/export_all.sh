#!/usr/bin/env bash
# Export box, lid and inlay STLs for presets in rounded_box.json (the one list
# of presets), each preset into its own folder:
#   out/full/box.stl, out/full/lid.stl, out/full/inlay.stl + preview.png,
#   and assembled.stl (the box closed - for looking at, not for printing)
#   and assembled.obj + .mtl (the same, as Wavefront OBJ, flat-shaded, for previews)
#   and assembled.jas (the same, for Cheetah3D, flat-shaded)
#   (the preview also shows the box closed)
# (preset "short full" -> out/short_full/...). Divider-card STLs from
# make_dividers.py land in out/<preset>/cards/.
#
# usage: ./export_all.sh [--all] [--out DIR] [--format F] [PRESET ...]
#   PRESET     presets to export (default: full)
#   --all      every preset in rounded_box.json
#   --out DIR  default: out/ (gitignored)
#   --format   default: binstl (asciistl for comparing exports)
#
# Run it after ANY change to rounded_box.scad or rounded_box.json, so no
# exported file is ever stale. Exits non-zero if any export fails or warns.
# (Divider stands are not exported for now - still being designed.)
set -euo pipefail
shopt -s nullglob

HERE=$(cd "$(dirname "$0")" && pwd)
OUT=$HERE/out
FORMAT=binstl
ALL=0
presets=()
while [ $# -gt 0 ]; do
    case $1 in
        --all)    ALL=1 ;;
        --out)    OUT=$2; shift ;;
        --format) FORMAT=$2; shift ;;
        -*)       echo "unknown option $1" >&2; exit 1 ;;
        *)        presets+=("$1") ;;
    esac
    shift
done

OPENSCAD=${OPENSCAD:-$HOME/Applications/OpenSCAD.app/Contents/MacOS/OpenSCAD}
if [ ! -x "$OPENSCAD" ]; then
    OPENSCAD=$(command -v openscad || command -v OpenSCAD || true)
fi
[ -n "$OPENSCAD" ] || { echo "OpenSCAD not found; set OPENSCAD=/path/to/openscad" >&2; exit 1; }

known=()
while IFS= read -r p; do known+=("$p"); done < <(
    python3 -c 'import json, sys
for name in json.load(open(sys.argv[1]))["parameterSets"]: print(name)' "$HERE/rounded_box.json")
if [ $ALL = 1 ]; then
    presets=("${known[@]}")
elif [ ${#presets[@]} = 0 ]; then
    presets=(full)
fi
for p in "${presets[@]}"; do
    case " ${known[*]} " in *" $p "*) ;; *) echo "No preset \"$p\"; have: ${known[*]}" >&2; exit 1 ;; esac
done

fail=0
for preset in "${presets[@]}"; do
    slug=$(printf '%s' "$preset" | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/_/g; s/^_+|_+$//g')
    dir="$OUT/$slug"
    mkdir -p "$dir"
    bad=0
    for part in box lid inlay assembled; do
        if log=$("$OPENSCAD" -o "$dir/$part.stl" --export-format "$FORMAT" --backend=manifold \
                    -p "$HERE/rounded_box.json" -P "$preset" -D "part=\"$part\"" \
                    "$HERE/rounded_box.scad" 2>&1) \
           && ! grep -qE 'WARNING:|ERROR:' <<<"$log"; then
            echo "ok    $slug/$part.stl"
            # pass on print instructions the model echoes (e.g. the window pause height)
            if [ "$part" = lid ]; then
                sed -nE 's/^ECHO: "(.*)"$/      \1/p' <<<"$log"
            fi
        else
            echo "FAIL  $slug/$part.stl  (preset \"$preset\")"
            grep -E 'WARNING:|ERROR:' <<<"$log" | sed 's/^/      /' || true
            fail=1; bad=1
            rm -f "$dir/$part.stl"     # never leave a stale one behind
        fi
    done
    # closed height H = inner_h + 2*floor_t, for the assembled view
    h=$(python3 -c 'import json, sys
v = json.load(open(sys.argv[1]))["parameterSets"][sys.argv[2]]
print(float(v["inner_h"]) + 2*float(v["floor_t"]))' "$HERE/rounded_box.json" "$preset")
    if [ $bad = 0 ]; then     # previews only from a complete, fresh set
        "$HERE/make_preview.py" --assembled "$h" "$dir" || fail=1
        # assembled.obj + .mtl: the box closed, flat-shaded, for previews
        "$HERE/make_obj.py" "$h" "$dir" || fail=1
        # assembled.jas: the same for Cheetah3D, flat shaded
        "$HERE/make_jas.py" "$h" "$dir" || fail=1
    else
        rm -f "$dir"/preview.png "$dir"/assembled.obj "$dir"/assembled.mtl "$dir"/assembled.jas
        echo "skip  $slug previews (a part failed)"
    fi
    for f in "$dir"/*.stl; do
        case $(basename "$f") in box.stl|lid.stl|inlay.stl|assembled.stl) ;;
            *) echo "stray $slug/$(basename "$f")  (not made by this script; delete if old)" ;; esac
    done
done

exit $fail
