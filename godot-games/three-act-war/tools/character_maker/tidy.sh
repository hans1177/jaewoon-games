# 저장공간 자동 정리: 완성본(GLB)이 제대로 나온 캐릭터만, 다시 만들 수 있는 중간 파일만 지운다
# 쓰는 법: tidy.sh 이름   (build.sh 끝에 자동 실행. 남겨 두려면 KEEP=1)
# 남기는 것: 완성 GLB, 확대용 모델·그림, 설정, 검사 결과. 원화와 다른 캐릭터는 건드리지 않는다
cd "${TAW:?작업 폴더를 TAW 로 지정}"; id=$1; case "$id" in ""|*[!A-Za-z0-9_-]*) echo "이름이 이상해서 정리 안 함"; exit 0;; esac
g=out_$id.glb; if [ ! -s "$g" ] || [ "$(head -c4 "$g")" != glTF ] || [ "$(stat -c%s "$g")" -lt 500000 ] || [ "$g" -ot "sl/taw/${id}_lite/one.json" ]; then echo "완성본이 확인되지 않아 정리 안 함"; exit 0; fi
n=0; for f in sl/taw/$id/canon.npz sl/taw/$id/norm.npz sl/taw/$id/armor_raw.json sl/taw/${id}_lite/canon.npz sl/taw/${id}_lite/norm.npz sl/taw/${id}_lite/armor_raw.json sl/taw/${id}_lite/one.json out/$id/s_*.png zz_$id.jpg; do [ -f "$f" ] && n=$((n+$(stat -c%s "$f"))) && rm -f -- "$f"; done
echo "정리 $((n/1048576))MB, 남은 공간 $(df -Pm . | tail -1 | awk '{print $4}')MB"
