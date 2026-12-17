# 지식카드 대륙·등급 공식 분류표

기존 카드부터 근거에 따라 분류한다. 이 목록은 **어느 대륙의 기존 지식카드로 집계할 수 있는지**를 나타내는 제작 기준이다. 카드의 등급, 획득 확률, 보상, 저장 상태를 바꾸지 않는다. 배틀카드와 동료는 별도 목록으로 다룬다.

**기준:** `9889bcbd489b4405b2d19abeb07f3f8fdf617979`의 [KnowledgeCards](../src/ReplicatedStorage/Shared/KnowledgeCards.luau). [카드별 원시 분류표](knowledge_card_regional_provenance.tsv)는 이 시점의 고유 카드 ID 926개를 전부 기록한다. 기존 926장 중 미지의 땅 15장, 군사학 50장, 출처가 없는 창작 ‘잃어버린 해도’ 1장을 지역 배분에서 제외했다. 나머지 860장 중 **562장에 지역 근거가 있고 298장은 추가 조사 대상**이다.

## 대륙·등급 집계

각 칸은 **카드 수 / 서로 다른 주학문 수**. 같은 대륙·같은 등급·같은 학문의 카드가 여러 장이어도 학문 수는 하나만 센다. 연관 학문은 참고용이지 중복 보상 분류가 아니다.

| 대륙 | 일반 | 고급 | 희귀 | 영웅 | 전설 | 각 등급 주학문 5개까지 부족 |
|---|---:|---:|---:|---:|---:|---:|
| 유럽 | 122 / 31 | 117 / 26 | 91 / 23 | 28 / 11 | 8 / 4 | 1 |
| 동아시아 | 6 / 4 | 6 / 5 | 11 / 6 | 1 / 1 | 1 / 1 | 9 |
| 미주 | 19 / 6 | 38 / 7 | 29 / 7 | 0 / 0 | 1 / 1 | 9 |
| 중동 | 0 / 0 | 7 / 4 | 1 / 1 | 1 / 1 | 0 / 0 | 19 |
| 남·동남아시아 | 2 / 2 | 16 / 5 | 16 / 6 | 0 / 0 | 2 / 2 | 11 |
| 아프리카 | 6 / 3 | 20 / 6 | 10 / 5 | 0 / 0 | 3 / 2 | 10 |
| 확인된 카드 합계 | **155** | **204** | **158** | **30** | **15** | **59** |
| 지역 근거 추가 조사 | 72 | 107 | 85 | 34 | 0 | 집계 제외 |

수록 카드와 지역 근거의 부족은 별개다. 0은 게임에 해당 대륙 소재가 전혀 없다는 뜻이 아니다. 확인된 전설 카드가 **15장**이지만 주학문이 다섯 개인 대륙은 아직 없다. 지역×등급의 주학문 5개 기준에서 전설만 20자리, 영웅은 23자리가 비었다. 낮은 등급은 추가 조사 대상부터 근거를 찾아 채운다. 높은 등급은 기존 카드를 부족 수치에 맞춰 승급하지 않는다.

## 포함·보류 규칙

1. **등급과 주학문:** 기존 카드의 `rarity`와 [KnowledgeTaxonomy.path](../src/ReplicatedStorage/Shared/KnowledgeTaxonomy.luau)의 `discipline`을 그대로 쓴다. 명시된 `meta.discipline` 우선, 없으면 기존 `field` 매핑. 새 등급이나 분류를 이 문서에서 만들지 않는다.
2. **직접 지역 근거:** `meta.region`이나 `visitPort`가 [Ports](../src/ReplicatedStorage/Shared/Ports.luau)의 실제 항구로 확인되고 같은 대륙을 가리킬 때 우선한다. 실제 세계에서 그 지식이 발상한 장소라는 뜻은 아니다. 예를 들어 베네치아에서 읽는 기록은 발견 위치이며 기록 속 사건의 장소와 다를 수 있다.
3. **발견 경로 대체 근거:** 직접 근거가 없으면 [Sites](../src/ReplicatedStorage/Shared/Sites.luau)의 구체적인 탐험지에서 ID가 실제 발견 후보인지 확인한다. 지역 섞임 사례가 있는 일반 `survey_` 묶음과 대륙이 여럿인 후보는 제외한다. 이름 있는 현장으로도 대륙이 하나로 좁혀지지 않으면 보류한다. 이 근거는 게임 내 발견 지역만 확정한다.
4. **전설의 별도 사실 확인:** 지역 대장정·고정 전설 조우 및 정확히 일치하는 대상 이름과 원화를 대조한 경우에만 보충한다. 보상을 주는 항구, 배틀 진영, 원화 목록의 `ports`만으로 원산지를 정하지 않는다. 예를 들어 그림 목록은 기자 피라미드에 무스카트를 연결하지만 [원더 장면](../src/ReplicatedStorage/Shared/WonderScenes.luau)과 원화의 대상은 기자의 대피라미드다.
5. **보류:** 해역 공통·지역 근거가 없는 창작·교차 지역·오세아니아 등 이 표의 여섯 권역 밖 연결은 억지로 넣지 않는다. 기존 카드의 획득·표시는 이 분류표를 이유로 빼거나 변경하지 않는다. ‘잃어버린 해도’는 표의 6권역 편성에만 제외한다. ‘미지의 땅’과 지식카드 상자를 새로 해금하는 기준이 아니다.

## 기존 전설 15장의 지역 근거

표의 학문은 원문 카드의 주학문이다. 전승은 전승으로, 획득 위치는 획득 위치로만 기록한다. 이 제작 근거를 게임 화면에 별도 딱지로 표시하라는 뜻은 아니다.

| 대륙 | 카드 ID · 이름 | 주학문 | 확인 근거 |
|---|---|---|---|
| 유럽 | `site_stonehenge` 스톤헨지 | 역사·유적학 | `salisbury_plain@london`, 카드 원문 잉글랜드 남부 |
| 유럽 | `site_giants_causeway` 자이언츠 코즈웨이 | 역사·유적학 | `giants_causeway@dublin`, 카드 원문 아일랜드 북동 해안 |
| 유럽 | `site_parthenon` 파르테논 신전 | 역사·유적학 | `q_rg_mediterranean_6`, 원화 목록의 아테네 대상 |
| 유럽 | `myth_kraken` 크라켄 | 신화·민속학 | `Bosses.kraken`, 북해 전승과 베르겐·코펜하겐 등 조우 |
| 유럽 | `myth_sea_serpent` 바다뱀 | 신화·민속학 | `Bosses.sea_serpent`, 런던·더블린·보르도 조우 범위 |
| 유럽 | `myth_siren` 세이렌 | 신화·민속학 | `Bosses.siren`, 베네치아·나폴리·마르세유·제노바 조우 범위 |
| 유럽 | `nav_chronometer` 해상 시계 | 항해술 | `auto_navigation_london_high@london`의 기록 열람 |
| 유럽 | `art_masterpiece` 거장의 걸작 | 예술 | `auto_art_venice_high@venice`의 공방·화랑 기록, 실존 화가는 특정하지 않음 |
| 동아시아 | `site_forbidden_city` 자금성 | 역사·유적학 | `q_rg_east_asia_6`, 자금성 대상·원화 목록의 톈진 연결 |
| 미주 | `site_machu_picchu` 마추픽추 | 역사·유적학 | `potosi_trip@buenos_aires`, `q_rg_americas_6`, 카드 원문 잉카 석조 도시 |
| 남·동남아시아 | `site_angkor` 앙코르 와트 | 역사·유적학 | `q_rg_southeast_asia_6`, 앙코르 원더 장면과 일치 |
| 남·동남아시아 | `relic_iron_pillar` 델리의 철 기둥 | 고고학 | `q_rg_south_asia_6`, 카드 원문 델리 |
| 아프리카 | `site_pyramid` 기자의 대피라미드 | 역사·유적학 | `q_rg_red_sea_6` 보상, `WonderScenes.site_pyramid`에서 기자의 실제 대상으로 식별 |
| 아프리카 | `site_great_zimbabwe` 그레이트 짐바브웨 | 역사·유적학 | `q_rg_east_africa_6`, 카드 원문 남아프리카 내륙 유적 |
| 아프리카 | `relic_mansa_musa` 만사 무사의 황금 순례 | 고고학 | `q_rg_west_africa_6`, 카드 원문 말리의 왕과 순례 기록 |

**별도:** `relic_lostchart`는 [원화 목록](../assets/cardart/world-catalog.json)에서 **해역 공통**이고 지역 항구가 없다. [이야기 `lc_5`](../src/ReplicatedStorage/Shared/Story.luau)는 암스테르담에서 조각을 맞추는 장면만 확인한다. 따라서 원산지·전설 학문 자리 모두 **미배정**이다. 원본 등급은 전설 그대로다.

## 카드별 표 갱신

TSV 열은 `card_id, grade, primary_discipline, battle_region, status, evidence_kind, evidence_ref`다. `anchor`만 위 대륙 행에 포함하고, `unresolved`는 확인할 자료 목록, `excluded`는 이번 권역 분배에서 제외한 카드다. 원본에서 추가·수정된 카드는 실제 근거, ID, 주학문을 대조한 뒤 이 표에 한 줄만 더한다. 국가나 현장의 지역을 확정할 수 없는 경우는 `-`로 유지한다.

<details>
<summary>지역 교차표: 확정에 사용한 Ports.country 코드</summary>

- 유럽: `austria corsica crete dalmatia denmark england estonia finland france germany gibraltar gotland greece ireland italy livonia mallorca malta naples netherlands norway papal poland portugal prussia ragusa rhodes russia sardinia scotland sicily spain sweden tuscany venice`
- 동아시아: `china formosa japan korea macau`
- 중동: `hejaz levant mesopotamia oman persia yemen`
- 남·동남아시아: `bengal borneo burma celebes ceylon coromandel gujarat java malabar malay moluccas philippines portuguese_india siam vietnam`
- 아프리카: `algeria angola benin cape cape_verde dahomey egypt gold_coast guinea mauritius morocco mozambique niger_delta sao_tome senegal sierra_leone somalia swahili tripoli tunisia`
- 미주: `bahamas barbados brazil california canada carolina chile cuba hispaniola jamaica louisiana new_england new_france new_granada new_netherland new_spain newfoundland pacific_northwest panama pennsylvania peru puerto_rico quito rio_de_la_plata russian_america suriname trinidad venezuela`
- 한 국가 코드가 여러 권역을 덮는 경우는 항구 자체를 대조한다: `thessaloniki` 유럽, `istanbul`·`smyrna` 중동. 거기에 없는 애매한 대서양·태평양 섬을 출신국이 유럽이라는 이유로 유럽에 넣지 않는다.

</details>
