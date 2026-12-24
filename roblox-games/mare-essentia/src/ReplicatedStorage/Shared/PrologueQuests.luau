--!strict
-- 서막 메인 퀘스트: 시작 국가별 4장 (사연 → 길 → 목표 → 학자). 자동 생성: tools/gen_prologue.py 로 만든 뒤 다듬는다.
-- 시작 국가의 첫 동료와 함께 가는 이야기. nation 이 다르면 보이지 않는다.
local Q: { any } = {}
local HAND: { [string]: { string } } = {}

table.insert(Q, { id = "pr_england_1", loreCardId = "clothing_wool_cloak", name = "반쪽 해류 기록", summary = "서막 · 붉은 닻을 믿지 마라 — 양모 6개를 플리머스에 납품", kind = "deliver", goodId = "wool", portId = "plymouth", amount = 6, nation = "england", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_england_1"] = { [==[빚을 다 갚은 날, 마사가 젖은 해류 기록 반쪽을 내민다. 마지막 칸에 플리머스 도선사의 이름이 적혀 있다. 그레이 헤런호의 마지막 짐도 양모였다. 양모 6개를 들고 플리머스로 가서 그 도선사를 만나자.]==], [==[도선사는 한참 망설이다 털어놓는다. 폭발 전날 밤, 붉은 닻이 찍힌 상자 하나가 그레이 헤런호 화약고 옆에 실렸다고. 상자를 나른 건 크레인 상관의 짐꾼들이었다.]==] }
table.insert(Q, { id = "pr_england_2", loreCardId = "wx_great_storm", name = "찢긴 장부들", summary = "서막 · 붉은 닻을 믿지 마라 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "england", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_england_1" })
HAND["pr_england_2"] = { [==[같은 붉은 닻 상자가 다른 항구에도 실렸다는 소문이 돈다. 항구 4곳을 돌며 선적 장부를 확인하자. 그런데 가는 곳마다 아서 크레인이 먼저 다녀가 장부를 찢어 갔다.]==], [==[찢기고 남은 장부를 이어 붙이자 상자의 목적지는 모두 리스본의 한 창고였다. 그리고 한 장부 귀퉁이에 아서의 글씨가 남아 있다. "아버지는 이걸 알고 있었나?"]==] }
table.insert(Q, { id = "pr_england_3", loreCardId = "goods_linen", name = "리스본 창고의 주인", summary = "서막 · 붉은 닻을 믿지 마라 — 직물 8개를 리스본에 납품", kind = "deliver", goodId = "cloth", portId = "lisbon", amount = 8, nation = "england", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_england_2" })
HAND["pr_england_3"] = { [==[리스본 선주가 직물 8개를 주문했다. 그 선주의 창고가 바로 상자들의 목적지다. 납품을 핑계로 창고에 들어가자.]==], [==[창고 금고 안에서 은화 목걸이의 나머지 반쪽이 나왔다. 그때 아서가 나타난다. "우리 아버지도 붉은 닻에 빚을 졌어. 난 그게 누군지 알아내려던 거야." 경쟁자가 처음으로 손을 내민다.]==] }
table.insert(Q, { id = "pr_england_4", loreCardId = "geo_trade_winds", name = "기록이 말하는 바다", summary = "서막 · 붉은 닻을 믿지 마라 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "england", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_england_3" })
HAND["pr_england_4"] = { [==[해류 기록 두 반쪽과 은화 목걸이를 맞춰 학자에게 가져가자. 지식 3가지를 보고하며 외삼촌이 무엇을 기록했는지 읽어 내야 한다.]==], [==[그것은 폭풍 기록이 아니라 아무도 모르는 새 항로였다. 붉은 닻은 이 항로를 독차지하려 배를 불태웠다. 그런데 기록 마지막 줄에 외삼촌 필체로 폭발 다음 날짜가 적혀 있다. 토머스 레인은 살아 있을지도 모른다.]==] }
table.insert(Q, { id = "pr_netherlands_1", loreCardId = "good_cheese", name = "위조된 서명", summary = "서막 · 내 이름으로 팔린 선물 — 치즈 6개를 로테르담에 납품", kind = "deliver", goodId = "cheese", portId = "rotterdam", amount = 6, nation = "netherlands", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_netherlands_1"] = { [==[빚을 갚은 날, 베르트가 소식을 전한다. 얀 스승 이름으로 서명된 향신료 선물 계약서가 로테르담 치즈 상인 손에 있다고. 치즈 6개를 납품하며 그 계약서를 직접 보자.]==], [==[서명은 얀의 필체를 흉내 냈지만 획 순서가 다르다. 게다가 계약서 종이는 날짜가 비어 있는 그 장부와 똑같다. 누군가 스승의 장부를 찢어 위조에 썼다.]==] }
table.insert(Q, { id = "pr_netherlands_2", loreCardId = "finance_bill_exchange", name = "거래소의 그림자", summary = "서막 · 내 이름으로 팔린 선물 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "netherlands", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_netherlands_1" })
HAND["pr_netherlands_2"] = { [==[얀 이름의 위조 계약이 더 있다. 항구 4곳의 거래소를 돌며 계약서를 모으자. 그런데 요하너스 보스가 같은 계약서를 헐값에 사들이고 있다.]==], [==[모은 계약을 합치니 얀 이름으로 진 빚이 블라우 스완호 값의 세 배였다. 만기는 배가 불탄 바로 그날. 배가 사라져야 이득을 보는 누군가가 있었다.]==] }
table.insert(Q, { id = "pr_netherlands_3", loreCardId = "geo_spice_islands", name = "만기를 지키는 손", summary = "서막 · 내 이름으로 팔린 선물 — 향신료 8개를 런던에 납품", kind = "deliver", goodId = "spice", portId = "london", amount = 8, nation = "netherlands", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_netherlands_2" })
HAND["pr_netherlands_3"] = { [==[위조 계약도 만기에 이행되면 사기가 드러난다. 런던 매수인에게 향신료 8개를 직접 넘겨 얀의 이름을 지키자.]==], [==[런던 매수인은 붉은 닻 상회의 대리인에게 어음으로 지급했다고 말한다. 그때 요하너스가 서류를 내민다. "내 아버지 서명도 위조됐어. 계약서를 사 모은 건 증거를 지키려던 거야."]==] }
table.insert(Q, { id = "pr_netherlands_4", loreCardId = "phy_pendulum", name = "빈칸에 남은 압흔", summary = "서막 · 내 이름으로 팔린 선물 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "netherlands", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_netherlands_3" })
HAND["pr_netherlands_4"] = { [==[위조 계약서와 진짜 장부를 학자에게 가져가자. 지식 3가지를 보고하며 종이, 잉크, 필체를 하나씩 비교해야 한다.]==], [==[날짜가 비어 있던 장부 칸을 비스듬히 비추자 눌린 자국이 드러난다. 스승이 마지막으로 적었다 지운 줄이다. "안트베르펀에서 기다린다." 얀 데 브리스는 살아서 남쪽 상업 도시로 갔다.]==] }
table.insert(Q, { id = "pr_france_1", loreCardId = "goods_linen", name = "인장이 다르다", summary = "서막 · 위조된 증서 — 직물 6개를 라로셸에 납품", kind = "deliver", goodId = "cloth", portId = "la_rochelle", amount = 6, nation = "france", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_france_1"] = { [==[빚을 갚자 로랑이 영지 매각 증서 사본을 구해 왔다. 증서에 찍힌 인장이 가문 반지 틀과 맞지 않는다. 라로셸 직물조합에 직물 6개를 납품하며 증서를 만든 공증인을 만나자.]==], [==[공증인은 증서를 찍던 날 백작이 바다에 있었다고 증언한다. 인장은 새로 판 가짜였다. 그 인장을 판 장인은 붉은 닻 반지를 끼고 있었다.]==] }
table.insert(Q, { id = "pr_france_2", loreCardId = "nav_portolan", name = "인장 장인을 찾아", summary = "서막 · 위조된 증서 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "france", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_france_1" })
HAND["pr_france_2"] = { [==[가짜 인장을 판 장인은 항구를 옮겨 다니며 숨었다. 항구 4곳을 돌며 행방을 쫓자. 그런데 가스파르 뒤발도 같은 장인을 찾고 있다.]==], [==[장인은 이름을 바꾸고 런던의 포도주 상인이 됐다. 가스파르는 장인을 입막음하려는 걸까, 아니면 다른 이유가 있을까.]==] }
table.insert(Q, { id = "pr_france_3", loreCardId = "good_wine", name = "런던의 포도주 상인", summary = "서막 · 위조된 증서 — 와인 8개를 런던에 납품", kind = "deliver", goodId = "wine", portId = "london", amount = 8, nation = "france", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_france_2" })
HAND["pr_france_3"] = { [==[그 장인에게 몽클레르 포도밭의 포도주를 들고 접근하자. 런던에 와인 8개를 납품한다.]==], [==[장인이 자백한다. 증서를 주문한 건 뒤발이 아니라 뒤발을 빚으로 묶은 붉은 닻이었다. 뒤따라온 가스파르가 이를 듣고 칼을 내린다. "아버지가 협박당하고 있었다고?"]==] }
table.insert(Q, { id = "pr_france_4", loreCardId = "lang_manuscript_reading", name = "먹과 밀랍의 증언", summary = "서막 · 위조된 증서 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "france", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_france_3" })
HAND["pr_france_4"] = { [==[위조 증서를 학자에게 가져가자. 지식 3가지를 보고하며 필사본, 먹, 밀랍을 비교해 위조를 증명해야 한다.]==], [==[위조는 증명됐다. 그리고 어부 한 명이 찾아온다. 생트 클레르호가 불타던 밤, 백작이 진짜 증서 상자를 안고 보트로 내리는 걸 봤다고. 백작은 살아 있다.]==] }
table.insert(Q, { id = "pr_portugal_1", loreCardId = "good_salt_trade", name = "눈금이 가리킨 창고", summary = "서막 · 왕실 선단의 붉은 닻 — 소금 6개를 포르투에 납품", kind = "deliver", goodId = "salt", portId = "porto", amount = 6, nation = "portugal", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_portugal_1"] = { [==[빚을 갚자 베아트리스가 아스트롤라베 반쪽을 돌려 보인다. 눈금 하나가 포르투 소금 창고의 위도를 가리킨다. 소금 6개를 납품하며 그 창고를 확인하자.]==], [==[창고지기가 털어놓는다. 산타 루치아호 출항 전날, 왕실 선단 서기가 아버지의 해도 사본을 가져갔다고. 영수증 밀랍에는 붉은 닻이 찍혀 있었다.]==] }
table.insert(Q, { id = "pr_portugal_2", loreCardId = "nav_cross_staff", name = "가짜 암초", summary = "서막 · 왕실 선단의 붉은 닻 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "portugal", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_portugal_1" })
HAND["pr_portugal_2"] = { [==[그 해도 사본이 어디로 팔렸는지 항구 4곳을 돌며 추적하자. 그런데 누누 코엘류가 먼저 와서 사본을 회수하고 있다.]==], [==[회수한 사본에는 실제로 없는 암초가 그려져 있었다. 다른 배들을 좌초시키려는 덫이다. 진짜 해도는 아직 아버지가 가지고 있다.]==] }
table.insert(Q, { id = "pr_portugal_3", loreCardId = "good_pepper", name = "카자 다 인디아의 장부", summary = "서막 · 왕실 선단의 붉은 닻 — 후추 6개를 리스본에 납품", kind = "deliver", goodId = "pepper", portId = "lisbon", amount = 6, nation = "portugal", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_portugal_2" })
HAND["pr_portugal_3"] = { [==[리스본 카자 다 인디아 창고에 후추 6개를 납품하며 회계 장부 사본을 대조하자. 산타 루치아호의 기록을 찾자.]==], [==[장부에는 화재 전인데 이미 산타 루치아호 손실 보상 청구서가 들어가 있었다. 청구인은 왕실 선단 제독의 보좌관. 누누가 고개를 숙인다. "아버지가 이걸 덮으려고 너희 집에 빚을 지웠어. 내가 도울게."]==] }
table.insert(Q, { id = "pr_portugal_4", loreCardId = "ast_solar_eclipse", name = "반쪽 아스트롤라베의 각도", summary = "서막 · 왕실 선단의 붉은 닻 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "portugal", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_portugal_3" })
HAND["pr_portugal_4"] = { [==[아스트롤라베 반쪽과 아버지의 일식표를 학자에게 가져가자. 지식 3가지를 보고하며 눈금이 가리키는 곳을 계산한다.]==], [==[계산 끝에 나온 곳은 기니 해안의 이름 없는 섬. 아버지가 진짜 해도를 묻은 곳이거나, 아버지가 숨어 있는 곳이다.]==] }
table.insert(Q, { id = "pr_ottoman_1", loreCardId = "goods_linen", name = "위조된 도장", summary = "서막 · 가짜 우물의 지도 — 융단 5개를 이즈미르에 납품", kind = "deliver", goodId = "carpet", portId = "smyrna", amount = 5, nation = "ottoman", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_ottoman_1"] = { [==[빚을 갚자 카심이 불탄 지도를 펼친다. 가짜 우물 표시는 대상을 사막에서 길 잃게 하는 덫이었다. 이즈미르 지도상에게 융단 5개를 납품하며 지도 출처를 묻자.]==], [==[지도상은 그 지도를 판 적이 없다고 한다. 자기 도장이 위조됐다. 같은 가짜 지도가 여러 대상에게 팔렸고, 길 잃은 대상의 짐은 붉은 닻이 주워 갔다.]==] }
table.insert(Q, { id = "pr_ottoman_2", loreCardId = "nav_portolan", name = "사라진 대상들", summary = "서막 · 가짜 우물의 지도 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "ottoman", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_ottoman_1" })
HAND["pr_ottoman_2"] = { [==[가짜 지도에 속은 대상들을 항구 4곳에서 찾자. 레일라 하늠이 세리 장부를 들고 같은 대상들을 추적하고 있다.]==], [==[모든 가짜 지도에 같은 각도의 방향 오차가 있다. 큰아버지의 놋쇠 나침반도 같은 각도로 틀어져 있었다. 누군가 나침반에 일부러 자석을 댄 것이다.]==] }
table.insert(Q, { id = "pr_ottoman_3", loreCardId = "goods_linen", name = "베네치아의 자석 장인", summary = "서막 · 가짜 우물의 지도 — 융단 6개를 베네치아 공화국에 납품", kind = "deliver", goodId = "carpet", portId = "venice", amount = 6, nation = "ottoman", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_ottoman_2" })
HAND["pr_ottoman_3"] = { [==[나침반에 자석을 댄 장인이 베네치아에 있다. 융단 6개를 납품하며 공방을 찾자.]==], [==[장인이 자백한다. 주문자는 베네치아의 붉은 닻 상회. 오스만 대상로를 망쳐 바닷길 향신료를 독차지하려 했다. 레일라가 이를 악문다. "세빔 아아도 뇌물을 받았어. 내가 고발할 거야."]==] }
table.insert(Q, { id = "pr_ottoman_4", loreCardId = "lang_manuscript_reading", name = "틀어진 바늘의 진짜 뜻", summary = "서막 · 가짜 우물의 지도 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "ottoman", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_ottoman_3" })
HAND["pr_ottoman_4"] = { [==[지리서와 큰아버지의 나침반을 학자에게 보이자. 지식 3가지를 보고하며 방향 오차를 계산한다.]==], [==[큰아버지 나침반은 망가진 게 아니라 일부러 남긴 신호였다. 그 각도대로 가면 진짜 우물이 나온다. 큰아버지는 살아남은 대상과 그곳에 숨어 있다.]==] }
table.insert(Q, { id = "pr_swahili_1", loreCardId = "geo_monsoon", name = "포격한 배", summary = "서막 · 노래가 숨긴 항로 — 상아 5개를 몸바사에 납품", kind = "deliver", goodId = "ivory", portId = "mombasa", amount = 5, nation = "swahili", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_swahili_1"] = { [==[빚을 갚자 주마가 말한다. 음왕가자를 포격한 배가 몸바사 상아 창고 배와 닮았다고. 상아 5개를 납품하며 그 배를 확인하자. 상아 교역은 이 시대의 역사이고, 오늘날에는 금지된 거래다.]==], [==[창고 배 선미에 붉은 닻이 새겨져 있다. 선장은 바람 노래도 모르는 외지인인데, 할아버지 항로에 정확히 나타났다. 누군가 항로를 팔았다.]==] }
table.insert(Q, { id = "pr_swahili_2", loreCardId = "culture_oral_history", name = "노래꾼들의 소절", summary = "서막 · 노래가 숨긴 항로 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "swahili", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_swahili_1" })
HAND["pr_swahili_2"] = { [==[할아버지 노래의 다른 소절을 아는 노래꾼들을 항구 4곳에서 찾자. 그런데 자이납 알 바르와니가 먼저 노래꾼들을 돈으로 입막음하고 있다.]==], [==[모은 소절을 이으니 바람 노래는 항로 암호였다. 소절마다 섬 하나. 붉은 닻은 노래 반쪽만 알아서 나머지를 아는 할아버지를 노렸다.]==] }
table.insert(Q, { id = "pr_swahili_3", loreCardId = "bot_clove_tree", name = "캘리컷의 마지막 소절", summary = "서막 · 노래가 숨긴 항로 — 정향 6개를 캘리컷에 납품", kind = "deliver", goodId = "cloves", portId = "calicut", amount = 6, nation = "swahili", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_swahili_2" })
HAND["pr_swahili_3"] = { [==[마지막 소절을 아는 노래꾼이 캘리컷에 있다. 정향 6개를 납품하며 노래꾼을 만나자.]==], [==[노래꾼이 말한다. 자이납의 아버지가 빚 대신 노래 반쪽을 붉은 닻에 넘겼다고. 뒤따라온 자이납이 고개를 숙이고, 남은 소절을 내놓는다.]==] }
table.insert(Q, { id = "pr_swahili_4", loreCardId = "geo_monsoon", name = "완성된 노래", summary = "서막 · 노래가 숨긴 항로 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "swahili", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_swahili_3" })
HAND["pr_swahili_4"] = { [==[완성된 바람 노래를 학자에게 들려주자. 지식 3가지를 보고하며 계절풍과 구술 기록을 맞춘다.]==], [==[완성된 노래가 가리키는 건 아무도 모르는 섬이다. 할아버지가 다우선 선원들과 몸을 피한 곳일지도 모른다.]==] }
table.insert(Q, { id = "pr_malabar_1", loreCardId = "good_pepper", name = "바뀐 종의 추", summary = "서막 · 하루 먼저 울린 종 — 후추 6개를 코친에 납품", kind = "deliver", goodId = "pepper", portId = "cochin", amount = 6, nation = "malabar", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_malabar_1"] = { [==[빚을 갚자 라마가 말한다. 시장 종이 하루 먼저 울린 날, 농부들은 후추를 헐값에 팔았고 붉은 닻이 선매 계약을 했다. 코친에 후추 6개를 납품하며 종지기를 만나자.]==], [==[종지기는 그날 종을 친 게 자기가 아니라고 한다. 돈 받은 낯선 자가 쳤고, 종의 추도 바뀌어 있었다. 진짜 추는 외삼촌이 빼서 숨긴 것이었다.]==] }
table.insert(Q, { id = "pr_malabar_2", loreCardId = "geo_monsoon", name = "시장마다 같은 수법", summary = "서막 · 하루 먼저 울린 종 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "malabar", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_malabar_1" })
HAND["pr_malabar_2"] = { [==[다른 시장에서도 종이 먼저 울렸는지 항구 4곳을 확인하자. 실바 로부가 상관장 명령으로 후추 가격 장부를 거둬 가고 있다.]==], [==[모든 시장에서 종이 울리기 전날 붉은 닻이 후추를 미리 샀다. 그 후추는 전부 리스본으로 갔다.]==] }
table.insert(Q, { id = "pr_malabar_3", loreCardId = "bot_pepper_vine", name = "허가된 선적", summary = "서막 · 하루 먼저 울린 종 — 후추 8개를 리스본에 납품", kind = "deliver", goodId = "pepper", portId = "lisbon", amount = 8, nation = "malabar", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_malabar_2" })
HAND["pr_malabar_3"] = { [==[외삼촌의 약속대로 허가된 선적을 이용해 리스본 인수인에게 후추 8개를 직접 전달하자.]==], [==[리스본 수령인은 붉은 닻 상회였다. 실바가 아버지 상관 장부를 들고 나타난다. "아버지는 몰랐다고 믿고 싶었어. 하지만 서명은 아버지 거야." 그는 장부를 건넨다.]==] }
table.insert(Q, { id = "pr_malabar_4", loreCardId = "phi_scientific_method", name = "추 안의 쪽지", summary = "서막 · 하루 먼저 울린 종 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "malabar", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_malabar_3" })
HAND["pr_malabar_4"] = { [==[외삼촌이 숨긴 종의 추를 학자에게 가져가자. 지식 3가지를 보고하며 소리와 구조를 살핀다.]==], [==[추 안에서 외삼촌의 쪽지가 나왔다. 붉은 닻 선매 장부 사본은 실론에 있다. 외삼촌은 배와 함께 가라앉은 게 아니라 그 장부를 지키러 떠났다.]==] }
table.insert(Q, { id = "pr_japan_1", loreCardId = "bot_rice_paddy", name = "술도가의 담보", summary = "서막 · 가짜 선주 문서 — 청주 5개를 오사카에 납품", kind = "deliver", goodId = "sake", portId = "osaka", amount = 5, nation = "japan", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_japan_1"] = { [==[빚을 갚자 겐지가 말한다. 불탄 선주 문서 반쪽과 짝이 맞는 반쪽이 오사카 술도가에 담보로 잡혀 있다고. 청주 5개를 납품하며 확인하자.]==], [==[선주 인장은 위조였다. 진짜는 상인 장부에 따로 있다. 아카네마루는 가짜 선적 문서로 출항했고, 해적선으로 몰려 불탄 것이었다.]==] }
table.insert(Q, { id = "pr_japan_2", loreCardId = "phy_magnetism", name = "가짜 문서 배들", summary = "서막 · 가짜 선주 문서 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "japan", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_japan_1" })
HAND["pr_japan_2"] = { [==[가짜 선적 문서를 단 배들을 항구 4곳에서 찾자. 요도야 신자에몬의 배가 가는 길마다 막아선다.]==], [==[가짜 문서 배들은 모두 광저우에서 구리를 팔았다. 붉은 닻이 구리 무역을 독차지하고 있었다.]==] }
table.insert(Q, { id = "pr_japan_3", loreCardId = "min_copper_ingot", name = "광저우의 장부", summary = "서막 · 가짜 선주 문서 — 구리 6개를 광저우에 납품", kind = "deliver", goodId = "copper", portId = "canton", amount = 6, nation = "japan", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_japan_2" })
HAND["pr_japan_3"] = { [==[구리 6개를 광저우에 납품하며 상관 장부를 확인하자.]==], [==[장부에 요도야의 이름이 있다. 신자에몬이 칼을 내려놓는다. "아버지가 다케다 가문 빚을 사들여 무너뜨린 대가로 붉은 닻에 붙었다. 요도야의 이름을 씻으려면 진실이 필요해."]==] }
table.insert(Q, { id = "pr_japan_4", loreCardId = "phy_magnetism", name = "칼집이 우는 이유", summary = "서막 · 가짜 선주 문서 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "japan", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_japan_3" })
HAND["pr_japan_4"] = { [==[낮게 우는 칼집을 학자에게 가져가자. 지식 3가지를 보고하며 소리의 이유를 밝힌다.]==], [==[칼집이 우는 건 안에 숨긴 얇은 금속판 때문이었다. 판 뒤에 주군의 선적 문서 번호와 한 줄이 숨겨져 있다. "루손에서 기다린다."]==] }
table.insert(Q, { id = "pr_china_1", loreCardId = "good_tea", name = "수리 영수증", summary = "서막 · 마조의 바늘 — 차 6개를 샤먼에 납품", kind = "deliver", goodId = "tea", portId = "amoy", amount = 6, nation = "china", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_china_1"] = { [==[빚을 갚자 린이 쇠못이 박힌 나침반 받침을 보인다. 샤먼 차 상인의 창고에서 같은 쇠못이 나왔다고 한다. 차 6개를 납품하며 창고를 확인하자.]==], [==[창고지기가 말한다. 출항 전날 해방 관아 사람이 나침반을 고친다며 가져갔다고. 수리 영수증에 붉은 닻 도장이 찍혀 있었다.]==] }
table.insert(Q, { id = "pr_china_2", loreCardId = "relic_compass", name = "관선이 쫓은 이유", summary = "서막 · 마조의 바늘 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "china", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_china_1" })
HAND["pr_china_2"] = { [==[관선이 왜 마조호만 쫓았는지 항구 4곳에서 알아보자. 왕샤오가 관아 문서를 들고 항구를 순찰하고 있다.]==], [==[붉은 닻은 해금을 악용해 경쟁 밀무역선을 관선에 고발하고, 바늘을 틀어 관선 앞으로 몰아넣었다.]==] }
table.insert(Q, { id = "pr_china_3", loreCardId = "good_porcelain", name = "리스본의 도자기", summary = "서막 · 마조의 바늘 — 도자기 8개를 리스본에 납품", kind = "deliver", goodId = "porcelain", portId = "lisbon", amount = 8, nation = "china", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_china_2" })
HAND["pr_china_3"] = { [==[밀수 도자기가 리스본으로 간다. 도자기 8개를 납품하며 수령인 장부를 확인하자.]==], [==[수령인 장부에 왕 대인의 이름이 있다. 왕샤오가 장부를 덮는다. "아버지가 관아 자리를 지키려고 붉은 닻 편에 섰어. 난 관아가 바다를 지킨다고 믿었는데. 증언할게."]==] }
table.insert(Q, { id = "pr_china_4", loreCardId = "phy_magnetism", name = "바늘을 거꾸로", summary = "서막 · 마조의 바늘 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "china", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_china_3" })
HAND["pr_china_4"] = { [==[틀어진 나침반을 학자에게 가져가자. 지식 3가지를 보고하며 바늘 오차를 거꾸로 계산한다.]==], [==[오차를 되돌려 계산하니 마조호의 마지막 항적은 가라앉은 곳이 아니라 펑후 섬 쪽이었다. 아버지는 배를 버리고 섬으로 갔다.]==] }
table.insert(Q, { id = "pr_spain_1", loreCardId = "min_silver_ore", name = "암시장의 은", summary = "서막 · 왕관 대신 붉은 닻 — 은 5개를 카디스에 납품", kind = "deliver", goodId = "silver", portId = "cadiz", amount = 5, nation = "spain", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "battle", rewardXp = 40 })
HAND["pr_spain_1"] = { [==[빚을 갚자 알론소가 소식을 가져온다. 바다에 쏟아진 은 일부가 카디스 암시장에 돌고 있다고. 통상원에 은 5개를 납품하며 각인을 비교하자.]==], [==[감정사가 은을 긁어 보인다. 배에 실린 은은 납을 섞은 가짜였다. 진짜 왕실 은은 이미 바꿔치기됐고, 불은 증거를 없애려 낸 것이었다.]==] }
table.insert(Q, { id = "pr_spain_2", loreCardId = "am_silver_ore_potosi", name = "사라진 은의 길", summary = "서막 · 왕관 대신 붉은 닻 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "spain", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "battle", rewardXp = 70, after = "pr_spain_1" })
HAND["pr_spain_2"] = { [==[진짜 은이 흘러간 길을 항구 4곳에서 추적하자. 그런데 이녜스 데 메나가 통상원 명령서로 가는 곳마다 장부를 압수하고 있다.]==], [==[남은 장부 조각을 맞추니 귀금속은 플랑드르로 가는 직물·염료 배에 숨겨졌다. 이녜스는 방해하는 걸까, 수사하는 걸까.]==] }
table.insert(Q, { id = "pr_spain_3", loreCardId = "chem_dye", name = "안트베르펀의 창고", summary = "서막 · 왕관 대신 붉은 닻 — 코치닐 6개를 안트베르펀에 납품", kind = "deliver", goodId = "cochineal", portId = "antwerp", amount = 6, nation = "spain", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "battle", rewardXp = 120, after = "pr_spain_2" })
HAND["pr_spain_3"] = { [==[염료 상인으로 가장해 안트베르펀에 염료(코치닐) 6개를 납품하자. 은을 숨긴 창고에 들어가야 한다.]==], [==[창고 은괴에는 왕실 각인을 덧씌운 자국이 있다. 그때 이녜스가 나타난다. "아버지가 붉은 닻에 빚을 지고 서명했어. 그래서 내가 직접 잡으러 온 거야."]==] }
table.insert(Q, { id = "pr_spain_4", loreCardId = "min_silver_ore", name = "은을 캔 손", summary = "서막 · 왕관 대신 붉은 닻 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "spain", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "battle", rewardXp = 200, after = "pr_spain_3" })
HAND["pr_spain_4"] = { [==[은괴와 광산 기록을 학자에게 가져가자. 지식 3가지를 보고하며 은이 어디서 왔고 누구 손을 거쳤는지 밝힌다.]==], [==[장부에는 은을 실은 선원과 광부들의 이름이 기록돼 있었다. 디에고의 수첩 마지막 장에는 "은을 캔 손들에게 돌려준다"고 적혀 있다. 대부는 붉은 닻과 싸우다 신대륙행 배에 올랐다.]==] }
table.insert(Q, { id = "pr_korea_1", loreCardId = "bot_ginseng_root", name = "밀무역 증표", summary = "서막 · 반쪽 호패 — 인삼 5개를 인천에 납품", kind = "deliver", goodId = "ginseng", portId = "incheon", amount = 5, nation = "korea", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "battle", rewardXp = 40 })
HAND["pr_korea_1"] = { [==[빚을 갚자 도현이 말한다. 붉은 닻 낙인 호패가 인천 인삼 객주에서 거래 증표로 쓰인다고. 인삼 5개를 납품하며 객주를 만나자.]==], [==[객주가 털어놓는다. 붉은 닻 호패는 공식 통행증이 아니라 밀무역 조직의 암호다. 아버지의 해운호는 그 밀무역선을 잡으러 나갔다가 함정에 빠졌다.]==] }
table.insert(Q, { id = "pr_korea_2", loreCardId = "wx_thunderstorm", name = "위조된 출동 명령", summary = "서막 · 반쪽 호패 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "korea", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "battle", rewardXp = 70, after = "pr_korea_1" })
HAND["pr_korea_2"] = { [==[반쪽 호패를 쓰는 자들을 항구 4곳에서 추적하자. 허윤이 객주 장부를 먼저 지우고 다닌다.]==], [==[해운호를 공격한 배는 왜구가 아니라 붉은 닻이 고용한 배였다. 해운호 출동 명령서도 위조였다.]==] }
table.insert(Q, { id = "pr_korea_3", loreCardId = "bot_ginseng_root", name = "나가사키의 서명", summary = "서막 · 반쪽 호패 — 인삼 6개를 나가사키에 납품", kind = "deliver", goodId = "ginseng", portId = "nagasaki", amount = 6, nation = "korea", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "battle", rewardXp = 120, after = "pr_korea_2" })
HAND["pr_korea_3"] = { [==[밀무역의 끝은 나가사키로 이어지는 대마도 중개상이다. 인삼 6개를 넘기며 장부를 확인하자.]==], [==[장부에 허 첨지의 서명이 있다. 허윤이 무릎을 꿇는다. "아버지가 빚 때문에 이름을 빌려줬어. 해운호 일을 알고 밤마다 괴로워하셔. 내가 증언할게."]==] }
table.insert(Q, { id = "pr_korea_4", loreCardId = "phi_scientific_method", name = "호패 뒤의 약속", summary = "서막 · 반쪽 호패 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "korea", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "battle", rewardXp = 200, after = "pr_korea_3" })
HAND["pr_korea_4"] = { [==[반쪽 호패를 학자에게 가져가자. 지식 3가지를 보고하며 호패 뒤의 흠집을 읽는다.]==], [==[흠집은 아버지와 정한 비밀 약속 표식이었다. 호패 뒤 약도는 대마도를 가리킨다. 아버지는 가라앉는 배에서 살아남았다.]==] }
table.insert(Q, { id = "pr_new_spain_1", loreCardId = "am_cacao_pod", name = "점 네 개의 뜻", summary = "서막 · 점 네 개의 표식 — 카카오 6개를 캄페체에 납품", kind = "deliver", goodId = "cocoa", portId = "campeche", amount = 6, nation = "new_spain", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_new_spain_1"] = { [==[빚을 갚자 이츠엘이 아버지에게 받은 네 점의 나무 짐표 반쪽을 살핀다. "유카탄 해안의 거래 상대가 이 표식을 알아볼지도 몰라." 캄페체(칸 페치)의 마야 교역지에서 카카오 6개를 납품하며 사연을 물어보자.]==], [==[현지 상인이 목소리를 낮춘다. 네 점은 아버지와 거래하던 집안의 짐 표식이라고 한다. 붉은 닻을 쓰는 무리가 해안에서 꾸러미를 옮겨 싣던 밤을 기억하고 있었다.]==] }
table.insert(Q, { id = "pr_new_spain_2", loreCardId = "am_maya_stela", name = "사라진 꾸러미", summary = "서막 · 점 네 개의 표식 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "new_spain", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_new_spain_1" })
HAND["pr_new_spain_2"] = { [==[서로 다른 항구 4곳을 돌아 붉은 닻 표식과 사라진 배의 흔적을 물어보자. 이사벨 페르난도 역시 같은 거래표를 찾으며 우리를 앞서가려 한다.]==], [==[항구마다 들은 이야기를 대조하니 사라졌다던 짐이 다른 거래처로 옮겨진 흔적이 드러난다. 붉은 닻의 거래 상대가 바다 건너 세비야의 창고에도 있다는 단서를 얻었다.]==] }
table.insert(Q, { id = "pr_new_spain_3", loreCardId = "am_silver_ore_potosi", name = "세비야의 창고", summary = "서막 · 점 네 개의 표식 — 은 8개를 세비야에 납품", kind = "deliver", goodId = "silver", portId = "seville", amount = 8, nation = "new_spain", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_new_spain_2" })
HAND["pr_new_spain_3"] = { [==[세비야의 거래처에 은 8개를 납품하며 약속된 표식이 있는지 창고 기록을 확인하자. 은은 거래소에서 별도로 구하는 물품일 뿐, 아버지가 잃은 카카오와 직물 짐과는 다른 주문이다.]==], [==[세비야 창고에서 네 점의 짐 표식이 적힌 거래 기록을 찾았다. 이사벨이 자기 집안의 조작된 거래표를 내민다. "붉은 닻을 부른 건 우리 집안이었어. 네 아버지를 찾아서 이 일을 끝내자."]==] }
table.insert(Q, { id = "pr_new_spain_4", loreCardId = "ast_old_observer", name = "별이 가리킨 피신처", summary = "서막 · 점 네 개의 표식 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "new_spain", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_new_spain_3" })
HAND["pr_new_spain_4"] = { [==[네 점의 표식과 바닷길의 관측 기록을 학자에게 가져가자. 지식 3가지를 보고하며 네 점이 가족 사이에 약속한 장소의 단서인지 대조한다.]==], [==[네 점은 별자리 이름이 아니라 가족 사이에서만 통하던 피신처의 약속이었다. 학자가 들은 최근 목격담에는 아버지만 쓰던 신호까지 들어 있었다. 그가 살아남았다는 단서다. 이제 아버지를 찾을 차례다.]==] }

table.insert(Q, { id = "pr_denmark_1", name = "해안에 밀려온 끈", summary = "서막 · 꺼진 신호불 — 외레순 해안 조사", kind = "discover_card", cardId = "min_amber", portId = "copenhagen", exploreSite = "copenhagen_shore", amount = 1, nation = "denmark", strand = "main", story = "빚을 갚자 닐스가 외레순 해안으로 이끈다. 해안 신호불이 꺼진 밤 밀려온 것들을 조사하자.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_denmark_1"] = { [==[빚을 갚자 닐스가 외레순 해안으로 이끈다. 해안 신호불이 꺼진 밤 밀려온 것들을 조사하자.]==], [==[젖은 호박 조각과 똑같은 호박 매듭이 발견됐다. 거짓 통행증을 묶던 끈이다. 해안 신호불은 우연히 꺼진 게 아니었다.]==] }
table.insert(Q, { id = "pr_denmark_2", name = "통행세 장부", summary = "서막 · 꺼진 신호불 — 문서 보관소 조사", kind = "discover_card", cardId = "lang_flag_signals", portId = "copenhagen", exploreSite = "auto_language_copenhagen_low", amount = 1, nation = "denmark", strand = "main", story = "헬싱외르 세관의 통행세 장부를 대조하자. 잉에르 스코우가 세관장 딸이라며 열람을 막는다.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_denmark_1" })
HAND["pr_denmark_2"] = { [==[헬싱외르 세관의 통행세 장부를 대조하자. 잉에르 스코우가 세관장 딸이라며 열람을 막는다.]==], [==[거짓 통행증을 단 배들은 세금 없이 해협을 지났다. 신호불이 꺼진 건 그날 밤뿐. 목격자 진술서에 세관 도장이 찍혀 있다.]==] }
table.insert(Q, { id = "pr_denmark_3", name = "자작나무 숲의 창고", summary = "서막 · 꺼진 신호불 — 자작나무 숲 조사", kind = "discover_card", cardId = "bot_birch", portId = "copenhagen", exploreSite = "copenhagen_birch", amount = 1, nation = "denmark", strand = "main", story = "숲속에 숨겨진 창고가 있다는 소문을 따라가자.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_denmark_2" })
HAND["pr_denmark_3"] = { [==[숲속에 숨겨진 창고가 있다는 소문을 따라가자.]==], [==[창고엔 붉은 닻 상자가 가득했다. 따라온 잉에르가 서류를 읽고 주저앉는다. "아버지가 신호불을 끄라고 명령했어. 할아버지 배가 그 밤에…" 그녀는 돕기로 한다.]==] }
table.insert(Q, { id = "pr_denmark_4", name = "별에 겹친 등불", summary = "서막 · 꺼진 신호불 — 천문 관측 조사", kind = "discover_card", cardId = "ast_orion", portId = "copenhagen", exploreSite = "auto_astronomy_copenhagen_low", amount = 1, nation = "denmark", strand = "main", story = "할아버지가 마지막으로 남긴 등불 신호를 별 지도에 겹쳐 보자.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_denmark_3" })
HAND["pr_denmark_4"] = { [==[할아버지가 마지막으로 남긴 등불 신호를 별 지도에 겹쳐 보자.]==], [==[신호는 구조 요청이 아니라 위치였다. 할아버지는 불타는 배에서 사람들을 태우고 북쪽 섬으로 갔다.]==] }
table.insert(Q, { id = "pr_sweden_1", name = "썩은 참나무", summary = "서막 · 두 동강 난 용골 — 목재 견학 조사", kind = "discover_card", cardId = "ship_planks", portId = "gothenburg", exploreSite = "auto_shipbuilding_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "빚을 갚자 에리크가 뉘아 뢰되세의 조선 작업장으로 데려간다. 부서진 노르스트렘호 용골과 아버지가 고른 참나무를 비교하자.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_sweden_1"] = { [==[빚을 갚자 에리크가 뉘아 뢰되세의 조선 작업장으로 데려간다. 부서진 노르스트렘호 용골과 아버지가 고른 참나무를 비교하자.]==], [==[용골은 아버지가 고른 단단한 참나무가 아니었다. 속이 썩은 싼 목재로 바꿔치기됐고, 그 위에 붉은 닻이 새겨져 있었다. 배는 처음부터 부러지게 만들어졌다.]==] }
table.insert(Q, { id = "pr_sweden_2", name = "조달 장부", summary = "서막 · 두 동강 난 용골 — 문서 보관소 조사", kind = "discover_card", cardId = "lang_runes", portId = "gothenburg", exploreSite = "auto_language_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "목재가 바뀐 날을 문서 보관소에서 찾자. 카린 렌이 해군 조달관의 딸이라며 열람을 막는다.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_sweden_1" })
HAND["pr_sweden_2"] = { [==[목재가 바뀐 날을 문서 보관소에서 찾자. 카린 렌이 해군 조달관의 딸이라며 열람을 막는다.]==], [==[목재 납품이 바뀐 날짜 옆에 조달관 구스타프 렌의 서명이 있다. 장부를 들여다본 카린의 얼굴이 굳는다.]==] }
table.insert(Q, { id = "pr_sweden_3", name = "룬석 옆의 표식", summary = "서막 · 두 동강 난 용골 — 룬석 들판 조사", kind = "discover_card", cardId = "relic_runestone", portId = "gothenburg", exploreSite = "runestone_field", amount = 1, nation = "sweden", strand = "main", story = "아버지는 중요한 걸 숨길 때 룬석 옆에 표식을 남겼다. 들판의 룬석을 조사하자.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_sweden_2" })
HAND["pr_sweden_3"] = { [==[아버지는 중요한 걸 숨길 때 룬석 옆에 표식을 남겼다. 들판의 룬석을 조사하자.]==], [==[룬석 옆 표식 아래에 진짜 참나무를 숨긴 목재 창고의 위치가 적혀 있었다. 카린이 말한다. "아버지가 해군 돈을 빼돌려 붉은 닻에 넘겼어. 내가 증언할게."]==] }
table.insert(Q, { id = "pr_sweden_4", name = "미완성 손잡이의 홈", summary = "서막 · 두 동강 난 용골 — 기록 열람 조사", kind = "discover_card", cardId = "nav_lighthouse", portId = "gothenburg", exploreSite = "auto_navigation_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "아버지가 깎던 미완성 키 손잡이를 옛 기록과 함께 살펴보자.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_sweden_3" })
HAND["pr_sweden_4"] = { [==[아버지가 깎던 미완성 키 손잡이를 옛 기록과 함께 살펴보자.]==], [==[손잡이 홈은 조각이 아니라 지도였다. 아버지는 배가 부러지기 직전 작은 보트로 빠져나와 고틀란드 쪽으로 갔다.]==] }
table.insert(Q, { id = "pr_venice_1", name = "석호의 유리 조각", summary = "서막 · 유리에 새긴 붉은 닻 — 베네치아 석호 조사", kind = "discover_card", cardId = "zoo_lagoon_birds", portId = "venice", exploreSite = "venice_lagoon", amount = 1, nation = "venice", strand = "main", story = "빚을 갚자 마르코가 석호로 이끈다. 라 세레니시마호가 불탄 자리에서 유리 조각을 건져 붉은 닻 문양과 비교하자.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_venice_1"] = { [==[빚을 갚자 마르코가 석호로 이끈다. 라 세레니시마호가 불탄 자리에서 유리 조각을 건져 붉은 닻 문양과 비교하자.]==], [==[건진 유리는 조반니 공방의 것이 아니었다. 비법을 흉내 낸 가짜다. 붉은 닻이 공방의 비법을 몰래 팔고 다니고 있었다.]==] }
table.insert(Q, { id = "pr_venice_2", name = "밖에서 붙은 불", summary = "서막 · 유리에 새긴 붉은 닻 — 건축 답사 조사", kind = "discover_card", cardId = "arch_arsenal", portId = "venice", exploreSite = "auto_architecture_venice_low", amount = 1, nation = "venice", strand = "main", story = "공방 창고의 불탄 벽과 구조를 살피자. 그런데 카테리나 단돌로가 십인위원회 이름으로 현장을 막아선다.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_venice_1" })
HAND["pr_venice_2"] = { [==[공방 창고의 불탄 벽과 구조를 살피자. 그런데 카테리나 단돌로가 십인위원회 이름으로 현장을 막아선다.]==], [==[벽의 그을음은 안이 아니라 밖에서 시작됐다. 바닥엔 기름 자국. 누군가 일부러 불을 질렀다.]==] }
table.insert(Q, { id = "pr_venice_3", name = "사라진 비법 노트", summary = "서막 · 유리에 새긴 붉은 닻 — 실험 기록 조사", kind = "discover_card", cardId = "phy_buoyancy", portId = "venice", exploreSite = "auto_physics_venice_low", amount = 1, nation = "venice", strand = "main", story = "공방의 실험 기록을 펼쳐 가짜 유리와 진짜 유리의 성분을 비교하자.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_venice_2" })
HAND["pr_venice_3"] = { [==[공방의 실험 기록을 펼쳐 가짜 유리와 진짜 유리의 성분을 비교하자.]==], [==[비법 노트는 사라졌고, 가짜 유리는 알렉산드리아 모래로 만든 것이었다. 카테리나가 조용히 말한다. "아버지가 위원회 기록을 고쳤어. 붉은 닻이 아버지를 쥐고 있어."]==] }
table.insert(Q, { id = "pr_venice_4", name = "격리 섬의 기록", summary = "서막 · 유리에 새긴 붉은 닻 — 병원 기록 조사", kind = "discover_card", cardId = "med_plague_quarantine", portId = "venice", exploreSite = "auto_medicine_venice_low", amount = 1, nation = "venice", strand = "main", story = "화재가 난 밤의 병원 기록을 찾자. 격리 섬 병원은 아무도 보지 않는 곳이다.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_venice_3" })
HAND["pr_venice_4"] = { [==[화재가 난 밤의 병원 기록을 찾자. 격리 섬 병원은 아무도 보지 않는 곳이다.]==], [==[그날 밤 격리 섬 병원에 손에 화상을 입은 유리 장인이 실려 왔다. 이름 칸은 비어 있지만 금이 간 물컵 하나를 꼭 쥐고 있었다고 한다. 조반니는 살아 있다.]==] }

return { Quests = Q, Hand = HAND }
