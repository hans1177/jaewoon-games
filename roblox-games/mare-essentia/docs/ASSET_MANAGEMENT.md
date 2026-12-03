# 자산 등록·관리 지시서 (필독)

> **인물 사실 묘사 공통 필수 규칙 (2026-11-28 오너 지시):** 인물이 등장할 때 미남·미녀로 획일화하거나 미화하지 않는다. 나이·직업·생활환경에 맞는 얼굴형, 체형, 피부 결, 주름, 비대칭, 머리와 손, 자연스러운 표정과 자세를 사실적으로 묘사한다. 현대 모델 같은 외모·보정 피부·과장된 미형·문화권 고정관념을 피하고 인물마다 개성을 살린다. 기존 역사 고증·회화 화풍·실존 인물 얼굴 제한을 지키며 인물이 없는 소재에는 사람을 억지로 추가하지 않는다.

**ChatGPT·Claude·Codex·바이브코딩 도구 등 누구든 `mare-essentia`에 원화·UI·아이콘·카드·모델 자산을 만들거나 등록·교체할 때 반드시 읽고 그대로 따른다.**
루트 `AGENTS.md` 전역 금지 규칙과 `docs/RULES.md`가 우선한다.

## 1. 절대 금지: 256색 자산 (2026-11-24 오너 지시)
- **카드배틀 원화, 지식카드, 지도자, 메뉴 원화, UI 틀, 아이콘 시트 등 모든 이미지 자산은 풀컬러(24비트 RGB / 32비트 RGBA)만 등록한다.**
- 다음은 **등록 금지**:
  - PNG 팔레트 모드(`P`, 8비트 인덱스 색), 1비트 이미지
  - 128×128 이상인데 실제 색이 256개 이하인 그림(감색·디더링·GIF 변환본·"용량 줄이기" 저장본)
- 이미지 생성기·편집기에서 내보낼 때 **"PNG-8 / 256색 / 색상 수 줄이기 / 인덱스 색" 옵션을 끈다.** 용량을 줄이려면 색 수 대신 해상도를 맞춘다.
- 기계 차단:
  - `tools/devloop/register_asset.py` 가 256색 그림을 **거부**한다.
  - `tools/devloop/asset_color_check.py <게임폴더>` 가 **실제 등록 자산 + 등록 대기열(assets/inbox)** 을 검사하고, `tests/run.sh` 에서도 돈다. 등록 안 된 보관본(원본 증거 `src/`, 보류 `inbox-hold/`)은 게임에 안 쓰이므로 제외하지만, 그대로 등록하면 거부된다.
- 옛날에 이미 들어온 256색 자산은 `docs/assets/legacy_256color.txt` 에 **교체 대상**으로만 남아 있다.
  - 이 목록에 새 줄을 **추가하지 않는다**(추가로 통과시키는 것 금지).
  - 풀컬러 원본으로 교체하면 그 줄을 지운다. 교체 우선순위: 카드 원화(`eu_*`, `af_*` 등) → UI 틀(`ui_frame_*`) → 아이콘(`ui_icon_*`).

## 2. 등록 경로 (하나뿐)
1. 파일을 `assets/inbox/<종류>/` 에 넣는다. 종류 예: `CardArt`, `Menu`, `Portraits`, `Town`.
2. 같은 이름 + `.license.json` 을 붙인다: `license`, `author`, `source`(URL 또는 `PROJECT_ORIGINAL_ART`), 원본 가공이면 `derived:true`, `originalFiles`, `modification`.
   - 자체 제작 3D 예외는 `People/outfit_*.glb`, `People/hair_*.glb`, `People/acc_*.glb`에 한정한다(`RULES.md` 2026-11-30 오너 지시). `PROJECT_ORIGINAL_ART`와 `owner-directed-original-resident-appearance` 출처·실제 검수 증빙을 기록하고, 다른 3D나 미검수 주민 외형은 예외로 등록하지 않는다.
3. `python3 tools/devloop/register_asset.py roblox-games/mare-essentia --dry-run` 으로 먼저 시험한다. 거부가 0건이어야 한다.
4. 실제 등록 → `owner-mare-essentia-assets` 워크플로로 Roblox 업로드 → `AssetIds.luau` 에 ID가 들어온다.
5. 코드는 **`AssetIds["종류/이름"]`으로만** 참조한다. `rbxassetid://숫자`를 코드에 직접 박지 않는다.
- 새 워크플로·유료 API·다른 업로드 경로를 만들지 않는다. 업로드 성공·ID를 지어내지 않는다.

## 2-1. 드롭박스 자동 인입 (오너 자산 · 2026-11-28)
오너가 드롭박스에 올리면 **자동 검사만 통과하면 사람 확인 없이** 등록·배치까지 간다.
- 올리는 곳: `/Vibe2Transfer/inbox/<종류>/<이름>.<확장자>`
  - 그림 종류: `CardArt` · `Icons` · `Portraits` · `Goods` · `Materials` (png/jpg)
  - 모델 종류: `Animals` · `Terrain` · `Relics` · `Town` · `Castle` · `Naval` · `People` · `Monsters` · `Interior` · `Cargo` (**glb 만**, FBX 는 GLB 로 바꿔서)
  - 이름: 소문자·숫자·`_`·`-` 만
- 자동 검사: 이름·형식·크기(그림 128~4096px, 모델 20MB 이하)·**256색 금지**·중복. 대륙 카드(eu_01 등)는 세로 7:10 → 1400×2000 으로 맞춤. 그 밖의 카드 그림 PNG 는 JPG 로 바꿔 등록(기존 UI PNG 및 아래 백과 전용 PNG 제외).
- 백과 전용 `ency_bg_book.png`(1600×1000), `ency_tab_sheet.png`(1024×1024), `ency_map_world.png`(2048×1024), `ency_scale_people.png`(512×512)는 PNG 원본 유지. 문양 시트·크기 비교 그림은 실제 알파 투명도 필수. 시트는 16칸 모두 그림이 있고 칸별 8% 여백을 충족해야 하며 독립 원본 16종과 합성 시각 검수 후 기존 승인표의 정확한 해시가 있어야 등록한다.
- 흐름: 기존 등록 워크플로(`owner-mare-essentia-assets`) 정기 실행이 드롭박스를 확인 → 통과분을 `register_asset.py` 로 정식 폴더에 넣고 main 저장 → 같은 등록기를 다시 불러 Roblox 등록 → `AssetIds` 반영. 대개 10~20분.
- 결과: `docs/assets/dropbox_inbox_report.md`(등록·거부 이유), 기록 `assets/dropbox-imported.json`. 드롭박스 쓰기 권한이 있으면 처리한 파일은 `_done/`, 거부는 `_rejected/` 로 옮긴다.
- **이름만 맞추면 게임에 자동 배치**:
  | 올린 이름 | 들어가는 곳 |
  |---|---|
  | 기존과 같은 이름(예: `CardArt/eu_05.png`, `Icons/…`) | 그 그림을 쓰던 자리 그대로 교체 |
  | `CardArt/menu_<메뉴>_<번호>.jpg` (예: `menu_harbor_02`) | 그 메뉴창 원화 배너에 자동으로 섞임 (메뉴: trade·harbor·route·quest·yard·explore·codex …) |
  | `<모델 종류>/<백과 카드 id>.glb` (예: `Animals/zoo_tiger.glb`) | 지상 탐험에서 그 카드의 실물 모델로 바로 쓰임(관찰 기록 현장 대신) |
  | 그 밖의 새 이름 | 등록·`AssetIds` 까지. 화면에 쓰는 자리는 코드에서 연결 필요 |


### 2-2. 직접 제작·가공 자산 입고 절차 (2026-12-02 오너 지시)

- 제작은 ChatGPT 등 작업자가 실제 GLB/원화 파일 자체를 만든다. 원본 검색 결과, 프롬프트, 제작기 코드, GitHub에만 저장한 파일은 Dropbox 입고 증거가 아니다.
- 기존 승인 공용 원본부터 활용하고, 가공 전 원본은 보존한다. `RULES.md`의 원본 출처·AI 자체 제작 예외·문화권/시대·풀컬러 재질 규칙을 유지한다. 색상만 바꾼 대용 건물은 금지한다.
- 기존 15개 종류 폴더만 사용한다. `/Vibe2Transfer/inbox/` 아래 Town, Naval, Terrain, Animals, Monsters, Relics, Interior, Cargo, Castle, People, Portraits, Goods, CardArt, Icons, Materials 존재 확인(2026-12-02). 임의 하위 폴더·새 인입 파이프라인·유료 경로 금지.
- 실제 파일 준비 → 재읽기/형식/크기/해시/원본 출처 및 해당 품질 검사 → 지정 종류 폴더로 직접 업로드 → Dropbox 파일 이름·바이트 크기·저장 성공 재조회 → 기존 자동 인입/등록 결과 확인 → 다음 제작. 라이선스에는 원본 경로·해시·URL·저자·라이선스·가공 여부·가공 내용·결과 해시를 유지한다.
- 모델의 정본 증빙 이름은 `<이름>.glb.license.json`이다. **현재 구현상 장애:** `tools/devloop/dropbox_inbox.py`의 파일명 필터는 JSON 증빙을 거부하고, 통과 모델에 PROJECT_ORIGINAL_ART 증빙을 새로 작성한다. 가공 CC0 모델의 원본 증빙을 무시하거나 자체 창작으로 바꿔 등록하면 안 된다. 기존 인입기에서 모델-증빙 쌍 보존·해시/출처 검증을 지원하기 전에는 해당 모델의 자동 등록을 완료 처리하지 않는다. 별도 자동화나 우회 등록기를 만들지 않는다.
- 진행 상태는 제작 / Dropbox 입고 / 저장소 인입 / Roblox 번호·권한 / AssetIds 연결 / 실제 Studio 검수로 나누고, 각 단계의 실제 증거만 기록한다. 전송을 못 했으면 입고 미완료로 남긴다.

현재 작업 증거 (2026-12-02): `Town/wafrica_bld_market_stalls.glb` 가공 후보, GitHub PR #16627, 169872 bytes, 4200 triangles, SHA-256 `d6198c3049bbb9c624efaf490c00ab014568296cde43026ad76d2ae8f37a4760`. 원본 해시 검증 및 메시 조합 완료; 풀컬러 텍스처·지역 외형·충돌·Studio 미검증. 저장 위치는 `assets/inbox-hold/Town/`이며 Dropbox Town 목록은 비어 있었으므로 입고 및 등록은 미완료다. GitHub 바이너리를 대화 파일로 전달하는 기능 제한은 별도로 해결해야 한다.

## 3. 품질·규격 체크리스트 (등록 전 모두 확인)
| 항목 | 기준 |
|---|---|
| 색 | 풀컬러 RGB/RGBA. 256색·팔레트 금지 (1절) |
| 해상도 | Roblox는 1024px 넘는 변을 줄인다. 카드 원화 세로 7:10은 **716×1024** 권장. 가로 사건 원화는 1024×576 이상 |
| 아이콘 시트 | 4×4 격자, 칸 크기 균일(768px 시트 = 192px 칸). 투명 배경 RGBA. 청동 컨셉 (`READ_FIRST.md` 3절) |
| 투명도 | 아이콘·UI 틀은 알파 채널 필수. 원화는 불투명 |
| 색 공간 | sRGB. CMYK·16비트 채널 금지 |
| 파일 | PNG(아이콘·UI) / PNG 또는 고품질 JPG(원화, 품질 90 이상). 파일당 10MB 이하 |
| 이름 | 소문자·숫자·밑줄만. 접두어 규칙 지키기: `eu_`·`af_`(대륙 카드), `event_`(사건), `ui_`(UI), `ui_icon_`(아이콘) |
| 중복 | 같은 그림 재등록 금지(해시 중복은 자동 거부). 비슷한 그림은 기존 자산 재사용 먼저 |
| 내용 | 실존 인물 사진·타사 캐릭터·로고 금지. 글자(문구)를 그림 안에 넣지 않는다(게임이 글자를 얹는다) |

## 4. 관리 방법
- **한 곳 기록:** 출처는 `assets/SOURCES.md`, 등록 목록은 `assets-registered.json`, ID는 `AssetIds.luau`. 세 곳이 서로 맞아야 한다.
- **미사용 정리:** `python3 tools/devloop/asset_check.py roblox-games/mare-essentia` 로 미등록 참조(오류)와 미사용 자산 수를 본다. 미사용 자산은 지우기 전에 오너에게 확인한다.
- **교체할 때:** 같은 키 이름으로 새 파일을 등록하고, 옛 파일·라이선스는 기록을 남긴 채 교체한다. 키 이름을 바꾸면 코드 참조도 같이 바꾼다.
- **원본 보관:** 가공 전 원본은 지우지 않는다. `originalFiles` 에 경로·해시를 적는다.
- **검수:** 등록 후 Studio 촬영으로 실제 화면에서 깨짐(흐림·계단 현상·잘림·색 띠)을 확인하기 전에는 "적용 완료"라고 보고하지 않는다.
- **보고:** 등록 성공, 업로드 성공, 게임 적용, Studio 확인을 따로 적는다. 하나라도 확인 안 됐으면 "미확인"이라고 쓴다.

## 5. 자동 채우기·자동 배치·자동 수정 (2026-11-28 오너 지시, 모두 필독)

| # | 무엇 | 어디 | 사람이 할 일 |
|---|---|---|---|
| 1 | **오늘 만들 것 10개** (항구 4·해전 3·백과 2·지상 1, 많이 보이는 것부터) | `docs/assets/auto_fill_board.md` | 맨 위부터 이름 그대로 만들어 드롭박스에 올리기 |
| 2 | **무료 원본(CC0) 자동 찾기** — 오늘 목록이 기존 부족 자산 장부에 `auto-slot-…` 로 들어감 | `assets-wanted.auto.json` → `tools/devloop/assets_wanted.py` | 없음 |
| 3 | **문화권 공통 대체** — `<항구>_<슬롯>` 이 없으면 `<문화권>_<슬롯>` (예: `iberia_house_1`) 하나로 그 문화권 항구 전부 채움. **대표 경관(landmark)은 제외**(다른 곳 것 사칭 금지) | `PortScene.cultureSlot` | 문화권 키: britain, china, colonial, creole, desert, france, hanse, iberia, italy, japan, korea, malabar, med, nordic, north, ottoman, pacific, seasia, stone, swahili, tropic, wafrica |
| 4 | **크기·바닥·방향 맞춤** — 배치 함수가 크기를 자리 크기에 맞추고 바닥에 붙임. 예외만 보정표에 `scale`·`yaw`·`y` | `Shared/PlacementOverrides.luau` | 원본은 정면이 -Z, 바닥이 원점 |
| 5 | **겹침·길 피하기** — 이름 규칙 자동 슬롯이 건물·길과 겹치면 6스터드 안에서 비킴 | `PlacementOverrides.avoidOverlap` | 없음 |
| 6 | **지역색** — 문화권 공통 모델을 항구마다 질감 없는 면만 12% 물들임 | `PlacementOverrides.regionTint` | 없음 |
| 7 | **Studio 자동 판정** — 질감 없는 회색 덩어리는 배치 제외, 결과표 남김 | `tools/devloop/placement_autofix.py` + `studio-scripts/asset-autocheck.json` → `docs/assets/asset_autocheck.md` | 표에 뜬 것 다시 만들기 |
| 8 | **모바일 경량** — 부품 300개 넘는 모델은 폰에서 숨김(기존 모델로 대체) | 같은 판정 → `mobileHide` | 가벼운 판(부품 300개 이하) 올리기 |
| 9 | **안 쓰는 자산 찾기** | `docs/assets/unused_assets.md` | **지우기 전 오너 확인** |
| 10 | **채움 현황판** — 장면별 채움 % | `docs/assets/auto_fill_board.md` 위쪽 | 없음 |

- 갱신: `python3 tools/devloop/auto_placement_status.py` (드롭박스 인입 단계에서도 실행).
- 보정표 AUTO 구역은 도구가 다시 쓴다. 사람이 고칠 항목은 AUTO 구역 **밖**에 넣는다.

### 5-1. 부족 원본 자동 충원 — 로블록스 전용 (2026-12-03 오너 지시)

**목표: 부족 자산 인식 → 무료 원본 실물 확보 → 가공·검수 → 기존 등록 → 게임 적용 → Studio 실촬영.** 검색 결과·목록만으로 확보 완료 처리하지 않는다. 중앙정책과 `AGENTS.md`, `RULES.md` 우선. 웹·Unity·다른 플랫폼 변경 금지, 비용 0원, 새 워크플로·병렬 원장·우회 등록기 금지.

#### 원본 공급처 확대 (공식 자료 및 기존 회사 원장 우선)
| 공급처 | 검색·다운로드 방법 | 충원 대상·조건 |
|---|---|---|
| Poly Haven | [공식 API](https://polyhaven.com/our-api), `https://api.polyhaven.com/assets?t=models`, `/files/<id>` | 실물 소품·건축 부품·재질. [API 약관](https://github.com/Poly-Haven/Public-API/blob/master/ToS.md) 준수, 고유 User-Agent, 요청 제한·캐시, 실제 CC0 확인. |
| ambientCG | [공식 API v2](https://docs.ambientcg.com/api/v2/), `https://ambientcg.com/api/v2/full_json`의 공식 파일 링크 | PBR 기본색·노멀·거칠기·금속성 및 적합 모델. 기존 재질 확보기 재사용, 정확한 파일/맵과 권리 확인. |
| Kenney | [공식 목록](https://kenney.nl/assets), 기존 승인 팩의 공식 무료 ZIP | 자연·건물·소품·UI·오디오. 필요한 멤버만 추출, 시대·역할·화풍 불일치 보류. |
| KayKit | [제작자 공식 저장소](https://github.com/KayKit-Game-Assets), 고정 커밋의 무료 팩·LICENSE | 캐릭터·장비·모션. 실제 뼈대·애니메이션·재질 확인, 유료 팩 제외. |
| Quaternius | [공식 팩 목록](https://quaternius.com/), 팩별 무료 공식 다운로드 | 동물·몬스터·캐릭터·모션. [FAQ](https://quaternius.com/faq.html)에 CC0와 QAL 혼재 명시: 해당 무료 파일의 CC0 증빙이 없으면 제외(QAL 포함). |
| GobKit | 기존 공식 `/api/free`와 GLB 다운로드 | 기존 역할·종 일치, 출처·해시 검사 유지. |
| 3DAssets.dev | [공개 검색 API](https://3dassets.dev/docs/api), `GET /api/v1/assets` | 추가 검색 후보만. 서비스 가공 GLB는 제작자 원본과 다르므로 원저자·원본 URL·정확한 CC0·비AI 제작 증빙 및 공식 다운로드 경로 확인 전 자동 다운로드·등록 금지. |
| Objaverse | 기존 고정 데이터셋/제작자 대조 | 기존 허용된 주민 외형·랜드마크 후보만. 오류 단계 기록, 검증 실패 시 다른 공급처로 순환. |

- 위 목록은 **충원 구현 지시**이며 새로운 다운로드 연결이 완료되었다는 증거가 아니다. 회사 외부 공급처 정본 `company-asset-library.json#externalSources` 및 기존 `assets/asset-manifest.json`의 허용 범위·다운로드 계약과 먼저 대조한다. 신규 공급처/자산은 중앙 계약과 기존 승인 절차를 충족한 뒤 활성화한다. 카탈로그 전체를 무차별 다운로드하지 않는다.
- 기존 `assets_wanted.py`의 원본 확보 책임과 `owner-mare-essentia-assets.yml` 5분 정기 실행을 직접 보완한다. 기존 공용 라이브러리·저장소·보류 원본을 우선 찾고, 정확한 역할의 완성 원본이 없으면 지시서에 명시된 건물 부품·자연 요소·장비·재질·리그·모션 단위로 찾는다. 무료 공식 목록을 공급처별로 순환하며 기존 회당 신규 실물 다운로드 시도 3건 총상한을 지킨다.
- 후보 0건/검색 오류/다운로드 오류/중복/권리 불명/검수 대기를 구분한다. 실패 공급처에만 제한된 재시도와 백오프를 적용하고 다른 허용 공급처를 진행한다. HTTP 429의 Retry-After를 지키고 유료 전환·키 구매·로그인 우회 금지. 무료 검수 한도 소진 시 기존 로컬 형상·재질 검사를 계속하고 시각 승인만 대기한다.
- 다운로드 전 역할·시대·종·공식 출처·무료 CC0·제작 방식·Roblox 사용권 검증, HTTPS 허용 호스트/리디렉션·크기·압축 경로 검사. 원본 바이트·제작자·파일 URL·라이선스 스냅샷·SHA-256·크기·팩 버전/멤버·대상 슬롯을 기존 원장과 `assets/inbox-hold/<종류>/`의 모델-증빙 쌍에 보존한다. 이미 확보한 URL/해시를 다시 받지 않는다. 원본 파일은 덮어쓰지 않는다.
- 외부 원본을 못 찾으면 승인된 실제 CC0 실물의 부품·재질을 기존 제작기로 가공한다. 자체 생성 예외는 `RULES.md`에 명시된 주민 복장·헤어·장신구 및 승인된 원화 범위만 유지한다. 그 외 3D 무원본 임의 생성·기본 도형 대체 금지. 맞는 원본이 없으면 정확한 부족 상태로 유지한다.
- 가공 후 원본과 결과 해시·가공 이력, 풀컬러 재질·UV·리그·모션·모바일 예산·내용/역사 적합성 검수. 실제 승인 파일만 기존 Dropbox 종류별 인입 또는 기존 검수 보류→등록 경로에 전달하고 `register_asset.py` → Roblox 실제 등록 ID와 Universe 권한 → `AssetIds.luau` → 기존 장면 연결 → Studio 실제 촬영/전후 비교를 검증한다. 기존 저장·전투·보상·등록 키·정상 연결은 변경하지 않는다.
- 기존 장부/실행 로그에서 검색 시도, 공급처별 후보 수, 신규 확보 수, 실패 단계, 중복 제외, 보류·등록·게임 적용·실촬영 수를 확인할 수 있게 한다. 신규 파일 바이트와 증빙이 실제로 존재할 때만 원본 확보로 집계한다. 검사 통과 및 실제 main 병합·Studio 검증 전에는 완료라고 기록하지 않는다.

