#!/bin/bash
# 여러 명 차례로: many.sh 이름1 이름2 ...   (기본 1명씩. 자동 수리까지 하고 완성되면 중간 파일을 지운다)
H=$(cd "$(dirname "$0")" && pwd); export TAW=${TAW:?작업 폴더를 TAW 로 지정}; cd "$TAW"; export PYTHONPATH=$H
for k in "$@"; do if python3 "$H/make.py" "$H/recipes/$k.json" > "log_$k.txt" 2>&1 && python3 "$H/selffix.py" "$k" >> "log_$k.txt" 2>&1 && python3 "$H/repair.py" "$k" >> "log_$k.txt" 2>&1 && bash "$H/build.sh" "$k" >> "log_$k.txt" 2>&1; then echo "$k 완성"; else echo "$k 실패: log_$k.txt"; fi; done
