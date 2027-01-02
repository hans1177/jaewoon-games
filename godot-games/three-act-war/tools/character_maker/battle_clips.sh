# 병사 GLB 에 공용 전투 동작을 모두 넣는다: battle_clips.sh 묶음.glb 모델.glb 나갈.glb   (모션 제작기를 부른다)
set -e; H="$(dirname "$0")"; python3 "$H/motion_maker.py" "$2" "$3" --pack "$1"
