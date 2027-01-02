# 삼막전쟁 인간·언데드 추가 영웅 8종 제작 원화 (감독 검수 초안)

오너 승인 및 공식 [GAME_DESIGN.md](../../../../GAME_DESIGN.md) §4 인간/언데드 영웅 목록 기준으로 미확보 8종만 추가했습니다. 기존 황금기사 레온·해골왕 모르덴과 리더는 건드리지 않았습니다. 신규 식별자(폴더명)는 잠정 제작기 입력명이며 게임 ID 등록·능력 구현을 의미하지 않습니다.

| 영웅 | 기획 효과 | 본체 | 머리 | 새 장비 / 기존 원화 재사용 후보 |
|---|---|---|---|---|
|성녀 엘리시아|광역 치유·정화|[3면](elysia/body.png)|[3면](elysia/head.png)|[기존 태양 지팡이](../priest-v1/priest_staff.png)|
|대마법사 아르덴|복합마법|[3면](arden/body.png)|[3면](arden/head.png)|[복합 원소 지팡이](arden/elemental_staff.png)|
|철벽장군 발렌|진형·반격|[3면](valen/body.png)|[3면](valen/head.png)|[신규 타워 방패](valen/tower_shield.png), [기존 검](../sword-v1/sword_prop.png)|
|왕국수호자 카일|치명타 생존·반격|[3면](kyle/body.png)|[3면](kyle/head.png)|[기존 검](../sword-v1/sword_prop.png), [기존 방패](../shield-v1/shield_shield.png)|
|대리치 네크론|정예 소환|[3면](nechron/body.png)|[3면](nechron/head.png)|[기존 해골 지팡이](../necromancer-v1/staff.png)|
|역병군주 베르모스|역병 확산|[3면](vermos/body.png)|[가면 3면](vermos/head.png)|[몸체와 동일 벨트 약병 별도 2면](vermos/belt_vial.png)|
|망령룡 카르모스|영혼 흡수|[접은 날개 3면](karmoth/body.png)|[선택 검수 자료](karmoth/review_supplements/head.png)|[펼친 날개 1면](karmoth/wings_spread.png), 자연형 무장 없음|
|죽음의 여왕 모르티아|사망 효과 추가|[3면](mortia/body.png)|[3면](mortia/head.png)|[장례 문양 홀](mortia/funerary_scepter.png)|

## 검수
- 실제 원본 21 PNG(전신8, 머리8 중 카르모스 선택1, 신규 장비4, 펼친 날개1), 모두 1536×1024 RGB, 58시점. 개별 ImageGen 생성 결과의 원래 바이트와 실제 픽셀·시각 검수 [인덱스](SOURCE_INDEX.json) 및 receipts 기록.
- 정면/우향 측면/후면 전신 8종 모두 주요 연결 성분 3개, 임계값 18 기준 발 기준선 0~2px 편차. 카르모스 10~11px 좁은 앞·측면 간격, 발렌 등 실제 형태가 512px 칸을 넘어서므로 고정 칸 분할 금지; 측정 bounds 사용.
- 머리·장비는 실제 전신 시트를 참조했으나 세부 비율은 전신이 기준. 모르티아 머리카락 저대비 부분과 실루엣 하단·베르모스 가면 목 절단부의 높이 등은 receipts에 별도 기재. 카르모스 비인간형 날개 펼침 원화 실제 한 연결 실루엣, 좌/우 여백 각 48px. 가동 날개/막·네 발/꼬리 별도 골격 검수 필요.
- 기존 공유 장비는 원본과 정확 Git SHA를 확인했고 재사용 후보로만 명시했습니다. 영웅 전용 실제 장착·파지/충돌/애니메이션 호환은 감독 검수 대상이며 중복 원화 생성하지 않았습니다.

게임 수치, 카드등록, 효과, 최종 카드 원화, GLB, 제작기 코드 및 배포 변경 없음. 최종 3D 외형 확정 이후 그와 일치하는 카드 삽화 제작.
