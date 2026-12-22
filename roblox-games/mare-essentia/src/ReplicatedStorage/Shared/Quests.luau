--!strict
-- 퀘스트 데이터. 진행도는 플레이어 상태에서 계산한다 (Quest 서비스 참고).

export type Quest = {
	id: string,
	name: string,
	summary: string,
	kind: string, -- "discover_card"(특정 카드 획득) | "deliver" | "discover" | "win" | "visit" | "research" | "field" | "understand" | "understand_card" | "present" | "expo" | "joint" | "port_tech" | "landmark" | "launch" | "era" | "stock" | "dividend" | "order_patrol"
	goodId: string?,
	portId: string?,
	exploreSite: string?, -- 지역 현장 퀘스트 대상 기존 탐험지 id
	difficulty: number?, -- 신규 현장 탐험 1~5단 등급
	techId: string?,
	amount: number,
	rewardCoins: number,
	rewardFame: number,
	rewardCareer: string?, -- "trade" | "adventure" | "battle"
	rewardXp: number,
	fieldId: string?, -- kind "field": 이 분야의 도감 카드 수
	disc: string?, -- kind "understand": 이 학문(astronomy/physics/chemistry/art)에서 이해한 지식 수 (없으면 전체)
	cardId: string?, -- kind "understand_card": 이 지식을 이해해야 달성
	companionId: string?, -- 이 동료와 호감도가 minAffinity 이상일 때만 나타난다
	nation: string?, -- 이 시작 국가로 시작한 플레이어에게만 보인다 (서막 메인 퀘스트)
	minAffinity: number?,
	after: string?, -- 이 퀘스트를 먼저 끝내야 보인다 (연속 퀘스트)
	afterAny: { string }?, -- 앞 장의 선택 분기 중 하나의 결말을 완료하면 열린다
	rewardCardId: string?, -- 완료 보상으로 받는 도감 카드
	battleCardRewardId: string?, -- 실제 전투 카드 정액 보상 (대륙 도전 전용)
	cardAcquisitionRegion: string?,
	cardAcquisitionGoal: boolean?,
	cardAcquisitionLegacy: boolean?, -- 기존 목표를 저장만 하며 새 획득·수락·정산하지 않는다
	cardAcquisitionPaused: boolean?, -- 기존 목표를 저장만 하며 새 획득·수락·정산하지 않는다
	discoveryClue: {cardId: string, siteId: string}?,
	courtLetter: { legacyId: string, fame: number, investment: number, observation: string }?, -- real sealed letter and first field action
	storyEventAfter: string?, -- 실제 도시 장면 선택 기록에서 열리는 의뢰
	historyChoice: {eventId: string, index: number}?, -- 실제 저장된 역사 사건의 선택 번호
	fieldGuard: string?, -- 해당 이야기에서만 사용되는 기존 현장 두목 외형
	fieldWarRescue: { siteId: string, routeId: string }?, -- 선택 지상 구조, 함대전과 별도
	fieldBossRoom: string?, -- 이 이야기 현장에서만 열리는 별도 전투 공간
	storyAfter: string?, -- 추가로 연결한 장; 이미 받은 기존 의뢰는 소급 잠그지 않음
	strand: string?, -- 스토리 갈래: main(서막) | companion(동료) | history(역사) | person(인물)
	story: string?, -- 왜 이 일을 하는가 (이야기)
	routeId: string?, -- 10대 이야기 항로의 안정된 식별자
	routeName: string?, -- 지역별 연속 탐험 갈래
	leadSource: string?, -- 소문·발견·사건·기록 등 단서가 전해진 형태
	-- [이야기 퀘스트 시스템] 내용은 나중에 채운다. 모두 선택 필드.
	warId: string?, -- kind "war_clear": 이 함대전 id 완수 횟수
	backdrop: string?, -- 기존 해역·탐험지 배경 식별자
	leaderId: string?, -- kind "duel_leader": 이 지도자 덱을 카드 대결에서 이긴 횟수
	duelFaction: string?, -- kind "duel_leader": 상대 진영(없으면 지도자 진영)
	choiceKey: string?, -- kind "choice": 선택 결과 저장 키(없으면 퀘스트 id)
	choices: { { value: string, label: string, result: string? } }?, -- kind "choice": 고를 수 있는 선택지
	needChoice: string?, -- "key=value": 이 선택을 한 플레이어에게만 보인다(분기)
	loreCardId: string?, -- 완료하면 이 카드 상세에 이야기 단락이 열린다
	loreText: string?,
	speaker: string?, -- 진행 중이면 이 인물이 동료 말풍선으로 line 을 말한다
	speakerRole: string?,
	line: string?,
	regionId: string?, -- kind "war_clear": 이 해역(Regions id)의 함대전 완수 횟수 (없으면 전체)
	cat: string?, -- kind "people": 이 분야(People.Cats)의 기록한 인물 수 (없으면 전체)
	-- [인과관계 · 2026-11-28] 화면 안내용(판정 무관): 지금 문제·원인·하면 바뀌는 것·장 제목·안내 인물
	problem: string?,
	cause: string?,
	result: string?,
	chapter: string?,
	guide: string?,
	afterPrologue: boolean?, -- 시작 국가 서막(pr_<국가>_4)을 마쳐야 보인다
	starterGiver: string?, -- 입문 의뢰를 제공하는 기존 시설 메뉴
	starterTab: string?, -- 실제 목표를 수행하는 기존 메뉴
	starterPage: string?, -- 기존 메뉴 내부의 목표 구역
	rewardPermit: string?, -- 완료하면 이 항구 길드 허가증(특산품·명품 거래 열림)
}

local Quests: { Quest } = {
	-- Regional ecology stories reuse existing exact-location discovery and revisit actions.
	{ id="q_ecology_oresund_birds_1", name="부리와 빗방울", routeName="그물 위를 지나간 날개", leadSource="외레순 어민의 찢어진 일지", difficulty=1, kind="discover_card", portId="copenhagen", exploreSite="copenhagen_shore", cardId="zoo_puffin", amount=1, strand="history", summary="외레순 해안의 퍼핀 기록 조사", story="어부 소렌은 새가 몰려든 곳이면 항상 물고기가 많다고 믿는다. 딸은 비가 오던 날에는 새가 돌틈으로 들어갔다고 기억한다. 해안의 퍼핀 기록에서 먹이를 구하는 바다와 쉼터를 구분하자.", result="새의 이름 옆에 물 위와 바위 위를 별도로 표시했다. 소렌은 새가 보인 자리만으로 어획을 보장할 수 없다는 점을 일지에 남겼다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 },
	{ id="q_ecology_oresund_birds_2", name="검은 등은 물결 아래", routeName="그물 위를 지나간 날개", leadSource="외레순 어민의 찢어진 일지", difficulty=2, kind="discover_card", portId="copenhagen", exploreSite="copenhagen_sound", cardId="zoo_seal", amount=1, strand="history", summary="외레순 해협에서 물개 기록 비교", story="그물에 걸린 물고기가 줄었다는 말에 물개 탓이라는 소문이 돈다. 해협에서 물 위로 올라오는 포유류와 물고기를 나누어 기록하자.", result="물개가 먹이를 찾아 움직인다는 기록은 남았지만 그것만으로 빈 그물의 원인을 정하지 않았다. 일지에는 조업 시각과 관찰 시각을 구분했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_ecology_oresund_birds_1" },
	{ id="q_ecology_oresund_birds_3", name="모래 위의 작은 선", routeName="그물 위를 지나간 날개", leadSource="외레순 어민의 찢어진 일지", difficulty=3, kind="discover_card", portId="copenhagen", exploreSite="copenhagen_shore", cardId="min_amber", amount=1, strand="history", summary="외레순 해안에서 호박의 표착 기록 조사", story="딸은 같은 날 물가에 남은 작은 호박 조각을 보여 준다. 바닷물이 남긴 자국과 새의 위치를 견주며 다음 조업에 참고할 표를 정리하자.", result="어부는 물때·날씨·새의 관찰을 세 칸으로 나누었다. 새의 이름은 조업 성공 기록이 아니라 다음 항해에서 물을 질문으로 남았다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_ecology_oresund_birds_2" },
	{ id="q_ecology_sweden_forest_1", name="부러진 가지의 높이", routeName="숲길에 남은 두 흔적", leadSource="스톡홀름 목공의 길 지도", difficulty=1, kind="discover_card", portId="stockholm", exploreSite="stockholm_woods", cardId="zoo_elk", amount=1, strand="history", summary="스톡홀름 군도 숲에서 엘크 생태 기록 조사", story="목공 에리크는 어린 나무가 상하자 숲을 지나는 모든 큰 짐승이 문제라고 생각한다. 엘크의 먹이와 몸집 관련 기록을 살피고 가지 흔적만으로 개체 수를 단정하지 말자.", result="엘크의 먹이 기록과 사람이 자른 흔적을 나누어 적었다. 에리크는 먼저 어떤 나무가 상했는지 확인하자고 했다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 },
	{ id="q_ecology_sweden_forest_2", name="낮은 나무에 든 바람", routeName="숲길에 남은 두 흔적", leadSource="스톡홀름 목공의 길 지도", difficulty=2, kind="discover_card", portId="stockholm", exploreSite="stockholm_skerries", cardId="bot_juniper", amount=1, strand="history", summary="스케리 군도의 향나무 기록 조사", story="바람 센 돌섬에도 낮게 자라는 나무가 있다. 새로 심을 나무를 고르기 전에 향나무의 자라는 환경을 기존 숲 기록과 비교하자.", result="목공은 숲과 돌섬을 같은 환경으로 그린 지도를 수정했다. 살아 있는 나무를 고르는 일과 목재를 고르는 일은 달랐다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_ecology_sweden_forest_1" },
	{ id="q_ecology_sweden_forest_3", name="높은 자리의 눈", routeName="숲길에 남은 두 흔적", leadSource="스톡홀름 목공의 길 지도", difficulty=3, kind="discover_card", portId="stockholm", exploreSite="stockholm_skerries", cardId="zoo_sea_eagle", amount=1, strand="history", summary="스케리 군도에서 흰꼬리수리 관찰 기록 비교", story="길을 돌리자는 이야기에 뱃사공은 큰 새가 앉는 자리도 알려 달라고 한다. 흰꼬리수리 기록을 검토하며 숲과 연안을 연결하는 생태 지도를 완성하자.", result="두 사람은 나무를 심을 곳과 배가 지나갈 곳을 따로 표시했다. 사냥 성과를 자랑하는 대신 관찰로 알게 된 것과 아직 모르는 것을 남겼다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_ecology_sweden_forest_2" },
	{ id="q_ecology_canton_tea_ecology_1", name="등성이의 잎", routeName="차밭의 접힌 지도", leadSource="광저우 재배인의 현장 편지", difficulty=1, kind="discover_card", portId="canton", exploreSite="canton_tea", cardId="bot_tea_plant", amount=1, strand="history", summary="광저우 차밭의 차나무 조사", story="찻잎을 받는 상인이 언덕 아래와 위의 잎을 한 가격에 사려 한다. 재배인 린은 이름이 같아도 자란 자리의 차이를 설명하고 싶다. 차나무의 표본 기록부터 확인하자.", result="린은 잎의 이름과 자란 자리를 나누어 적었다. 이름이 같은 것만으로 품질이 늘 같다고 말하지 않기로 했다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 },
	{ id="q_ecology_canton_tea_ecology_2", name="바구니의 빈 살", routeName="차밭의 접힌 지도", leadSource="광저우 재배인의 현장 편지", difficulty=2, kind="discover_card", portId="canton", exploreSite="canton_tea", cardId="bot_bamboo", amount=1, strand="history", summary="차밭 언덕에서 대나무의 구조 비교", story="찻잎 바구니의 살이 자꾸 빠진다는 편지가 도착한다. 대나무의 줄기와 마디를 알아보고 차나무 가지와 같은 방식으로 재료를 고르지 않도록 기록하자.", result="재배인과 바구니 장인은 대나무의 구조를 따로 기록했다. 어떤 재료가 실제 작업에 맞는지는 다음 제작 장부에서 확인할 일이다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_ecology_canton_tea_ecology_1" },
	{ id="q_ecology_canton_tea_ecology_3", name="숲에서 온 소리", routeName="차밭의 접힌 지도", leadSource="광저우 재배인의 현장 편지", difficulty=3, kind="discover_card", portId="canton", exploreSite="canton_tea", cardId="zoo_macaque", amount=1, strand="history", summary="차밭 주변의 붉은 원숭이 기록 조사", story="재배인은 숲 쪽에서 들리는 소리가 모두 밭을 망치는 짐승이라고 생각했다. 원숭이의 무리 생활과 숲의 기록을 검토해 소리와 피해를 구분하자.", result="지도에는 차밭과 숲, 사람이 쓰는 길이 분리되었다. 린은 보지 못한 피해의 이름을 장부에 미리 쓰지 않기로 했다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_ecology_canton_tea_ecology_2" },
	{ id="q_ecology_seville_grove_1", name="껍질을 읽는 사람", routeName="숲과 바위 사이의 길", leadSource="세비야 짐꾼의 남쪽 길 기록", difficulty=1, kind="discover_card", portId="seville", exploreSite="seville_groves", cardId="bot_cork_oak", amount=1, strand="history", summary="과달키비르 숲에서 코르크나무 기록 조사", story="짐꾼 마테오는 아버지가 쓰던 코르크 조각을 보여 준다. 남쪽 길에 나는 나무를 전부 같은 재료로 적자는 주문을 받았지만 껍질과 나무의 특징을 먼저 구별하고 싶다.", result="마테오는 나무의 이름과 쓰임을 따로 표시했다. 숲에 있는 것 모두가 같은 재료가 되지는 않는다는 점을 기록했다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 },
	{ id="q_ecology_seville_grove_2", name="바위 위의 작은 그림자", routeName="숲과 바위 사이의 길", leadSource="세비야 짐꾼의 남쪽 길 기록", difficulty=2, kind="discover_card", portId="seville", exploreSite="gibraltar_rock", cardId="zoo_barbary_ape", amount=1, strand="history", summary="남쪽 바위산에서 바버리 원숭이 기록 조사", story="바위 위에서 본 그림자를 큰 새라고 적은 장부가 있다. 꼬리가 거의 없는 바버리 원숭이의 생태 기록을 확인하고 먼 곳의 그림자를 함부로 분류하지 말자.", result="바위산의 원숭이 기록을 숲의 나무 기록과 분리했다. 마테오는 그림자의 크기만으로 동물 이름을 쓰지 않기로 했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_ecology_seville_grove_1" },
	{ id="q_ecology_seville_grove_3", name="그림자가 바뀐 시각", routeName="숲과 바위 사이의 길", leadSource="세비야 짐꾼의 남쪽 길 기록", difficulty=3, kind="discover_card", portId="seville", exploreSite="seville_alhambra", cardId="relic_sundial", amount=1, strand="history", summary="알함브라에서 해시계의 방향과 시각 기록 비교", story="같은 바위를 본 두 사람이 길이가 다른 그림자를 그렸다. 알함브라의 해시계 기록에서 그림자가 시각과 방향에 따라 바뀌는 까닭을 살피자.", result="서기는 동물 이름 대신 관찰 시각과 방향을 기록하는 새 칸을 만들었다. 두 짐꾼은 같은 길을 서로 다른 때에 걸었다는 사실을 설명할 수 있었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_ecology_seville_grove_2" },
	{ id="q_ecology_malabar_water_1", name="물 위의 긴 장대", routeName="물길을 기억하는 사람", leadSource="코친 노 젓는 가족의 장부", difficulty=1, kind="discover_card", portId="cochin", exploreSite="cochin_nets", cardId="site_cochin_nets", amount=1, strand="history", summary="코친의 기존 어망 구조 조사", story="사공 데비의 가족은 그물이 닿는 물길을 젊은 일꾼에게 전하려 한다. 그물의 모양을 외우는 대신 코친 어망 구조와 배가 다니는 자리를 비교하자.", result="가족은 조업 장치가 놓이는 곳과 노를 젓는 통로를 다른 표시로 적었다. 관찰 자체를 실제 어획이라고 세지 않았다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 },
	{ id="q_ecology_malabar_water_2", name="떠 있는 잎의 자리", routeName="물길을 기억하는 사람", leadSource="코친 노 젓는 가족의 장부", difficulty=2, kind="discover_card", portId="cochin", exploreSite="cochin_backwaters", cardId="bot_lotus", amount=1, strand="history", summary="케랄라 수로에서 연꽃 자료 조사", story="물 위에 잎이 보이는 구간은 모두 얕다는 말이 돈다. 연꽃 기록에서 줄기와 뿌리의 환경을 확인하며 물의 깊이를 단순히 잎으로 판단하지 말자.", result="데비는 수생 식물이 있는 곳을 표시하되 깊이를 재지 않은 구역에는 수치를 쓰지 않았다. 다음 물길 기록에 빈칸이 남았다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_ecology_malabar_water_1" },
	{ id="q_ecology_malabar_water_3", name="수로와 육지의 경계", routeName="물길을 기억하는 사람", leadSource="코친 노 젓는 가족의 장부", difficulty=3, kind="discover_card", portId="cochin", exploreSite="cochin_backwaters", cardId="zoo_indian_elephant", amount=1, strand="history", summary="케랄라 수로에서 인도코끼리 자료 비교", story="장부에는 풀을 헤치고 간 큰 동물의 이야기도 있었다. 인도코끼리의 육상 생활과 물가 이용에 관한 기록을 살피며 수로의 식물 기록과 비교하자.", result="물길과 육지 길이 다른 색으로 그려졌다. 데비는 가족의 길 기록이 어획량이나 사냥 결과를 대신하지 않는다는 말도 아랫줄에 적었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_ecology_malabar_water_2" },
	-- [버드나무 연속 연구] 16세기 현장 관찰 → 수도원 기록 비교 → 약방 검증 및 의학 보고.
	-- 기존 연구·퀘스트의 저장 키와 보상 구조를 그대로 사용한다.
	{ id = "q_willow_field", name = "강변의 버드나무", summary = "안트베르펜 강변에서 버드나무 표본을 채집", kind = "discover_card", cardId = "bot_willow",
		portId="antwerp",exploreSite="antwerp_willow_river",
		amount = 1, strand = "person", story = "물에 번진 장부로는 나무를 구분할 수 없었다. 강변에서 잎의 배열과 껍질을 보고, 약초원 기록에 남은 나무가 무엇인지 대조하자.",
		rewardCoins = 90, rewardFame = 4, rewardCareer = "adventure", rewardXp = 25 },
	{ id = "q_willow_notes", name = "수도원 약초원 기록", summary = "버드나무 표본을 비교해 기록", kind = "discover_card", cardId = "bot_willow_notes", after = "q_willow_field",
		portId="antwerp",exploreSite="antwerp_monastery_herbs",
		amount = 1, strand = "person", story = "수도원에서 표본을 말려 잎과 껍질을 나란히 놓았다. 기록 담당자는 물에 남은 한 글자만으로 약용 효과까지 옮기려 했다. 무엇을 실제로 본 건지부터 다시 적자.",
		rewardCoins = 140, rewardFame = 7, rewardCareer = "adventure", rewardXp = 40 },
	{ id = "q_willow_medicine", name = "약방의 의학 검증", summary = "버드나무 껍질 의학 연구 기록을 확보", kind = "discover_card", cardId = "med_willow_bark", after = "q_willow_notes",
		portId="antwerp",exploreSite="antwerp_apothecary",
		amount = 1, strand = "person", story = "약방 주인이 오래된 기록과 문의자의 말을 한 장에 쓰려 했다. 의학에 밝은 동료나 실제 보고한 약초원 지식과 대조해, 전통 기록과 확인된 효과 사이에 선을 긋자.",
		result="약방 주인은 확인하지 못한 문장을 작은 글씨로 남기고, 버드나무의 관찰 기록과 분리해 묶었다.",
		rewardCoins = 450, rewardFame = 20, rewardCareer = "adventure", rewardXp = 90 },
	{ id = "q_lost_chart_house", name = "재 아래 집의 서재", kind = "discover_card", portId = "naples", exploreSite = "pompeii_ruins",
		cardId = "site_pompeii", discoveryClue = {cardId="min_vesuvius",siteId="vesuvius_slopes"}, storyEventAfter="lc_3", fieldGuard="boss_g16", fieldBossRoom="pompeii_ash_archive",
		summary="잃어버린 해도 · 폼페이 발굴지의 서재를 확인", story="비탈에서 주운 돌과 같은 색 재가 서재 입구에 흩어져 있었다. 화산재 거상이 발굴대장을 가로막고 있다. 배보다 먼저 세 조각의 주인이 누구였는지 묻고 싶어졌다.",
		problem="화산재 거상이 지도 조각이 나온 집 서재의 기록을 막는다.", result="발굴대장과 벽화를 대조한다. 조각이 나온 집을 발굴 책임자 앞에서 가리킬 수 있게 된다.",
		speaker="발굴 책임자", strand="history", amount=1, rewardCoins=0, rewardFame=0, rewardXp=0 },
	-- Great Fire is historical context; these two small follow-up commissions
	-- are fictional player participation and do not change the event outcome.
	{ id = "q_great_fire_timber_london", name = "재건 장부의 빈칸", kind = "deliver", portId = "london", goodId = "timber",
		historyChoice = {eventId="great_fire",index=2}, strand="history", amount=6,
		summary="런던에 작업용 목재 6개 납품",
		story="템스 강가의 가상 인물, 장부 담당 엘리자베스가 붉은 밀랍이 묻은 인수표를 내민다. ‘지금 필요한 건 집을 예전처럼 짓자는 약속이 아니에요. 작업대와 임시 지지대를 만들 목재부터 실제로 받아야 해요.’",
		result="목재 여섯 묶음이 장부에 올랐다. 엘리자베스는 ‘임시 작업용’이라고 분명히 적고, 모자란 철제 작업 도구의 새 인수표를 건넸다.",
		speaker="엘리자베스", speakerRole="재건 장부 담당", rewardCoins=240, rewardFame=6, rewardCareer="trade", rewardXp=45 },
	{ id = "q_great_fire_iron_london", name = "수리공의 마지막 인수표", kind = "deliver", portId = "london", goodId = "iron",
		historyChoice = {eventId="great_fire",index=2}, after="q_great_fire_timber_london", strand="history", amount=4,
		summary="런던에 작업용 철 4개 납품",
		story="임시 작업대 곁의 수리공 토머스는 종이에 필요한 철물과 이미 받은 목재를 따로 적었다. ‘명단을 합쳐서는 누가 무엇을 받았는지 알 수 없어요. 이번 화물은 철 네 꾸러미면 됩니다.’",
		result="토머스는 철 네 꾸러미를 받아 두 번째 인수표에 서명했다. 엘리자베스는 두 장을 한 묶음으로 보관하고, 실제 재건이 끝났다는 말 대신 오늘 공급한 물품만 남겼다.",
		speaker="토머스", speakerRole="수리공", rewardCoins=320, rewardFame=8, rewardCareer="trade", rewardXp=50 },
	{ id = "q_first_trade", name = "첫 납품", summary = "양모 5개를 암스테르담에 납품", kind = "deliver",
		goodId = "wool", portId = "amsterdam", amount = 5, rewardCoins = 150, rewardFame = 5, rewardCareer = "trade", rewardXp = 40 },
	{ id = "q_spices", name = "향신료 주문", summary = "향신료 5개를 런던에 납품", kind = "deliver",
		goodId = "spice", portId = "london", amount = 5, rewardCoins = 400, rewardFame = 10, rewardCareer = "trade", rewardXp = 60 },
	{ id = "q_coal_run", name = "석탄 수송", summary = "석탄 10개를 루앙에 납품", kind = "deliver",
		goodId = "coal", portId = "rouen", amount = 10, rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_first_discovery", name = "첫 발견", summary = "도감 카드 1장 발견", kind = "discover",
		amount = 1, rewardCoins = 100, rewardFame = 5, rewardCareer = "adventure", rewardXp = 40 },
	{ id = "q_naturalist", name = "박물학자", summary = "도감 카드 5장 발견", kind = "discover",
		amount = 5, rewardCoins = 400, rewardFame = 20, rewardCareer = "adventure", rewardXp = 100 },
	{ id = "q_collector", name = "수집가", summary = "도감 카드 12장 발견", kind = "discover",
		amount = 12, rewardCoins = 1500, rewardFame = 60, rewardCareer = "adventure", rewardXp = 250 },
	{ id = "q_pirate_hunt", name = "사략선 사냥", summary = "해전에서 3번 승리", kind = "win",
		amount = 3, rewardCoins = 500, rewardFame = 15, rewardCareer = "battle", rewardXp = 120, rewardCardId = "geo_pirate_waters" },
	{ id = "q_grand_tour", name = "북해 순회", summary = "서로 다른 항구 6곳 방문", kind = "visit",
		amount = 6, rewardCoins = 600, rewardFame = 20, rewardCareer = "adventure", rewardXp = 100 },
	{ id = "q_steam_dawn", name = "증기의 새벽", summary = "증기 펌프 연구 완료", kind = "research",
		techId = "steam_pump", amount = 1, rewardCoins = 500, rewardFame = 30, rewardCareer = "adventure", rewardXp = 120 },
	{ id = "q_steam_ship", name = "첫 증기선", summary = "외륜 증기선 연구 완료", kind = "research",
		techId = "steam_paddle", amount = 1, rewardCoins = 1500, rewardFame = 60, rewardCareer = "battle", rewardXp = 200 },
	{ id = "q_amber_road", name = "호박 길", summary = "호박 5개를 런던에 납품", kind = "deliver",
		goodId = "amber", portId = "london", amount = 5, rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_grand_tour_2", name = "유럽 일주", summary = "서로 다른 항구 10곳 방문", kind = "visit",
		amount = 10, rewardCoins = 1500, rewardFame = 50, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_scholar_circle", name = "학자들의 모임", summary = "도감 카드 20장 발견", kind = "discover",
		amount = 20, rewardCoins = 3000, rewardFame = 100, rewardCareer = "adventure", rewardXp = 400 },
	{ id = "q_sea_wolf", name = "바다의 늑대", summary = "해전에서 10번 승리", kind = "win",
		amount = 10, rewardCoins = 2000, rewardFame = 60, rewardCareer = "battle", rewardXp = 300, rewardCardId = "relic_ship_log" },
	{ id = "q_mediterranean", name = "지중해 순항", summary = "서로 다른 항구 15곳 방문", kind = "visit",
		amount = 15, rewardCoins = 2500, rewardFame = 80, rewardCareer = "adventure", rewardXp = 300 },
	{ id = "q_silk_road", name = "비단 교역", summary = "비단 5개를 런던에 납품", kind = "deliver", goodId = "silk", portId = "london",
		amount = 5, rewardCoins = 1400, rewardFame = 30, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_whale_lamps", name = "고래기름 납품", summary = "고래기름 8개를 런던에 납품", kind = "deliver", goodId = "whale_oil", portId = "london", amount = 8, rewardCoins = 1100, rewardFame = 25, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_porcelain_hamburg", name = "도자기 주문", summary = "도자기 4개를 함부르크에 납품", kind = "deliver", goodId = "porcelain", portId = "hamburg", amount = 4, rewardCoins = 1800, rewardFame = 40, rewardCareer = "trade", rewardXp = 200 },
	{ id = "q_tin_venice", name = "주석 수출", summary = "주석 10개를 베네치아에 납품", kind = "deliver", goodId = "tin", portId = "venice", amount = 10, rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_coffee_stockholm", name = "북쪽의 커피", summary = "커피 6개를 스톡홀름에 납품", kind = "deliver", goodId = "coffee", portId = "stockholm", amount = 6, rewardCoins = 1300, rewardFame = 28, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_logwood_amsterdam", name = "염료 목재 상회", summary = "로그우드 8개를 암스테르담에 납품", kind = "deliver", goodId = "logwood", portId = "amsterdam", amount = 8, rewardCoins = 1200, rewardFame = 26, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_linen_seville", name = "돛과 셔츠", summary = "리넨 10개를 세비야에 납품", kind = "deliver", goodId = "linen", portId = "seville", amount = 10, rewardCoins = 800, rewardFame = 18, rewardCareer = "trade", rewardXp = 110 },
	{ id = "q_field_botany", name = "약초 도감", summary = "식물 카드 6장 발견", kind = "field", fieldId = "Botany", amount = 6, rewardCoins = 900, rewardFame = 30, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_field_zoology", name = "북해의 동물들", summary = "동물 카드 6장 발견", kind = "field", fieldId = "Zoology", amount = 6, rewardCoins = 900, rewardFame = 30, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_field_site", name = "유적 순례", summary = "유적 카드 5장 발견", kind = "field", fieldId = "Site", amount = 5, rewardCoins = 1400, rewardFame = 45, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_field_geo", name = "바다의 지도", summary = "지리 카드 5장 발견", kind = "field", fieldId = "Geography", amount = 5, rewardCoins = 1000, rewardFame = 32, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "q_field_myth", name = "전설을 쫓아서", summary = "신화 카드 4장 발견", kind = "field", fieldId = "Myth", amount = 4, rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 180 },
	{ id = "q_field_mystery", name = "풀리지 않는 이야기", summary = "미스터리 카드 5장 발견", kind = "field", fieldId = "Mystery", amount = 5, rewardCoins = 1500, rewardFame = 45, rewardCareer = "adventure", rewardXp = 200, strand = "person", story = "기록은 남았는데 답이 없는 이야기가 있다. 사실과 소문을 가려 한 줄씩 적어 보자." },
	{ id = "q_field_lost", name = "지도의 빈 곳을 찾아서", summary = "잃어버린 대륙 카드 6장 발견", kind = "field", fieldId = "Lost", amount = 6, rewardCoins = 2500, rewardFame = 70, rewardCareer = "adventure", rewardXp = 260, strand = "person", story = "옛 지도의 가장자리에는 아직 아무도 가 보지 못한 땅이 그려져 있다. 그 땅들의 이야기를 하나씩 모아 보자." },
	{ id = "q_chr_any", name = "역사의 증인", summary = "역사의 현장 3곳 목격", kind = "chronicle", amount = 3, rewardCoins = 800, rewardFame = 25, rewardCareer = "adventure", rewardXp = 120, strand = "history", story = "증인들의 말이 서로 달라도 먼저 사건이 일어난 장소와 날짜를 적자. 세 곳의 현장 기록을 모아 소문과 확인한 사실을 나눈다." },
	{ id = "q_chr_astronomy", name = "하늘의 사건을 기록하다", summary = "천문학 사건 현장 2곳 목격", kind = "chronicle", disc = "astronomy", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "밤하늘의 변화가 항해사와 학자의 계산을 바꾼 순간을 두 차례 기록한다. 예측보다 관측의 시각과 장소를 먼저 남기자." },
	{ id = "q_chr_medicine", name = "역병과 치료의 현장", summary = "의학 사건 현장 2곳 목격", kind = "chronicle", disc = "medicine", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "병을 두려워하던 사람들과 치료를 연구하던 사람의 기록을 비교한다. 두 의학 사건의 확인된 사실과 당시의 추측을 나눈다." },
	{ id = "q_chr_geography", name = "새 바다가 열린 날", summary = "지리 사건 현장 2곳 목격", kind = "chronicle", disc = "geography", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "지도의 빈자리가 새 관찰로 채워질 때는 누구의 기록인지가 중요하다. 두 지리 사건의 현장과 지식이 바뀐 이유를 기록한다." },
	{ id = "q_chr_navigation", name = "항해술이 바뀐 순간", summary = "항해술 사건 현장 2곳 목격", kind = "chronicle", disc = "navigation", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "배를 모는 기술이 달라질 때 실제 항해에서 무엇이 달라졌는지 관찰한다. 두 항해술 사건의 증언을 일지에 남긴다." },
	{ id = "q_chr_commerce", name = "시장이 뒤집힌 날", summary = "상업 사건 현장 2곳 목격", kind = "chronicle", disc = "commerce", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "새 거래가 항구의 저울과 장부를 어떻게 바꾸었는지 두 상업 사건에서 확인한다. 소문과 실제 거래의 조건을 나누자." },
	{ id = "q_chr_history", name = "전쟁과 정치의 현장", summary = "역사 사건 현장 4곳 목격", kind = "chronicle", disc = "history", amount = 4, rewardCoins = 1100, rewardFame = 32, rewardCareer = "adventure", rewardXp = 150, strand = "history", story = "전쟁과 정치가 바꾼 네 현장을 방문하고, 같은 사건의 서로 다른 기록을 살핀다. 누가 말했는지와 확인한 결과를 구분한다." },
	{ id = "q_chr_architecture", name = "무너지고 다시 선 도시", summary = "건축 사건 현장 2곳 목격", kind = "chronicle", disc = "architecture", amount = 2, rewardCoins = 900, rewardFame = 28, rewardCareer = "adventure", rewardXp = 130, strand = "history", story = "건축물이 무너지거나 새로 세워진 두 사건을 기록한다. 원래 구조와 바뀐 도시의 모습을 따로 남겨 다음 사람에게 전하자." },
	{ id = "q_chr_10", name = "연대기 수집가", summary = "역사의 현장 10곳 목격", kind = "chronicle", amount = 10, rewardCoins = 3500, rewardFame = 90, rewardCareer = "adventure", rewardXp = 400, strand = "history", story = "열 곳의 사건 기록이 모이면 서로의 시간과 장소를 연결할 수 있다. 연대기에서 빠진 기록을 찾아 확인하지 못한 사실은 빈칸으로 둔다." },
	{ id = "q_chr_draft", name = "첫 논문 초안", summary = "논문 초안 1편 쓰기", kind = "chron_draft", amount = 1, rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 200, strand = "person", story = "관찰 노트가 쌓였다면 이제 글로 엮을 차례다. 본 것과 들은 것을 가려 논문 초안을 써 보자." },
	{ id = "q_chr_paper", name = "학회지에 이름을", summary = "논문 1편 출판", kind = "chron_paper", amount = 1, rewardCoins = 3000, rewardFame = 100, rewardCareer = "adventure", rewardXp = 400, strand = "person", after = "q_chr_draft", story = "학회에서 발표를 마친 연구가 인쇄되어 퍼진다. 학자로서 첫 걸음이다." },
	{ id = "q_collector_2", name = "대수집가", summary = "도감 카드 40장 발견", kind = "discover", amount = 40, rewardCoins = 6000, rewardFame = 150, rewardCareer = "adventure", rewardXp = 700 },
	{ id = "q_collector_3", name = "백과의 주인", summary = "도감 카드 80장 발견", kind = "discover", amount = 80, rewardCoins = 15000, rewardFame = 300, rewardCareer = "adventure", rewardXp = 1500 },
	{ id = "q_sea_wolf_2", name = "북해의 지배자", summary = "해전에서 20번 승리", kind = "win", amount = 20, rewardCoins = 4500, rewardFame = 100, rewardCareer = "battle", rewardXp = 500, rewardCardId = "nav_portolan" },
	-- [해상 연속 퀘스트] 해역별 함대전을 완수하면 이어서 열린다. 해역마다 이야기와 보상이 다르다.
	{ id = "q_war_europe", name = "지중해의 방패", summary = "지중해 해상 봉쇄전을 1번 완수", kind = "war_clear", regionId = "europe", amount = 1, rewardCoins = 1200, rewardFame = 20, rewardCareer = "battle", rewardXp = 300, story = "사략 함대가 항로를 막으면 상인들이 먼저 쓰러진다. 함대로 길을 열어 주면 항구가 숨을 쉰다." },
	{ id = "q_war_w_africa", name = "대서양 항로 감시", summary = "서아프리카 노예선단 차단을 1번 완수", kind = "war_clear", regionId = "w_africa", amount = 1, after = "q_war_europe", rewardCoins = 2000, rewardFame = 30, rewardCareer = "battle", rewardXp = 500, story = "대서양 섬들을 잇는 항로는 길고 외롭다. 이곳을 지키는 함대가 있어야 먼바다로 나갈 수 있다." },
	{ id = "q_war_new_world", name = "카리브의 파수꾼", summary = "카리브 보물선단 습격을 1번 완수", kind = "war_clear", regionId = "new_world", amount = 1, after = "q_war_w_africa", rewardCoins = 3500, rewardFame = 45, rewardCareer = "battle", rewardXp = 800, story = "은과 설탕이 오가는 카리브는 해적과 함대가 맞서는 바다다. 이기는 쪽이 항로를 얻는다." },
	{ id = "q_war_indian", name = "바람을 훔친 배", summary = "인도양 향신료 항로 수호를 1번 완수", kind = "war_clear", regionId = "indian", amount = 1, after = "q_war_new_world", rewardCoins = 5000, rewardFame = 60, rewardCareer = "battle", rewardXp = 1100, story = "후추를 실은 배가 늦자 길드는 선장을 의심한다. 창고 장부에는 출항 전 인수 기록이 있다. 캘리컷 후추밭 조사에서는 산지 기록만 확인할 수 있다. 실종선의 행방은 인도양 호송 작전을 마치고 돌아온 선단의 보고와 따로 대조하자." },
	{ id = "q_war_far_east", name = "해협의 질서", summary = "동남아 해협 수비전을 1번 완수", kind = "war_clear", regionId = "far_east", amount = 1, after = "q_war_indian", rewardCoins = 7500, rewardFame = 85, rewardCareer = "battle", rewardXp = 1700, story = "좁은 해협을 쥔 쪽이 동서 교역을 쥔다. 해적 연합을 꺾으면 항로가 열린다." },
	{ id = "q_war_pacific", name = "먼바다의 제독", summary = "태평양 원정 함대전을 1번 완수", kind = "war_clear", regionId = "pacific", amount = 1, after = "q_war_far_east", rewardCoins = 12000, rewardFame = 130, rewardCareer = "battle", rewardXp = 2600, story = "육지가 보이지 않는 바다에서 함대를 이끈다. 모든 해역의 함대전을 이긴 제독만 설 수 있는 자리다." },
	{ id = "q_sea_wolf_3", name = "전설의 제독", summary = "해전에서 40번 승리", kind = "win", amount = 40, rewardCoins = 10000, rewardFame = 200, rewardCareer = "battle", rewardXp = 1000 },
	{ id = "q_grand_tour_3", name = "북·서유럽 완전 일주", summary = "서로 다른 항구 18곳 방문", kind = "visit", amount = 18, rewardCoins = 3500, rewardFame = 100, rewardCareer = "adventure", rewardXp = 400 },
	-- 스토리 퀘스트: 동료 이야기 / 역사 참여 / 인물과 연구
	{ id = "cq_h_england", name = "바다가 내놓는 증거", summary = "도감 카드 8장 발견", kind = "discover", amount = 8, companionId = "h_england", minAffinity = 20, strand = "companion",
		story = "엘리너는 학회에서 돌려받은 원고의 여백을 손가락으로 가린다. 예전에는 남의 이름으로 자신의 관찰을 발표해야 했지만, 이번에는 자기 이름으로 기록을 내고 싶다. \"선장, 제 편을 들 필요는 없어요. 틀린 곳도 찾아낼 수 있게 발견 기록을 모아 주세요.\"",
		problem = "엘리너는 자신의 이름으로 연구를 발표할 근거가 부족하다.", cause = "과거의 관찰 기록이 다른 사람의 명성에 묻혔다.", result = "발견 기록이 독립적인 원고의 근거가 된다.",
		rewardCoins = 1000, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_netherlands", name = "독립 상사의 첫 이문", summary = "증권 거래 3번", kind = "stock", amount = 3, companionId = "h_netherlands", minAffinity = 20, strand = "companion",
		story = "얀은 견습 시절 장부를 베끼던 손으로 빈 거래 장부를 펼친다. 큰 길드의 이름이 없으면 계약 상대조차 만나기 어려웠고, 손실이 생길까 두려워 독립을 미뤄 왔다. \"이번에는 남의 도장이 아니라 제 판단으로 거래하겠소. 거래소에서 첫 기록을 함께 남겨 주시오.\"",
		problem = "얀의 독립 상사에는 직접 거래한 기록이 없다.", cause = "오랫동안 길드의 이름과 보증에 의존했다.", result = "증권 거래 기록으로 자기 판단의 첫 근거를 만든다.",
		rewardCoins = 1000, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_france", name = "깃발을 되찾는 설탕", summary = "설탕 8개를 루앙에 납품", kind = "deliver", goodId = "sugar", portId = "rouen", amount = 8, companionId = "h_france", minAffinity = 20, strand = "companion",
		story = "마리온은 낡은 가문의 깃발을 접어 설탕 견본 옆에 놓는다. 예전 영지의 빚 때문에 집안을 떠났지만, 문장을 다시 얻으려다 일하는 사람들까지 잃고 싶지는 않다. \"루앙의 설탕 주문을 먼저 지켜 주세요. 우리 가문의 자랑보다 저 창고의 일손이 먼저예요.\"",
		problem = "마리온은 영지의 빚을 갚을 거래 기반이 필요하다.", cause = "가문의 명예를 지키려다 거래와 일손을 잃었다.", result = "설탕 납품이 거래처의 신뢰를 되찾는 첫걸음이 된다.",
		rewardCoins = 1300, rewardFame = 40, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_ottoman", name = "끊긴 향기의 길", summary = "후추 6개를 이스탄불에 납품", kind = "deliver", goodId = "pepper", portId = "istanbul", amount = 6, companionId = "h_ottoman", minAffinity = 20, strand = "companion",
		story = "레일라는 어머니가 쓰던 후추 저울의 접시를 닦는다. 가게를 물려받던 날 외상 장부가 더 두꺼웠고, 빈 선반을 이웃에게 보이는 일이 부끄러웠다. \"이스탄불에 후추를 들여와 주세요. 이번에는 오래된 단골에게 떳떳하게 무게를 달고 싶어요.\"",
		problem = "레일라가 물려받은 향신료 가게에 후추가 부족하다.", cause = "외상 부담과 공급 부족으로 거래를 이어가기 어려웠다.", result = "후추 납품으로 가게의 거래를 재개할 발판을 마련한다.",
		rewardCoins = 1300, rewardFame = 40, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_swahili", name = "바람의 이름을 찾아서", summary = "서로 다른 항구 8곳 방문", kind = "visit", amount = 8, companionId = "h_swahili", minAffinity = 20, strand = "companion",
		story = "아민은 바람의 방향을 적은 낡은 표를 펼친다. 어릴 적 어른들의 항해법을 외웠지만, 자기 판단이 틀릴까 두려워 한 항로만 고집했다. \"항구마다 바람을 읽는 말이 다르오. 여러 부두를 돌아 내가 아는 것과 모르는 것을 구별해 보겠소.\"",
		problem = "아민의 항해 경험이 익숙한 항로에 치우쳐 있다.", cause = "실수를 두려워해 다른 항구의 지식을 배우지 못했다.", result = "새 항구 방문 기록으로 계절풍 지식을 넓힌다.",
		rewardCoins = 1000, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_malabar", name = "제값을 받는 길", summary = "후추 8개를 암스테르담에 납품", kind = "deliver", goodId = "pepper", portId = "amsterdam", amount = 8, companionId = "h_malabar", minAffinity = 20, strand = "companion",
		story = "라마는 후추 자루에 묶였던 농가의 낡은 표식을 꺼낸다. 어린 시절 풍작에도 중간 상인의 가격만 받아들여야 했던 기억이 남아 있다. \"암스테르담까지 직접 납품해 보세. 우리 손에서 자란 후추가 어느 시장에 닿는지부터 알아야 하네.\"",
		problem = "라마의 농가는 먼 시장의 거래 정보를 얻기 어렵다.", cause = "중간 거래에 의존해 후추의 유통 경로를 알기 힘들었다.", result = "직접 납품 기록이 다음 가격 협상의 근거가 된다.",
		rewardCoins = 1300, rewardFame = 40, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_japan", name = "바다 너머의 책장", summary = "식물 카드 3장 발견", kind = "field", fieldId = "Botany", amount = 3, companionId = "h_japan", minAffinity = 20, strand = "companion",
		story = "하루카는 집안 서재에서 베껴 온 약초 그림을 꺼낸다. 익숙한 식물의 이름은 줄줄 외웠지만 낯선 잎 앞에서는 틀릴까 두려워 책을 덮곤 했다. \"바다 건너 식물 기록을 찾아 주세요. 이름을 모른다는 것도 책에 적어도 되겠지요?\"",
		problem = "하루카의 식물 기록에는 낯선 지역의 관찰이 부족하다.", cause = "기존 서적의 이름에 의존하고 실수를 두려워했다.", result = "식물 카드가 새로운 비교 연구의 첫 장을 이룬다.",
		rewardCoins = 1000, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_new_spain", name = "마을로 돌아가는 은", summary = "은 5개를 세비야에 납품", kind = "deliver", goodId = "silver", portId = "seville", amount = 5, companionId = "h_new_spain", minAffinity = 20, strand = "companion",
		story = "페르난도는 마을 사람들의 이름이 적힌 종이를 은 견본 곁에 둔다. 은을 캐는 사람들의 몫이 장부에서 사라지는 모습을 보고도 어릴 때는 묻지 못했다. \"세비야까지 은을 보내 주시오. 적어도 이 은이 어디로 향하는지, 누구의 손에서 나왔는지는 잊지 맙시다.\"",
		problem = "페르난도는 은을 생산한 마을의 몫을 확인하고 싶다.", cause = "먼 시장과 생산지가 분리되어 거래 기록이 불투명했다.", result = "은 납품의 경로를 기록해 다음 협상의 근거를 남긴다.",
		rewardCoins = 1300, rewardFame = 40, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_h_portugal", name = "끊긴 일지의 다음 쪽", summary = "서로 다른 항구 12곳 방문", kind = "visit", amount = 12, companionId = "h_portugal", minAffinity = 20, strand = "companion",
		story = "이네스는 아버지의 항해 일지에서 끊긴 마지막 문장을 펼친다. 한때는 그가 남긴 길을 그대로 따라야만 약속을 지킬 수 있다고 믿었고, 다른 항구로 향하는 일도 두려웠다. \"선장, 여러 항구를 돌아 우리 시대의 항해를 적어 줘요. 아버지의 빈칸에 거짓말을 채우고 싶지는 않아요.\"",
		problem = "이네스는 끝나지 않은 아버지의 항해 기록에 얽매여 있다.", cause = "과거의 약속을 지키려다 자신의 항로를 선택하지 못했다.", result = "새 항구 방문 기록이 이네스 자신의 항해 일지를 만든다.",
		rewardCoins = 1300, rewardFame = 40, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "q_hist_1", name = "역사의 목격자", summary = "역사 사건 1번 겪기", kind = "history", amount = 1, strand = "history",
		story = "역사는 항구에서 먼저 들린다. 한 번이라도 큰 사건의 한복판에 서 보면, 바다 위의 일이 곧 세상의 일임을 알게 된다.",
		rewardCoins = 600, rewardFame = 25, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_hist_2", name = "시대의 증인", summary = "역사 사건 3번 겪기", kind = "history", amount = 3, strand = "history",
		story = "사건 하나는 소문이지만 셋이 모이면 시대가 된다. 당신의 선택이 훗날 연대기에 한 줄로 남는다.",
		rewardCoins = 1200, rewardFame = 45, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_hist_3", name = "연대기에 이름을", summary = "역사 사건 6번 겪기", kind = "history", amount = 6, strand = "history",
		story = "사람들은 사건을 기억하고, 선택한 사람을 기억한다. 당신의 배는 이제 역사의 현장을 지나는 배가 되었다.",
		rewardCoins = 2500, rewardFame = 80, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_hist_4", name = "시대를 건넌 선장", summary = "역사 사건 10번 겪기", kind = "history", amount = 10, strand = "history",
		story = "흔들리는 시대를 열 번 건넌 선장. 항구마다 당신의 이름을 아는 노인이 한 명씩은 있다.",
		rewardCoins = 5000, rewardFame = 150, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_person_1", name = "낯선 얼굴들", summary = "항구 인물 3명과 대화", kind = "people_talk", amount = 3, strand = "person",
		story = "한 도시를 이해하려면 장부보다 사람을 먼저 만나야 한다. 선술집 노인, 부두 아이, 약초 파는 여인. 모두 지도에 없는 이야기를 쥐고 있다.",
		rewardCoins = 500, rewardFame = 20, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_person_2", name = "믿을 만한 벗", summary = "인물 8명과 대화", kind = "people_talk", amount = 8, strand = "person",
		story = "몇 번의 대화가 신뢰가 되고, 신뢰가 학자의 서재 문을 연다. 사람을 얻는 자가 지식을 얻는다.",
		rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_person_3", name = "연구를 돕는 손", summary = "학회에서 연구 발표 1회", kind = "present", amount = 1, strand = "person",
		story = "인물들과 나눈 이야기는 발표문이 되고, 발표는 학회의 문을 두드린다. 당신이 모은 이야기가 연구가 된다.",
		rewardCoins = 1500, rewardFame = 50, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_person_4", name = "지식의 후원자", summary = "이해한 지식 10개", kind = "understand", amount = 10, strand = "person",
		story = "만난 학자들의 지식을 하나하나 이해해 나간다. 한 사람의 호기심이 항해의 목적이 되는 순간이다.",
		rewardCoins = 3000, rewardFame = 100, rewardCareer = "adventure", rewardXp = 150 },
	-- 동료 전용 퀘스트 (호감도가 쌓이면 나타난다)
	{ id = "cq_merian", name = "메리안의 스케치북", summary = "동물 카드 3장 발견", kind = "field", fieldId = "Zoology",
		amount = 3, companionId = "c_merian", minAffinity = 20, rewardCardId = "zoo_surinam_insects",
		problem = "곤충의 변태를 설명할 관찰 기록이 부족하다.", cause = "완성된 모습만으로는 성장 과정의 관계를 보여 주기 어렵다.", result = "동물 기록이 변태 연구의 비교 자료가 된다.",
		rewardCoins = 800, rewardFame = 30, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "cq_halley", name = "혜성의 귀환", summary = "천문 카드 3장 발견", kind = "field", fieldId = "Astronomy",
		amount = 3, companionId = "c_halley", minAffinity = 20, rewardCardId = "ast_halley_prediction",
		problem = "핼리의 혜성 예측을 비교할 천문 기록이 부족하다.", cause = "서로 다른 시대의 관측을 연결해야 한다.", result = "천문 카드가 예측을 검토할 자료가 된다.",
		rewardCoins = 900, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_leeuwenhoek", name = "렌즈와 빛", summary = "물리 카드 4장 발견", kind = "field", fieldId = "Physics",
		amount = 4, companionId = "c_leeuwenhoek", minAffinity = 20, rewardCardId = "phy_lens_grinding",
		problem = "레이우엔훅의 관찰을 전달할 물리적 설명이 부족하다.", cause = "정밀 렌즈의 관찰은 맨눈의 경험과 크게 다르다.", result = "물리 기록이 렌즈와 관찰 원리를 설명하는 근거가 된다.",
		rewardCoins = 900, rewardFame = 35, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "cq_linnaeus", name = "자연의 체계", summary = "식물 카드 4장 발견", kind = "field", fieldId = "Botany",
		amount = 4, companionId = "c_linnaeus", minAffinity = 20, rewardCardId = "bot_systema_naturae",
		problem = "린네의 분류 체계에는 비교할 식물 기록이 더 필요하다.", cause = "지역마다 이름과 관찰 기준이 달라 혼동이 생긴다.", result = "식물 카드가 분류 기준을 검토하는 자료가 된다.",
		rewardCoins = 1200, rewardFame = 45, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "cq_boyle", name = "공기 펌프 실험", summary = "유리 6개를 런던에 납품", kind = "deliver", goodId = "glass", portId = "london",
		amount = 6, companionId = "c_boyle", minAffinity = 20, rewardCardId = "che_air_pump",
		problem = "공기 펌프 실험에 필요한 유리가 모자란다.", cause = "실험 기구 제작에 필요한 재료 공급이 부족하다.", result = "유리 납품으로 실험 준비를 이어갈 수 있다.",
		rewardCoins = 1000, rewardFame = 35, rewardCareer = "trade", rewardXp = 150 },
	{ id = "cq_papin", name = "안전 밸브", summary = "증기 윈치 연구 완료", kind = "research", techId = "steam_winch",
		amount = 1, companionId = "c_papin", minAffinity = 20, rewardCardId = "phy_safety_valve",
		problem = "파팽은 증기 동력을 안전하게 이용할 연구 자료가 필요하다.", cause = "압력을 제어하지 못하면 기계의 활용이 어렵다.", result = "완료된 증기 윈치 연구가 안전 구상 검토의 근거가 된다.",
		rewardCoins = 1000, rewardFame = 40, rewardCareer = "adventure", rewardXp = 170 },
	-- 동료 전용 2단계 (호감도 50 이상)
	{ id = "cq2_merian", name = "열대의 변태 기록", summary = "동물 카드 8장 발견", kind = "field", fieldId = "Zoology",
		amount = 8, companionId = "c_merian", minAffinity = 50, after = "cq_merian",
		problem = "메리안의 변태 기록을 넓은 생태 자료와 비교할 필요가 있다.", cause = "개별 곤충의 성장만으로 환경과의 관계를 설명하기 어렵다.", result = "동물 기록이 서로 다른 생태와 성장 과정을 비교할 자료가 된다.",
		rewardCoins = 2500, rewardFame = 70, rewardCareer = "adventure", rewardXp = 400 },
	{ id = "cq2_halley", name = "별 지도 완성", summary = "천문 카드 8장 발견", kind = "field", fieldId = "Astronomy",
		amount = 8, companionId = "c_halley", minAffinity = 50, after = "cq_halley",
		problem = "핼리는 여러 관측을 함께 검토할 추가 천문 자료가 필요하다.", cause = "한 시대와 한 지역의 관측만으로는 비교 범위가 좁다.", result = "새 천문 카드가 후속 별 지도 연구 자료가 된다.",
		rewardCoins = 2600, rewardFame = 75, rewardCareer = "adventure", rewardXp = 420 },
	{ id = "cq2_leeuwenhoek", name = "작은 세계", summary = "물리 카드 8장 발견", kind = "field", fieldId = "Physics",
		amount = 8, companionId = "c_leeuwenhoek", minAffinity = 50, after = "cq_leeuwenhoek",
		problem = "작은 세계의 관찰을 검토할 물리 지식이 더 필요하다.", cause = "관찰 결과와 관찰 방법을 함께 설명해야 재검토할 수 있다.", result = "새 물리 기록이 관찰법을 비교할 자료를 보완한다.",
		rewardCoins = 2600, rewardFame = 75, rewardCareer = "adventure", rewardXp = 420 },
	{ id = "cq2_linnaeus", name = "식물 대탐사", summary = "식물 카드 8장 발견", kind = "field", fieldId = "Botany",
		amount = 8, companionId = "c_linnaeus", minAffinity = 50, after = "cq_linnaeus",
		problem = "린네의 분류를 더 다양한 식물에 대조할 필요가 있다.", cause = "한정된 기록에서 만든 기준을 일반화할 위험이 있다.", result = "추가 식물 카드가 분류의 적용 범위를 검토할 자료가 된다.",
		rewardCoins = 3000, rewardFame = 85, rewardCareer = "adventure", rewardXp = 480 },
	{ id = "cq2_boyle", name = "항해자의 호위", summary = "해전에서 10번 승리", kind = "win",
		amount = 10, companionId = "c_boyle", minAffinity = 50, after = "cq_boyle",
		problem = "보일의 연구 재료는 위험한 해상 운송에 의존한다.", cause = "실험실은 항해자의 위험을 직접 겪지 않기 쉽다.", result = "해전 승리 기록이 항해 안전을 위한 노력의 근거가 된다.",
		rewardCoins = 2800, rewardFame = 80, rewardCareer = "battle", rewardXp = 450 },
	{ id = "cq2_papin", name = "증기 항로 개척", summary = "서로 다른 항구 25곳 방문", kind = "visit",
		amount = 25, companionId = "c_papin", minAffinity = 50, after = "cq_papin",
		problem = "파팽의 증기 기술 구상에는 항구의 실제 이용 조건이 부족하다.", cause = "기계 연구만으로는 부두와 보급 환경을 알 수 없다.", result = "항구 방문 기록이 증기 항로 구상의 조사 자료가 된다.",
		rewardCoins = 3000, rewardFame = 85, rewardCareer = "adventure", rewardXp = 480 },
	{ id = "q_cod_bergen", name = "대구 납품", summary = "생선 12개를 베르겐에 납품", kind = "deliver", goodId = "fish", portId = "bergen", amount = 12, rewardCoins = 700, rewardFame = 15, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_linen_antwerp", name = "플랑드르 리넨", summary = "리넨 8개를 런던에 납품", kind = "deliver", goodId = "linen", portId = "london", amount = 8, rewardCoins = 800, rewardFame = 18, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_wine_london", name = "포도주 주문", summary = "포도주 10개를 런던에 납품", kind = "deliver", goodId = "wine", portId = "london", amount = 10, rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_timber_edinburgh", name = "목재 수송", summary = "목재 12개를 에든버러에 납품", kind = "deliver", goodId = "timber", portId = "edinburgh", amount = 12, rewardCoins = 700, rewardFame = 15, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_beer_copenhagen", name = "맥주 축제", summary = "맥주 10개를 코펜하겐에 납품", kind = "deliver", goodId = "beer", portId = "copenhagen", amount = 10, rewardCoins = 600, rewardFame = 12, rewardCareer = "trade", rewardXp = 80 },
	{ id = "q_olive_london", name = "지중해의 기름", summary = "올리브유 8개를 런던에 납품", kind = "deliver", goodId = "olive_oil", portId = "london", amount = 8, rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_silk_istanbul", name = "동방 비단", summary = "비단 5개를 암스테르담에 납품", kind = "deliver", goodId = "silk", portId = "amsterdam", amount = 5, rewardCoins = 1800, rewardFame = 40, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_amber_riga", name = "발트의 황금", summary = "호박 6개를 함부르크에 납품", kind = "deliver", goodId = "amber", portId = "hamburg", amount = 6, rewardCoins = 1300, rewardFame = 28, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_furs_petersburg", name = "북쪽의 모피", summary = "모피 6개를 베네치아에 납품", kind = "deliver", goodId = "fur", portId = "venice", amount = 6, rewardCoins = 1600, rewardFame = 32, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_wine_porto", name = "항해용 포도주", summary = "와인 10개를 런던에 납품", kind = "deliver", goodId = "wine", portId = "london", amount = 10, rewardCoins = 1000, rewardFame = 22, rewardCareer = "trade", rewardXp = 110 },
	{ id = "q_sugar_cadiz", name = "신대륙의 설탕", summary = "설탕 8개를 암스테르담에 납품", kind = "deliver", goodId = "sugar", portId = "amsterdam", amount = 8, rewardCoins = 1100, rewardFame = 24, rewardCareer = "trade", rewardXp = 110 },
	{ id = "q_salt_lubeck", name = "소금 길", summary = "소금 12개를 뤼베크에 납품", kind = "deliver", goodId = "salt", portId = "lubeck", amount = 12, rewardCoins = 700, rewardFame = 14, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_logwood_oslo", name = "북쪽의 염료", summary = "로그우드 6개를 오슬로에 납품", kind = "deliver", goodId = "logwood", portId = "oslo", amount = 6, rewardCoins = 1000, rewardFame = 22, rewardCareer = "trade", rewardXp = 110 },
	{ id = "q_med_tour", name = "지중해 대순항", summary = "서로 다른 항구 25곳 방문", kind = "visit", amount = 25, rewardCoins = 5000, rewardFame = 90, rewardCareer = "adventure", rewardXp = 420 },
	{ id = "q_world_tour", name = "유럽의 모든 항구", summary = "서로 다른 항구 40곳 방문", kind = "visit", amount = 40, rewardCoins = 9000, rewardFame = 160, rewardCareer = "adventure", rewardXp = 700 },
	{ id = "q_marble_london", name = "하얀 돌", summary = "대리석 6개를 런던에 납품", kind = "deliver", goodId = "marble", portId = "london", amount = 6, rewardCoins = 1200, rewardFame = 26, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_coral_venice", name = "붉은 보석", summary = "산호 5개를 베네치아에 납품", kind = "deliver", goodId = "coral", portId = "venice", amount = 5, rewardCoins = 1500, rewardFame = 30, rewardCareer = "trade", rewardXp = 130 },
	{ id = "q_saffron_london", name = "황금빛 향", summary = "사프란 4개를 런던에 납품", kind = "deliver", goodId = "saffron", portId = "london", amount = 4, rewardCoins = 1700, rewardFame = 34, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_carpet_amsterdam", name = "동방의 융단", summary = "융단 6개를 암스테르담에 납품", kind = "deliver", goodId = "carpet", portId = "amsterdam", amount = 6, rewardCoins = 1400, rewardFame = 28, rewardCareer = "trade", rewardXp = 130 },
	{ id = "q_incense_seville", name = "성당의 향", summary = "유향 6개를 세비야에 납품", kind = "deliver", goodId = "incense", portId = "seville", amount = 6, rewardCoins = 1300, rewardFame = 26, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_dates_hamburg", name = "사막의 단맛", summary = "대추야자 10개를 함부르크에 납품", kind = "deliver", goodId = "dates", portId = "hamburg", amount = 10, rewardCoins = 800, rewardFame = 16, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_raisins_bergen", name = "북쪽의 건포도", summary = "건포도 10개를 베르겐에 납품", kind = "deliver", goodId = "raisins", portId = "bergen", amount = 10, rewardCoins = 850, rewardFame = 16, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_cotton_rouen", name = "가벼운 천", summary = "면화 12개를 루앙에 납품", kind = "deliver", goodId = "cotton", portId = "rouen", amount = 12, rewardCoins = 800, rewardFame = 16, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_leather_amsterdam", name = "질긴 가죽", summary = "가죽 10개를 암스테르담에 납품", kind = "deliver", goodId = "leather", portId = "amsterdam", amount = 10, rewardCoins = 900, rewardFame = 18, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_pepper_hamburg", name = "검은 황금", summary = "후추 6개를 함부르크에 납품", kind = "deliver", goodId = "pepper", portId = "hamburg", amount = 6, rewardCoins = 1400, rewardFame = 28, rewardCareer = "trade", rewardXp = 130 },
	{ id = "q_gold_london", name = "황금 해안의 금", summary = "금가루 4개를 런던에 납품", kind = "deliver", goodId = "gold", portId = "london", amount = 4, rewardCoins = 2600, rewardFame = 50, rewardCareer = "trade", rewardXp = 200 },
	{ id = "q_palmoil_hamburg", name = "기름의 길", summary = "야자유 10개를 함부르크에 납품", kind = "deliver", goodId = "palm_oil", portId = "hamburg", amount = 10, rewardCoins = 900, rewardFame = 18, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_gum_amsterdam", name = "아라비아 고무", summary = "아라비아 고무 8개를 암스테르담에 납품", kind = "deliver", goodId = "gum_arabic", portId = "amsterdam", amount = 8, rewardCoins = 1000, rewardFame = 20, rewardCareer = "trade", rewardXp = 110 },
	{ id = "q_ebony_london", name = "검은 목재", summary = "흑단 6개를 런던에 납품", kind = "deliver", goodId = "ebony", portId = "london", amount = 6, rewardCoins = 1300, rewardFame = 26, rewardCareer = "trade", rewardXp = 120 },
	{ id = "q_feathers_venice", name = "귀부인의 깃털", summary = "타조 깃털 6개를 베네치아에 납품", kind = "deliver", goodId = "feathers", portId = "venice", amount = 6, rewardCoins = 1500, rewardFame = 30, rewardCareer = "trade", rewardXp = 130 },
	{ id = "q_ivory_amsterdam", name = "하얀 금", summary = "상아 5개를 암스테르담에 납품", kind = "deliver", goodId = "ivory", portId = "amsterdam", amount = 5, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_west_africa_tour", name = "서아프리카 순항", summary = "서로 다른 항구 55곳 방문", kind = "visit", amount = 55, rewardCoins = 12000, rewardFame = 200, rewardCareer = "adventure", rewardXp = 800 },
	{ id = "q_cloves_london", name = "향신료 섬의 정향", summary = "정향 4개를 런던에 납품", kind = "deliver", goodId = "cloves", portId = "london", amount = 4, rewardCoins = 2800, rewardFame = 52, rewardCareer = "trade", rewardXp = 220 },
	{ id = "q_nutmeg_amsterdam", name = "귀한 씨앗", summary = "육두구 4개를 암스테르담에 납품", kind = "deliver", goodId = "nutmeg", portId = "amsterdam", amount = 4, rewardCoins = 2900, rewardFame = 54, rewardCareer = "trade", rewardXp = 230 },
	{ id = "q_cinnamon_venice", name = "실론의 계피", summary = "계피 6개를 베네치아에 납품", kind = "deliver", goodId = "cinnamon", portId = "venice", amount = 6, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_indigo_rouen", name = "푸른 염료", summary = "인디고 8개를 루앙에 납품", kind = "deliver", goodId = "indigo", portId = "rouen", amount = 8, rewardCoins = 1500, rewardFame = 30, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_gems_istanbul", name = "궁정의 보석", summary = "보석 3개를 이스탄불에 납품", kind = "deliver", goodId = "gems", portId = "istanbul", amount = 3, rewardCoins = 3500, rewardFame = 64, rewardCareer = "trade", rewardXp = 260 },
	{ id = "q_ambergris_london", name = "바다의 향", summary = "용연향 2개를 런던에 납품", kind = "deliver", goodId = "ambergris", portId = "london", amount = 2, rewardCoins = 3200, rewardFame = 60, rewardCareer = "trade", rewardXp = 240 },
	{ id = "q_rice_lisbon", name = "인도의 쌀", summary = "쌀 15개를 리스본에 납품", kind = "deliver", goodId = "rice", portId = "lisbon", amount = 15, rewardCoins = 800, rewardFame = 16, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_pepper_goa", name = "후추 항로", summary = "후추 8개를 암스테르담에 납품", kind = "deliver", goodId = "pepper", portId = "amsterdam", amount = 8, rewardCoins = 1900, rewardFame = 38, rewardCareer = "trade", rewardXp = 170 },
	{ id = "q_indian_tour", name = "인도양 대순항", summary = "서로 다른 항구 75곳 방문", kind = "visit", amount = 75, rewardCoins = 20000, rewardFame = 300, rewardCareer = "adventure", rewardXp = 1200 },
	{ id = "q_tea_london", name = "동방의 잎", summary = "차 12개를 런던에 납품", kind = "deliver", goodId = "tea", portId = "london", amount = 12, rewardCoins = 2200, rewardFame = 44, rewardCareer = "trade", rewardXp = 190 },
	{ id = "q_porcelain_amsterdam", name = "청화 자기", summary = "자기 8개를 암스테르담에 납품", kind = "deliver", goodId = "porcelain", portId = "amsterdam", amount = 8, rewardCoins = 2400, rewardFame = 46, rewardCareer = "trade", rewardXp = 200 },
	{ id = "q_silk_venice", name = "비단길 끝", summary = "비단 8개를 베네치아에 납품", kind = "deliver", goodId = "silk", portId = "venice", amount = 8, rewardCoins = 2500, rewardFame = 48, rewardCareer = "trade", rewardXp = 210 },
	{ id = "q_lacquer_london", name = "윤나는 상자", summary = "칠기 6개를 런던에 납품", kind = "deliver", goodId = "lacquer", portId = "london", amount = 6, rewardCoins = 2000, rewardFame = 40, rewardCareer = "trade", rewardXp = 180 },
	{ id = "q_copper_amsterdam", name = "일본의 구리", summary = "구리 12개를 암스테르담에 납품", kind = "deliver", goodId = "copper", portId = "amsterdam", amount = 12, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_jade_istanbul", name = "푸른 돌", summary = "옥 3개를 이스탄불에 납품", kind = "deliver", goodId = "jade", portId = "istanbul", amount = 3, rewardCoins = 3800, rewardFame = 70, rewardCareer = "trade", rewardXp = 280 },
	{ id = "q_ginseng_venice", name = "신비한 뿌리", summary = "인삼 4개를 베네치아에 납품", kind = "deliver", goodId = "ginseng", portId = "venice", amount = 4, rewardCoins = 3200, rewardFame = 60, rewardCareer = "trade", rewardXp = 240 },
	{ id = "q_sandalwood_seville", name = "향기나는 나무", summary = "백단향 6개를 세비야에 납품", kind = "deliver", goodId = "sandalwood", portId = "seville", amount = 6, rewardCoins = 2100, rewardFame = 42, rewardCareer = "trade", rewardXp = 180 },
	{ id = "q_camphor_antwerp", name = "장뇌의 길", summary = "장뇌 6개를 안트베르펜에 납품", kind = "deliver", goodId = "camphor", portId = "antwerp", amount = 6, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_east_asia_tour", name = "동아시아 대순항", summary = "서로 다른 항구 100곳 방문", kind = "visit", amount = 100, rewardCoins = 30000, rewardFame = 400, rewardCareer = "adventure", rewardXp = 1600 },
	{ id = "q_world_tour2", name = "세계일주", summary = "서로 다른 항구 120곳 방문", kind = "visit", amount = 120, rewardCoins = 50000, rewardFame = 600, rewardCareer = "adventure", rewardXp = 2400 },
	{ id = "q_cocoa_seville", name = "신대륙의 음료", summary = "카카오 8개를 세비야에 납품", kind = "deliver", goodId = "cocoa", portId = "seville", amount = 8, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_mahogany_london", name = "붉은 목재", summary = "마호가니 6개를 런던에 납품", kind = "deliver", goodId = "mahogany", portId = "london", amount = 6, rewardCoins = 2000, rewardFame = 40, rewardCareer = "trade", rewardXp = 180 },
	{ id = "q_rum_edinburgh", name = "카리브의 술", summary = "럼 10개를 에든버러에 납품", kind = "deliver", goodId = "rum", portId = "edinburgh", amount = 10, rewardCoins = 1400, rewardFame = 28, rewardCareer = "trade", rewardXp = 130 },
	{ id = "q_logwood_antwerp", name = "보라색 염료", summary = "로그우드 8개를 안트베르펜에 납품", kind = "deliver", goodId = "logwood", portId = "antwerp", amount = 8, rewardCoins = 1500, rewardFame = 30, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_cochineal_venice", name = "붉은 가루", summary = "코치닐 3개를 베네치아에 납품", kind = "deliver", goodId = "cochineal", portId = "venice", amount = 3, rewardCoins = 3000, rewardFame = 56, rewardCareer = "trade", rewardXp = 240 },
	{ id = "q_vanilla_rouen", name = "신대륙의 향", summary = "바닐라 3개를 루앙에 납품", kind = "deliver", goodId = "vanilla", portId = "rouen", amount = 3, rewardCoins = 3200, rewardFame = 60, rewardCareer = "trade", rewardXp = 250 },
	{ id = "q_maize_lisbon", name = "신대륙의 곡식", summary = "옥수수 20개를 리스본에 납품", kind = "deliver", goodId = "maize", portId = "lisbon", amount = 20, rewardCoins = 900, rewardFame = 18, rewardCareer = "trade", rewardXp = 100 },
	{ id = "q_brazilwood_amsterdam", name = "붉은 나무", summary = "브라질나무 8개를 암스테르담에 납품", kind = "deliver", goodId = "brazilwood", portId = "amsterdam", amount = 8, rewardCoins = 1700, rewardFame = 34, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_sugar_london2", name = "달콤한 부", summary = "설탕 15개를 런던에 납품", kind = "deliver", goodId = "sugar", portId = "london", amount = 15, rewardCoins = 1800, rewardFame = 34, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_logwood_amsterdam2", name = "염료 목재 수출", summary = "로그우드 12개를 암스테르담에 납품", kind = "deliver", goodId = "logwood", portId = "amsterdam", amount = 12, rewardCoins = 1700, rewardFame = 32, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_americas_tour", name = "신대륙 대순항", summary = "서로 다른 항구 150곳 방문", kind = "visit", amount = 150, rewardCoins = 70000, rewardFame = 800, rewardCareer = "adventure", rewardXp = 3000 },
	{ id = "q_kauri_london", name = "거대한 돛대감", summary = "카우리 목재 8개를 런던에 납품", kind = "deliver", goodId = "kauri", portId = "london", amount = 8, rewardCoins = 2200, rewardFame = 44, rewardCareer = "trade", rewardXp = 190 },
	{ id = "q_sealskin_canton", name = "광저우의 모피", summary = "물개 가죽 8개를 광저우에 납품", kind = "deliver", goodId = "sealskin", portId = "canton", amount = 8, rewardCoins = 2400, rewardFame = 48, rewardCareer = "trade", rewardXp = 200 },
	{ id = "q_sandal_canton", name = "섬의 향나무", summary = "하와이 백단 6개를 광저우에 납품", kind = "deliver", goodId = "sandalwood_hi", portId = "canton", amount = 6, rewardCoins = 2600, rewardFame = 52, rewardCareer = "trade", rewardXp = 210 },
	{ id = "q_guano_hamburg", name = "밭의 비료", summary = "구아노 12개를 함부르크에 납품", kind = "deliver", goodId = "guano", portId = "hamburg", amount = 12, rewardCoins = 1600, rewardFame = 32, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_nitrate_london", name = "화약의 재료", summary = "초석 12개를 런던에 납품", kind = "deliver", goodId = "nitrate", portId = "london", amount = 12, rewardCoins = 1800, rewardFame = 36, rewardCareer = "trade", rewardXp = 150 },
	{ id = "q_pearlshell_venice", name = "무지갯빛 자개", summary = "진주 자개 8개를 베네치아에 납품", kind = "deliver", goodId = "pearl_shell", portId = "venice", amount = 8, rewardCoins = 2000, rewardFame = 40, rewardCareer = "trade", rewardXp = 180 },
	{ id = "q_pacific_tour", name = "태평양 대순항", summary = "서로 다른 항구 200곳 방문", kind = "visit", amount = 200, rewardCoins = 120000, rewardFame = 1200, rewardCareer = "adventure", rewardXp = 5000 },
	{ id = "q_gibraltar_cloth", name = "지브롤터 옷감 납품", summary = "옷감 6개를 지브롤터에 납품", kind = "deliver", goodId = "cloth", portId = "gibraltar", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_gibraltar_iron", name = "지브롤터 철 납품", summary = "철 4개를 지브롤터에 납품", kind = "deliver", goodId = "iron", portId = "gibraltar", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_banda_cloth", name = "반다 옷감 납품", summary = "옷감 6개를 반다에 납품", kind = "deliver", goodId = "cloth", portId = "banda", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_banda_iron", name = "반다 철 납품", summary = "철 4개를 반다에 납품", kind = "deliver", goodId = "iron", portId = "banda", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_darwin_cloth", name = "다윈 옷감 납품", summary = "옷감 6개를 다윈에 납품", kind = "deliver", goodId = "cloth", portId = "darwin", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_darwin_iron", name = "다윈 철 납품", summary = "철 4개를 다윈에 납품", kind = "deliver", goodId = "iron", portId = "darwin", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_st_helena_cloth", name = "세인트헬레나 옷감 납품", summary = "옷감 6개를 세인트헬레나에 납품", kind = "deliver", goodId = "cloth", portId = "st_helena", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_st_helena_iron", name = "세인트헬레나 철 납품", summary = "철 4개를 세인트헬레나에 납품", kind = "deliver", goodId = "iron", portId = "st_helena", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_st_johns_cloth", name = "세인트존스 옷감 납품", summary = "옷감 6개를 세인트존스에 납품", kind = "deliver", goodId = "cloth", portId = "st_johns", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_st_johns_iron", name = "세인트존스 철 납품", summary = "철 4개를 세인트존스에 납품", kind = "deliver", goodId = "iron", portId = "st_johns", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_suva_cloth", name = "수바 옷감 납품", summary = "옷감 6개를 수바에 납품", kind = "deliver", goodId = "cloth", portId = "suva", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_suva_iron", name = "수바 철 납품", summary = "철 4개를 수바에 납품", kind = "deliver", goodId = "iron", portId = "suva", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_tahiti_cloth", name = "파페에테 옷감 납품", summary = "옷감 6개를 파페에테에 납품", kind = "deliver", goodId = "cloth", portId = "tahiti", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_tahiti_iron", name = "파페에테 철 납품", summary = "철 4개를 파페에테에 납품", kind = "deliver", goodId = "iron", portId = "tahiti", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	{ id = "q_sao_tome_cloth", name = "상투메 옷감 납품", summary = "옷감 6개를 상투메에 납품", kind = "deliver", goodId = "cloth", portId = "sao_tome", amount = 6, rewardCoins = 220, rewardFame = 6, rewardCareer = "trade", rewardXp = 45 },
	{ id = "q_sao_tome_iron", name = "상투메 철 납품", summary = "철 4개를 상투메에 납품", kind = "deliver", goodId = "iron", portId = "sao_tome", amount = 4, rewardCoins = 260, rewardFame = 7, rewardCareer = "trade", rewardXp = 50 },
	-- 지상 전술 탐험 퀘스트 (자동 보고: 조건을 채우면 알아서 보상)
	{ id = "q_kn_first", name = "첫 보고", summary = "발견한 지식 1개를 학자에게 보고해 이해하기", kind = "understand", amount = 1, rewardCoins = 200, rewardFame = 8, rewardCareer = "adventure", rewardXp = 50 },
	{ id = "q_kn_astro", name = "별을 읽는 항해사", summary = "천문학 지식 5개 이해하기", kind = "understand", disc = "astronomy", amount = 5, rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 120 },
	{ id = "q_kn_physics", name = "법칙을 찾는 사람", summary = "물리학 지식 6개 이해하기", kind = "understand", disc = "physics", amount = 6, rewardCoins = 1500, rewardFame = 45, rewardCareer = "adventure", rewardXp = 140 },
	{ id = "q_kn_chem", name = "연금술에서 화학으로", summary = "화학 지식 5개 이해하기", kind = "understand", disc = "chemistry", amount = 5, rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 120 },
	{ id = "q_kn_art", name = "거장의 공방", summary = "예술 지식 5개 이해하기", kind = "understand", disc = "art", amount = 5, rewardCoins = 1200, rewardFame = 40, rewardCareer = "adventure", rewardXp = 120 },
	{ id = "q_kn_masterpiece", name = "걸작이 완성되기까지", summary = "거장의 걸작 지식까지 이해하기 (안료·유화·초상·풍경을 차례로)", kind = "understand_card", cardId = "art_masterpiece", amount = 1, rewardCoins = 2800, rewardFame = 90, rewardCareer = "adventure", rewardXp = 220 },
	{ id = "q_kn_steam", name = "증기의 이치", summary = "뉴커먼 기관까지 이해하기 (선행 지식을 차례로 보고)", kind = "understand_card", cardId = "phy_newcomen_engine", amount = 1, rewardCoins = 2500, rewardFame = 80, rewardCareer = "adventure", rewardXp = 200 },
	{ id = "q_kn_halley", name = "하늘의 약속", summary = "핼리 혜성의 귀환 예측까지 이해하기", kind = "understand_card", cardId = "ast_halley_prediction", amount = 1, rewardCoins = 2200, rewardFame = 70, rewardCareer = "adventure", rewardXp = 180 },
	{ id = "q_kn_dye", name = "쪽빛의 비밀", summary = "쪽빛 염료 지식을 이해해 염료 교역품을 개량하기", kind = "understand_card", cardId = "chem_indigo", amount = 1, rewardCoins = 900, rewardFame = 30, rewardCareer = "trade", rewardXp = 90 },
	{ id = "q_kn_present", name = "학회 연단에 서다", summary = "학회에서 연구 발표 2번 하기", kind = "present", amount = 2, rewardCoins = 1800, rewardFame = 60, rewardCareer = "adventure", rewardXp = 150 },
	{ id = "q_kn_expo", name = "박람회의 수상자", summary = "박람회에 개량 교역품 출품 2번 하기", kind = "expo", amount = 2, rewardCoins = 2000, rewardFame = 60, rewardCareer = "trade", rewardXp = 160 },
	{ id = "q_kn_joint", name = "학자와 나란히", summary = "학자와 함께 공동 발표 3번 하기", kind = "joint", amount = 3, rewardCoins = 2000, rewardFame = 70, rewardCareer = "adventure", rewardXp = 160 },
	{ id = "q_kn_porttech", name = "항구의 기술을 키워라", summary = "공동 발표로 어느 항구의 한 학문 기술을 3단계까지 올리기", kind = "port_tech", amount = 3, rewardCoins = 3500, rewardFame = 100, rewardCareer = "adventure", rewardXp = 250 },
	{ id = "q_kn_landmark", name = "도시의 얼굴", summary = "항구에 박물관·천문대 같은 특수 건축물 1개 세우기", kind = "landmark", amount = 1, rewardCoins = 1500, rewardFame = 60, rewardCareer = "trade", rewardXp = 140 },
	{ id = "q_kn_launch", name = "신제품 출시", summary = "개량된 교역품으로 신제품 출시 행사 2번 열기", kind = "launch", amount = 2, rewardCoins = 2200, rewardFame = 70, rewardCareer = "trade", rewardXp = 170 },
	{ id = "q_kn_all", name = "계몽의 시대", summary = "지식 트리에서 지식 20개 이해하기", kind = "understand", amount = 20, rewardCoins = 6000, rewardFame = 150, rewardCareer = "adventure", rewardXp = 400 },
}

-- 연속 퀘스트(문명식 기술 계통): 앞 단계를 끝내야 다음 단계가 열린다. 쉬운 지식에서 어려운 지식으로, 사이사이 해전·교역·탐험 과제가 끼어든다.
-- 단계: { id, 이름, 설명, 종류, ...옵션 }  (kind "card": 그 지식 이해, "win": 해전 승리, "deliver": 납품, "discover": 도감 카드 발견)
local Chains: { { any } } = {
	{ "nav", "대양의 길잡이", {
		{ "compass", "나침반의 방향", "나침반 장미를 이해하기", "card", "nav_compass_rose" },
		{ "cross", "별의 높이를 재다", "십자 관측기를 이해하기 (대서양 횡단의 첫걸음)", "card", "nav_cross_staff" },
		{ "pirates", "길목을 지켜라", "해전에서 5번 승리", "win", 5 },
		{ "staff", "해를 등지고", "백스태프를 이해하기", "card", "nav_backstaff" },
		{ "mercator", "굽은 땅을 평평하게", "메르카토르 도법을 이해하기", "card", "nav_mercator" },
		{ "longitude", "경도를 풀어라", "경도 문제를 이해하기 (태평양 항해의 열쇠)", "card", "nav_longitude_problem" },
		{ "chrono", "흔들리지 않는 시계", "해상 시계를 이해하기", "card", "nav_chronometer" },
	} },
	{ "geo", "바람과 해류를 따라", {
		{ "trade", "무역풍을 타다", "무역풍을 이해하기", "card", "geo_trade_winds" },
		{ "cape", "희망의 곶", "희망봉을 이해하기 (인도양 항해의 열쇠)", "card", "geo_cape_good_hope" },
		{ "monsoon", "계절풍의 달력", "계절풍을 이해하기 (동남아 항해의 열쇠)", "card", "geo_monsoon" },
		{ "spice", "향신료를 싣고", "후추 20개를 암스테르담에 납품", "deliver", "pepper", "amsterdam", 20 },
		{ "magellan", "마젤란의 물길", "마젤란 해협을 이해하기", "card", "geo_straits_magellan" },
		{ "horn", "세상의 끝", "케이프혼을 이해하기", "card", "geo_cape_horn" },
	} },
	{ "steam", "증기의 시대", {
		{ "pendulum", "흔들리는 추", "진자를 이해하기", "card", "phy_pendulum" },
		{ "gravity", "떨어지는 사과", "중력을 이해하기", "card", "phy_gravity" },
		{ "boyle", "공기의 탄성", "보일의 법칙을 이해하기", "card", "phy_boyle_law" },
		{ "papin", "솥 안의 증기", "파팽의 증기 솥을 이해하기", "card", "phy_papin_digester" },
		{ "coal", "화력의 연료", "석탄 15개를 루앙에 납품", "deliver", "coal", "rouen", 15 },
		{ "engine", "증기가 바다로", "뉴커먼 기관을 이해하기", "card", "phy_newcomen_engine" },
		{ "engine_ship", "스스로 가는 배", "선박용 증기기관을 이해하기", "card", "ship_steam_engine" },
	} },
	{ "sky", "하늘의 법칙", {
		{ "polaris", "북극성", "북극성을 이해하기", "card", "ast_polaris" },
		{ "observer", "옛 관측자의 기록", "옛 관측자의 기록을 이해하기", "card", "ast_old_observer" },
		{ "jupiter", "목성의 달", "목성의 달을 이해하기", "card", "ast_jupiter_moons" },
		{ "comet", "혜성의 정체", "혜성을 이해하기", "card", "ast_comet" },
		{ "halley", "76년의 약속", "핼리의 혜성 예측을 이해하기", "card", "ast_halley_prediction" },
	} },
	{ "alchemy", "연금술에서 화학으로", {
		{ "distill", "증류의 불", "증류를 이해하기", "card", "chem_distillation" },
		{ "acid", "산과 염기", "산과 염기를 이해하기", "card", "chem_acid_base" },
		{ "powder", "화약을 다듬다", "정제 화약을 이해하기", "card", "chem_gunpowder_refine" },
		{ "battle", "새 화약의 시험", "해전에서 8번 승리", "win", 8 },
		{ "glass", "투명한 유리", "유리 제조를 이해하기", "card", "chem_glass" },
		{ "oxygen", "숨의 공기", "산소를 이해하기", "card", "chem_oxygen" },
	} },
	{ "med", "선원을 살리는 학문", {
		{ "anatomy", "몸속의 지도", "해부학을 이해하기", "card", "med_anatomy" },
		{ "surgeon", "배 위의 의사", "선상 의사를 이해하기", "card", "med_ship_surgeon" },
		{ "scurvy", "괴혈병과 라임", "괴혈병과 라임을 이해하기", "card", "med_lime_scurvy" },
		{ "quarantine", "항구의 방역", "검역을 이해하기", "card", "med_plague_quarantine" },
		{ "inoculation", "천연두를 이기다", "천연두 접종을 이해하기", "card", "med_inoculation" },
	} },
	{ "phi", "이성의 계단", {
		{ "skeptic", "의심하는 법", "회의주의를 이해하기", "card", "phi_skepticism" },
		{ "reason", "생각하는 이성", "합리주의를 이해하기", "card", "phi_rationalism" },
		{ "method", "실험하는 이성", "과학적 방법을 이해하기", "card", "phi_scientific_method" },
		{ "contract", "사회 계약", "사회 계약을 이해하기", "card", "phi_social_contract" },
		{ "light", "계몽의 빛", "계몽을 이해하기", "card", "phi_enlightenment" },
	} },
	{ "ship", "바다를 가르는 설계", {
		{ "lateen", "삼각돛", "삼각돛을 이해하기", "card", "ship_lateen" },
		{ "fluyt", "플루트선", "플루트선의 설계를 이해하기", "card", "ship_fluyt_design" },
		{ "crane", "항만 크레인", "항만 크레인을 이해하기", "card", "arch_harbor_crane" },
		{ "arsenal", "조선소 건물", "조선소 건물을 이해하기", "card", "arch_arsenal" },
		{ "dock", "건선거", "건선거를 이해하기", "card", "ship_dry_dock" },
		{ "copper", "구리를 입힌 배", "구리 피복을 이해하기", "card", "ship_copper_sheathing" },
	} },
	{ "nature", "자연의 체계", {
		{ "herbarium", "식물 표본집", "식물 표본집을 이해하기", "card", "bot_herbarium" },
		{ "binomial", "이름 붙이기", "이명법을 이해하기", "card", "bot_binomial" },
		{ "explore", "먼 나라의 식물", "도감 카드 25장 발견", "discover", 25 },
		{ "anatomy", "식물의 속", "식물 해부도를 이해하기", "card", "bot_plant_anatomy" },
		{ "systema", "자연의 체계", "자연의 체계를 이해하기", "card", "bot_systema_naturae" },
	} },
}
for _, ch in Chains do
	local prev: string? = nil
	for i, st in ch[3] do
		local id = "q_ch_" .. ch[1] .. "_" .. st[1]
		local q: any = {
			id = id, name = st[2], summary = ch[2] .. " " .. i .. "/" .. #ch[3] .. " — " .. st[3], after = prev,
			rewardCoins = 400 * i + 300, rewardFame = 15 * i + 10, rewardCareer = "adventure", rewardXp = 60 + 35 * i,
		}
		if st[4] == "card" then
			q.kind, q.cardId, q.amount = "understand_card", st[5], 1
		elseif st[4] == "win" then
			q.kind, q.amount = "win", st[5]
		elseif st[4] == "deliver" then
			q.kind, q.goodId, q.portId, q.amount = "deliver", st[5], st[6], st[7]
		else
			q.kind, q.amount = "discover", st[5]
		end
		table.insert(Quests, q :: Quest)
		prev = id
	end
end

-- 지역 대장정: 10개 해역마다 6단계 연속 퀘스트. 단계 보상으로 그 지역의 대표 유산(에픽 3장)을 받고, 마지막에 전설 유산을 얻는다.
-- 이 유산 카드는 항구 탐험으로는 나오지 않는다 (대장정을 끝내야 얻는다). 교역·학문·해전·발견·항해가 두루 필요하다.
local RegionalChains: { { any } } = {
	{ "north_sea", "북해", "amsterdam", "wool", 8, "hamburg", "porcelain", 8, "Physics", "물리", { "site_hadrian_wall", "site_skara_brae", "site_brodgar" }, "site_stonehenge" },
	{ "atlantic_europe", "대서양 연안", "lisbon", "iron", 8, "seville", "wool", 8, "Zoology", "동물", { "site_carnac", "site_newgrange", "site_rouen_cathedral" }, "site_giants_causeway" },
	{ "mediterranean", "지중해", "venice", "iron", 10, "istanbul", "glass", 8, "Architecture", "건축", { "site_pompeii", "site_pont_du_gard", "site_hagia_sophia" }, "site_parthenon" },
	{ "red_sea", "홍해와 북아프리카", "alexandria", "glass", 8, "aden", "rice", 10, "Language", "언어", { "site_petra", "site_pharos", "site_sphinx" }, "site_pyramid" },
	{ "west_africa", "서아프리카", "elmina", "cloth", 8, "ouidah", "wine", 6, "Relic", "유물", { "relic_ife_head", "site_timbuktu", "relic_benin_bronzes" }, "relic_mansa_musa" },
	{ "east_africa", "동아프리카", "kilwa", "cloth", 8, "zanzibar", "glass", 8, "Geography", "지리", { "site_kilwa", "relic_kilwa_coins", "site_cape_table" }, "site_great_zimbabwe" },
	{ "south_asia", "남아시아", "calicut", "cloth", 8, "goa", "iron", 8, "Medicine", "의학", { "site_taj_agra", "site_hampi", "site_sanchi" }, "relic_iron_pillar" },
	{ "southeast_asia", "동남아시아", "malacca", "porcelain", 8, "banda", "rice", 10, "Botany", "식물", { "site_borobudur", "site_bagan", "site_malacca_fort" }, "site_angkor" },
	{ "east_asia", "동아시아", "canton", "silver", 6, "osaka", "silk", 8, "Art", "예술", { "site_himeji", "relic_zheng_he_fleet", "relic_scroll_painting" }, "site_forbidden_city" },
	{ "americas", "아메리카", "havana", "cloth", 8, "portobelo", "iron", 8, "Mineral", "광물", { "site_tenochtitlan", "site_chichen_itza", "site_teotihuacan" }, "site_machu_picchu" },
}
-- 지역 대장정의 고유 사건 제목(기존 목표와 저장 키는 그대로).
local RegionalStoryTitles: { [string]: string } = {
	["north_sea"] = "거꾸로 그린 방벽",
	["atlantic_europe"] = "물에 잠긴 종소리",
	["mediterranean"] = "불에 남은 도면",
	["red_sea"] = "등대지기의 빈 목록",
	["west_africa"] = "지워진 이름의 장부",
	["east_africa"] = "바람이 지운 날짜",
	["south_asia"] = "녹슬지 않는 약속",
	["southeast_asia"] = "해협의 세 번째 지도",
	["east_asia"] = "은 장부의 빈 도장",
	["americas"] = "황금이 아닌 도시",
}
for _, rc in RegionalChains do
	local rid, rname, p1, g1, a1, p2, g2, a2, fld, fname, epics, legend = rc[1], rc[2], rc[3], rc[4], rc[5], rc[6], rc[7], rc[8], rc[9], rc[10], rc[11], rc[12]
	local steps = {
		{ "첫 짐", "deliver", g1, p1, a1 },
		{ "지식", "field", fld, 3, epics[1] },
		{ "파도", "win", 4 },
		{ "큰 장", "deliver", g2, p2, a2, epics[2] },
		{ "기록", "discover", 15, epics[3] },
		{ "유산", "visit", 10, legend },
	}
	local prev: string? = nil
	for i, st in steps do
		local id = "q_rg_" .. rid .. "_" .. i
		local q: any = {
			id = id, name = rname .. " · " .. RegionalStoryTitles[rid] .. " — " .. st[1], after = prev, rewardCareer = "adventure",
			rewardCoins = if i == 6 then 8000 else 500 * i + 400, rewardFame = if i == 6 then 200 else 20 * i + 10,
			rewardXp = if i == 6 then 500 else 70 + 40 * i,
		}
		local title = rname .. " 대장정 " .. i .. "/6 — "
		if st[2] == "deliver" then
			q.kind, q.goodId, q.portId, q.amount = "deliver", st[3], st[4], st[5]
			local catalog = require(script.Parent.Ports)
			local good, port = catalog.Goods[q.goodId], catalog.Ports[q.portId]
			q.summary = string.format("%s%s %d개를 %s에 납품", title, if good then good.name else "지정 교역품", q.amount, if port then port.name else "지정 항구")
			q.rewardCardId = st[6]
		elseif st[2] == "field" then
			q.kind, q.fieldId, q.amount = "field", st[3], st[4]
			q.summary = title .. fname .. " 도감 카드 " .. st[4] .. "장 발견"
			q.rewardCardId = st[5]
		elseif st[2] == "win" then
			q.kind, q.amount = "win", st[3]
			q.summary = title .. "해전에서 " .. st[3] .. "번 승리"
		elseif st[2] == "discover" then
			q.kind, q.amount = "discover", st[3]
			q.summary = title .. "도감 카드 " .. st[3] .. "장 발견"
			q.rewardCardId = st[4]
		else
			q.kind, q.amount = "visit", st[3]
			q.summary = title .. "서로 다른 항구 " .. st[3] .. "곳 방문 (마지막 단계: 전설 유산)"
			q.rewardCardId = st[4]
		end
		table.insert(Quests, q :: Quest)
		prev = id
	end
end

-- [지역 현장 탐험 1~5단] 기존 지점·카드·서버 보상/저장 규칙을 그대로 사용한다.
-- 각 단계는 해당 항구에서만 열리고, 이전 단계의 기록을 완료해야 다음 항구 의뢰가 열린다.
-- [항로별 역사 단서] 10개 이야기 항로는 기존 6개 해역 해금 규칙과 별도로 분류한다.
-- 같은 지역에서도 소문·발견·인물 증언·기록·역사 사건이 서로 다른 진입점이 된다.
local RouteLeads: { [string]: { string } } = {
	north_sea = { "선술집 소문", "고대 유적 발견", "항구 기록", "지역 증언", "항해 일지" },
	baltic = { "교역소 소식", "선원의 구술", "광산 장부", "천문 관측", "현장 발견" },
	red_sea = { "항구 소문", "고대 화폐 발견", "낡은 해도", "선원의 증언", "역사 유적" },
	west_africa = { "계절풍 관측", "생태 조사", "역사 기록", "항구 사건", "내륙 탐험" },
	east_africa = { "어민 제보", "현지 구술", "고문서", "박물학자의 요청", "항해 지도" },
	south_asia = { "장인의 증언", "향신료 거래 소식", "사원 기록", "보석상 제보", "내륙 여행기" },
	southeast_asia = { "항구 사건", "장인의 기록", "종교 유적", "상인 소문", "현장 목격" },
	east_asia = { "갯벌 관찰", "교역소 소식", "외교 교류 기록", "측량 일지", "기상 경보" },
	americas = { "선원의 증언", "식물 표본", "고대 문명 기록", "항해 지도", "탐험가의 일지" },
	pacific = { "항구 소문", "원주민의 전승", "식물학 발견", "포경선 소식", "원정대의 기록" },
}
local RegionalFieldQuests: { { any } } = {
-- [북해·브리튼] 바다의 소문이 고대 유적·조수 관측·로마 방벽 조사로 이어진다.
	{ "north_sea", "북해·브리튼", {
		{ "포스 만의 증언", "edinburgh_coast", "edinburgh", "zoo_seal", "포스 만 해안", "물범", "에든버러 부두에 어부가 나타나 물범이 사라진 물길을 묻는다. 실제로 해안을 살펴 해류와 생태의 첫 증거를 기록해." },
		{ "솔즈베리의 돌", "salisbury_plain", "london", "site_stonehenge", "솔즈베리 평원", "스톤헨지", "바다에서 모은 기록을 확인하던 중 고대 돌기둥의 방향을 표시한 지도가 발견된다. 런던에서 내륙으로 들어가 배치와 전승을 구별해 조사해." },
		{ "조수의 계산", "auto_geography_london_low", "london", "geo_tides", "런던 해안 관찰", "조수", "유적의 방향을 두고 논쟁이 벌어진다. 런던의 조수 기록과 관측값을 모아 실제 바다의 주기를 먼저 확인해." },
		{ "방벽 뒤의 이름", "hadrian_hills", "edinburgh", "site_hadrian_wall", "북쪽 로마 방벽", "하드리아누스 방벽", "북쪽 경계에 남은 로마의 돌과 항해 기록이 같은 지도를 가리킨다. 권력의 흔적과 유적의 실제 역사를 조사해." },
		{ "바다를 재는 도구", "auto_relic_london_low", "london", "relic_sextant", "런던 유물 조사", "육분의", "서로 다른 시대의 해안 기록을 맞춰 보려면 도구 자체의 원리를 확인해야 한다. 런던에서 측량 기구를 조사해 항로의 마지막 빈칸을 채워." },
	} },
	-- [발트·스칸디나비아] 교역 소문에서 바이킹 유산과 광산·천문 관측으로 확대된다.
	{ "baltic", "발트·스칸디나비아", {
		{ "호박이 흘러온 곳", "copenhagen_shore", "copenhagen", "min_amber", "외레순 해안", "호박", "코펜하겐 교역소의 호박 장부에 원산지가 빠져 있다. 해안에서 실제 표본을 찾아 바닷길의 출발점을 기록해." },
		{ "바이킹의 뱃머리", "viking_harbor", "bergen", "relic_viking_ship", "옛 바이킹 항구", "바이킹 배", "호박 운송 이야기를 따라간 선원이 오래된 북쪽 항구의 배를 증언한다. 베르겐에서 선박 구조와 역사 기록을 비교해." },
		{ "철의 가격표", "stockholm_mine", "stockholm", "min_swedish_iron", "스톡홀름 철광", "스웨덴 철", "선박 장인의 증언은 철 공급과 연결된다. 스톡홀름 광산을 조사해 무역의 변화가 실제 기술에 미친 영향을 기록해." },
		{ "북쪽 밤의 별", "auto_astronomy_copenhagen_low", "copenhagen", "ast_orion", "코펜하겐 천문 관측", "오리온자리", "장거리 항로를 설명하려면 광산과 바닷길뿐 아니라 밤하늘의 기준이 필요하다. 별을 관측하고 이전 항해 일지를 대조해." },
		{ "붉은 광산의 증거", "falun_mine", "stockholm", "min_falun_copper", "팔룬 광산", "팔룬 구리", "팔룬에서 오래 일한 광부는 바위가 노래하는 날엔 곡괭이를 내려놓는다고 했다. 에리크는 그 말이 우습다면서도 아버지가 쓰던 낡은 도구를 품에서 꺼냈다. 광산의 구리 흔적을 살펴보고, 아버지가 손님에게 보이지 않게 남겨 둔 수리 자국과 대조하자." },
	} },
		{ "red_sea", "홍해·북아프리카", {
		{ "절벽의 홍학", "oran_cliffs", "oran", "zoo_flamingo", "오랑 해안 절벽", "홍학", "오랑 해안에서 물새 무리의 이동과 먹이활동을 조사해." },
		{ "카르타고 항구의 동전", "tunis_ruins2", "tunis", "relic_carthage_coin", "카르타고 항구 터", "카르타고 동전", "카르타고 옛 항구에 남은 동전의 무늬와 거래 흔적을 기록해." },
		{ "홍해의 물길", "aden_crater", "aden", "geo_red_sea", "아덴 분화구 저수지", "홍해", "아덴의 화산 지형을 따라 인도양과 이어지는 바닷길을 확인해." },
		{ "산호초의 거인", "jeddah_reef", "jeddah", "zoo_whale_shark", "홍해 산호초", "고래상어", "제다 앞 산호초에서 고래상어의 이동을 관찰해." },
		{ "페르세폴리스 원정", "muscat_persepolis", "muscat", "site_persepolis", "페르시아 내륙 원정 (페르세폴리스)", "페르세폴리스", "사라는 다리우스의 왕궁 터에 오르면 옛 왕에게 무슨 질문을 할지 줄곧 생각했다. 그런데 돌계단 앞에 선 안내인이 물었다. ‘왕의 이름은 다들 아는데, 이 돌을 메고 올라온 사람은 누가 기억합니까?’ 사라는 내륙에 온 이유를 고쳐 쓰기 전에 페르세폴리스의 기둥과 돌에 새긴 사람들을 기록한다." },
	} },
	{ "west_africa", "서아프리카", {
		{ "세네갈의 마른 바람", "saint_louis_river", "saint_louis", "geo_harmattan", "세네갈 강 어귀", "하르마탄", "세네갈 강 어귀에서 하르마탄 바람과 항해 조건을 관측해." },
		{ "비사고스 뿌리 숲", "bissau_mangrove", "bissau", "bot_mangrove", "비사고스 맹그로브", "맹그로브", "맹그로브의 뿌리와 바닷물의 흐름을 기록해." },
		{ "고레 섬의 기억", "goree_island", "dakar", "site_goree", "고레 섬", "고레 섬", "고레 섬의 장소와 사람들의 역사를 조사해." },
		{ "엘미나 요새 조사", "elmina_castle", "elmina", "site_elmina_castle", "엘미나 성 탐방", "엘미나 성", "해안 요새의 구조와 이곳에서 벌어진 역사를 기록해." },
		{ "베닌 내륙 길", "lagos_benin_road", "lagos", "zoo_elephant", "베닌 왕국 가는 길", "아프리카코끼리", "내륙 숲길로 향해 아프리카코끼리의 발자국을 추적해." },
	} },
	{ "east_africa", "동아프리카·희망봉", {
		{ "몸바사 산호초", "mombasa_reef", "mombasa", "zoo_sea_snake", "산호초 해안", "바다뱀", "동아프리카 산호초를 지나는 바다뱀의 움직임을 관찰해." },
		{ "스톤 타운의 골목", "zanzibar_stone", "zanzibar", "site_zanzibar_stone", "스톤 타운", "스톤 타운", "스톤 타운에서 하산은 아버지 화첩에 그려진 문 앞을 찾아냈다. 장인은 집을 찾았다는 말에 웃었다. ‘젊은이, 문짝은 옮겨 달 수 있어도 골목의 굽이까지 옮기진 못하네.’ 하산과 함께 돌담의 모퉁이와 문이 놓인 자리를 기록해, 화첩에서 빠진 골목을 찾아보자." },
		{ "킬와의 조각 문", "kilwa_ruins", "kilwa", "relic_swahili_door", "킬와 옛 궁전 터", "조각된 문", "킬와의 장인은 문에서 떨어진 무늬를 복원하려 하지만 남의 집 문양으로 빈칸을 채울 수는 없다고 한다. ‘문을 가져올 필요는 없어. 아직 그 자리에 남아 있는 것을 기록해 주게.’ 옛 궁전 터에서 조각 문을 조사해 기록하자." },
		{ "테이블 산의 꽃", "cape_table_mountain", "cape_town", "bot_protea", "테이블 산", "프로테아", "테이블 산의 독특한 프로테아 식물을 관찰해." },
		{ "희망봉 측량", "cape_good_hope", "cape_town", "geo_cape_good_hope", "희망봉", "희망봉", "두 바다가 만나는 희망봉의 바람과 해안을 기록해." },
	} },
	{ "south_asia", "남아시아·실론", {
		{ "코친의 어망", "cochin_nets", "cochin", "site_cochin_nets", "코친 중국식 어망", "코친 중국식 어망", "코친의 고정식 어망 구조와 물때를 관찰해." },
		{ "말라바르의 후추", "calicut_pepper", "calicut", "bot_pepper_vine", "캘리컷 후추밭", "후추 덩굴", "캘리컷의 후추 덩굴과 향신료 생산 현장을 조사해." },
		{ "해안 사원의 청동상", "madras_temple", "madras", "relic_brahma_statue", "마말라푸람 해안 사원", "청동 신상", "해안 사원에 남은 청동상의 제작 흔적을 기록해." },
		{ "실론의 푸른 보석", "colombo_gems", "colombo", "min_sapphire", "라트나푸라 보석 광산", "사파이어", "라트나푸라 광산에서 사파이어를 조사해." },
		{ "아그라의 코끼리", "surat_agra", "surat", "zoo_indian_elephant", "아그라 가는 길", "인도코끼리", "수라트에서 내륙으로 향해 인도코끼리를 관찰해." },
	} },
	{ "southeast_asia", "동남아시아", {
		{ "마닐라의 성벽", "manila_walls", "manila", "site_manila_intramuros", "인트라무로스", "인트라무로스", "마닐라의 옛 성벽과 항구의 흔적을 답사해." },
		{ "호이안의 칠기", "hoi_an_lanterns", "hoi_an", "relic_lacquer_box", "호이안 옛 거리", "칠기 상자", "호이안에서 칠기 상자의 제작 기법을 조사해." },
		{ "양곤의 파고다", "rangoon_shwedagon", "rangoon", "site_shwedagon", "쉐다곤 파고다", "쉐다곤 파고다", "쉐다곤에서 마리아는 안내인의 할머니가 새벽이면 어디에 서서 불탑을 바라봤는지 묻는다. 안내인은 가장 넓은 계단이 아닌, 볕이 처음 닿는 쪽을 가리킨다. 마리아가 빛나는 꼭대기만 그리려다 붓을 내린다. 그 자리에 서서 층과 기단, 사람들이 오르는 길을 기록하자." },
		{ "반다의 육두구", "banda_nutmeg", "banda", "bot_nutmeg_tree", "반다 육두구 숲", "육두구나무", "항구 장부의 육두구 한 자루가 어느 밭에서 왔는지 빠져 있다. 재배자는 상인의 표식만으로는 나무를 알 수 없다고 한다. 반다의 숲에서 육두구 열매를 관찰해, 거래 기록에 빠진 생산지의 이야기를 남기자." },
		{ "코모도 섬 탐사", "komodo_island", "makassar", "zoo_komodo", "코모도 섬", "코모도왕도마뱀", "먼 섬에서 코모도왕도마뱀을 안전하게 관찰해." },
	} },
	{ "east_asia", "동아시아", {
		{ "서해 갯벌의 두루미", "incheon_flats", "incheon", "zoo_crane", "서해 갯벌", "두루미", "인천 갯벌에서 두루미의 이동과 먹이활동을 관찰해." },
		{ "광저우의 차밭", "canton_tea", "canton", "bot_tea_plant", "차밭 언덕", "차나무", "광저우 언덕에서 차나무와 재배 방식을 조사해." },
		{ "데지마의 항해 기록", "nagasaki_dejima", "nagasaki", "site_dejima", "데지마", "데지마", "나가사키 데지마의 교류 흔적을 답사해." },
		{ "후지 산의 지형", "edo_fuji", "edo", "geo_fuji", "후지 산 전망", "후지 산", "에도의 그림 장수는 후지 산의 눈을 실제보다 길게 그려 주겠다고 했다. ‘어머니는 순례를 다녀온 날에도 저만큼은 못 봤다고 하셨는데요.’ 윤호는 형에게 보낼 그림에 무엇을 남길지 망설였다. 전망에서 산의 윤곽과 눈이 끊기는 선을 관찰해, 직접 본 후지 산을 기록하자." },
		{ "동아시아 태풍 관측", "typhoon_sea", "macau", "geo_typhoon", "태풍 해역", "태풍", "마카오 앞바다에서 태풍과 거친 파도를 관측해." },
	} },
	{ "americas", "아메리카", {
		{ "헤시피의 바다거북", "recife_reef", "recife", "am_turtle_green", "헤시피 암초", "푸른바다거북", "헤시피의 암초에서 푸른바다거북을 관찰해." },
		{ "카카오 해안", "laguaira_coast", "la_guaira", "am_cacao_pod", "베네수엘라 해안", "카카오 꼬투리", "베네수엘라 해안의 카카오 열매를 기록해." },
		{ "마야의 석비", "campeche_maya", "campeche", "am_maya_stela", "마야 해안 유적", "마야 석비", "캄페체의 여행자는 글을 못 읽으니 저 석비는 장식이라고 말했다. 루시아는 닳은 부분과 깊이 새긴 부분을 손가락으로 가리켰다. ‘못 읽는 것하고 아무 말도 안 하는 건 다르잖아요.’ 돌에 남은 마야 글자와 인물의 윤곽을 함께 기록하자." },
		{ "아마존 하구", "belem_amazon", "belem", "geo_amazon_mouth", "아마존 하구", "아마존 강 어귀", "벨렝에서 거대한 강과 바다가 만나는 지형을 측량해." },
		{ "안데스 횡단", "andes_route", "buenos_aires", "geo_andes", "안데스 횡단", "안데스 산맥", "남미 산줄기를 넘어 안데스의 지형을 기록해." },
	} },
	{ "pacific", "태평양·오세아니아", {
		{ "호주 해안의 캥거루", "pac_survey_00", "sydney", "pac_kangaroo", "시드니 일대 탐사 1", "캥거루", "시드니 해안의 캥거루 서식지를 찾아 관찰해." },
		{ "파푸아의 타로", "pac_survey_05", "port_moresby", "pac_taro", "포트모르즈비 일대 탐사 6", "타로", "포트모르즈비 주변의 타로 작물을 조사해." },
		{ "피지의 꽃", "pac_survey_06", "suva", "pac_hibiscus", "수바 일대 탐사 7", "히비스커스", "수바 주변 열대 숲의 히비스커스를 기록해." },
		{ "북부 바다의 고래", "pac_survey_03", "darwin", "pac_humpback", "다윈 일대 탐사 4", "혹등고래", "다윈 북부 해안에서 혹등고래를 관찰해." },
		{ "카우리 숲 원정", "pac_survey_04", "auckland", "pac_kauri_tree", "오클랜드 일대 탐사 5", "카우리 나무", "오클랜드의 카우리 숲으로 장거리 답사를 떠나." },
	} },
}
for _, route in RegionalFieldQuests do
	local prev: string? = nil
	for stage, mission in route[3] do
		local id = "q_field_" .. route[1] .. "_" .. tostring(stage)
		local quest: Quest = {
			id = id, name = route[2] .. " · " .. mission[1],
			routeId = route[1], routeName = route[2],
			leadSource = (RouteLeads[route[1]] or {})[stage] or "탐험 소식",
			kind = "discover_card", exploreSite = mission[2], portId = mission[3], cardId = mission[4],
			amount = 1, after = prev, difficulty = stage, strand = "history",
			summary = string.format("지역 현장 %d/5 · %s에서 %s 발견", stage, mission[5], mission[6]),
			story = mission[7],
			rewardCoins = 90 + stage * 115, rewardFame = 4 + stage * 4,
			rewardCareer = "adventure", rewardXp = 25 + stage * 24,
		}
		table.insert(Quests, quest)
		prev = id
	end
end

-- 시작 지역에서 만나는 독립 에피소드. 시작 국적이 아니라 실제 현장과 선행 행동으로 검증한다.
table.insert(Quests, { id="q_side_korea_1", name="부채가 가리킨 쪽", routeName="부채에 그린 낮은 길", leadSource="학자 아리의 메모", difficulty=1, kind="discover_card", portId="busan", exploreSite="busan_waegwan", cardId="relic_fan", amount=1, strand="history", summary="부산 왜관 현장 조사", story="아리가 왜관 필사자의 부채를 펴 보인다. 찻잔 받침에 가마 표식처럼 새겨진 선이 부채에도 있었다. 필사자 어머니는 그 선을 따라 집에 간다고 했지만, 그의 기억에서 그곳은 모두 물 아래다. 그림과 접힌 방향을 확인하자.", result="새 그림이라 생각한 자리에 접힌 자국이 있었다. 부채를 반만 펴면 두루미의 두 다리가 같은 방향을 가리킨다. 필사자는 어머니가 자기에게 지도를 남겼을지도 모른다고 말한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 } :: Quest)
table.insert(Quests, { id="q_side_korea_2", name="두루미가 기다린 때", routeName="부채에 그린 낮은 길", leadSource="왜관 필사자의 제보", difficulty=2, kind="discover_card", portId="incheon", exploreSite="incheon_flats", cardId="zoo_crane", amount=1, strand="history", summary="서해 갯벌 현장 조사", story="갯벌에서 두루미가 어디에 내려서는지 살피자. 필사자가 혼자 들어가는 건 겁난다고 솔직하게 말한다. 어머니는 기다릴 줄 모르는 사람에게 부채를 맡기지 않았다고 한다.", result="두루미는 부채에 그려진 돌 쪽에 섰다. 다만 길의 다른 쪽은 여전히 물에 잠겨 있다. 필사자는 어머니가 그린 부채가 잘못된 건지, 자기가 펼치는 순서를 모르는 건지 궁금해한다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_korea_1" } :: Quest)
table.insert(Quests, { id="q_side_korea_3", name="마지막 부채살", routeName="부채에 그린 낮은 길", leadSource="왜관 필사자의 제보", difficulty=3, kind="discover_card", portId="incheon", exploreSite="incheon_flats", cardId="zoo_cormorant", amount=1, strand="history", summary="서해 갯벌 현장 조사", story="같은 갯벌에서 가마우지가 머무는 깊은 물과 두루미가 딛는 얕은 쪽을 비교하자. 새 한 마리를 더 보면 어느 선이 길이고 어느 선이 물인지 구분할 수 있다.", result="필사자는 부채를 끝까지 펼치지 않았다. 반만 펼친 그림이 아이를 업고 쉬어 가던 길이었다. 그는 모래에서 주운 돌에 줄 하나를 그어 다음 사람에게 쉬어 갈 곳을 남겼다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_korea_2" } :: Quest)
table.insert(Quests, { id="q_side_japan_1", name="뒤집힌 이름", routeName="산에서 내려온 글자", leadSource="은광 기록", difficulty=1, kind="discover_card", portId="nagasaki", exploreSite="nagasaki_dejima", cardId="relic_woodblock", amount=1, strand="history", summary="데지마 현장 조사", story="목판공이 손님에게 읽어 준 지명이 찍힌 종이에선 거꾸로였다. 어느 쪽이 틀렸는지 쫓아온 광부는 글씨를 못 읽는 게 아니라, 자기 고향이 지도에서 지워졌다고 화를 낸다. 목판과 찍힌 글의 방향을 확인하자.", result="목판이 거꾸로인 건 실수가 아니었다. 다만 종이에 찍힌 지명은 실제로 두 군데에서 쓰이고 있었다. 잉크 자국만으로 어느 이름을 없앨 수는 없었다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="nagasaki_dejima",cardId="site_dejima"} } :: Quest)
table.insert(Quests, { id="q_side_japan_2", name="은빛 아닌 표본", routeName="산에서 내려온 글자", leadSource="은광 기록", difficulty=2, kind="discover_card", portId="nagasaki", exploreSite="silver_mine", cardId="min_silver_ore", amount=1, strand="history", summary="은광 산지 현장 조사", story="광부가 자기 고향의 돌 한 조각을 내민다. 지명이 다른 두 표본의 광석을 살펴 지도에 덧붙일 근거를 찾자.", result="쓸 은이 없는 것처럼 보인다는 이유로 인쇄공이 한 마을을 축약하려 했음을 알았다. 광부는 웃었다. ‘은이 안 난다고 우리가 인쇄비까지 안 낸 줄 아쇼?’", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_japan_1" } :: Quest)
table.insert(Quests, { id="q_side_japan_3", name="두 마을의 글자", routeName="산에서 내려온 글자", leadSource="은광 기록", difficulty=3, kind="discover_card", portId="nagasaki", exploreSite="silver_mine", cardId="min_copper_ingot", amount=1, strand="history", summary="은광 산지 현장 조사", story="같은 산에서 은뿐 아니라 구리 생산의 흔적을 확인한다. 한 지도를 쓰면서도 두 마을을 헷갈리지 않게 해 줄 다른 표식을 찾아보자.", result="새 지도에서는 어느 쪽도 이름을 빼지 않았다. 한쪽에 은 표시를, 다른 쪽에 구리 표시를 더했다. 처음 산길을 가던 심부름꾼은 다시 묻지 않고 두 곳 다 찾아갔다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_japan_2" } :: Quest)
table.insert(Quests, { id="q_side_malabar_1", name="돌을 사는 상인", routeName="시장의 붉은 추", leadSource="길드의 감정 의뢰", difficulty=1, kind="discover_card", portId="calicut", exploreSite="survey_25", cardId="min_agate", amount=1, strand="history", summary="캘리컷 일대 조사 현장 조사", story="길드 저울의 추가 깨졌다. 한 상인은 값비싼 붉은 돌로 바꾸자고 한다. 다른 상인은 그가 추를 팔려고 자기 저울의 흠을 숨긴다고 의심한다. 두 돌의 결을 기록하자.", result="붉은 색만으로는 어느 돌인지조차 알 수 없었다. 장부에는 저울 값만 쓰여 있고 누가 무게를 재는지는 비어 있었다. 그 칸부터 확인하기로 했다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="survey_25",cardId="min_garnet"} } :: Quest)
table.insert(Quests, { id="q_side_malabar_2", name="그늘에 놓인 저울", routeName="시장의 붉은 추", leadSource="길드의 감정 의뢰", difficulty=2, kind="discover_card", portId="calicut", exploreSite="calicut_pepper", cardId="bot_banyan", amount=1, strand="history", summary="캘리컷 후추밭 현장 조사", story="농부들은 반얀나무 그늘에서 수확 자루를 먼저 달았다고 한다. 나무의 위치와 밭의 경계를 확인해 길드가 무시한 첫 계량 장소를 찾아보자.", result="길드 추를 파는 상인은 시장의 저울만 맞으면 된다고 했다. 농부들은 그늘에서 달던 첫 기록도 증거로 써 달라고 했다. 둘의 숫자를 같은 장부에서 비교할 수 있게 됐다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_malabar_1" } :: Quest)
table.insert(Quests, { id="q_side_malabar_3", name="후추보다 무거운 것", routeName="시장의 붉은 추", leadSource="길드의 감정 의뢰", difficulty=3, kind="discover_card", portId="calicut", exploreSite="calicut_pepper", cardId="bot_pepper_vine", amount=1, strand="history", summary="캘리컷 후추밭 현장 조사", story="후추가 익는 곳과 수확 뒤 말리는 곳을 차례로 살핀다. 물기가 빠지는 걸 저울의 속임수라고 생각했던 사람에게도 현장을 보여 주고 싶다.", result="마지막 장부에는 ‘밭에서 잰 값’과 ‘말린 뒤 잰 값’을 따로 적었다. 깨진 추를 팔려던 상인은 붉은 돌을 도로 주머니에 넣었다. 농부가 먼저 자기 이름을 쓰겠다고 펜을 들었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_malabar_2" } :: Quest)
table.insert(Quests, { id="q_side_swahili_1", name="정향 냄새 나는 문", routeName="손님을 기다리는 문", leadSource="스톤 타운 장인의 이야기", difficulty=1, kind="discover_card", portId="zanzibar", exploreSite="zanzibar_spice", cardId="relic_swahili_door", amount=1, strand="history", summary="정향 농장 현장 조사", story="스톤 타운의 장인은 밤마다 집 앞에서 누군가 문 무늬를 따라 두드린다고 했다. 할머니는 자리가 빈 집을 지키는 손님이라고 했다. 정향 농장에 옮겨 보관한 같은 문짝의 조각을 조사해 두드리는 순서와 비교하자.", result="무늬의 크기는 달라도 두드린 횟수는 같았다. 문을 만든 사람이 정한 표식이 아니라, 오래전에 아이들이 서로 찾아올 때 쓰던 박자라는 기억이 나왔다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="zanzibar_stone",cardId="site_zanzibar_stone"} } :: Quest)
table.insert(Quests, { id="q_side_swahili_2", name="첫 손님의 정향", routeName="손님을 기다리는 문", leadSource="스톤 타운 장인의 이야기", difficulty=2, kind="discover_card", portId="zanzibar", exploreSite="zanzibar_stone", cardId="bot_clove_tree", amount=1, strand="history", summary="스톤 타운 현장 조사", story="주민들은 정향 냄새가 마르면 손님이 다시 떠난다는 말을 한다. 마당과 시장에서 실제로 정향을 말리는 자리를 살펴, 냄새가 돌아오는 때를 기록하자.", result="냄새는 마당에서 새로 말리는 시간마다 돌아왔다. 장인은 그 시간에 문을 열어 두고, 어릴 적 같이 놀던 사람에게 보낼 쪽지를 한 장 적었다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_swahili_1" } :: Quest)
table.insert(Quests, { id="q_side_swahili_3", name="맹그로브 악어와 물가에 비치는 사람", routeName="손님을 기다리는 문", leadSource="스톤 타운 장인의 이야기", difficulty=3, kind="discover_card", portId="zanzibar", exploreSite="zanzibar_mangrove", cardId="bot_mangrove", amount=1, strand="history", summary="맹그로브 물길 현장 조사", story="옛 놀이의 마지막 장소라는 맹그로브 물길에 간다. 사공은 물가에 악어가 나타난다는 경고를 했다. 뿌리와 물이 드나드는 곳을 관찰하고, 밀물에 건널 수 없는 시간과 악어의 은신 위험을 따로 기록하자.", result="장인은 빈집을 확인하고 돌아와 문 앞에 작은 자리를 내놓았다. 두드린 사람이 누구였는지는 끝내 모르지만, 다음 사람이 오면 먼저 앉힐 수는 있다고 했다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_swahili_2" } :: Quest)
table.insert(Quests, { id="q_side_new_spain_1", name="아래로 떨어지지 않는 소리", routeName="탕 소리가 두 번 나는 우물", leadSource="광산 감독의 기록", difficulty=1, kind="discover_card", portId="veracruz", exploreSite="survey_am_c", cardId="am_limestone_cenote", amount=1, strand="history", summary="베라크루스 내륙 광산 현장 조사", story="광부들은 물이 드나드는 돌구멍에서 두 번째 소리가 나면 따라가지 말라고 한다. 광산 감독은 겁쟁이 이야기라고 웃지만 자기 동생도 그날 거기 있었다. 내륙 석회암 물구멍의 입구와 물 흔적을 살피자.", result="소리는 두 군데에서 돌아왔다. 같은 소리라고 생각했던 광부들이 서로 다른 벽을 짚었다. 돌아오는 길에 감독은 동생이 거짓말한 게 아닐 수도 있다고 처음 말했다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="survey_am_c",cardId="am_copper_native"} } :: Quest)
table.insert(Quests, { id="q_side_new_spain_2", name="돌의 달력", routeName="탕 소리가 두 번 나는 우물", leadSource="광산 감독의 기록", difficulty=2, kind="discover_card", portId="veracruz", exploreSite="veracruz_road", cardId="am_aztec_calendar", amount=1, strand="history", summary="멕시코시티 가는 길 현장 조사", story="사라지는 물을 기록한 날짜가 장부마다 다르다. 석공이 보여 준 옛 달력의 표기를 조사해, 서로 다른 글에서 같은 날을 일컫고 있었는지 확인하자.", result="적어 둔 날이 다르다고 한쪽이 없는 일을 쓴 건 아니었다. 감독은 동생이 그날을 가리킨 방식을 자기가 몰랐다고 장부 구석에 적었다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_new_spain_1" } :: Quest)
table.insert(Quests, { id="q_side_new_spain_3", name="돌이 기억한 방향", routeName="탕 소리가 두 번 나는 우물", leadSource="광산 감독의 기록", difficulty=3, kind="discover_card", portId="veracruz", exploreSite="veracruz_road", cardId="am_obsidian_aztec", amount=1, strand="history", summary="멕시코시티 가는 길 현장 조사", story="다른 지역으로 흘러간 물건의 길을 단정하기 전에 검은 돌의 산지 기록을 확인하자. 감독은 물가에 놓인 돌을 가져가는 대신 어느 쪽에서 왔는지 배우려 한다.", result="감독은 예전 장부의 동생 이름을 지우지 않고 옆에 자기 이름을 더했다. 물 아래 괴물이 있었는지는 여전히 사람마다 다르게 말했다. 다만 그 뒤로는 목소리를 두 번 들었다는 아이를 아무도 혼내지 않았다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_new_spain_2" } :: Quest)

table.insert(Quests, { id="q_side_istanbul_market_table_1", name="남은 백랍 접시", routeName="접시 하나는 비워 둔다", leadSource="이스탄불 주점의 공동 식탁 소문", difficulty=1, kind="discover_card", portId="istanbul", exploreSite="istanbul_bazaar", cardId="relic_pewter_plate", amount=1, strand="history", summary="이스탄불 대시장에서 식탁에 쓰던 백랍 식기의 흔적 비교", story="설거지하던 소년 유수프가 가장자리가 찌그러진 접시를 지목한다. 고물상은 식탁 주인이 남기고 갔다고 한다. 한 사람의 것인지 여러 손을 거친 것인지 대시장의 식기 기록과 흔적을 비교하자.", result="접시에는 다른 때에 고친 자국이 겹쳐 있었다. 제일 먼저 비용을 낸 사람을 알아도, 그 사람이 손님 자리를 정할 수 있는 건 아니었다. 유수프는 수리한 장인의 말을 더 듣기로 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="survey_09",cardId="bot_fig"} } :: Quest)
table.insert(Quests, { id="q_side_istanbul_market_table_2", name="값을 매길 수 없는 얼굴", routeName="접시 하나는 비워 둔다", leadSource="이스탄불 주점의 공동 식탁 소문", difficulty=2, kind="discover_card", portId="istanbul", exploreSite="survey_09", cardId="relic_roman_coin", amount=1, strand="history", summary="이스탄불 일대에서 장인이 맡겨 둔 옛 동전의 용도 확인", story="접시 수리를 맡은 장인은 당시 맡겨 둔 로마 동전을 내보인다. 소년은 식탁 기부금을 이 동전으로 냈다고 생각한다. 일대 조사에서 동전의 시대와 표식을 확인해, 계산에 쓴 것인지 맡겨 둔 물건인지 분리하자.", result="장인의 표본은 그날 품삯으로 센 돈이 아니었다. 처음 식탁을 만든 사람이 얼굴을 기억해 달라며 두고 간 옛 물건이었다. 다른 사람도 자리를 알 수 있게, 누가 음식을 가져왔는지 직접 묻기로 했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_istanbul_market_table_1" } :: Quest)
table.insert(Quests, { id="q_side_istanbul_market_table_3", name="이름보다 먼저 놓는 접시", routeName="접시 하나는 비워 둔다", leadSource="이스탄불 주점의 공동 식탁 소문", difficulty=3, kind="discover_card", portId="istanbul", exploreSite="survey_09", cardId="zoo_swordfish", amount=1, strand="history", summary="이스탄불 일대에서 생선 기록을 확인하고 식탁의 다음 장날 정하기", story="생선 장수는 바다에서 올 때마다 어획이 달랐다며 언제나 같은 생선을 내겠다는 약속은 못 한다고 한다. 항해에서 황새치를 알아본 기록을 살펴, 장터에 다다르는 식재료가 달라도 식탁을 이어 갈 방법을 이야기하자.", result="다음 장날에는 먹을 것을 남긴 사람이 한 접시씩 보탰다. 유수프는 새 식탁의 끝에 가장자리 찌그러진 접시를 놓았다. 자기 자리라고도, 처음 식탁 주인의 자리라고도 써 붙이지 않았다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_istanbul_market_table_2" } :: Quest)
table.insert(Quests, { id="q_side_amoy_paper_fan_1", name="먼 데서 돌아온 종이", routeName="마지막 부채살의 그림자", leadSource="샤먼 주점의 부채 수선 소문", difficulty=1, kind="discover_card", portId="amoy", exploreSite="amoy_harbor", cardId="geo_south_china_sea", amount=1, strand="history", summary="샤먼 항구에서 남중국해 항로 기록과 젖었던 종이의 흔적 비교", story="포목을 싣던 동생 웨이는 부채의 그림이 바닷길에서 번졌다고 생각한다. 누나는 물에 젖기 전부터 한쪽 귀퉁이가 하얬다고 기억한다. 샤먼 항구의 남중국해 항로 기록과 보관 상자를 살펴 두 설명을 구분하자.", result="나무 상자가 물을 맞은 날은 기록에 남았지만, 번진 자국이 없는 귀퉁이까지 그날 탓으로 돌릴 이유는 없었다. 부채가 처음 접혔던 모습을 떠올릴 사람을 찾아 닝보로 간다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="amoy_harbor",cardId="relic_fan"} } :: Quest)
table.insert(Quests, { id="q_side_amoy_paper_fan_2", name="같은 길이, 다른 휘어짐", routeName="마지막 부채살의 그림자", leadSource="샤먼 주점의 부채 수선 소문", difficulty=2, kind="discover_card", portId="ningbo", exploreSite="ningbo_temple", cardId="bot_bamboo", amount=1, strand="history", summary="닝보 옛 사찰 근처의 대나무를 관찰해 수선 전 부채살 기록", story="종이 장수는 부채에 붙은 마지막 살이 한 번 갈렸다고 말한다. 닝보 옛 사찰 근처에서 대나무의 마디와 결을 관찰하고, 갈린 살과 남은 살을 나란히 그려 보자.", result="길이는 비슷했지만 마지막 살의 결이 달라 부채를 펼 때 종이를 한쪽으로 더 당겼다. 종이를 새로 그리기 전에 그 살이 드리운 그림자를 빼고 봐야 했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_amoy_paper_fan_1" } :: Quest)
table.insert(Quests, { id="q_side_amoy_paper_fan_3", name="두루미가 보이지 않는 쪽", routeName="마지막 부채살의 그림자", leadSource="샤먼 주점의 부채 수선 소문", difficulty=3, kind="discover_card", portId="ningbo", exploreSite="ningbo_temple", cardId="zoo_crane", amount=1, strand="history", summary="닝보 옛 사찰의 두루미 관찰 기록과 부채의 빈 곳 비교", story="부채 그림에서 보이는 것은 새의 다리와 날개 일부뿐이다. 누나는 나머지를 그려 넣으려다 멈춘다. 현장의 두루미 관찰 기록을 보고도 실제 종이에 그려진 부분과 상상한 부분을 구분하자.", result="수선공은 부채살만 고쳤다. 두 남매는 비어 있던 종이를 채우지 않았다. 그 자리는 샤먼으로 가져갈 때마다 눈을 감고 나머지 그림을 떠올리는 곳으로 남았다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_amoy_paper_fan_2" } :: Quest)

local ElminaGoldEpisode = require(script.Parent.ElminaGoldEpisode)
for _, row in ElminaGoldEpisode.rows do
	-- Copy the stable metadata before the default lore pass augments each quest.
	table.insert(Quests, table.clone(row) :: Quest)
end

-- 독립 서브퀘: 실제 데지마 교역·목판 인쇄에서 영감을 받은 창작 사건.
table.insert(Quests, { id="q_side_dejima_interpreter_1", name="인수표의 낯선 이름", routeName="거꾸로 찍힌 이름", leadSource="필사공의 인수표", difficulty=1, kind="discover_card", portId="nagasaki", exploreSite="nagasaki_dejima", cardId="site_dejima", amount=1, strand="history", summary="데지마 교역소에서 두 인수표가 쓰인 장소를 확인", story="나가사키의 필사공 치요가 구리 창고의 같은 짐에 붙었다는 인수표 두 장을 가져왔다. 한 장은 통역인 이름이, 다른 장은 화주 이름이 적힌 자리라며 서로 다른 사람을 부른다. 창고와 문서가 오가는 곳을 조사해서, 두 종이가 정말 같은 일을 기록한 건지 살피자.", result="창고에서 적은 인수표는 짐을 받은 사람을, 바깥에 보낸 사본은 통역을 거쳐 신고한 화주를 적었다. 이름이 다르다고 짐을 바꿨다는 뜻은 아니다. 치요는 혼자 베껴 썼던 기록을 다시 펴고, 종이보다 구리 자체를 먼저 보자고 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 } :: Quest)
table.insert(Quests, { id="q_side_dejima_interpreter_2", name="구리 위의 반쪽 표식", routeName="거꾸로 찍힌 이름", leadSource="필사공의 인수표", difficulty=2, kind="discover_card", portId="nagasaki", exploreSite="nagasaki_dejima", cardId="min_copper_ingot", amount=1, strand="history", summary="구리 창고에서 인수표에 찍힌 표식과 구리 포장을 대조", story="두 서류는 한 모서리가 깎인 같은 표식을 썼지만 한쪽은 반대 방향이다. 구리 묶음에 남은 표식을 살펴서, 이게 서로 다른 창고의 물건인지 한 표식을 다르게 옮긴 것인지 구별하자.", result="구리 묶음의 표식은 한 방향뿐이었다. 치요는 인수표 한 장을 목판에서 본 대로 베꼈다고 인정한다. 누가 도장을 바꾼 게 아니라 찍기 전과 찍은 뒤를 섞어 적었을 가능성이 생겼다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_dejima_interpreter_1" } :: Quest)
table.insert(Quests, { id="q_side_dejima_interpreter_3", name="판이 아니라 종이에", routeName="거꾸로 찍힌 이름", leadSource="필사공의 인수표", difficulty=3, kind="discover_card", portId="nagasaki", exploreSite="nagasaki_dejima", cardId="relic_woodblock", amount=1, strand="history", summary="목판과 찍힌 종이를 나란히 보고 뒤집힌 표식을 설명", story="목판에 새긴 표시와 찍힌 종이의 왼쪽·오른쪽을 비교한다. 통역인은 자기 이름만 지워 달라고 했지만, 치요는 다음 필사공도 같은 실수를 안 하려면 이유까지 남겨야 한다고 한다.", result="새 인수표에는 ‘받은 사람’과 ‘신고한 사람’을 따로 쓰고, 표식은 찍힌 종이를 기준으로 옮겼다. 통역인은 이름을 지우지 않았다. 치요는 정정 사유 옆에 무엇을 거꾸로 봤는지도 자기 이름으로 적었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_dejima_interpreter_2" } :: Quest)

-- 지역 이야기: 카드는 의뢰 보상으로 중복 지급하지 않고 지정 현장에서 직접 기록한다.
table.insert(Quests, { id = "q_story_banks", name = "안개 속의 귀항", kind = "discover_card", portId = "st_johns", exploreSite = "stjohns_banks", cardId = "geo_newfoundland_banks", summary = "안개 속의 귀항 · 지정 현장 조사", story = "항구의 어부가 안개에 가려진 어장 기록을 내민다. “물고기가 어디에 있는지보다, 배가 어디로 돌아와야 하는지가 먼저요.” 그랜드뱅크에서 어장의 위치를 확인해 귀항 기록을 남기자.", strand = "history", amount = 1, rewardCoins = 300, rewardFame = 10, rewardCareer = "adventure", rewardXp = 55 } :: Quest)
table.insert(Quests, { id = "q_story_ternate", name = "같은 자루, 다른 섬", kind = "discover_card", portId = "ternate", exploreSite = "ternate_volcano", cardId = "geo_spice_islands", summary = "같은 자루, 다른 섬 · 지정 현장 조사", story = "재배자는 항구 장부가 정향과 육두구를 한 산지로 묶은 것을 보고 고개를 젓는다. “섬 이름 하나가 틀리면 우리가 키운 나무도 사라지지.” 테르나테 현장에서 향신료 제도의 기록을 확인하자.", strand = "history", amount = 1, rewardCoins = 300, rewardFame = 10, rewardCareer = "adventure", rewardXp = 55 } :: Quest)
table.insert(Quests, { id = "q_story_stars", name = "별이 가려진 밤", kind = "discover_card", storyAfter = "q_field_pacific_5", portId = "auckland", exploreSite = "auckland_star_wayfinding", cardId = "nav_star_compass", summary = "별이 가려진 밤 · 지정 현장 조사", story = "현지 항해사는 별이 가려져도 항로의 단서는 남는다고 한다. “별과 바람, 너울은 따로 읽고 끝에 함께 맞춰 보게.” 오클랜드의 항해 기록 현장에서 별 나침반을 조사하자.", strand = "history", amount = 1, rewardCoins = 300, rewardFame = 10, rewardCareer = "adventure", rewardXp = 55 } :: Quest)
table.insert(Quests, { id = "q_story_arsenal", name = "도장을 찍기 전에", kind = "discover_card", portId = "venice", exploreSite = "venice_arsenal", cardId = "relic_arsenal", discoveryClue = {cardId="arch_arsenal",siteId="auto_architecture_venice_low"}, summary = "도장을 찍기 전에 · 지정 현장 조사", story = "“배 이름은 둘인데 인장이 같소.” 서기는 줄을 지우려다 멈췄다. 조선소 자료실의 부품 장부를 대조하자.", strand = "history", amount = 1, rewardCoins = 300, rewardFame = 10, rewardCareer = "adventure", rewardXp = 55 } :: Quest)

-- 증권거래소: 주식을 거래하고 배당을 받는 연속 퀘스트
table.insert(Quests, { id = "q_stock_1", name = "첫 주주", summary = "증권거래소에서 주식 거래 3번 하기 (암스테르담·런던)", kind = "stock", amount = 3, rewardCoins = 600, rewardFame = 20, rewardCareer = "trade", rewardXp = 90 } :: Quest)
table.insert(Quests, { id = "q_stock_2", name = "배당의 맛", summary = "주식 배당으로 코인 1000 받기", kind = "dividend", amount = 1000, after = "q_stock_1", rewardCoins = 1500, rewardFame = 40, rewardCareer = "trade", rewardXp = 160 } :: Quest)
table.insert(Quests, { id = "q_stock_3", name = "큰손", summary = "주식 거래 20번 하기", kind = "stock", amount = 20, after = "q_stock_2", rewardCoins = 4000, rewardFame = 90, rewardCareer = "trade", rewardXp = 300 } :: Quest)

-- 인물 백과: 항구·학자·사건으로 인물을 기록하는 연속 퀘스트와 분야별 퀘스트
do
	local chain = {
		{ n = 5, name = "백과의 첫 쪽", coins = 300, fame = 10 },
		{ n = 20, name = "세계의 이름들", coins = 900, fame = 30 },
		{ n = 50, name = "살아 있는 역사책", coins = 2500, fame = 70 },
		{ n = 100, name = "인류의 초상", coins = 6000, fame = 150 },
	}
	local prev: string? = nil
	for i, c in chain do
		local id = "q_people_" .. i
		table.insert(Quests, { id = id, name = c.name, summary = string.format("인물 백과에 인물 %d명 기록하기", c.n), kind = "people", amount = c.n, after = prev, rewardCoins = c.coins, rewardFame = c.fame, rewardCareer = "adventure", rewardXp = 60 + i * 60 } :: Quest)
		prev = id
	end
	local cats = {
		{ cat = "explorer", name = "바다 너머의 이름들", label = "탐험가·항해가", n = 6, coins = 1200, fame = 40 },
		{ cat = "science", name = "별과 지도를 그린 사람들", label = "과학자·지도 제작자", n = 8, coins = 1500, fame = 50 },
		{ cat = "merchant", name = "돈이 흐르는 길", label = "상인·금융가", n = 5, coins = 1200, fame = 40 },
		{ cat = "pirate", name = "깃발 아래의 사람들", label = "해적·사략선장", n = 5, coins = 1200, fame = 40 },
		{ cat = "ruler", name = "왕관과 항구", label = "군주·정치가", n = 10, coins = 1800, fame = 60 },
		{ cat = "letters", name = "펜과 악보의 시대", label = "문학·음악가", n = 6, coins = 1200, fame = 40 },
	}
	for _, c in cats do
		table.insert(Quests, { id = "q_people_" .. c.cat, name = c.name, summary = string.format("%s %d명 기록하기", c.label, c.n), kind = "people", cat = c.cat, amount = c.n, rewardCoins = c.coins, rewardFame = c.fame, rewardCareer = "adventure", rewardXp = 120 } :: Quest)
	end
end

-- 인물과의 대화: 기록한 인물을 찾아 이야기를 듣는 연속 퀘스트
do
	local talks = {
		{ n = 5, name = "이야기 한 자락", coins = 300, fame = 10 },
		{ n = 20, name = "객석의 단골", coins = 1000, fame = 30 },
		{ n = 50, name = "살아 있는 구술사", coins = 3000, fame = 80 },
	}
	local prev: string? = nil
	for i, c in talks do
		local id = "q_talk_" .. i
		table.insert(Quests, { id = id, name = c.name, summary = string.format("기록한 인물 %d명과 대화하기", c.n), kind = "people_talk", amount = c.n, after = prev, rewardCoins = c.coins, rewardFame = c.fame, rewardCareer = "adventure", rewardXp = 50 + i * 50 } :: Quest)
		prev = id
	end
end

-- 항구 치안: 순찰로 항구를 안정시키는 연속 퀘스트
do
	local rounds = {
		{ n = 3, name = "순찰의 첫걸음", coins = 400, fame = 12 },
		{ n = 10, name = "항구의 파수꾼", coins = 1500, fame = 40 },
		{ n = 25, name = "바다의 치안관", coins = 4000, fame = 100 },
	}
	local prev: string? = nil
	for i, c in rounds do
		local id = "q_order_" .. i
		table.insert(Quests, { id = id, name = c.name, summary = string.format("항구 순찰대 %d번 보내기", c.n), kind = "order_patrol", amount = c.n, after = prev, rewardCoins = c.coins, rewardFame = c.fame, rewardCareer = "adventure", rewardXp = 60 + i * 60 } :: Quest)
		prev = id
	end
end

-- 시대의 증인: 인류의 시대가 넘어가는 순간을 따라간다 (연속 퀘스트)
do
	local names = { "대항해의 문", "과학 혁명의 증인", "계몽의 빛", "증기의 새벽" }
	local prev: string? = nil
	for i, nm in names do
		local id = "q_era_" .. (i + 1)
		table.insert(Quests, {
			id = id, name = nm, summary = "시대의 증인 " .. i .. "/" .. #names .. " — 인류의 시대가 " .. nm .. "에 이르기까지 지식을 이해하기 (지식 트리)",
			kind = "era", amount = i + 1, after = prev, rewardCoins = 1500 * i, rewardFame = 40 * i, rewardCareer = "adventure", rewardXp = 150 * i,
		} :: Quest)
		prev = id
	end
end

-- [입문 의뢰] 기존 서막과 독립적인 담당자별 선택 임무.
table.insert(Quests, { id = "intro_admiral_1", name = "첫 출항 명령", summary = "다른 항구 한 곳에 도착하기", kind = "visit", amount = 2, difficulty = 1,
	starterGiver = "battle", starterTab = "route", speaker = "제독", speakerRole = "입문 의뢰", line = "해도에서 가까운 항구를 선택하고 보급과 항로 위험을 확인한 뒤 출항하게.",
	problem = "해도에서 가까운 항구를 선택하고 보급과 항로 위험을 확인한 뒤 출항하게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "새로운 항구의 방문 기록을 확인했다. 길드 서기에게 첫 판매 이익을 보고하게.",
	rewardCoins = 80, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_guild_1" })
table.insert(Quests, { id = "intro_admiral_2", name = "첫 승리 보고", summary = "해전에서 한 번 승리하기", kind = "win", amount = 1, difficulty = 1,
	starterGiver = "battle", starterTab = "battle", speaker = "제독", speakerRole = "입문 의뢰", line = "선체와 선원 상태를 확인하고 낮은 위험도의 해전에 나가게. 위험하면 후퇴해도 된다.",
	problem = "선체와 선원 상태를 확인하고 낮은 위험도의 해전에 나가게. 위험하면 후퇴해도 된다.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "승리 기록을 확인했다. 조선공에게 가서 전투 뒤 선체를 점검하고 손상된 곳을 수리하게.",
	rewardCoins = 140, rewardFame = 4, rewardCareer = "battle", rewardXp = 10, after = "intro_guild_2" })
table.insert(Quests, { id = "intro_palace_1", name = "항구의 목소리", summary = "인물과 한 번 대화하기", kind = "people_talk", amount = 1, difficulty = 1,
	starterGiver = "diplomacy", starterTab = "harbor", speaker = "왕궁 서기관", speakerRole = "입문 의뢰", line = "왕궁은 상인과 항해자가 직접 들은 이야기를 원한다. 항구의 인물과 대화해 보게.",
	problem = "왕궁은 상인과 항해자가 직접 들은 이야기를 원한다. 항구의 인물과 대화해 보게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "인물 대화 기록을 받았다. 다음에는 항해자로서 명성을 쌓아 보게.",
	rewardCoins = 50, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_scholar_2" })
table.insert(Quests, { id = "intro_palace_2", name = "선장의 명성", summary = "명성 15에 도달하기", kind = "starter_fame", amount = 15, difficulty = 1,
	starterGiver = "diplomacy", starterTab = "quest", speaker = "왕궁 서기관", speakerRole = "입문 의뢰", line = "작위에 앞서 신뢰를 쌓게. 의뢰와 발견을 통해 명성을 얻는 것이 첫걸음이다.",
	problem = "작위에 앞서 신뢰를 쌓게. 의뢰와 발견을 통해 명성을 얻는 것이 첫걸음이다.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "명성이 기준에 도달했다. 작위와 외교는 기존 왕궁 규칙에 따라 진행할 수 있다.",
	rewardCoins = 100, rewardFame = 3, rewardCareer = "adventure", rewardXp = 10, after = "intro_palace_1" })
table.insert(Quests, { id = "intro_scholar_1", name = "첫 현장 기록", summary = "현장 탐험 한 번 완료하기", kind = "starter_explore", amount = 1, difficulty = 1,
	starterGiver = "scholar", starterTab = "explore", speaker = "학자", speakerRole = "입문 의뢰", line = "가까운 탐험지에서 관찰과 조사를 해 보게. 추측 대신 직접 얻은 기록이 필요하다.",
	problem = "가까운 탐험지에서 관찰과 조사를 해 보게. 추측 대신 직접 얻은 기록이 필요하다.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "탐험 기록을 받았다. 이제 발견한 지식을 보고하고 지상전과 백과 기록도 이어가게.",
	rewardCoins = 70, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_yard_2" })
table.insert(Quests, { id = "intro_scholar_2", name = "기록의 가치", summary = "지식 한 가지 이해하기", kind = "understand", amount = 1, difficulty = 1,
	starterGiver = "scholar", starterTab = "scholar", speaker = "학자", speakerRole = "입문 의뢰", line = "발견한 지식 가운데 보고할 수 있는 것을 학자에게 제출하게.",
	problem = "발견한 지식 가운데 보고할 수 있는 것을 학자에게 제출하게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "첫 지식 이해를 확인했다. 왕궁 서기관에게 항해 기록을 전하고, 연구소에서 기술 연구도 시작할 수 있다.",
	rewardCoins = 100, rewardFame = 3, rewardCareer = "adventure", rewardXp = 10, after = "intro_scholar_1" })
table.insert(Quests, { id = "intro_tavern_1", name = "함께 떠날 사람", summary = "동료 한 명 영입하기", kind = "starter_crew", amount = 1, difficulty = 1,
	starterGiver = "board", starterTab = "recruit", speaker = "주점 주인", speakerRole = "입문 의뢰", line = "혼자 모든 일을 할 수는 없지. 동료의 직업과 특기를 보고 함께할 사람을 골라 보게.",
	problem = "혼자 모든 일을 할 수는 없지. 동료의 직업과 특기를 보고 함께할 사람을 골라 보게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "동료 명단을 확인했네. 이제 배에서 맡을 일을 정해 주게.",
	rewardCoins = 50, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10 })
table.insert(Quests, { id = "intro_tavern_2", name = "각자의 자리", summary = "동료 한 명을 직책에 배치하기", kind = "starter_station", amount = 1, difficulty = 1,
	starterGiver = "board", starterTab = "crew", starterPage = "station", speaker = "주점 주인", speakerRole = "입문 의뢰", line = "동료 관리에서 직업에 맞는 직책과 지원 기술을 확인하고 배치하게.",
	problem = "동료 관리에서 직업에 맞는 직책과 지원 기술을 확인하고 배치하게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "직책 배치를 확인했네. 길드 서기에게 첫 화물 의뢰를 받고, 주점 카드 교관에게도 들러 보게.",
	rewardCoins = 60, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_tavern_1" })
table.insert(Quests, { id = "intro_guild_1", name = "첫 화물 장부", summary = "상품 한 개 이상 보유하기", kind = "starter_cargo", amount = 1, difficulty = 1,
	starterGiver = "market", starterTab = "trade", speaker = "길드 서기", speakerRole = "입문 의뢰", line = "교역소에서 가격과 빈 화물칸을 확인하고 부담 없는 상품을 골라 사 보게. 흥정도 시도해 보게.",
	problem = "교역소에서 가격과 빈 화물칸을 확인하고 부담 없는 상품을 골라 사 보게. 흥정도 시도해 보게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "화물 장부를 확인했다. 제독에게 출항 명령을 받고 다른 항구의 시세를 비교하게.",
	rewardCoins = 60, rewardFame = 2, rewardCareer = "trade", rewardXp = 10, after = "intro_tavern_2" })
table.insert(Quests, { id = "intro_guild_2", name = "첫 교역 이익", summary = "누적 교역 이익 10코인 달성하기", kind = "starter_profit", amount = 10, difficulty = 1,
	starterGiver = "market", starterTab = "trade", speaker = "길드 서기", speakerRole = "입문 의뢰", line = "항로별 예상 이익을 비교하고 상품을 판매하게. 구매가와 관세를 함께 살펴보게.",
	problem = "항로별 예상 이익을 비교하고 상품을 판매하게. 구매가와 관세를 함께 살펴보게.", cause = "신임 선장의 첫 항해 기록을 확인하는 입문 의뢰다.", result = "실제 교역 이익을 확인했다. 제독의 해상전 의뢰를 받고, 길드 계약과 은행 업무도 선택할 수 있다.",
	rewardCoins = 110, rewardFame = 3, rewardCareer = "trade", rewardXp = 10, after = "intro_admiral_1" })

table.insert(Quests, { id = "intro_yard_1", name = "전투 뒤의 정비", summary = "기함 선체를 최대 내구도로 정비하기", kind = "starter_repair", amount = 1, difficulty = 1, starterGiver = "harbor", starterTab = "yard", speaker = "조선공", speakerRole = "입문 의뢰", line = "제독의 전투 보고를 받았다. 손상된 선체를 수리하고, 손상되지 않았다면 정비 상태를 확인하게.", problem = "제독의 전투 보고를 받았다. 손상된 선체를 수리하고, 손상되지 않았다면 정비 상태를 확인하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "선체 상태를 확인했다. 다음 항해를 위해 보급품도 챙기게.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_admiral_2" })
table.insert(Quests, { id = "intro_yard_2", name = "다음 항해의 보급", summary = "보급품을 5개 이상 확보하기", kind = "starter_supply", amount = 5, difficulty = 1, starterGiver = "harbor", starterTab = "yard", speaker = "조선공", speakerRole = "입문 의뢰", line = "탐험을 떠나기 전에 식량과 물을 확보하게.", problem = "탐험을 떠나기 전에 식량과 물을 확보하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "보급 상태를 확인했다. 학자의 탐험 의뢰를 수행할 준비가 됐다.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_yard_1" })
table.insert(Quests, { id = "intro_card_1", name = "선원들의 카드판", summary = "연습용 대여 덱 확인하기", kind = "starter_deck", amount = 1, difficulty = 1, starterGiver = "gwent", starterTab = "gwent", speaker = "카드 교관", speakerRole = "입문 의뢰", line = "교관이 빌려 준 덱으로 근접·사격·특수 카드의 자리를 확인하자. 내 카드로 저장되지는 않는다.", problem = "교관이 빌려 준 연습용 덱을 확인해 보자.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "덱을 확인했다. 연습전으로 규칙을 익히자.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_tavern_2" })
table.insert(Quests, { id = "intro_card_2", name = "세 판의 승부", summary = "카드 연습전에서 승리하기", kind = "starter_practice", amount = 1, difficulty = 1, starterGiver = "gwent", starterTab = "gwent", speaker = "카드 교관", speakerRole = "입문 의뢰", line = "세 판 중 두 판을 이기는 연습전에서 카드 배분을 익히게.", problem = "세 판 중 두 판을 이기는 연습전에서 카드 배분을 익히게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "연습전 승리가 확인됐다. 실전 상대가 기다린다.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_card_1" })
table.insert(Quests, { id = "intro_card_3", name = "첫 실전 카드 대결", summary = "입문 대결 한 번 승리하기", kind = "starter_event", amount = 1, difficulty = 1, starterGiver = "gwent", starterTab = "gwent", speaker = "카드 교관", speakerRole = "입문 의뢰", line = "내 덱이 준비되면 그대로, 아니면 교관의 대여 덱으로 이번 입문 대결에 나서자.", problem = "대여 덱은 이 의뢰에서만 쓰며 내 카드로 지급되지 않는다.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "실제 대결 승리를 확인했다.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_card_2" })
table.insert(Quests, { id = "intro_haggle_1", name = "상인의 저울", summary = "흥정 미니게임 한 번 성공하기", kind = "starter_event", amount = 1, difficulty = 1, starterGiver = "harbor", starterTab = "trade", speaker = "길드 서기", speakerRole = "입문 의뢰", line = "첫 화물을 산 선장이라면 다음 주문은 흥정으로 가격을 낮춰 보게.", problem = "첫 화물을 산 선장이라면 다음 주문은 흥정으로 가격을 낮춰 보게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "흥정 성공을 기록했다. 다음 교역에 활용하게.", loreCardId = "lang_ledger", rewardCoins = 60, rewardFame = 2, rewardCareer = "trade", rewardXp = 10, after = "intro_guild_1" })
table.insert(Quests, { id = "intro_contract_1", name = "신뢰의 운송 계약", summary = "정식 길드 운송 계약 한 건 납품하기", kind = "starter_event", amount = 1, difficulty = 1, starterGiver = "market", starterTab = "market", speaker = "길드 서기", speakerRole = "입문 의뢰", line = "교역 이익을 확인했다. 길드가 있는 항구에서 정식 계약을 받아 기한 안에 납품하게.", problem = "교역 이익을 확인했다. 길드가 있는 항구에서 정식 계약을 받아 기한 안에 납품하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "정식 납품 기록을 확인했다.", loreCardId = "finance_bill_exchange", rewardCoins = 60, rewardFame = 2, rewardCareer = "trade", rewardXp = 10, after = "intro_guild_2" })
table.insert(Quests, { id = "intro_land_1", name = "검술의 첫걸음", summary = "지상 전투 최고 연타 2회 달성하기", kind = "starter_streak", amount = 2, difficulty = 1, starterGiver = "explore", starterTab = "explore", speaker = "탐험 교관", speakerRole = "입문 의뢰", line = "현장 탐험에서 위험한 적을 만나면 공격을 피하고 빈틈을 노려 연타를 이어 가게.", problem = "현장 탐험에서 위험한 적을 만나면 공격을 피하고 빈틈을 노려 연타를 이어 가게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "실제 연타 기록을 확인했다.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_scholar_1" })
table.insert(Quests, { id = "intro_research_1", name = "지식을 기술로", summary = "기술 하나 연구 완료하기", kind = "starter_research", amount = 1, difficulty = 1, starterGiver = "tech", starterTab = "tech", speaker = "학자", speakerRole = "입문 의뢰", line = "보고한 지식이 실제 기술의 바탕이 된다. 조건과 비용을 살펴 연구하게.", problem = "보고한 지식이 실제 기술의 바탕이 된다. 조건과 비용을 살펴 연구하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "연구 기록을 확인했다.", loreCardId = "phi_scientific_method", rewardCoins = 60, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_scholar_2" })
table.insert(Quests, { id = "intro_bank_1", name = "첫 예금 장부", summary = "은행에 10코인 이상 예금하기", kind = "starter_deposit", amount = 10, difficulty = 1, starterGiver = "harbor", starterTab = "harbor", starterPage = "finance", speaker = "은행원", speakerRole = "입문 의뢰", line = "교역에서 얻은 돈의 일부를 은행이 있는 항구에 맡겨 보게.", problem = "교역에서 얻은 돈의 일부를 은행이 있는 항구에 맡겨 보게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "예금 잔액을 확인했다. 필요할 때 인출하고 대출 이자도 비교하게.", loreCardId = "finance_bill_exchange", rewardCoins = 60, rewardFame = 2, rewardCareer = "trade", rewardXp = 10, after = "intro_guild_2" })
table.insert(Quests, { id = "intro_title_1", name = "첫 작위", summary = "기존 왕궁 알현으로 첫 작위 받기", kind = "starter_title", amount = 1, difficulty = 1, starterGiver = "diplomacy", starterTab = "harbor", speaker = "왕궁 서기관", speakerRole = "입문 의뢰", line = "명성이나 그 나라의 실제 공헌 기록이 충분한지 확인한 뒤 알현하게.", problem = "명성 기준 또는 실제 현지 공헌 중 하나를 충족해야 한다.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "정식 작위 기록을 확인했다.", loreCardId = "law_code_interpretation", rewardCoins = 60, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_palace_2" })
table.insert(Quests, { id = "intro_war_1", name = "함대와 함께", summary = "함대전 한 번 완수하기", kind = "starter_war", amount = 1, difficulty = 1, starterGiver = "war", starterTab = "war", speaker = "제독", speakerRole = "입문 의뢰", line = "선단과 전투 직업 수준을 갖췄다면 해역의 추천 작전에 참가하게.", problem = "선단과 전투 직업 수준을 갖췄다면 해역의 추천 작전에 참가하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "함대전 완수 기록을 확인했다.", loreCardId = "geo_pirate_waters", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_admiral_2" })
table.insert(Quests, { id = "intro_codex_1", name = "나의 발견 장부", summary = "지식카드 3장 발견하기", kind = "discover", amount = 3, difficulty = 1, starterGiver = "scholar", starterTab = "encyclopedia", speaker = "학자", speakerRole = "입문 의뢰", line = "발견 기록을 백과에서 분야별로 비교하고 다음 탐험을 계획하게.", problem = "발견 기록을 백과에서 분야별로 비교하고 다음 탐험을 계획하게.", cause = "앞 의뢰의 경험을 다음 항해에 활용한다.", result = "발견 카드 세 장을 확인했다.", loreCardId = "bot_herbarium", rewardCoins = 60, rewardFame = 2, rewardCareer = "adventure", rewardXp = 10, after = "intro_scholar_1" })

table.insert(Quests, { id = "intro_yard_3", name = "파도를 견디는 선체", summary = "기함 선체 보강 1단계 이상", kind = "starter_plating", amount = 1, difficulty = 1, starterGiver = "harbor", starterTab = "yard", starterPage = "refit", speaker = "조선공", speakerRole = "입문 의뢰", line = "수리만으로는 거친 바다를 견디기 어렵네. 조선소 개조에서 선체 보강의 가격과 화물칸 변화를 비교하고 보강하게.", problem = "수리만으로는 거친 바다를 견디기 어렵네. 조선소 개조에서 선체 보강의 가격과 화물칸 변화를 비교하고 보강하게.", cause = "앞 의뢰에서 배운 경험을 다음 항해에 활용한다.", result = "보강된 선체를 확인했다. 무게와 내구도의 균형을 살펴 다음 항해를 준비하게.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_yard_1" })
table.insert(Quests, { id = "intro_gear_1", name = "선장의 장비함", summary = "보유한 장비 한 개 이상 장착하기", kind = "starter_gear", amount = 1, difficulty = 1, starterGiver = "status", starterTab = "status", starterPage = "gear", speaker = "장비 담당자", speakerRole = "입문 의뢰", line = "항해 도구마다 효과가 다르네. 선장실 장비에서 명성 조건과 가격, 성능을 비교해 필요한 장비를 장착하게.", problem = "항해 도구마다 효과가 다르네. 선장실 장비에서 명성 조건과 가격, 성능을 비교해 필요한 장비를 장착하게.", cause = "앞 의뢰에서 배운 경험을 다음 항해에 활용한다.", result = "장착된 장비를 확인했다. 상황에 따라 장비를 바꾸면 항해에 도움이 된다.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "trade", rewardXp = 10, after = "intro_guild_2" })
table.insert(Quests, { id = "intro_support_1", name = "동료의 재능", summary = "영입한 동료를 추천 직책에 배치하기", kind = "starter_support", amount = 1, difficulty = 1, starterGiver = "board", starterTab = "crew", starterPage = "station", speaker = "주점 주인", speakerRole = "입문 의뢰", line = "동료를 영입하고 동료 관리에서 추천 직책에 배치하게. 자기 직책을 맡은 동료는 능력을 자동으로 발휘한다네.", problem = "동료를 영입하고 동료 관리에서 추천 직책에 배치하게. 자기 직책을 맡은 동료는 능력을 자동으로 발휘한다네.", cause = "앞 의뢰에서 배운 경험을 다음 항해에 활용한다.", result = "추천 직책 배치를 확인했네. 다음 해전에서 동료의 자동 지원을 경험해 보게.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_tavern_2" })
table.insert(Quests, { id = "intro_mastery_1", name = "손에 익은 무기", summary = "무기 숙련 경험치 1 이상 획득하기", kind = "starter_mastery", amount = 1, difficulty = 1, starterGiver = "scholar", starterTab = "status", starterPage = "skills", speaker = "학자", speakerRole = "입문 의뢰", line = "지상 전투에서 무기를 익혀 보게. 선장실 성장·숙련에서 사용한 무기의 경험치와 다음 단계 조건을 확인할 수 있네.", problem = "지상 전투에서 무기를 익혀 보게. 선장실 성장·숙련에서 사용한 무기의 경험치와 다음 단계 조건을 확인할 수 있네.", cause = "앞 의뢰에서 배운 경험을 다음 항해에 활용한다.", result = "누적 무기 숙련 기록을 확인했다. 훈련을 이어 가며 새로운 단계에 도전하게.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_land_1" })
table.insert(Quests, { id = "intro_cannon_1", name = "새로운 함포", summary = "기본 함포가 아닌 함포 장착하기", kind = "starter_cannon", amount = 1, difficulty = 1, starterGiver = "battle", starterTab = "yard", starterPage = "refit", speaker = "제독", speakerRole = "입문 의뢰", line = "해전에 대비해 조선소 개조에서 함포의 공격 보너스와 무게, 가격을 비교한 뒤 기함에 장착하게.", problem = "해전에 대비해 조선소 개조에서 함포의 공격 보너스와 무게, 가격을 비교한 뒤 기함에 장착하게.", cause = "앞 의뢰에서 배운 경험을 다음 항해에 활용한다.", result = "새 함포 장착을 확인했다. 다음 출격에서 사격의 차이를 익히게.", loreCardId = "relic_ship_log", rewardCoins = 60, rewardFame = 2, rewardCareer = "battle", rewardXp = 10, after = "intro_yard_3" })

-- 서막 메인 퀘스트: 시작 국가별 4장 (PrologueQuests.luau)
local Prologue = require(script.Parent.PrologueQuests)
for _, pq in Prologue.Quests do
	table.insert(Quests, pq :: Quest)
end
-- 시작 국가별 학자 이야기 (서막 4장 이후)
local ScholarQ = require(script.Parent.ScholarQuests)
for _, sq in ScholarQ.Quests do
	table.insert(Quests, sq :: Quest)
end

-- 인과관계로 이어지는 장 이야기 (교역 → 탐험 → 해전 → 선택 → 결과)
local Chapters = require(script.Parent.StoryChapters)
for _, cq in Chapters.Quests do
	table.insert(Quests, cq :: Quest)
end

-- [길드 허가증 의뢰 · 2026-11-28 오너 지시] 항구마다: 그 항구가 필요로 하는 물건을 가져다주면 길드가 믿고 특산품·명품을 판다.
-- (특산품 잠금 규칙: Services/Trade.luau lockOf). 주점 게시판에서 그 항구에 있을 때 보인다.
do
	local PortsData = require(script.Parent.Ports) :: any
	local ids = {}
	for id in PortsData.Ports do table.insert(ids, id) end
	table.sort(ids)
	for _, portId in ids do
		local port = PortsData.Ports[portId]
		if type(port.produces) == "table" and #port.produces >= 1 and type(port.demands) == "table" then
			local need = nil
			for _, g in port.demands do
				if not table.find(port.produces, g) and PortsData.Goods[g] then need = g; break end
			end
			if need then
				local goodName = PortsData.Goods[need].name
				local special = PortsData.Goods[port.produces[1]] and PortsData.Goods[port.produces[1]].name or "특산품"
				table.insert(Quests, {
					id = "permit_" .. portId, name = port.name .. " 길드 허가증",
					summary = string.format("길드 허가증 — %s 6개를 %s에 납품", goodName, port.name), kind = "deliver",
					goodId = need, portId = portId, amount = 6, rewardPermit = portId, afterPrologue = true,
					problem = string.format("%s 상인 길드는 낯선 선장에게 %s 같은 특산품을 넘기지 않는다.", port.name, special),
					cause = string.format("믿을 만한 거래 기록이 없다. 마침 길드는 %s이(가) 모자라 애를 먹고 있다.", goodName),
					result = string.format("길드 허가증을 받아 %s의 특산품과 명품을 살 수 있다.", port.name),
					story = string.format("%s 길드 서기가 장부를 덮는다. \"우리 특산품은 아무에게나 안 팔아요. 다만 요즘 %s이(가) 모자라서… 그걸 구해 오는 선장이라면 믿을 수 있겠죠.\"", port.name, goodName),
					rewardCoins = 200, rewardFame = 8, rewardCareer = "trade", rewardXp = 50,
				} :: Quest)
			end
		end
	end
end

-- [대륙 카드 획득] 일반 퀘스트·서막 자동 지급에 섞지 않는 현지 도전.
local CardAcquisition = require(script.Parent.CardAcquisition) :: any
for _, arc in CardAcquisition.CompanionStories do
	local join=arc.join
	table.insert(Quests,{
		id=arc.joinQuest,name=join.name,portId=arc.home,storyEventAfter=arc.scene,story=join.beat,result=join.ending,
		kind=if join.site then "discover_card" else "deliver",
		exploreSite=join.site,cardId=join.card,goodId=join.good,amount=join.amount or 1,summary=join.hint,strand="companion",
		rewardCoins=0,rewardFame=0,rewardXp=0,
	} :: Quest)
end
for _, route in CardAcquisition.Challenges do
	local region = route.region
	table.insert(Quests, {
		id = route.id, name = route.name, summary = route.summary or "항해 · 교역 · 지상 탐험 · 해전 · 진영 대결",
		story = CardAcquisition.routeOpening(route), result = CardAcquisition.routeEnding(route),
		kind = "duel_leader", amount = #CardAcquisition.steps(route), portId = route.port, leaderId = route.leader, duelFaction = route.duelFaction or region,
		cardAcquisitionRegion = region, battleCardRewardId = route.reward, cardAcquisitionPaused = route.proofPending==true, afterPrologue = true, difficulty = route.difficulty or 4,
		rewardCoins = 0, rewardFame = 0, rewardXp = 0,
	} :: Quest)
end

-- [왕궁 밀서] 왕궁의 옛 대사 보상과 중복되지 않는 서신→첫 현장 행동→귀환→보고 의뢰.
-- 실제 외레순과 코펜하겐을 배경으로 한 게임 창작 의뢰이며 특정 왕령을 재현하지 않는다.
table.insert(Quests, {
	id = "q_royal_sound_survey", name = "봉인된 외레순 측량", summary = "외레순 해협에서 최종 구역을 마치고 코펜하겐 왕궁에 보고",
	kind = "court_survey", portId = "copenhagen", exploreSite = "copenhagen_sound", difficulty = 2, amount = 1, strand = "person",
	courtLetter = { legacyId = "royal_1", fame = 60, investment = 1800, observation = "site_copenhagen_castle" },
	leadSource = "왕궁 비공개 서신", guide = "왕실 서기관",
	story = "왕실 서기관의 봉인 서신. 서로 다른 해협 기록 때문에 선박들이 같은 여울 앞에서 멈춥니다. 크론보르 성 앞 해협에서 기준 지점을 확인한 뒤 그 기록을 궁정에 전하십시오.",
	cause = "외레순 해협은 실제 지명입니다. 서신과 갈등은 이 게임의 창작 이야기입니다.",
	result = "왕실 서기관과 귀환 기록을 대조해 외레순 해협 측량도를 왕궁 장부에 남겼다.",
	rewardCoins = 300, rewardFame = 10, rewardXp = 0, rewardCardId = "geo_sound_survey", loreCardId = "geo_sound_survey",
})

-- Portobelo is an independent early episode, not the historical Potosi discovery.
local PortobeloSilver = require(script.Parent.PortobeloSilverEpisode)
for _, quest in PortobeloSilver.Quests do table.insert(Quests, quest :: Quest) end

-- 독립 현장 이야기. 보상은 기존 지식 발견과 경험치·코인, 배틀 카드 직접 지급 없음.
table.insert(Quests, { id="q_side_calicut_drain_1", name="뿌리까지 젖은 덩굴", routeName="비가 그친 뒤의 젖은 밭", leadSource="캘리컷 학자의 현장 메모", difficulty=1, kind="discover_card", portId="calicut", exploreSite="calicut_pepper", cardId="bot_pepper_vine", amount=1, strand="history", summary="캘리컷 후추밭에서 덩굴의 뿌리와 지지대를 확인", story="비가 그쳤는데 아미나의 후추밭 아래쪽만 계속 물에 잠겨 있다. 밭 주인은 늙은 지지나무가 물길을 눌렀다며 베자고 한다. 아미나의 일거리가 걸렸다. 후추 덩굴이 타고 오른 지지대와 줄기가 땅에 닿는 자리를 나란히 살피자.", result="덩굴은 나무에 기대어 올라갔고, 물에 잠긴 쪽에서도 나무에 묶인 줄은 그대로였다. 뿌리 주변 흙만 오랫동안 젖어 있다. 나무를 베기 전에 물이 어디서 오는지 확인하는 게 먼저다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30 } :: Quest)
table.insert(Quests, { id="q_side_calicut_drain_2", name="같은 비를 맞은 두 밭", routeName="비가 그친 뒤의 젖은 밭", leadSource="캘리컷 학자의 현장 메모", difficulty=2, kind="discover_card", portId="calicut", exploreSite="calicut_vasco", cardId="geo_monsoon", amount=1, strand="history", summary="캘리컷 해안에서 몬순을 확인하고 물이 오래 남은 이유를 비교", story="아미나는 위아래 밭이 같은 비를 맞았다고 한다. 캘리컷 해안에서 몬순 바람과 우기 기록을 확인하자. 비만 원인이라면 바람을 맞은 두 밭에서 왜 물이 빠지는 시각이 달랐을까?", result="계절풍은 비가 오는 때를 설명하지만 아래 밭만 젖은 것까지 설명하지 못한다. 해안 기록을 들고 돌아온 아미나가 옛 배수로가 짐길 아래로 이어졌던 걸 떠올렸다. 길을 넓히면서 돌로 막은 자리를 찾을 차례다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_calicut_drain_1" } :: Quest)
table.insert(Quests, { id="q_side_calicut_drain_3", name="베지 않고 남겨 둔 나무", routeName="비가 그친 뒤의 젖은 밭", leadSource="캘리컷 학자의 현장 메모", difficulty=3, kind="discover_card", portId="calicut", exploreSite="calicut_pepper", cardId="bot_coconut", amount=1, strand="history", summary="후추밭에서 코코넛나무의 역할과 막힌 배수로를 확인", story="코코넛나무 아래로 이어진 젖은 자국을 따라간다. 덩굴이 나무에 기대 자라는 자리와 물이 고이기 시작하는 자리를 구분해 기록하자. 막힌 곳은 나무뿌리 쪽인지, 새 짐길을 받치는 돌 아래인지 확인해야 한다.", result="물은 새로 놓은 짐길의 돌턱에서 멈췄다. 밭 주인은 나무에 친 벌목 표시를 지우고, 일꾼들과 돌턱 옆으로 물이 빠질 틈을 냈다. 아미나는 빈 바구니를 어깨에 걸고 웃었다. 아직 익지 않았는데 팔라고 재촉하는 사람이 오늘은 없었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_calicut_drain_2" } :: Quest)

table.insert(Quests, { id="q_side_marseille_linen_1", name="비누 냄새가 밴 종이", routeName="말라 버린 세탁표", leadSource="마르세유 주점의 접힌 세탁표", difficulty=1, kind="discover_card", portId="marseille", exploreSite="auto_chemistry_marseille_low", cardId="chem_soap", amount=1, strand="history", summary="마르세유 실험실에서 젖은 종이와 마른 천의 표시를 비교", story="세탁부 마농은 약초를 넣지 않은 천을 병원 몫으로 따로 말렸다. 그런데 표가 바뀐 탓에 어느 꾸러미인지 알 수 없다. 학자의 실험실에서 비눗물에 닿은 종이와 마른 천에 남은 흔적을 비교하자.", result="종이의 먹줄은 젖자 번졌지만 천 가장자리의 바느질은 남았다. 냄새나 종이만으로는 주인을 정할 수 없다. 마농은 향을 센다고 손님이 꾸러미를 뒤적인 일도 있었다고 말한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_weather_marseille_low",cardId="wx_sea_breeze"} } :: Quest)
table.insert(Quests, { id="q_side_marseille_linen_2", name="보라색 다발은 곁에 있었다", routeName="말라 버린 세탁표", leadSource="마르세유 주점의 접힌 세탁표", difficulty=2, kind="discover_card", portId="marseille", exploreSite="provence_fields", cardId="bot_lavender", amount=1, strand="history", summary="프로방스에서 라벤더 다발과 천 사이에 향이 옮는지 관찰", story="장터 상인은 자기 천에서 라벤더 향이 난다며 병원 쪽 꾸러미를 가져가려 한다. 프로방스의 라벤더 밭에서 마른 다발 옆에 놓아 둔 천과 향을 넣어 접은 천을 따로 살펴보자.", result="다발 곁에 잠깐 놓인 천에도 향이 남았다. 마농은 상인의 말을 거짓으로 몰지 않고, 자기만 아는 실밥 자국이라면 두 몫을 가를 수 있다고 생각한다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_marseille_linen_1" } :: Quest)
table.insert(Quests, { id="q_side_marseille_linen_3", name="향 대신 매듭 하나", routeName="말라 버린 세탁표", leadSource="마르세유 주점의 접힌 세탁표", difficulty=3, kind="discover_card", portId="marseille", exploreSite="auto_medicine_marseille_low", cardId="med_herb_garden", amount=1, strand="history", summary="마르세유 병원에서 약초 천과 세탁물을 구분하는 표식 확인", story="병원 정원 관리인은 약초 자루를 내용물에 따라 다른 매듭으로 구분한다. 관리인과 함께 남은 두 꾸러미의 안쪽 바느질을 보자. 마농은 병원 천에만 안으로 접은 모서리를 남겼다고 한다.", result="병원 몫에는 접힌 모서리 열두 장이 있었다. 마농과 상인은 서로 천을 돌려주고 장부 옆에 새 매듭 견본을 매달았다. 다음 바람이 골목을 훑을 때, 종이는 날아가도 표시가 남는다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_marseille_linen_2" } :: Quest)

table.insert(Quests, { id="q_side_lisbon_blank_map_1", name="돌탑이 마지막으로 보인 때", routeName="지도 끝에 남긴 흰 자리", leadSource="리스본 주점의 펼치지 못한 해도", difficulty=1, kind="discover_card", portId="lisbon", exploreSite="auto_relic_lisbon_low", cardId="relic_ship_log", amount=1, strand="history", summary="리스본 유물 조사에서 해도와 항해일지의 기준점을 대조", story="필사공 테레자는 선원 아버지가 일부러 먼 섬을 해도에서 뺐다는 항의를 받았다. 벨렝 탑을 지나 강어귀로 나간 기록을 항해일지에서 찾아, 관측한 곳과 그 뒤에 추정한 곳의 경계를 표시하자.", result="탑을 지나고 나서 일지의 문장이 짧아진다. 탑은 두 기록이 일치하지만 바다 쪽 수치는 증인이 다르다. 테레자는 기록이 없다는 것과 기록을 지웠다는 일을 구분하고 싶다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_site_lisbon_low",cardId="site_belem_tower"} } :: Quest)
table.insert(Quests, { id="q_side_lisbon_blank_map_2", name="자 하나로 닿을 수 없는 곳", routeName="지도 끝에 남긴 흰 자리", leadSource="리스본 주점의 펼치지 못한 해도", difficulty=2, kind="discover_card", portId="lisbon", exploreSite="auto_navigation_lisbon_low", cardId="nav_dead_reckoning", amount=1, strand="history", summary="리스본 항해 기록에서 방향·속력으로 추정한 위치와 관측한 위치를 비교", story="한 서기는 묵은 해도에 자를 대면 빈칸의 위치를 정확히 알 수 있다고 한다. 항해 기록실에서 방향과 속력으로 추정해 그린 항로를 보자. 서로 다른 항해일지가 왜 한 점에서 만나지 않는지 따져 보자.", result="방향도 속력도 추정값이었다. 물살을 다시 넣으면 두 선의 끝은 갈라진다. 그 거리만으로 섬 이름을 적거나 이미 그려졌던 섬을 찾았다고 말할 수는 없다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_lisbon_blank_map_1" } :: Quest)
table.insert(Quests, { id="q_side_lisbon_blank_map_3", name="빈칸을 옮겨 적는 사람", routeName="지도 끝에 남긴 흰 자리", leadSource="리스본 주점의 펼치지 못한 해도", difficulty=3, kind="discover_card", portId="lisbon", exploreSite="auto_mystery_lost_terra_incognita", cardId="lost_terra_incognita", amount=1, strand="history", summary="리스본 해도의 빈 부분을 확인하고 관측·추정·미확인 표기를 나눔", story="새 해도를 찾으러 온 사공은 흰 부분을 두면 사람들이 돈 주고 사지 않을 거라 걱정한다. 테레자는 해도 끝의 빈 공간을 직접 확인해 보고, 비워 둔 자리에 어떤 범위까지 설명을 써도 되는지 함께 정하자고 한다.", result="새 해도에는 ‘관측 없음’이라는 글과 일지의 기준점이 함께 남았다. 사공은 완성된 지도를 받으면서 아버지 이름 옆에 적힌 항의를 접었다. 누군가 그 바다를 다시 돌아올 때까지 흰 자리는 그대로다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_lisbon_blank_map_2" } :: Quest)

table.insert(Quests, { id="q_side_seville_watermark_1", name="물 위에 남은 마개", routeName="물금이 두 개 난 장부", leadSource="세비야 길드 서기의 번역 메모", difficulty=1, kind="discover_card", portId="seville", exploreSite="seville_groves", cardId="bot_cork_oak", amount=1, strand="history", summary="과달키비르 강변 숲에서 마개로 쓰인 코르크의 성질 확인", story="코르크 마개가 상자 표식과 함께 강변으로 밀려왔다. 품삯을 못 받은 짐꾼 이네스는 자신이 짐을 물에 넣었다는 소문부터 그만두었으면 한다. 과달키비르 강변의 코르크나무를 살펴, 떠온 마개가 통째로 잠긴 짐의 증거가 되는지 따져 보자.", result="코르크는 물 위에 남는다. 마개를 주운 곳만으로는 어떤 짐이 잠겼는지, 어디서 떠왔는지 알 수 없다. 이네스는 상자를 마지막으로 내린 카디스의 물금부터 보여 주겠다고 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_language_seville_low",cardId="lang_translation"} } :: Quest)
table.insert(Quests, { id="q_side_seville_watermark_2", name="드러났다 잠기는 돌", routeName="물금이 두 개 난 장부", leadSource="세비야 길드 서기의 번역 메모", difficulty=2, kind="discover_card", portId="cadiz", exploreSite="cadiz_bay", cardId="geo_tidal_flat", amount=1, strand="history", summary="카디스 만 갯벌에서 짐을 내리던 돌턱과 물때 확인", story="카디스에서 두 하역 인부가 같은 돌턱을 두고 한 명은 물속에, 다른 한 명은 흙 위에 있었다고 말한다. 둘 중 한 사람을 거짓말쟁이로 적기 전에 갯벌에서 바닥이 드러나는 길을 확인하자.", result="갯벌이 드러나는 자리에서는 한 돌턱도 물때에 따라 잠겼다 드러난다. 이네스는 장부 가장자리의 물금이 배가 아니라 서로 다른 때의 돌턱을 가리켰을 가능성을 짚는다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_seville_watermark_1" } :: Quest)
table.insert(Quests, { id="q_side_seville_watermark_3", name="같은 줄에 적지 않을 것", routeName="물금이 두 개 난 장부", leadSource="세비야 길드 서기의 번역 메모", difficulty=3, kind="discover_card", portId="seville", exploreSite="auto_shipbuilding_seville_low", cardId="ship_galleon_design", amount=1, strand="history", summary="세비야 조선소에서 배의 흘수 기록과 부두 물금을 구분", story="세비야 조선 장인은 배가 물에 잠기는 깊이와 부두에 물이 닿은 높이는 같은 항목이 아니라고 한다. 갈레온 견학 기록에서 배를 기준으로 삼는 눈금과 돌턱의 표식을 나란히 비교하자.", result="길드 서기는 배의 흘수와 부두의 물금을 다른 칸으로 나누고, 근거 없이 적은 짐꾼의 이름을 지웠다. 이네스는 품삯을 받아 들며 다음에 그 칸을 다시 보겠다고 했다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_seville_watermark_2" } :: Quest)
table.insert(Quests, { id="q_side_amsterdam_waterline_1", name="둑 안에만 남은 물", routeName="한밤중의 빈 모래시계", leadSource="암스테르담 학자의 관측 메모", difficulty=1, kind="discover_card", portId="amsterdam", exploreSite="amsterdam_polder", cardId="geo_polder", amount=1, strand="history", summary="간척지의 둑 안팎과 낮은 길의 물금 확인", story="둑지기 야네케는 자리를 비운 사이에 둑을 넘었다는 말을 듣고 밤 순찰에서 빠질 처지다. 그러나 물은 둑 안의 낮은 길에만 남았다. 간척지를 걸어 바깥 둑과 안쪽 배수로의 높이를 따로 기록하자.", result="바깥 둑을 넘었다는 흔적은 없고, 안쪽의 낮은 길에 물이 고였다. 야네케가 어두울 때 본 눈금이 정말 물금이었는지부터 살펴야 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_relic_amsterdam_low",cardId="relic_hourglass"} } :: Quest)
table.insert(Quests, { id="q_side_amsterdam_waterline_2", name="물속에서 꺾인 눈금", routeName="한밤중의 빈 모래시계", leadSource="암스테르담 학자의 관측 메모", difficulty=2, kind="discover_card", portId="amsterdam", exploreSite="auto_physics_amsterdam_low", cardId="phy_refraction", amount=1, strand="history", summary="암스테르담의 굴절 기록을 읽고 눈금이 보인 각도 비교", story="다른 둑지기는 물이 낮았다고 하고, 야네케는 같은 막대의 높은 눈금에 물이 닿았다고 한다. 물과 공기 사이에서 빛이 꺾이는 실험 기록을 조사하고, 눈이 막대를 본 위치를 그림에 표시하자.", result="비스듬히 본 물속 눈금의 위치는 흔들려 보일 수 있다. 둘의 증언을 거짓말로 판정할 근거가 없다. 다음에는 젖은 자국과 눈에 보인 높이를 구분해 기록하기로 한다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_amsterdam_waterline_1" } :: Quest)
table.insert(Quests, { id="q_side_amsterdam_waterline_3", name="천천히 도는 날개의 시간", routeName="한밤중의 빈 모래시계", leadSource="암스테르담 학자의 관측 메모", difficulty=3, kind="discover_card", portId="amsterdam", exploreSite="auto_architecture_amsterdam_low", cardId="arch_windmill", amount=1, strand="history", summary="암스테르담 건축 답사에서 풍차와 낮은 땅의 배수 작업 확인", story="둑지기 옆에서 일한 풍차 장인은 바람이 약해 물을 평소만큼 퍼 올리지 못했다고 털어놓는다. 간척지에서 쓰는 풍차의 구조를 조사하고 그 말이 둑 안의 고인 물을 설명하는지 비교하자.", result="순찰 장부에는 젖은 자국, 배수 작업, 관찰 시각을 나누어 적었다. 야네케는 다시 순찰을 맡았다. 다음 당번에게는 먼저 모래시계를 뒤집고 그 횟수부터 적으라고 했다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_amsterdam_waterline_2" } :: Quest)

table.insert(Quests, { id="q_side_london_stage_1", name="사라지는 흰 선", routeName="지워진 분필, 늦은 박수", leadSource="런던 주점의 극단 전단", difficulty=1, kind="discover_card", portId="london", exploreSite="london_chalk", cardId="min_chalk", amount=1, strand="history", summary="도버 백악 절벽에서 무대 표시에 쓴 백악 확인", story="극단의 막내 앨리스가 구두 바닥의 흰 자국을 보여 준다. 누가 박수 칠 때 서야 할 표시를 지운 줄 알았는데, 그날 바닥을 쓸었던 사람은 오히려 표식을 더 그렸다고 한다. 백악이 마찰에 어떻게 가루가 나는지 확인하자.", result="백악 표시는 신발과 빗자루가 지나가면 가루로 옮겨 갔다. 지우려 한 사람을 찾기 전에, 배우의 자리가 바뀌면 어떤 판자를 밟게 되는지 알아봐야 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_art_london_low",cardId="art_theater"} } :: Quest)
table.insert(Quests, { id="q_side_london_stage_2", name="왼쪽은 누구의 왼쪽인가", routeName="지워진 분필, 늦은 박수", leadSource="런던 주점의 극단 전단", difficulty=2, kind="discover_card", portId="london", exploreSite="auto_language_london_low", cardId="lang_dictionary", amount=1, strand="history", summary="런던 문서 보관소에서 무대 지시의 방향 표현을 비교", story="연습 대본 두 부가 나왔다. 하나엔 관객을 보고 왼쪽이라 했고 다른 하나에는 입구에서 왼쪽이라 적혀 있다. 문서 보관소에서 달리 쓰이는 방향 표현을 살펴보고, 두 사람이 어느 쪽을 보고 있었는지 비교하자.", result="배우와 무대 일꾼은 서로 반대쪽에서 방향을 읽었다. 앨리스는 지시문에 방향 대신 ‘문 옆’과 ‘막줄 옆’처럼 실제 자리를 적자고 했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_london_stage_1" } :: Quest)
table.insert(Quests, { id="q_side_london_stage_3", name="귀신에게 밀린 마지막 대사", routeName="지워진 분필, 늦은 박수", leadSource="런던 주점의 극단 전단", difficulty=3, kind="discover_card", portId="london", exploreSite="london_fields", cardId="bot_oak", amount=1, strand="history", summary="런던 근교에서 받침으로 쓰이는 참나무의 특성 확인", story="무대 일꾼이 흔들리는 판자를 걷어 보니, 밟을 때 끝이 들려 받침을 치고 있었다. 근교의 참나무를 살펴 교체할 받침의 목재와 결을 보고, 고친 날에는 배우가 다시 그 자리를 밟아 보게 하자.", result="발밑은 조용해졌다. 대신 막이 내리자 진짜로 늦은 박수가 들렸다. 앨리스는 그제야 마지막 대사를 끝까지 했고, 극단은 귀신에게 쓰려던 배역 이름을 빈칸으로 남겼다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_london_stage_2" } :: Quest)
table.insert(Quests, { id="q_side_copenhagen_eider_watch_1", name="비어 보이는 자리", routeName="빈 둥지의 약속", leadSource="코펜하겐 주점의 섬 방문 메모", difficulty=1, kind="discover_card", portId="copenhagen", exploreSite="copenhagen_eider_isle", cardId="zoo_eider", amount=1, strand="history", summary="솜털오리 섬에서 둥지를 건드리지 않고 새의 움직임 관찰", story="어린 사공 메테는 어른들이 낮에 섬을 훑고 빈 둥지라고 말하는 걸 들었다. 하지만 지난번엔 해가 기울 때 물에서 오리가 올라왔다. 둥지에 다가가지 말고 물가에 머무는 솜털오리를 먼저 확인하자.", result="사람이 온 뒤에도 물가에 남아 있던 오리가 한참 뒤 낮은 둔덕 뒤로 올라갔다. 그 순간 둥지가 비어 보였다는 말만으로 그 자리를 버렸다고 할 수는 없었다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="copenhagen_birch",cardId="bot_birch"} } :: Quest)
table.insert(Quests, { id="q_side_copenhagen_eider_watch_2", name="호박 조각이 닿은 모래", routeName="빈 둥지의 약속", leadSource="코펜하겐 주점의 섬 방문 메모", difficulty=2, kind="discover_card", portId="copenhagen", exploreSite="copenhagen_shore", cardId="min_amber", amount=1, strand="history", summary="외레순 해안에서 파도가 밀어 올린 호박과 부유물의 자리 확인", story="상인은 솜털을 더 보러 배를 대자고 재촉한다. 메테는 둥지와 떨어진 모래밭을 대신 살피기로 했다. 외레순 해안에서 가벼운 호박이 밀려온 선을 봐 두면 파도가 어디까지 닿는지 짐작할 수 있다.", result="호박과 마른 해초는 둔덕 쪽에만 있지 않았다. 메테는 파도가 낮을 때 건너기 쉬운 별도 모래턱을 표시했다. 첫 표식에 무리해서 배를 댈 이유가 줄었다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_copenhagen_eider_watch_1" } :: Quest)
table.insert(Quests, { id="q_side_copenhagen_eider_watch_3", name="깃발 하나는 기다리라는 뜻", routeName="빈 둥지의 약속", leadSource="코펜하겐 주점의 섬 방문 메모", difficulty=3, kind="discover_card", portId="copenhagen", exploreSite="auto_language_copenhagen_low", cardId="lang_flag_signals", amount=1, strand="history", summary="코펜하겐 문서 보관소에서 다른 배와 공유할 깃발 신호 확인", story="메테와 바구니 장인은 처음 온 배에도 약속을 알리고 싶다. 문서 보관소에서 가까운 배끼리 쓰는 깃발 신호의 예를 알아보고, 이 섬에서는 어떤 표시가 ‘기다리기’인지 출항 전에 합의하자.", result="메테는 정한 깃발을 올리고, 오리들이 낮은 둔덕으로 돌아올 시간을 건드리지 않았다. 장인은 비어 있는 바구니를 보고도 화내지 않았다. 내일은 표식을 설명하는 일을 자기가 맡겠다고 했다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_copenhagen_eider_watch_2" } :: Quest)

table.insert(Quests, { id="q_side_venice_glass_1", name="돌자루 옆의 나무틀", routeName="빛을 건너는 유리", leadSource="베네치아 학자의 무라노 편지", difficulty=1, kind="discover_card", portId="venice", exploreSite="venice_murano", cardId="min_quartz", amount=1, strand="history", summary="무라노 원료 하역장에서 석영과 상자의 배치 확인", story="견습공 루치아가 부서진 유리의 모서리를 내민다. 원료 배달부는 섞어 실은 돌자루가 꿈쩍하지 않았다고 말한다. 무라노 하역장에서 석영 자루와 빈 유리틀이 놓이는 자리를 직접 비교하자.", result="돌자루는 넓은 밑면으로 눕혔지만 유리틀은 바닥의 빈틈에 세워 넣었다. 움직인 것이 없다 해도 무게가 실리는 자리는 달랐다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_architecture_venice_low",cardId="arch_arsenal"} } :: Quest)
table.insert(Quests, { id="q_side_venice_glass_2", name="유리가 버티는 자리", routeName="빛을 건너는 유리", leadSource="베네치아 학자의 무라노 편지", difficulty=2, kind="discover_card", portId="venice", exploreSite="venice_murano", cardId="chem_glass", amount=1, strand="history", summary="무라노 하역장에서 유리 표본의 면과 가장자리 비교", story="상인은 다른 배를 부르기 전에 유리가 나쁜 탓인지 알고 싶어 한다. 깨진 표본과 남은 표본의 단면을 비교하고, 두 틀에서 유리를 받친 자리를 확인하자.", result="틀 안의 나무턱이 한 모서리만 눌렀다. 작업대에서 반듯하게 서 있던 유리도 배가 흔들릴 때는 그 턱에 몸을 기댔다. 루치아는 틀을 고쳐도 배의 기울기를 살펴봐야 한다고 말했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_venice_glass_1" } :: Quest)
table.insert(Quests, { id="q_side_venice_glass_3", name="물이 대신 들어 주는 무게", routeName="빛을 건너는 유리", leadSource="베네치아 학자의 무라노 편지", difficulty=3, kind="discover_card", portId="venice", exploreSite="auto_physics_venice_low", cardId="phy_buoyancy", amount=1, strand="history", summary="베네치아 실험 기록에서 짐 배치와 뜨는 배의 기울기 비교", story="건너편 작업장은 기다려 주지 않는다. 루치아는 무거운 짐을 한쪽으로 몰아 시간을 줄이는 대신, 학자의 부력 기록에서 짐을 나눴을 때 작은 배의 물선이 어떻게 달라지는지 확인한다.", result="루치아는 새 받침을 댄 틀과 나눠 실은 짐을 싣고 건넜다. 창에 유리를 끼우자 견습공 손의 흉터까지 밝아졌다. 다음 유리에도 자기 이름을 써도 좋겠냐고 그녀가 물었다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_venice_glass_2" } :: Quest)
table.insert(Quests, { id="q_side_gothenburg_lantern_1", name="불은 한 자리에서 켜진다", routeName="등불 아닌 둥근 빛", leadSource="예테보리 주점의 도선 생도 노트", difficulty=1, kind="discover_card", portId="gothenburg", exploreSite="auto_navigation_gothenburg_low", cardId="nav_lighthouse", amount=1, strand="history", summary="예테보리 항해 기록에서 등대의 위치와 보이는 방향 확인", story="요한은 자기 말을 취소하라고 하면 밤 당번을 빼앗길까 겁난다. 선배는 틀린 이유를 설명할 수 있다면 다시 기록하면 된다고 한다. 기존 등대 기록에서 육지에 고정된 불이 보이는 방향을 확인하자.", result="기록의 불은 같은 방향에 있어야 했다. 요한이 그린 둥근 빛은 배가 돌아설 때도 하늘에 남아 있었다. 불이 옮겨졌다고 쓰기 전에 하늘에서 방향을 잡는 법을 살펴보기로 한다.", rewardCoins=100, rewardFame=5, rewardCareer="adventure", rewardXp=30, discoveryClue={siteId="auto_weather_gothenburg_low",cardId="wx_halo"} } :: Quest)
table.insert(Quests, { id="q_side_gothenburg_lantern_2", name="기록에서 돌지 않는 점", routeName="등불 아닌 둥근 빛", leadSource="예테보리 주점의 도선 생도 노트", difficulty=2, kind="discover_card", portId="gothenburg", exploreSite="auto_astronomy_gothenburg_low", cardId="ast_polaris", amount=1, strand="history", summary="예테보리 천문 관측에서 고정 방향을 알려 주는 별을 확인", story="선배가 등불과 하늘의 점을 같은 줄에 써 놓으면 다음 당번도 헷갈린다고 말한다. 북극성을 기준으로 두 관찰을 그려 어느 쪽이 물가의 표지인지 구분하자.", result="요한은 하늘의 둥근 빛과 물길의 불을 다른 줄에 옮겨 적었다. 날이 밝았을 때도 같은 방향을 다시 확인할 고정된 육지 표지가 필요했다.", rewardCoins=180, rewardFame=8, rewardCareer="adventure", rewardXp=45, after="q_side_gothenburg_lantern_1" } :: Quest)
table.insert(Quests, { id="q_side_gothenburg_lantern_3", name="낮에 다시 보이는 표지", routeName="등불 아닌 둥근 빛", leadSource="예테보리 주점의 도선 생도 노트", difficulty=3, kind="discover_card", portId="gothenburg", exploreSite="gothenburg_forest", cardId="bot_oak", amount=1, strand="history", summary="서스웨덴 숲에서 낮에도 확인할 참나무 표지와 길의 방향 비교", story="요한은 낮에 오래된 참나무를 기준으로 기록을 검증했다. 같은 나무라도 숲길 안과 물가 아래에서 다르게 보인다. 어느 쪽에서 본 모습인지 기록하고 저녁 당번에게 보여 주자.", result="새 기록엔 등대와 참나무가 따로 그려졌다. 요한은 밤 당번을 지켰다. 첫 줄에는 ‘모르는 빛을 보면, 이름보다 위치를 먼저 적을 것’이라고 자기 말로 남겼다.", rewardCoins=300, rewardFame=12, rewardCareer="adventure", rewardXp=60, after="q_side_gothenburg_lantern_2" } :: Quest)

for _, quest in require(script.Parent.TavernKitchenQuests) do table.insert(Quests, quest :: Quest) end
local PortugalFishery = require(script.Parent.PortugalFisheryQuests)
for _, quest in PortugalFishery.Quests do table.insert(Quests, quest :: Quest) end

local ById: { [string]: Quest } = {}
for _, q in Quests do
	ById[q.id] = q
end
-- Card-centre goals reuse the persisted ById contract without flooding the ordinary journal, offers or auto payouts.
local NativeBoard = require(script.Parent.BoardingCards) :: any
local NativeBook = require(script.Parent.CardBook) :: any
local targetRoutes: { [string]: any } = CardAcquisition.buildTargets(NativeBoard,NativeBook)
local function registerCardTarget(raw: any,paused: boolean,legacy: boolean?)
	local route: any = raw
	local id: string = route.id
	local name: string = route.name
	local port: string = route.port
	local leader: string = route.leader
	local region: string = route.region
	local duelFaction: string = route.duelFaction or region
	local reward: string = route.reward
	local steps: {string} = CardAcquisition.steps(route)
	local goal: Quest = {
		id=id,name=name,summary="카드 획득 목표 항로",kind="duel_leader",amount=#steps,portId=port,
		story=CardAcquisition.routeOpening(route),
		leaderId=leader,duelFaction=duelFaction,cardAcquisitionRegion=region,cardAcquisitionGoal=true,cardAcquisitionPaused=paused or nil,cardAcquisitionLegacy=legacy or nil,battleCardRewardId=reward,
		afterPrologue=true,rewardCoins=0,rewardFame=0,rewardXp=0,
	}
	ById[id]=goal
end
for _, route in targetRoutes do registerCardTarget(route,false) end
for _,route in CardAcquisition.PausedTargets do registerCardTarget(route,true) end
for _,route in CardAcquisition.LegacyTargets do registerCardTarget(route,false,true) end

-- [퀘스트 난이도 1~5단] 기존 완료 조건·보상·저장 키를 바꾸지 않고 실제 목표 규모를 기준으로 분류한다.
-- 종류별 단위가 달라 납품량·방문 항구 수·전투 승수·발견 수를 각각 판정한다.
local function Grade(q: Quest): number
	if q.difficulty then return math.clamp(math.floor(q.difficulty), 1, 5) end
	local n = math.max(0, q.amount or 0)
	local g = 1
	if q.kind == "win" then
		g = if n <= 3 then 1 elseif n <= 6 then 2 elseif n <= 10 then 3 elseif n <= 20 then 4 else 5
	elseif q.kind == "visit" then
		g = if n <= 3 then 1 elseif n <= 7 then 2 elseif n <= 15 then 3 elseif n <= 25 then 4 else 5
	elseif q.kind == "discover" or q.kind == "field" or q.kind == "people" or q.kind == "history" or q.kind == "chronicle" then
		g = if n <= 2 then 1 elseif n <= 6 then 2 elseif n <= 12 then 3 elseif n <= 25 then 4 else 5
	elseif q.kind == "deliver" then
		g = if q.rewardCoins < 400 then 1 elseif q.rewardCoins < 950 then 2 elseif q.rewardCoins < 1800 then 3 elseif q.rewardCoins < 3200 then 4 else 5
		if n >= 20 then g = math.max(g, 4) elseif n >= 12 then g = math.max(g, 3) end
	else
		g = if q.rewardCoins < 400 then 1 elseif q.rewardCoins < 1000 then 2 elseif q.rewardCoins < 2200 then 3 elseif q.rewardCoins < 5000 then 4 else 5
		if n >= 15 then g = math.max(g, 4) elseif n >= 6 then g = math.max(g, 3) end
	end
	if q.after then
		g = math.max(g, 2) -- 연속 이야기의 두 번째 장부터는 초보 임무로 표시하지 않는다.
	end
	return math.clamp(g, 1, 5)
end

-- 동료 전용 퀘스트: 동료의 목소리로 쓴 사연(hook)과 결말(ending). 직접 쓴 것이라 틀 문장보다 우선한다.
local HAND: { [string]: { string } } = {
	cq_merian = { "메리안은 알과 애벌레와 번데기를 그린 스케치북을 펼친다. 곤충의 변태를 기록하는 일에는 오랜 관찰이 필요하지만, 아름다운 그림만으로는 그 관계를 설명하기 어렵다. \"예쁜 모습만 남기면 중요한 과정이 사라져요. 동물 기록을 함께 모아 주세요.\"", "메리안은 새로운 동물 기록을 스케치 옆에 놓고 관찰하지 못한 부분을 빈칸으로 남겼다. \"이제 그림을 더 정확하게 그릴 수 있겠어요. 다음에는 곤충이 살아가는 환경까지 비교해 봐요.\"" },
	cq_halley = { "핼리는 서로 다른 해의 혜성 기록을 책상 위에 나란히 놓는다. 과거 관측의 공통점을 계산해 같은 혜성이 다시 돌아올 수 있다고 예측했지만, 먼 미래의 귀환은 자신의 눈으로 확인하지 못할 수도 있다. \"제 말을 믿는 것으로 끝내지 맙시다. 천문 기록을 모아 다음 사람이 다시 계산할 수 있게 해 주세요.\"", "핼리는 새 천문 기록을 예측 계산과 함께 보관했다. \"결과를 볼 수 없더라도 검증할 길은 남길 수 있겠군요. 다음에는 더 넓은 하늘의 기록을 모읍시다.\"" },
	cq_leeuwenhoek = { "레이우엔훅은 손바닥만 한 렌즈를 천으로 닦는다. 작은 유리알을 연마해 눈에 보이지 않던 세계를 관찰했지만, 보이는 것을 다른 사람이 이해할 수 있게 전달하는 일은 또 다른 문제였다. \"놀랐다는 말은 증거가 아니오. 빛과 렌즈에 관한 물리 기록을 모아 주시오.\"", "그는 렌즈 옆에 물리 기록을 펼쳐 관찰 조건을 다시 적었다. \"내 눈만 믿으라고 할 일이 아니었소. 이제 다른 눈으로도 확인할 방법을 더 찾아봅시다.\"" },
	cq_linnaeus = { "린네는 같은 식물에 서로 다른 이름을 붙인 기록을 보여 준다. 자연을 일정한 체계로 정리하려 하지만, 이름이 정연해 보인다고 서로 다른 생물을 한데 묶을 수는 없다. \"표본에 먼저 귀 기울여야 합니다. 식물 기록을 더 모아 제가 세운 구분부터 시험해 주세요.\"", "린네는 식물 기록을 비교하며 구분하기 어려운 부분에 표시를 남겼다. \"질서를 만든다는 건 모르는 것을 지우는 일이 아니군요. 다음에는 더 먼 지역의 기록과 대조합시다.\"" },
	cq_boyle = { "보일은 공기 펌프에 쓸 유리 기구의 설계 기록을 펼친다. 공기의 성질을 실험으로 설명하려면 투명하고 적합한 기구가 필요한데, 준비한 재료가 모자란다. \"훌륭한 가설도 기구 없이는 시험할 수 없습니다. 런던에 유리를 보내 실험 준비를 도와주십시오.\"", "유리가 런던에 도착하자 보일은 실험 준비 장부의 부족분을 지웠다. \"학문은 혼자 하는 일이 아니군요. 다음에는 이 기구를 나르는 항로가 안전해야겠습니다.\"" },
	cq_papin = { "파팽은 증기의 압력과 밸브를 다룬 도면을 펼친다. 압력을 이용하는 기술은 유용하지만 통제하지 못한 힘은 작업자를 위험에 빠뜨릴 수 있다. \"힘을 키우는 것만 연구라고 부르지 맙시다. 증기 윈치 연구를 마쳐 제 구상을 다시 검토할 근거를 주세요.\"", "파팽은 완료된 연구 기록과 밸브 도면을 비교하며 안전 조건에 밑줄을 그었다. \"이제 힘의 크기보다 제어하는 법을 먼저 생각하겠소. 다음에는 그 기술이 쓰일 항구들을 알아봅시다.\"" },
	cq2_merian = { "메리안은 앞서 모은 기록 곁에 곤충과 식물을 함께 그린 그림을 놓는다. 알에서 성충까지의 변화뿐 아니라 어떤 환경에서 살아가는지도 기록해야 한다고 말한다. \"제 그림을 믿으라고 강요하지 않을래요. 서로 다른 동물 기록을 더 모아 생명의 다양성을 비교해요.\"", "메리안은 새 동물 기록을 그림의 빈자리와 비교하고 아직 모르는 관계를 따로 표시했다. \"한 장의 그림으로 모든 생명을 설명할 수는 없군요. 그 사실을 숨기지 않는 기록을 남기겠어요.\"" },
	cq2_halley = { "핼리는 이전 예측 자료를 묶은 뒤 새 천문 기록을 펼친다. 한 관측자의 기록만으로 하늘 전체를 이해했다고 말하는 대신 다른 시대와 장소의 관측을 함께 검토하려 한다. \"제가 그린 별자리보다 아직 모르는 하늘이 훨씬 넓습니다. 천문 기록을 더 모아 주세요.\"", "핼리는 추가 자료를 별 지도 작업 기록에 정리하며 서로 다른 관측을 대조할 자리를 남겼다. \"후대의 항해자가 우리 기록을 고칠 수 있다면, 그것도 성공이겠군요.\"" },
	cq2_leeuwenhoek = { "레이우엔훅은 앞서 정리한 렌즈 연구를 다시 읽는다. 작은 세계를 발견하는 기쁨에만 매달리면 관찰의 한계와 오차를 지나치기 쉽다는 점을 깨달았다. \"물리 기록을 더 모으세. 우리가 보는 것뿐 아니라 왜 그렇게 보이는지도 설명해야 하오.\"", "레이우엔훅은 새 물리 기록을 관찰 노트와 나란히 묶었다. \"처음에는 남들이 내 발견을 믿기만 바랐소. 이제는 다른 사람도 의심하고 확인할 수 있기를 바라오.\"" },
	cq2_linnaeus = { "린네는 첫 분류 기록의 여백을 다시 펼친다. 먼 지역의 식물을 한 번도 직접 보지 않고 익숙한 기준만으로 구분한다면 잘못된 이름을 남길 수 있다. \"이번에는 이름을 붙이는 속도보다 차이를 발견하는 일을 중시합시다. 식물 기록을 더 모아 주세요.\"", "린네는 새 식물 기록의 공통점과 차이를 나눠 적었다. \"분류는 끝난 책이 아니라 다음 관찰자가 고칠 수 있는 약속이어야 합니다.\"" },
	cq2_boyle = { "보일은 유리 납품 장부를 덮지 못하고 그 옆에 항해 기록을 둔다. 바다에서 재료가 오지 않으면 실험실의 기구도 쓸 수 없는데, 연구자는 그 위험을 선원에게만 떠넘기기 쉽다. \"해전에서 맞서야 할 일이 있다면 연구실도 그 무게를 잊지 않겠습니다. 항로의 안전을 위해 싸워 주세요.\"", "보일은 해전 승리 기록을 실험실의 공급 장부 옆에 보관했다. \"승리의 횟수만으로 모든 바다가 안전해졌다고 말하지 않겠습니다. 우리가 기대는 사람들의 위험부터 기억하겠소.\"" },
	cq2_papin = { "파팽은 안전 밸브와 증기 윈치 연구 기록을 접고 항구 지도를 펼친다. 기술이 작업장을 벗어나려면 실제 부두와 공급망을 먼저 이해해야 한다고 생각한다. \"증기만 있으면 어디든 갈 수 있다고 장담하지 않겠소. 여러 항구를 방문하며 기술을 쓸 곳부터 알아봅시다.\"", "파팽은 방문 기록을 지도와 함께 묶고 항구마다 검토할 조건을 남겼다. \"기계를 꿈꾸는 것과 사람들이 쓸 수 있는 기계를 만드는 것은 다르군요. 이제 그 차이를 잊지 않겠소.\"" },
	cq_h_england = { "", "엘리너는 발견 기록을 원고 옆에 펼치고 확신할 수 없는 문장부터 지웠다. \"이름을 인정받는 것보다 제 이름으로 틀릴 용기를 얻은 게 더 기뻐요.\"" },
	cq_h_netherlands = { "", "얀은 거래가 남긴 기록을 수익과 손실에 관계없이 장부에 옮겼다. \"독립이란 매번 이기는 게 아니었군. 내 판단의 결과를 숨기지 않는 거였소.\"" },
	cq_h_france = { "", "루앙에 설탕 주문이 들어오자 마리온은 장부에 가문 이름보다 거래처 이름을 먼저 적었다. \"깃발은 아직 돌아오지 않았어요. 하지만 이제 무엇을 지켜야 할지는 알아요.\"" },
	cq_h_ottoman = { "", "후추가 도착하자 레일라는 저울을 다시 맞추고 첫 거래 장부를 펼쳤다. \"문을 닫았던 날도 제 역사예요. 이제 그걸 숨기지 않고 다시 시작할래요.\"" },
	cq_h_swahili = { "", "아민은 방문 기록을 계절풍 표 옆에 두고 서로 다른 항해법을 비교할 자리를 남겼다. \"스승에게 배운 길을 버리는 게 아니오. 그 길 밖에도 배울 것이 있음을 인정하는 거지.\"" },
	cq_h_malabar = { "", "납품 기록을 본 라마는 농가 표식과 먼 시장의 이름을 한 장부에 적었다. \"이번 거래가 모두를 구했다는 말은 하지 않겠네. 하지만 다음 흥정에서 무엇을 물어야 할지는 알겠어.\"" },
	cq_h_japan = { "", "하루카는 새 식물 기록 옆에 비교할 특징과 아직 모르는 부분을 적었다. \"이제 책은 제가 아는 것을 뽐내는 곳이 아니라 더 배울 자리가 되었어요.\"" },
	cq_h_new_spain = { "", "세비야 납품 기록에 페르난도는 마을의 이름을 함께 적었다. \"이 장부 한 권으로 빚이 사라지지는 않소. 이제 침묵하지 않고 다음 거래의 몫을 물을 수 있겠군.\"" },
	cq_h_portugal = { "", "이네스는 방문 기록을 아버지 일지의 빈칸이 아닌 새 장에 옮겨 적었다. \"아버지의 길을 대신 끝내는 게 아니었어요. 제가 살아갈 길을 찾는 일이었군요.\"" },
}
HAND["intro_admiral_1"] = { "해도는 갑판 위에서 펼쳐 볼 때 비로소 값어치가 있지. 가까운 항구의 항로와 보급 상태를 확인한 뒤 닻을 올리게.", "무사히 항구에 닿았군. 이번 항해를 일지에 남기게. 길드 서기에게는 첫 교역의 이익을 보고하고." }
HAND["intro_admiral_2"] = { "상선 선장이라 해도 포성이 들리는 날은 피할 수 없네. 선체와 선원을 점검하고 위험이 낮은 해전부터 경험하게. 감당하기 어렵다면 후퇴하는 것도 선장의 판단이지.", "승리를 축하하네. 다만 전투가 끝났다고 배의 상처까지 사라지는 건 아니지. 조선공을 찾아 선체를 살펴보게." }
HAND["intro_palace_1"] = { "전하께 올릴 항해 기록에는 풍문보다 현지인의 말이 필요하오. 항구에서 사람을 만나 이야기를 들어 보시오.", "귀한 증언이군요. 앞으로는 자네 자신의 이름도 항구 사람들에게 신뢰를 얻도록 힘써 보시오." }
HAND["intro_palace_2"] = { "작위는 화려한 옷을 입는다고 주어지는 것이 아니오. 의뢰를 마치고 발견을 남겨 항해자로서 명성을 쌓으시오.", "자네 이름이 장부에 제법 알려졌군요. 왕궁에서 작위와 외교의 조건을 살펴볼 자격에 한 걸음 다가섰소." }
HAND["intro_scholar_1"] = { "항구마다 기이한 이야기가 들려옵니다만, 제 책상에는 소문만 쌓이는군요. 가까운 탐험지를 찾아 직접 관찰하고 조사한 기록을 가져다주십시오.", "좋습니다. 이제 추측이 아니라 관찰을 이야기할 수 있겠군요. 발견한 지식을 정리해 보고해 주십시오." }
HAND["intro_scholar_2"] = { "발견한 물건에 이름을 붙이는 것과 그것을 이해하는 일은 다릅니다. 지금 보고할 수 있는 지식 하나를 골라 설명해 주시겠습니까?", "훌륭합니다. 관찰이 지식으로 이어졌군요. 왕궁 서기관에게 항해 이야기를 전하거나, 연구소에서 이 지식을 발전시켜 보십시오." }
HAND["intro_tavern_1"] = { "새 배를 얻었다는 소문은 들었네, 선장. 하지만 폭풍이 닥치면 혼자서는 키도 돛도 붙잡을 수 없지. 여기 모인 사람들의 솜씨를 살펴보고, 함께 바다에 나갈 동료 한 명을 맞이하게.", "이제 자네 배에도 함께 돌아올 사람이 생겼군. 동료의 재주가 무엇인지 기억하게. 배 위에서는 각자의 몫이 있으니까." }
HAND["intro_tavern_2"] = { "선장, 훌륭한 항해사도 포술장 자리에 앉히면 제 솜씨를 다 쓰지 못하네. 선장실의 직책 배치판에서 동료의 추천 자리를 살펴보고 한 사람을 배치하게.", "좋아, 이제 누구에게 키를 맡기고 누구에게 다른 일을 맡길지 알겠군. 첫 화물은 길드 서기에게 물어보게. 카드 교관도 자네를 기다리고 있네." }
HAND["intro_guild_1"] = { "빈 화물칸으로 항구를 떠나면 뱃삯만 날리게 되오. 교역소에서 시세와 남은 공간을 살피고, 부담 없는 상품부터 사 보시오.", "첫 매입이군요. 이제 장부에 적힌 원가를 잊지 마시오. 제독에게 출항 이야기를 듣고 다른 항구의 값을 살펴보면 좋겠소." }
HAND["intro_guild_2"] = { "장부에 큰 매출이 찍혀도 원가와 관세를 빼면 손해일 수 있소. 항로별 이익을 비교해 상품을 팔고, 실제로 남은 돈을 가져오시오.", "이제야 상인의 장부에 이익이 적혔군요. 이 돈을 밑천으로 삼으시오. 제독의 해전 의뢰도 확인해 보시고, 길드 계약이나 은행 업무도 살펴보시오." }
HAND["intro_yard_1"] = { "선장, 포탄을 맞은 곳보다 그 충격으로 벌어진 이음새가 더 골칫거리일 때도 있소. 조선소에서 선체를 살펴보고 손상된 곳을 수리하시오.", "이 정도면 다시 바다에 나설 만하겠소. 선창에 물과 식량을 채우는 일도 잊지 마시오." }
HAND["intro_yard_2"] = { "선체가 멀쩡해도 물통이 비면 항해는 끝이오. 탐험에 나서기 전에 보급품을 다섯 개 이상 확보하시오.", "보급도 갖췄군요. 이제 학자를 찾아가 어떤 곳을 조사할지 물어보시오." }
HAND["intro_card_1"] = { "카드판에도 항로가 있네. 첫 장이 길을 열고 마지막 장이 값을 치르지. 우선 내가 빌려 준 덱의 구성을 확인해 보게.", "덱을 확인했네. 이제 승부에서 그 순서가 통하는지 보세." }
HAND["intro_card_2"] = { "한 판을 다 이기려 들면 세 번째 판에 낼 게 없어. 연습전에서 어느 순간에 물러설지 골라 보게.", "패스도 수라는 걸 알겠지? 이제 정해진 연습 상대가 아닌 선원과 겨뤄 보게." }
HAND["intro_card_3"] = { "상대는 자네가 고른 첫 장을 보고 다음 수를 읽을 걸세. 내 덱이 있으면 쓰고 아니면 이번엔 교관의 덱을 빌려 이겨 보게.", "승리를 확인했네. 오늘 자네가 내린 선택도 배의 항해일지에 적어 두지." }
HAND["q_field_americas_5"] = { "안내인: 안개가 내리면 길이 끊겼다는 이야기가 돌아요. 소문은 일지 한쪽에만 적고, 먼저 안데스 현장에서 길과 고개를 확인해 주세요.", "학자: 조사에서 확인한 건 산줄기와 길입니다. 길 위에서 어떻게 소식을 남겼는지는 키푸 이야기로 이어서 살펴보지요." }
HAND["q_field_south_asia_2"] = { "후추밭 안내인: 캘리컷 부두에서는 유령선이 후추를 가져갔다고들 해요. 나는 선창에 서 있지도 않았으니 본 것만 말할게요. 밭에 올라가 덩굴과 수확 흔적부터 조사해 주세요.", "학자: 이 기록은 후추가 이곳에서 자란다는 현장 증거입니다. 실종선의 짐이 이 밭에서 나왔다는 뜻은 아니지요. 그 배는 항구 장부와 호송 보고를 따로 대조해야 해요." }
HAND["q_war_indian"] = { "선장의 딸: 아버지가 늘 옳았다고는 못 해요. 그런데 장부엔 배가 떠나기도 전에 후추를 받은 사람이 있어요. 부두에선 유령선 소문까지 돌아요. 인도양 호송을 마치고, 선원들이 직접 본 일을 들려주세요.", "길드 서기: 호송 완료는 확인했소. 인수 날짜가 틀렸다는 이유만으로 선장에게 죄를 물을 순 없겠군. 오늘 확인한 항해 기록과 아직 풀리지 않은 장부 이야기는 나눠 적겠소." }
HAND["q_willow_field"] = { "채집 안내인: 물가의 버드나무는 멀리서 보면 다 비슷해요. 잎과 껍질을 같이 기록해 주세요. 어느 나무인지 모르면 뒤의 연구도 틀어져요.", "채집 안내인: 표본이 맞는지 수도원 기록과 비교해 보죠. 오늘 적은 채집 장소가 그때 필요해요." }
HAND["q_willow_notes"] = { "수도원 기록관: 강변에서 가져온 표본을 장부 옆에 놓으세요. 이름이 같은지보다 잎과 껍질이 기록과 맞는지 보겠습니다.", "수도원 기록관: 이제 어떤 표본을 보고 쓴 기록인지 알겠군요. 약방에는 관찰 결과를 넘깁시다. 오래 쓰였다는 말이 효능을 증명하진 않으니까요." }
HAND["q_willow_medicine"] = { "약방 연구자: 수도원 기록은 재료가 무엇인지는 보여 줍니다. 쓰임까지 같은 증거로 볼 수는 없어요. 옛 기록과 관찰을 구분해 약방 장부에 남겨 주세요.", "약방 연구자: 문헌에 적힌 사용과 직접 확인한 내용을 따로 적어 두었습니다. 학자가 이 기록을 다시 검토할 수 있겠군요." }
HAND["q_war_europe"] = { "제독: 상선이 닻을 올리지 못해 부두에 짐이 쌓였네. 지중해 봉쇄전에 참가하게. 끝나면 어떤 선단이 다시 떠날 수 있는지 보고부터 받겠네.", "제독: 지중해 작전 보고를 받았네. 이제 대서양으로 나갈 수는 있지만, 서아프리카 항로에는 붙잡힌 사람들이 탄 선단이 있다는 보고가 왔어." }
HAND["q_war_w_africa"] = { "감시 선장: 지중해를 열었다고 바깥바다까지 안전해진 건 아니네. 서아프리카 작전에 참가해 사람을 실어 나르는 노예선단을 차단하게.", "감시 선장: 차단 완료를 기록했네. 일지에는 선박뿐 아니라 그 배가 사람을 강제로 옮기던 배였다는 사실도 남기게. 다음 보고는 카리브에서 왔어." }
HAND["q_war_new_world"] = { "카리브 연락관: 서아프리카 작전 보고는 받았소. 이곳에서는 은을 실은 선단을 둘러싸고 충돌이 벌어졌소. 카리브 작전을 끝내고 실제 결과를 가져오시오.", "카리브 연락관: 작전 결과는 장부에 적었소. 상인들은 이제 인도양 배를 기다리지만, 그쪽은 함대보다 바람이 먼저 출항 시각을 정한다는군." }
HAND["q_war_far_east"] = { "해협 연락관: 향신료 선단의 보고는 왔습니다. 하지만 이 좁은 해협을 지나야 다음 항로가 열립니다. 수비 작전에 합류해 통과할 수 있는지 직접 확인해 주세요.", "해협 연락관: 수비 작전이 끝났습니다. 여기까지는 육지가 길을 보여 줬지만, 다음 원정은 육지가 보이지 않는 태평양입니다." }
HAND["q_war_pacific"] = { "원정 항해사: 이제 등대도 해안도 안 보이는 바다입니다. 앞 해역에서 모은 작전 기록을 들고 태평양 원정 함대전을 마쳐 주세요.", "원정 항해사: 여섯 해역의 작전 보고를 한 권에 묶었습니다. 항로를 열었다는 말만 남기지 말고, 어느 바다에서 무엇을 확인했는지도 함께 남겨 두지요." }
HAND["intro_haggle_1"] = { "상인의 첫 부르는 값은 마지막 값이 아닐 때가 많소. 다음 매입에서 흥정을 한 번 성공시켜 보시오.", "좋은 거래였소. 상대의 표정을 살피는 일도 장부를 읽는 일만큼 중요하지요." }
HAND["intro_contract_1"] = { "길드의 계약서에는 돈만큼이나 기한이 중요하오. 정식 운송 계약을 맡아 약속한 화물을 제때 넘겨주시오.", "인수 장부에 확인을 남겼소. 약속을 지킨 선장이라는 평판은 다음 거래에도 도움이 될 것이오." }
HAND["intro_land_1"] = { "검은 크게 휘두르는 것보다 상대의 빈틈을 보는 눈이 중요하네. 현장에서 공격을 피하고 두 번의 연속 타격을 이어 보게.", "동작이 조금씩 이어지는군. 다음에도 무리하게 달려들기보다는 빈틈을 살피게." }
HAND["intro_research_1"] = { "관찰 기록은 종이 위에서 끝나지 않습니다. 이해한 지식을 바탕으로 연구 조건과 비용을 살피고 기술 하나를 완성해 보십시오.", "연구가 결실을 맺었군요. 지식이 실제 항해에 어떻게 쓰일지 다음 기록에서 살펴봅시다." }
HAND["intro_bank_1"] = { "항해 중에는 돈주머니가 무거운 게 반드시 좋은 일은 아니지요. 은행에서 교역으로 번 돈 중 열 코인 이상을 예금해 보시오.", "예금 장부에 기입했소. 필요할 때 인출하는 방법과 대출 이자도 함께 살펴두시오." }
HAND["intro_title_1"] = { "왕궁은 자네의 명성이나 이 나라에 남긴 실제 공헌을 보오. 둘 중 하나의 조건을 충족한 뒤 정식 알현을 청하시오.", "첫 작위를 얻었군요. 이제 그 이름에 걸맞은 행동을 보여 주시오." }
HAND["intro_war_1"] = { "기함 한 척의 용맹만으로 함대가 움직이지는 않네. 선단과 전투 직업의 준비를 갖추고 추천 해역의 함대전에 참가하게.", "작전 보고를 받았네. 선단의 상태와 각 배의 역할을 돌아보고 다음 출격을 준비하게." }
HAND["intro_codex_1"] = { "새로운 발견은 이름만 적고 덮어두기에는 아깝습니다. 탐험을 통해 지식 카드 세 장을 찾아 분야별로 기록해 보십시오.", "세 가지 발견이 모였군요. 서로 다른 기록을 비교하면 다음에 살펴볼 곳도 보일 겁니다." }
HAND["intro_yard_3"] = { "거친 파도를 오래 맞을 배라면 수리만으로는 부족할 때가 있소. 조선소에서 선체 보강의 값과 화물칸 변화를 비교하고 한 단계 보강해 보시오.", "보강이 끝났소. 튼튼함에는 무게라는 대가가 있으니 항해 전에 적재 상태도 살펴보시오." }
HAND["intro_gear_1"] = { "선장마다 손에 익은 도구가 다르지. 보유한 장비의 성능과 조건을 살펴보고 하나를 직접 장착해 보게.", "이제 장비 하나를 갖췄군. 싸움과 항해에 맞춰 필요한 도구를 골라 쓰게." }
HAND["intro_support_1"] = { "바다에서는 명령을 내리기도 전에 상황을 읽는 동료가 귀한 법이지. 선장실에서 동료의 추천 직책을 확인하고 그 자리를 맡겨 보게. 제자리에 앉은 동료는 지원 능력을 알아서 발휘한다네.", "제 재주를 펼칠 자리를 얻었으니 동료도 한결 든든하겠군. 다음 전투에서는 그들이 언제 힘을 보태는지 눈여겨보게." }
HAND["intro_mastery_1"] = { "좋은 무기도 손에 익지 않으면 무겁기만 합니다. 지상 전투에서 직접 사용하고 선장실 성장·숙련에서 기록을 확인해 보십시오.", "숙련 기록이 남았군요. 서두르지 말고 다음 단계까지 꾸준히 익혀 보십시오." }
HAND["intro_cannon_1"] = { "함포의 위력만 보고 고르면 배가 무거워지기 쉽네. 조선소에서 무게와 값, 공격 성능을 비교하고 기본 함포가 아닌 것을 기함에 장착하게.", "새 함포를 확인했네. 다음 해전에서 포격의 차이를 직접 느껴 보게." }
for hid, hand in Prologue.Hand do
	HAND[hid] = hand
end
for hid, hand in ScholarQ.Hand do
	HAND[hid] = hand
end
for hid, hand in Chapters.Hand do
	HAND[hid] = hand
end
-- 퀘스트마다 따로 쓴 이야기 (납품·방문·전투·지식·지역 대장정)
for hid, hand in require(script.Parent.QuestStories) do
	HAND[hid] = hand
end

HAND.q_story_banks = { "", "나는 그랜드뱅크의 위치를 기록해 어부에게 내밀었다. 어부는 다음 배도 같은 장부를 볼 수 있도록 항구에 사본을 남겼다." }
HAND.q_story_ternate = { "", "나는 테르나테의 정향과 반다의 육두구를 한 이름으로 묶지 않았다. 재배자는 장부에 섬과 재배자의 이름을 적을 자리를 남겨 두었다." }
HAND.q_story_stars = { "", "나는 혼자 길을 알아냈다고 쓰지 않았다. 별과 너울을 읽는 방법을 전해 준 사람들의 지식으로 항해 기록을 정리했다." }
HAND.q_story_arsenal = { "", "“같은 배가 아니라 같은 규격이었군.” 서기는 두 이름을 남겼다. 표준 부품의 표식을 조선소 기록에 덧붙였다." }

-- 퀘스트 이야기: 단순한 모으기가 아니라 "누가, 왜, 무엇이 걸렸나"가 있는 사연으로 보여 준다.
-- 직접 쓴 story 가 있으면 그것을 쓰고, 없으면 종류별 사연 틀에서 퀘스트 id 로 정해 고른다 (같은 퀘스트는 늘 같은 사연).
-- 후속 관계는 기존 after/afterAny 데이터에서 생성한다. 분기와 합류를 모두 보존한다.
local NEXT_OF: { [string]: string } = {}
local FOLLOWUPS: { [string]: { string } } = {}
for _, qq in Quests do
	local parents: { string } = if qq.after then { qq.after } else {}
	if qq.storyAfter and not table.find(parents,qq.storyAfter) then table.insert(parents,qq.storyAfter) end
	for _, parent in qq.afterAny or {} do
		if not table.find(parents, parent) then table.insert(parents, parent) end
	end
	for _, parent in parents do
		local list = FOLLOWUPS[parent]
		if not list then
			list = {}
			FOLLOWUPS[parent] = list
		end
		table.insert(list, qq.id)
		-- 기존 단일 후속 참조는 호환용으로 유지한다.
		if qq.after == parent then NEXT_OF[parent] = qq.id end
	end
end
local CHAPTER_END: { [string]: boolean } = {}
for _, chapter in Chapters.Chapters do
	for _, id in chapter.last do CHAPTER_END[id] = true end
end

local StoryCardName: { [string]: string } = {}
-- 문구만 만드는 공통 경로. 이름 없는 편지·구조·승리·보상을 새로 꾸며내지 않는다.
local function StoryFallback(q: Quest, goodName: string?, portName: string?): (string, string)
	local title = "「" .. q.name .. "」"
	local objective = q.summary
	local prior = if q.after then ById[q.after] else nil
	local links = FOLLOWUPS[q.id]
	local cause = q.cause
	local bridge = if cause and cause ~= "앞 의뢰의 경험을 다음 항해에 활용한다." then cause
		elseif prior then "「" .. prior.name .. "」의 기록을 바탕으로 다음 일을 맡는다."
		elseif q.afterAny and #q.afterAny > 0 then "앞선 갈래의 결과를 확인한 뒤 이 의뢰로 이어진다."
		else ""
	local actor = q.speaker or q.guide
	local hook = q.story or q.problem or q.line
	local ending = q.result
	if not hook then
		if q.kind == "deliver" and goodName and portName then
			hook = (actor or "길드 서기") .. ": " .. portName .. " 장부에 " .. goodName .. " " .. tostring(q.amount) .. "개가 비어 있소. 납품을 끝내면 실제로 받은 수량을 적겠소."
		elseif q.exploreSite or q.kind == "discover_card" or q.kind == "field" or q.kind == "discover" then
			hook = (actor or "학자") .. ": 소문과 관찰은 다릅니다. 이번 기록은 이 목표부터 확인해 주세요. " .. objective
		elseif q.kind == "war_clear" or q.kind == "win" then
			hook = (actor or "함대 연락관") .. ": 출항 전 약속만으로는 결과를 적을 수 없소. 작전 기록에 남길 목표는 이거요. " .. objective
		elseif q.kind == "duel_leader" then
			hook = (actor or "카드 교관") .. ": 말보다 판으로 보여 주게. 이번 승부에서 확인할 목표는 이거야. " .. objective
		elseif q.kind == "choice" then
			hook = (actor or "일지") .. ": 어떤 결론을 기록할지 선택한다. " .. objective
		else
			hook = (if actor then actor .. ": " else "") .. title .. " — " .. objective
		end
	end
	if not ending then
		local actorLabel = if actor then actor .. ": " else ""
		ending = actorLabel .. title .. "의 완료를 기록했다."
		if q.kind == "deliver" and goodName then ending = actorLabel .. goodName .. " 납품을 장부에 반영했다."
		elseif q.exploreSite or q.kind == "discover_card" or q.kind == "field" or q.kind == "discover" then
			ending = actorLabel .. title .. "에서 확인한 내용을 일지에 옮겼다. 확인하지 못한 이야기는 사실로 적지 않는다."
		elseif q.kind == "war_clear" or q.kind == "win" then ending = actorLabel .. title .. "의 작전 결과를 장부에 남겼다."
		elseif q.kind == "duel_leader" then ending = actorLabel .. title .. "의 대결 승리를 기록했다."
		end
		if links and #links > 0 then ending ..= " 이어지는 의뢰는 조건에 맞을 때 일지에서 확인할 수 있다." end
	end
	local lead = if type(bridge) == "string" and bridge ~= "" then bridge .. "\n" else ""
	return lead .. (hook or objective), ending or (title .. "의 완료를 기록했다.")
end

local function Story(q: Quest, goodName: string?, portName: string?): (string, string)
	local related = StoryCardName[q.id]
	local cardLine = if related then "\n관련 백과: " .. related .. " (참고 기록)." else ""
	local hand = HAND[q.id]
	local hook, ending = StoryFallback(q, goodName, portName)
	if hand then
		if hand[1] ~= "" then hook = hand[1] end
		if hand[2] ~= "" then ending = hand[2] end
	end
	if q.rewardPermit then
		if not string.find(ending, "허가증", 1, true) then ending ..= "\n길드 허가증을 획득했다." end
	end
	if q.after and not q.chapter and not q.rewardPermit and not q.starterGiver then
		local depth, cur = 1, q
		while cur.after and ById[cur.after] and depth < 20 do
			cur = ById[cur.after]
			depth += 1
		end
		hook = string.format("제%d단계. ", depth) .. hook
	end
	return hook .. cardLine, ending
end

-- [전체 의뢰·지식카드 연계] 기존 발견·보상·상품·지역·학문 데이터를 우선 사용한다.
-- 관련 기록은 완료 조건이나 보상이 아니다. 기존 카드 상세의 이야기 색인으로만 연결한다.
local CardsData = require(script.Parent.KnowledgeCards) :: any
local PortsData = require(script.Parent.Ports) :: any
local RegionCard: { [string]: string } = {
	north_sea = "myth_selkie", atlantic_europe = "myth_ys", mediterranean = "myth_siren",
	red_sea = "geo_red_sea", west_africa = "site_goree", east_africa = "site_kilwa",
	south_asia = "geo_monsoon", southeast_asia = "geo_malacca_strait",
	east_asia = "site_dejima", americas = "lost_el_dorado", pacific = "pac_navigation_stick",
	europe = "nation_venice", w_africa = "site_elmina_castle", new_world = "geo_caribbean_sea",
	indian = "geo_monsoon", far_east = "geo_malacca_strait",
}
local NationCard: { [string]: string } = {
	england = "ast_halley_prediction", netherlands = "phy_pendulum", france = "ast_jupiter_moons",
	portugal = "nav_cross_staff", ottoman = "lang_manuscript_reading", swahili = "geo_monsoon",
	malabar = "bot_pepper_vine", japan = "math_place_value", china = "relic_woodblock",
	spain = "nav_portolan", korea = "med_herb_garden", new_spain = "am_maya_stela",
}
local CompanionCard: { [string]: string } = {
	h_england = "phi_scientific_method", h_netherlands = "finance_bill_exchange", h_france = "good_sugar",
	h_ottoman = "good_pepper", h_swahili = "geo_monsoon", h_malabar = "bot_pepper_vine",
	h_japan = "bot_herbarium", h_new_spain = "am_silver_ore_potosi", h_portugal = "relic_ship_log",
	c_merian = "zoo_metamorphosis", c_halley = "ast_halley_prediction", c_leeuwenhoek = "phy_microscope",
	c_linnaeus = "bot_systema_naturae", c_boyle = "phy_boyle_law", c_papin = "phy_papin_digester",
}
local SubjectCard: { [string]: string } = {
	Botany = "bot_herbarium", Zoology = "zoo_metamorphosis", Mineral = "min_quartz", Relic = "relic_ship_log",
	Site = "site_stonehenge", Geography = "nav_portolan", Myth = "myth_selkie", Mystery = "mys_voynich",
	Lost = "lost_terra_australis", Astronomy = "ast_polaris", Physics = "phy_pendulum",
	Architecture = "arch_arsenal", Language = "lang_translation", Medicine = "med_ship_surgeon", Art = "art_engraving",
	astronomy = "ast_halley_prediction", medicine = "med_ship_surgeon", geography = "nav_portolan",
	navigation = "nav_cross_staff", commerce = "finance_bill_exchange", history = "culture_oral_history",
	architecture = "arch_gothic_arch", physics = "phy_pendulum", chemistry = "chem_distillation", art = "art_engraving",
	explorer = "nav_portolan", science = "phi_scientific_method", merchant = "finance_bill_exchange",
	pirate = "geo_pirate_waters", ruler = "pol_institution_records", letters = "lang_printing_press",
}
local SpecificCard: { [string]: string } = {
	ch1_1 = "myth_selkie", ch1_3 = "geo_pirate_waters", ch1_4 = "law_code_interpretation",
	ch1_5a = "finance_marine_insurance", ch1_5b = "myth_selkie",
	ch2_1 = "chem_glass", ch2_3 = "nation_venice", ch2_4 = "institution_venetian_senate",
	ch2_5a = "chem_glass", ch2_5b = "institution_venetian_senate",
	ch3_1 = "good_pepper", ch3_3 = "geo_monsoon", ch3_4 = "finance_bill_exchange",
	ch3_5a = "bot_pepper_vine", ch3_5b = "geo_monsoon",
	ch4_1 = "site_dejima", ch4_3 = "geo_south_china_sea", ch4_4 = "lang_translation",
	ch4_5a = "site_dejima", ch4_5b = "min_copper_ingot",
	q_ch_nav_pirates = "geo_pirate_waters", q_ch_geo_spice = "good_pepper",
	q_ch_steam_coal = "min_coal_seam", q_ch_alchemy_battle = "finance_marine_insurance",
	q_ch_nature_explore = "bot_herbarium",
	q_steam_dawn = "phy_savery_pump", q_steam_ship = "ship_steam_engine", q_steam_winch = "arch_harbor_crane",
	q_grand_tour = "org_hanseatic_league", q_grand_tour_2 = "nav_portolan",
	q_grand_tour_3 = "geo_north_notes", q_mediterranean = "geo_med_currents",
	q_med_tour = "lang_lingua_franca", q_world_tour = "relic_world_map_old", q_world_tour2 = "nav_mercator",
	q_west_africa_tour = "geo_guinea_gulf", q_indian_tour = "geo_monsoon",
	q_east_asia_tour = "geo_south_china_sea", q_americas_tour = "geo_caribbean_sea", q_pacific_tour = "geo_pacific_vast",
	q_stock_1 = "lang_ledger", q_stock_2 = "lang_ledger", q_stock_3 = "lang_ledger",
	q_era_2 = "ship_caravel", q_era_3 = "phi_scientific_method", q_era_4 = "phi_enlightenment", q_era_5 = "phy_newcomen_engine",
}
local KindCard: { [string]: string } = {
	deliver = "finance_bill_exchange", discover = "bot_herbarium", discover_card = "culture_oral_history",
	win = "geo_pirate_waters", visit = "nav_portolan", research = "phi_scientific_method",
	field = "bot_herbarium", chronicle = "culture_oral_history", chron_draft = "lang_manuscript_reading",
	chron_paper = "lang_printing_press", war_clear = "finance_marine_insurance",
	stock = "finance_bill_exchange", dividend = "lang_ledger", history = "culture_oral_history",
	people = "culture_oral_history", people_talk = "lang_port_interview", present = "phi_scientific_method",
	understand = "phi_scientific_method", understand_card = "phi_scientific_method",
	expo = "art_engraving", joint = "phi_scientific_method", port_tech = "industry_watermill",
	landmark = "arch_arsenal", launch = "finance_bill_exchange", order_patrol = "law_code_interpretation",
	era = "phi_enlightenment", choice = "law_code_interpretation", duel_leader = "relic_ship_log",
	starter_fame = "law_code_interpretation", starter_explore = "bot_herbarium",
	starter_crew = "relic_ship_log", starter_station = "relic_ship_log",
	starter_cargo = "lang_ledger", starter_profit = "finance_bill_exchange",
}
local GoodCard: { [string]: string } = {
	wool = "clothing_wool_cloak", fish = "zoo_cod", saffron = "chem_dye", carpet = "art_tapestry",
	incense = "bot_sandalwood_tree", gum_arabic = "bot_acacia", camphor = "chem_distillation",
	cochineal = "chem_dye", copper = "min_copper_ingot",
}
local PortCard: { [string]: string } = {}
-- 실제 방문 등록 카드가 있는 항구만 사용한다. 임의 지역 매칭 금지.
for _, card in CardsData.Cards do
	if card.visitPort and not PortCard[card.visitPort] then PortCard[card.visitPort] = card.id end
end
for _, q in Quests do
	local region = q.regionId or q.routeId or string.match(q.id, "^q_rg_(.+)_%d+$")
	local good = q.goodId and PortsData.Goods[q.goodId]
	local permitCard = if q.rewardPermit then PortCard[q.rewardPermit] else nil
	local id = q.loreCardId or q.cardId or q.rewardCardId or SpecificCard[q.id]
		or (region and RegionCard[region]) or (q.nation and NationCard[q.nation])
		or (q.companionId and CompanionCard[q.companionId]) or permitCard
		or (q.goodId and GoodCard[q.goodId]) or (good and good.knowledgeId)
		or (q.fieldId and SubjectCard[q.fieldId]) or (q.disc and SubjectCard[q.disc])
		or (q.cat and SubjectCard[q.cat]) or KindCard[q.kind]
	local card = id and CardsData.ById[id]
	if not card then
		-- 기존 데이터의 관련 카드가 없을 때만 종류별 검증된 기록으로 연결한다.
		id = KindCard[q.kind]
		card = id and CardsData.ById[id]
	end
	assert(card and id, "퀘스트 관련 지식카드 누락: " .. q.id)
	q.loreCardId = id
	StoryCardName[q.id] = card.name
	if not q.loreText then
		local _, ending = Story(q, good and good.name, q.portId and PortsData.Ports[q.portId] and PortsData.Ports[q.portId].name)
		q.loreText = ending
	end
end

local Kit = require(script.Parent.StoryKit) :: any
Kit.LORE = Kit.loreIndex(Quests, require(script.Parent.Story).Events, require(script.Parent.HistoryEvents).Events)

return {
	Quests = Quests,
	PortugalFishery = PortugalFishery,
	StartingLivelihood = require(script.Parent.StartingNationLivelihood),
	ById = ById,
	CardAcquisition = CardAcquisition,
	ElminaGoldEpisode = ElminaGoldEpisode,
	HarborStoryLeads = require(script.Parent.HarborStoryLeads),
	PortobeloSilver = PortobeloSilver,
	Grade = Grade,
	Story = Story,
	-- Original authored copy only. Never label the generic StoryFallback as a complete scene.
	AuthoredStory = function(id: string, completed: boolean): string?
		local quest=ById[id]
		if not quest then return nil end
		local hand=HAND[id]
		local passage=if hand then hand[if completed then 2 else 1] else nil
		if passage and passage~="" then return passage end
		if quest.rewardPermit or quest.cardAcquisitionRegion then return nil end
		return if completed then quest.result else quest.story or quest.line
	end,
	NextOf = NEXT_OF, -- 기존 단일 후속 참조 호환
	Followups = FOLLOWUPS, -- 분기 및 합류 포함 전체 후속 관계
	ChapterEnd = CHAPTER_END,
	Chapters = Chapters.Chapters,
	BattleChest = require(script.Parent.StoryBattleChest),
	Kit = Kit, -- [이야기 퀘스트 시스템] 선택 분기·지도자 대결·이야기 함대전·카드 이야기·인물 말풍선
}
