# 제작기를 고친 뒤 모든 인물을 한 장으로 비교한다: 한 명을 고치다 다른 인물이 망가졌는지 눈으로 확인하는 용도
# 쓰는 법: TAW=작업폴더 bash compare_all.sh a_sword a_spear a_archer  → $TAW/compare_all.jpg
H=$(cd "$(dirname "$0")" && pwd); cd "$TAW"; L=()
for k in "$@"; do
  python3 "$H/atlas.py" $k > /dev/null && ID=$k timeout 240 xvfb-run -a "${GODOT:-./godot}" --fixed-fps 20 --path sl res://taw/export.tscn > /dev/null 2>&1
  rm -f out/g_*; GLB="$TAW/out_$k.glb" ANIMS="idle:0.2:0:1,idle:0.2:45:1,idle:0.2:90:1,idle:0.2:180:1" timeout 120 xvfb-run -a -s "-screen 0 800x600x24" "${GODOT:-./godot}" --fixed-fps 20 --path sl res://taw/glb.tscn > /dev/null 2>&1
  (cd out && montage g_{0,1,2,3}.png -tile 4x -geometry 360x480+3+3 cmp_$k.jpg); L+=(out/cmp_$k.jpg)
done
convert "${L[@]}" -append compare_all.jpg; rm -f "${L[@]}"; echo compare_all.jpg
