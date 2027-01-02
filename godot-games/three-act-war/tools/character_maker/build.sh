#!/bin/bash
# 사람 캐릭터: build.sh <이름>   소품: build.sh prop <이름>
set -e; H=$(cd "$(dirname "$0")" && pwd); export TAW=${TAW:?작업 폴더를 TAW 로 지정}; cd "$TAW"; export PYTHONPATH=$H
if [ "$1" = prop ]; then python3 "$H/props.py" "$H/props/$2.json"; exit; fi
free=$(df -Pm . | tail -1 | awk '{print $4}'); [ "$free" -ge 150 ] || { echo "공간 부족: ${free}MB 남음(150MB 필요)"; exit 1; }
python3 "$H/make.py" "$H/recipes/$1.json"; python3 "$H/cast.py" "$H/recipes/$1.json"; python3 "$H/make.py" "$H/recipes/$1.json" --lite; python3 "$H/cast.py" "$H/recipes/$1.json" --lite; python3 "$H/atlas.py" "$1"
ID=$1 timeout 240 xvfb-run -a "${GODOT:-godot}" --fixed-fps 20 --path sl res://taw/export.tscn 2>&1 | grep -a "GLB\|모션\|골반\|SCRIPT ERR" || true
[ -n "$KEEP" ] || bash "$H/tidy.sh" "$1"
