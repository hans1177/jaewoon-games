# 마을 구획·구도·건물 배치 상세 규격 (숫자 기준)

> 2026-11-28 오너: "마을 구획·구도·건물 배치·주민 복장·헤어 — 구현이 미흡? 프롬프트 미흡? 더 디테일하게."
> 이 문서는 **숫자로 정한 규격**이다. 항구별 `docs/ports/<항구>.md`의 "구획 8종" 표는 무엇을 둘지(내용), 이 문서는 **어디에·얼마나 떨어뜨려·어느 방향으로**(배치)를 정한다. 둘이 다르면 이 문서가 우선한다.
> 주민 복장·헤어는 `docs/residents/OUTFIT_SPEC.md`.

## 0. 진단 — 왜 마을이 어색한가 (2026-11-28 코드·문서 확인)

| 문제 | 원인 | 구분 |
|---|---|---|
| 모든 항구가 비슷한 줄 마을 | 집은 **해안과 나란한 줄**(`fillRow`)로 광장 서쪽(−X)으로 늘어선다. 배치 형태 값(`canal`·`terrace`·`grid`·`organic`)이 있지만 줄을 ±3 스터드 휘거나 흔드는 정도라 광장 둘레 고리길·방사형·미로 같은 형태 차이가 작다 | 구현 |
| 건물·소품 겹침 | 겹침 검사가 마을을 화면 밖에서 지을 때 돌아 늘 0건이었다 → 2026-11-28 #15750 수정 | 구현(수정됨) |
| 지시서가 "광장 동쪽", "언덕 꼭대기"처럼 말로만 적힘 | 거리·크기·간격 숫자가 없어 만드는 쪽마다 다르게 해석 | **프롬프트** |
| 항구 문서 181개가 거의 같은 문장 | 생성기 한 틀에서 이름만 바뀜 | **프롬프트** |

결론: **둘 다 미흡하다.** 이 문서가 프롬프트 쪽 빈칸(숫자)을 채우고, 코드는 이 숫자를 따라 고친다(8절).

## 1. 좌표 기준 (모든 항구 공통 · 코드 실측값)

- 1 스터드 ≈ 0.28m. 문 높이 7~8 스터드. 사람 키 약 5.5 스터드.
- **중앙 광장 중심 = (−6, 0, 0)**, 반지름 26 (코드 `CENTRAL_PLAZA_RADIUS = 26`). 이 원 안에는 건물·가판대를 두지 않는다(코드가 자동 제거). 분수·우물·상징 기둥 1개만 중심에.
- **부두 = 광장 동쪽(+X)**: 부두 판 x 20~80, z ≈ 0. 잔교는 z ≈ 46 쪽으로 뻗는다. 항만청 (8, 0, 58).
- **집 줄 = 해안과 나란히, 광장 서쪽(−X)으로 이어짐**(`fillRow`: 줄마다 z 고정, 집은 x가 줄어드는 쪽으로). 큰 가로길은 `PROFILE.streets`의 **x 값**(예 영국 x = −55, −85, −115, −145).
- 아래 표의 "앞"은 부두(+X) 쪽, "뒤·안쪽"은 −X 쪽이다. 줄 사이 방향이 ±Z.

## 2. 구도 (부두·바다 쪽에서 내려다본 한 장면)

| 층 | 거리(z) | 높이 | 들어갈 것 |
|---|---|---|---|
| 전경 | 부두 쪽(+X) | 낮음 (4~10) | 부두·창고·배·화물 더미 |
| 중경 | 광장 둘레 ~ x −90 | 중간 (10~24) | 광장·시장·상점 주택 |
| 원경 | x −90 ~ −170 | 높음 (20~45) | 상징물(종탑·돔·성)·관청·언덕 위 저택 |
| 배경 | x −170 이하 | 지형 | 언덕·숲·농지·산 |

- **상징물은 광장 중심에서 −X로 그은 축(z = 0 ± 12) 위**에 둔다. 부두·광장에서 정면으로 보이게.
- 스카이라인: 가운데(상징물) 가장 높고 양옆으로 낮아지는 **산 모양**. 같은 높이 건물이 5채 넘게 이어지지 않는다.
- 왼쪽(-X)·오른쪽(+X) 무게를 맞춘다: 한쪽에 큰 건물이 몰리면 반대쪽에 나무·탑·창고로 균형.

## 3. 구획 위치 (광장 중심 기준 거리·방향)

| 구획 | 방향 | 광장 중심에서 거리 | 단계 | 비고 |
|---|---|---|---|---|
| 항만 | +X (부두 쪽) | 26 ~ 90 | 1 | 부두 판(x 20~80) 뒤·옆 |
| 시장 | 광장 둘레 | 26 ~ 45 | 1 | 가판대는 광장 **바깥** 원(반지름 28~40)에 바다를 등지고 안쪽 보게 |
| 주거(서민) | ±Z 옆·−X 안쪽 | 45 ~ 90 | 1 | 큰길 뒤 골목 |
| 행정·종교 | −X (안쪽, 높은 곳) | 60 ~ 110 | 2 | 상징물 축 위 |
| 공방 | 바람 아래·물가 쪽 ±Z 끝 | 70 ~ 120 | 2 | 연기 나는 건물은 주거에서 20 이상 떨어뜨림 |
| 부유층 | −X 언덕 또는 물가 끝 | 90 ~ 140 | 4 | 정원 담장 둘레 4 이상 비움 |
| 방어 | 해안 곶(부두 양 끝) | 90 ~ 130 | 2 | 대포는 바다 쪽 향함 |
| 농촌·목장 | 테두리 | 130 ~ 200 | 1 | 밭은 길과 나란히, 울타리 |

### 3-1. 발전도별 종합 필지표 (코드 `PortBuildings.CityPlan`, 2026-11-29)

| 단계 | 땅 폭×깊이 | 주택 줄 시작(광장에서) | 집 수(지시서 항구) | 목장 | 요새 | 비고 |
|---|---|---|---|---|---|---|
| 1 | 230×420 | x −45 | 6 | 1 | – | 광장 없음, 길 1줄 |
| 2 | 290×520 | x −70 | 10 | 1~2 | – | 광장 생김 |
| 3 | 360×640 | x −110 | 14 | 2~3 | 조선소 있으면 | 구역 나뉨, 가로등 3필지마다 |
| 4 | 440×760 | x −160 | 18 | 2~4 | 있음 | 상징물 완성 |
| 5 | 510×884 | x −210 | 24 | 3~4 | 있음 | 외곽 마을 |

- 예전: 모든 단계가 땅 510×884, 주택 줄 x −260 고정 → 1단계도 광장과 집 사이 260 빈 길.
- 지금: 표 크기가 기본, 단 **실제 놓인 집·시설은 항상 덮는다**(넘치면 땅이 늘어남). 지시서 항구는 집 범위 +40 까지 더 줄인다. 왕궁 도시는 예전 크기 유지.
- 집 수·목장 수·요새는 기존 규칙(`PortIdentity` TIERS, `zoneLayout`) 그대로.
### 3-2. 항구-국가 연결 (2026-11-29)

| 연결 | 내용 | 코드 |
|---|---|---|
| 국가 발전 공유 | 같은 나라 다른 항구의 건물 단계·연구 단계·특수 건축물 개당 +0.5점(최대 12점)이 이 항구 발전도에 더해짐. 투자는 공유 안 함 | `Village.portDev` (national) |
| 마을 국가 표시 | 지금 주인 나라(점령·식민 반영) 국기 색으로 마을 깃발, 항만청 앞 국기 2개. 식민지는 원래 나라 작은 깃발, 전쟁 중이면 붉은 전쟁 깃발 | `PortScene` PortNation* 속성 |
| 국가별 건축 차이 | 나라별 필지 크기·간격·밀도(57개국): 이슬람권 좁은 미로, 신대륙·동남아 넓은 필지, 중국 촘촘 | `COUNTRY_PLAN` |
| 국가 경제 연동 | 항구 시뮬에 주인 나라·식민·전쟁·불안·국력 순위 요약 → 화면이 읽음 | `Econ.portNation` → `sim.nationLink` |

## 4. 길

| 단계 | 큰길 폭 | 골목 폭 | 큰길 수 | 형태 |
|---|---|---|---|---|
| 1 | 8 (흙) | 없음 | 1 (부두→광장) | 한 줄 |
| 2 | 10 | 5 | 2 | 부두→광장→뒤 |
| 3 | 12 | 5 | 3 | 광장에서 부채꼴 3갈래 |
| 4 | 12 + 배수로 1 | 6 | 4 | 고리길 1개 추가 |
| 5 | 14 + 보도 2×2 | 6 | 5 | 외곽 수레길 |

- 큰길은 **광장 중심을 향해 모인다**(부채꼴·방사형). 평행 격자만으로 짓지 않는다(브릭·네덜란드 운하 도시만 예외).
- 길이 꺾일 때 각도 20~45°. 직각 격자 금지(신대륙 식민 도시 `colonial`만 격자 허용).
- 문화권별 형태: 오스만·북아프리카 = 좁은 미로(골목 3~4) / 지중해 = 언덕 계단길 / 북유럽 = 띄엄띄엄 / 네덜란드 = 운하 따라 한 줄 / 일본·조선 = 큰길 + 담장 골목 / 열대 = 야자 사이 흙길.

## 5. 건물 배치 숫자

| 항목 | 값 |
|---|---|
| 필지 폭 | 문화권 `PROFILE.S` (13~19) |
| 길에서 물러남(건물 앞면~길 가장자리) | 시장·큰길 0~1 / 주거 1~2 / 부유층 4~8 |
| 건물 사이 최소 간격 | 붙여 짓는 문화권(브릭·이탈리아·한자) 0 / 그 외 1.5 이상 |
| **문 앞 비움** | 문 앞 4×4 안에 소품·나무·가판대 금지 |
| 정면 방향 | 가장 가까운 길을 본다(±15°). 광장 둘레 건물은 광장 중심을 본다 |
| 층수 | 광장 가까울수록 높게: 광장~45 = 단계 최대 층, 45~90 = −1층, 90 이상 = 1~2층 |
| 같은 집 반복 | 같은 모델 연속 2채까지. 3번째는 색·높이·문 위치·지붕 중 2가지 이상 다르게 |
| 큰 건물(왕궁·성당·관청) 둘레 | 사방 6 이상 비움, 정면에 계단·마당 |

## 6. 소품 배치 숫자 (겹침 금지)

| 소품 | 놓는 곳 | 간격 |
|---|---|---|
| 화물 상자·통·자루 | 부두·창고 벽에 붙여 3~6개 묶음 | 건물 벽에서 0.5~1, 길 가운데 금지 |
| 가판대 | 시장 원(반지름 28~40) | 서로 2 이상, 앞에 보행 3 |
| 가로등 | 큰길 가장자리, 단계별 간격(3단계 3필지마다, 4단계 2필지, 5단계 매 필지) | 문 앞 피함 |
| 나무 | 길 밖 땅·광장 가장자리·정원 | 건물 벽에서 3 이상(줄기 기준) |
| 빨랫줄·화분·장작 | 주거 집 옆·뒤 | 길 쪽 금지 |
| 우물·분수 | 광장 중심 또는 주거 골목 교차점 | 둘레 3 비움 |

**판정 기준(Studio 자동 점검 `mare-port-overlap.json`이 숫자로 잼):**
- `PropOverlapHidden`(건물 속 박혀서 숨긴 소품) = **0 목표**, 3 넘으면 배치 다시
- `NpcRouteBlocked`(길 막혀 제자리 선 주민) = 전체 주민의 **10% 이하**
- 주민끼리 1.5 안에 겹친 쌍 = **0**

## 7. 주민 동선

- 동선은 **길 위로만**: 집 → 큰길 → 일터. 건물·담·가판대를 가로지르는 직선 금지.
- 걷는 줄: 큰길은 양쪽 가장자리 2줄(가운데 비움), 골목은 1줄.
- 서 있는 주민끼리 2.4 이상(코드 반영됨). 대화하는 2~3명만 1.5~2로 마주 봄.
- 시간표·직업 동선은 `docs/ports/<항구>.md` 5절 "하루 동선"과 `docs/residents/jobs.md`.

## 8. 코드에 반영할 순서 (바이브 작업용)

1. ✅ 겹침 검사 시점 수정, 박힌 소품 옮기기, 주민 장애물·간격 (#15750)
2. 큰길 방사형·고리길: 기존 배치 형태 값(`CityPortVillageLayout`)에 `radial`·`maze`·`scatter` 추가, 지금의 ±3 휨 대신 줄 자체가 광장을 감싸게(`fillRow`·길 띠 생성 함께 수정, Studio 사진으로 확인하며 단계적으로)
3. 문 앞 4×4 비움·나무 벽 3 이상 규칙을 소품 배치 함수에 넣기
4. 문화권 배정 확인: `REGION` 표는 뒤쪽 목록이 앞을 덮어써서 최종 22개 문화권으로 나뉘어 있다(`tropic`은 포트루이 1곳). 새 문화권을 넣을 땐 뒤쪽 목록에
5. 위 6절 판정 기준을 Studio 점검 합격선으로

## 9. ChatGPT용 프롬프트 붙임말 (마을 전경 원화·건물 3D 공통)

```
Port town layout for a top-down-ish 3/4 game camera looking inland from the sea.
Foreground (0–20 studs inland): wooden/stone quay, warehouses, cargo stacks against walls.
Midground (20–90): circular market plaza radius 26 kept EMPTY in the middle except one well/fountain,
stalls on an outer ring facing inward, 2–3 storey shop-houses facing the plaza.
Background (90–170): one landmark on the central axis, tallest point of a mountain-shaped skyline,
government/religious buildings on higher ground, wealthy houses with garden walls.
Streets radiate from the plaza (not a plain grid), bend 20–45°, main street 10–14 studs wide.
Keep a 4x4 clear zone in front of every door; trees at least 3 studs from walls; no object intersects another.
Repeat the same house model at most twice in a row; vary colour, height, door position, roof.
```


## 10. 항구별 구조 차별화 및 바이브 자동 개선 (2026-11-30 오너 요청)

### 10-1. 현재 구현과 다음 목표를 분리한다

- 현재 main의 `PortIdentity.Ports`와 항구 지시서 색인을 대조한 결과 181곳 전부 항구별 정체성 항목이 존재한다. 배치형 분포는 격자 52, 운하 17, 계단 50, 골목 62, 방사 0곳이다. 방사형은 허용 값이지만 실제 지정은 없다. 각 항구의 광장·재질·상징물·시설·reflow는 이미 데이터에 존재한다.
- 기존 `PortScene.densify`는 주택 행·골목을 평행 배치하며 유형별 작은 굴곡과 행 시작점, 시설 좌표를 달리한다. 이 상태를 진짜 운하 도시·언덕 도시·미로 도시 구현 완료라고 표시하지 않는다.
- 목표: 같은 문화권이라도 항구 ID·해안 형태·지형·특산품·기존 시설·발전도에 따라 **도로망, 광장 구도, 주거 구획, 대표 경관, 생산 구역**이 다르게 보인다. 색상·장식만 바꾸거나 전체 마을을 평행 주택 행으로 복제하는 방식은 불합격이다.
- 181개 정본 ID는 변경하지 않는다. 항구마다 별도 엔진을 만들지 않고 기존 PortIdentity, PortCultures, PortBuildings, PortScene의 책임 경로로 처리한다. 실제 역사적 지형 및 시대와 충돌하는 설계는 해당 항구 문서와 자료를 확인해 수정한다.

### 10-2. 기존 배치형별 실제 구도 제작 규격

아래 수치는 기존 1~8절의 충돌·광장·시설·발전도 기준을 지키는 시각 설계 목표다. 실제 지형 및 모델 외곽 검사에 따라 조정한다. 기초 시설 접근과 플레이 안전이 우선한다.

| 배치형 | 도로·주거 구획 | 광장·지형 | 필수 구별 특징 |
|---|---|---|---|
| 격자 | 부두 주축과 2~5개 교차축, 직사각 필지·중정, 발전에 따라 외곽 확장 | 교역·연병 기능의 사각 외곽 광장 | 동일 폭의 반복 주택 대신 블록마다 상업·주거·공방 밀도 차등 |
| 운하 | 물길과 평행한 수변길, 연결 다리, 수변 창고와 좁은 깊은 필지 | 기존 광장 중심 유지, 수변 접안 공간 분리 | 수면과 보행로 분리, 승인 교량 또는 연결 통로 확보 후 배치 |
| 계단 | 등고선에 맞춘 2~4개 구획, 완만한 경사 연결로와 승인 계단 | 언덕 위 상징물·중턱 주거·아래쪽 창고 | 실제 고도에 맞는 건물 바닥과 길, 단순 행 오프셋만으로 계단형 판정 금지 |
| 골목 | 주요 축에서 20~45도 꺾이는 연결 골목, 좁은 안뜰·불규칙 필지 | 시장과 공방의 작은 마당, 큰 광장 중심 보호 | 막다른 길은 되돌아갈 공간 제공, 필수 시설까지 연속 경로 |
| 방사(후보) | 광장에서 3~5갈래 축, 단계에 따라 외곽 고리길 | 중심 상징과 광장 접근 시야 확보 | 기존 항구 데이터·고증 검토 후에만 항구별 지정. 무작위 변경 금지 |

- 광장 자체의 기존 중심·보호 반경은 유지하고 외곽 배치만 시장형·분수형·부두형·연병형·사원 앞마당형으로 구분한다. 항만청·교역소·주점·조선소 등 방문 기능과 출입구·상호작용을 보존한다.
- 평지·강·삼각주·석호·운하·언덕·해협 등은 기존 CoastForm과 실제 지면 높이로 결정한다. 강이나 바다를 임의로 메우거나 기능 건물을 물 위에 놓지 않는다. 침수 지역은 승인된 부두·수변 통로만 사용한다.
- 발전 1~2단계에는 기존 핵심 보행축과 기본 시설부터, 3단계에는 생활·생산 구역과 교차축, 4~5단계에는 대표 경관·부유층·외곽 연결을 확장한다. 주택 6/10/14/18/24 목표, 시설 개방 조건, 경제 수치·저장·왕궁 예외를 임의 변경하지 않는다.

### 10-3. 항구마다 고유한 구성

| 대표 항구 | 강화 방향(제작 후보) |
|---|---|
| 부산 | 해안 시장·돌담 골목·언덕 위 진성 축·기와 주거와 외곽 초가 |
| 나가사키 | 경사지 주거·데지마 교역 구획·목조 창고와 부두 연결 |
| 암스테르담 | 수로 양안의 좁은 박공 주택·계량소·창고·연결 다리 |
| 베네치아 | 석호 수변길·작은 광장·종탑 시야·유리 공방 구획 |
| 런던 | 강변 창고·다리 접근축·구불구불한 시장 골목·거래소 |
| 리스본 | 언덕 경사로·강변 접안·벨렝 탑 시야·향신료 창고 |
| 이스탄불 | 언덕 사원 중심 시야·바자르 골목·중정·수변 교역 |
| 광저우 | 수변 상관 거리·계획된 상가 블록·차 시장·관창 |
| 잔지바르 | 산호석 골목·조각문·다우선 선착장·정향 창고 |
| 캘리컷 | 후추 시장·깊은 처마·공방 마당·몬순 배수 |
| 베라크루스 | 연병 광장과 격자 구획·해안 방어·은 선적 창고 |
| 코펜하겐 | 운하 상가·목재 창고·세관·천문탑 시야 |

나머지 항구도 같은 대표 도시를 복사하지 않는다. 해당 항구 문서 1절 테마·3절 시설·4절 구획·5절 주민 동선과 실제 PortIdentity의 landmark/layout/plaza/signature/reflow를 대조한다. 특산물은 Ports의 실제 생산 목록으로 선택한다. 기존 문화권 자산은 구조·시대·기능이 맞는 경우만 재사용하며 정확한 현지 모델이 없으면 부족 상태로 기록한다.

### 10-4. 기존 배치 엔진 수정 책임 및 순서

1. PortIdentity의 기존 배치형·광장·reflow와 항구별 지시서를 입력으로 사용한다. 항구 ID 기반 기존 시드를 유지하고 실제 해안/고도/발전 단계를 조합한다. 별도 181개 런타임 테이블이나 새 배치 파이프라인을 만들지 않는다.
2. PortScene.densify의 골목 중심 계산과 기존 strip/도로 지형, fillRow의 필지 후보, 실제 모델 BoundingBox 배치·충돌 검사, 주민 문앞/도로 연결, 가로등·외곽 크기 계산을 같은 좌표 규칙으로 함께 수정한다. 도로만 휘거나 집만 이동시키는 불일치 금지. 기존 소품·시설 예약 좌표 및 실제 방문 상호작용 유지.
3. 도로 연결축과 건물 입구의 높이·방향을 검사한 뒤 건물을 배치한다. 출입구 4×4, 나무와 벽 3, 대형 건물 둘레 6, 광장 보호 반경 26 및 기존 승인 자산 기준 유지. 경사·수로를 넘는 보행은 실제 연결 통로 검증 후 허용한다.
4. 기존 homeRefresh 필지 식별자 및 성장 흐름을 보존한다. 같은 항구·같은 시드·같은 발전도에서 재방문 배치가 재현되어야 하며, 발전 시 기존 집의 불필요한 철거·전체 씬 재생성·저장 구조 변경 금지.
5. 기존 제작·등록 경로의 항구 ID별 슬롯을 사용한다. 이미 승인된 현지 건물 우선, 문화권 호환 자산 다음, 무료 CC0 정확한 원본 확보 후 가공. 기본 파츠 조립 건물·임의 GLB·유료 서비스·가짜 등록 금지. 새 자동 배치기·별도 작업열 금지.

### 10-5. 181항구 전수 검증과 자동 개선

- 대표 12곳에서 기존과 같은 카메라/조명/발전도 조건으로 먼저 검증한다. 기존 mare-port-overlap.json, devloop-studio.yml, 기존 항구 전수 촬영 port_batch 경로를 사용한다. 이후 181항구 전체의 기존 11개 촬영 시점 기준으로 확장한다. 181×11=1991장은 목표이며 실제 촬영 기록과 구분한다.
- 발전도 1~5단계의 시설 접근·도로/주택/광장 연결을 확인한다. 총 905개 항구×단계 조합은 검증 목표이며 모든 조합이 현재 자동검사에 연결됐다고 표시하지 않는다.
- 기존 PropOverlapHidden 목표 0(3 초과 재배치), NpcRouteBlocked 10% 이하, 주민 겹침 0, 문 앞 비움과 광장 보호, 필수 시설 접근 불가 0을 확인한다. 수면에 놓인 지상 주택·지면 관통·공중 부유·건물 안을 통과하는 보행은 불합격. 주택 수·실제 로드된 자산 수·배치 탈락 이유도 함께 기록한다.
- 같은 문화권 내 최소 두 항구를 같은 각도에서 비교해 도로 형태·광장/수변 구도·상징물·주거/생산 구획 중 최소 3축이 식별되는지 검수한다. 색만 다르면 실패. 모바일 기존 프레임·메모리·로딩 측정과 재방문/성장 회귀를 보존한다.
- 부족 자산→원본 승인→등록/권한→실제 배치→동선/화면 검증→정식 배포 상태를 기존 기록에 분리한다. 실패한 항구는 기존 데이터/책임 함수/정확한 자산을 직접 개선 후 같은 조건으로 재검사한다. 지시서 추가만으로 실행·촬영·완료를 주장하지 않는다.

### 10-6. 전체 항구 적용 범위

아래 목록은 현재 정본 배치형을 대조한 **제작·검수 대상**이다. 새로운 런타임 데이터가 아니며 해당 값이 변경되면 PortIdentity의 최신 값을 우선한다. 각 항구는 자기 문서의 기능과 경관을 사용한다.

| 항구 ID | 항구 | 현재 배치형 | 광장 유형 |
|---|---|---|---|
| acapulco | 아카풀코 | grid | parade |
| acre | 아크레 | organic | temple_court |
| aden | 아덴 | terrace | quay |
| agadir | 아가디르 | organic | market |
| ajaccio | 아자치오 | terrace | fountain |
| alexandria | 알렉산드리아 | terrace | temple_court |
| algiers | 알제 | organic | temple_court |
| ambon | 암본 | organic | market |
| amoy | 샤먼 | canal | quay |
| amsterdam | 암스테르담 | canal | quay |
| ancona | 안코나 | terrace | fountain |
| antwerp | 안트베르펀 | canal | quay |
| athens | 아테네 | terrace | temple_court |
| auckland | 오클랜드 | organic | quay |
| banda | 반다 | organic | market |
| bandar_abbas | 반다르아바스 | grid | market |
| bangkok | 방콕 | canal | market |
| barcelona | 바르셀로나 | terrace | fountain |
| basra | 바스라 | grid | market |
| batavia | 바타비아 | canal | market |
| beirut | 베이루트 | organic | temple_court |
| belem | 벨렝 | grid | parade |
| benghazi | 벵가지 | terrace | market |
| benguela | 벵겔라 | organic | market |
| bergen | 베르겐 | organic | quay |
| bissau | 비사우 | organic | market |
| bone | 본 | terrace | market |
| bordeaux | 보르도 | organic | fountain |
| boston | 보스턴 | grid | parade |
| bridgetown | 브리지타운 | grid | parade |
| brunei | 브루나이 | canal | market |
| buenos_aires | 부에노스아이레스 | grid | parade |
| busan | 부산 | terrace | market |
| cadiz | 카디스 | grid | fountain |
| cagliari | 카글리아리 | terrace | fountain |
| calabar | 칼라바르 | organic | market |
| calcutta | 캘커타 | grid | market |
| calicut | 캘리컷 | organic | market |
| callao | 카야오 | grid | parade |
| campeche | 캄페체 | grid | parade |
| candia | 칸디아 | terrace | fountain |
| canton | 광저우 | grid | quay |
| cape_town | 케이프타운 | grid | fountain |
| cartagena | 카르타헤나 | terrace | fountain |
| cartagena_indias | 카르타헤나 데 인디아스 | grid | parade |
| casablanca | 카사블랑카 | organic | market |
| charleston | 찰스턴 | grid | parade |
| cochin | 코친 | canal | market |
| colombo | 콜롬보 | terrace | market |
| copenhagen | 코펜하겐 | canal | quay |
| corfu | 코르푸 | terrace | fountain |
| dakar | 다카르 | organic | market |
| damietta | 다미에타 | canal | temple_court |
| darwin | 다윈 | organic | quay |
| diu | 디우 | organic | market |
| dublin | 더블린 | organic | market |
| edinburgh | 에든버러 | terrace | market |
| edo | 에도 | terrace | quay |
| elmina | 엘미나 | organic | market |
| famagusta | 파마구스타 | grid | fountain |
| freetown | 프리타운 | organic | market |
| funchal | 푼샬 | terrace | fountain |
| gdansk | 그단스크 | grid | market |
| genoa | 제노바 | terrace | fountain |
| gibraltar | 지브롤터 | terrace | fountain |
| glasgow | 글래스고 | grid | market |
| goa | 고아 | organic | market |
| gothenburg | 예테보리 | canal | quay |
| guam | 괌 | organic | quay |
| guayaquil | 과야킬 | canal | parade |
| hakodate | 하코다테 | organic | quay |
| halifax | 핼리팩스 | grid | parade |
| hamburg | 함부르크 | canal | market |
| havana | 아바나 | grid | parade |
| helsinki | 헬싱키 | grid | quay |
| hobart | 호바트 | organic | quay |
| hoi_an | 호이안 | canal | market |
| honolulu | 호놀룰루 | organic | quay |
| hull | 헐 | grid | market |
| incheon | 인천 | organic | market |
| istanbul | 이스탄불 | terrace | temple_court |
| jeddah | 제다 | grid | market |
| kilwa | 킬와 | organic | quay |
| kingston | 킹스턴 | grid | parade |
| koenigsberg | 쾨니히스베르크 | grid | market |
| la_guaira | 라과이라 | terrace | parade |
| la_rochelle | 라로셸 | terrace | fountain |
| lagos | 라고스 | organic | market |
| las_palmas | 라스팔마스 | terrace | fountain |
| lisbon | 리스본 | terrace | fountain |
| livorno | 리보르노 | grid | fountain |
| london | 런던 | organic | market |
| luanda | 루안다 | organic | market |
| lubeck | 뤼베크 | grid | market |
| macau | 마카오 | canal | quay |
| madras | 마드라스 | grid | market |
| makassar | 마카사르 | organic | market |
| malacca | 말라카 | canal | market |
| malaga | 말라가 | terrace | fountain |
| manila | 마닐라 | grid | parade |
| marseille | 마르세유 | organic | fountain |
| messina | 메시나 | terrace | fountain |
| mocha | 모카 | organic | quay |
| mogadishu | 모가디슈 | grid | quay |
| mombasa | 몸바사 | organic | quay |
| montevideo | 몬테비데오 | grid | parade |
| mozambique | 모잠비크 | organic | quay |
| muscat | 무스카트 | organic | quay |
| nagasaki | 나가사키 | terrace | quay |
| naples | 나폴리 | terrace | fountain |
| nassau | 나소 | grid | parade |
| new_orleans | 뉴올리언스 | grid | parade |
| new_york | 뉴욕 | grid | parade |
| ningbo | 닝보 | grid | quay |
| oran | 오랑 | organic | market |
| osaka | 오사카 | terrace | quay |
| oslo | 오슬로 | organic | quay |
| ouidah | 위다 | organic | market |
| palermo | 팔레르모 | terrace | fountain |
| palma | 팔마 | terrace | fountain |
| panama | 파나마 | grid | parade |
| paramaribo | 파라마리보 | grid | parade |
| perth | 퍼스 | organic | quay |
| philadelphia | 필라델피아 | terrace | parade |
| plymouth | 플리머스 | organic | market |
| ponta_delgada | 퐁타델가다 | terrace | fountain |
| port_louis | 포트루이 | organic | quay |
| port_moresby | 포트모르즈비 | organic | quay |
| port_of_spain | 포트오브스페인 | grid | parade |
| porto | 포르투 | terrace | fountain |
| portobelo | 포르토벨로 | grid | parade |
| praia | 프라이아 | organic | market |
| quebec | 퀘벡 | terrace | parade |
| ragusa | 라구사 | terrace | fountain |
| rangoon | 양곤 | organic | market |
| recife | 헤시피 | grid | parade |
| rhodes | 로도스 | terrace | fountain |
| riga | 리가 | grid | market |
| rio | 리우데자네이루 | grid | parade |
| rotterdam | 로테르담 | canal | quay |
| rouen | 루앙 | organic | fountain |
| safi | 사피 | organic | market |
| saint_louis | 생루이 | organic | market |
| salvador | 살바도르 | grid | parade |
| san_francisco | 샌프란시스코 | terrace | parade |
| san_juan | 산후안 | grid | parade |
| santo_domingo | 산토도밍고 | grid | parade |
| sao_tome | 상투메 | organic | market |
| seville | 세비야 | organic | fountain |
| shanghai | 상하이 | grid | quay |
| singapore | 싱가포르 | organic | market |
| sitka | 싯카 | organic | quay |
| smyrna | 이즈미르 | terrace | temple_court |
| split | 스플리트 | terrace | fountain |
| st_helena | 세인트헬레나 | organic | market |
| st_johns | 세인트존스 | terrace | parade |
| st_petersburg | 상트페테르부르크 | terrace | parade |
| stockholm | 스톡홀름 | organic | quay |
| surat | 수라트 | organic | market |
| suva | 수바 | organic | quay |
| sydney | 시드니 | organic | quay |
| syracuse | 시라쿠사 | terrace | fountain |
| tahiti | 파페에테 | organic | quay |
| tainan | 타이난 | grid | quay |
| tallinn | 탈린 | grid | market |
| tangier | 탕헤르 | organic | market |
| ternate | 테르나테 | organic | market |
| thessaloniki | 테살로니키 | terrace | temple_court |
| tianjin | 톈진 | grid | quay |
| toulon | 툴롱 | terrace | fountain |
| trieste | 트리에스테 | terrace | fountain |
| tripoli | 트리폴리 | terrace | temple_court |
| tunis | 튀니스 | terrace | temple_court |
| valencia | 발렌시아 | terrace | fountain |
| valletta | 발레타 | grid | fountain |
| valparaiso | 발파라이소 | grid | parade |
| vancouver | 밴쿠버 | organic | quay |
| venice | 베네치아 | canal | fountain |
| veracruz | 베라크루스 | grid | parade |
| visby | 비스뷔 | terrace | parade |
| zanzibar | 잔지바르 | organic | quay |
