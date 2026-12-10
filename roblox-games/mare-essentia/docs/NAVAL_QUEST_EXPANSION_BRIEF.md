# 해양 퀘스트 표시·대규모 해전 확장·미구현 해상 그래픽 지시서 (2026-11-28 오너 지시, 모두 필독)

> **인물 사실 묘사 공통 필수 규칙 (2026-11-28 오너 지시):** 인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.

> 오너: "게임 퀘스트 해양 퀘스트 표시 및 대규모 해전 확장 가능 아이디어? 미구현 해상 그래픽 관련·퀘스트 관련 지시서 넣어."
> 기존 참고: 배 `SHIP_DESIGN_BRIEF.md`·`docs/ships/`, 해전 배경 `docs/battle_backdrops/`, 함대전 해역 5곳(지중해·서아프리카·카리브·인도양·동남아 해협, `Quests.luau` q_war_*).
> 드롭박스: 3D `/Vibe2Transfer/inbox/Naval/<파일>.glb`, 원화 `/Vibe2Transfer/inbox/CardArt/<파일>.png`. **256색 금지**. 이름 규칙대로 올리면 자동 배치(`docs/AUTO_PLACEMENT.md`).

## 1. 해양 퀘스트 표시 (코드 — Claude)

| # | 기능 | 내용 |
|---|---|---|
| 1 | 항해 화면 목적지 표시 | 수동 항해 중 의뢰 목적지 방향에 금빛 빛기둥 + 화면 가장자리 화살표·남은 거리 |
| 2 | 바다 위 사건 표지 | 해적 출몰·난파선·조난선·고래 떼 위치에 부표·연기·갈매기 떼(가까이 가면 퀘스트/전투/구조) |
| 3 | 세계 해도 의뢰 표시 | 지도 탭 항구에 📜(의뢰)·⚔(함대전)·🔒(특산품 허가증) 아이콘, 해역에 위험도 색 |
| 4 | 항해 중 '다음 할 일' | 항해 화면 위쪽에도 다음 할 일 띠(도착하면 할 일로 자동 전환) |
| 5 | 해역 이야기 | 해역에 들어서면 해역 이름·짧은 사연 자막(예: "몬순의 바다 — 바람이 반년마다 방향을 바꾼다") |

## 2. 대규모 해전 확장 (코드 — Claude, 단계별)

| 단계 | 내용 |
|---|---|
| A 함대 편성 | 내 배 1척 → **기함 + 호위 2~4척**. 동료가 호위함 선장(동료 능력 = 호위함 성능) |
| B 진형 | 일렬(포격↑) · 쐐기(돌파↑) · 원진(방어↑) 3가지, 바람 방향과 맞으면 보너스 |
| C 명령 | 집중 포격 · 측면 우회 · 화공선 · 후퇴 4개 버튼(쿨타임). 단순 조작은 유지 |
| D 바람·지형 | 바람 위쪽(풍상) 차지 보너스, 암초·여울·안개 구역, 해안 포대 |
| E 단계 목표 | 함대전 파도마다 목표가 바뀜: 호위선 지키기 → 적 기함 격침 → 항구 봉쇄 돌파 |
| F 역사 해전 | 레판토(1571)·칼레 화공선(1588)·노량(1598)·다운스(1639) 등 이야기 장(章)의 클라이맥스로(당시 조건 재현, 결과는 플레이어 몫) |
| G 결과 반영 | 이기면 그 해역 안전도↑·특산품 값·항로 개방, 지면 봉쇄(교역 흐름에 영향 — 인과 연결) |

## 3. 미구현 해상 그래픽 — 제작 목록 (ChatGPT/모델 작업)

### 3-1. 3D 모델 (GLB, 실측 크기, 원점은 수면)

| 파일 | 내용 | 쓰는 곳 |
|---|---|---|
| `Naval/sea_buoy_quest.glb` | 등불 달린 나무 부표(퀘스트 표지) | 1-2 바다 사건 |
| `Naval/sea_wreck_small.glb` · `_large.glb` | 반쯤 잠긴 난파선(돛대 부러짐) | 난파선 인양 의뢰 |
| `Naval/sea_distress_boat.glb` | 조난 작은 배(사람 2~3, 깃발 흔듦) | 구조 의뢰 |
| `Naval/sea_reef_rocks.glb` | 수면 위 암초 무리(파도 부서짐 자리 표시) | 해전 지형 |
| `Naval/sea_shore_fort.glb` | 해안 포대(대포 4문, 깃대) | 해전 지형·봉쇄 |
| `Naval/sea_fireship.glb` | 화공선(장작·화약통 실은 작은 배) | 명령 '화공선' |
| `Naval/sea_whale_pod.glb` | 고래 3마리(물 뿜기 위치 점 포함) | 바다 사건 |
| `Naval/fleet_escort_<문화권>.glb` | 호위함(작은 프리깃/갤리/정크) 문화권별 | 함대 편성 |
| `Naval/sea_<해역>_far` | 해역 먼 배경(이미 이름 규칙 있음, 오늘 만들 것 표 참고) | 항해·해전 배경 |

### 3-2. 움직임·효과 (원화 시트 / 파티클 텍스처)

| 파일 | 크기 | 내용 |
|---|---|---|
| `CardArt/fx_cannon_smoke_sheet.png` | 1024×1024 (4×4) | 대포 연기 퍼짐 16프레임 |
| `CardArt/fx_splash_sheet.png` | 1024×1024 (4×4) | 포탄 물보라 16프레임 |
| `CardArt/fx_fire_sheet.png` | 1024×1024 (4×4) | 갑판 불길(화공선) 16프레임 |
| `CardArt/fx_fog_bank.png` | 1024×512 | 해전 안개 띠(투명) |
| `CardArt/fx_wind_arrow.png` | 256×256 | 바람 방향 화살(청동) |
| `CardArt/ui_formation_<line|wedge|circle>.png` | 256×256 | 진형 버튼 아이콘 3개 |
| `CardArt/ui_order_<focus|flank|fireship|retreat>.png` | 256×256 | 명령 버튼 아이콘 4개 |
| `CardArt/ui_quest_beacon.png` | 256×512 | 목적지 빛기둥(투명, 위로 흐려짐) |
| `CardArt/ui_sea_event_<pirate|wreck|distress|whale>.png` | 128×128 | 해도 사건 아이콘 |

- 시트는 왼쪽 위부터 오른쪽으로, 첫·끝 프레임은 비어 있게(자연스러운 시작·끝). 연기·물보라는 흰~회색, 배경 투명.

### 3-3. 역사 해전 원화 (장 클라이맥스 장면, 가로 16:9 1920×1080)

`CardArt/event_battle_lepanto` · `event_battle_gravelines_fireships` · `event_battle_noryang` · `event_battle_downs` — 고증 복식·선형, 글자 없음(`EVENT_SCENES.md` 규칙).

## 4. 해양 퀘스트 이야기 (글 — ChatGPT, `STORY_CAUSALITY.md` 형식)

- 해역 5곳마다 1장: **교역 문제(봉쇄·약탈) → 바다 사건 조사(난파선·조난선) → 함대전 → 선택 → 해역 결과**.
- 구조·인양·호위·봉쇄 돌파 의뢰를 섞어 "때리기"만 하지 않게. 각 의뢰에 problem/cause/result 필수.

## 5. 야간 전투·퀘스트 함종·구매 호위함 (2026-11-30 오너 요청)

- 밤의 실제 시각·날씨를 유지하며 선체/돛의 주변광 하한, 노출, 안개 원근 및 색보정을 초기/시간 갱신/폭풍 경로 모두 일치시킨다. 아군 청록·적군 적색 외곽선, 기함·적함의 따뜻한 갑판 광원, 포염·물보라를 실제 선체와 기존 효과에 연결한다. 광원과 환경 설정은 전투 종료 후 원복. 실제 선미 등불 메시 및 사용자 밝기 설정은 후속 검증 대상.
- 퀘스트의 기존 서버 enemyKind·enemyShipId·지역 선택을 정본으로 사용. 해적 습격선은 빠른 브리간틴 등 지역 함종과 소형 호위, 밀수선은 단독 도주형, 보급선은 적재형과 호위, 해군 전열함은 군함과 호위, 요새는 고정 포대, 상선 보호는 호송 대상과 습격선 구분. 보물선·기함 결전·현상금·유령선은 실제 퀘스트/보스 정의에 맞춰 고유 문양·포문·선미·전술 제작. 장식 호위의 피해는 기존처럼 없음. 미승인 모델이나 기본 도형 금지.
- 구매형 호위함은 기존 state.escorts(최대 3) 수량을 보존하고, 기존 선단 ID와 분리하여 실제 등록 브리간틴 원본으로 표현한다. 서버에서 기존 선단과 같은 60% 포문 환산을 적용하며, 기존 선단 합산 포격 예산을 기함과 사거리/선측/재장전을 만족한 호위함의 실제 포탄에 나누고 중복 피해를 금지한다. 보스도 동일 서버 정보 사용. 기존 저장/정산 방식과 선체 공유 규칙 유지. 별도 호위함 체력, 피격·침몰, 개별 장비, 명령 4종 및 진형은 다음 구현 단계이며 완성으로 표시하지 않는다.
- 기존 mare-navalfleet.json / mare-navalrt.json과 실제 Studio 촬영에서 야간·폭풍·새벽·전투 종료 원복, 보유 0~3척과 일반 선단 혼합, 사거리/선측/명중·포격 예산·서버 결과 검증, 퀘스트별 모델과 역할 구분, 모바일 프레임을 확인한다.

## 6. 해상전 승리 전리품·무기·아이템 자산 확장 (2026-12-01 오너 요청)

이 절은 자산 제작·수요 등록 명세다. 게임 코드 구현, 원본 신규 업로드, Roblox 게시 및 모바일 QA 완료를 뜻하지 않는다. 중앙정책·READ_FIRST·ASSET_MANAGEMENT·RULES의 기존 제한을 유지한다.

### 6-1. 기존 시스템 기준 및 등급

- 성장 계열은 전투/모험/교역(각 최대 30레벨), 동료 분류는 전사/포수/항해사/성직자/의사/학자/상인(기존 healer 호환 유지). 새로운 직업이나 강제 직업 제한은 만들지 않는다.
- 전리품 등급은 일반 Common(흰색), 고급 Uncommon(녹색), 희귀 Rare(파란색), 영웅 Epic(보라색), 전설 Legendary(황금색). 무기 숙련 10단계, 함포 종류·함선 등급·기술 해금과 별개. 동일 실물 모델은 5회 중복 업로드하지 않는다.
- 기존 서버 보상 코인/명성/전투 경험치/지역 카드의 수량·확률·정산 조건 및 저장 구조 보존. 신규 장비 지급·능력치·조합 수량/확률은 별도 밸런스와 저장 호환 검증 후 구현하며 기존 해금 우회 금지.

### 6-2. 무기 전체 목록 (Weapons.luau의 기본·지역형)

맨손은 장비가 아니며 적 전용 화약 폭탄은 플레이어 전리품에서 제외. 기존 무기 ID와 원본 참조를 그대로 유지한다. 등록 근거는 assets-registered.json 및 AssetIds.luau 일치 여부이며 실물 원본 해시 재검사/Studio 표시·착용은 별도다.

| 무기 ID | 이름 | 등록 키 또는 부족 상태 |
|---|---|---|
| sword | 검 | `Relics/weapon-sword` (기존 등록 ID 94183321788602) |
| dagger | 단검 | `Relics/weapon-dagger` (기존 등록 ID 131409452631533) |
| axe | 도끼 | `Relics/weapon-axe` (기존 등록 ID 98119058401242) |
| spear | 창 | `Relics/weapon-spear` (기존 등록 ID 105667855022451) |
| mace | 철퇴 | `Relics/weapon-mace` (기존 등록 ID 83690982555479) |
| crossbow | 석궁 | `Relics/weapon-crossbow` (기존 등록 ID 91262394695157) |
| bow | 활 | `Relics/weapon-bow` (기존 등록 ID 112122395777633) |
| gun | 총 | 정확한 모델 원본 필요 |
| rapier | 레이피어 | 정확한 모델 원본 필요 |
| cutlass | 선상도 | `Relics/weapon-cutlass` (기존 등록 ID 72682351156120) |
| katana | 일본도 | 정확한 모델 원본 필요 |
| hwando | 환도 | 정확한 모델 원본 필요 |
| dao | 도 | 정확한 모델 원본 필요 |
| shamshir | 샴시르 | 정확한 모델 원본 필요 |
| talwar | 탈와르 | 정확한 모델 원본 필요 |
| english_longbow | 잉글랜드 장궁 | 정확한 모델 원본 필요 |
| japanese_yumi | 일본 화궁 | 정확한 모델 원본 필요 |
| korean_gakgung | 조선 각궁 | 정확한 모델 원본 필요 |
| chinese_recurve | 중국 각궁 | 정확한 모델 원본 필요 |
| ottoman_composite | 오스만 복합궁 | 정확한 모델 원본 필요 |
| indian_composite | 인도 복합궁 | 정확한 모델 원본 필요 |
| african_hunting_bow | 아프리카 사냥활 | 정확한 모델 원본 필요 |
| american_hunting_bow | 아메리카 사냥활 | 정확한 모델 원본 필요 |
| matchlock_musket | 화승식 장총 | 정확한 모델 원본 필요 |
| flintlock_musket | 수석식 장총 | `Relics/weapon-flintlock-musket` (기존 등록 ID 135534350055137) |
| tanegashima | 다네가시마 조총 | 정확한 모델 원본 필요 |
| wheellock_pistol | 륜발식 권총 | 정확한 모델 원본 필요 |
| flintlock_pistol | 수석식 권총 | `Relics/weapon-flintlock-pistol` (기존 등록 ID 101278683482636) |
| ottoman_kubur | 오스만 쿠부르 권총 | 정확한 모델 원본 필요 |
| ship_pistol | 선상 권총 | `Relics/weapon-pirate-pistol` (기존 등록 ID 74536816061710) |
| dueling_pistol | 결투용 권총 | 정확한 모델 원본 필요 |
| warhammer | 전투 망치 | `Relics/weapon-hammer` (기존 등록 ID 114910370681170) |
| doubleaxe | 쌍날 도끼 | `Relics/weapon-doubleaxe` (기존 등록 ID 125409232375994) |

기존 등록 키와 권한 기록 일치: 13종 / 정확한 모델 부족: 20종. 신규 모델 파일명은 수요 장부의 proposedFile을 따르되 기존 원본과 승인 자료 일치 전 게임 코드에 연결하지 않는다.

### 6-3. 장비와 함포

| 분류 | 기존/확장 대상 |
|---|---|
| 기존 함포 5형식 | basic 철제 6파운드포, culverin 장거리 컬버린, demi 데미 캐논, carronade 카로네이드, steam_gun 증기 압축포 |
| 함포 부품 | 포신·포가·조준 장치(신규 수요) |
| 선박 부품 | 선체 장갑·보강재·돛·타륜·충각·선수상(기존 선박 개조와 연결, 부족 원본 별도) |
| 전투/전사/포수 | 기존 무기, 방어구·황동 망원경·조준 장비 |
| 모험/항해사/학자 | 기존 정밀 해도·육분의, 탐험 도구·고문서 |
| 교역/상인 | 기존 가죽 장부, 저울 |
| 의사/성직자/공용 | 기존 약상자·행운의 부적, 의료 도구·성물 |

Gear의 현재 6종과 최대 3슬롯은 유지. 신규 방어구·장비의 슬롯·효과는 구현 전 별도 검증. 문화권·시대·해금 조건과 동료 기존 무기 선택을 우선한다.

### 6-4. 해도 조각과 전리품

- 기존 잃어버린 해도 이야기의 relic_lostchart_1~3(리스본/베네치아/나폴리), 완성 relic_lostchart(암스테르담)의 Story 요구 조건과 KnowledgeCards 카드 ID 보존. 해전 무작위 드랍으로 이야기 카드 지급 금지.
- 신규 일반 해도 조각은 이야기 카드와 별개. 등급별 탐험 주제는 일반 근해 보물 / 고급 침몰선 / 희귀 유적 / 영웅 비밀 항로 / 전설 보물섬. 완성 후 기존 보물지도·발견 경로와 연계한다. 필요 조각 수·드랍 확률·보상량 미확정. 기존 보물지도 상태는 변경하지 않는다.
- 적 유형별 신규 후보: 일반 해적 기본 장비, 정예 해적 상위 장비, 군함 함포/선박 부품, 상선 나포 교역품/장비, 해상 보스 고유 장비·희귀 해도 조각. 현재 정산에 없는 보상을 이미 지급하는 것처럼 표시하지 않는다.

### 6-5. 이미 등록된 관련 자산 (재사용 후보)

아래는 등록 장부·AssetIds의 ID 일치와 usePermissionGranted 기록을 확인한 것으로 신규 업로드나 실제 화면 검증 증거가 아니다. 정확한 동일 대상에만 사용한다.

| 기존 등록 키 | Roblox ID | 라이선스 |
|---|---|---|
| `Naval/chest` | 139057886829586 | CC0-1.0 |
| `Naval/cannon` | 121709443982780 | CC0-1.0 |
| `Naval/cannon-ball` | 84178056042843 | CC0-1.0 |
| `Relics/map` | 83222681643581 | CC0-1.0 |
| `Relics/map-rolled` | 133820833982451 | CC0-1.0 |
| `Relics/compass-base` | 70483414260237 | CC0-1.0 |
| `Relics/drafting-compass` | 125202186428494 | CC0-1.0 |
| `Relics/coin` | 101489383058302 | CC0-1.0 |
| `Relics/shield-round` | 115760992982766 | CC0-1.0 |
| `Relics/shield-rectangle` | 77001307932981 | CC0-1.0 |
| `Naval/anchor` | 80326817138429 | CC0-1.0 |
| `Naval/detail-crate-ropes` | 82443644108187 | CC0-1.0 |
| `Naval/mast-ropes` | 130935575961687 | CC0-1.0 |
| `CardArt/event_chart_caribbean` | 96282600339572 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_east_asia` | 108128417584636 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_indian_ocean` | 96896200287224 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_mediterranean` | 112821491289063 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_north_sea` | 128360038358696 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_pacific` | 107014134400818 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_southeast_asia` | 93803699957678 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_west_africa` | 113509992544711 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_west_europe` | 139421970123643 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_world` | 135448603269501 | PROJECT_ORIGINAL_ART |
| `CardArt/event_chart_south_america` | 80094413153474 | PROJECT_ORIGINAL_ART |

### 6-6. 보상 연출 및 제작 입고

- 1차는 해상전 승리. 승리 문장 → 기존 상자 개봉 → 코인/명성/전투 경험치 숫자·게이지 → 실제 지급된 전리품 순차 공개 → 레벨 상승 및 확인/건너뛰기. 보상 서버 확정과 화면 재생 분리, 재접속·연타·건너뛰기 시 재지급 금지.
- 진동·타격감 제외. 등급은 색·테두리·정적인 광원/전용 효과음과 카드 공개로 차별화. HUD 아이콘에는 기존 청동 규칙·반짝이 파티클 금지를 적용한다. 대형 특별 연출은 보상창 내부 한정, 저사양 모바일에서는 최소화.
- 원본 수요의 정본은 assets-wanted.seed.json (naval-reward-* 5개 묶음). 생성 장부 assets-wanted.json을 직접 수정하지 않는다. 무료 승인 CC0 실물만 3D 원본으로 채택하며 원본 없는 임의 모델 금지. 원화는 풀컬러, 아이콘 4×4 RGBA 및 기존 청동 컨셉.
- 입고는 기존 Dropbox /Vibe2Transfer/inbox/Relics, Naval, CardArt, Icons 또는 GitHub assets/inbox와 기존 라이선스 증빙·등록기 사용. 신규 자산은 실제 파일/출처/해시/승인/Roblox 등록 ID와 권한/AssetIds/실화면 QA까지 확인. 수요 등록 자체는 Roblox 신규 자산 등록이 아니다.
