#!/usr/bin/env bash
# Optional offline static prop benchmark only; no network or asset promotion.
set -euo pipefail
if [[ $# != 4 ]]; then echo "Usage: $0 MESHOPT_V025_CHECKOUT SOURCE.glb EXPECTED_SHA256 NEW_OUTPUT_DIR" >&2; exit 2; fi
here="$(cd -- "$(dirname -- "$0")" && pwd)"
lib="$(realpath "$1")"; source="$(realpath "$2")"; out="$(realpath -m "$4")"
[[ "$(sha256sum "$source" | cut -d' ' -f1)" == "$3" ]]
[[ "$(git -C "$lib" rev-parse HEAD)" == 6daea4695c48338363b08022d2fb15deaef6ac09 ]]
[[ -z "$(git -C "$lib" status --porcelain --untracked-files=all)" ]]
[[ "$(sha256sum "$lib/LICENSE.md" | cut -d' ' -f1)" == e4a26033e3551fb2722888949fbb41e77aee628e8e8f04dcffeee301aa7e5634 ]]
mkdir "$out"
c++ -O2 -std=c++17 -shared -fPIC -I"$lib/src" "$here/prop_meshopt.cpp" "$lib"/src/*.cpp -o "$out/prop_meshopt.so"
python3 "$here/prop_meshopt.py" "$source" "$out/result" --lib "$out/prop_meshopt.so"
