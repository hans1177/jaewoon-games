# 마레 지역별 교역·생산 연결 현황

**기준:** main `0058139c13c464478dc91bee27dac3064279a7b7`. 코드·등록 장부 기준 현황이다. 플레이어 저장, Studio, Roblox 라이브 배포, 역사상 실제 개항 또는 운송 영수증을 인증하지 않는다. [전체 119품목 × 181항구 연결 JSON](regional-commodity-coverage.json)은 이 리비전의 검수 결과이며 게임이 읽는 정본이 아니다. 숫자나 매핑은 원본 Lua를 고친 뒤 다시 산출한다.

## 범위와 실제 차이

- **교역:** 기초 상품 ID **71**, 시뮬레이션 가공품 **33**, 지역 브랜드 **15**, 합계 **119**. 각 품목에 선언된 공급·수요 항구가 하나 이상 있다. 여기서 기초는 `p_`/`b_`가 아닌 카탈로그 행의 뜻이며, 이미 만든 치즈·기름 등이 생원료라는 뜻이 아니다.
- **1517년 이어가기:** 항구 **181** 중 `PortEras` 기준 **136**곳이 열려 있다. 품목 **105**개는 열린 항구에서 게임 원산지 표를 통과하는 공급 표기가 하나 이상 있다. 항해 레벨·항해지식·현장 발견·항구 발전·길드·관세·금수·실물 재고까지 통과했다는 뜻은 아니다. 시작 시점에는 아래 **14**개의 정합 공급지가 없다.
- **별개 축:** 시장 구매·화물 입력과 개인 채집/재배·목축·채굴, 도시 NPC 생산, 공방 가공, 주점 음식은 서로 다른 경로다. 구매한 양모나 우유로 가축을 만들거나 올리브유를 종자로 쓰지 않는다. 생과·살아 있는 씨앗·가축과 화물용 쌀·면화·인삼의 동등성은 따로 검증해야 한다. 광산 원석·요리 그릇은 등록된 별도 화물 ID가 있을 때만 화물로 취급한다.
- 감자 `potato` / `am_potato`는 기준 main에 있다. 과야킬 실물 초기 공급과 더블린 수입 수요가 연결되어 있고, 더블린 등 타항은 시작 감자 재고가 0이다. 일반 교역을 통한 운송·판매·실물 재매입이 가능하나, 그 구매나 보유만으로 현지 씨감자·재배·농장 권리를 주지 않는다. `Goods.resourceKind=crops`는 정의되어 있으나 `ProductionChains.ClassOf` 농산 원료 분류에는 아직 없다.

## 게임 해역별 교역표

해역은 항로 규칙 `Regions.of`의 게임 구획이다. 실제 대륙·작물 원산지 경계가 아니다(예: 과야킬·카야오는 같은 게임 `pacific` 해역).

| 해역 | 전체 항구 | 1517 개항 | 기초 상품 공급 표기 종류¹ | 1517 개항·원산 필터 통과 종류² |
|---|---:|---:|---:|---:|
| 유럽·지중해 (`europe`) | 74 | 69 | 37 | 56 |
| 서아프리카·대서양 섬 (`w_africa`) | 16 | 14 | 13 | 20 |
| 신대륙·카리브해 (`new_world`) | 28 | 11 | 26 | 25 |
| 남아프리카·인도양 (`indian`) | 20 | 18 | 23 | 31 |
| 동남아·극동 (`far_east`) | 26 | 15 | 29 | 32 |
| 태평양·오세아니아 (`pacific`) | 17 | 9 | 22 | 17 |

¹ 해당 해역의 모든 시대를 합친 기본 카탈로그 공급 표기. ² 가공·브랜드 포함, 동일 품목은 여러 해역에 있을 수 있어 행 합계가 105가 되지는 않는다. 사업 권리나 실제 재고 증거가 아니다.

### 1517 개항·원산 조건을 통과하는 공급지가 없는 14품목

‘첫 정합 공급 표기’는 이후에 두 카탈로그 조건만 처음 맞는 연도다. 실제 공장·브랜드 단계와 수입 시점은 별도다. ‘1517 초기 선반’은 양수 판매 가능량을 가진 **새 경제 시뮬레이션의 도시**로, 이미 설정된 초기 경제 분포일 수 있다. 항구가 정당하게 제공한 시장매입 후보는 될 수 있지만 실제 타 지역으로부터 운송됐다는 증거나 특산 구매 승인까지 증명하진 않는다. 양수 9개, 0개 5개다. 일반 상품이 장부 슬롯 없이 구매 가능한 기존 예외는 실물 초기 재고에 넣지 않았다.

| 품목 | 첫 정합 공급 표기 | 1517 세계 초기 실물 선반 후보 |
|---|---|---|
| 바타비아 선별 커피 (`b_batavia_tea_cure`) | 바타비아 1619 | 없음 |
| 브리지타운 섬 럼 (`b_bridgetown_sugar_rum`) | 브리지타운 1627 | 없음 |
| 나가사키 청동 세공 (`b_nagasaki_smelt_copper`) | 나가사키 1571 | 없음 |
| 코치닐 (`cochineal`) | 베라크루스 1519 | 암스테르담·런던·루앙·세비야·베네치아 |
| 구아노 (`guano`) | 카야오 1537 | 암스테르담·함부르크·런던·루앙 |
| 옥 (`jade`) | 톈진 1860 | 이스탄불·런던·베네치아 |
| 카우리 목재 (`kauri`) | 오클랜드 1840 | 암스테르담·함부르크·런던·플리머스 |
| 옥수수 (`maize`) | 뉴욕 1624 · 필라델피아 1682 | 리스본·런던·세비야 |
| 초석 (`nitrate`) | 발파라이소 1544 | 암스테르담·안트베르펀·함부르크·런던·루앙 |
| 맥주·옥수수 가공 (`p_beer`) | 필라델피아 1682 | 없음 |
| 비료 (`p_fertilizer`) | 카야오 1537 | 없음 |
| 백단향 (`sandalwood`) | 현재 원산 표에서 정합한 곳 없음 | 암본·암스테르담·이스탄불·리스본·런던·마카사르·세비야 |
| 향신료 (`spice`) | 현재 원산 표에서 정합한 곳 없음 | 아크레·알렉산드리아·암스테르담·안코나·반다르아바스·바스라·베이루트·코펜하겐·그단스크·이스탄불·제다·쾨니히스베르크·리스본·런던·무스카트·이즈미르 |
| 바닐라 (`vanilla`) | 베라크루스 1519 | 암스테르담·런던·루앙·베네치아 |

향신료와 백단향은 `Ports.produces` 자체가 비어 있지 않다. 현재 행들의 게임 해역이 `Harbor.ORIGIN`/이식 표와 맞지 않아 위 출력에 남는 경우다. 사료로 입증된 집산 판매를 현지 작물 채취·재배로 바꾸거나, 숫자를 채우려고 시작 재고를 전국에 배정하지 않는다.

## 현장 산지와 개인 사업

### 기존 현장 확인 10곳: 지질 6, 식물 3, 어장 1

`Sites.MarketSources` 정의만 센다. 현장에서 실제 표본 카드 획득 및 시장 재고 확인에 연결된 목록이며 개인 광산·광물 자동생산을 뜻하지 않는다. 영국 데번이나 골드코스트 표본 기록과 이름뿐인 다른 광산/원석 카드는 구분한다.

| 산지 유형 | 현장 | 교역 화물 | 현장 ID |
|---|---|---|---|
| 식물 산지 | 암본 향신료 농장 (암본) | `cloves` | `ambon_spice` |
| 식물 산지 | 반다 육두구 숲 (반다) | `nutmeg` | `banda_nutmeg` |
| 식물 산지 | 실론 계피 숲 (콜롬보) | `cinnamon` | `colombo_cinnamon` |
| 광물·채석·사금 | 라트나푸라 보석 광산 (콜롬보) | `gems` | `colombo_gems` |
| 광물·채석·사금 | 로디언 탄광 (에든버러) | `coal` | `edinburgh_colliery` |
| 광물·채석·사금 | 황금 해안 사금터 (엘미나) | `gold` | `elmina_goldfields` |
| 광물·채석·사금 | 발트 호박 해변 (그단스크) | `amber` | `gdansk_amber_beach` |
| 광물·채석·사금 | 데번 주석 광산 (플리머스) | `tin` | `plymouth_tin` |
| 광물·채석·사금 | 은광 산지 (나가사키) | `silver` | `silver_mine` |
| 어장 | 그랜드뱅크 어장 (세인트존스) | `fish` | `stjohns_banks` |

생선 공급 표기와 기존 수산업 후보는 해안 **25**곳, **1517 개항+시대 필터 18**곳이다. 실제 수산업은 지방 발전 2단계 이상 및 현지 생선 생산 활성화가 필요하다. 기본 항해 조업의 보급품 결과를 교역 화물 `fish`로 합산하지 않았다.

### 농장: 후보 6, 현지 연구 연결 1, 과수원 0

| 장소 | 생산 화물 | 정확히 연결되는 기존 모델 | 상태 |
|---|---|---|---|
| 암스테르담 / `amsterdam_dairy` | 우유 (`milk`) | `Animals/cow` / Model 83562948192460, 사용권 등록 장부 true | 현지 연구 없음 · 보류 |
| 부산 / `busan_rice` | 쌀 (`rice`) | `Terrain/veg_rice_mature` / Model 135716569832139, 사용권 등록 장부 true | 현지 표본·보고·연구·운영권 조건부 |
| 찰스턴 / `charleston_rice` | 쌀 (`rice`) | `Terrain/veg_rice_mature` / Model 135716569832139, 사용권 등록 장부 true | 현지 연구 없음 · 보류 |
| 코친 / `cochin_rice` | 쌀 (`rice`) | `Terrain/veg_rice_mature` / Model 135716569832139, 사용권 등록 장부 true | 현지 연구 없음 · 보류 |
| 런던 / `london_sheep` | 양모 (`wool`) | `Animals/sheep` / Model 73921282007891, 사용권 등록 장부 true | 현지 연구 없음 · 보류 |
| 오사카 / `osaka_rice` | 쌀 (`rice`) | `Terrain/veg_rice_mature` / Model 135716569832139, 사용권 등록 장부 true | 현지 연구 없음 · 보류 |

부산 경로는 `busan_rice_paddy_visit` → `bot_busan_paddy_specimen` → 같은 항구 학자 보고 → `bot_busan_paddy_cultivation` → 운영권 의뢰다. 일반 항구의 해당 작물 데이터/축사 자산만 존재해도 본인의 사업 권리를 주지 않는다. 레시피용 농장 화물과 공방 가공품을 섞지 않는다. 과수입력은 현지 과수 종·정확한 생과 화물·승인 자산·현지 연구 중 빠진 항목을 보완한 뒤 별도 연결한다.

### 공방: 후보 5, 현지 연구 증표 연결 1

| 장소 | 매입 또는 보유 화물 → 실제 제작 화물 | 현지 요구 연구 카드 | 상태 |
|---|---|---|---|
| 암스테르담 | 우유 → 치즈 | `study_amsterdam_milk_cheese_local` | 정확한 현지 연구 증표 미연결 |
| 부산 | 인삼 → 정제 인삼 약재 | `study_busan_ginseng_preparation_local` | 정확한 현지 연구 증표 미연결 |
| 에든버러 | 양모 → 직물(모직) | `study_edinburgh_wool_cloth_local` | 정확한 현지 연구 증표 미연결 |
| 헐 | 양모 → 직물(모직) | `study_hull_wool_cloth_local` | 정확한 현지 연구 증표 미연결 |
| 런던 | 양모 → 직물(모직) | `study_london_wool_cloth_1517` | 연구·첫 납품·운영권 조건부 |

런던 첫 양모 직조는 실제 재료와 암스테르담 첫 납품 기록을 사용한다. 여기서 33개 도시 자동 가공 레시피를 플레이어 공방 조작 33개로 셈하지 않는다. 별도로 표시된 늦은 도시 기술·광산·부두 시설도 초반 개인 공방 권리를 대신하지 않는다.

### 교역소와 주점: 재고·행동·표시를 각각 구분

| 메뉴·서비스 | 동작과 현재 범위 |
|---|---|
| 교역창 → 교역소 운영 (`view.marketOperator`) | 기존 운영권 의뢰와 서버 현지 수요·보유 화물·정산 경로. 교역소 진입 자체가 채집·재배 허가가 아니다. |
| 현지 농장 (`view.farmOperator`) | 기존 연구 상태 및 농장 패널. 실제 `Farm*` 거래는 같은 서버 장부이며 지역마다 표본·운영권을 확인한다. |
| 공방 (`view.workshopOperator`) | 현지 요구 증표 및 최초 납품 뒤 운영. 후보에 이름이 있는 것과 조작 가능한 것의 수를 구분한다. |
| 주점 → 방문/길잡이 (`view.tavernKitchen`) | 암스테르담 치즈 우유 수프 1개: `q_tavern_amsterdam_recipe`에서 레시피, 우유·치즈 소모로 조리, `q_tavern_amsterdam_first_order` 실제 첫 손님을 통해 운영권. 조리음식은 별도 화물 ID가 아니다. 운영권 등록 후 게임 내 하루 한 건의 유료 주문을 처리하고 주방 장부에서 매출을 받는다. 다른 지역 주점은 첫 무료 시식까지 열린다. |
| 항구 투자/수산업 (`view.harbor.fishery`) | 활성화되어야 하는 현지 생산·투자 조건을 읽는 것. 농장/교역소/주점 운영권을 복사하지 않는다. |

## 근거와 사용할 때 주의

- [상품·공급·수요 원본](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Ports.luau), [시대](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortEras.luau), [지역 공급·수요 규칙](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Harbor.luau), [실물 경제의 새 세계와 재고](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Economy.luau), [매매·잠금](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/Trade.luau).
- [시뮬레이션 공정/브랜드·플레이어 작업 의뢰](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/ProductionChains.luau), [현장·시장 산지](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Sites.luau), [현지 산지 판정](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/Discovery.luau), [농장](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/FarmOperations.luau), [공방](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/WorkshopOperator.luau), [런던 증표](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/WorkshopResearchProof.luau), [주점](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/TavernKitchen.luau).
- [서버 표시](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/ServerScriptService/Services/View.luau#L204-L205), [기존 클라이언트 패널 연결](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau#L9768-L9775), [교역소·공방 화면](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau#L12220-L12250), [작성 기준의 등록 장부](https://github.com/hans1177/jaewoon-games/blob/0058139c13c464478dc91bee27dac3064279a7b7/roblox-games/mare-essentia/assets-registered.json). 등록 사용권은 자산을 게임에서 실제로 볼 수 있다는 증거가 아니다.
- 속성 키: `id` / `knowledgeCardId`는 실제 교역·백과 ID, `category`는 카탈로그 계층, `productionClass`가 비어 있으면 그 산업 원료 분류는 정의되지 않음. `listedSupplyPorts`는 지역 표기, `open1517RegionalSupplyPorts`는 개항+원산 필터, `open1517PositiveNPCStockPorts`는 기존 시뮬레이션 시작량이다. `playerSourceStatus` 단독으로 개인 사업을 승인하지 않는다. 지질·식물·어장 현장, 사업 전제와 화물 입출력은 각 상세 섹션을 살핀다.
- 재현: 기존 테스트가 사용하는 Luau 로더 규칙으로 `Ports`, `ProductionChains`, `Regions`, `PortEras`, `Harbor`, `Economy`, `Sites`와 각 사업 서비스를 실제 호출했다. 초기 재고는 `Economy.newWorld({year=1517,seed=21777})`·`tradeSupply`; 이후 카탈로그 첫 표기는 허용 원산 조건을 포트 원본과 함께 비교했다. 타 항구 판매 지시·외부 저장·권한·워크플로·실제 플레이 데이터는 변경하지 않았다.
