# Mare Essentia 원더·유적 현황 장부

검증 기준: `d149d341cb1b7e4bca3f98aacaa95335c1c76e17`. 개발 원본을 읽어 확인한 목록으로, 플레이어 상태·출시 버전·자산·기존 방문 조건은 변경하지 않는다.

- **전용 원더 9종:** `WonderScenes.Scenes`의 서로 다른 카드 ID 9개. 전부 해당 세계에서 사용 허가가 기록된 고유 원화 ID와 클라이언트 번호가 일치한다. 첫 획득 연출과 발견 후 카드 상세의 **원더 연출 다시 보기**는 소스에 있다. 기본 관람은 이 연출을 뜻하며, 원본 Roblox의 실물 3D 입장이나 배포 확인과는 다르다.
- **현재 획득:** 9종 중 6종은 기존 탐험 보상 목록에 들어 있고, 그중 **스톤헨지·만리장성 2종**만 관련 현장 경유다. 나머지 **4종은 대리 위치 또는 지리 불일치**다. 별도로 대장정 보상에도 6종이 있다(스톤헨지·페트라·마추픽추 3종 중복). 탐험 보상 후보와 실제 현장 입장은 서로 다른 증거다.
- **후속 플레이:** 정확히 지정된 현장 의뢰 **1종(스톤헨지)**, 실제 현지 인물 장면 **1종(만리장성)**, 대리 현장을 쓰는 기존 카드 항로와 실제 학문 보고를 요구하는 문헌 연구 **1종(마추픽추)**. 9종에 대한 전용 복원·전시 완료는 이 기준 소스에서 입증되지 않았다. 모아이만 기존 유물 분류 때문에 일반 박람회의 개인 카드 전시에 후보로 들어갈 수 있다.
- **백과 분류와 별개:** 전체 지식 카드 **950**, 원본 분야 `Site` **115**, 실제 백과 분류 함수 `kindOf(card) == 'wonder'` **81**. 81종에는 전용 원더 8종이 포함되고, 모아이만 `relic`으로 분류된다. 이 숫자를 합산하여 원더 수로 쓰지 않는다.

## 1. 전용 원더 9종

아래 지명은 **게임 내 진입·획득 위치**다. 출판·연구·가상 플레이 위치를 실제 유적 소재지로 해석하지 않는다. 탐험의 일반 모험 레벨·보급·연도·보상 판정과 기존 대장정 순서를 유지한다.

| 원더 / 카드 ID(기존 카드 제목) | 현재 기본 획득·현장 | 실제로 더 할 수 있는 것과 한계 | 등록된 연출 원화 |
|---|---|---|---|
| 스톤헨지 `site_stonehenge` | 런던 → `salisbury_plain` 솔즈베리 평원(모험 3, 3일). 북해 대장정 끝 `q_rg_north_sea_6`(서로 다른 항구 10곳)도 지급. | `q_field_north_sea_2` ‘솔즈베리의 돌’은 앞 단계 뒤 같은 장소·같은 카드를 현장 증거로 조사. `Terrain/field_salisbury_plain`은 별도 등록 배경이고 개별 거석의 3D 동작을 입증하지 않음. | `event_stonehenge` · `82001390887971` |
| 페트라 `site_petra`(바위 도시) | 홍해 대장정 `q_rg_red_sea_2`(언어 카드 3장). 무스카트 `survey_24`(모험 1, 1일)도 카드 후보. | 무스카트 탐험은 대리 지급에 해당하며 [실제 페트라](https://whc.unesco.org/en/list/326/)의 현장 관람·복원이 아니다. | `event_petra` · `92744348418693` |
| 기자의 대피라미드 `site_pyramid`(피라미드) | 홍해 대장정 끝 `q_rg_red_sea_6`(서로 다른 항구 10곳), 별도 해당 카드의 `Sites` 직접 탐험 후보 없음. | 대장정 항구의 방문 수는 [기자](https://whc.unesco.org/en/list/86/) 입장 증거가 아니다. `site_sphinx`·`site_pharos`는 별도 카드다. | `event_giza` · `113866260069525` |
| 앙코르 와트 `site_angkor` | 동남아 대장정 끝 `q_rg_southeast_asia_6`(서로 다른 항구 10곳). 방콕의 `angkor_jungle` ‘앙코르 가는 길’(모험 4, 3일, 방콕 1782+)은 별도 경유지. | 이 필드의 실제 보상은 `zoo_orangutan`·`bot_orchid`뿐이다. 등록 `Terrain/field_angkor_jungle` 배경만으로 [앙코르](https://whc.unesco.org/en/list/668) 사원 조사나 해당 카드 지급을 주장하지 않는다. | `event_angkor` · `78992949267968` |
| 만리장성 `site_great_wall` | 톈진 `tianjin_canal` 대운하 입구(모험 2, 1일), `beijing_road` 북경 가는 길(모험 4, 3일). 톈진은 기존 `PortEras` 기준 1860+. | 실제 톈진 인물 장면 `npc_tianjin_boatman`에서 기록 선택으로도 카드 지급. 길·자료 확보는 [장성](https://whc.unesco.org/en/list/438)의 어느 구간을 입장·복원했다는 증거가 아니다. | `event_great_wall` · `95731755777814` |
| 치첸이트사 엘카스티요 `site_chichen_itza`(마야 계단 피라미드) | 아메리카 대장정 `q_rg_americas_4`(포르토벨로에 철 8개 납품) 보상. 해당 카드 직접 탐험 후보 없음. | 포르토벨로 납품은 [치첸이트사](https://whc.unesco.org/en/list/483/) 현장이나 여타 마야 유적의 확인이 아니다. | `event_chichen` · `75150854713637` |
| 라파누이의 모아이 `pac_moai`(모아이) | 아카풀코 `pac_survey_10`(모험 3, 2일, 항구 1550+) 일반 탐험 보상 후보. | [라파누이](https://whc.unesco.org/en/list/715/) 현지 입장이 아니다. `Relic` 개인 보유 카드로 기존 일반 박람회 선택 목록에 들 수는 있으나, 실물 반출·전시·영구 박물관 보존 증거가 아니다. `site_easter_island`는 별도 섬 카드이고 두 번째 원더 연출이 없다. | `event_moai` · `127123617570624` |
| 마추픽추 `site_machu_picchu`(잃어버린 도시) | 아메리카 대장정 끝 `q_rg_americas_6`(서로 다른 항구 10곳) 보상. 부에노스아이레스 `potosi_trip`(모험 5, 4일, 항구 1536+) 보상 후보. | `q_card_continent_new_world` ‘안데스의 돌길’은 같은 대리 장소의 관찰을 사용한다. 별도로 칼라오 기존 연구 `am_qhapaq_nan_engineering`는 `am_inca_quipu`·`site_machu_picchu` 두 카드의 발견과 보고가 필요하다. [마추픽추](https://whc.unesco.org/en/list/274/)·[카팍냔](https://whc.unesco.org/en/list/1459)은 관련되지만 동일 장소·카드가 아니다. | `event_machu_picchu` · `80448815855810` |
| 울루루 `site_uluru`(붉은 바위) | 발파라이소 `pac_survey_14`(모험 3, 3일, 항구 1544+) 일반 탐험 후보. | [울루루](https://whc.unesco.org/en/list/447/) 현지 입장이나 실제 자연 지형 조사로 읽으면 안 된다. 별도 주민 안내·전용 보존 플레이는 확인하지 못했다. | `event_uluru` · `113789201032377` |

원화 열은 전부 `CardArt/` 아래이며, 배경 모델의 등록과 혼동하지 않는다. 위 장소들에서 **동일 필드 키**를 가진 등록 모델은 솔즈베리와 앙코르 경유지 2개(`126821543337991`, `136733526108815`)다. 그 밖의 지역 공용 지형, 일반 랜드마크, 모델 배치, 권한 적용 또는 실제 3D 관람의 성공/실패는 이 열로 판정하지 않았다.

## 2. 별도 백과·건축 목록

아래 **73개**는 백과 원더·유적 81종에서 위 전용 9종과 겹치는 8개를 뺀 **찾아보기용 카드**다. 세관·염전·풍차도 현재의 규칙으로 이 분류에 들어간다. 이를 이유로 도감 기록·카드 ID·보상은 바꾸지 않는다.

- 알함브라: `site_alhambra`
- 아를 원형경기장: `site_arles_arena`
- 아유타야 사원: `site_ayutthaya`
- 바간: `site_bagan`
- 바스라 물길: `site_basra_canals`
- 대시장: `site_bazaar_grand`
- 벨렝 탑: `site_belem_tower`
- 링 오브 브로드가르: `site_brodgar`
- 케이프 코스트 성: `site_cape_castle`
- 카르나크 열석: `site_carnac`
- 무너진 성: `site_castle_ruin`
- 코친 중국식 어망: `site_cochin_nets`
- 원형경기장: `site_colosseum`
- 코파카바나 해안: `site_copacabana`
- 크론보르 성: `site_copenhagen_castle`
- 세관: `site_customs_house`
- 데지마: `site_dejima`
- 건선거: `site_dry_dock`
- 이스터 섬: `site_easter_island`
- 에든버러 성: `site_edinburgh_castle`
- 엘미나 성: `site_elmina_castle`
- 수상 시장: `site_floating_market`
- 자금성: `site_forbidden_city`
- 자이언츠 코즈웨이: `site_giants_causeway`
- 히랄다 탑: `site_giralda`
- 골든게이트: `site_golden_gate`
- 고레 섬: `site_goree`
- 그레이트 짐바브웨: `site_great_zimbabwe`
- 하드리아누스 방벽: `site_hadrian_wall`
- 하기아 소피아: `site_hagia_sophia`
- 함부르크 창고 거리: `site_hamburg_speicher`
- 함피: `site_hampi`
- 헤르쿨라네움: `site_herculaneum`
- 흰 해오라기 성: `site_himeji`
- 독립 회관: `site_independence_hall`
- 킬와 키시와니: `site_kilwa`
- 크론보르 성: `site_kronborg`
- 인트라무로스: `site_manila_intramuros`
- 첨탑: `site_minaret`
- 몽생미셸: `site_mont_saint_michel`
- 무스카트 쌍성: `site_muscat_forts`
- 나스카 선: `site_nazca`
- 뉴그레인지: `site_newgrange`
- 시드니 코브: `site_opera_cove`
- 파이스툼의 신전: `site_paestum`
- 불탑: `site_pagoda`
- 옛 파나마: `site_panama_viejo`
- 파르테논 신전: `site_parthenon`
- 페르세폴리스: `site_persepolis`
- 핏케언 섬: `site_pitcairn`
- 폼페이 유적: `site_pompeii`
- 퐁 뒤 가르: `site_pont_du_gard`
- 포트로열: `site_port_royal`
- 퀘벡 성채: `site_quebec_citadel`
- 리가 길드 회관: `site_riga_guild`
- 로마 수도교: `site_roman_aqueduct`
- 로마 목욕장: `site_roman_baths`
- 염전: `site_salt_pans`
- 쉐다곤 파고다: `site_shwedagon`
- 스카라 브레: `site_skara_brae`
- 스핑크스: `site_sphinx`
- 향신료 시장: `site_spice_market`
- 수상 가옥: `site_stilt_house`
- 제당소: `site_sugar_mill`
- 대리석 묘당: `site_taj_agra`
- 테노치티틀란: `site_tenochtitlan`
- 태양의 피라미드: `site_teotihuacan`
- 팀북투: `site_timbuktu`
- 바다 위 도리이: `site_torii`
- 런던탑: `site_tower_london`
- 웁살라 왕릉 언덕: `site_uppsala_mounds`
- 풍차: `site_windmill`
- 스톤 타운: `site_zanzibar_stone`

예: `site_copenhagen_castle`·`site_kronborg`는 같은 표시명 ‘크론보르 성’이다. 기존 저장을 위해 카드 ID 두 개는 보존하고, 이를 전용 원더 두 개로 늘려 세지 않는다. `PortBuildings.Landmarks` 8종(도시 발전 시설), `KnowledgeTree.Landmarks` 5종(박물관·천문대·연구소·미술관·학술원 건설)도 이름이 겹치더라도 이 원더 목록과 별개다.

## 3. 확장 제안 · 미적용

1. **스톤헨지:** 기존 런던 현장 의뢰와 카드 연출은 그대로 둔다. 서로 다른 배치 관측 기록을 비교하는 선택 연구를 먼저 붙일 수 있다. 기본 관람에 보고·복원 선행 조건을 걸지 않는다. [실제 유적 자료](https://whc.unesco.org/en/list/373).
2. **마추픽추:** 현재 칼라오 문헌 연구는 그대로 두고, 포토시의 기존 보상을 소급 제거하지 않는다. 칼라오 연구·안데스 현장·포토시 은광의 기록에 서로 다른 라벨을 붙이는 작업을 우선한다.
3. **대리 위치 4곳과 앙코르:** 실제 장소의 권리·출처·동선이 입증된 뒤만 현장 조사·보존을 제안한다. 기존 보상·관람을 막지 않고 지도·전시에서는 현장, 모사본, 문헌을 구별한다. 성지·유산 원물 반출이나 실제 복원을 기본 보상으로 만들지 않는다.

## 4. 근거와 확인 한계

[전용 9종·연출 원화](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/WonderScenes.luau#L13-L32) · [클라이언트 재관람](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau#L15402-L15408) · [첫 획득 재생](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau#L20584-L20590) · [클라이언트 재생 조건](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/StarterPlayer/Game.client.luau#L27047-L27056) · [실제 번호 맵](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/AssetIds.luau) · [권한 등록 장부](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/assets-registered.json).

[항구·연도](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/PortEras.luau) · [현장·보상 후보](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Sites.luau) · [대장정·지정 현장](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Quests.luau#L472-L649) · [실제 탐험 정산](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ServerScriptService/Services/Discovery.luau#L470-L536) · [톈진 기존 인물](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/Story.luau#L1472-L1483) · [안데스 카드 항로](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/CardAcquisition.luau#L8-L13) · [칼라오 연구 원전 및 조건](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/KnowledgeRegionalResearch.luau#L17-L22) · [기존 일반 박람회 자격](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ServerScriptService/Services/Knowledge.luau#L503-L576) · [백과 분류 함수](https://github.com/hans1177/jaewoon-games/blob/d149d341cb1b7e4bca3f98aacaa95335c1c76e17/roblox-games/mare-essentia/src/ReplicatedStorage/Shared/KnowledgeCards.luau#L1040-L1062).

검사는 실제 Luau 데이터 모듈로 전용 ID·카드·원화 번호·권한, 현장의 포트 및 레벨·기간·연도, 대장정과 현장 의뢰, 안데스 카드 항로와 칼라오 연구, 톈진 인물 선택, 백과 범위와 중복을 교차 조회했다. Studio/원본 서버에서 영상·터치·입장을 재연하거나 배포 상태를 확인한 검사는 아니다.
