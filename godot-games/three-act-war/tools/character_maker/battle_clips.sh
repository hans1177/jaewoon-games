# 병사 GLB 에 공용 전투 동작을 모두 넣는다: battle_clips.sh 묶음.glb 모델.glb 나갈.glb
set -e; H="$(dirname "$0")"; t=$(mktemp -d); python3 "$H/game_models.py" "$2" "$t/a.glb" --from "$1" --take death3,death4,knockdown,getup,parry,counter,clash,stagger,roll,slip >/dev/null; python3 "$H/death_clips.py" "$t/a.glb" "$t/b.glb"; python3 "$H/smooth_motion.py" "$t/b.glb" "$3" | grep -v "튄 곳 0" || true; rm -rf "$t"
