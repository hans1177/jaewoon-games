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


## 건물 자동 제작 + 칸 수 줄이기 (2026-12-22 오너 "건물도 제작기 자동 제작, 너무 많으면 줄여, 가공 포함")

- 문제: 항구마다 집 3·우물·시장·방앗간·공방(상품·가공품·브랜드 117종)·랜드마크 = 빈칸 2,434개.
- 줄이는 방식(새 체계 없음, 기존 `PortScene.cultureSlot` 대체 순서 그대로: 항구 전용 → 문화권 → 문화권 묶음):
  - 집·시설: 문화권 묶음 6(west·south·levant·tropical·eastasia·japan) × (집 3 + 우물·시장·방앗간·예배당·사원·부두 창고·창고·등대 8) = 66.
  - 공방: 상품·**가공품(p_)**·브랜드(b_) 875칸을 공정 11계열로 묶음 — 압착(올리브·포도주)·양조(맥주·럼·사케·설탕)·직조(면·모·비단·염색)·가마(유리·자기)·대장(철·구리·금은·보석·주화·제련)·조각(상아·흑단·목재·대리석·호박·산호·칠기)·무두질(가죽·모피)·어물(생선·고래기름·진주)·건조(향신료·차·커피·코코아·인삼·향료)·염전(소금·초석·구아노·화약)·낙농(치즈). 6 × 11 = 66 (`PortScene.workshopFamily`).
  - 합계 132개(−95%). 항구별 차이는 기존 지역 색조(`Overrides.regionTint`)와 항구 배치가 만든다. 랜드마크 318칸은 항구 고유라 "건물은 마지막" 순서대로 보류.
- 제작기 `tools/vibe_town_building.py`(Blender): 문화권 양식(벽 재질·지붕 형태·경사·처마 들림·덧창·발코니·목골조·기둥·툇마루·고상식) + 종류별 조립(집 1~3층, 교회 종탑·모스크 돔·첨탑·사원+탑·도리이·계단탑, 풍차·물레방아, 등대, 공방 마당 공정 소품). PBR 아틀라스(회반죽·석재·기와·목재·초가·벽돌·금속·색표). ≤3,000 삼각형.
- 실행: 워크플로 **Vibe Town Props** `items=bld:west_house_1,bld:west_workshop_press,...` (submit=true면 기존 후보 PR → 등록). 등록기는 문화권 묶음 건물 이름만 3,000 삼각형까지 받는다.

### 항구 랜드마크 (2026-12-22 오너 "랜드마크 제작 필요 아이디어 필요 적용")
- 랜드마크는 항구 얼굴이라 묶지 않는다: 181항구 × (base 2~3단계 / full 4단계+) = 362개, 이미 등록된 항구 원본은 건드리지 않음(스테이지가 건너뜀).
- 제작기 `tools/vibe_town_landmark.py`: 원형 19종을 수치로 조립 — 종탑(베네치아 산마르코·세비야 히랄다), 고딕 대성당(루앙·안트베르펜), 성채(런던탑·에든버러 바위성), 별 요새(아바나 모로·산후안·하코다테 고료카쿠), 마누엘 탑(리스본 벨렝), 모스크(이스탄불 미나렛 4·마그레브 사각 미나렛·반다르아바스 바람탑), 탑(광저우 9층), 천수각(에도·오사카), 불탑(양곤 금탑·방콕 프랑), 고푸람(마드라스·코친), 바로크 쌍탑 성당(살바도르·마카오 성바울 정면), 목조 첨탑 교회(보스턴·필라델피아 홀), 양파 돔(상트페테르부르크 금첨탑·싯카), 교역 요새(엘미나·우이다), 롱하우스·마라에(타히티·테르나테), 계단 박공 시청(암스테르담·바타비아·베르겐 브뤼겐), 등대(알렉산드리아 파로스·제노바 란테르나), 성문(뤼베크 홀슈텐·그단스크 크레인·호이안 다리·톈진·부산 문루), 열주 신전(아테네·시라쿠사 폐허·스플리트 궁).
- base는 미완성(비계·지붕 없음·층수 적음), full은 완성(첨탑·깃발·금장). 같은 원형이라도 항구 씨앗으로 비례 ±8~10 %.
- 실행: Vibe Town Props `items=lm:venice_landmark_full,...`. 등록기는 `<항구>_landmark_base|full`을 3,000 삼각형까지 받는다.
### 네발 디테일 고도화 (2026-12-22 "동물 디테일 고도화")
- 몸통 고리 18→22, 다리 8고리(허벅지·어깨 근육 1.3배 → 무릎 → 가는 정강이 `slender`), 다리 윗단은 몸통 안에서 시작(열린 단면 숨김).
- 발굽 `hoof`(짧고 뭉툭한 발, 사슴·순록·멧돼지), 입체 안구(텍스처 눈과 같은 자리), 눈테두리, 밝은 주둥이 끝 `muzzle_c`, 귓속 `ear_in`·귀등 `ear_c`, 등줄기 짙게.
- 삼각형 약 2,300~2,600(상한 3,000 안).


## 모션·춤·파티클 제작기 (2026-12-22 오너 "모션 액션 춤출 수 있을 정도, 다양한 모션 액션 제작기, 파티클 효과 포함")
- `Shared/DanceMoves.luau`(순수): 동작 원소 15종(bounce·sway·jig·heel·spin·bon·fan·samba·waltz·clap·cheer·wave·bow·salute·toast·stomp) → R15 관절 각도·골반 이동. **안무표 한 줄 = 새 춤**(원소·박자 수·BPM·효과).
- 지역 춤 9: 뱃사람 혼파이프(서구)·플라멩코(남유럽)·수피 회전(중동)·삼바·전사 발 구르기(열대)·부채춤(동아시아)·본오도리(일본)·왈츠·축제 춤. 감정표현 6: 손 흔들기·인사·경례·환호·박수·건배.
- `StarterPlayer/DanceEmote.client.luau`: "춤" 버튼 → 목록, 내 캐릭터 Motor6D에 매 프레임 층으로 얹기(Animator 자세 위, 누적 없음), 움직이면 정지. 박자마다 지역 효과 파티클(음표·색종이·붉은/분홍 꽃잎·회전 먼지·등불·반짝이·흙먼지) — 엔진 내장 입자 텍스처라 별도 등록 없음.
- Studio 검사 `mare-dance.json`(속성 `MareDanceRequest`/`MareDanceState`).
- 다음: 축제 기간 항구 주민 군무(Harbor.festivalAt), 동물·몹 생성기 동작(Blender 클립)에 같은 원소 방식 확장, 다른 플레이어에게 보이도록 서버 복제(속성 → 각 클라이언트 재생).
## 계속 고치는 자동 순환 — 개정판(revision) (2026-12-22 오너 "자동 제작·등록·게임 연결 이후 가공하면서 계속 업데이트")

```
제작기 개선 → tools/vibe_revision.py 버전 +1 → 6시간 자동 채우기가 "예전 버전으로 만든 등록 자산"을 찾아 다시 제작
→ 스테이지가 <이름>_r2.._r9 로 새로 등록(원본 키·번호는 그대로, 덮어쓰기 없음)
→ AssetLoader가 최신 개정판을 같은 선반 이름(<이름>)에 올림 → 게임 코드 무변경으로 새 모델 연결
→ 되돌리기 = 개정판 키만 지우면 원본이 다시 그 이름을 차지
```
- 버전표 `GENERATOR_VERSIONS`(제작기별). 모든 영수증·매니페스트에 `generatorVersion`, 개정판은 `revisionOf`.
- 우선순위(자동 채우기 한 순환 24개): 빈 가로등·가판대 절반 → 문화권 묶음 건물 → 항구 랜드마크(주요 항구 먼저) → 개정판 → 나머지.
- (재생성 경로) 제작기 출처 자산만 다시 생성한다. 오너·외부 원본은 아래 **가공 개정판**으로 다룬다.
- 다음 확장: 동물·몹 스테이지도 같은 규칙(현재 마을 전체·몹 매니페스트 패턴 준비), **복장·헤어·수염·모자·장신구**는 `tools/vibe_wardrobe.py`(버전표 예약)로 같은 순환에 넣는다 — 선장실 목록(`MareWardrobe`)은 이름만 참조하므로 개정판이 자동으로 바뀐다.

### 모든 자산 자동 가공 (2026-12-22 오너 "내가 넣거나 외부 원본 상관없이 모든 자산 자동 가공 업뎃, 원화 제외")
- `tools/vibe_refine.py` + 워크플로 **Vibe Refine**(2시간마다·하루 12회, 30개씩, 열린 후보 PR이 있으면 대기): 등록된 모든 3D 자산(마을·선박·사람·동물·몹·성·실내·유물·지형·화물) → 색 배율 굽기(Roblox가 버리는 색), 노멀맵 없는 재질에 색 밝기로 노멀맵 생성, 2048 넘는 텍스처 축소.
- GLB JSON/바이너리만 고쳐 **뼈·스킨·애니메이션·메시 바이트는 그대로**. 바뀐 게 있을 때만 `<이름>_rN` + 영수증(원본 라이선스·저작자 승계, `revisionOf`, 원본 SHA, 작업 목록) + `vibe-refine-manifest.json`.
- 권리: 라이선스가 ND(변경 금지)이거나 `derivativesAllowed:false`면 건너뛰고 보고. 등록기는 정확 해시·원본 등록·권리 승계를 확인해 원본과 같은 라이선스로 등록.
- 로컬 시험: 마을 자산 400개 이상이 색 굽기·노멀맵 대상(마을 원본 대부분이 배율 색 의존).

### 제작·가공 경험치 (2026-12-22 오너 "경험치도 먹으면서, 제작 경험치 가공 경험치 포함")
- `tools/award-department-experience.mjs`: QA PASS 커밋이 새로 추가한 3D 원본 수만큼 그래픽 부서 추가 경험치 — 제작 10, 가공 개정판 5(커밋당 최대 400). 장부 `production`에 누적(제작 수·가공 수·경험치), 기록마다 `productionAssets`·`refinedAssets`·`productionXp`.
