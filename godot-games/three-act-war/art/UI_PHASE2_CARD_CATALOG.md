# 카드 도감 및 상세 화면 실제 구현 (2027-01-02)

- 덱 편성 상단 카드 도감, 선택 원화 터치 상세 진입. 인간 유닛 10 / 언데드 유닛 10 / 주문 6 고정 탭, 스크롤 없음. 전체 26종 미리보기 실제 Texture2D.
- 상세: 원화·종족/병과·비용·cards.gd 실제 체력/공격/병력/사거리/간격 및 battle.gd 현재 구현 효과. 원화는 실제 3D 외형 확정 전 시안 표시, 실제 3D 미리보기는 미구현/미등록. Models.inspect 결과만 표시. 승인되지 않은 검토 모델 불러오지 않음.
- 뒤로 가기 시 도감 필터 및 덱 상태 보존. 카드 데이터, 전투 밸런스/규칙, 모델 등록, 배포 불변.
- 실제 Godot 4.3 headless @ 1280x720: `CATALOG_DETAIL=26 UNIQUE=26 VERIFIED=true`, 덱 선택 30/30, 15 slots, 90초/3막, 복귀 PASS; `CARD_ART_NATIVE_LOAD 26/26 errors=[]`. GPU raster/mobile 현물 UI는 미확인. 테스트 실행: `godot --headless --path . -- --smoke`; `godot --headless --path . -s tools/card_art_verify.gd`.
