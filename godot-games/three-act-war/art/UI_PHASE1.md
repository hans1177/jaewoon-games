# UI v2 1차 실제 구현

[승인 시안·계획서](UI_PRODUCTION_PLAN.md) 기준 15장 3행 5열 덱 편성 화면을 실제 Godot Control/버튼으로 구현하였다. 인간/언데드 선택, 카드 비용·병과, 선택 카드와 실제 전투 데이터, 교체·순서교환·기본 덱·전투 시작 기능이 한 화면에 있다. 새 CardTile은 실제 카드별 2D 원화 WebP가 있을 때만 표시하며 없으면 "원화 준비 중"이라고 표시한다. 현재 신규 카드 원화 0/26 연결, 실제 3D 전장/캐릭터 미연결이다. 전투 기록 화면은 덱 화면과 분리했다. 실제 카메라/캐릭터 시안의 전체 구현이 아니다.

기존 26카드 및 Battle.gd SHA 유지. 공식 Godot 4.3.77dcf97d8 headless --smoke 실제 실행: 인간/언데드 각 15슬롯 총 30선택, 1280×720 bounds, swap, 중복 제한, 90초 3막, pause, 배속, 전투 종료/덱 복귀 검증 true. 실제 GPU 화면은 별도 확인 필요.
OFL NotoSansKR existing game font exact Git blob32bc017e3097c9a01b74c6740f892fba2b5f2a31. 기존 출처·OFL 라이선스 및 전체 라이선스 문서 보존. 현재 스크립트 한글 커버리지 확인.
