#!/usr/bin/env bash
# Optional offline authoring benchmark only. No network, game export, or automatic asset promotion.
set -euo pipefail
if [[ $# != 5 ]]; then
  echo "Usage: $0 GODOT4.3 MESHOPT_V025_CHECKOUT COLOR_ATLAS NORMAL_ATLAS NEW_OUTPUT_DIR" >&2; exit 2
fi
here="$(cd -- "$(dirname -- "$0")" && pwd)"
godot="$(realpath "$1")"; meshopt="$(realpath "$2")"; color="$(realpath "$3")"; normal="$(realpath "$4")"
out="$(realpath -m "$5")"
[[ "$("$godot" --version)" == 4.3.stable.* ]] || { echo "Requires target Godot 4.3 stable"; exit 2; }
[[ "$(git -C "$meshopt" rev-parse HEAD)" == 6daea4695c48338363b08022d2fb15deaef6ac09 ]]
[[ -z "$(git -C "$meshopt" status --porcelain --untracked-files=all)" ]]
[[ "$(sha256sum "$meshopt/LICENSE.md" | cut -d' ' -f1)" == e4a26033e3551fb2722888949fbb41e77aee628e8e8f04dcffeee301aa7e5634 ]]
mkdir "$out" # refuse overwrite
cp "$here/project.godot" "$here/interior_producer.gd" "$here/meshopt_probe.gd" "$out/"
cd "$out"
c++ -O2 -std=c++17 -I"$meshopt/src" "$here/meshopt_bench.cpp" "$meshopt"/src/*.cpp -o meshopt_bench
# Execute in caller-owned graphics display if available; otherwise only headless geometry/physics.
render=(--headless); extra=()
if [[ -n "${DISPLAY:-}" ]]; then render=(--rendering-method gl_compatibility --audio-driver Dummy); extra=(render); fi
"$godot" "${render[@]}" --path . --script meshopt_probe.gd -- export "$color" "$normal" "${extra[@]}" >export.log 2>&1
grep -Fx "MESHOPT_PROBE_PASS export" export.log
./meshopt_bench *.raw >metrics.csv
"$godot" "${render[@]}" --path . --script meshopt_probe.gd -- replay "$color" "$normal" "${extra[@]}" >replay.log 2>&1
grep -Fx "MESHOPT_PROBE_PASS replay" replay.log
# No approval or application follows from this diagnostic.
