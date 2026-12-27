# 1517 자택 꾸미기 — 가로형 휴대폰 UI 설계
**DESIGN ONLY / NOT GAMEPLAY**. 감독 #8115938604 요청 ③. 실제 입장·배치·제거·저장·경제·보상 코드를 변경하지 않는다. 이미지 속 배경은 현재 RoomView 구조를 단순화한 배치 다이어그램, 실제 게임 스샷이나 새 미술 자산이 아니다.

## 원본
- [homes.json](https://github.com/hans1177/jaewoon-games/blob/main/godot-games/sea-ledger/data/homes.json) blob `5135813f790c9103e0a4c0051ac2018b23bf903b`. types 3, facilities 9, decor 53 (wall39, shelf5, table8, ceiling1).
- [room_view.gd](https://github.com/hans1177/jaewoon-games/blob/main/godot-games/sea-ledger/scripts/room_view.gd) blob `b750c095123edc77a6b31ea6a38bbb11ae1e9b84`: 독립 SubViewport, 앞쪽 열린 방, 기존 동작 화면 연결.
- [ui_skin.gd](https://github.com/hans1177/jaewoon-games/blob/main/godot-games/sea-ledger/scripts/ui_skin.gd) blob `e932180f43dea53eccc37e51e3b463e7e7815675`: paper 일반/돌아가기, ink 선택, gold 주 행동, grey 비활성; 얇은 모바일 스킨.

## 물리 800×360 좌표
- 방보기 (0,0)–(560,308): 화면 59.9%, 가구/방 위치가 항상 보임. 우측 패널에 겹쳐 가리는 대신 카메라/Viewport 비율을 새 영역에 맞추고 실제 3D 투영 위치 재계산. 방 꾸미기 동안 기존 방 이동/행동 핫스팟 입력 중복 차단. 닫으면 기존 RoomView 상태 복귀.
- 우측 패널 (560,0)–(800,308): 카테고리 제목, 2열×2행 아이템 슬롯 104×58, 선택 LOCK 이유 1줄(224×29), 배치/제거 각 104×52. 아이템 목록은 스와이프/스크롤; 선택과 스크롤 상태는 카테고리별 유지. 데이터가 4개 넘을 때 스크롤 존재 명시(실제 구현 시).
- 하단 5탭 **집·시설·벽·선반·탁자**, 각각 153×48; 선택 ink, 다른 tab paper.
- 닫기 96×48. 물리 터치 최소 48px, 12개 control 직사각형 간 겹침 0. 4개 언어 각각 텍스트 박스 실제 렌더 폭 검사. 회전/언어 변경 시 실제 runtime anchor 재배치 필요.
- 현재 프로젝트 canvas_items expand 1280×720 기준에서 800×360 기기의 논리 viewport는 1600×720일 수 있다. 이 경우 수치를 논리 좌표로 2배 환산하거나 physical scale을 계산해야 한다. 기존 54 logical px 버튼을 그대로 써서 27 physical px가 되면 불합격. 실제 Godot 폰 viewport 측정은 감독의 런타임 구현 후.

## 데이터 연결 원칙
- 집: types 3종과 실제 소유·선택/해금 상태. 시설: facilities 9종; 현재 실제 단계의 기존 가격/조건/행동 링크만. 벽·선반·탁자는 decor의 spot 기준 filter. ceiling 1개 `herb_bundles`은 5탭 요구와 충돌; 벽 탭 안 별도 '천장' 섹션을 둘지 감독 확인, 자동 분실/벽 강제 배치 금지.
- 예시 벽 장식 fish_board, pressed_flowers, antler_head, feather_frame. 선택 fish_board 원본 해금 조건 need.field=Zoology/count=3. 화면의 LOCK은 **예시 상태**; 실제 캐릭터의 소유 여부·진행 수치 아님. 자리/소유/현재 조건을 읽고 잠금 이유는 필요한 조건 하나를 한 줄로. 다국어 텍스트는 실제 L 키 재사용 또는 감독 승인 후 추가.
- 배치 gold: 해당 위치 호환+기존 해금/소유/자리 조건 모두 충족 시만. 제거 paper: 이미 놓인 항목만. 잠금 예시에서는 모두 grey(비활성). 실제 이벤트는 기존 주택 시스템으로 전송; UI만으로 슬롯·재화·발전도 변경 금지.
- 주의: 원본 types[].slots = 2/4/6 및 top-level slots = 6/12/30으로 불일치. 실제 runtime authoritative 슬롯 계산을 확인하기 전 개수 표기/구매/배치 정책 제안 금지. 원본에도 후대 예술·도구가 있으므로 1517 해금 정책은 기존 연대 판정 준수, UI가 우회하지 않는다.
- 스키마가 없는 가격, 새로운 보상, 시설 추가, 제3의 방, 새로운 입장 권한 없음.

## 산출물과 한계
- 800×360 4개 언어 PNG, 좌표/실측 receipt JSON, 재현 가능한 Pillow 디자인 스크립트. 실제 게임 화면 아님.
- 감독의 runtime 구현 후 실제 Godot/폰에서 터치·배치 미리보기·잠금 이유·스크롤·카메라·취소·닫기·권한 상태 검수 필요.
