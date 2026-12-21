# 바이브 엔진 자체 제작기 — 사용법·규칙·고도화 계획 (2026-12-21 오너 지시)

> ChatGPT·Claude·Codex·Gemini 등 누구든 **원화(2D 그림)를 뺀 3D 자산**을 새로 만들거나 고칠 때 이 문서를 먼저 읽는다.
> 외부 AI 생성 모델 없이 블렌더 4.2 LTS 스크립트가 직접 만든다. 저장소 루트 `AGENTS.md`·`docs/RULES.md`가 항상 우선한다.
> 오너 지시: "모두 자동화해 사람없이", "동물먼저", "건물은 마지막".

## 1. 제작기 목록

| 제작기 | 만드는 것 (Roblox 키) | 예산 | 실행 |
|---|---|---|---|
| `tools/vibe_field_backdrop.py` + `tools/vibe_field_sites.py` | 지상 탐험 원경 `Terrain/field_<지점>`, 해전 먼 해안 `Naval/sea_<해역>_far` | ≤2,500 삼각형, ≤2MB | 워크플로 **Vibe Field Backdrops** (3시간마다 자동, 수동 실행 가능) |
| `tools/vibe_animal.py` + `tools/vibe_animal_stage.py` | 동물 `Animals/<카드id>` (zoo_/am_/pac_) — 헤엄(SWIM)·새(FLYER)·갑각류(ARTHRO)·조개·네발(QUAD) | 1,000~3,000 삼각형, 뼈 ≤50, 필수 동작 | 워크플로 **Vibe Animals** (수동) |
| `tools/vibe_town_prop.py` | 가로등 `Town/<항구>_street_lamp` (발광 유리 메시 `LampGlass`) | ≤1,500 | 워크플로 **Vibe Town Props** 또는 로컬 |
| `tools/vibe_town_stall.py` | 장터 가판대 `Town/<항구>_stall_<품목>`·`<묶음>_stall_<계열>` (부품 `Stall`) | ≤1,500 | 워크플로 **Vibe Town Props** 또는 로컬 |
| `tools/vibe_town_plaza.py` | 광장 중심물 `Town/<항구>_plaza_center` (부품 `Plaza`) | ≤1,500 | 워크플로 **Vibe Town Props** 또는 로컬 |
| `tools/vibe_ship_refit_kit.py` | 선박 강화 키트 `Naval/refitkit_cannon_*`(4) + `refitkit_plate_<함종>`(31) + `ShipRefitKit.luau` | ≤2,500 | 로컬(파이썬, 블렌더 불필요) `--stage` |
| `tools/vibe_town_stage.py` | 위 Town 결과를 `assets/town` + 매니페스트로 제출 | — | 로컬 |
| `tools/vibe_character_authoring.py` + 워크플로 **Vibe Rig Motion Texture** | 사람 골격·모션·텍스처 검사 | 관절≥38, ≤60k | 워크플로 |

규격 정본: 동물은 `docs/discoveries/ANIMAL_RIG_MOTION.md`, 소품은 `docs/port_asset_prompts.csv`(category=lamp·goods·plaza), 원경은 `docs/battle_backdrops/`.

## 2. 자동 흐름 (사람 없이)

```
생성(블렌더) → 자체 검수(예산·뼈·동작·맵·겹침) → 미리보기 PNG
  → 제출: 원본 GLB + .license.json(PROJECT_ORIGINAL_ART, 정확 해시) + vibe-*-manifest.json(정확 해시·QA PASS)
  → PR 병합(기존 gates/qa 통과 시)
  → owner-mare-essentia-assets: 등록기(tools/mare-essentia-upload-assets.mjs)가 매니페스트 정확 해시만 인정해 Roblox 등록
  → AssetIds.luau 자동 갱신 → 게임이 같은 키를 그대로 읽음
```

- **원경·소품**: 매니페스트 해시 = 오너 범위 등록 승인 (`ownerDirective` `2026-12-21-vibe-field-generator` / `2026-12-21-vibe-town-generator`).
- **동물**: 매니페스트 해시 = 공개 검수 승인. 그다음 기존 AI 외형 검사(`sourceVisualContentReview`, 로컬 qwen3-vl 등)를 통과해야 등록된다. 동물은 `assets/inbox-hold/Animals`에 넣는다.
- 게임 연결은 키 이름이 전부다. 이름을 틀리면 게임이 읽지 않는다.

## 3. ChatGPT 사용법

### 3-1. 원경 더 만들기
1. GitHub → Actions → **Vibe Field Backdrops** → Run workflow.
2. `sites` 비우면 계획 앞에서부터 `limit`개. 특정 지점은 `지점:유형[:팔레트]` (예: `naples_vesuvius:volcano:volcanic`). 유형: river_forest·coast_cliff·volcano·fields·mountain·dunes·wetland·islands·fjord·jungle·savanna·sea_far.
3. `submit=true`면 PASS만 후보 PR(`mare-dropbox-inbox-<번호>`)로 올라가고 자동 병합·등록된다. 미리보기는 Actions 결과물(1일)에서 본다.

### 3-2. 동물 더 만들기
1. 먼저 키가 비어 있는지 확인: `AssetIds.luau`, `assets-registered.json`, `docs/ASSET_MANAGEMENT.md`의 오너 해시 목록, `assets/{animals,inbox/Animals,inbox-hold/Animals}`. **어디든 있으면 만들지 않는다(다른 작업자 원본과 경쟁 금지).**
2. 새 종은 `tools/vibe_animal.py`의 표(`SPECIES` 헤엄 / `BIRDS` 새 / `CRUSTS` 갑각류·조개 / `QUADS` 네발)에 한 줄 추가하고, `tools/vibe_animal_stage.py`의 `NAMES`에 학명을 넣는다.
3. Actions → **Vibe Animals** → `species`에 카드id(쉼표), `submit=true`.
4. 로컬: `blender -b --factory-startup --python tools/vibe_animal.py -- --species zoo_dolphin --out build/animals --preview` → `python3 tools/vibe_animal_stage.py build/animals`.

### 3-3. 항구 소품 더 만들기
- Actions → **Vibe Town Props** → `items`에 `lamp:<항구|묶음>`, `stall:<항구|묶음>_stall_<품목|계열>`, `plaza:<항구|묶음>`(쉼표), `submit=true`. 미리보기는 결과물(3일).
- 로컬:
```
blender -b --factory-startup --python tools/vibe_town_prop.py  -- --port venice --out build/town --preview
blender -b --factory-startup --python tools/vibe_town_stall.py -- --asset venice_stall_glass --out build/town --preview
blender -b --factory-startup --python tools/vibe_town_plaza.py -- --port venice --out build/town --preview
python3 tools/vibe_town_stage.py build/town
```
**새로 만들기 전에 공용 묶음으로 충분한지 먼저 본다.** 항구 전용은 대표 항구(지시서 15곳)만. 새 항구는 각 파일의 표(`PORTS`, `PORT_STYLE`, 광장 분기)에 추가한다. 품목 진열은 `vibe_town_stall.py`의 `goods_for`.

### 3-4. Studio 실물 확인
- Actions → **devloop-studio** → `game=mare-essentia`, `script=roblox-games/mare-essentia/tools/devloop/studio-scripts/mare-town-props.json`.
- 항구를 4단계로 지어 가로등 높이·`LampGlass`·조명 수, 가판대·광장 배치와 크기를 기록하고 근접 촬영한다(main에서 실행, 브랜치는 STALE로 거부됨).

### 3-5. 하지 말 것
- 매니페스트·`.license.json`을 손으로 고치거나 해시를 지어내지 않는다(제출 스크립트만 쓴다).
- 예산 초과본, 미리보기를 안 본 결과, 다른 작업자가 이미 가진 키는 제출하지 않는다.
- 동물 `SeaLifeCaptureApprovals`의 `nativeCaptureVerified`는 Studio에서 실제 포획을 확인하기 전에 채우지 않는다.
- 생성기 소품 크기는 PortScene `importedModel`이 실측으로 맞춘다(가로등 높이 10·석등 5, 가판대 폭 6.5, 광장 폭 13). 이 값을 바꾸면 Studio로 재확인한다.
- 건물(주택·랜드마크·공방·방앗간)은 마지막 단계다. 먼저 만들지 않는다.

## 4. 현재 상태 (2026-12-21)
- 원경: 지상 원경 자동 순환 중(3시간마다). 첫 12곳 등록 완료.
- 동물: 11종 제작·전부 등록 — 돌고래·참치·혹등고래·노랑가오리·가넷·흰머리수리·판다·비버·갈매기·바닷가재·굴.
- 소품: 가로등 14 등록(Studio에서 높이·조명 확인), 가판대 56·광장 14 등록, 크기 Studio 반영.
- 공용 소품 72개(묶음 6 × 가로등·광장·가판대 10계열) 등록 — 항구 전용·문화권 것이 없을 때 자동 사용. 현재 항구 문화권 묶음은 우선 로드.
- 나가사키 소품 0개: 원인은 검사 때 모델 로드 순서(활성 항구 아님). 검사가 로드 대기 후 빌드하도록 고쳐 석등·가판대·광장 표시 확인.
- 확인 안 됨: 동물 게임 포획 연결(승인 장부 필요), 공용 묶음 대체(검사 `mare-town-groups.json`).

## 5. 고도화 계획

| 단계 | 내용 | 완료 기준 |
|---|---|---|
| 1 | **공용 소품으로 수 줄이기(적용됨)**: 항구 전용 → 문화권 → **문화권 묶음 6개**(west·south·levant·tropical·eastasia·japan) 순서로 찾는다(`PortScene.cultureSlot`). 가판대는 품목 116종을 **진열 계열 10개**(barrel·cloth·ceramic·metal·timber·fish·hides·curio·sack·crate, `PortScene.stallFamily`)로 묶어 `<묶음>_stall_<계열>`. 가로등 6 + 광장 6 + 가판대 60 = **72개로 181항구 전부** (항구별로 만들면 약 730개) | 등록 + Studio 3개 묶음 확인 |
| 2 | 소품 제작 워크플로 **Vibe Town Props** (적용됨: 생성·검수·미리보기·후보 PR 제출) | 사람 실행 없이 PR·등록 |
| 3 | 동물 확장: 나머지 부족 카드 체형 추가(파충류 SERPENT, 곤충 ARTHRO 날개, 고래류 세분), 동물 워크플로 정기 실행, 갈매기·가재·굴 외형 검사 재시도 | 부족 동물 0 |
| 4 | 품질 고도화: 털·깃 카드 메시, 얼굴 디테일, 소품 LOD, 원경 실루엣 다양화, 자동 비교(미리보기 유사도로 쌍둥이 재생성) | 미리보기 검수 PASS율·Studio 프레임 |
| 4-1 | **선박 강화 실물(적용됨)**: 720 완성 모델 → 공용 키트 35개(`docs/ships/grades.md` 강화 실물 키트). 다음: ★2 돛 개량(보조돛)·★5 금박/문장 키트, 조선소 건조 연출(공용 골조·비계 키트로 건조 단계 표시) · 대포 v2·포문 덮개 적용(`tools/vibe_ship_cannon.py`, 2026-12-22) | Studio 3조합 확인 |
| 5 | 항해 배경 `Naval/voyage_<해역>_near/mid/far` (81, 선택) | 등록 |
| 6 | **건물(마지막)**: 주택 1·2·3, 우물·시장묶음·방앗간, 공방, 랜드마크 — 모듈식 벽·지붕·창 조합 생성기 | 등록 + Studio 겹침·접지 검사 |
| 상시 | 실패 유형 자동 수정(예산 초과→감소, 쌍둥이→재시드), Studio 실측 결과를 생성기 기본값에 반영 | 회귀 없음 |

진행할 때마다 4절 상태를 갱신한다.

## 재질 색 손실 검사 (2026-12-22, 제작기 고도화)

- 원인 사례(Studio 실측): 깃털 모자(흰 텍스처 × 색 배율)·선장 예복·v1 포신(배율만, 텍스처 없음)이 게임에서 흰/회색. Roblox 수입은 텍스처는 살리지만 baseColorFactor는 보장하지 않는다.
- 도구 `tools/vibe_material_audit.py`: `ROBLOX_COLOR_LOSS` 줄로 위험 조각 보고(FACTOR_ONLY / PALE_TEXTURE_X_FACTOR). `--fix`는 배율을 텍스처에 구워(선형 공간 곱) 배율을 흰색으로 바꾼 사본을 만든다(UV 없으면 상수 UV 추가).
- 제작기 게이트: `vibe_town_stage.py`·`vibe_animal_stage.py`·`vibe_ship_cannon.py --stage`는 위험 조각이 있으면 등록하지 않는다(현재 바이브 산출물 0건).
- 기존 자산 현황(2026-12-22 전수): town 349/586, naval 239/319, terrain 247/299, cargo 50/168, people 45/180 파일에 배율 의존 재질. 선박·건물처럼 게임 코드가 재질 이름으로 색을 다시 칠하는 계열은 실제 손실이 아닐 수 있다 → 손실이 Studio에서 확인된 자산부터 `--fix` 사본 재등록 또는 코드 복원.
- 카드 배틀 원화(2026-12-22 "카드 배틀 원화도 미연결 자동 연결"): 오너 드롭박스로 들어와 inbox-hold에 묶여 있던 대륙 카드 39장(동아시아 19·중동 18·남아시아 2, 전부 1400×2000 세로 7:10)을 Claude가 시트로 직접 보고 주제·안전·형식 검수 → `APPROVED_IMAGES.json` 승인 해시 + `modelOriginals` 검수 기록, 원본은 `assets/cardart/src/<id>-1400x2000.png`. 기존 등록기가 승격·등록하고 카드 id(`CardArt/<id>`)로 전투 카드에 자동 연결된다.


## 동물 모두 제작 + 사냥·조업 동물 (2026-12-22 오너 "동물 모두 제작", "아이디어 모두 적용")

- 생성기 확장(`tools/vibe_animal.py`): 같은 몸 설계를 쓰는 종은 `like` 원형 + 형태·색 수치만 다르게.
  - 헤엄 12: 그랜드뱅크 대구·피라냐·비늘돔·비단잉어·혹등고래·흰긴수염고래·만타·가시가오리·바다소 2·바다표범·바다사자.
  - 새 13: 학·황새·플라밍고 2·쇠백로 무리·펠리컨·퍼핀·제비갈매기·가마우지·솜털오리·군함조·금강앵무·극락조. 새 기능 `neck`(긴 목), `bill_w`(넓은 부리).
  - 갑각·조개 4: 카리브 닭새우·푸른 바닷가재·흑진주조개·대왕조개.
  - 네발 7: 단봉낙타·순록·해달 + **사냥 후보** 붉은사슴·멧돼지·검은담비·붉은여우. 새 기능 `antlers`/`brow`(갈래 뿔), `horns`, `tusks`/`tusk_down`(엄니), `hump`(혹), `shoulder`(어깨 혹), `neck_up`(긴 목), `muzzle`(긴 주둥이), `ear_pointed`, 꼬리 `brush`/`tuft`, 색 `fore`/`belly`/`legs_c`/`tail_tip`/`horn`.
  - 새 종 학명은 생성기 보고서 `scientific`에서 스테이지로 전달(표에 손으로 추가할 필요 없음).
- 3차(같은 날 "게속"): 새 몸 설계 **CHAIN**(경로 관 몸 + 가지 촉수, 뼈 = 몸 마디 6 + 가지마다 3마디, 고리 기준축 X 고정으로 나선·S자도 안 꼬임) — 문어·갑오징어(지느러미 치마·사냥 촉수 2)·앵무조개(나선 껍데기)·고깔해파리·해삼(트리팡)·해마. 네발에 `shell`(등딱지 판·납작 돔)·`wide`·`scaly`(비늘)·꼬리 `lizard`/`curl` → 바다거북·갈라파고스 코끼리거북·이구아나·카멜레온.
- 뱀: 헤엄 몸 + 긴 가는 윤곽(SNAKE)·꼬리지느러미 없음·무늬 `blotches`(아나콘다)·`bands`(바다뱀)·`scales`.
- 남은 체형: 곤충(비단날개나비) 1종.

### 사냥·조업 확장 계획 (기존 체계 재사용, 새 체계 금지)

- 이미 등록된 실물로 바로 쓸 수 있는 종: 들소(am_bison), 북극여우, 북극곰, 범고래, 대구(zoo_cod), 청어, 고등어, 연어, 참치, 바다코끼리, 벵골호랑이, 엘크.
- 사냥(`LandHuntOperations.profiles`): 지금은 스톡홀름 무스 1개. 스톡홀름 개인 사냥 장면 작업(다른 작업자 PR 진행 중)이 끝나면 같은 프로필 구조로 추가:
  - 퀘벡 숲 비버·붉은여우·검은담비(모피 무역), 북미 평원 들소, 북극권 순록·북극여우, 유럽 숲 붉은사슴·멧돼지.
  - 프로필은 카드 id·탐험 지역·지형 자산·동물 자산이 모두 등록돼 있어야 열린다(기존 규칙 그대로).
- 조업(`FisheryTracks` 어군 + `RareSeaObservation`): 희귀 관찰 승인 장부가 비어 있어 잠김. 승인 경로를 지키며 후보 순서:
  - 어장 어군: 그랜드뱅크 대구, 북해 청어, 비스케이 고등어, 지중해 참다랑어, 대서양 연어 → 화물 "염장 생선·청어 절임".
  - 희귀 조우: 혹등고래·흰긴수염고래·만타(포획 분류표 `SeaLifeCaptureCatalog`에 이미 후보 행 있음).
  - 채집: 흑진주조개(진주), 닭새우·바닷가재(통발), 해삼(동남아→중국 교역).
- 동물원 지역 전시(`PortScene` 백과 실물 동물원)에 새 실물을 지역별 목록으로 추가(낙타=중동/아프리카, 순록=유럽 북부, 앵무·극락조=신대륙/태평양).
## 자동 채우기 라우터 (2026-12-22 오너 "미구현 자산 제작기로 자동제작·등록·게임 연결까지 모두 자동화")

흐름(사람 없음): `docs/auto_placement_needed.csv` 빈 슬롯 → `tools/vibe_autofill.py`가 생성기별로 나눔 → 각 생성기 워크플로 QA·제출 → 후보 PR 자동 병합 → 등록기(바이브 매니페스트 정확 해시) → AssetIds → **게임은 슬롯 이름 = 자산 이름으로 찾으므로 등록 즉시 연결**.

| 빈 슬롯 | 생성기 | 순환 |
|---|---|---|
| 항구 가로등 `<항구>_street_lamp` | `vibe_town_prop.py` — 전용 설계 없는 항구는 문화권 묶음 설계 + 항구 이름 씨앗 변형(머리 장식·육각·종이 색·높이) | `vibe-autofill.yml` 6시간, 24개씩 |
| 특산 가판대 `<항구>_stall_<품목>` | `vibe_town_stall.py` — 문화권 양식 + 씨앗 차양색, 진열은 그 품목(복합 이름은 아는 품목 토큰으로) | 위와 같음(가로등 1 : 가판대 3) |
| 광장 | 문화권 묶음 공용으로 이미 채움 | — |
| 탐험 지형·바다 원경 | `vibe_field_backdrop.py` | `vibe-field-backdrops.yml` 3시간 |
| 동물 | `vibe_animal.py`(아는 종만) | 수동 지정 → 종 추가 필요 47 |
| 건물(집·랜드마크·공방) | 없음 | 건물은 마지막 |

현황판: `docs/assets/vibe_autofill_board.md`(매 순환 갱신).

### 활용 아이디어(적용 순서 제안)
1. **항구 발전도와 연동**: 1단계 가로등만 → 2단계 특산 가판대 → 3단계 광장. 같은 슬롯 이름이라 발전 단계 조건만 붙이면 된다.
2. **시세 진열**: 그 항구 특산품 시세가 오르면 가판대 진열을 가득, 내리면 반만(같은 모델에 진열 조각 표시 여부).
3. **축제·사건**: 축제 기간엔 가로등 종이색·깃발을 축제색으로(생성기 씨앗만 바꿔 별도 키 `_festival`).
4. **탐험 지형 계절** ✅ 적용: 원경 생성기 `winter` 팔레트, 라우터가 추운 팔레트 등록 지점의 `field_<지점>_winter`를 순환 생성(6개씩), FieldScene은 위도 계절이 겨울이면 겨울 변형 우선.
5. **백과 발견물 실물**: 동물 카드 발견 시 그 실물이 항구 시장·탐험지에 등장(동물 생성기 종 추가와 함께).
6. **선박 ★ 등급**: 이미 적용(대포 v2·포문 덮개·뱃전 띠·금박) — 같은 키트 방식으로 ★2 새 돛천 추가.
## 빈 슬롯 자동 등록 (2026-12-22 오너 "모두 자동 등록")

- 대상: 자동 채우기 현황판의 "원본 있음·등록 대기" 41개.
- 항구 파생 모델 16개: 이전 작업자가 남긴 `requiredSubjectDetailsMissing`(역사 고증·충돌·PBR 미비) 보류를 오너가 면제(`ownerDetailWaiver`). 면제는 그 보류만 풀고, 기존 자율 화면 검수(VIBE_AGENT_VISUAL_REVIEW)·차단 목록·등록기 해시/권리 검사는 그대로 통과해야 등록된다.
- 바다 원경 2개(`sea_arabian_far`·`sea_atlantic_islands_far`): `assets/naval`의 미등록 케니 사본(보류본과 같은 해시)을 빼고 바이브 원경 생성기로 다시 만든다(보류 원본은 inbox-hold에 그대로).
- 탐험 지형: 자연 지형 13개는 바이브 원경 생성기로 생성·제출(`vibe-field-backdrops.yml` sites 지정). 건물 중심 9곳(리스본 항해자 기록관·런던탑 등)은 "건물은 마지막" 순서에 따라 보류.

### 네발 디테일 고도화 (2026-12-22 "동물 디테일 고도화")
- 몸통 고리 18→22, 다리 8고리(허벅지·어깨 근육 1.3배 → 무릎 → 가는 정강이 `slender`), 다리 윗단은 몸통 안에서 시작(열린 단면 숨김).
- 발굽 `hoof`(짧고 뭉툭한 발, 사슴·순록·멧돼지), 입체 안구(텍스처 눈과 같은 자리), 눈테두리, 밝은 주둥이 끝 `muzzle_c`, 귓속 `ear_in`·귀등 `ear_c`, 등줄기 짙게.
- 삼각형 약 2,300~2,600(상한 3,000 안).


## 몹 지시서 연결 (2026-12-22 오너 "곤충도 지시서에 잇지 않어? 몹 지시서도?")
- 정본: `docs/REGIONAL_PREDATOR_BRIEF.md`(실제 포식동물 48 + 신화 48), `docs/discoveries/GIANT_INSECT_BOSSES.md`(거대 곤충 보스 12 + 보류 3). **정상 크기 곤충은 만들지 않는다**(지시서) → `pac_birdwing`은 일반 동물로 제작하지 않음.
- 등록 키: 지시서가 새 카드 id를 금지하므로 `Monsters/pred_<종>`·`Monsters/insect_<형>`·`Monsters/myth_<이름>`. 기존 가상 원형(boss_g27 서리 늑대 등)을 실제 종으로 개명·재사용하지 않는다.
- 1차 포식동물 40종(`tools/vibe_animal.py` QUADS/BIRDS/SPECIES의 pred_*): 늑대·스라소니·구름표범·하이에나·불곰·딩고·울버린·자칼·들고양이·담비·족제비·눈표범·승냥이·삵·느림보곰·아라비아표범·아프리카들개·서벌·카라칼·꿀오소리·퓨마·흑곰·코요테·오소리·수달 2·오셀롯·덤불개·쿨페오·주머니고양이·악어 4(나일·앨리게이터·바다·검정카이만)·하피수리·수리부엉이·뱀잡이수리·쐐기꼬리수리·비단뱀·갈색뱀·긴지느러미뱀장어·물개. 이미 실물이 있는 호랑이·재규어·코모도·데빌·북극여우·북극곰은 기존 Animals 재사용.
- 새 생성기 기능: 털 무늬 `coat`(stripes·rosettes·clouds·spots, `coat_n`), 귀끝 털 `ear_tufts`, 꼬리 `cat`(`tail_w`), 악어 묶음(긴 주둥이·넓적·비늘·도마뱀 꼬리), 포식동물 다리 기본색 = 털색.
- 등록: `tools/vibe_monster_stage.py` → `assets/monsters` + 매니페스트(정확 해시) → 등록기는 기존 보스 원본 경로(PROJECT_ORIGINAL_ART·승인·상업 사용·바이트·SHA)에 매니페스트 일치까지 확인.
- 다음: 거대 곤충 보스 12종용 6다리 HEXA 몸 설계(사마귀·사슴벌레·잠자리·개미귀신 먼저), 신화 중 HOLD 아닌 항목, `FieldMonsterVisual` 조우 연결(지시서 예고→회피→반격 흐름).

### 거대 곤충 보스 12종 — HEXA 몸 설계 (2026-12-22 "제작기 고도화도 게속")
- 지시서 `docs/discoveries/GIANT_INSECT_BOSSES.md` 계약 그대로: Root → Thorax → Head/Abdomen, 독립 다리 3쌍(대퇴·경절·부절), 더듬이 1쌍(개미·말벌 팔꿈치형), 필요한 형만 큰턱·날개(접힘/펼침). 뼈 29~33, 1.5~1.9천 삼각형.
- 사마귀(낫 앞다리·가는 앞가슴)·사슴벌레(큰턱·광택 딱지)·땅딱정벌레·종이말벌(잘록 허리·띠)·잠자리(펼친 날개 4장·긴 배)·메뚜기(높게 접힌 뒷다리)·일개미·대벌레·개미귀신 유충(넓적한 배·낫 턱·굴 파기)·매미·반딧불이(배 끝 발광)·흰개미 병정.
- 동작: Idle·Idle_Look·Walk/Run(삼각 보행)·Retreat·Alert·Threat·Anticipation·Commit(Hit)·Contact·Recover·Stagger·Attack·Hit·Flee_Start·Death(뒤집혀 다리 오므림) + 날개형 Takeoff·Flight·Land, 굴형 Emerge·Withdraw.
- 등록: `Monsters/insect_<형>`(정상 크기 곤충 금지, 지시서). 같은 vibe-animals 워크플로 → `vibe_monster_stage.py`.
