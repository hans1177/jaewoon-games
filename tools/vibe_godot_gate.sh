#!/usr/bin/env bash
# 제작기 결과물 고도(Godot 4.3) 관문 (오너 2026-12-25 "제작기도 고도 지원 하도록 모두 자동화 체크").
# 로블록스판·스팀판 공용 자산이라 블렌더 자체 검수 뒤 고도에서도 실제로 열려야 제출한다.
# 사용: tools/vibe_godot_gate.sh <GLB 폴더> [--rigged] [--prune] [--kind=animal|town_prop|field_backdrop|character]
#   --rigged : 뼈(Skeleton3D)와 동작(AnimationPlayer)이 꼭 있어야 한다(동물·사람)
#   --prune  : 실패한 GLB 와 같은 이름 .json 을 폴더에서 빼서 제출 대상에서 제외한다(나머지는 그대로 진행)
#   --kind=  : 8단계 보고서(tools/vibe_stage_report.py)를 덧붙인다. 기록만 하고 통과·실패는 바꾸지 않는다.
# 결과: <폴더>/godot-check.jsonl, 한 줄 요약 VIBE_GODOT_GATE=..., 실패가 있고 --prune 이 아니면 종료코드 1.
set -uo pipefail
dir="${1:?GLB 폴더}"; shift
rigged=0; prune=0; kind=""
for a in "$@"; do case "$a" in --rigged) rigged=1 ;; --prune) prune=1 ;; --kind=*) kind="${a#--kind=}" ;; esac; done
root="$(cd "$(dirname "$0")/.." && pwd)"
ver="${GODOT_VERSION:-4.3}"
gd="${GODOT_BINARY:-}"
if [[ -z "$gd" ]]; then
  gd=$(ls "$HOME"/godot/Godot_v${ver}-stable_linux.x86_64 2>/dev/null | head -1)
  if [[ -z "$gd" ]]; then
    mkdir -p "$HOME/godot" && cd "$HOME/godot"
    curl -fsSL --retry 3 -o godot.zip "https://github.com/godotengine/godot/releases/download/${ver}-stable/Godot_v${ver}-stable_linux.x86_64.zip" \
      || { echo "VIBE_GODOT_GATE_DOWNLOAD_FAILED"; exit 1; }
    unzip -q -o godot.zip && rm -f godot.zip; cd - >/dev/null
    gd="$HOME/godot/Godot_v${ver}-stable_linux.x86_64"
  fi
fi
list="$(mktemp)"; out="$dir/godot-check.jsonl"
find "$(cd "$dir" && pwd)" -maxdepth 2 -name '*.glb' | sort > "$list"
n=$(wc -l < "$list")
if [[ "$n" -eq 0 ]]; then echo 'VIBE_GODOT_GATE={"total":0}'; exit 0; fi
# 빈 임시 프로젝트에서 돌린다(스팀판 자동로드·리소스에 기대지 않음).
proj="$(mktemp -d)"; printf 'config_version=5\n' > "$proj/project.godot"
cp "$root/godot-games/sea-ledger/tools/glb_check.gd" "$proj/glb_check.gd"
timeout 1800 "$gd" --headless --path "$proj" --script res://glb_check.gd -- "$list" "$out" > "$dir/godot-check.log" 2>&1
[[ -s "$out" ]] || { echo "VIBE_GODOT_GATE_NO_RESULT"; tail -20 "$dir/godot-check.log"; exit 1; }
# 8단계 보고서(차단 아님): 관문 판정 전에 원본 실측으로 만든다(--prune 으로 지워지기 전)
if [[ -n "$kind" ]]; then python3 "$root/tools/vibe_stage_report.py" "$out" "$kind" || true; fi
# 메시·리깅 실측(모든 제작부 공용, 기록만). numpy 가 없는 환경이면 건너뛴다.
if python3 -c "import numpy" 2>/dev/null; then python3 "$root/tools/vibe_mesh_rig_check.py" "$dir" --out="$dir/mesh-rig-check.jsonl" || true; else echo "VIBE_MESH_RIG_SKIPPED numpy 없음"; fi
python3 - "$out" "$rigged" "$prune" <<'PY'
import json, os, sys
out, rigged, prune = sys.argv[1], sys.argv[2] == '1', sys.argv[3] == '1'
rows = [json.loads(l) for l in open(out)]
bad = []
for r in rows:
    why = r['error']
    if r['ok'] and rigged and (r['bones'] == 0 or not r['anims']):
        why = '뼈·동작 없음'
    if why:
        bad.append((r['path'], why))
for p, why in bad:
    print(f'::error::GODOT {os.path.basename(p)} {why}')
    if prune:
        for f in (p, p[:-4] + '.json'):
            if os.path.exists(f):
                os.remove(f)
print('VIBE_GODOT_GATE=' + json.dumps({'total': len(rows), 'bad': len(bad), 'pruned': prune and len(bad) > 0}, ensure_ascii=False))
sys.exit(1 if bad and not prune else 0)
PY
