# 복합 학문: 항구에서 실제로 쓰이는 11개 구현 명세

> 내부 구현 백로그. 이 파일만으로 열리는 게임 기능·새 카드·상품·버프는 없다. 전체 트리나 이 원장을 플레이어에게 공개하지 않는다.

**플레이 경험:** 생활에서 증거 하나를 주워 현재 상황을 이해하고, 다른 학문의 독립 근거를 모아 **기존 도감 상세나 현지 학자 화면 안에서** 해결한다. 현지 검수 단계에서는 지역·연대·기존 서비스 제한을 다시 확인한다. 도시가 연구를 채택하는지는 플레이어 기록과 별도로 기존 세계경제 상태를 읽는다.

## 1. 지금 구현자가 연결할 경로

표의 선행은 모두 **새 비교 기록의 AND 조건**이다. 아무 카드 3장을 모으거나, 카드 소유·다중 주제 표시·퀴즈 맞히기로 대신할 수 없다. 기존 카드 발견·보고·시설·구매 경로를 뒤늦게 추가 잠금으로 변경하지 않는다. 표의 예시는 게임 내 등록 사료이며 세부 항구·시설·조건·질문은 [기계 판독 명세](../tools/fusion-research-implementation.json)에 있다.

| 항구·기록 | 서로 다른 분야의 필수 선행 근거 | 기존 후속 또는 제안 | 연결할 현재 영향 |
|---|---|---|---|
| `busan` · 약재 감별과 산지 장부 | `bot_ginseng_root` + `chem_distillation` + `med_herb_garden` | 기존 참고: `med_pharmacy` | 인삼 기존 매도 +5%/+4%, 부산 실제 가공품/브랜드. 수량·가격은 유지. |
| `osaka` · 물길과 작물력 | `bot_rice_paddy` + `geo_monsoon` + `industry_watermill` | 신규 제안: `fusion_water_field_calendar` | 윤작→개량 농업, 쌀·청주 실제 시장. 자동 생산 없음. |
| `lisbon` · 별·바람·측정줄의 항로 장부 | `ast_polaris` + `geo_trade_winds` + `nav_log_line` | 기존 참고: `geo_spice_islands` | 기존 해역 조건 + 향신료 3종 매도 가산. 기록으로 해역을 우회할 수 없음. |
| `london` · 크레인·건선거·구리의 수리 기록 | `arch_harbor_crane` + `ship_dry_dock` + `min_copper_ingot` | 기존 참고: `ship_copper_sheathing` | 도시 건선거와 개인 구리 피복은 별개. 기존 목재 조건·구리 가산·항해 효과. |
| `venice` · 유리·굴절·달 관측의 렌즈 비교 | `phy_refraction` + `chem_glass` + `ast_moon_phases` | 기존 참고: `phy_lens_grinding` | 기존 유리 공방, 실제 세공품과 지역 브랜드. 보고 가산만 적용. |
| `venice` · 숫자·환어음·법전으로 정리하는 위험 장부 | `math_place_value` + `finance_bill_exchange` + `law_code_interpretation` | 기존 참고: `finance_marine_insurance` | 실제 금융 기술과 1회 보험 조건 연결. 자동 가입·할인 없음. |
| `seville` · 지역 구술 기록에서 공연 해설로 | `culture_oral_history` + `lang_manuscript_reading` + `performance_commedia` | 기존 참고: `culture_comparative_customs` | 인류학/예술 시설과 문화 연구. 지역 전통과 이탈리아 비교 사례 구분. |
| `elmina` · 켄테·직조·염료의 산지 감정 | `relic_kente` + `clothing_wool_cloak` + `chem_dye` | 신규 제안: `fusion_textile_origin_certificate` | 염료/염색 직물과 유물 감정 분리. 켄테는 상품 미등록. |
| `lisbon` · 해상법·의회·상단의 항구 협정 기록 | `law_comparative_jurisprudence` + `institution_venetian_senate` + `org_hanseatic_league` + `geo_sound_survey` | 신규 제안: `fusion_port_policy_brief` | 현행 리스본 연구 보상과 국가 외교 분리. 조약·전쟁·세율 자동 수정 없음. |
| `venice` · 검역소의 안내와 시정 기록 | `med_plague_quarantine` + `arch_town_hall` + `pol_assembly_observation` | 신규 제안: `fusion_harbor_quarantine_register` | 세계 검역/도시 병원의 보건 효과, 현지 시설 안내. 벌금·대기일 추가 없음. |
| `stockholm` · 광산 배수와 연료 장부 | `phy_newcomen_engine` + `min_coal_seam` + `arch_harbor_crane` | 신규 제안: `fusion_mine_water_ledger` | 세계 광산배수·야금과 개인 증기 기술 분리. 기존 자원·국고 필요. |

## 2. 구현할 때의 경계

1. **조건을 서버에서 판정:** 새 기록을 실제 추가할 때는 기존 `Discovery.StudyKnowledgeCard`의 요청 포맷과 `KnowledgeTree.status`·보고 상태를 재사용한다. 처음에는 새 표의 `reported` 앵커가 실제 게임에 존재하는지 확인하고, 기존 시설/연도/항구·전제 조건을 소비 경로와 함께 확인한다. 별도 클라이언트 제공 `완료 키`·태그를 증거로 쓰지 않는다. 기존 `study`가 받지 않는 새 카드 ID를 지금 호출하면 실패가 정상이다.
2. **표시는 현재 장소 안에서:** 실무 단계 순서는 `관련 현장/물건 → 내 저널 단서 → 기존 도감 상세의 '비교 자료' → 현지에서 실제 연구`다. 예를 들어 베네치아 렌즈 기록의 미보고 항목 이름은 기존 공개 규칙 안에서 처리하고, 보유하지 않은 제목·성과는 가려진 상태를 유지한다. 결과가 실제 미채택이면 '누락 조건'을 보여 주되, 전체 트리/전역 메뉴/버튼은 노출하지 않는다.
3. **한 번만 완결:** 추후 합의된 저장이 필요한 경우 현재 연구의 서버 저장과 같은 경계에서 연구 ID·실제 완료 증명을 묶는다. 접속 재시도·연타·낡은 요청은 동일 결과를 다시 보여줄 뿐이다. 읽기, 미리보기, 도감 퀴즈, 제목 검색만으로 카드·전투상자·코인·문화우호·도시 기술을 지급하지 않는다.
4. **개인 기록과 도시 승격을 분리:** `Knowledge.ReportKnowledge`가 이미 `Econ.teach`에 전하는 점수를 반복하거나 인위적으로 더하지 않는다. 도시의 채택은 `Economy.technologyStatus`/`adoptTechnologies`, 실제 시설과 노동은 `Village.discFacilities`·기존 건축/시장 장부를 따로 읽는다. 기존 소유, 연구 플래그, 입항 허가, 역사 연도 제한은 그대로다.
5. **실제 영향을 붙일 우선순위:** 첫 화면 연결은 (a) 베네치아의 렌즈와 실물 유리 교역, (b) 리스본의 항해 자료 및 기존 해역 잠금 안내, (c) 세비야 구술 연구와 현지 문화 시설을 각각 1건씩 연결한다. 약재 경로는 별도 진행 중인 약용식물 게이트를 갈아끼우지 않고 같은 실제 증거가 확정된 뒤 연결한다.

### 실제 효과와 향후 후보를 나누는 기준

- 지역 기술과 실물 물품: 오래된 체크아웃을 검증할 때는 교차표의 `calendarBlocksWorldTechnology`가 실제 구버전 차단 여부를 알려 준다. 신판에서는 도시 기술의 참고 연도 전에도 다른 조건이 맞으면 채택한다. 현재 없는 상품/수요/시장 위치를 만들어 판매 수치가 오른 것처럼 적지 않는다. 원자재·가공·브랜드의 효과는 기존 재고와 실물 거래 조건을 확인한다. 수율·가격·운임·치료·보험 보정은 **승인값 없음**으로 남긴다.
- 문화: 공연·전시·간단한 주민 대화 연결은 제안 가능하지만 실제 시설은 학문 이해 단계와 방문 발전도 두 조건을 읽는다. 하나의 문화 보고로 인물의 국적·현지 전통·우호도·명성을 자동 변경하지 않는다.
- 정치·외교: 기존 `lisbon-sea-law`의 개인 포르투갈 교역 우호 +5 및 리스본/포르투 항구 법학 +6/+2는 현재 조건·상한 안에서 원래 한 번만 적용된다. 현행 `DiploPass`, `DiploGift`, `DiploAid`는 별도의 명시 행동이다. 새 권역 조약·통행 허가·관세·전쟁/동맹·평판 수치 변화는 제안 단계에서도 자동 실행하지 않는다.
- 최신 학문: 다른 시대의 백과 계통은 내부 참고만 하고, 근세 항구에서 현대 치료·컴퓨터·근현대 상품을 열지 않는다. `minReviewYear`는 새 개인 기록에 쓰는 기존 카드의 역사 시기다. [도시 경쟁 방식](https://github.com/hans1177/jaewoon-games/pull/19038)에서는 도시 기술 `since`는 참고용이며 날짜를 기다리지 않는다. 도시·연구·선행·국고·자원은 실제 채택 조건이다.

## 3. 재현 검증

원본은 [내부 학문·기술·교역 교차표](https://github.com/hans1177/jaewoon-games/pull/19031)에서 생성한 JSON을 사용한다. 두 변경이 같은 체크아웃에 있을 때 `roblox-games/mare-essentia`에서:

```sh
node tools/knowledge-tech-trade-crosswalk.mjs | node tools/validate-fusion-research-plan.mjs -
```

교차표 변경이 아직 별도라면 해당 브랜치에서 만든 JSON 파일 경로를 이 검사기에 인자로 전달한다. 이 명세 PR은 같은 파일을 복제하거나 실수로 런타임에 포함하지 않는다. 검사기는 등록 카드의 **실제 보고 학문**, 보고 ID, 기존 기술의 개인/도시 구분, 교역품 ID, 실제 매도/원료/가공/브랜드 관계를 원본 JSON과 대조한다.

현재 원본 실행 결과: 11경로, 필수 보고 34개, 7대 학문, 기존 후속 6개와 미등록 제안 5개. 기존 기술 15개와 실제 교역품 18종 연결. 경로 상태 검사 106건, 잘못된 학문·상품·기술·수치·활성화 등 거부 케이스 8건을 통과했다. 이는 구현 전 명세 검사이며 원본 Roblox 플레이 검증, 신규 효과 승인 또는 서비스 배포가 아니다.
