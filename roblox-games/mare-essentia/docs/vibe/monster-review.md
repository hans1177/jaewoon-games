# 포식동물·거대 곤충 비공개 검수 후보

기존 Vibe Animals 수동 실행에서 `pred_*` 또는 `insect_*` 종과 `submit=true`를 선택하면, 생성기 카탈로그·원본 GLB·보고서·스킨·모션·재질을 대조해 러너 로컬의 `production-inbox/Monsters/`에 검수 대기 쌍을 만든다. 공개 Animals 아티팩트와 PR에서 이 모델·증빙·미리보기는 제외한다. Linux 호스팅 러너에 확인된 비공개 저장소가 없으면 실행 종료 시 임시 파일이 소멸한다. 로그에는 처리 건수만 나온다.

지속 보관이 필요한 경우 기존 전용 PC에서 같은 커밋의 생성기로 만든 파일을 현재 확인된 오너 전용 MYBOX 루트에 대조한다. 저장소 루트에서 다음을 실행한다 (Python의 기존 재질 검사 의존성 NumPy/Pillow 필요).

```text
python tools/vibe_monster_review.py <generator-output> <private-MYBOX-game-root> local <exact-generator-commit>
```

이미 등록된 키·해시나 기존 후보는 덮어쓰지 않는다. 비공개 보관은 등록/시각 승인/Roblox 검열 통과/게임 연결이 아니다. 개별 정확 GLB와 증빙에 대해 별도로 제출 가능하다고 확인된 경우에만 기존 비공개 Dropbox `/Vibe2Transfer/inbox/Monsters` 및 기존 등록기를 검토한다. 기존 Monster 등록기의 신뢰된 정확 승인 범위 밖인 후보는 검수 대기이며 제출 승인 증빙을 자동으로 만들지 않는다.
