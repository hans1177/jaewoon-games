# S3 항해 고증 자료 — 1517년 북대서양 바람·해류

**상태: 연구/디자인 참고서, 미구현.** SEA LEDGER · 1517, Godot 4. 실제 1517년 일별 관측·예보를 재현하는 것이 아니다. 현대 관측에서 확인되는 큰 계절 경향과 15~16세기 문헌에서 확인되는 항해 관습을 구분해서 게임의 질적 방향성에 적용할 후보를 정리한다. S3이 이미 정한 항로·일수·저장·식량·교역 규칙과 원본 data/ports.json(Luau에서 추출)의 Ports/Trade 값은 수정하지 않는다. [협업 요청](https://github.com/hans1177/jaewoon-games/issues/20742#issuecomment-8056616048).

## 1. 두 종류의 증거

- **H(역사)** — 1517년 이전에도 포르투갈 항해자가 북동무역풍·변동 풍대·카나리아 해류를 알고 있었음을 16세기 항해서 등 사료를 분석한 역사학 연구가 기록한다 [H1]. 15세기 중반부터 서아프리카 방면 귀항 때 북쪽·동쪽 바람과 남쪽 흐름을 피할 목적으로 대양 쪽으로 크게 돌아가는 방식이 나타났고, 아조레스 부근 편서풍대에 닿는 항로가 발달했다 [H2, H3]. 현대식 압력지도·해류 예보·정확한 날짜별 기상 기록을 1517년 선장에게 부여하지 않는다.
- **C(현대 기후/해양)** — NOAA의 바람·해류 일반 물리, 영국 Met Office의 지역 기후, 서부 이베리아 해역의 실제 현대 관측 연구는 장기적인 **방향/계절 경향**의 근거다 [C1–C9]. 1517년 특정 날짜, 항구별 풍속·해류 속도, 기압·풍향 확률, 파고·항해 시간은 이 자료로 확정할 수 없다. 현대 기후 변화와 연도별 변동도 고려하여 보수적으로 추상화한다.
- **G(게임 제안)** — 아래의 지도 화살표, 정성적 항로 유불리, 예문과 화면 표시 규칙은 역사 자료가 직접 정의한 수치가 아니라 플레이어의 선택을 돕기 위한 디자인 후보다. 실재 항해 안내로 사용하지 않는다.

## 2. 북대서양 바람·해류 이해

| 구역 | 바람(불어오는 쪽 → 흐르는 쪽) | 표층 해류(이동하는 쪽) | 역사/계절적 한계 |
|---|---|---|---|
| 북반구 아열대 남쪽/무역풍대 | 북동 → 남서 쪽, 대체로 동쪽에서 서쪽으로 | 북적도 해류의 서향 성분 | 무역풍은 장기 경향이며 계절에 따라 풍대 경계가 움직인다. 1517 이전에 이미 관찰 [H1,C1,C2] |
| 북대서양 아열대 고기압 주변 | 약풍·방향 변화 가능; 언제나 정온인 것은 아님 | 북대서양 아열대 순환 내부, 국지 변화 | 아조레스 부근을 고정 정온 좌표로 표시하지 않는다. [C1,C3] |
| 북대서양 중위도 대양 | 서쪽 → 동쪽이 일반적, 남서풍·북서풍도 발생 | 북대서양 해류 북동/동향 성분 | 저기압·고기압의 실제 움직임에 따라 역풍 가능. 이를 귀항 후보에 사용 [H1,H2,C1,C4,C5] |
| 북서아프리카 외해/카나리아 제도 방면 | 북동 계열 빈도, 계절·연안에 따라 다름 | 카나리아 해류 남향 | 저위도 항해에 순방향 후보, 귀항에 반대 조건이 될 수 있음. 서부 이베리아 전체를 같은 남향 해류로 처리하지 않는다. [H1,C2,C6] |
| 북아메리카 동부 외해 | 무역풍대와 중위도 사이에서 변화 | 멕시코만류 북향 후 북동향; 연장 흐름이 북대서양에 이어짐 | 서쪽 해류 경계에 있는 별도 흐름이며 유럽 연안 전체에 같은 효과를 주지 않는다. [C2,C4] |
| 적도 수렴대(낮은 위도) | 북·남반구 무역풍 수렴; 약풍과 소나기/뇌우가 교대로 가능 | 단순화한 정온·고정 무해류 지역으로 두지 않음 | 실제 적도 해류·반류·풍대는 복잡하고 계절 이동. 이 단순 경향은 대양 항해의 불확실성 표현에만 사용. [C1] |

해류 지도는 북대서양 아열대의 시계방향 큰 순환을 교육적으로 보여줄 수 있다: 동부 경계의 남향 → 남쪽의 서향 → 서부 경계의 북/북동향 → 북쪽의 동향. 실제 가지·와류·연안 흐름은 서로 달라 네모형 순환이나 끊김 없는 컨베이어 벨트로 표현하지 않는다. 바람과 해류는 같은 것이 아니고, 영국 해협 조류 또한 대양 해류와 별개다 [C2,C5,C7].

## 3. 첫 대양 항로: 리스본 ↔ 런던

기존 `data/ports.json`에는 `lisbon`(38.72, −9.14), `porto`(41.15, −8.61), `london`(51.51, −0.13)이 존재한다. 북쪽으로 이동할 경우 이베리아 서쪽 외해 → 비스케이만 접근/브르타뉴 인근 → 영국 해협 → 템스 접근의 지리적 구역을 이해하면 유용하다. 이 구역은 **고증 설명용**이지 새 정박 항구나 확정 웨이포인트, 실제 항해 권고가 아니다. 기존 경로 데이터의 법적/지리적 접속 조건을 우선한다.

| 출항 구역/계절 | 북향 리스본→런던 | 남향 런던→리스본 | 근거/제한 |
|---|---|---|---|
| 이베리아 서안, 늦봄~여름 | 북쪽에서 부는 계절풍이 항해에 불리한 후보; 표층에서 남향 경향이 나타날 수 있음 | 남향 경향이 도움이 되는 후보 | 북풍/용승이 강해지는 현대 관측 기반 [C6]. 바람이 완화되면 국지 북향 역류도 존재 |
| 이베리아 서안, 가을~겨울 | 바람이 남서 계열로 바뀌는 경우 유리할 수 있고, 대륙사면을 따라 북향 따뜻한 흐름이 나타남 | 북풍 우세를 고정 적용하지 않음. 국지 흐름·풍향에 따라 판단 | 현대 북향 이베리아 극향류(Portugal Coastal Counter Current)의 존재 [C6,C8]. 전 연안에 일률 역전하지 않음 |
| 비스케이만/브르타뉴 접근, 봄~여름 | 겨울보다 거센 대서양 저기압의 영향이 덜한 계절 경향; 변화하는 서풍/북서풍/동풍 가능 | 동일. 계절을 절대 순풍으로 설정하지 않음 | 대양/연안 노출과 지역별 차이 [C5]; 비스케이만 전 해역의 고정 방향은 특정하지 않음 |
| 비스케이만/브르타뉴 접근, 가을~겨울 | 저기압 통과와 강한 바람·비·높은 파도 위험 경향. 남서풍이 유리한 각이어도 강풍 위험 별도 | 서쪽 바람이 경로에 맞지 않는 구간도 존재. 폭풍은 항해 방향과 무관한 별도 위험 | 서부 영국과 북대서양 현대 기후를 설명 자료로만 사용 [C5] |
| 영국 해협·템스 접근, 연중 | 서~남서풍이 동향 구간에 도움될 때가 많으나 동풍과 조류가 반대 조건을 만들 수 있음 | 반대 방향이므로 같은 서풍을 무조건 유리로 두지 않음 | Met Office 지역 기후, 영국 해역 지도 [C5,C7]; 템스 조류의 세부 주기·속도는 자료 없이 지정하지 않음 |

봄/가을은 전환기로 다루는 것이 낫다. 영국 남서부에는 봄에 북동풍 빈도가 높아지는 지역적 경향도 있다 [C5]. 따라서 '여름이면 리스본→런던 무조건 빠르다', '겨울에는 역풍이어서 무조건 실패한다'는 규칙은 부적절하다. 북향과 동향 구간을 따로 이해하되, 구현 시에는 이미 존재하는 항로 계산을 대체하지 않는다.

## 4. 대서양 왕복의 역사 (Volta do Mar)

- **교역의 선택:** 포르투갈/서아프리카 방향에서 서쪽 저위도 대서양을 건너는 항해는 북동무역풍과 관련된 서향 기류를 활용할 수 있다. 같은 길로 정확히 반대 방향에 돌아오는 것보다, 귀항 시 대양의 다른 풍대를 이용하는 관습이 발전했다 [H1,H2].
- **귀항의 큰 호:** Volta do Mar/Volta do Largo는 서아프리카 방면에서 이베리아 쪽으로 되돌아갈 때 해안에 바짝 붙어 항해하기보다 서쪽 대양을 크게 돌아 북쪽의 변동 풍대·편서풍대에 접근해 동쪽으로 돌아오는 역사적 방식이다. 아조레스 부근이 중요한 지리적 참조점이 되었지만 모든 항해가 섬에 반드시 정박하거나 같은 위도·경로·기간을 따랐던 것은 아니다 [H2,H3]. 이 방식 자체는 1517 이전에 알려져 있었으므로 초기 이야기의 배경으로 쓰기 타당하다.
- **후대 지식 소급 금지:** 정확한 현대 해류 지도와 해류명, 허리케인 등급·위성·기상 모델을 NPC의 당시 관측 사실처럼 말하지 않는다. 역사적 항해술의 경험적인 경향과 현대의 설명용 UI 레이어를 구분한다. 카리브해 항구, 이름, 식민 정착 여부 및 항로 열림 시점은 기존 세계 데이터의 별도 고증이 필요하며 이 문서는 1517년에 현대 항구가 이미 존재했다고 선언하지 않는다.

## 5. 계절과 사건 — 확률 수치 없이

- **중위도 북대서양:** 가을~겨울에 강한 저기압/거센 바람을 더 경계하는 정성 안내가 타당하다 [C5]. 안정한 봄·여름에도 폭풍이 불가능한 것은 아니다.
- **열대 북대서양과 카리브해:** 현대 NHC 자료에서 열대저기압 활동은 여름~가을에 집중하고 특히 늦여름~초가을에 활발하다 [C9]. 현대 관측 분포를 1517년의 날짜별 폭풍 여부/빈도·강도로 환산하지 않는다. `폭풍 가능` 자체가 항로의 불리·실패를 확정하지 않는다.
- **바람의 약화:** 아열대 고기압 주변과 적도 수렴대는 약풍 가능성이 있지만, 수렴대는 소나기와 뇌우도 생긴다. '바람·해류 모두 0' 또는 '평온=무위험'이라는 오독을 피한다 [C1,C3].
- **국지 변화:** 바람이 바뀔 수 있고 지형·해안 조류와 용승, 연안 역류가 큰 대양의 평균과 다르게 나타날 수 있다 [C6,C7,C8]. 따라서 큰 방향성 자료와 현재 게임 날씨 상태가 다르면 현재 실제 게임 상태를 먼저 보여준다.

## 6. S3 UI/교육 표현안 (구현 아님)

| 요소 | 권장 표현 | 피할 표현 |
|---|---|---|
| 바람 | 가벼운 점선 화살표는 공기가 향하는 방향, 텍스트 `북동풍 (북동에서)` | 북동풍을 북동으로 부는 바람으로 거꾸로 그리기 |
| 해류 | 실선 또는 물결 화살표는 물이 향하는 방향, 텍스트 `남향 해류` | 바람과 동일 아이콘/색만으로 구분하거나 실제 물리 속도를 표시 |
| 항로 | 현재 게임 상태가 이미 계산하는 예상 정보 위에 `순풍 경향 / 역풍 경향 / 방향 변동`; 바람/해류 별도 | 이 문서의 추정을 새 보너스·연료·항해일수로 확정 |
| 계절 | 현재 계절과 `계절상 강풍 가능`, `연안 흐름 변동` 등 짧은 문구 | `1517년 8월 특정 날짜 실제 날씨`라고 확정 |
| 초심자 설명 | 선택 시 1~2문장. 예: "여름 이베리아 서안은 북풍이 잦아 북향 항해에 불리할 수 있다." "귀항은 다른 풍대를 이용할 수도 있다." | 무역풍을 언제나 순풍/돌풍/고속 통행으로 표현 |

**가시성:** 가로 1280×720 및 800×360에서 항로선과 바람/해류를 대비시키고, 색각에 의존하지 않도록 점선/실선/짧은 설명도 사용. 선택 영역 최소 64px(1280×720 기준), 폰 UI 배율 1.7, 하단 고정 버튼 금지 정책 유지. 지도의 기본 상태는 복잡한 화살표를 숨기고 실제 필요 구역만 펼칠 수 있게 하는 디자인 후보. 기존 메뉴/저장/항해 상태는 변경하지 않는다.

**향후 인수 시 확인:** 리스본→런던/런던→리스본, 북향/동향 구간 구분, 방향 반전 표시, 계절 문구, 바람/물 화살표의 방향 일치, 기존 실제 항로·일수·경제 보존 여부를 1280×720과 800×360의 실제 Godot 화면에서 비교한다. 현재는 문서만 존재하며 자동 검사나 실제 표시를 추가/완료했다고 하지 않는다.

## 7. 참고 자료 (기록과 현대 관측 구분)

- **H1 — 역사 사료 분석:** A. Teixeira da Mota, [Atlantic Winds and Ocean Currents in Portuguese Nautical Documents of the Sixteenth Century](https://www.cambridge.org/core/journals/proceedings-of-the-royal-society-of-edinburgh-section-b-biological-sciences/article/abs/atlantic-winds-and-ocean-currents-in-portuguese-nautical-documents-of-the-sixteenth-century/6BAABB1494CACD3C495BB6BA0352F66D), 원 논문 요지. 15세기 북동무역풍·변동대·카나리아 해류 인지, 16세기 항해서 정보 분석.
- **H2 — 역사 연구:** CHAM Açores, Universidade NOVA de Lisboa, [Viagens por muitas terras, p.27](https://research.unl.pt/ws/portalfiles/portal/128910120/Viagens_por_muitas_Terras-DIGITAL.pdf#page=27). 중세 말/15세기의 대양 귀항 호와 아조레스 연결을 사료에 기반해 연구한다.
- **H3 — 해양사 연구:** Academia de Marinha (Portugal), [Oceanic Voyages, p.96](https://academia.marinha.pt/pt/academiademarinha/Edies/Primeiro.pdf#page=96). 해안 북향 역풍, 대양 쪽으로 돌아오는 포르투갈 항법의 역사적 맥락.
- **C1 — 일반 물리:** NOAA National Ocean Service, [Surface Ocean Currents](https://oceanservice.noaa.gov/education/tutorial_currents/04currents2.html) 및 [Trade Winds](https://oceanservice.noaa.gov/facts/tradewinds.html), [Horse Latitudes](https://oceanservice.noaa.gov/facts/horse-latitudes.html). 무역풍·편서풍 및 아열대 풍대 설명 자료. 적도 수렴대 소나기/뇌우: [Met Office, High and low pressure](https://weather.metoffice.gov.uk/learn-about/weather/how-weather-works/high-and-low-pressure).
- **C2 — 해류 물리:** NOAA NOS, [Boundary Currents](https://oceanservice.noaa.gov/education/tutorial_currents/04currents3.html), [Sargasso Sea](https://oceanservice.noaa.gov/facts/sargassosea.html). 북대서양 순환과 동/서 경계 해류 및 북적도 해류의 공간 관계.
- **C3 — 기후:** Met Office, [North Atlantic Oscillation](https://www.metoffice.gov.uk/research/climate/seasonal-to-decadal/gpc-outlooks/ens-mean/nao-description). 아조레스 고기압과 아이슬란드 저기압의 압력 차, 편서풍·폭풍 경로 변동.
- **C4 — 관측·해류:** NOAA NOS, [Gulf Stream](https://oceanservice.noaa.gov/facts/gulfstreamspeed.html) (방향 설명만 사용), NOAA NODC [North Atlantic Float Program](https://www.nodc.noaa.gov/archive/arc0116/0000841/1.1/data/0-data/wocedata_2/diu/woce-ssf/exper_na.htm). 멕시코만류의 북/북동방향, 북대서양 해류의 이류.
- **C5 — 현대 지역 기후:** Met Office, [South West England: climate](https://www.metoffice.gov.uk/api/assets/file/south-west-england_-climate-met-officepdf?prefix=assets#page=11) (풍향과 계절 변동, p.9~11), [UK regional climates](https://www.metoffice.gov.uk/research/climate/maps-and-data/regional-climates). 비스케이만은 별도 지역이며 영국 관측을 직접 대입하지 않는다.
- **C6 — 현대 해양 관측:** [Transient response of the Northwestern Iberian upwelling regime](https://doi.org/10.1371/journal.pone.0197627), 원 연구, 2009년 현장 조사 기반: 늦봄/여름 북풍과 연안 용승, 약풍 시 역류 가능.
- **C7 — 조류/해협:** NOAA NOS, [Tides and Currents](https://oceanservice.noaa.gov/facts/tidescurrents.html); UK Marine Management Organisation, [Marine Character Area 13](https://assets.publishing.service.gov.uk/government/uploads/system/uploads/attachment_data/file/321945/1037m.pdf#page=4). 해류와 조류의 차이 및 영국 해협의 강한 조류.
- **C8 — 현대 해양 관측:** Álvarez-Salgado et al., [The Portugal coastal counter current off NW Spain](https://doi.org/10.1016/S0079-6611(03)00007-7), 2003. 가을부터 봄 사이 북향 흐름의 조건과 변동을 현대 관측으로 재구성.
- **C9 — 현대 열대저기압 기후:** NOAA National Hurricane Center, [Tropical Cyclone Climatology](https://www.nhc.noaa.gov/climo/). 관측 기간 기반 계절 경향, 특정 1517년 사건의 증거가 아니다.

기존 작품 참고 외부 그림·자산·음향의 다운로드·생성·등록은 하지 않았다. 문헌 URL은 연구 근거일 뿐 외부 콘텐츠의 사용 허가나 실제 구현/아트 승인으로 해석하지 않는다.
