# 마레 중요 기술·국가 운영 장부: 220종

> 전체 흐름, 발전 단계별 내부, 경제·후반 국가 운영, 확장 규칙은 [마레 월드 발전 연계표](WORLD_DEVELOPMENT_CROSSWALK.md)를 따른다. 이 문서는 해당 영역의 상세 원장으로 유지한다.

[기존 학문→기술→교역 원장과 시작 15개국](KNOWLEDGE_TECH_TRADE_CROSSWALK.md)에서 이어지는 내부 개발용 목록이다. 플레이어에게 전체 표를 노출하지 않는다. **11분야 × 20종. 도시 채택 코드와 같은 ID로 연결된 행은 공통 도시 기술 13개, 생산 경제 3개, 시정 시설·행정 4개다. 나머지 200개는 도시의 채택 코드에 같은 ID가 없는 설계 행이다.** 국가 연구·개인 기술은 별도 집계한다. 이 표를 기준으로 새 국가 시설이나 선거가 현재 게임에서 열린다는 뜻이 아니다.

## 실제 연결과 검증 범위

**220은 설계 장부의 행 수이고, 현재 소스에 실제 도시 채택 코드가 있는 건 21개 ID(공통 13 + 생산 경제 3 + 시정 시설·행정 4 + 별도 지역 1)다.** 공통 최초 연구·도시 실용화는 [#19074](https://github.com/hans1177/jaewoon-games/pull/19074), 런던 개인 공방은 [#19125](https://github.com/hans1177/jaewoon-games/pull/19125)이다. 장부의 `stage`는 설계 순위이며 실제 조건은 코드의 `technologyStatus`가 정한다.

| 구분 | 현재 가능한 것 | 아직 뜻하지 않는 것 |
|---|---|---|
| **설계 장부 220** | 공통 도시 기술 13개 + 실제 가공 기술 3개 + 실제 시정 시설·행정 5개 + 같은 ID가 없는 설계 199개. | 전체 표가 실행된다는 뜻이 아니다. 후보의 학문 조건을 기존 공통 기술에 소급하지 않는다. |
| **공통 도시 기술 13** | `Economy.CIVIL_TECH`의 실제 발전 단계·연구 분야 점수·선행·일부 재료 접근·국고를 만족하면 도시가 채택한다. 기술별 최초 도시 기록은 해당 채택과 같은 공용 저장에서 발생한다. | 13개가 모든 도시에서 이미 채택됐다는 뜻이 아니다. 공통 13개에 강제 역사 연도나 개인 다학문 필수 조건을 붙이지 않는다. |
| **생산 경제 3** | 수동 직조틀 `hand_loom` ([#19238](https://github.com/hans1177/jaewoon-games/pull/19238)): 직물·역학 보고 → 기존 모직 가공 한도 +12%. 베르겐 어물 바람 건조 `dried_fish` ([#19258](https://github.com/hans1177/jaewoon-games/pull/19258)): 동물학·기상학 보고 → 기존 염장·건어물 가공 한도 +10%. 포트오브스페인 카카오 건조 선별 `cocoa_drying`: 식물학·기상학·장사 기술 보고 → 기존 공방의 카카오 한도 +8%. | 공용 접수 후에도 도시 연구·공방·국고·실제 잉여 재고가 필요하다. 해당 원료·공정에만 적용하며 새 자산·연도 제한을 추가하지 않는다. |
| **창고 시설 1: 암스테르담** | `raised_warehouse_floor`: 건축학·농학 지식 보고와 현지 시설·연구·목재·국고로 채택. 운영 중인 기존 창고의 비축 곡물·쌀 보관 손실만 50% 감소. | 새 창고 외관이나 침수 피해 모형을 추가한 것이 아니다. |
| **행정 1: 런던** | `civic_appropriation_audit`: 정치·경제·수학 보고 및 기존 길드 장부·관청·통치 연구·국고로 채택. 시청이 남긴 실제 운영비는 최근 절감액에 표시한다. | 별도 건축, 세율 인상, 투표 및 의결 기능은 추가하지 않는다. |
| **문화 시설 1: 베라크루스** | `theater_cue_book`: 극장·번역서 보고와 도시 연구·관청·국고로 채택. 운영 극장에서 런던의 만료된 기존 초청을 기록으로 한 번 상연할 수 있다. | 새 극장·배우·공연 영상, 무승인 공연, 관계 보너스를 추가하지 않는다. |
| **식량 시설 1: 코친** | `public_grain_relief`: 농학·경제학·정치학 보고와 기존 윤작·통치 연구·창고·국고로 채택. 흉작이 있는 날 실제 보유 쌀의 잉여분을 주민 배식에 쓴다. | 가상의 신규 곡물 재고, 무료 거래품, 새 구호소나 정가 보너스를 추가하지 않는다. |
| **시정 시설 1: 베네치아** | `urban_charter`: 법학·정치학·역사학 보고 후 기존 관청과 도시 연구로 채택. 베네치아 상인 공화정이 주택 공급을 채운 날에만 부족한 기존 창고 시공에 도시 공사비의 최대 20%를 우선 배정한다. |
| **지역 기술 1: 반다르아바스** | 기존 `geo_persian_gulf` 보고 → 현지 연구 `me_persian_qanat` → 승인된 도시 자료 제출 → 기존 농장·공예 점수·철 접근·국고가 맞으면 `qanat_water_management`가 농장 식량 계수에 반영된다. 카나트 행은 반다르아바스에서만 보이며, 타 항구에는 해당 항구가 사용할 수 있는 생산·시설 행만 추가된다. [판정 상세](QANAT_CITY_TECHNOLOGY.md) | 설계 행 `qanat`의 지역 시범 구현이며 런타임 ID는 별개다. 공통 최초 채택 13개에 포함되지 않는다. 새 수로 모델, 물·전력 재고와 철 소비를 추가하지 않는다. |
| **베네치아 다학문 → 기존 도시 기술** | 지역 학자 행동 `lens_proof`의 독립 물리·화학·천문 보고를 확인하면 기존 `glassmaking`을 위한 공예 연구에 한 번 기여한다. 채택 후에도 실제 원료 유리가 있어야 가공 생산이 일어난다. [렌즈 검증 자세히](VENICE_LENS_STUDY.md) | 새 도시 기술, 새 렌즈 교역품, 새 망원경 모델 또는 바로 가동된 공방을 보장하지 않는다. |
| **최초 연구 2 / 조건부 시청 조달 3** | 베네치아 `study_pacioli_journal_ledger` → `guild_accounting`, 암스테르담 `study_waghenaer_coastal_profile` → `navigation_charts`의 실제 새 연구만 경합한다. 최초 채택 도시라도 수요·정상 가격·예산이 있을 때만 `dry_dock/timber`, `steam_pumping/coal`, `industrial_metallurgy/iron`의 30 세계일 주문이 열릴 수 있다. [증서·정산 상세](WORLD_FIRST_TECHNOLOGY.md) | 연구 최초·도시 최초·납품 정산은 각각 별개다. 최초라고 모두 조달이 열리거나 시설이 자동 배치되지 않는다. |
| **런던 개인 공방 2단계** | 런던·안트베르펀 기존 연구 자료 3건과 융합 보고 1건, 열린 서재·실제 공방·기존 화물 조건에서 구리 원료로 동선을 뽑고 이어서 철·면화·그 동선으로 유도 고리 1개를 조립한다. 캠페인별 지급·재료 차감은 한 번이다. [공방 상세](LONDON_INDUCTION_WORKSHOP.md) | 개인 실험 재고다. `wire_drawing` 도시 공업, `electric_generator` 산업 발전기, `power_grid` 배전은 그대로 설계 후보다. 가게에서 거래하는 새 상품도 아니다. |

**증거 표기:** 설계(요건만) → 코드 병합(정식 경로가 있음) → native 검증(로컬의 실제 게임 모듈·테스트 데이터) → Roblox 자산 등록·사용권(외형 사용 가능) → 지정 원본 게시(버전/소스 확인) → 해당 행동 실화면 관측(스크린샷·정산 기록)을 구분한다. 마지막 네 항목은 일괄 승격되지 않는다. 런던 대장간 `Town/london_bld_smithy` 91912042400409는 등록표·`AssetIds`가 일치하고 사용권이 있으나, 실험 장치가 3D 배치됐다는 증거는 아니다. [지정 원본 게시 실행](https://github.com/hans1177/jaewoon-games/actions/runs/49125322002)에서 게시와 버전 보고 단계는 성공했다. 대조 시점에 전체 사후 검사와 게시 버전 번호 확인은 남아 있었다. 같은 소스의 [일반 Studio 실행](https://github.com/hans1177/jaewoon-games/actions/runs/49125332605)은 시작 안내 뒤 해도 확인에서 54/1,302단계로 멈췄다. 런던 공방이나 최초 정산의 Roblox 실화면에 도달하지 않았다.

기존 [교차표 도구](../tools/knowledge-tech-trade-crosswalk.mjs)의 `--summary`는 다른 수치와 구분된 `runtimeCoverage`를 출력한다. 220개 설계 행과 현재 `Economy`의 공통·지역·생산 경제·시정 ID, 최초 연구·조달 범위를 각각 출력한다. 201개·미검증 참조 0개는 과거 `c14e860b` 결과이며 이번 병합 정리에서 별도 로컬 검사를 실행하지 않았다. 출시는 기존 배포 기록, 실화면은 Studio나 게임 관측으로 별도 확인한다.

## 다음 연결 후보: 다른 학문 → 실제 시설 → 증명할 결과

현재는 모두 새 시설 동작이 아닌 **조건안**이다. 학문은 아래 후보 행 자체의 AND 관계이며, 기존 보상·시세·기술에 새 필수조건을 소급하지 않는다. 각 학문에서 실제 도달 가능한 카드·보고를 지정하고 확인한 다음에만 새 동작을 해금한다.

| 후보 ID / 서로 다른 학문 | 재사용할 정확한 현행 연결 | 아직 필요한 확인 |
|---|---|---|
| `warehouse_receipt_stock` 상업학 + 장사 기술 + 토목공학 | `study_pacioli_journal_ledger`(장사 기술), `guild_accounting`, 도시 `bld.warehouse`, 기존 `rice`·`maize` 재고 | 창고 인수증과 배치별 잔량을 실제 원장에 연결. 단지 시 재고가 낮아도 창고 피해·대출을 만들지 않는다. |
| `cart_road_survey` 기하학 + 지도학 | 기존 학문 `geometry`·`cartography`와 `study_waghenaer_coastal_profile`(지도학)의 기존 연구 방식만 참고 | 실제 육로 끝점과 연결·통행 권한·이동 시간의 변경까지 확인. 해상 경유점은 육로 증명이 아니다. |
| `street_health_drainage` 보건학 + 토목공학 | 기존 `quarantine`, `civic_hospitals`, 시 `bld.hall`, 별도 연구인 `me_persian_qanat`의 현장 제출 원칙 | 확인된 배수 구역·공공시설 운영만. 현존 보건 계수는 이 새 서비스·병상·질병 모델이 아니다. |
| `printed_broadsheet_distribution` 언어학 + 정치학 + 상업학 | `public_schools`, 시 `bld.school`, 실제 `ReportKnowledge` | 문헌을 실제 만들어 직접 전달하고 현지 학습에 쓰는 기록. 시간이나 기술 이름만으로 인쇄물을 주지 않는다. |
| `budget_consent` 경제학 + 법학 + 정치학 | `law_code_interpretation`(법학, 참고 자료), 기존 `guild_accounting`, 시 `treasury`·통치 점수 `tech.gov` | 실제 관할·위임·헌정 선행 `constitutional_rules`, 유효 결재 및 정산. 이름만으로 예산·투표·선거권을 주지 않는다. |
| `power_grid` 물리학 + 토목공학 + 경제학 | 검증된 개인 `CraftInductionApparatus`를 연구/가공 사례로만 참조 | 후보 선행 `electric_generator`·`standard_measures` 및 발전·배전·소비가 실제로 연결되어야 함. 유도 고리는 전력원이 아니다. |

## 운영은 단순하게

- 플레이어에게는 **필수 실제 지식 보고 → 해금 시설 → 바뀌는 결과**만 보여준다. 여러 학문이 필요하면 각각 정본 증빙이 있어야 한다. 발견만·퀴즈·관련 태그·도시의 합산 기술 점수로 개인 증빙을 대신하지 않는다.
- 도시가 연구를 곧바로 구현하는 것이 아니다. 기존 우선 경로는 같은 건설·국고·실재 재고·가공으로 처리한다. 새 시스템은 기존 규칙으로 의미 있는 동작을 못 만들 때만 검토한다.
- 학문 기반 선행과 물리 시설 기반 선행은 별개다. 예: **저수조·수문 → 수력발전소 → 발전량을 전력망에 투입 → 전동 공방에서 소비**. 발전 시설이나 입력이 없으면 생산 효과가 없다. 가뭄 배분은 나중에 국가 운영에 의미 있을 때만 확장한다.
**베네치아 도시 헌장:** ‘해상법전 해독’, ‘베네치아 원로원’, ‘학회 후원 증서’를 각각 법학·정치학·역사학 근거로 발견·보고하고 **백과 → 현지 문명 기술**에서 전달한다. 도시 3단계, 통치 1.20, 길드 장부, 운영 관청, 도시 국고 240과 현 베네치아 상인 공화정 관할을 심사한다. 주택이 부족하거나 창고가 이미 충분한 날 혹은 관할·관청 조건이 바뀐 경우 우선 공사는 없다. 같은 예산·공사량 한도·자재 차감·부족분 안에서만 기존 창고를 앞당긴다. 새 건물·관직·선거·세율·보상이나 고정 발명 연도는 없다.

- 정치학·법학은 독립된 분야다. **도시 헌장 → 실제 위임된 예산 권한**, **헌정·대표 구역 → 법적으로 시행된 선거권 → 유효한 투표**를 구분한다. 독립이나 공공 학당에서 자동 선거는 금지. 기존 법학 보고는 통치·상업 연구 기여일 뿐 자동 법 개정이 아니다.
- 역사 자료는 비교 근거이지 모든 발명을 한 나라가 최초로 했다는 단정이 아니다. 다섯 단계는 구현 우선순위·복합도다. 현재 도시 기술에 연도 제한을 되살리지 않고, 기존 인물·카드·사건의 시대 규칙은 유지한다. 현대 기술과 달 탐사는 래퍼 이름만으로 시작 게임에 나타나지 않는다.
- 연구·시설·생산 또는 시행된 법이 **실제 코드/권한/자원/게임 화면**에서 확인될 때 해당 소비 경로만 승격한다. 기존 13종의 열에는 연결할 학문 후보가 있어도 그 AND 조건을 강제하지 않는다. 새 자산이나 틀의 FAQ가 아니라 실제 기존 권한·모델·NPC·시설을 확인한다.

### 정치 설계: 이념·체제·조직·정책은 별개

- **이념**은 자유주의·보수주의·사회주의처럼 정책에 대한 지향이다. 연구·논쟁에 쓰되 그 자체로 법을 바꾸지 않는다.
- **정치 체제**는 군주정·의회민주정·일당제처럼 통치 기관이 어떻게 구성·교체되는지에 관한 제도다. 헌정·대표권·선거법이 실제 채택되지 않았으면 투표 기능이 없다.
- **정당**은 자유당·공산당 등 조직이다. 법적으로 결성할 수 있는가, 어느 정책을 지지하는가, 선거에 참여하거나 집권했는가를 분리한다. 조직이 등록됐다고 정권이 바뀌지 않는다.
- **경제 운영 정책**은 국영·민간·공동 소유, 세금, 국고, 복지 같은 실제 권한이다. 특정 이념이나 정당의 이름만으로 생산이나 주민 권리가 자동으로 달라지지 않고, 실제 채택된 법의 집행 결과만 표시한다.

## 외부 비교와 대표 소장 자료

- [2K/Firaxis Civilization VI 공식 매뉴얼](https://steamcdn-a.akamaihd.net/steam/apps/289070/manuals/CIV_VI_25TH_ONLINE_MANUAL_ENG.pdf): 기술과 사회 제도를 구분하고 선행을 연결하는 방식. 마레는 플레이어 현장 조사와 도시 실용화를 별도로 둔다.
- [Paradox Victoria 3 개발 일지 #70](https://www.paradoxinteractive.com/games/victoria-3/news/victoria-3-dev-diary-70-feature-game-jam-pt2): 기술이 박물관의 생산 방식·수장 슬롯으로 이어지는 실제 사례. 마레는 시설·예산·재고의 운영 결과를 중요하게 본다.
- [UNESCO 페르시아 카나트](https://whc.unesco.org/en/list/1506/), [FAO 밀파](https://www.fao.org/giahs/giahs-around-the-world/mexico-ich-kool-mayan-milpa-system/en), [FAO 중국 논·물고기 농업](https://www.fao.org/giahs/giahs-around-the-world/china-rice-fish-culture/en): 농업이 하나의 유럽 중심 도식이 아님을 보여준다.
- [BnF 직지](https://www.bnf.fr/en/jikji-treasure-world-printing), [Smithsonian 인쇄 소장본](https://pulverer.si.edu/node/1186), [미 의회도서관 전신 소장 자료](https://www.loc.gov/collections/samuel-morse-papers/articles-and-essays/invention-of-the-telegraph/): 기록과 통신의 시대별 실제 증거.
- [영국 기록원 적하·관세 장부](https://www.nationalarchives.gov.uk/help-with-your-research/research-guides/merchant-trade-records-port-books-1565-1799/), [영란은행 헌장·초기 장부](https://www.bankofengland.co.uk/museum/online-collections/archive-gallery/founding-documents): 장부와 뒷받침하는 기관을 분리하는 근거.
- [UNESCO 킨더르데이크 수리시설](https://whc.unesco.org/en/list/818/), [UNESCO 미디 운하](https://whc.unesco.org/en/list/770/), [국가유산청 대목장](https://www.heritage.go.kr/heri/html/HtmlPage.do?pg=%2Funesco%2FCulHeritage%2FCulHeritage_10.jsp): 건축 기술·실물·수로 운영을 나누는 근거.
- [WHO 공중보건 이정표](https://www.who.int/campaigns/75-years-of-improving-public-health/milestones), [UNESCO 동의보감](https://www.unesco.org/en/memory-world/donguibogam-principles-and-practice-eastern-medicine?hub=1081), [알람브라 공공 병원 자료](https://www.alhambra-patronato.es/en/disfrutar/the-maristan-building-and-use-as-a-hospital-in-the-nasrid-era): 공공 시설 및 기록 발전의 예. 의학 트리는 실제 병원체 취급·시술 지침을 포함하지 않는다.
- [Computer History Museum 네트워크 연대표](https://www.computerhistory.org/timeline/networking-the-web/), [NASA Apollo 비행 컴퓨터 기록](https://ntrs.nasa.gov/citations/19750004273): 계산·관측·협력 후반 프로젝트의 대표 근거.
- [노르웨이 의회 연합 협상 기록](https://www.stortinget.no/no/Stortinget-og-demokratiet/Historikk/stortinget-og-unionen-med-sverige/ut-av-unionen/forhandlinger-i-karlstad/), [바베이도스 독립 법령 원문](https://www.legislation.gov.uk/ukpga/1966/37/england/enacted/data.htm): 주권 조건과 법적 인계가 시설 생산과는 다른 제도라는 비교 사례. 마레의 국가 시작 시점을 이 문헌의 날짜로 고정하지 않는다.

## 11개 분야

아래 ‘기존’은 정확한 기존 도시 기술 ID가 있다는 뜻이다. 기존 효과가 새 자산 생산을 보장한다는 뜻이 아니다. ‘경제 연동’은 해당 기존 가공에 연결된 행이다. 나머지 후보의 자원·시설·제도는 실제 증빙과 소비 경로를 개별 확인한다. [기계 판독용 원장](technology_facility_ledger.json)에는 운영 범위와 확인 대상 대표 원료, 핵심 선행 기술도 기록했다.

### 농업·식품 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 계단식 논둑 (`terraced_rice`) | `agronomy` + `civil_engineering` | 논 계단 필지 | 경사면 호우 경작 손실 완화 |
| 1 밀파 혼작 (`milpa`) | `agronomy` + `ecology` | 혼작 밭 | 여러 작물로 흉작 위험 분산 |
| 1 지역 종자 보존 (`seed_conservation`) | `agronomy` + `botany` | 종자 보관함 | 파종용 재고 분리 |
| 1 고도별 작물 배치 (`altitude_crops`) | `agronomy` + `geography` | 고도대 밭 | 적합 품종 식재 |
| 2 차례제 수리권 (`rotating_water_rights`) | `law` + `civil_engineering` | 관개 장부 | 시간별 물 사용권 |
| 2 카나트 지하 수로 (`qanat`) · 반다르아바스 지역 시범, 별도 코드 ID | `geology` + `civil_engineering` | 지하 농업수로 | 건조 농지 관개 |
| 2 치남파 수로밭 (`chinampa`) | `agronomy` + `architecture` | 수로밭 | 조건을 갖춘 수변 경작 |
| 2 논 양어 겸작 (`rice_fish`) | `agronomy` + `ecology` | 논 양어 구획 | 농지와 물고기 출하 |
| 3 윤작 농법 (`crop_rotation`) · 기존 | `agronomy` + `ecology` | 농장 | 기존 도시 식량 계수 |
| 3 추뇨 저장품 (`chuno`) | `botany` + `agronomy` | 고지 건조시설 | 실제 감자 장기 저장품 |
| 3 어물 바람 건조 (`dried_fish`) · 베르겐 경제 연동 | `zoology` + `meteorology` | 기존 가공 공방 | 실제 생선을 기존 염장·건어물로 가공 |
| 3 크베브리 숙성 (`qvevri`) | `brewing` + `crafts` | 매립 항아리 저장고 | 숙성 지역 음료 |
| 4 올리브 압착 (`olive_press`) | `botany` + `mechanics` + `crafts` | 올리브 공방 | 올리브유 가공 |
| 4 개량 농업 (`scientific_farming`) · 기존 | `agronomy` + `botany` | 농장 | 기존 도시 식량 계수 |
| 4 차 배치 검수 (`tea_batch_review`) | `botany` + `crafts` + `trade_craft` | 차 검수대 | 선별 납품 가능 |
| 4 카카오 건조 선별 (`cocoa_drying`) · 포트오브스페인 가공 시범 | `botany` + `meteorology` + `trade_craft` | 기존 공방. 건조마당은 설계 | 기존 차·커피·초콜릿 공정에서 카카오 원료 처리 한도만 +8% |
| 5 흉년 마을곡간 (`public_grain_relief`) · 코친의 창고 운영 | `agronomy` + `economics` + `political_science` | 기존 곡물 창고 | 재해일 잉여 쌀을 주민에게 실제 배분 |
| 5 간격 파종기 (`precision_seeding`) | `agronomy` + `mechanics` + `mathematics` | 파종기 공방 | 종자 소모 감소 |
| 5 계절 목초 협약 (`transhumance`) | `zoology` + `geography` + `law` | 목초 인수대 | 실제 가축 사료비 절감 |
| 5 키함바 다층정원 (`kihamba`) | `forestry` + `agronomy` + `ecology` | 다층정원 | 건기 작물 위험 분산 |

**포트오브스페인 가공 시범:** 라과이라 카카오 꼬투리(`am_cacao_pod`), 리스본 무풍대 관측(`wx_doldrums`), 제노바 장부 기록(`lang_ledger`, 장사 기술 증빙)을 각각 발견·보고한 뒤 현지 학자에게 **백과 → 현지 문명 기술**에서 묶음 자료를 제출한다. 공용 도시 기록 접수 후 도시 3단계·공예 연구 1.12·운영 공방 1곳·카카오 비축분 초과 재고 1 이상·국고 210이 모이면 채택한다. 다음 생산부터 현재 공방의 잉여 카카오를 실제로 차감할 때만 기존 `r_tea_cure` 가공 한도 +8%. 같은 레시피의 차·커피, 장터 가격·품목 ID, 비축 설정은 그대로다. 이름과 조건은 게임용이며 연도 제한, 건조마당 모델, 별도 선별 품목이나 역사적 최초 발명 주장은 추가하지 않는다.

**코친 흉년 곡간:** 논벼(`bot_rice_paddy`, 마닐라나 오사카 현장; 농학 자료), 환어음(`finance_bill_exchange`, 베네치아; 경제학), 국가 제도 조사(`pol_institution_records`, 런던; 정치학)를 각각 발견·보고해 코친 학자에게 제출한다. 기존 윤작, 도시 3단계, 통치 연구 1.15, 가동 창고 1곳, 쌀 비축분을 넘는 재고 1, 국고 240으로 채택한다. 연도는 조건이 아니다. 기존 재해로 식량 계수가 떨어지고 그날 식량이 실제로 부족한 때에만 곡간 창고 1곳당 쌀 화물 8단위까지 주민에게 준다. 게임 단위 환산은 화물 1단위당 25인분이며, 그날 부족분까지만 배분하고 구호 자체는 쌀의 기존 20일치 비축을 쓰지 않는다. 판매할 곡물이 불어나거나 생산·GDP가 새로 잡히지 않고, 실제 배식분만 기존 기아·식량 균형 계산에 반영된다.

### 의학·공중보건 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 공공 식수 배분 수로 (`public_aqueduct`) | `public_health` + `civil_engineering` | 급수 배분점 | 연결된 구역 급수 |
| 1 공동 목욕탕 운영 (`public_baths`) | `public_health` + `architecture` | 공동 목욕탕 | 물·연료를 쓰는 이용 슬롯 |
| 1 골목 공공 배수 관리 (`street_health_drainage`) | `public_health` + `civil_engineering` | 시설관리소 | 취약 거리 폭우 복구 |
| 1 공중 변소 정비 (`public_latrine_maintenance`) | `public_health` + `architecture` | 시장 공중 변소 | 인력 청소를 갖춘 장터 위생 |
| 2 병동 침구 보급 (`hospital_textiles`) | `public_health` + `textiles` | 병동 보급소 | 직물 재고로 병상 정비 |
| 2 약초 표본 표찰 (`herbal_specimen_index`) | `medicinal_botany` + `botany` | 약초 표본장 | 산지 확인 조달 목록 |
| 2 약방 표준 저울 (`apothecary_balance`) | `pharmacology` + `mechanics` | 약방 계량대 | 단위 검수와 조달 대조 |
| 2 의서 판본 비교 (`medical_edition_review`) | `medicine` + `philology` | 서재 대출대 | 치료 지시 없이 출처 비교 |
| 3 공공 진료 예약 몫 (`civic_clinic_slots`) | `public_health` + `economics` + `political_science` | 공공 진료소 | 국고로 이용 슬롯 확보 |
| 3 도시 병원 (`civic_hospitals`) · 기존 | `medicine` + `public_health` + `architecture` | 도시 의료 시설 | 기존 도시 보건 계수 |
| 3 병동 인력 교대표 (`ward_staff_shifts`) | `medicine` + `public_health` + `ethics` | 당직실 | 근무 공백 보완 |
| 3 진료 물자 장부 (`clinic_supply_ledger`) | `medicine` + `trade_craft` + `historiography` | 진료 행정실 | 집계와 구매량 비교 |
| 4 장거리 신선 식량 보급 (`long_voyage_provisions`) | `medicine` + `navigation` + `agronomy` | 선박 보급창 | 실제 식량의 장거리 보급 |
| 4 항구 검역 (`quarantine`) · 기존 | `public_health` + `law` + `navigation` | 항구 검역 창구 | 기존 도시 보건 계수 |
| 4 민간 환자 이송 (`civil_patient_transport`) | `medicine` + `mechanics` + `crafts` | 이송 대기소 | 구호 뒤 진료 이동 연결 |
| 4 도시 건강 집계 공보 (`municipal_health_bulletin`) | `public_health` + `mathematics` + `historiography` | 시청 공보판 | 개인정보 없는 건강 추세 |
| 5 비감염 자료 확대 관찰 (`safe_magnification`) | `optics` + `biology` + `medicine` | 서재 관찰대 | 도판과 재료 표기 대조 |
| 5 인체도 도판 교정 (`medical_illustration_review`) | `biology` + `medicine` + `painting` | 교육 도판실 | 교재 오류 정정 |
| 5 의료인 자격 명부 (`medical_workforce_register`) | `medicine` + `law` + `ethics` | 인력 등록대 | 검증한 인력 기존 공공시설 배치 |
| 5 공중보건 관측 비교 기록 (`comparative_public_health_records`) | `medicine` + `mathematics` + `ethics` | 학술 보고실 | 관측 기록의 출처 대조 |

### 건축·재료 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 구조 목재 이음 (`timber_joinery`) | `architecture` + `forestry` | 건축 공방 | 문화권 구조 부재 |
| 1 석회 모르타르 줄눈 (`lime_masonry_bed`) | `chemistry` + `architecture` | 벽체 공방 | 석조 벽 수리 |
| 1 지붕 빗물 유도 (`gravity_roof_runoff`) | `architecture` + `geometry` | 작업장 지붕 | 출입구 빗물 배출 |
| 1 건조 목재 분급 (`seasoned_timber_grading`) | `forestry` + `crafts` | 목재 건조장 | 구조재 합격 등급 |
| 2 가새·대들보 공방 칸 (`braced_workshop_bay`) | `architecture` + `mechanics` | 공방 골조 | 넓은 작업 칸 |
| 2 겹기와 지붕 (`lapped_clay_roof`) | `architecture` + `crafts` | 지붕 공방 | 지역 기와 모듈 |
| 2 경사 돌 배수로 (`graded_street_drain`) | `civil_engineering` + `geometry` | 노면 배수로 | 우천 보행 접근 유지 |
| 2 가마 벽돌 분급 (`fired_brick_grading`) | `chemistry` + `crafts` | 벽돌 가마 | 건설용 합격 벽돌 |
| 3 높인 창고 저장면 (`raised_warehouse_floor`) · 암스테르담 저장 시범 | `architecture` + `agronomy` | 기존 창고 | 실제 비축 곡물과 쌀의 보관 손실 감소. 침수 피해 연결은 설계 단계. |
| 3 완만한 벽돌 아치 (`segmental_brick_arch`) | `architecture` + `geometry` | 창고 출입구 | 넓은 수레 출입 |
| 3 배수구 역류 수문 (`outfall_sluice`) | `civil_engineering` + `oceanography` | 배수 수문 | 물길 역류 제어 |
| 3 계단 하중검증 (`stairwell_load`) | `architecture` + `mechanics` | 다층 작업장 | 상층 짐 운반 가능 |
| 4 시장 대경간 트러스 (`clear_span_market_truss`) | `architecture` + `mechanics` | 시장 지붕 | 건식 판매 칸 |
| 4 수변 석회 재료 검사 (`hydraulic_lime_spec`) | `chemistry` + `civil_engineering` | 부두 보수 공방 | 습윤 수변 보수재 |
| 4 풍차 배수소 (`wind_drainage_mill`) | `mechanics` + `civil_engineering` | 배수 풍차 | 저지대 배수 |
| 4 조수 저수형 제분 (`tide_reservoir_grist`) | `mechanics` + `oceanography` | 조수 제분소 | 조수에 맞춘 제분 |
| 5 주철 기둥 공장 (`cast_iron_mill_frame`) | `metallurgy` + `architecture` | 철제 공방 | 제작 공장 공간 확장 |
| 5 조간대 안벽 보수 (`tidal_quay_masonry`) | `civil_engineering` + `oceanography` | 안벽 | 침수 부두 사용 복구 |
| 5 제방과 저수로 연동 (`ring_dike_water_cells`) | `civil_engineering` + `ecology` | 저지대 제방 구획 | 인접 침수 노출 관리 |
| 5 공용 동력축 (`shared_mill_drive`) | `mechanics` + `crafts` | 다중 맷돌 공방 | 제한된 동력 분배 |

**암스테르담 창고 시범:** 운하 주택(`arch_canal_house`, 암스테르담 건축 답사)과 호밀(`bot_rye`, 함부르크 엘베 강 하구; 농학 연결)의 발견·보고를 모아 **백과 → 현지 문명 기술**에서 제출한다. 공용 접수 후 도시 3단계·공예 연구 1.25·창고 1곳·비축을 넘는 목재 2·국고 240을 갖추면 도시가 한 번 비용과 목재를 쓴다. 창고 가동 중 비축 곡물의 일일 저장 손실은 0.2%→0.1%, 교역품 쌀은 0.05%→0.025%로 줄어든다. 새 창고 외관, 실제 침수 모형, 새 상품, 고정 연도는 추가하지 않는다.

### 동력·전력·공업 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 수차 동력 (`waterwheel`) | `mechanics` + `civil_engineering` | 수차 공방 | 유량에 따른 기계 동력 |
| 1 풍차 동력 (`windmill`) | `mechanics` + `meteorology` | 풍차 | 풍황에 따른 제분 |
| 1 송풍 가마 (`furnace_bellows`) | `metallurgy` + `mechanics` | 제련 공방 | 제련 처리량 |
| 1 수동 직조틀 (`hand_loom`) · 경제 연동 | `textiles` + `mechanics` | 기존 공방 | 양모의 모직 가공 처리량 |
| 2 개량 유리 공방 (`glassmaking`) · 기존 | `chemistry` + `optics` | 작업장 | 기존 공예 계수 |
| 2 금속선 가공 (`wire_drawing`) | `metallurgy` + `crafts` | 신선 공방 | 동·철 선재 |
| 2 정밀 시계 장치 (`precision_clockwork`) | `mechanics` + `mathematics` + `crafts` | 시계 공방 | 복수 시설용 정밀 시계 |
| 2 한계 게이지 (`interchangeable_gauges`) | `geometry` + `mechanics` + `crafts` | 계측실 | 부품 규격 검사 |
| 3 광산 배수 증기기관 (`steam_pumping`) · 기존 | `mechanics` + `mining` + `physics` | 광산 작업장 | 기존 공예 계수·후속 배수 후보 |
| 3 동력 직기 (`power_loom`) | `textiles` + `mechanics` + `commerce` | 섬유 공장 | 동력 투입 직물 생산 |
| 3 산업 야금 (`industrial_metallurgy`) · 기존 | `metallurgy` + `mineralogy` + `mechanics` | 금속 작업장 | 기존 공예 계수 |
| 3 공작기계 (`industrial_machining`) | `mechanics` + `geometry` + `metallurgy` | 기계 공장 | 표준 민간 부품 |
| 4 발전기 (`electric_generator`) | `physics` + `mechanics` + `metallurgy` | 발전소 | 동력을 전력 재고로 전환 |
| 4 산업 전동기 (`electric_motor`) | `physics` + `mechanics` | 전동 공방 | 전기 구동 생산 방식 |
| 4 전력망 (`power_grid`) | `physics` + `civil_engineering` + `economics` | 변전소·배전망 | 시설별 실제 전력 공급 |
| 4 수력발전 (`civil_hydropower`) | `physics` + `civil_engineering` + `meteorology` | 댐·수력발전소 | 유량에 따라 전력 생산 |
| 5 표준 조립라인 (`assembly_line`) | `mechanics` + `economics` + `crafts` | 조립 공장 | 부품 재고만큼 처리 |
| 5 산업 공정 제어 (`civil_process_control`) | `physics` + `mathematics` + `mechanics` | 공정 제어실 | 불량 감시·공정 기록 |
| 5 태양광 발전 (`solar_power`) | `physics` + `chemistry` + `meteorology` | 태양광 발전소 | 일조 기반 전력 공급 |
| 5 전력망 저장 (`grid_storage`) | `physics` + `chemistry` + `economics` | 전력 저장 시설 | 잉여 전력 보관 |

### 플레이어가 검증할 수 있는 경제 연동: 수동 직조틀

- 양모와 모직 가공식이 있는 항구(예: 런던)에서 기존 백과의 **현지 문명 기술**을 열면, `clothing_wool_cloak`(직물학)과 `phy_lever`(물리학·역학 원리)의 실제 보고를 확인하고 시청에 자료를 전달할 수 있다. 카드는 소비하지 않으며 기존 학자 보고 보상을 다시 주지 않는다. 지레의 역학 원리를 수동 작업에 응용하는 게임 연동이며 특정 도시를 직조틀 발명지로 표시하지 않는다.
- 공용 접수 뒤 도시 자체의 경제 일에만 채택한다. 도시 2단계, 공예 연구 1.25, 실제 공방 1곳, 통상 비축 20일치를 넘는 잉여 양모 1 이상, 도시 국고 220이 필요하다. 채택 때 국고만 한 번 차감하고 연도 제한은 없다.
- 도입 뒤 작업장이 운영 중이면 기존 가공식 `r_cloth_wool`의 처리량 상한만 12% 올라간다. 실제 양모에서 차감한 만큼 기존 제품 `p_cloth_wool`로 가공된다. 재고가 부족하면 추가 생산은 없고, 타 가공품·정가·개인 돈은 바뀌지 않는다. 별도 공방 모델, 새 품목/화폐/이전 저장 초기화는 없다.

### 플레이어가 검증할 수 있는 경제 연동: 베르겐 어물 바람 건조

- 베르겐 동물 관찰의 대서양 대구(`zoo_cod`, 동물학)와 마르세유 날씨 관측의 해륙풍(`wx_sea_breeze`, 기상학)을 실제 발견·보고한 뒤, 베르겐의 **백과 → 현지 문명 기술**에서 두 자료를 도시로 전달한다. 이 파일럿으로 다른 항구의 제조법이나 원래 보고 보상은 바뀌지 않는다.
- 공용 접수 후 도시 2단계, 공예 연구 1.20, 공방 1곳 이상, 통상 비축 20일치를 넘는 생선 1 이상, 국고 180을 모두 충족하면 베르겐이 한 번 도입한다. 고정 연도는 없다.
- 도입 후 기존 생선 가공 `r_fish_cure`의 한도가 10% 늘어난다. 실제 잉여 생선에서 차감한 양만 기존 교역품 `p_fish_cure`(염장·건어물)로 생산된다. 원료 어획, 직접 가격 보정, 별도 건조대 자산은 추가하지 않는다.

### 운송·물류 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 납추 수심 측량 (`lead_line_soundings`) | `navigation` + `oceanography` | 측심 지점 | 흘수 여유 표시 |
| 1 화물 밧줄 운반 (`cargo_sling_plan`) | `sailing_craft` + `mechanics` | 부두 하역점 | 포장별 단일 짐 취급 |
| 1 수레길 경사 측량 (`cart_road_survey`) | `geometry` + `cartography` | 검증 수레길 | 수레 통행 여부 |
| 1 화주 표식 (`merchant_cargo_marks`) | `trade_craft` + `commerce` | 창고 인수대 | 소유자 대조 |
| 2 항구 입구 표지 정렬 (`harbor_leading_marks`) | `cartography` + `navigation` | 항구 입구 | 방향 안내 |
| 2 인력 회전 권양기 (`treadwheel_cargo_crane`) | `mechanics` + `civil_engineering` | 항구 권양기 | 제한된 하역 작업 |
| 2 육로 역참 인계 (`road_post_relays`) | `geography` + `commerce` | 역참 | 운송 교대 |
| 2 적하 장부와 실물 대조 (`manifest_reconciliation`) | `commerce` + `trade_craft` | 부두 검사대 | 선적 불일치 확인 |
| 3 조석 출입 시각표 (`tidal_berth_windows`) | `oceanography` + `mathematics` | 부두 시각표 | 안전 입항 시간 |
| 3 얕은 부두 환적 (`lighter_transfer_berth`) | `shipbuilding` + `navigation` | 바지선 정박소 | 깊고 얕은 부두 연결 |
| 3 운하 예인로 (`horse_towpath`) | `civil_engineering` + `geography` | 운하 예인로 | 벌크 수로 운송 |
| 3 봉인 화물 인수 확인 (`sealed_cargo_handoffs`) | `law` + `trade_craft` | 화물 인계대 | 실물 대조 영수증 |
| 4 야간 입항 등화표 (`charted_lighthouse_approach`) | `optics` + `navigation` | 등대 | 해당 항구 야간 입항 |
| 4 목궤도 광산 운반 (`wooden_mine_waggonway`) | `mining` + `mechanics` | 광산 목궤도 | 지정 구간 광석 운송 |
| 4 수위차 갑문 통과 (`pound_lock_passage`) | `civil_engineering` + `mechanics` | 운하 갑문 | 실제 수량으로 갑문 통과 |
| 4 소량 화물 합적 (`consolidated_coastal_load`) | `commerce` + `economics` | 부두 집하장 | 선적 용량 공동사용 |
| 5 근대 건선거 (`dry_dock`) · 기존 | `shipbuilding` + `architecture` + `mechanics` | 건선거 | 기존 교역·공예 계수 |
| 5 광산과 나루 연속 환적 (`mine_wharf_throughtransfer`) | `civil_engineering` + `trade_craft` | 나루 환적대 | 실제 재고 단일 인계 |
| 5 수로교 연결 운하 (`aqueduct_linked_canal`) | `civil_engineering` + `geometry` | 운하 수로교 | 연결 수로 운송 |
| 5 회항 화물 약정 (`paired_return_cargo`) | `economics` + `trade_craft` | 운송 계약창구 | 왕복 주문 기반 매칭 |

### 측량·관측·우주 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 삼각측량 (`triangulation`) | `geometry` + `cartography` | 측량소 | 거리와 고도 기록 |
| 1 천문력 편찬 (`calendar_calculation`) | `astronomy` + `mathematics` | 관측소 | 표준 날짜표 |
| 1 항성목록 (`star_atlas`) | `astronomy` + `historiography` | 관측소 | 대조용 별 기록 |
| 1 아스트롤라베 (`astrolabe`) | `astronomy` + `mechanics` | 기구 공방 | 고도 관측기 |
| 2 정밀 해도 (`navigation_charts`) · 기존 | `cartography` + `navigation` + `astronomy` | 부두 | 기존 도시 교역 계수 |
| 2 렌즈 연마 (`lens_polishing`) | `optics` + `chemistry` + `crafts` | 유리 공방 | 관측용 렌즈 |
| 2 굴절 망원경 (`refractor`) | `optics` + `astronomy` + `crafts` | 천문대 | 먼 천체 관측 기록 |
| 2 항해 크로노미터 (`marine_chronometer`) | `mechanics` + `astronomy` + `trigonometry` | 시계 공방 | 공용 경도 비교 자료 |
| 3 반사 망원경 (`reflector`) | `optics` + `mechanics` + `astronomy` | 천문대 | 광학 관측 정밀도 |
| 3 분광 관측 (`spectroscopy`) | `optics` + `physics` + `chemistry` | 분광 관측실 | 빛을 이용한 물질 분류 기록 |
| 3 천체 사진술 (`astrophoto`) | `optics` + `chemistry` + `astronomy` | 관측 암실 | 장시간 관측 보존 |
| 3 측지 기준망 (`geodetic_network`) | `geometry` + `cartography` + `civil_engineering` | 측지망 | 도시 공통 좌표 |
| 4 전파천문 (`radio_astronomy`) | `physics` + `astronomy` + `mathematics` | 전파천문대 | 광학과 별개 천체 기록 |
| 4 기상 위성 (`weather_satellite`) | `meteorology` + `optics` + `physics` | 기상 관측센터 | 광역 예보 자료 |
| 4 지구 원격탐사 (`earth_observation`) | `geography` + `optics` + `ecology` | 원격탐사센터 | 산림과 연안 변화 기록 |
| 4 위성 항법 (`satellite_navigation`) | `navigation` + `physics` + `mathematics` | 민간 관제센터 | 운송 위치 정확도 |
| 5 궤도 관측소 (`orbital_observatory`) | `astronomy` + `mechanics` + `physics` | 궤도 관측소 | 장기 공동 관측 |
| 5 원거리 우주 관측망 (`space_tracking_grid`) | `astronomy` + `mathematics` + `optics` | 추적 관측국 | 다기관 위치 대조 |
| 5 달 표본 분석 (`lunar_sample_lab`) | `geology` + `mineralogy` + `historiography` | 표본 보존 연구소 | 달 표본 지식 |
| 5 달 탐사 계획 (`lunar_science`) | `astronomy` + `geology` + `mechanics` + `mathematics` | 국제 관측·연구시설 | 다국가 과학 탐사 |

### 계산·통신·정보 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 자리값 수 표기 (`place_value`) | `mathematics` + `linguistics` | 서재 | 서로 다른 거래량 계산 |
| 1 삼각표 (`trig_tables`) | `mathematics` + `trigonometry` | 학당 | 공유 측량 계산표 |
| 1 주판과 산판 (`abacus`) | `mathematics` + `trade_craft` | 상회 | 거래와 손익 집계 |
| 1 표준 단위 장부 (`standard_measures`) | `mathematics` + `law` + `trade_craft` | 도량형 검사소 | 교역 단위 호환 |
| 2 로그표 (`log_tables`) | `mathematics` + `astronomy` | 관측소 | 천문·측량 계산표 |
| 2 기계식 계산기 (`mechanical_calculator`) | `mechanics` + `mathematics` | 계산 기구 공방 | 세입·보험 계산 장치 |
| 2 광학 전신 (`optical_telegraph`) | `optics` + `geography` + `civil_engineering` | 민간 신호소 | 도시 간 시야 신호 |
| 2 공공 기록 분류 체계 (`coded_record`) | `mathematics` + `linguistics` + `law` | 기록실 | 정형 문서 교환 |
| 3 전기 전신 (`electric_telegraph`) | `physics` + `linguistics` + `metallurgy` | 전신국 | 시장 재고 원격 통보 |
| 3 전화 교환망 (`telephone_exchange`) | `physics` + `linguistics` + `civil_engineering` | 전화국 | 민간 시설 간 연락 |
| 3 민간 무선방송 (`radio_broadcast`) | `physics` + `linguistics` + `art` | 지역 방송국 | 공공 경보 전달 |
| 3 전기기계식 집계 (`electromechanical_tabulation`) | `mathematics` + `mechanics` + `law` | 통계 집계소 | 인구와 예산 대량 집계 |
| 4 범용 디지털 계산 (`digital_computing`) | `mathematics` + `physics` + `mechanics` | 전산실 | 재정과 배분 계산 |
| 4 반도체 소자 (`semiconductor_switches`) | `physics` + `chemistry` + `mathematics` | 전자 부품 공장 | 민간 전자 부품 |
| 4 집적회로 (`integrated_circuit`) | `physics` + `chemistry` + `mathematics` | 집적회로 공장 | 민간 관측 계산 장치 |
| 4 패킷 통신 (`packet_networking`) | `mathematics` + `physics` + `linguistics` | 통신망 | 연결된 도시 간 데이터 유통 |
| 5 광섬유 통신 (`fiber_communications`) | `optics` + `physics` + `chemistry` | 광통신 교환소 | 대용량 연구자료 전송 |
| 5 관계형 전산 기록 (`relational_archives`) | `mathematics` + `linguistics` + `historiography` | 전산 기록관 | 문서 교차 조회 |
| 5 공개 웹 문서 (`world_wide_web`) | `linguistics` + `mathematics` + `law` | 공공 데이터 게시소 | 타 도시 문헌 열람 |
| 5 공개 연구 자료 교환 (`open_science_exchange`) | `mathematics` + `ethics` + `historiography` | 공동 자료 보관소 | 출처 포함 지식 공유 |

### 환경·자원·재난 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 관리 산림과 벌채 구획 (`managed_woodlots`) | `forestry` + `ecology` | 산림 관리소 | 재생량에 따른 목재 공급 |
| 1 빗물 저수조 (`rain_cistern`) | `civil_engineering` + `meteorology` | 저수조 | 가뭄 완충 식수 재고 |
| 1 하천 제방 (`flood_levees`) | `civil_engineering` + `geology` | 제방 | 구획별 홍수 위험 감소 |
| 1 토양 조사도 (`soil_mapping`) | `agronomy` + `geology` + `cartography` | 농지 조사소 | 토질별 생산 후보 표시 |
| 2 유역 자원 장부 (`watershed_inventory`) | `geography` + `ecology` + `civil_engineering` | 유역 관리소 | 상·하류 물 배분 기록 |
| 2 묘목 양묘 (`tree_nursery`) | `forestry` + `botany` + `ecology` | 양묘장 | 재조림 묘목 공급 |
| 2 도시 폐기물 수거 (`urban_refuse`) | `public_health` + `civil_engineering` + `commerce` | 폐기물 집하장 | 수거 기반 위생 |
| 2 폭풍 조위 관측 (`tide_monitor`) | `oceanography` + `meteorology` + `mechanics` | 조위 관측소 | 해안 침수 경보 |
| 3 기상 관측망 (`weather_network`) | `meteorology` + `mathematics` + `geography` | 지역 기상국 | 복수 도시 폭풍 예보 |
| 3 공업 배출 측정 (`emissions_monitoring`) | `chemistry` + `ecology` + `physics` | 환경 측정소 | 공장 배출 기록 |
| 3 자연 보호구역 (`nature_reserves`) | `ecology` + `cartography` + `law` | 보호구역 관리소 | 이용 구획과 보존 구획 구분 |
| 3 수산 자원 조사 (`fish_stock_survey`) | `oceanography` + `zoology` + `ecology` | 수산 조사소 | 실제 개체군에 따른 어획 제한 |
| 4 재난 경보 체계 (`emergency_alerts`) | `meteorology` + `physics` + `public_health` | 재난상황실 | 시민 구역 경보 배정 |
| 4 재활용 선별 (`recycling_sort`) | `chemistry` + `ecology` + `commerce` | 재활용 선별소 | 회수된 재료의 재고 복귀 |
| 4 환경영향 평가 (`impact_assessment`) | `ecology` + `law` + `civil_engineering` | 도시 심의국 | 사업 부지·자원 영향 검토 |
| 4 연안 완충지 복원 (`coastal_restoration`) | `ecology` + `oceanography` + `civil_engineering` | 복원 관리구역 | 침수 대응과 서식지 회복 |
| 5 도시 용수 재이용 (`water_reuse`) | `chemistry` + `civil_engineering` + `ecology` | 재이용처리장 | 비식수용 공급 분리 |
| 5 지역 탄소 회계 (`carbon_accounting`) | `chemistry` + `economics` + `ecology` | 환경 회계국 | 생산과 수입 발자국 분리 |
| 5 도시 폭염 대응 (`heat_response`) | `public_health` + `meteorology` + `civil_engineering` | 냉방 쉼터 | 취약 지역 운영 시간 확대 |
| 5 기후 위험 지도 (`climate_risk_atlas`) | `meteorology` + `cartography` + `ecology` | 기후 분석소 | 시설 이전과 노선 재배치 검토 |

### 문화·교육 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 필사본 권차 대조 (`foliation_proof`) | `philology` + `history` | 필사실 | 본문 개정 이력 |
| 1 상인용 산술 교본 (`merchant_arithmetic_primer`) | `mathematics` + `trade_craft` | 상업 학당 | 거래 계산 교재 |
| 1 목판 선판 제작 (`woodblock_key_outline`) | `art` + `crafts` | 목판 공방 | 단색 배포판 |
| 1 구전 화자 표기 (`oral_source_notation`) | `anthropology` + `linguistics` | 구술 기록실 | 증언의 출처를 기록 |
| 2 활자 조판·교정쇄 (`movable_type_composition`) | `linguistics` + `crafts` + `philology` | 인쇄 공방 | 재사용 활자와 교정쇄 |
| 2 문답식 강독 교안 (`dialogue_teaching_outline`) | `philosophy` + `ethics` | 강독실 | 질문과 반례 교재 |
| 2 금속판 판각 교정 인출 (`engraved_plate_proofs`) | `art` + `metallurgy` | 판화 공방 | 금속판 인쇄 증쇄 |
| 2 대역 번역본 (`parallel_text_translation`) | `linguistics` + `philology` | 번역실 | 두 언어 대조 저널 |
| 3 다색 목판 맞춤 (`multicolor_register_print`) | `painting` + `crafts` + `chemistry` | 다색 인쇄 공방 | 채색 출판 |
| 3 공공 학당 (`public_schools`) · 기존 | `linguistics` + `political_science` + `mathematics` | 학당 | 기존 도시 연구 계수 |
| 3 극장 큐북 (`theater_cue_book`) · 베라크루스 문화 운영 | `art` + `linguistics` | 관청의 공연 기록 + 기존 야외 극장 | 종료된 기존 초청의 재상연을 한 번 허용 |
| 3 비평판 이문 표기 (`critical_edition_variants`) | `philology` + `historiography` + `ethics` | 편집실 | 상충 기록의 비교판 |
| 4 인쇄 공고 회람 (`printed_broadsheet_distribution`) | `linguistics` + `political_science` + `commerce` | 공공 인쇄소 | 공공 공고 발행 |
| 4 학회 비교 실험 시연 (`comparative_science_demonstration`) | `physics` + `optics` + `philosophy` | 시연실 | 공동발표에서 비교 증거 |
| 4 박물관 수장번호·출처표 (`museum_accession_labels`) | `archaeology` + `history` + `anthropology` | 박물관 수장고 | 유물 출처 확인 |
| 4 학자 서신 대조부 (`scholar_correspondence_register`) | `linguistics` + `history` + `philosophy` | 서신고 | 편지의 발수신 기록 |
| 5 용례 인용 사전 (`usage_citation_dictionary`) | `linguistics` + `philology` + `history` | 사전 편찬실 | 용례 비교 검색 |
| 5 학술 전시 출품 목록 (`academy_exhibition_program`) | `art` + `painting` + `commerce` | 개인 학술전시관 | 실제 전시품 배치 |
| 5 세계 박람회 다언어 목록 (`cross_cultural_catalog_translation`) | `anthropology` + `linguistics` + `art` | 세계 박람회 전시관 | 실제 도착품 다언어 열람 |
| 5 연속 간행 관찰 학술지 (`serialized_observation_journal`) | `physics` + `philosophy` + `philology` | 학회 인쇄관 | 관측의 시계열과 재현 비교 |

**베라크루스 공연 기록 시범:** 런던의 극장(`art_theater`, 예술)과 세비야의 번역서(`lang_translation`, 언어학)를 각각 발견·보고하고 베라크루스 학자에게 **백과 → 현지 문명 기술**로 제출한다. 공용 접수 후 도시 3단계, 통치 1.12, 기존 관청 1곳과 국고 240으로 채택한다. 별도의 채택 연도는 없다. 도시가 채택하고 관청이 운영 중이면, 승인된 기존 두 극장이 열려 있고 참가자에게 실제 런던 준비 기록이 있으면 기존 180일이 지난 초청도 베라크루스 학회에서 1회 상연할 수 있다. 기존 통상 허가·전투 중 제한·중복 차단은 유지된다. 새 공연 장면, 자산 등록, 외교 점수 또는 보상은 추가하지 않는다.

### 행정·교역·금융 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 시장 도량형 검사 (`market_weights_and_measures`) | `commerce` + `mathematics` | 장터 검사소 | 실물 단위 검증 |
| 1 상인 일기 장부 (`merchant_daybook`) | `trade_craft` + `mathematics` | 상인 길드 | 수입과 비용 비교 |
| 1 부두 적하 기록 (`quay_cargo_entry`) | `navigation` + `commerce` | 부두 기록소 | 입출항 품목과 수량 대조 |
| 1 공증 부본 대조 (`notarial_duplicate_contract`) | `law` + `philology` | 공증소 | 계약 무단 수정 확인 |
| 2 길드 장부 (`guild_accounting`) · 기존 | `mathematics` + `commerce` + `economics` | 시장 | 기존 도시 교역 계수 |
| 2 현지 관세표 공시 (`commodity_duty_schedule`) | `law` + `economics` + `political_science` | 세관 | 실제 관세 비교 |
| 2 직물 검사 봉인 (`sealed_textile_inspection`) | `textiles` + `trade_craft` + `crafts` | 직물 검사소 | 공인 직물 산지 표시 |
| 2 시정 의결록 (`municipal_deliberation_minutes`) | `political_science` + `law` + `historiography` | 시청 | 기존과 신규 의결 구별 |
| 3 환어음과 현금 상환 (`bill_of_exchange_comparison`) | `commerce` + `law` + `mathematics` | 상환소 | 환전·상환 조건의 비교 |
| 3 선박 면허 대장 (`numbered_port_license`) | `law` + `navigation` + `political_science` | 항만청 | 면허 적용 범위 확인 |
| 3 창고 인수증 관리 (`warehouse_receipt_stock`) | `commerce` + `trade_craft` + `civil_engineering` | 세관 창고 | 예약과 가용 재고 분리 |
| 3 상사 분쟁 장부 (`commercial_dispute_docket`) | `law` + `commerce` + `ethics` | 상사 법정 | 쌍방 자료 열람 |
| 4 해상 보험 증권 (`marine_indemnity_certificate`) | `navigation` + `law` + `economics` | 보험 길드 | 기존 보호 범위 비교 |
| 4 상호 통상 만료 증서 (`reciprocal_market_clause`) | `law` + `political_science` + `economics` | 통상국 | 조약·만료와 적용 항구 표시 |
| 4 지역 브랜드 원산지 추적 (`regional_brand_origin_chain`) | `commerce` + `geography` + `crafts` | 원산지 심사소 | 원료 및 승인 가공 경로 |
| 4 관비·후원 감사 (`treasury_and_grant_register`) | `political_science` + `economics` + `historiography` | 왕궁 회계실 | 실제 공공 지급 근거 |
| 5 상업 금융 (`merchant_banking`) · 기존 | `economics` + `law` + `commerce` | 창고·금융 창구 | 기존 도시 교역 계수 |
| 5 조약 통행증 만료대장 (`treaty_transit_register`) | `law` + `geography` + `political_science` | 통행국 | 기존 허가 범위 확인 |
| 5 국제 금융 (`international_banking`) · 기존 | `economics` + `law` + `political_science` | 국제 시장 | 기존 교역·연구 계수 |
| 5 도시 기술 예산 심사 (`civic_appropriation_audit`) · 런던 행정 시범 | `economics` + `political_science` + `mathematics` | 기존 관청 | 미배정 운영비 일부 국고 보전 |

런던 **백과 → 현지 문명 기술**에서 ‘국가 제도 조사’ 연구 결과(`pol_institution_records`)와 소금 무역(`good_salt_trade`), 모래시계(`relic_hourglass`) 보고를 전달한다. 행정 권한·시장의 물자 흐름·업무 시간 기록을 각각 대조한다. 기존 길드 장부, 도시 3단계, 통치 연구 1.30, 관청 1곳, 국고 320이 필요하다. 도입 이후 관청이 운영되면 일일 운영비의 5%를 비용으로 쓰지 않고 국고에 남긴다. 건설·시설 투자·곡물 비축 몫과 세율은 유지한다. 다른 항구는 차감 규칙이 그대로다.

### 정치·제도 · 20종

| 기술 | 필수 학문 보고 설계 | 건물·시설 | 생산 또는 운영 변화 |
|---|---|---|---|
| 1 관습법 성문화 (`codified_local_custom`) | `law` + `history` + `anthropology` | 지방 문서청 | 기존 관습과 성문 규칙의 충돌 표시 |
| 1 관할권 등록 (`jurisdiction_roll`) | `law` + `geography` + `political_science` | 지방 행정청 | 권한을 행사하는 기관과 지역 표시 |
| 1 공식 청원 제도 (`petition_channels`) | `law` + `political_science` + `linguistics` | 청원 창구 | 누구나 현지 문제를 접수할 경로 |
| 1 공직 권한 규정 (`office_duties`) | `ethics` + `law` + `political_science` | 시청 | 공직자 명령 범위 제한 |
| 2 도시 헌장 (`urban_charter`) · 베네치아 기존 창고 시범 | `law` + `political_science` + `historiography` | 기존 관청·창고 | 베네치아 시정의 기존 공사비 내 창고 우선 집행 |
| 2 입법 평의회 (`legislative_council`) | `political_science` + `law` + `ethics` | 평의회당 | 법을 채택하는 별도 기관 |
| 2 문관 선발 시험 (`civil_service_exams`) | `political_science` + `linguistics` + `ethics` | 문관 선발소 | 정해진 자격으로 행정 인력 선발 |
| 2 상급 심사와 항고 (`appeals_jurisdiction`) | `law` + `political_science` + `philosophy` | 상급 심사청 | 기존 결정을 별도 기관이 다시 심사 |
| 3 지방 의결 권한 (`municipal_decision_rights`) | `political_science` + `law` + `economics` | 지방 평의회 | 지역 지출 항목의 독립 결재 |
| 3 성문 헌정 규칙 (`constitutional_rules`) | `law` + `political_science` + `history` | 헌정 기록관 | 서로 다른 권한의 범위와 한계 |
| 3 예산 의결 제도 (`budget_consent`) | `economics` + `law` + `political_science` | 예산위원회 | 집행과 예산 승인 분리 |
| 3 내각 책임 규정 (`cabinet_accountability`) | `political_science` + `ethics` + `law` | 내각 회의실 | 정책 실패의 책임과 교체 절차 |
| 4 대표 구역제 (`representation_districts`) | `political_science` + `geography` + `law` | 대표 구획청 | 대표권 구역과 의석 배분 |
| 4 선거권과 등록법 (`voter_eligibility_law`) | `law` + `political_science` + `ethics` | 선거 등록소 | 누가 투표할 수 있는지 확정 |
| 4 비밀투표 절차 (`secret_ballot`) | `law` + `political_science` + `ethics` | 투표소 | 실제 유효 선거의 독립 투표 |
| 4 정권 인계 규칙 (`peaceful_transfer`) | `law` + `political_science` + `historiography` | 정부 기록관 | 유효 선거 후 권한 인수인계 |
| 5 합헌 심사 (`judicial_review`) | `law` + `philosophy` + `political_science` | 헌법 심사기관 | 헌정에 어긋난 명령의 효력 판단 |
| 5 시민권 보장 규정 (`civil_rights_standard`) | `law` + `ethics` + `political_science` | 권리 심사실 | 집행 가능한 기본 권리 기준 |
| 5 권한의 연방 배분 (`federal_distribution`) | `law` + `political_science` + `geography` | 연방 조정기관 | 지역·중앙의 정책과 지출 분리 |
| 5 독립 감사 제도 (`independent_audit`) | `ethics` + `economics` + `law` | 독립 감사원 | 운영자의 지출·계약 기록을 외부 검증 |
