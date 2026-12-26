# 기존 지식카드 943장 재조정 원장

기준 main: `e3525e22f06309626301e22b3111be2fb991d042`. [카드별 원장(TSV)](knowledge_card_reconciliation.tsv)은 현행 백과 데이터의 고유 카드 ID **943장 전부**를 한 줄씩 기록한다. 이 원장 자체는 서버에서 읽지 않으며, 플레이어용 학문 전체 트리를 추가하지 않는다. 별도 전투 카드·신규 후보 6장·미병합 융합 트리는 범위 밖이다.

## 판정

| 점검 | 결과 |
|---|---|
| ID·등급 | 943장 / 일반 245 · 고급 331 · 희귀 260 · 영웅 84 · 전설 23. 과거 926장 ID·등급·분류 주학문 변경 **0건**. |
| 획득 | 943장 모두 현재 소스에 적어도 하나의 획득 경로 참조. 성공 보장·모든 카드의 실기기 완주·개별 저장 확인은 아님. |
| 보고 | 실제 문헌 보고 노드 893장 / 군사학 백과 전용 50장. 발견과 보고는 별개. 기존 카드 직접 효과 80장, 그중 실제 지정 교역품 판매 배율 45장. |
| 분류·선행 | `KnowledgeTaxonomy.audit()` 오류 0건, 발견+보고 선언 그래프 1836개 노드의 순환 0건, 없는 선행 발견·보고·퀘스트 ID 0건. 백과 주학문과 실제 서재 보고가 다른 1장은 별도 유지. |
| 지역 | [과거 926장 분류](KNOWLEDGE_REGIONAL_GRADE_LEDGER.md)의 근거 562 / 보류 298 / 제외 66을 그대로 보존. 추가 17장에 실제 게임 연구 항구를 붙여 현재 확인 579장. |
| 본문 출처 | 정본에 출처 인용 21장, 위키 참조만 194장, 개체 식별자만 2장, 인용 미등록 710장, 전승·창작 분리 16장. 출처 인용 존재와 외부 원문 사실 전수 검증은 다르다. |
| 도감 원화 | 정확한 런타임 `CardArt.Art` ID와 등록 및 **사용 권한**이 일치하는 100장. 정본 카탈로그에만 있는 430장, 직접 연결도 카탈로그 항목도 확인되지 않은 413장. 모두 Roblox 실제 화면은 미검증. |
| 중복 | 같은 제목 20쌍 40장, 전부 설명이 서로 다름. 별도로 다른 제목인데 설명 한 줄이 같은 1쌍, 위키·개체 포인터를 공유하는 8장, 검증된 런타임 원화 ID를 공유하는 0장. 이름·포인터·이미지 지문만으로 두 카드를 같은 지식으로 확정하지 않는다. |

### 실제 조정과 보류

- **몰디브 환초 `geo_maldives_atoll`:** `geo_atoll`과 같은 한 줄 설명을 쓰고 있었지만 다른 카드다. 기존 실제 [콜롬보 출발 몰디브 탐험 풀](../src/ReplicatedStorage/Shared/Sites.luau#L464)의 대상을 도감 설명과 발견 문구에 명시했다. 일반 환초 `geo_atoll`의 문구와 말라카 절차를 건드리지 않았다. 두 ID·희귀도·획득·이미 소유한 카드·원화는 유지한다. TSV의 중복 열은 수정 전 기준 결과를 남긴다.
- **같은 제목은 유지:** 예를 들어 멕시코 만류의 `geo_gulfstream`은 [10일 이상 항해 도착 시 기존 발견 경로](../src/ServerScriptService/Services/Sailing.luau#L407-L409), `geo_gulf_stream`은 다른 탐험 데이터에 연결된다. 같은 현상이어도 각각의 카드 기록·선행과 이력을 지우지 않는다. 실제 새 문헌이나 발굴 보고와 포괄 개념의 차이를 먼저 확인한다.
- **분류 1건 보류:** 공기 펌프 실험 `che_air_pump`은 백과 정본 분류 `chemistry`, 실재 기존 보고 노드 `physics`. 한쪽을 일괄 수정하면 학자·도시 연구·상자 분류가 바뀔 수 있다. 그대로 유지하며, 필요하면 후속으로 물리학 연관 표기만 검토한다.
- **언급만 있는 원화는 등록으로 보지 않음:** 독립된 카탈로그/그림을 사용 권한·정확한 카드 키·도감 연결과 비교한다. 실제 라벨 누락과 대상 불일치는 사진/원본을 확인하기 전까지 재사용하거나 자동 교체하지 않는다. 추가 17장의 본문 인용 및 연구 경로는 있으나 이 기준의 직접 도감 원화는 모두 0장이다.

### 지역은 장소와 출처를 구분

각 칸은 **장수 / 분류 주학문 수**. 아래 지역은 플레이상의 발견 또는 연구 근거이고, 그 문화의 발상지나 현재 영유권을 뜻하지 않는다. 예를 들어 부산에서 읽는 직지는 부산에서 인쇄됐다는 뜻이 아니다.

| 지역 | 일반 | 고급 | 희귀 | 영웅 | 전설 |
|---|---:|---:|---:|---:|---:|
| 유럽 | 122 / 31 | 117 / 26 | 91 / 23 | 28 / 11 | 8 / 4 |
| 동아시아 | 6 / 4 | 6 / 5 | 11 / 6 | 3 / 3 | 2 / 2 |
| 미주 | 19 / 6 | 38 / 7 | 29 / 7 | 3 / 3 | 1 / 1 |
| 중동 | 0 / 0 | 8 / 4 | 1 / 1 | 3 / 3 | 1 / 1 |
| 남·동남아시아 | 2 / 2 | 16 / 5 | 17 / 7 | 2 / 2 | 2 / 2 |
| 아프리카 | 6 / 3 | 20 / 6 | 11 / 6 | 3 / 3 | 3 / 2 |

<details><summary>기존 원장 이후 추가 17장 확인</summary>

| 카드 ID | 플레이 지역 | 실제 연구 항구 | 기존 등급 |
|---|---|---|---|
| `af_ahmad_baba_1615` | 아프리카 | `elmina` | Epic |
| `af_kilwa_mosque_vaults` | 아프리카 | `kilwa` | Rare |
| `af_sahel_justice_manuscript` | 아프리카 | `dakar` | Epic |
| `af_timbuktu_important_stars` | 아프리카 | `dakar` | Epic |
| `am_chinampa_raised_fields` | 미주 | `veracruz` | Epic |
| `am_maya_venus_tables` | 미주 | `campeche` | Epic |
| `am_qhapaq_nan_engineering` | 미주 | `callao` | Epic |
| `ea_donguibogam_1613` | 동아시아 | `busan` | Epic |
| `ea_hunminjeongeum_haerye` | 동아시아 | `busan` | Legendary |
| `ea_jikji_movable_type` | 동아시아 | `busan` | Epic |
| `me_al_jazari_elephant_clock` | 중동 | `basra` | Epic |
| `me_ibn_sina_canon` | 중동 | `istanbul` | Legendary |
| `me_mesopotamian_marsh_habitat` | 중동 | `basra` | Uncommon |
| `me_persian_qanat` | 중동 | `bandar_abbas` | Epic |
| `sa_angkor_water_network` | 남·동남아시아 | `bangkok` | Epic |
| `sa_borobudur_story_reliefs` | 남·동남아시아 | `batavia` | Epic |
| `sa_melaka_shared_market` | 남·동남아시아 | `malacca` | Rare |

</details>

## 상자·저장 안전

- 백과 ID, 획득 상태, 보고 상태, 기존 등급과 상자의 영수증을 보존한다. 승급·강등은 [획득 모험 XP](../src/ServerScriptService/Services/Discovery.luau), [도감 강화 비용](../src/ServerScriptService/Services/Codex.luau#L58-L60), [이전 지식 전투 자료 계산](../src/ReplicatedStorage/Shared/KnowledgeBattle.luau#L37-L52)과 [전 세계 등급별 한 번 수집 상태](../src/ReplicatedStorage/Shared/StoryBattleChest.luau#L135-L174)에 영향을 줄 수 있다. 기존 재고·미수령 상자를 다시 돌리는 방식으로 조정하지 않는다.
- **수집 상자와 개별 보고의 구분:** [계속 이어지는 이야기 지시서](ONGOING_STORY_AND_COLLECTION.md)와 현재 `collectionProgress` 및 [실제 수령 핸들러](../src/ServerScriptService/Services/Quest.luau#L549-L571)는 같은 규칙을 설명한다. 수집 상자는 학자의 서재에서 같은 등급의 보유·발견 카드 5장(주학문은 모두 달라야 함)과 사용 영수증을 확인한다. `reported`는 수집 상자의 조건이 아니다. 기존 Luau 대조에서 개별 보고가 0인 발견 카드 5장이 집계되는 것을 확인했다. 별도 학자 보고·연구와 기존 저장·영수증 조건은 바꾸지 않는다.
- 현재 지급 상태는 `stats.knowledgeChestTaken["knowledge:<1–5>"]`에 이전에 사용한 ID/종전 수령 표시와 함께 남고, 확정된 3후보는 `stats.storyBattleRewards`에 보존된다. 지역 원장 재조정으로 기존 지급·후보 또는 "서로 다른 주학문" 집계를 다시 쓰지 않는다.

## 원장 사용법

1. **참조 누락/게이트가 발견되면 먼저:** `gate_or_link_flags`를 본다. 기존 하나의 주학문 불일치는 실제 학문·영수증 영향 확인 후 다룬다. `VerifiedRouteReference`는 코드/데이터 참조이지 실기기 성공이 아니다.
2. **근거 확인:** `NeedsSource`는 백과 인용이 아직 없는 항목이다. `WikiReferenceOnly`·`EntityReferenceOnly`는 출발점이다. 전승·창작, 게임의 발견 장소, 원문 출처, 오늘날의 역사적 장소를 섞지 않는다. `UnmappedLegacy` 298장은 과거의 공용 조사·다지역 등 실제 지역 불확실성을 그대로 보존한다.
3. **표시와 자산:** 먼저 `same_title_peer_ids`·`same_description_peer_ids`·`shared_reference_peer_ids`로 표시를 대조한다. 다른 카드 그림을 이유 없이 복사하지 않는다. 직접 도감 연결은 `CardArt.Art`·`AssetIds`·등록 원장 수치 ID 및 사용권한 일치 기준이다.
4. **검증 방식:** 고정 main의 실제 Luau 모듈과 서버 `Knowledge` 초기화를 실행해 카드·보고·경로를 추출했다. 고정 탐험 풀·퀘스트·이야기/사건·학자 원본, `ScholarMail.personResearchPath`(도도엔스/하비) 및 항해 도착 및 원장을 다시 대조했다. `overall_triage`는 높은 우선순위 표식 한 개만 두며, 지역 보류와 본문 근거 없음이 겹칠 수 있어 원인별 열을 함께 필터링한다. 맨 앞 943개 ID는 이 원장 기준점이며 신규 편입 시 세계/지역 기존 수령 상태에 영향을 주지 않는지 다시 검증한다.
