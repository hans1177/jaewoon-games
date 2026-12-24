--!strict
-- StoryChapters.luau · 인과관계로 이어지는 장(章) 이야기 (2026-11-28 오너 지시: 퀘스트 인과·흐름·몰입)
-- 한 장 = 교역에서 문제 발견 → 지상 탐험으로 원인 확인 → 해상 전투로 해결 → 선택 → 결과가 항구에 보임.
-- 모든 단계에 problem(지금 무엇이 문제인가)·cause(왜 그렇게 됐나)·result(하면 무엇이 바뀌나)를 적는다.
-- 서막(시작 국가 4장)을 마친 플레이어에게 보인다(afterPrologue). 판정은 기존 퀘스트 종류를 그대로 쓴다.
-- 이야기·인물은 게임 속 창작. 다음 장은 docs/STORY_CAUSALITY.md 양식대로 이 파일에 이어 붙인다.
local Q: { any } = {}
local HAND: { [string]: { string } } = {}
local CH1 = "제1장 · 막힌 항로"
local GUIDE1 = "얀센(암스테르담 양모 상인)"

table.insert(Q, { id = "ch1_1", name = "멈춘 직조소", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main",
	summary = "제1장 · 막힌 항로 — 양모 6개를 암스테르담에 납품", kind = "deliver", goodId = "wool", portId = "amsterdam", amount = 6,
	problem = "북해 양모선이 사라져 직조소가 멈췄고 셀키 괴담이 퍼진다.",
	cause = "선원들의 마지막 편지에 포스 만의 이상한 목소리가 기록돼 있다.",
	result = "직조소가 다시 돌고, 얀센이 '배가 사라지는 물길'을 알려 준다.",
	speaker = "얀센", speakerRole = "양모 상인", line = "셀키 소문이 돌지만 배가 사라진 까닭부터 알아야 하네.",
	rewardCoins = 500, rewardFame = 10, rewardCareer = "trade", rewardXp = 80 })
HAND["ch1_1"] = { "북해 섬들에는 물범이 사람의 모습을 취한다는 셀키 전승이 있다. 암스테르담의 양모 상인 얀센은 실종된 배의 선원이 남긴 편지를 읽는다. 마지막 문장은 안개 속에서 사람 목소리를 들었다는 말이었다. 멈춘 베틀을 살릴 양모 여섯 짐을 먼저 구하자. 실종 편지 아래에는 두 줄 파도 인장이 있었다. 얀센은 어느 상단의 문양인지 모른다고 했다.",
	"베틀이 돌아가자 얀센은 실종 선박의 기록을 펼쳤다. 마지막으로 목격된 곳은 에든버러의 포스 만이었다. 셀키 이야기인지 사람의 속임수인지, 물범이 떠난 해안을 찾아보자. 얀센은 인장을 일지에 베껴 두었다." }

table.insert(Q, { id = "ch1_2", name = "물범이 떠난 물길", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main", after = "ch1_1",
	summary = "제1장 · 막힌 항로 — 에든버러 포스 만 해안을 탐험해 물범 발견", kind = "discover_card", exploreSite = "edinburgh_coast", portId = "edinburgh", cardId = "zoo_seal", amount = 1,
	problem = "셀키 괴담 때문에 어부들이 포스 만에 접근하지 않는다.",
	cause = "물범이 떠난 뒤 바위에서 이상한 소리와 사람의 흔적이 발견됐다.",
	result = "물범 서식지 뒤편에서 숨겨 둔 배의 밧줄 자국을 찾는다 — 해적의 은신처다.",
	speaker = "얀센", speakerRole = "양모 상인", line = "셀키는 전설일세. 물범이 떠난 곳에 남은 흔적을 찾아보게.",
	rewardCoins = 600, rewardFame = 12, rewardCareer = "adventure", rewardXp = 100 })
HAND["ch1_2"] = { "포스 만의 어부는 물범이 사라진 밤마다 바위 사이에서 노랫소리가 들렸다고 한다. 북쪽 섬에서 전해 온 셀키 이야기와 닮았지만 어부도 진실을 알지 못한다. 물범의 새로운 서식지를 관찰하고 바위 뒤편의 흔적을 살피자. 전설은 단서일 뿐 증거가 아니다. 어부가 주운 화물표에는 편지와 닮은 파도 인장이 찍혀 있었다.",
	"물범은 바깥 바위에 살아 있었다. 빈 서식지 뒤에는 밧줄에 쓸린 흔적과 사람의 발자국이 남아 있었다. 실종을 셀키 탓으로 돌린 것은 해적이었다. 이제 상선을 지킬 차례다. 두 기록은 사람의 속임수를 가리키지만 누가 인장을 만들었는지는 알 수 없었다." }

table.insert(Q, { id = "ch1_3", name = "숨은 돛을 쫓아라", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main", after = "ch1_2",
	summary = "제1장 · 막힌 항로 — 해전에서 2번 승리해 은신처의 해적선 쫓아내기", kind = "win", amount = 2,
	problem = "포스 만에 숨은 해적선이 양모선을 노린다.",
	cause = "은신처가 들킨 해적들이 먼저 상선을 덮치려 한다.",
	result = "해적선이 물러나 북해 양모 항로가 다시 열린다.",
	speaker = "얀센", speakerRole = "양모 상인", line = "은신처를 들켰으니 놈들이 먼저 움직일 거야. 바다에서 끝내 주게.",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "battle", rewardXp = 160 })
HAND["ch1_3"] = { "안개를 이용하던 해적들의 은신처가 드러났다. 얀센은 실종된 선박의 가족들이 여전히 부두에서 기다린다고 전한다. 해적선과 두 차례 싸워 양모 항로를 확보하자. 이번 항해의 상대는 전설 속 존재가 아니라 사람이다. 브로디의 화물표와 실종 기록의 인장이 닮아 있었다.",
	"두 번째 해적선이 물러나고 붙잡힌 선장 브로디가 굶주린 고향 이야기를 꺼냈다. 전설을 악용한 죄와 선원들의 생계가 한 사람의 운명에 얽혔다. 이제 그의 처분을 정해야 한다. 브로디는 파도 인장을 여러 상단의 화물표에서 베꼈다고 털어놓았다." }

table.insert(Q, { id = "ch1_4", name = "무릎 꿇은 선장", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main", after = "ch1_3",
	summary = "제1장 · 막힌 항로 — 붙잡은 해적 선장을 어떻게 할지 고르기", kind = "choice", amount = 1, choiceKey = "ch1_captain",
	choices = {
		{ value = "law", label = "항만청에 넘긴다 (법대로)", result = "항만청에 브로디를 인계하는 결말을 선택했다." },
		{ value = "crew", label = "브로디의 상선 복귀를 돕는다 (두 번째 기회)", result = "선장이 해적들이 쓰던 지름길을 알려 준다." },
	},
	problem = "굶주림 때문에 해적이 된 선장이 처분을 기다린다.",
	cause = "고향 어장이 망해 먹고살 길이 없었다.",
	result = "고른 길에 따라 다음 이야기에서 돕는 사람이 달라진다.",
	speaker = "브로디", speakerRole = "해적 선장", line = "우리 선원들도 다시 일할 기회를 얻을 수 있겠소?",
	rewardCoins = 0, rewardFame = 0, rewardXp = 40 })
HAND["ch1_4"] = { "브로디는 자신이 셀키 소문을 퍼뜨렸다고 털어놓는다. 피해 상인들은 항만청의 재판을 원한다. 그와 함께했던 선원들은 다시 일할 기회를 바란다. 법의 책임과 재기의 가능성 사이에서 결정하자. 그의 증언만으로 다른 항구 사건까지 같은 범인의 소행이라 단정할 수는 없었다.",
	"결정이 부두에 전해졌다. 이제 소문 대신 실제 항로의 안전을 증명할 마지막 양모 운송이 남았다. 어느 쪽을 택하더라도 인장 기록은 얀센의 일지에 남는다." }

table.insert(Q, { id = "ch1_5a", name = "순찰선이 지키는 길", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main", after = "ch1_4", needChoice = "ch1_captain=law",
	summary = "제1장 · 막힌 항로 — 열린 항로로 양모 10개를 암스테르담에 납품", kind = "deliver", goodId = "wool", portId = "amsterdam", amount = 10,
	problem = "한 달 밀린 주문 때문에 직조소에 양모가 아직 모자란다.",
	cause = "항로가 막혀 있던 동안 주문이 쌓였다.",
	result = "직조소의 마지막 주문을 채우고 암스테르담 길드 허가증을 받는다(특산품·명품 거래).", rewardPermit = "amsterdam",
	speaker = "얀센", speakerRole = "양모 상인", line = "항만청 순찰선이 붙었다네! 이제 마음 놓고 실어 오게.",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 220 })
HAND["ch1_5a"] = { "항만청은 브로디를 인계받고 순찰을 늘렸다. 실종을 두려워하던 양모 상인들이 다시 운송에 나섰다. 양모 열 짐을 실어 암스테르담의 밀린 주문을 마치자. 얀센은 항만청에 사건 기록을 제출하고 사본을 간직했다.",
	"직조공들은 겨울옷을 만들기 시작했다. 얀센은 길드 추천서에 도장을 찍고, 셀키 전설과 실제 사건을 구분해 기록했다. 이어 무라노의 유리 장인이 보낸 봉인된 편지를 건넸다. 무라노에서 온 편지에도 두 줄 파도가 찍혀 있었다." }

table.insert(Q, { id = "ch1_5b", name = "해적이 알려 준 지름길", chapter = CH1, guide = GUIDE1, afterPrologue = true, strand = "main", after = "ch1_4", needChoice = "ch1_captain=crew",
	summary = "제1장 · 막힌 항로 — 브로디의 지름길로 양모 10개를 암스테르담에 납품", kind = "deliver", goodId = "wool", portId = "amsterdam", amount = 10,
	problem = "한 달 밀린 주문 때문에 직조소에 양모가 아직 모자란다.",
	cause = "항로가 막혀 있던 동안 주문이 쌓였다.",
	result = "직조소가 다시 돌고, 브로디의 옛 선원들도 상선 일을 얻는다. 얀센의 추천으로 암스테르담 길드 허가증을 받는다(특산품·명품 거래).", rewardPermit = "amsterdam",
	speaker = "브로디", speakerRole = "전직 해적 선장", line = "모래톱 사이 물길은 우리만 알았소. 이번엔 양모를 싣고 지나가 봅시다.",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 220 })
HAND["ch1_5b"] = { "브로디는 옛 선원들과 함께 상선 일을 시작했다. 그는 안개가 걷힐 때 확인할 수 있는 모래톱의 물길을 알려 주었다. 양모 열 짐을 실어 그들의 첫 정직한 운송을 마치자. 얀센은 브로디의 증언을 자신의 장부와 대조했다.",
	"양모선이 항구에 닿고 옛 해적들은 품삯을 받았다. 얀센은 길드 추천서에 도장을 찍었다. 그는 베네치아의 유리 장인이 보낸 봉인된 편지를 건넸다. 새 편지의 파도 문양은 북해 화물표와 닮았지만 범인이 같다는 증거는 아니었다." }


-- 제2~4장: 기존 퀘스트 종류·보상·선택 저장 구조만 사용한다.
local CH2 = "제2장 · 지중해의 꺼진 불"
local GUIDE2 = "엘레나(베네치아 유리 장인)"

table.insert(Q, { id = "ch2_1", name = "꺼져 가는 유리 화로", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", afterAny = { "ch1_5a", "ch1_5b" },
	summary = "제2장 · 지중해의 꺼진 불 — 유리 6개를 베네치아에 납품", kind = "deliver", amount = 6, goodId = "glass", portId = "venice",
	problem = "무라노 공방의 화로가 꺼지고 제작 비밀을 요구하는 편지가 도착했다.",
	cause = "원료선이 끊긴 시점과 협박 편지의 도착 시점이 겹친다.",
	result = "급한 주문을 처리하고 원료 선단의 행방을 추적할 단서를 얻는다.",
	speaker = "엘레나", speakerRole = "유리 장인", line = "유리 여섯 짐이면 주문은 살려요. 하지만 누군가 공방의 비밀을 노려요.",
	rewardCoins = 800, rewardFame = 15, rewardCareer = "trade", rewardXp = 120 })
HAND["ch2_1"] = { "1291년 베네치아는 화재 위험을 줄이기 위해 유리 화로를 무라노로 옮기도록 했다. 이 역사에서 출발한 가상의 사건에서 장인 엘레나의 공방은 원료선이 끊겨 불을 끄고 있다. 익명의 편지는 공방의 비밀을 넘기면 운송을 재개해 주겠다고 협박한다. 먼저 유리 여섯 짐을 마련해 밀린 주문을 막자. 북해의 두 줄 파도 인장을 보여 주자 엘레나는 공방의 진짜 봉인은 다르다고 말했다.",
	"급한 주문을 처리한 엘레나는 편지와 원료 장부를 건넸다. 봉인의 문양이 무라노 하역장의 기록과 닮았다. 석영과 장부를 대조할 차례다. 진짜 봉인과 의심스러운 편지를 나란히 놓았다." }

table.insert(Q, { id = "ch2_2", name = "모래에 남은 봉인", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", after = "ch2_1",
	summary = "제2장 · 지중해의 꺼진 불 — 무라노 원료 하역장에서 석영 발견", kind = "discover_card", amount = 1, portId = "venice", exploreSite = "venice_murano", cardId = "min_quartz", loreCardId = "min_quartz", loreText = "무라노 공방의 원료 하역장에서 석영과 선단 장부를 비교했다. 원료 부족은 산지 고갈이 아니라 가상의 항로 봉쇄 때문이었다.",
	problem = "협박 편지의 봉인과 원료선 실종이 관련 있는지 밝혀야 한다.",
	cause = "정상적인 석영은 남아 있는데 라구사로 이어지는 운송 장부에 이상이 있다.",
	result = "원료 공급지가 아니라 해상 봉쇄가 문제라는 증거를 찾는다.",
	speaker = "엘레나", speakerRole = "유리 장인", line = "석영과 장부를 대조해요. 편지의 봉인도 확인해 줘요.",
	rewardCoins = 1000, rewardFame = 17, rewardCareer = "adventure", rewardXp = 160 })
HAND["ch2_2"] = { "무라노 하역장에는 정상적인 석영이 남아 있다. 엘레나는 협박 편지의 봉인과 원료선의 기록을 비교해 달라고 부탁한다. 원료가 부족한 것이 아니라 누군가 운송을 막는다면 장부의 빈칸을 설명할 수 있다. 라구사에서 돌아온 상인의 증언도 확인하자. 엘레나는 파도 문양 옆 장인의 표시가 거꾸로 찍혔다고 지적했다.",
	"석영은 정상이고 장부에는 라구사 앞바다에서 요구한 통행료가 남아 있었다. 공방의 비밀을 노린 협박과 해상 봉쇄가 하나의 사건으로 이어졌다. 봉쇄 함대를 막아야 한다. 북해와 비슷한 속임수지만 이번에는 별도의 가상 봉쇄 사건이었다." }

table.insert(Q, { id = "ch2_3", name = "유리 항로의 봉쇄선", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", after = "ch2_2",
	summary = "제2장 · 지중해의 꺼진 불 — 라구사에서 이야기 봉쇄 함대전 완수", kind = "war_clear", amount = 1, portId = "ragusa", warId = "war_ch2", backdrop = "med_east",
	problem = "사략 함대가 원료선을 막아 베네치아 공방을 멈추게 했다.",
	cause = "봉쇄선이 상선의 통행을 독점하고 과도한 통행료를 요구한다.",
	result = "무라노 원료선이 돌아올 수 있는 항로를 연다.",
	speaker = "엘레나", speakerRole = "유리 장인", line = "라구사에서 길을 열어 줘요. 화로를 다시 지피고 싶어요.",
	rewardCoins = 1200, rewardFame = 23, rewardCareer = "battle", rewardXp = 220 })
HAND["ch2_3"] = { "라구사 앞바다의 가상 사략 함대가 통행료와 장인들의 비밀을 요구한다. 원료선은 공방의 기술을 빼앗기지 않으려고 항구 밖에서 기다리고 있다. 전투 본부의 이야기 함대전에서 봉쇄를 풀자. 위조 봉인의 기록은 이번 함대전의 가상 배경이 된다.",
	"원료선은 길을 되찾았다. 길드 대표 마르코와 감찰관 비토는 장인의 기술과 생계를 어떻게 지킬지 서로 다른 제안을 한다. 엘레나는 결정을 맡긴다. 인장을 기록한 장부의 사본을 공방에 남겼다." }

table.insert(Q, { id = "ch2_4", name = "길드의 약속과 공화국의 봉인", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", after = "ch2_3",
	summary = "제2장 · 지중해의 꺼진 불 — 상인 길드와 공화국 중 항로 관리 방안 선택", kind = "choice", amount = 1,
	problem = "열린 항로를 누가 지킬지 합의가 되지 않는다.",
	cause = "길드는 신속한 운송을, 감찰관은 공정한 검사와 질서를 원한다.",
	result = "선택한 상대가 마지막 납품을 돕고 공방의 새 거래 방식이 결정된다.",
	speaker = "엘레나", speakerRole = "유리 장인", line = "길드도 공화국도 일리가 있어요. 어느 쪽과 함께할까요?",
	choiceKey = "ch2_patron", choices = {
		{ value = "guild", label = "상인 길드와 공동 운송", result = "길드가 작은 공방들의 운송을 공동으로 맡는다." },
		{ value = "republic", label = "공화국의 공정 검사", result = "감찰관이 공개 장부와 순찰을 책임진다." },
	},
	rewardCoins = 0, rewardFame = 0, rewardXp = 40 })
HAND["ch2_4"] = { "마르코는 장인들이 공동 운송과 상호 보호를 맡자고 제안한다. 비토는 통행료 장부를 공개하되 장인의 제작 비법은 보호하겠다고 한다. 두 사람의 의견은 생계와 공정한 거래를 위한 서로 다른 해법이다. 마지막 운송 방식을 선택하자. 마르코와 비토는 진짜 화물표의 출처를 확인해야 한다는 데 동의했다.",
	"결정이 공방에 전해졌다. 장인의 비밀을 지키면서 밀린 주문을 채울 마지막 유리 선단이 준비된다. 어느 방식이든 원래 기록을 확인할 수 있어야 한다." }

table.insert(Q, { id = "ch2_5a", name = "함께 나르는 유리", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", after = "ch2_4",
	summary = "제2장 · 지중해의 꺼진 불 — 길드의 공동 운송으로 유리 10개를 베네치아에 납품", kind = "deliver", amount = 10, goodId = "glass", portId = "venice", needChoice = "ch2_patron=guild",
	problem = "작은 공방들은 아직 밀린 주문을 감당하지 못한다.",
	cause = "봉쇄 기간에 운송비와 미처리 주문이 쌓였다.",
	result = "길드의 공동 운송으로 공방 주문을 채우고 인도양 후추 상인의 편지를 받는다.",
	speaker = "마르코", speakerRole = "상인 길드 대표", line = "여러 공방의 몫을 한꺼번에 나릅시다. 이번에는 작은 장인도 빠뜨리지 않겠소.",
	rewardCoins = 1800, rewardFame = 40, rewardCareer = "trade", rewardXp = 250 })
HAND["ch2_5a"] = { "마르코는 작은 공방도 비용을 나눠 낼 수 있도록 공동 운송 장부를 작성했다. 엘레나와 장인들은 유리 제작의 비밀을 간직한 채 다시 일할 준비를 한다. 유리 열 짐을 납품해 약속을 마치자. 마르코는 공동 장부에 화물표 확인 약속을 적었다.",
	"화로마다 불이 켜지고 엘레나는 협박 편지를 사건 기록에 남겼다. 인도양에서 도착한 다음 편지에는 후추 자루에 찍힌 기이한 새 문양이 그려져 있었다. 새 편지의 새 문양 옆에도 두 줄 파도가 있었다." }

table.insert(Q, { id = "ch2_5b", name = "공개 장부의 첫 선단", chapter = CH2, guide = GUIDE2, afterPrologue = true, strand = "main", after = "ch2_4",
	summary = "제2장 · 지중해의 꺼진 불 — 공화국의 검사로 유리 10개를 베네치아에 납품", kind = "deliver", amount = 10, goodId = "glass", portId = "venice", needChoice = "ch2_patron=republic",
	problem = "상인들이 새 항로에서도 부당한 통행료를 걱정한다.",
	cause = "예전 봉쇄 때문에 장부와 운송 계약을 믿지 못한다.",
	result = "공개 검사로 마지막 주문을 채우고 인도양 후추 상인의 편지를 받는다.",
	speaker = "비토", speakerRole = "공화국 감찰관", line = "검사 장부는 누구나 보게 하겠소. 유리 선단을 안심하고 보내 주시오.",
	rewardCoins = 1800, rewardFame = 40, rewardCareer = "trade", rewardXp = 250 })
HAND["ch2_5b"] = { "비토는 통행료와 화물의 기록을 공개하고 장인의 기술 자체는 공개하지 않기로 했다. 작은 공방도 같은 검사 기준으로 선적한다. 유리 열 짐을 납품해 새 약속을 마치자. 비토는 공방 원본과 검사 장부를 대조하기로 했다.",
	"공방의 불빛이 석호에 비쳤다. 엘레나는 캘리컷에서 온 편지와 후추 자루의 기이한 새 문양을 보여 주었다. 이번에는 인도양의 수수께끼가 기다린다. 캘리컷의 편지에는 새의 날개 아래 두 줄 파도가 있었다." }
local CH3 = "제3장 · 인도양의 검은 향신료"
local GUIDE3 = "미라(캘리컷 후추 상인)"

table.insert(Q, { id = "ch3_1", name = "팔리지 않는 검은 금", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", afterAny = { "ch2_5a", "ch2_5b" },
	summary = "제3장 · 인도양의 검은 향신료 — 후추 8개를 캘리컷 공동 창고에 납품", kind = "deliver", amount = 8, goodId = "pepper", portId = "calicut",
	problem = "후추 값이 폭락하고 거대한 새 로크가 배를 삼켰다는 소문이 돈다.",
	cause = "구매 선단이 끊겼고 후추 자루에 정체불명의 새 표식이 찍혔다.",
	result = "공동 창고의 첫 물량을 모아 농가의 주문을 확보한다.",
	speaker = "미라", speakerRole = "후추 상인", line = "신밧드 이야기 같은 소문이 돌아요. 농가의 물량부터 모아 줘요.",
	rewardCoins = 1100, rewardFame = 20, rewardCareer = "trade", rewardXp = 180 })
HAND["ch3_1"] = { "말라바르의 후추 교역은 계절풍과 여러 항구의 상인들을 잇는 실제 역사에 뿌리를 둔다. 가상의 상인 미라는 후추 구매선이 끊기자 선원들이 신밧드 항해담의 거대한 새 로크를 두려워한다고 전한다. 사라진 선단의 표식이 그 새와 닮았다는 것이다. 우선 공동 창고의 후추 여덟 짐을 채우자. 엘레나의 편지를 받은 미라는 새 문양의 출처부터 조사하자고 했다.",
	"공동 창고의 계약이 시작됐다. 미라는 농부가 본 새 문양과 수확 장부를 비교해 달라고 한다. 말라바르의 후추밭으로 향하자. 미라는 로크 옆 파도 인장이 찍힌 화물표를 따로 보관했다." }

table.insert(Q, { id = "ch3_2", name = "덩굴 아래의 거래 흔적", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", after = "ch3_1",
	summary = "제3장 · 인도양의 검은 향신료 — 말라바르 해안의 캘리컷 후추밭에서 후추 덩굴 발견", kind = "discover_card", amount = 1, portId = "calicut", exploreSite = "calicut_pepper", cardId = "bot_pepper_vine", loreCardId = "bot_pepper_vine", loreText = "말라바르 후추 농가에서 덩굴과 수확 장부를 확인했다. 가상의 해적이 항로 정보를 숨겨 농가와 상선의 거래를 막고 있었다.",
	problem = "후추밭은 정상인데 로크 소문 때문에 구매선이 오지 않는다.",
	cause = "중개상이 새 문양을 사용해 실제 항로 기록을 숨겼다.",
	result = "후추 수확과 거래 장부를 대조해 해적 중개상의 속임수를 밝힌다.",
	speaker = "미라", speakerRole = "후추 상인", line = "로크는 항해담 속 새예요. 덩굴과 장부에서 진짜 단서를 찾아요.",
	rewardCoins = 1300, rewardFame = 22, rewardCareer = "adventure", rewardXp = 220 })
HAND["ch3_2"] = { "신밧드의 로크는 오래된 항해 문학에 등장하는 상상의 새다. 말라바르 후추밭의 농부는 그 새를 그린 거래 표식을 내놓는다. 덩굴과 수확 기록을 살펴보면 후추가 모자라지 않다는 것을 확인할 수 있다. 장부에서 구매선의 이름이 지워진 까닭을 찾아보자. 농가의 거래표와 중개상의 표에는 같은 새가 있지만 날개 아래 파도 표시가 달랐다.",
	"수확은 정상이고 새 문양은 중개상이 쓰는 표식이었다. 신밧드의 이야기를 빌려 항로를 감춘 가상의 해적 선장이 드러났다. 그는 장부를 걸고 카드 대결을 제안한다. 중개상이 신뢰받는 표식을 흉내 냈다는 가상의 사건 기록이 완성됐다." }

table.insert(Q, { id = "ch3_3", name = "해적 선장의 카드판", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", after = "ch3_2",
	summary = "제3장 · 인도양의 검은 향신료 — 캘리컷 해적 선장의 라자라자 지도자 덱에 승리", kind = "duel_leader", amount = 1, portId = "calicut", leaderId = "rajaraja", duelFaction = "southeast_asia", backdrop = "malabar",
	problem = "해적 선장이 구매 선단의 항로를 독점한다.",
	cause = "숨긴 항로를 이용해 농가에는 낮은 가격만 제시했다.",
	result = "카드 대결에서 이겨 항로 기록을 되찾는다.",
	speaker = "미라", speakerRole = "후추 상인", line = "그 선장은 라자라자 지도자 덱을 쓰더군요. 이기고 항로 장부를 받아 와요.",
	rewardCoins = 1500, rewardFame = 28, rewardCareer = "battle", rewardXp = 280 })
HAND["ch3_3"] = { "가상의 해적 선장은 로크 표식이 찍힌 장부를 탁자에 올렸다. 그는 촐라 왕조의 라자라자 지도자 카드를 사용하는 전략가이지 실존 왕 자신이 아니다. 미라는 항로 장부를 걸고 정식 카드 대결을 제안한다. 일지의 대결 버튼에서 승부를 끝내자. 선장은 장부의 파도 인장을 두드렸다. \"그림을 믿으면 글자를 읽지 않지.\"",
	"선장은 약속대로 구매선의 항로 장부를 건넸다. 미라와 아룬은 농가와 상선을 함께 살릴 방법을 놓고 의견을 나눈다. 누가 다음 교역을 맡을지 정하자. 되찾은 장부는 그림만으로 거래의 진실을 보증할 수 없음을 보여 줬다." }

table.insert(Q, { id = "ch3_4", name = "농가의 계약과 열린 시장", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", after = "ch3_3",
	summary = "제3장 · 인도양의 검은 향신료 — 공동 계약과 열린 시장 중 후추 거래 방안 선택", kind = "choice", amount = 1,
	problem = "되찾은 거래망을 어떤 방식으로 운영할지 의견이 갈린다.",
	cause = "농가는 안정된 계약을, 상선은 열린 경쟁을 바란다.",
	result = "선택에 따라 마지막 후추 운송을 돕는 인물이 달라진다.",
	speaker = "미라", speakerRole = "후추 상인", line = "농가의 안정도, 항구의 경쟁도 중요해요. 함께 결정해요.",
	choiceKey = "ch3_market", choices = {
		{ value = "coop", label = "농가 공동 계약", result = "미라가 재배 농가의 공동 계약을 맡는다." },
		{ value = "open", label = "여러 상선에 열린 거래", result = "아룬이 여러 구매자의 항로를 공개한다." },
	},
	rewardCoins = 0, rewardFame = 0, rewardXp = 40 })
HAND["ch3_4"] = { "미라는 농가가 공동으로 계약해야 다음 수확을 지킬 수 있다고 말한다. 아룬은 계절풍을 따라 오는 여러 선단에 기회를 열어야 독점이 되살아나지 않는다고 답한다. 로크의 전설을 이용한 거짓말이 반복되지 않을 거래 방식을 선택하자. 미라는 농가의 원본을, 아룬은 구매자에게 공개할 사본을 들고 왔다.",
	"선택이 부두에 전해졌다. 코친에서 새 계약의 첫 후추 선적을 기다린다. 두 방식 모두 기록 출처를 확인하는 약속을 남긴다." }

table.insert(Q, { id = "ch3_5a", name = "농가의 공동 선적", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", after = "ch3_4",
	summary = "제3장 · 인도양의 검은 향신료 — 공동 계약 후추 12개를 코친에 납품", kind = "deliver", amount = 12, goodId = "pepper", portId = "cochin", needChoice = "ch3_market=coop",
	problem = "농가의 공동 계약 물량이 아직 채워지지 않았다.",
	cause = "거래가 중단된 동안 농가마다 운송 약속이 흩어졌다.",
	result = "공동 선적을 마치고 나가사키 교역 금지령 소식을 듣는다.",
	speaker = "미라", speakerRole = "후추 상인", line = "농가들이 함께 계약했어요. 코친으로 후추를 보내요.",
	rewardCoins = 2400, rewardFame = 50, rewardCareer = "trade", rewardXp = 320 })
HAND["ch3_5a"] = { "미라는 농가별 몫이 기록된 공동 계약서를 준비했다. 후추 열두 짐을 코친에 보내면 계절풍에 맞춰 새 거래를 시작할 수 있다. 농부들이 스스로 다음 수확을 준비하게 하자. 농가별 원본에는 중개상의 가짜 파도 표식을 쓰지 않기로 했다.",
	"후추 선단의 장부에서 로크 문양은 더 이상 협박의 표식이 아니었다. 미라는 나가사키에서 도착한 편지를 건넸다. 거기에는 안개 속에서 보았다는 이름 없는 배가 그려져 있었다. 하루의 편지에는 이름 없는 배의 화물표에서도 비슷한 위조 흔적을 보았다는 글이 있었다." }

table.insert(Q, { id = "ch3_5b", name = "다시 열린 후추 항로", chapter = CH3, guide = GUIDE3, afterPrologue = true, strand = "main", after = "ch3_4",
	summary = "제3장 · 인도양의 검은 향신료 — 열린 시장 후추 12개를 코친에 납품", kind = "deliver", amount = 12, goodId = "pepper", portId = "cochin", needChoice = "ch3_market=open",
	problem = "새로 참여한 상선들이 첫 계약을 기다리고 있다.",
	cause = "독점 중개상이 숨겨 온 항로 때문에 구매자가 떠났다.",
	result = "다시 열린 후추 항로의 첫 납품을 마치고 나가사키 소식을 듣는다.",
	speaker = "아룬", speakerRole = "항해자", line = "장부를 모두에게 보여 줬소. 코친으로 첫 후추를 보냅시다.",
	rewardCoins = 2400, rewardFame = 50, rewardCareer = "trade", rewardXp = 320 })
HAND["ch3_5b"] = { "아룬은 여러 구매자의 항로 기록을 공유하고 후추 선단을 준비했다. 코친으로 열두 짐을 보내 새 거래의 첫 기록을 남기자. 상인들이 더는 한 중개상의 소문에 의존하지 않게 된다. 아룬은 구매자마다 계약 사본을 비교할 수 있게 하기로 했다.",
	"코친의 상선들이 계절풍을 타고 떠났다. 아룬은 나가사키의 통역관이 보낸 편지를 건넸다. 편지 속 그림에는 깃발도 이름도 없는 배가 있었다. 하루는 서로 다른 배의 기록에 같은 두 줄 파도 인장이 찍힌 까닭을 물었다." }
local CH4 = "제4장 · 동아시아의 닫힌 문"
local GUIDE4 = "하루(나가사키 통역관)"

table.insert(Q, { id = "ch4_1", name = "데지마에 멈춘 상자", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", afterAny = { "ch3_5a", "ch3_5b" },
	summary = "제4장 · 동아시아의 닫힌 문 — 설탕 6개를 나가사키의 허가 창고에 납품", kind = "deliver", amount = 6, goodId = "sugar", portId = "nagasaki",
	problem = "위조 항해 기록으로 허가 화물이 멈추고 유령선 괴담이 퍼진다.",
	cause = "같은 선박이 서로 다른 날짜에 나타났다는 기록 때문에 관리가 출입을 의심한다.",
	result = "허가 창고의 주문을 채우고 서적과 지도 기록을 조사할 허락을 얻는다.",
	speaker = "하루", speakerRole = "통역관", line = "후나유레이 소문도 있지만, 먼저 허가 화물과 실제 장부를 확인해요.",
	rewardCoins = 1500, rewardFame = 28, rewardCareer = "trade", rewardXp = 240 })
HAND["ch4_1"] = { "1641년 네덜란드 상관이 나가사키 데지마로 옮겨진 것은 실제 역사다. 이곳의 가상 사건에서 통역관 하루는 항해 기록이 위조돼 정상 화물의 입항까지 막혔다고 말한다. 어부들 사이에는 난파자의 혼령을 이야기하는 일본 해양 전승 후나유레이 소문이 퍼지고 있다. 허가된 설탕 여섯 짐부터 창고에 납품하자. 하루는 앞선 세 지역에서 보내 온 두 줄 파도 인장 그림을 펼쳤다. \"같은 도장이 꼭 같은 배를 뜻하는 건 아니에요.\"",
	"설탕이 도착한 뒤 하루는 같은 선박이 서로 다른 날짜에 입항했다는 두 기록을 보여 주었다. 괴담보다 먼저 데지마의 목판 자료와 해도를 확인할 차례다. 서로 다른 날짜의 문서가 동일한 인장으로 꾸며져 있었다." }

table.insert(Q, { id = "ch4_2", name = "두 문서의 다른 인장", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", after = "ch4_1",
	summary = "제4장 · 동아시아의 닫힌 문 — 데지마에서 목판 인쇄 자료를 발견해 서적·지도 조사", kind = "discover_card", amount = 1, portId = "nagasaki", exploreSite = "nagasaki_dejima", cardId = "relic_woodblock", loreCardId = "relic_woodblock", loreText = "데지마의 목판 인쇄 자료와 항해 지도를 비교한 가상의 사건. 서적의 기록과 위조된 항해 문서의 출처가 서로 달랐다.",
	problem = "유령선 소문과 서로 다른 입항 기록의 관계를 밝혀야 한다.",
	cause = "위조 문서가 정상 인쇄 자료의 인장을 흉내 내 혼란을 일으켰다.",
	result = "목판 자료와 지도의 차이에서 위조 선단의 흔적을 찾는다.",
	speaker = "하루", speakerRole = "통역관", line = "괴담은 전승이에요. 목판의 인장과 항해 기록을 비교해요.",
	rewardCoins = 1700, rewardFame = 30, rewardCareer = "adventure", rewardXp = 280 })
HAND["ch4_2"] = { "하루는 목판 인쇄 자료와 항해 기록의 인장을 펼친다. 어부가 본 유령선의 소문과 입항 기록이 같은 날짜를 가리키는지 살펴보자. 괴담을 그대로 믿지 않고 원본과 위조본의 차이를 조사한다. 두 기록 사이에서 해협의 무장 선단을 가리키는 단서가 나온다. 하루는 목판의 글자와 허가 문서의 인장을 대조했다.",
	"유령선 소문을 퍼뜨린 가상의 위조 선단이 드러났다. 항만 관리는 정상 상선을 지키기 위한 해협 작전에 동의한다. 괴담 뒤의 실제 사건을 해결하자. 두 줄 파도는 하나의 비밀 조직이 아니라 여러 가상 사건에서 베껴 쓴 신뢰의 문양이었다." }

table.insert(Q, { id = "ch4_3", name = "해협의 위조 깃발", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", after = "ch4_2",
	summary = "제4장 · 동아시아의 닫힌 문 — 나가사키에서 이야기 해협 함대전 완수", kind = "war_clear", amount = 1, portId = "nagasaki", warId = "war_ch4", backdrop = "east_china",
	problem = "위조 문서를 이용한 무장 선단이 정상 상선의 출입을 방해한다.",
	cause = "거짓 허가증으로 통행을 가장한 선단이 해협에 남아 있다.",
	result = "해협에서 무장 선단을 몰아내 정상 화물의 통행 조건을 마련한다.",
	speaker = "하루", speakerRole = "통역관", line = "나가사키 전투 본부에서 해협 작전을 맡아 주세요. 정상 상선이 기다려요.",
	rewardCoins = 1900, rewardFame = 36, rewardCareer = "battle", rewardXp = 340 })
HAND["ch4_3"] = { "해협의 무장 선단은 정체를 감추고 정상 상선의 입항을 방해해 왔다. 하루는 실종 소문으로 겁먹은 선원들의 편지를 가져왔다. 전투 본부의 이야기 함대전에서 위조 선단을 물러나게 하자. 이번 작전의 상대는 신화 속 유령이 아니라 게임 속 위조 선단이다.",
	"정상 선단이 입항할 길을 되찾았다. 하루는 두 언어의 공동 기록을, 관리 겐은 공식 허가를 중심으로 검사를 다시 시작하자고 제안한다. 어느 방식으로 신뢰를 회복할지 정하자. 해협 작전 완료를 마지막 사건 기록에 남겼다." }

table.insert(Q, { id = "ch4_4", name = "서적의 길과 항만의 약속", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", after = "ch4_3",
	summary = "제4장 · 동아시아의 닫힌 문 — 공동 검수와 공식 허가 중심 교역 중 선택", kind = "choice", amount = 1,
	problem = "교역을 다시 열되 위조 문서가 반복되지 않게 해야 한다.",
	cause = "통역관은 공동 기록을, 항만 관리는 엄격한 허가 확인을 중시한다.",
	result = "고른 방식으로 마지막 선적을 완수하고 항해 일지를 마무리한다.",
	speaker = "하루", speakerRole = "통역관", line = "공동 기록도 허가 확인도 중요해요. 어떤 길을 택할까요?",
	choiceKey = "ch4_treaty", choices = {
		{ value = "records", label = "통역관의 공동 기록과 검수", result = "하루가 두 언어로 된 공동 장부를 맡는다." },
		{ value = "permit", label = "항만 관리의 공식 허가", result = "관리 겐이 허가와 검사를 책임진다." },
	},
	rewardCoins = 0, rewardFame = 0, rewardXp = 40 })
HAND["ch4_4"] = { "하루는 두 언어의 기록을 대조하면 위조를 발견하기 쉽다고 말한다. 겐은 항만의 공식 허가를 확인해야 상인과 선원 모두가 보호된다고 말한다. 둘 다 데지마의 기존 교역 제한을 존중하면서 정상 화물을 지키려 한다. 마지막 선적의 검사 방식을 선택하자. 하루와 겐은 앞선 세 지역의 장부를 읽고 원본 출처 확인에는 동의했다.",
	"두 사람은 결정을 받아들였다. 허가된 화물이 입항하면 소문 대신 실제 기록으로 사건을 마무리할 수 있다. 네 바다를 묶는 마지막 약속이 기록됐다." }

table.insert(Q, { id = "ch4_5a", name = "두 언어의 선적 장부", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", after = "ch4_4",
	summary = "제4장 · 동아시아의 닫힌 문 — 공동 기록에 따라 설탕 10개를 나가사키에 납품", kind = "deliver", amount = 10, goodId = "sugar", portId = "nagasaki", needChoice = "ch4_treaty=records",
	problem = "교역 재개를 증명할 첫 공동 장부가 아직 비어 있다.",
	cause = "정상 상선의 거래 기록이 위조 문서와 함께 막혀 있었다.",
	result = "공동 검수의 첫 선적을 끝내고 네 장의 항해 일지를 완성한다.",
	speaker = "하루", speakerRole = "통역관", line = "설탕을 보내 줘요. 두 언어의 장부에 같은 기록을 남길게요.",
	rewardCoins = 3200, rewardFame = 65, rewardCareer = "trade", rewardXp = 420 })
HAND["ch4_5a"] = { "하루는 두 언어로 된 공동 장부를 준비했다. 허가된 설탕 열 짐의 선적을 기록해 양쪽 상인들이 같은 내용을 확인하도록 하자. 유령선의 이야기는 해양 전승으로 남기되 위조 사건의 기록과 구분한다. 하루는 네 지역의 인장 그림을 공동 장부의 참고 자료로 묶었다.",
	"공동 장부가 채워졌다. 하루는 북해의 셀키, 무라노의 비밀, 인도양의 로크, 데지마의 유령선 사건을 묶었다. 사실과 전설, 그리고 네가 내린 선택은 각각 다른 기록으로 항해 일지에 남았다. 두 줄 파도의 수수께끼는 닫혔다. 같은 그림이 진실을 보증하지 않는다는 교훈과 발견한 지식의 기록이 남았다." }

table.insert(Q, { id = "ch4_5b", name = "허가된 구리 선단", chapter = CH4, guide = GUIDE4, afterPrologue = true, strand = "main", after = "ch4_4",
	summary = "제4장 · 동아시아의 닫힌 문 — 공식 허가에 따라 구리 10개를 나가사키에 납품", kind = "deliver", amount = 10, goodId = "copper", portId = "nagasaki", needChoice = "ch4_treaty=permit",
	problem = "허가된 화물도 첫 정상 검사를 통과해야 한다.",
	cause = "위조 사건 뒤 정상적인 거래를 다시 증명해야 한다.",
	result = "공식 검사의 첫 선적을 끝내고 네 장의 항해 일지를 완성한다.",
	speaker = "겐", speakerRole = "항만 관리", line = "허가증을 확인했소. 구리 선단을 정해진 창고로 보내 주시오.",
	rewardCoins = 3200, rewardFame = 65, rewardCareer = "trade", rewardXp = 420 })
HAND["ch4_5b"] = { "겐은 공식 허가 장부를 열고 구리 선단의 기록을 확인한다. 허가된 구리 열 짐의 납품을 마쳐 항만의 정상 거래를 증명하자. 하루는 유령선 소문의 출처와 확인된 사실을 구분해 기록한다. 겐은 네 지역의 인장 그림을 공식 검사 기록의 참고 자료로 묶었다.",
	"정상 화물이 기록되고 창고가 열렸다. 하루는 네 바다에서 찾아낸 진실과 전설, 그리고 선장의 결정을 항해 일지에 묶었다. 다음 항해에서도 그 기록이 길잡이가 된다. 두 줄 파도의 수수께끼는 닫혔다. 문서 출처를 확인하는 약속과 발견한 지식의 기록이 남았다." }


-- 제5~8장 (2026-11-29 오너: "해상·해전·미스터리·전설·신화 퀘스트 새로 만들어서 연결까지")
-- 한 줄기: 레비아탄(신화) → 유령선(전설) → 사라진 은 함대(미스터리) → 대양의 결전(해전).
-- 네 장을 잇는 단서는 '세 줄 파도' 인장 — 전설을 이용해 항로를 막아 온 밀수 연합의 표식이다.
-- 전설·신화 자체는 사실로 단정하지 않는다. 확인된 사실·전승·선택을 따로 기록한다(앞 장과 같은 원칙).
local CH5 = "제5장 · 북해의 레비아탄"
local GUIDE5 = "잉그리드(베르겐 고래잡이 선주)"

table.insert(Q, { id = "ch5_1", name = "부서진 고래잡이 배", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", afterAny = { "ch4_5a", "ch4_5b" },
	summary = "제5장 · 북해의 레비아탄 — 목재 10개를 베르겐에 납품해 부서진 배 고치기", kind = "deliver", goodId = "timber", portId = "bergen", amount = 10,
	problem = "말스트룀 근처에서 고래잡이 배 세 척이 부서진 채 돌아왔다.",
	cause = "살아온 선원들은 '배보다 긴 검은 등'이 물 밑에서 솟았다고 증언한다.",
	result = "배가 다시 뜨고, 잉그리드가 항구 전설 비밀 기록을 보여 준다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "배부터 고쳐야 바다로 돌아갈 수 있소. 괴물 이야기는 그다음이오.",
	rewardCoins = 3400, rewardFame = 60, rewardCareer = "trade", rewardXp = 440 })
HAND["ch5_1"] = { "베르겐 부두에는 갈비뼈처럼 쪼개진 고래잡이 배 세 척이 묶여 있다. 선원들은 말스트룀 소용돌이 곁에서 배보다 긴 검은 등이 솟았다고 말한다. 늙은 어부들은 그것을 레비아탄이라 부른다. 선주 잉그리드는 소문보다 배를 먼저 살리자고 한다. 목재 열 짐을 실어 오자. 부서진 판자 하나에 낯선 인장이 찍혀 있었다. 파도가 세 줄이었다.",
	"망치 소리가 다시 부두를 채웠다. 잉그리드는 할아버지가 남긴 비밀 기록 상자를 열었다. 레비아탄을 본 날마다 같은 배가 근처에 있었다는 메모가 끼워져 있었다. 세 줄 파도 인장은 앞선 네 바다의 두 줄 파도와 닮았지만 하나가 더 많았다." }

table.insert(Q, { id = "ch5_2", name = "비밀 기록 속 레비아탄", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", after = "ch5_1",
	summary = "제5장 · 북해의 레비아탄 — 베르겐 항구 전설 비밀 기록을 탐험해 레비아탄 전승 찾기", kind = "discover_card", exploreSite = "auto_myth_bergen_high", portId = "bergen", cardId = "myth_leviathan", amount = 1,
	problem = "고래잡이들이 바다에 나가기를 두려워한다.",
	cause = "백 년 전 기록에도 같은 해역에서 '검은 등'이 나타났다고 적혀 있다.",
	result = "전승 속 레비아탄이 나타난 날마다 밀수선이 근처에 있었다는 공통점을 찾는다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "할아버지 때도 같은 소문이 돌았소. 기록을 끝까지 읽어 보시오.",
	rewardCoins = 3600, rewardFame = 64, rewardCareer = "adventure", rewardXp = 460 })
HAND["ch5_2"] = { "잉그리드의 기록 상자에는 백 년 치 목격담이 묶여 있다. 고래 떼가 사라지면 검은 등이 나타나고, 검은 등이 나타나면 고래잡이들이 바다를 비웠다. 전승을 찾아 읽고 날짜를 맞춰 보자. 괴물이 진짜인지는 아무도 모른다. 다만 기록은 거짓말을 하지 않는다.",
	"레비아탄 전승은 북쪽 바다 사람들의 두려움을 담고 있었다. 그런데 목격담이 적힌 날마다 고래기름을 실은 정체 모를 배가 피오르에 숨어 있었다. 누군가 전설을 방패로 고래 어장을 독차지하고 있었다. 기록 여백에 세 줄 파도가 또 그려져 있었다." }

table.insert(Q, { id = "ch5_3", name = "소용돌이의 검은 등", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", after = "ch5_2",
	summary = "제5장 · 북해의 레비아탄 — 베르겐에서 이야기 소용돌이 함대전 완수", kind = "war_clear", amount = 1, portId = "bergen", warId = "war_ch5", fieldWarRescue = { siteId = "bergen_cliffs", routeId = "bergen_cliff_rescue" },
	problem = "고래기름 밀수 선단이 레비아탄 소문 뒤에 숨어 어장을 막고 있다.",
	cause = "전설 덕에 아무도 말스트룀 근처를 감시하지 않았다.",
	result = "밀수 선단이 흩어지고 고래잡이 어장이 다시 열린다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "괴물이든 사람이든, 소용돌이 앞에서 정체를 드러내게 하시오.",
	rewardCoins = 4800, rewardFame = 80, rewardCareer = "battle", rewardXp = 620 })
HAND["ch5_3"] = { "말스트룀 가장자리에 검은 칠을 한 거대한 배가 숨어 있다는 제보가 들어왔다. 고래기름 밀수 선단이 그 배를 기함 삼아 고래잡이를 쫓아냈다. 출격 전에 베르겐 절벽에 고립된 선원 한 명을 바위 안쪽 피난처까지 데려갈 수 있다. 구조와는 별도로 기존 이야기 함대전에서 소용돌이 해역을 되찾자. 물 밑 그림자가 무엇이었는지는 끝내 알 수 없을지도 모른다.",
	"기함의 돛이 꺾이자 밀수꾼들은 흩어졌다. 그들의 선창에는 고래기름과 함께 세 줄 파도 인장이 찍힌 해도가 있었다. 해도에는 희망봉 너머 항로가 붉게 표시돼 있었다. 그날 밤에도 소용돌이 너머에서 커다란 물보라가 일었다. 선원들은 고래였다고도, 레비아탄이었다고도 말했다." }

table.insert(Q, { id = "ch5_4", name = "고래 어장의 내일", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", after = "ch5_3",
	summary = "제5장 · 북해의 레비아탄 — 다시 열린 고래 어장을 어떻게 할지 고르기", kind = "choice", amount = 1, choiceKey = "ch5_whale",
	choices = {
		{ value = "rest", label = "어장을 한 철 쉬게 한다 (고래 보호)", result = "고래 떼가 돌아올 때까지 고래잡이를 쉬고 청어잡이로 버틴다." },
		{ value = "hunt", label = "고래잡이를 다시 연다 (마을 생계)", result = "잉그리드의 배들이 고래기름을 실어 다시 시장으로 나선다." },
	},
	problem = "밀수꾼이 고래를 너무 많이 잡아 고래 떼가 줄었다.",
	cause = "몇 해 동안 아무도 어장을 관리하지 않았다.",
	result = "고른 길에 따라 마지막 운송 물품과 도와주는 사람이 달라진다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "고래가 줄었소. 쉬게 할지, 마을을 먹여 살릴지 정해야 하오.",
	rewardCoins = 0, rewardFame = 0, rewardXp = 60 })
HAND["ch5_4"] = { "어장은 열렸지만 고래 떼는 예전보다 훨씬 적다. 젊은 선원들은 당장 일해야 겨울을 난다고 하고, 늙은 고래잡이들은 한 철만 쉬면 고래가 돌아온다고 한다. 바다를 지킬지 마을을 지킬지 정하자. 어느 쪽이든 잉그리드는 결정을 기록에 남긴다.",
	"결정이 부두에 전해졌다. 이제 그 결정을 지킬 마지막 운송이 남았다. 붉게 표시된 해도는 잉그리드가 판 데르 베일이라는 노선장에게 보내기로 했다." }

table.insert(Q, { id = "ch5_5a", name = "청어 절임으로 버틴 겨울", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", after = "ch5_4", needChoice = "ch5_whale=rest",
	summary = "제5장 · 북해의 레비아탄 — 소금 12개를 베르겐에 납품해 청어 절임 마련", kind = "deliver", goodId = "salt", portId = "bergen", amount = 12,
	problem = "고래잡이를 쉬는 동안 마을이 겨울을 날 먹거리가 필요하다.",
	cause = "어장을 쉬게 하기로 했다.",
	result = "청어 절임으로 겨울을 나고, 이듬해 봄 고래 떼가 돌아온다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "소금만 있으면 청어로 겨울을 버틸 수 있소.",
	rewardCoins = 5200, rewardFame = 90, rewardCareer = "trade", rewardXp = 680 })
HAND["ch5_5a"] = { "고래잡이를 쉬기로 한 마을은 청어잡이로 겨울을 준비한다. 청어를 절일 소금 열두 짐을 실어 오자. 잉그리드는 어장 관리 규칙을 처음으로 장부에 적었다.",
	"봄이 오자 피오르 입구에 고래 떼의 물줄기가 솟았다. 잉그리드는 레비아탄 전승과 밀수 사건, 그리고 마을의 선택을 따로 기록했다. 세 줄 파도 인장이 찍힌 붉은 해도는 암스테르담으로 떠났다." }

table.insert(Q, { id = "ch5_5b", name = "다시 켜진 고래기름 등불", chapter = CH5, guide = GUIDE5, afterPrologue = true, strand = "main", after = "ch5_4", needChoice = "ch5_whale=hunt",
	summary = "제5장 · 북해의 레비아탄 — 고래기름 8개를 암스테르담에 납품", kind = "deliver", goodId = "whale_oil", portId = "amsterdam", amount = 8,
	problem = "마을이 겨울을 나려면 고래기름을 팔아야 한다.",
	cause = "고래잡이를 다시 열기로 했다.",
	result = "암스테르담의 등불이 다시 켜지고 마을에 품삯이 돈다.",
	speaker = "잉그리드", speakerRole = "고래잡이 선주", line = "이번엔 정직한 값으로 팔겠소. 암스테르담까지 부탁하오.",
	rewardCoins = 5200, rewardFame = 90, rewardCareer = "trade", rewardXp = 680 })
HAND["ch5_5b"] = { "고래잡이를 다시 연 마을은 밀수꾼이 빼앗아 가던 값을 되찾으려 한다. 고래기름 여덟 짐을 암스테르담에 정직한 값으로 팔자. 잉그리드는 한 철에 잡을 고래 수를 스스로 정했다.",
	"암스테르담 운하의 등불이 다시 밝아졌다. 잉그리드의 소개로 노선장 판 데르 베일이 세 줄 파도 인장이 찍힌 붉은 해도를 받아 들었다. 그는 희망봉 이야기를 꺼내자 얼굴이 굳었다." }

local CH6 = "제6장 · 안개 속의 유령선"
local GUIDE6 = "판 데르 베일(암스테르담 노선장)"

table.insert(Q, { id = "ch6_1", name = "안개 낀 부두의 노래", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", afterAny = { "ch5_5a", "ch5_5b" },
	summary = "제6장 · 안개 속의 유령선 — 암스테르담 안개 낀 부두를 탐험해 유령선 전설 찾기", kind = "discover_card", exploreSite = "amsterdam_fog", portId = "amsterdam", cardId = "myth_dutchman", amount = 1,
	problem = "희망봉으로 가는 동인도 선단이 출항을 미루고 있다.",
	cause = "붉은 돛의 유령선을 보면 배가 돌아오지 못한다는 노래가 부두에 퍼졌다.",
	result = "전설 속 유령선과 실제 목격담이 다르다는 것을 알아낸다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "나도 젊을 때 그 노래를 불렀지. 노래와 목격담을 나란히 놓아 보게.",
	rewardCoins = 5600, rewardFame = 96, rewardCareer = "adventure", rewardXp = 720 })
HAND["ch6_1"] = { "안개 낀 밤이면 암스테르담 부두의 선원들은 영원히 곶을 돌지 못하는 저주받은 배의 노래를 부른다. 붉은 돛을 본 배는 돌아오지 못한다는 것이다. 노선장 판 데르 베일은 세 줄 파도가 찍힌 해도를 접어 두고, 노래보다 목격담을 모으자고 한다. 안개 낀 부두에서 유령선 전설을 찾아보자.",
	"전설 속 유령선은 폭풍에 맞서다 저주를 받은 배였다. 그런데 최근 목격담 속 배는 폭풍이 없는 밤에만, 그것도 짐을 실은 상선 곁에만 나타났다. 판 데르 베일은 잉그리드의 붉은 해도를 펼쳤다. 표시된 곳은 희망봉 바로 앞이었다." }

table.insert(Q, { id = "ch6_2", name = "폭풍의 곶", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", after = "ch6_1",
	summary = "제6장 · 안개 속의 유령선 — 케이프타운 희망봉을 탐험해 곶의 바다 알아내기", kind = "discover_card", exploreSite = "cape_good_hope", portId = "cape_town", cardId = "geo_cape_good_hope", amount = 1,
	problem = "케이프타운 보급항에 배가 들어오지 않아 식량이 떨어져 간다.",
	cause = "선단들이 유령선이 나온다는 곶 앞바다를 피해 멀리 돌아간다.",
	result = "곶의 해류와 안개가 배를 어떻게 숨기는지 알아낸다 — 유령선이 숨은 곳이다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "곶의 바다는 정직하네. 무서운 건 바다가 아니라 그 바다를 이용하는 놈들이지.",
	rewardCoins = 5800, rewardFame = 100, rewardCareer = "adventure", rewardXp = 740 })
HAND["ch6_2"] = { "희망봉은 두 바다가 만나는 곳이다. 차가운 해류와 따뜻한 해류가 부딪히는 날이면 짙은 안개가 바다를 덮는다. 곶을 직접 살펴 안개와 물길이 어떻게 움직이는지 알아보자. 유령선이 정말 있는지, 안개가 무엇을 숨기는지 확인할 차례다.",
	"안개는 늘 같은 시각에 같은 물길을 따라 피어올랐다. 그 물길 끝 작은 만에 붉게 물들인 돛이 접혀 있었다. 유령선은 안개를 타고 상선에 다가가는 사략선이었다. 만 입구의 바위에 세 줄 파도가 새겨져 있었다." }

table.insert(Q, { id = "ch6_3", name = "붉은 돛을 내려라", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", after = "ch6_2",
	summary = "제6장 · 안개 속의 유령선 — 케이프타운에서 이야기 안개 함대전 완수", kind = "war_clear", amount = 1, portId = "cape_town", warId = "war_ch6",
	problem = "붉은 돛을 단 사략 선단이 안개 속에서 상선을 덮친다.",
	cause = "유령선 노래 덕분에 아무도 곶 앞바다를 순찰하지 않았다.",
	result = "붉은 돛이 내려지고 희망봉 항로가 다시 열린다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "안개가 걷히는 시각을 알았으니 이번엔 우리가 먼저 다가가세.",
	rewardCoins = 6800, rewardFame = 112, rewardCareer = "battle", rewardXp = 860 })
HAND["ch6_3"] = { "판 데르 베일은 안개가 걷히는 시각을 계산해 두었다. 안개 속에서 등불을 끄고 기다리는 붉은 돛의 선단을 먼저 덮치자. 전투 본부의 이야기 함대전에서 곶 앞바다를 되찾자. 상대는 전설이 아니라 전설을 입은 사람들이다.",
	"붉은 돛의 기함이 항복하자 선장은 자신들도 명령을 받았을 뿐이라고 했다. 명령서는 카리브해 아바나에서 왔다. 명령서 끝에는 세 줄 파도와 함께 '은 함대'라는 말이 적혀 있었다. 노래 속 유령선은 여전히 곶을 돌고 있을지도 모른다. 하지만 이 바다의 붉은 돛은 내려졌다." }

table.insert(Q, { id = "ch6_4", name = "노래로 남길까, 기록으로 남길까", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", after = "ch6_3",
	summary = "제6장 · 안개 속의 유령선 — 유령선 전설을 어떻게 남길지 고르기", kind = "choice", amount = 1, choiceKey = "ch6_legend",
	choices = {
		{ value = "record", label = "학회에 보고해 사실을 밝힌다", result = "판 데르 베일이 곶의 안개와 사략선 사건을 학회 보고서로 쓴다." },
		{ value = "song", label = "선원들의 노래로 남겨 둔다", result = "유령선 노래에 '붉은 돛을 내린 선장' 한 소절이 더해진다." },
	},
	problem = "유령선 노래가 선원들을 겁먹게도, 조심하게도 만든다.",
	cause = "전설은 사람들을 바다에서 멀어지게 했지만 위험한 곶을 조심하게도 했다.",
	result = "고른 길에 따라 마지막 운송과 함께하는 사람이 달라진다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "진실을 알리면 노래가 사라지고, 노래를 남기면 진실이 흐려지지. 자네 생각은?",
	rewardCoins = 0, rewardFame = 0, rewardXp = 60 })
HAND["ch6_4"] = { "학회는 곶의 안개와 사략선 사건을 정확히 기록하자고 한다. 늙은 선원들은 노래가 있었기에 젊은이들이 곶을 조심했다고 말한다. 진실과 전승 중 무엇을 앞세울지 정하자. 판 데르 베일은 어느 쪽이든 받아들이겠다고 했다.",
	"결정이 내려졌다. 이제 굶주린 보급항에 첫 배를 들여보낼 차례다." }

table.insert(Q, { id = "ch6_5a", name = "보고서와 함께 온 쌀", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", after = "ch6_4", needChoice = "ch6_legend=record",
	summary = "제6장 · 안개 속의 유령선 — 쌀 12개를 케이프타운에 납품", kind = "deliver", goodId = "rice", portId = "cape_town", amount = 12,
	problem = "보급항 창고가 비어 지나가는 배들이 굶는다.",
	cause = "몇 달 동안 선단이 곶을 피해 다녔다.",
	result = "보급항이 다시 열리고 학회 보고서가 항해자들에게 배포된다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "보고서가 퍼지면 선단이 돌아올 걸세. 첫 배는 우리가 채우세.",
	rewardCoins = 7400, rewardFame = 120, rewardCareer = "trade", rewardXp = 900 })
HAND["ch6_5a"] = { "학회 보고서가 인쇄되는 동안 보급항에 먹거리를 채워야 한다. 쌀 열두 짐을 케이프타운에 실어 가자. 판 데르 베일은 안개 시각표를 보고서에 붙였다.",
	"보급항 창고가 채워지자 동인도 선단들이 하나둘 곶을 돌아왔다. 판 데르 베일은 세 줄 파도가 찍힌 명령서 사본을 아바나의 해운 서기 이사벨에게 보냈다." }

table.insert(Q, { id = "ch6_5b", name = "노래를 싣고 온 와인", chapter = CH6, guide = GUIDE6, afterPrologue = true, strand = "main", after = "ch6_4", needChoice = "ch6_legend=song",
	summary = "제6장 · 안개 속의 유령선 — 와인 10개를 케이프타운에 납품", kind = "deliver", goodId = "wine", portId = "cape_town", amount = 10,
	problem = "보급항 사람들이 두려움 속에 지쳐 있다.",
	cause = "유령선 소문에 몇 달 동안 배가 끊겼다.",
	result = "보급항에 잔치가 열리고 새 소절이 붙은 노래가 퍼진다.",
	speaker = "판 데르 베일", speakerRole = "노선장", line = "노래는 잔치에서 퍼지는 법이지. 와인을 싣고 가세.",
	rewardCoins = 7400, rewardFame = 120, rewardCareer = "trade", rewardXp = 900 })
HAND["ch6_5b"] = { "선원들은 새 소절을 붙인 유령선 노래를 보급항에서 처음 부르고 싶어 한다. 와인 열 짐을 케이프타운에 실어 가자. 판 데르 베일은 노래 가사와 함께 안개 시각을 선원 수첩에 적어 주었다.",
	"보급항의 잔치에서 붉은 돛을 내린 선장의 소절이 울려 퍼졌다. 판 데르 베일은 세 줄 파도가 찍힌 명령서 사본을 아바나의 해운 서기 이사벨에게 보냈다." }

local CH7 = "제7장 · 사라진 은 함대"
local GUIDE7 = "이사벨(아바나 해운 서기)"

table.insert(Q, { id = "ch7_1", name = "바다의 소문 모으기", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", afterAny = { "ch6_5a", "ch6_5b" },
	summary = "제7장 · 사라진 은 함대 — 아바나에서 바다의 소문을 탐험해 사라지는 바다 이야기 찾기", kind = "discover_card", exploreSite = "auto_mystery_mys_bermuda", portId = "havana", cardId = "mys_bermuda", amount = 1,
	problem = "은을 실은 선단 다섯 척이 폭풍도 없는 바다에서 흔적 없이 사라졌다.",
	cause = "선원들은 '배를 삼키는 바다'가 있다고 수군거린다.",
	result = "사라진 날마다 가짜 등대 불빛이 보였다는 공통점을 찾는다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "다섯 척이 한 번에 사라질 리 없어요. 소문부터 하나씩 모아 봐요.",
	rewardCoins = 7800, rewardFame = 126, rewardCareer = "adventure", rewardXp = 940 })
HAND["ch7_1"] = { "아바나 해운청의 장부에는 출항만 있고 입항이 없는 은 선단 다섯 척이 적혀 있다. 부두 사람들은 배를 삼키는 바다가 있다고 말한다. 서기 이사벨은 판 데르 베일이 보낸 명령서 사본을 꺼냈다. 바다의 소문을 모아 사라진 날을 맞춰 보자.",
	"소문들은 서로 달랐지만 한 가지가 같았다. 배가 사라진 밤마다 지도에 없는 곶에서 등대 불빛이 깜박였다. 이사벨은 해운청 장부 여백에 세 줄 파도 인장이 찍힌 영수증을 찾아냈다." }

table.insert(Q, { id = "ch7_2", name = "해초의 바다에 갇힌 배", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", after = "ch7_1",
	summary = "제7장 · 사라진 은 함대 — 산토도밍고에서 사르가소 해 선원 이야기를 탐험", kind = "discover_card", exploreSite = "auto_mystery_mys_sargasso", portId = "santo_domingo", cardId = "mys_sargasso", amount = 1,
	problem = "사라진 선단의 마지막 목격 위치가 해초가 떠다니는 잔잔한 바다다.",
	cause = "바람이 죽는 해역에서는 배가 꼼짝 못 하고 갇힌다는 이야기가 있다.",
	result = "가짜 등대가 배를 바람 없는 해초 바다로 끌어들였다는 것을 알아낸다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "바람 없는 바다로 배를 몰아넣으면, 삼킨 것처럼 보이겠죠.",
	rewardCoins = 8000, rewardFame = 130, rewardCareer = "adventure", rewardXp = 960 })
HAND["ch7_2"] = { "산토도밍고의 늙은 선원들은 해초가 끝없이 떠 있는 바다 이야기를 한다. 바람이 죽어 배가 몇 주씩 갇히고, 갇힌 배는 굶주림 속에 사라진다는 것이다. 그 바다의 이야기를 모아 은 선단의 마지막 항로와 맞춰 보자.",
	"가짜 등대는 은 선단을 일부러 바람 없는 해초 바다로 이끌었다. 갇힌 배에 다가가 은을 옮겨 실은 것은 바다가 아니라 사람이었다. 은을 옮긴 배들이 숨은 곳이 아바나 앞바다의 작은 섬이라는 증언이 나왔다." }

table.insert(Q, { id = "ch7_3", name = "가짜 등대를 꺼라", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", after = "ch7_2",
	summary = "제7장 · 사라진 은 함대 — 아바나에서 이야기 등대 함대전 완수", kind = "war_clear", amount = 1, portId = "havana", warId = "war_ch7",
	problem = "가짜 등대를 지키는 해적 선단이 빼앗은 은을 쌓아 두고 있다.",
	cause = "배를 삼키는 바다 소문 때문에 아무도 그 섬을 의심하지 않았다.",
	result = "가짜 등대가 꺼지고 빼앗긴 은이 되돌아온다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "등대만 꺼지면 바다는 더 이상 배를 삼키지 않아요.",
	rewardCoins = 9200, rewardFame = 146, rewardCareer = "battle", rewardXp = 1100 })
HAND["ch7_3"] = { "작은 섬 꼭대기에서 가짜 등대가 오늘 밤에도 불을 밝힌다. 그 아래 만에는 빼앗은 은을 실은 배들이 정박해 있다. 전투 본부의 이야기 함대전으로 등대를 지키는 선단을 물리치자.",
	"등대가 꺼지고 은 상자가 해운청으로 돌아왔다. 붙잡힌 두목은 세 줄 파도 연합이 리스본 앞바다에 모이고 있다고 털어놓았다. 북해의 레비아탄, 희망봉의 유령선, 카리브의 사라지는 바다는 모두 한 연합이 쓰던 가면이었다." }

table.insert(Q, { id = "ch7_4", name = "되찾은 은의 주인", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", after = "ch7_3",
	summary = "제7장 · 사라진 은 함대 — 되찾은 은을 누구에게 돌려줄지 고르기", kind = "choice", amount = 1, choiceKey = "ch7_silver",
	choices = {
		{ value = "crown", label = "왕실 금고로 돌려보낸다 (법대로)", result = "은 상자가 세비야 왕실 금고로 실려 간다." },
		{ value = "families", label = "실종 선원 가족에게 나눈다", result = "은의 일부가 아바나 부두의 실종 선원 가족에게 돌아간다." },
	},
	problem = "되찾은 은을 왕실도, 실종 선원 가족도 기다리고 있다.",
	cause = "은은 왕실 소유지만 그 은을 지키다 선원들이 돌아오지 못했다.",
	result = "고른 길에 따라 마지막 운송지와 도와주는 사람이 달라진다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "장부상 주인은 왕실이에요. 하지만 부두엔 기다리는 가족들이 있죠.",
	rewardCoins = 0, rewardFame = 0, rewardXp = 60 })
HAND["ch7_4"] = { "해운청 장부에 따르면 은은 왕실 소유다. 그러나 은을 지키다 돌아오지 못한 선원 가족들이 부두에서 기다린다. 법과 사정 사이에서 결정하자. 이사벨은 어느 쪽이든 장부에 정직하게 남기겠다고 했다.",
	"결정이 내려졌다. 이제 은을 실어 보낼 차례다. 그리고 리스본에서 마지막 싸움이 기다린다." }

table.insert(Q, { id = "ch7_5a", name = "세비야로 가는 은 상자", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", after = "ch7_4", needChoice = "ch7_silver=crown",
	summary = "제7장 · 사라진 은 함대 — 은 8개를 세비야에 납품", kind = "deliver", goodId = "silver", portId = "seville", amount = 8,
	problem = "왕실은 은이 무사히 도착해야 리스본 원정 함대를 지원하겠다고 한다.",
	cause = "은을 왕실 금고로 돌려보내기로 했다.",
	result = "왕실이 리스본 원정 함대에 군선을 보탠다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "은이 금고에 들어가면 왕실도 함대를 내줄 거예요.",
	rewardCoins = 9800, rewardFame = 156, rewardCareer = "trade", rewardXp = 1160 })
HAND["ch7_5a"] = { "은 여덟 짐을 세비야 왕실 금고까지 실어 가자. 이사벨은 실종 선원 명단을 따로 왕실에 올려 위로금을 청하기로 했다.",
	"은이 금고에 들어가자 왕실은 리스본 원정 함대에 군선 두 척을 보탰다. 이사벨은 리스본의 페레이라 제독에게 세 줄 파도 연합의 집결지를 알렸다." }

table.insert(Q, { id = "ch7_5b", name = "부두에 돌아온 은", chapter = CH7, guide = GUIDE7, afterPrologue = true, strand = "main", after = "ch7_4", needChoice = "ch7_silver=families",
	summary = "제7장 · 사라진 은 함대 — 은 8개를 아바나에 납품해 실종 선원 가족에게 나누기", kind = "deliver", goodId = "silver", portId = "havana", amount = 8,
	problem = "실종 선원 가족들이 생계를 잃고 부두에서 기다린다.",
	cause = "은의 일부를 가족들에게 나누기로 했다.",
	result = "가족들이 살 길을 찾고, 부두 선원들이 리스본 원정에 자원한다.",
	speaker = "이사벨", speakerRole = "해운 서기", line = "가족들 몫은 제가 장부에 정직하게 적어 둘게요.",
	rewardCoins = 9800, rewardFame = 156, rewardCareer = "trade", rewardXp = 1160 })
HAND["ch7_5b"] = { "은 여덟 짐을 아바나 부두로 가져와 실종 선원 가족에게 나누자. 이사벨은 나눈 몫을 하나하나 장부에 적고 왕실에 경위서를 보냈다.",
	"가족들은 선원들의 이름을 부두 돌기둥에 새겼다. 그 이야기를 들은 선원들이 리스본 원정에 자원했다. 이사벨은 리스본의 페레이라 제독에게 세 줄 파도 연합의 집결지를 알렸다." }

local CH8 = "제8장 · 대양의 결전"
local GUIDE8 = "페레이라 제독(리스본 함대 사령관)"

table.insert(Q, { id = "ch8_1", name = "전열을 갖춰라", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", afterAny = { "ch7_5a", "ch7_5b" },
	summary = "제8장 · 대양의 결전 — 해전에서 3번 승리해 원정 함대 실전 훈련", kind = "win", amount = 3,
	problem = "세 줄 파도 연합의 함대가 리스본 앞바다에 모이고 있다.",
	cause = "레비아탄·유령선·사라지는 바다라는 가면을 잃은 연합이 정면으로 나섰다.",
	result = "원정 함대가 실전 경험을 쌓아 테주 강 하구 봉쇄를 뚫을 준비를 마친다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "전설로 겁주던 놈들이 이제 대포로 말하겠다는군. 선원들을 단련시키게.",
	rewardCoins = 10400, rewardFame = 164, rewardCareer = "battle", rewardXp = 1220 })
HAND["ch8_1"] = { "리스본 해군청 탁자 위에 네 바다의 기록이 펼쳐졌다. 북해의 고래기름, 희망봉의 붉은 돛, 카리브의 은. 모두 세 줄 파도 연합의 돈줄이었다. 가면을 잃은 연합이 리스본 앞바다에 함대를 모은다. 페레이라 제독은 원정 함대의 실전 훈련을 맡겼다. 해전에서 세 번 이기자.",
	"세 번의 싸움 끝에 선원들의 손이 빨라졌다. 정찰선은 연합 함대가 테주 강 하구를 막았다고 알려 왔다." }

table.insert(Q, { id = "ch8_2", name = "테주 강 하구 봉쇄 돌파", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", after = "ch8_1",
	summary = "제8장 · 대양의 결전 — 리스본에서 이야기 하구 봉쇄 함대전 완수", kind = "war_clear", amount = 1, portId = "lisbon", warId = "war_ch8a",
	problem = "연합 함대가 테주 강 하구를 막아 리스본 상선이 갇혔다.",
	cause = "연합은 리스본을 굶겨 항복을 받아내려 한다.",
	result = "하구가 뚫리고 원정 함대가 바다로 나간다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "하구를 막은 쇠사슬부터 끊어야 하네. 앞장서 주게.",
	rewardCoins = 11600, rewardFame = 180, rewardCareer = "battle", rewardXp = 1360 })
HAND["ch8_2"] = { "연합 함대가 테주 강 하구에 배를 줄지어 세우고 쇠사슬을 걸었다. 리스본의 상선들은 항구에 갇혔고 시장의 빵값이 오른다. 전투 본부의 이야기 함대전으로 하구 봉쇄를 뚫자.",
	"쇠사슬이 끊어지고 상선들이 환호 속에 하구를 빠져나갔다. 물러난 연합 함대는 먼바다에서 총기함을 중심으로 다시 진을 쳤다. 마지막 결전이 남았다." }

table.insert(Q, { id = "ch8_3", name = "세 줄 파도의 총기함", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", after = "ch8_2",
	summary = "제8장 · 대양의 결전 — 리스본에서 이야기 대양 결전 함대전 완수", kind = "war_clear", amount = 1, portId = "lisbon", warId = "war_ch8b",
	problem = "연합 총기함이 남은 함대를 모아 결전을 준비한다.",
	cause = "총기함이 버티는 한 연합은 언제든 다시 항로를 막을 수 있다.",
	result = "연합 함대가 무너지고 네 바다의 항로가 하나로 이어진다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "이 싸움에서 지면 전설은 다시 사람들을 겁주겠지. 끝내세.",
	rewardCoins = 14000, rewardFame = 220, rewardCareer = "battle", rewardXp = 1700 })
HAND["ch8_3"] = { "먼바다에 세 줄 파도 깃발을 단 총기함과 호위 함대가 늘어섰다. 잉그리드의 고래잡이들, 판 데르 베일의 동인도 선원들, 이사벨이 보낸 카리브 선원들이 원정 함대에 함께했다. 다섯 차례 이어지는 대양 결전에서 총기함을 무너뜨리자.",
	"총기함의 깃발이 내려갔다. 연합의 우두머리는 전설이 대포보다 싸고 오래간다고 말했다. 그는 이제 처분을 기다린다. 네 바다의 선원들이 처음으로 같은 노래를 불렀다." }

table.insert(Q, { id = "ch8_4", name = "바다의 약속", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", after = "ch8_3",
	summary = "제8장 · 대양의 결전 — 무너진 연합을 어떻게 할지 고르기", kind = "choice", amount = 1, choiceKey = "ch8_peace",
	choices = {
		{ value = "treaty", label = "항복을 받고 항로 조약을 맺는다", result = "연합 선원들이 무기를 내려놓고 네 바다 항로 조약에 서명한다." },
		{ value = "pursue", label = "남은 연합 선단을 끝까지 추격한다", result = "원정 함대가 흩어진 연합 선단을 쫓아 기지를 불태운다." },
	},
	problem = "연합은 무너졌지만 흩어진 선단과 선원들이 남았다.",
	cause = "연합 선원 대부분은 돈에 팔려 온 뱃사람들이다.",
	result = "고른 길에 따라 마지막 운송과 결말이 달라진다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "조약으로 끝낼지, 뿌리를 뽑을지. 자네가 정하게.",
	rewardCoins = 0, rewardFame = 0, rewardXp = 80 })
HAND["ch8_4"] = { "항복한 연합 선원들은 대부분 돈에 팔려 온 뱃사람들이다. 조약을 맺으면 그들이 정직한 일로 돌아갈 수 있다. 추격하면 연합의 뿌리를 뽑을 수 있지만 바다는 오래 시끄러울 것이다. 마지막 결정을 내리자.",
	"결정이 함대 전체에 전해졌다. 이제 이 이야기를 마무리할 마지막 운송이 남았다." }

table.insert(Q, { id = "ch8_5a", name = "조약의 첫 선적", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", after = "ch8_4", needChoice = "ch8_peace=treaty",
	summary = "제8장 · 대양의 결전 — 목재 14개를 리스본에 납품해 조약 기념 상선 짓기", kind = "deliver", goodId = "timber", portId = "lisbon", amount = 14,
	problem = "조약을 증명할 첫 공동 상선이 필요하다.",
	cause = "항로 조약을 맺기로 했다.",
	result = "옛 연합 선원과 원정 함대 선원이 함께 탄 첫 상선이 출항한다. 여덟 장의 항해 일지가 완성된다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "옛 적과 함께 탈 배를 짓세. 그게 조약의 증거가 될 걸세.",
	rewardCoins = 16000, rewardFame = 260, rewardCareer = "trade", rewardXp = 2000 })
HAND["ch8_5a"] = { "조약에는 네 바다의 선원이 함께 탈 첫 상선을 짓는다는 약속이 들어 있다. 목재 열네 짐을 리스본 조선소로 실어 가자.",
	"새 상선의 뱃머리에는 세 줄 파도 대신 네 바다를 잇는 밧줄 문양이 새겨졌다. 잉그리드, 판 데르 베일, 이사벨, 페레이라의 기록이 한 권으로 묶였다. 레비아탄과 유령선과 사라지는 바다는 전설로 남았고, 그 전설을 이용한 사람들의 이야기는 기록으로 남았다." }

table.insert(Q, { id = "ch8_5b", name = "불타는 기지의 끝", chapter = CH8, guide = GUIDE8, afterPrologue = true, strand = "main", after = "ch8_4", needChoice = "ch8_peace=pursue",
	summary = "제8장 · 대양의 결전 — 철 14개를 리스본에 납품해 원정 함대 정비", kind = "deliver", goodId = "iron", portId = "lisbon", amount = 14,
	problem = "추격 끝에 지친 원정 함대를 정비해야 한다.",
	cause = "남은 연합 선단을 끝까지 추격하기로 했다.",
	result = "연합의 마지막 기지가 사라지고 함대가 정비를 마친다. 여덟 장의 항해 일지가 완성된다.",
	speaker = "페레이라", speakerRole = "함대 사령관", line = "기지는 불탔네. 이제 배를 고쳐 다음 바다를 대비하세.",
	rewardCoins = 16000, rewardFame = 260, rewardCareer = "trade", rewardXp = 2000 })
HAND["ch8_5b"] = { "원정 함대는 흩어진 연합 선단을 쫓아 마지막 기지를 불태웠다. 지친 군선을 정비할 철 열네 짐을 리스본에 실어 가자.",
	"정비를 마친 함대가 항구에 늘어섰다. 잉그리드, 판 데르 베일, 이사벨, 페레이라의 기록이 한 권으로 묶였다. 세 줄 파도는 바다에서 사라졌지만, 전설을 무기로 쓰는 자는 또 나타날 수 있다는 경고가 마지막 장에 적혔다." }

return { Quests = Q, Hand = HAND, Chapters = {
	{ id = "ch1", title = CH1, guide = GUIDE1, first = "ch1_1", last = { "ch1_5a", "ch1_5b" } },
	{ id = "ch2", title = CH2, guide = GUIDE2, first = "ch2_1", last = { "ch2_5a", "ch2_5b" } },
	{ id = "ch3", title = CH3, guide = GUIDE3, first = "ch3_1", last = { "ch3_5a", "ch3_5b" } },
	{ id = "ch4", title = CH4, guide = GUIDE4, first = "ch4_1", last = { "ch4_5a", "ch4_5b" } },
	{ id = "ch5", title = CH5, guide = GUIDE5, first = "ch5_1", last = { "ch5_5a", "ch5_5b" } },
	{ id = "ch6", title = CH6, guide = GUIDE6, first = "ch6_1", last = { "ch6_5a", "ch6_5b" } },
	{ id = "ch7", title = CH7, guide = GUIDE7, first = "ch7_1", last = { "ch7_5a", "ch7_5b" } },
	{ id = "ch8", title = CH8, guide = GUIDE8, first = "ch8_1", last = { "ch8_5a", "ch8_5b" } },
} }

