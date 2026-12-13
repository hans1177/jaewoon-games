# 학문 → 기술 → 교역품·항구 발전 교차표

> **[마레 중요 기술·국가 운영 220종](TECHNOLOGY_FACILITY_LEDGER.md)**: 기존 13개 도시 기술과 신규 후보 207개를 학문 보고 → 시설 → 생산·운영 결과로 대조하는 내부 장부. 시작 15개국 링크는 아래에서 유지한다.

개발용 내부 원장이다. 플레이어에게 전체 트리를 노출하지 않는다. 카드, 상점, 학자 화면은 원래 동작 그대로이며 이 원장은 게임 빌드에 포함하지 않는다. 현재 구현된 조건을 읽고, 연결이 없는 학문이나 효과를 없는 그대로 표시한다.

## 전체 원장 생성

`roblox-games/mare-essentia`에서 Node와 [Luau CLI](https://github.com/luau-lang/luau)를 사용한다. CLI가 PATH에 없다면 기존 테스트처럼 `LUAU_DIR`에 Luau 실행 파일 폴더를 지정한다.

```sh
node tools/knowledge-tech-trade-crosswalk.mjs --summary
node tools/knowledge-tech-trade-crosswalk.mjs > knowledge-tech-trade-crosswalk.json
```

JSON은 사람이 정리한 이름만 추출하지 않고, 실제 Luau 데이터와 연구 판정을 실행해 만든다. `sourceSha256`은 어떤 소스에서 나온 결과인지 비교하기 위한 것이다. `unverifiedReferences`가 비어 있지 않으면 검증 성공으로 처리하지 않는다. 새 약초·기술·교역품을 받을 때 기존 엔드포인트에 연결하고 이 명령으로 갱신한다. 중복 상품을 새로 만들거나 가산율을 정하지 않는다.

| 구분 | 소스 확인 수 |
|---|---:|
| 대분류 / 활성 학문 / 예정 분류 | 7 / 57 / 36 |
| 지식카드 / 실제 보고 노드 / 보고 노드 없는 백과 카드 | 943 / 893 / 50 |
| 직접 효과 노드 / 그중 매도 가산 노드 / 연결 교역품 | 80 / 45 / 39 |
| 개인 증기 연구 / 세계도시 기술 / 세계 연구 분야 | 6 / 13 / 6 |
| 실제 교역품 ID / 가공식 / 지역 브랜드 / 항구 | 117 / 33 / 15 / 181 |
| 항구 투자 단계 / 세계 도시 단계 / 공동발표 달성 단계 | 5 / 6 / 4 |

카드 893개 중 813개의 보고는 **카드별 직접 가격·항해·포격 보너스가 없다.** 보고 자체는 여전히 실제 보고이며, 주학문의 세계 경제 연구점수에는 기여할 수 있다. 따로 보고 노드가 없는 50개는 현행 `Military` 카드다. 백과 또는 다른 소비 경로까지 없다는 뜻은 아니다. 교차 학문에 함께 나오는 카드는 별도 보고나 중복 보상을 뜻하지 않는다.

## 관계가 작동하는 순서

| 연결 | 게임의 판정 |
|---|---|
| 대분류 → 학문 → 전문 학문 | 부모는 분류상 연결이다. 부모의 이해 수가 필요한 실제 시작 조건은 `openAt`이 설정된 활성 학문에만 적용된다. `computer_science`·`thermodynamics` 등 예정 학문에는 연구점수, 가격효과, 가공품을 붙이지 않는다. |
| 카드 발견 → 보고 | 발견 상태와 실제 선행 보고 `KnowledgeTree.needs`를 판정한다. 카드의 `research.found/reported`는 문헌 조사·발견의 조건이다. 보고와 다음 카드 획득은 별 단계다. |
| 보고 → 세계 경제 연구점 | 해당 카드의 실제 보고 학문이 농업·공예·상업·항해·의료·통치 6개 점수 중 지정 분야에 가산한다. 보고 항구 기본 반영, 같은 국가 25%, 다른 국가의 같은 해역 10%. 희귀도와 학문별 가중치는 게임 소스에서 읽는다. |
| 세계 경제 점수 → 도시 기술 채택 | 도시 발전 단계, 선행 기술, 분야 점수, 일부는 관련 물품 생산 또는 재고 1개, 국고가 실제 조건이다. [경쟁 방식 변경](https://github.com/hans1177/jaewoon-games/pull/19038) 적용 소스에서는 역사 연도를 기다리지 않는다. 예전 체크아웃을 분석하면 실제 연도 차단 여부를 따로 내보낸다. 카드 하나가 세계 기술을 바로 내주지 않는다. |
| 보고 → 개인 교역품 판매 | 카드의 `fx.goods`에 있는 기존 상품만 `Trade.Sell/Smuggle`의 매도 가산을 받는다. 가산율 합은 지식만 최대 +40%이며 인물 인연·시장·재고·지역은 별 계산이다. |
| 항구 공동발표 → 현지 공급/매입 | 기존 학자가 맡는 학문, 보고 1건 이상, 공동발표 재사용 조건과 기여점수를 확인한다. 점수 6/16/32/60에서 기술 1/2/3/4. 매입 효과는 기존 `DisciplineGoods`의 해당 품목만 적용하고 연구 공급 할인 함수 상한은 30%. 이 경로는 기존 품목을 일찍 보일 수 있으나 등록·원산지·재고·구매 권한을 만들지 않는다. |
| 항구 투자 → 거래 조건 | 누적 투자 0/500/2,000/6,000/15,000코인의 5단계. 목록의 1·2번째 물품은 1단계, 3번째 2단계, 4번째 3단계, 이후 4단계. 실제 노출은 현지 원산·도입 연도 및 기타 장터 규칙을 적용한다. 허가증·우호도·실제 재고는 별 조건이다. |
| 세계 도시 인구·번영 → 개발 | 단계 인구 기준 0/1,500/5,000/15,000/40,000/250,000명. 세계 시뮬의 실제 상승은 인구 문턱과 번영을 함께 본다. 이 6단계는 개인 투자와 다르고 각 기술·가공식에서 도시 단계로 사용된다. 시설 방문 발전도와 학자 신고 서비스도 서로 구분한다. |
| 가공식 → 상품 → 브랜드 | 가공식이 요구하는 세계 도시 단계와 공예 점수, 작업장 처리량, 원재료 잉여를 판정하고 재고를 소비한다. 레시피 학문/건물 이름은 설명이므로 특정 보고나 그 이름의 시설 건립을 필수처럼 안내하지 않는다. 브랜드는 기존 가공품을 다시 소비한다. 단계 4라도 다른 해역의 수요처·운송비·실제 재고·가격차를 충족할 때에만 국제 수출된다. |

## 플레이 동선으로 확인할 수 있는 예시

| 사례 | 직접 연결 | 별도 조건 또는 연결이 없는 부분 |
|---|---|---|
| 식물학 → 차 | `bot_new_seeds` 보고 뒤 `bot_tea_plant`를 보고하면 `tea` 매도 가산 +6%. 식물학 보고는 세계 농업 점수에도 기여한다. | 세계 `scientific_farming`은 역사 참고 1720년, 경쟁 조건은 도시 3+, 농업 1.50+, `crop_rotation`, 국고 430. 식량 계열 +4.5%이지 `tea` 고정 가격효과가 아니다. |
| 조선학 → 구리·건선거 | `ship_dry_dock` 보고 뒤 `ship_copper_sheathing` 보고: `copper` 매도 가산 +4%, 지식 항해 속도 +2%. | 세계 `dry_dock`은 역사 참고 1660년, 경쟁 조건은 도시 3+, 항해 1.35+, `navigation_charts`, `timber` 현지 생산 또는 재고, 국고 450. 실제 조선학 보고값과 도시 채택 플래그는 다르다. |
| 약학 → 부산 인삼 | `ginseng` → `p_ginseng_medicine` → `b_busan_ginseng_medicine`. 지정 수요처 `osaka`, `nagasaki`, `batavia`, `lisbon`은 실제 항구 ID다. | 약학은 가공품의 실제 분류이며 인삼 카드를 가공식의 구매 잠금처럼 읽으면 안 된다. 지정 수요는 국제 수출 완료나 특정 시세가 아니다. |
| 물리학 → 증기 연구 | `phy_papin_digester` 발견, 선행 `steam_pump`, 2,500코인 → 개인 연구 `steam_paddle` → `paddle_steamer` 조선소 구매 자격의 기술 항목. 배의 항해 연료는 기존 `coal`. | 항구·면허·가격·화물 제약은 남는다. 개인 연구는 카드 **보고**나 세계 도시 단계를 요구하지 않고, 석탄 가격효과를 만들지 않는다. |
| 문헌학·정치학 → 관청 연구 | `philology` / `political_science`의 실제 보고는 기존 상업/통치 점수에 분류되어 도시 전반에 기여한다. | 분류가 곧 정치 체제 변경, 문화 콘텐츠 생성 또는 신규 교역품 출시는 아니다. 관련 제도/문화는 별도 기존 소비 경로로 검증한다. |

## 데이터 사용 시 약속

- `encyclopediaDiscipline`과 `reportDiscipline`을 분리한다. `relatedDisciplines`는 탐색·연관 분야이고, `recognizedCrossDisciplineReports`가 실제로 겸인정되는 보고 목록이다.
- `historicalReferenceYear`는 참고 날짜다. `calendarBlocksWorldTechnology`는 산출한 소스의 실제 판정이며 `minWorldYear`는 이전 소스가 정말 연도를 강제할 때만 나온다. 이 정책은 도시 기술용이다. 카드·학자·사건의 역사 제한은 별도다.
- `worldTechnologyLabeledForDiscipline`은 세계 기술 행의 표시 학문이고, `contributesToFieldUsedByWorldTech`는 실제 공유 경제 점수로 간접 기여하는 관계다. 둘 중 어느 쪽도 카드 강제 전제라는 뜻이 아니다.
- `sale`만 카드별 숫자형 매도에 사용한다. `documentaryGoodsLinks`, `productionRecipeGoodsTopic`, 기술의 자원 조건이나 항해 연료는 별 관계이며 거래 가격 보너스로 변환하지 않는다.
- `staticProduce/staticDemand`는 181개 항구의 데이터 표에 있는 후보 목록일 뿐, 해당 날짜의 장터에서 열렸거나 재고가 있다는 뜻이 아니다. 출품은 시장·연도·발전·거래 조건을 그대로 적용한다.
- 현재 수치 검증은 Luau 실제 정의와 메모리상의 서버 핸들러를 사용한 프로젝트 검사다. 원본 Roblox 유저 세이브, 실제 현재 항구의 채택·입출고, 라이브 가격을 조회하지 않는다.

## 시작 선택 15개국: 지식 → 기술 → 경제 → 다음 조사

기준: 게임의 [시작 국가·도시·상품 정의](../src/ReplicatedStorage/Shared/Ports.luau), [첫날 시설](../src/ReplicatedStorage/Shared/StartingInfrastructure.luau), [학문 분류](../src/ReplicatedStorage/Shared/KnowledgeTree.luau), [도시 기술·가공·재고](../src/ReplicatedStorage/Shared/Economy.luau), [국가 정책·외교](../src/ReplicatedStorage/Shared/Nations.luau). 이 표는 내부 작업용이며 플레이어에게 전체 연결망을 노출하지 않는다.

**기존**: 선택 국가와 시작도시, 시설 프로필, 정적 생산·수요, 정확한 기술 ID. 생산·수요 목록은 대표 3개로, 기술 채택·첫날 거래 가능·실제 재고를 뜻하지 않는다. 칸의 표기는 15개 세력의 게임 명칭이며 역사상 어떤 시대에 모두 동시에 존재하거나 도시가 열려 있었다는 주장이 아니다.  
**설계**: 아래 지식 묶음과 현장 증빙은 특화 연구를 만들 때의 조건이다. 활성 학문 ID 사용이 해당 도시의 모든 보고 동선·카드 존재를 보증하지 않는다. 실제 카드 ID와 보고 동선이 확인되지 않은 것은 신규 연구에 연결하지 않으며, 제작 증거가 있어도 직접 도시 기술의 전제나 보상을 소급 변경하지 않는다. 기존 채택은 아래의 기술 조건을 그대로 쓴다.

| 시작 국가 / 도시 | 기존 시설·교역 후보 | 설계: 모두 필요한 학문과 증빙 | 연결할 기존 도시 기술 | 설계: 공급·교역 효과와 다음 확인 |
|---|---|---|---|---|
| 영국(`england`) / 런던(`london`) | 조선·부두형; 생산 후보 양모(`wool`)·석탄(`coal`)·주석(`tin`) / 수요 후보 향신료(`spice`)·와인(`wine`)·호박(`amber`) | 역학(`mechanics`) + 광물학(`mineralogy`) + 건축학(`architecture`)<br>갱도 수위 기록 + 석탄·광석 표본 + 배수 구조 도면 | 광산 배수 증기기관(`steam_pumping`) / 산업 야금(`industrial_metallurgy`) | 런던 석탄을 배수 설비에 쓰고 예테보리 철을 들여온다. 침수 뒤 채굴 재개까지가 검증 목표. 배수기 수출품은 아직 없음. |
| 네덜란드(`netherlands`) / 암스테르담(`amsterdam`) | 조선·부두형; 생산 후보 향신료(`spice`)·치즈(`cheese`)·차(`tea`) / 수요 후보 양모(`wool`)·목재(`timber`)·철(`iron`) | 수학(`mathematics`) + 경제학(`economics`) + 법학(`law`)<br>복식 장부 + 거래 손익 비교 + 계약 조항 읽기 | 길드 장부(`guild_accounting`) / 상업 금융(`merchant_banking`) / 국제 금융(`international_banking`) | 암스테르담의 차·향신료 장부를 대조. 다른 도시 공방에 공동 투자하는 계약은 신규 설계로 분리. |
| 프랑스(`france`) / 루앙(`rouen`) | 조선·부두형; 생산 후보 와인(`wine`)·직물(`cloth`)·소금(`salt`) / 수요 후보 석탄(`coal`)·생선(`fish`)·철(`iron`) | 직물·복식(`textiles`) + 화학(`chemistry`) + 장사 기술(`trade_craft`)<br>직물 견본 + 변색 실험 + 길드 장부 | 길드 장부(`guild_accounting`) | 루앙 직물과 베라크루스 코치닐을 연결. 색상 규격을 통과한 로트만 추가 주문 대상으로 삼는 후속 계약은 신규 설계. |
| 덴마크(`denmark`) / 코펜하겐(`copenhagen`) | 학술형; 생산 후보 호박(`amber`)·생선(`fish`)·맥주(`beer`) / 수요 후보 와인(`wine`)·직물(`cloth`)·향신료(`spice`) | 천문학(`astronomy`) + 수학(`mathematics`) + 언어학(`linguistics`)<br>두 관측 기록 + 관측 시각 대조표 + 공동 교재 | 공공 학당(`public_schools`) | 코펜하겐 학당에 관측 기록을 쌓는다. 동일 자료를 다른 도시도 읽게 해 공동 관측을 여는 것이 목표. 천문표를 기존 상품으로 세지 않음. |
| 스웨덴(`sweden`) / 예테보리(`gothenburg`) | 조선·부두형; 생산 후보 철(`iron`)·목재(`timber`)·생선(`fish`) / 수요 후보 치즈(`cheese`)·와인(`wine`)·직물(`cloth`) | 임학(`forestry`) + 야금학(`metallurgy`) + 역학(`mechanics`)<br>목재 건조 기록 + 철 표본 + 공방 생산 기록 | 산업 야금(`industrial_metallurgy`) | 예테보리 철·목재 공급과 상대 도시 석탄을 연결. 기술은 기존 공예 효과만 적용하고, 규격 철재 계약은 후속 설계. |
| 베네치아 공화국(`venice`) / 베네치아(`venice`) | 조선·부두형; 생산 후보 유리(`glass`)·비단(`silk`)·커피(`coffee`) / 수요 후보 양모(`wool`)·모피(`fur`)·철(`iron`) | 광학(`optics`) + 화학(`chemistry`) + 천문학(`astronomy`)<br>렌즈 비교 + 유리 표본 + 관측 기록 | 개량 유리 공방(`glassmaking`) | 개량 유리 공방과 기존 유리를 연결. 공방 유리로 다음 관측 연구를 여는 설계. 새 렌즈·망원경 상품은 아직 없음. |
| 오스만 제국(`ottoman`) / 이스탄불(`istanbul`) | 조선·부두형; 생산 후보 비단(`silk`)·향신료(`spice`)·커피(`coffee`) / 수요 후보 양모(`wool`)·모피(`fur`)·철(`iron`) | 보건학(`public_health`) + 의학(`medicine`) + 정치학(`political_science`)<br>검역 기록 + 환자 기록 대조 + 시의회 지침 | 항구 검역(`quarantine`) / 도시 병원(`civic_hospitals`) | 이스탄불에서 기존 위생·의료 효과를 연결. 병목 중 비단 선적 규칙·면제 변경은 신규로만 검토, 현행 통상 제한은 유지. |
| 스와힐리 해안(`swahili`) / 잔지바르(`zanzibar`) | 시장형; 생산 후보 정향(`cloves`)·상아(`ivory`)·용연향(`ambergris`) / 수요 후보 직물(`cloth`)·철(`iron`)·쌀(`rice`) | 식물학(`botany`) + 장사 기술(`trade_craft`) + 언어학(`linguistics`)<br>정향 견본 + 상점 구입 원장 + 두 언어 인수증 | 길드 장부(`guild_accounting`) | 잔지바르 정향과 수입 쌀의 현지 재고를 별개로 추적. 흉작 때 공급처를 바꾸는 상인 계약은 설계만. |
| 말라바르 해안(`malabar`) / 캘리컷(`calicut`) | 시장형; 생산 후보 후추(`pepper`)·계피(`cinnamon`)·상아(`ivory`) / 수요 후보 와인(`wine`)·철(`iron`)·직물(`cloth`) | 식물학(`botany`) + 농학(`agronomy`) + 상업·경제학(`commerce`)<br>후추 표본 + 경작 비교 기록 + 시장 가격표 | 윤작 농법(`crop_rotation`) / 개량 농업(`scientific_farming`) | 캘리컷의 후추·계피와 별개로 코친 쌀 공급을 검증. 농업 기술은 식량 계열에만 적용되고 후추 가산은 별도. |
| 일본(`japan`) / 나가사키(`nagasaki`) | 조선·부두형; 생산 후보 구리(`copper`)·은(`silver`)·칠기(`lacquer`) / 수요 후보 비단(`silk`)·설탕(`sugar`)·인삼(`ginseng`) | 광물학(`mineralogy`) + 야금학(`metallurgy`) + 화학(`chemistry`)<br>구리 광석 감별 + 제련 비교 + 표면처리 견본 | 개량 유리 공방(`glassmaking`) / 산업 야금(`industrial_metallurgy`) | 나가사키 구리와 옻칠·도자기 공급을 구분. 금속 기술이 도자기 값을 올리는 것으로 처리하지 않고 별도 공방 경로로 둔다. |
| 누에바 에스파냐(`new_spain`) / 베라크루스(`veracruz`) | 조선·부두형; 생산 후보 은(`silver`)·코치닐(`cochineal`)·바닐라(`vanilla`) / 수요 후보 직물(`cloth`)·철(`iron`)·와인(`wine`) | 광물학(`mineralogy`) + 경제학(`economics`) + 법학(`law`)<br>은 순도 증빙 + 환산 장부 + 거래 분쟁 기록 | 상업 금융(`merchant_banking`) | 베라크루스 은과 광저우 은 수요를 연결하되 운송·재고·시장 허용이 성립해야 함. 코치닐은 루앙 직물 협력 경로로 분리. |
| 중국(`china`) / 광저우(`canton`) | 조선·부두형; 생산 후보 차(`tea`)·도자기(`porcelain`)·비단(`silk`) / 수요 후보 은(`silver`)·양모(`wool`)·면화(`cotton`) | 화학(`chemistry`) + 식물학(`botany`) + 상업·경제학(`commerce`)<br>소성 견본 + 차나무 식별 + 실거래 영수증 | 개량 유리 공방(`glassmaking`) / 상업 금융(`merchant_banking`) | 광저우의 차·도자기와 은 수입 수요를 연결. 개량 유리 공방은 공예 기여일 뿐 도자기 생산량 직접 가산으로 간주하지 않음. |
| 에스파냐(`spain`) / 세비야(`seville`) | 시장형; 생산 후보 와인(`wine`)·설탕(`sugar`)·가죽(`leather`) / 수요 후보 양모(`wool`)·모피(`fur`)·철(`iron`) | 장사 기술(`trade_craft`) + 농학(`agronomy`) + 인류학(`anthropology`)<br>세비야 시장 장부 + 경작 비교 기록 + 작업장 구술 | 윤작 농법(`crop_rotation`) / 길드 장부(`guild_accounting`) | 기존 설탕·가죽 출하와 카디스 공방을 별도 비교. 공방을 방문해 생산 기록을 모으되 두 도시의 재고를 합산하지 않음. |
| 조선(`korea`) / 부산(`busan`) | 주곡·창고형; 생산 후보 인삼(`ginseng`)·쌀(`rice`)·생선(`fish`) / 수요 후보 구리(`copper`)·비단(`silk`)·설탕(`sugar`) | 식물학(`botany`) + 화학(`chemistry`) + 의학(`medicine`)<br>인삼 표본 + 가공 기록 + 의학 문헌 | 공공 학당(`public_schools`) | 부산 인삼→기존 가공품·지방 브랜드 경로를 확인하고 나가사키를 수요 후보로 둔다. 공공 학당은 독립 문헌 축이며 약품 가공의 전제가 아님. |
| 포르투갈(`portugal`) / 리스본(`lisbon`) | 조선·부두형; 생산 후보 소금(`salt`)·설탕(`sugar`)·향신료(`spice`) / 수요 후보 모피(`fur`)·목재(`timber`)·철(`iron`) | 천문학(`astronomy`) + 지도학(`cartography`) + 조선학(`shipbuilding`)<br>별 관측 + 실제 해도 비교 + 목재·도크 증빙 | 정밀 해도(`navigation_charts`) / 근대 건선거(`dry_dock`) | 리스본은 기존 목재 수요를 실제 재고로 채워 건선거 채택을 시험. 자체 소금 출하와 목재 조달을 분리. |

### 특정 도시 기술의 실제 채택 조건 (전체 13종)

아래 퍼센트는 기술에 기록된 경제 효과 계수, 해당 물품의 확정 가격 가산이나 국가 전체 동일 보너스가 아니다. 시설 수요와 건설 예산은 경제 코드에서 판정한다. 기술의 시대는 참고이며 채택을 연도로 막지 않는다. 기존 개인 연구, 지식카드, 역사 사건의 등장 조건은 따로 유지한다.

| 기술 | 도시 단계 / 실제 분야 점수 (기술의 표시 학문) | 국고 비용 / 시설 / 명시 자원 | 선행 도시 기술 | 효과 계수 |
|---|---|---|---|---|
| `crop_rotation` 윤작 농법 | 2+ / `agri` 1.12+ (`agronomy`) | 120 / `farm` | 없음 | 식량 +2% |
| `guild_accounting` 길드 장부 | 2+ / `commerce` 1.12+ (`commerce`) | 150 / `market` | 없음 | 교역 +2% |
| `navigation_charts` 정밀 해도 | 2+ / `sea` 1.2+ (`cartography`) | 180 / `dock` | 없음 | 교역 +2% |
| `public_schools` 공공 학당 | 3+ / `gov` 1.25+ (`linguistics`) | 260 / `school` | 없음 | 연구 +2.5% |
| `glassmaking` 개량 유리 공방 | 2+ / `craft` 1.3+ (`chemistry`) | 260 / `workshop` | 없음 | 공예 +2% |
| `dry_dock` 근대 건선거 | 3+ / `sea` 1.35+ (`shipbuilding`) | 450 / `dock` / `timber` | `navigation_charts` | 교역 +2.5%·공예 +1% |
| `quarantine` 항구 검역 | 3+ / `medicine` 1.3+ (`public_health`) | 280 / `hall` | 없음 | 보건 +4% |
| `merchant_banking` 상업 금융 | 3+ / `commerce` 1.43+ (`economics`) | 350 / `warehouse` | `guild_accounting` | 교역 +3% |
| `steam_pumping` 광산 배수 증기기관 | 3+ / `craft` 1.5+ (`mechanics`) | 700 / `workshop` / `coal` | `glassmaking` | 공예 +4% |
| `scientific_farming` 개량 농업 | 3+ / `agri` 1.5+ (`botany`) | 430 / `farm` | `crop_rotation` | 식량 +4.5% |
| `civic_hospitals` 도시 병원 | 4+ / `medicine` 1.52+ (`medicine`) | 650 / `hall` | `quarantine` | 보건 +5% |
| `industrial_metallurgy` 산업 야금 | 4+ / `craft` 1.58+ (`metallurgy`) | 1100 / `workshop` / `iron` | `steam_pumping` | 공예 +5% |
| `international_banking` 국제 금융 | 4+ / `commerce` 1.58+ (`economics`) | 850 / `market` | `merchant_banking` | 교역 +4.5%·연구 +1.5% |

### 여러 나라를 잇는 검증 순서

1. **암스테르담 ↔ 베라크루스 ↔ 광저우**: 기존 은 수요·공급과 거래 장부를 먼저 대조. 금융 기술의 교역 계수와 신규 보험·공동 투자 계약은 같은 기능으로 다루지 않는다.
2. **베네치아 ↔ 코펜하겐**: 유리 공방 생산과 관측 기록을 잇는 개인 연구부터 시작. 유리와 천문대는 기존, 망원경 상품·공동 관측 협약은 새 기능이다.
3. **캘리컷·코친 ↔ 잔지바르**: 코친 쌀의 실제 잉여와 잔지바르 쌀 수요, 정향은 역방향 구매 가능 여부를 기존 시장에서 따로 본다. 연결 표만으로 자동 항로, 가격 가산, 재고를 만들지 않는다.
4. **부산 ↔ 나가사키**: 기존 인삼 가공·지방 브랜드와 지정 수요로 실제 가공·판매를 따로 검증한다. 설계 원장 안에서 기존 [복합 연구](FUSION_RESEARCH_IMPLEMENTATION.md)의 `herbal_provenance` 경로를 재사용하며 중복 연구나 상자를 만들지 않는다.
5. **각 행의 완료 기준**: 기존 실물 조사/장부 → 실제 서버 보고(중복·발견만 거부) → 연구 해금 → 별도 도시 채택 → 기존 생산·재고 차감·매도 → 다음 지식 또는 외교 반응 확인. 보고 1건만으로 정치 수치나 세계 기술이 즉시 바뀌는 것으로 처리하지 않는다. 다른 나라에도 같은 기술을 배울 길을 열어두고, 초기 장점은 독점 권한이 아니다.

국가별 우선 경로를 표시했을 뿐 세계 상태·출발 수치·가격·카드 ID·기술 조건·보상은 이 문서로 변경하지 않는다.
