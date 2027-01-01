#!/bin/bash
# 처음 한 번: TAW=빈폴더 setup.sh <저장소 경로>.  Godot 4.3, python3(bpy numpy scipy opencv-python-headless pillow scikit-image trimesh fast_simplification) 필요
set -e; H=$(cd "$(dirname "$0")" && pwd); R=$(cd "$1" && pwd); mkdir -p "$TAW"; cd "$TAW"; cp -r "$R/godot-games/sea-ledger" sl; mkdir -p sl/taw out; cp "$H"/godot/* sl/taw/
cp "$R"/godot-games/three-act-war/art/characters/*.png "$R"/godot-games/three-act-war/art/characters/supplements/*.png .; python3 "$H/extract_body.py"
"${GODOT:-godot}" --headless --import --path sl >/dev/null 2>&1 || true; echo 준비 끝
