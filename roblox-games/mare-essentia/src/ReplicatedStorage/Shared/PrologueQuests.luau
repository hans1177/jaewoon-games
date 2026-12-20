--!strict
-- 서막 메인 퀘스트: 시작 국가별 4장 (사연 → 길 → 목표 → 학자). 자동 생성: tools/gen_prologue.py 로 만든 뒤 다듬는다.
-- 시작 국가의 첫 동료와 함께 가는 이야기. nation 이 다르면 보이지 않는다.
local Q: { any } = {}
local HAND: { [string]: { string } } = {}

table.insert(Q, { id = "pr_england_1", loreCardId = "clothing_wool_cloak", name = "논문에 오르지 못한 이름", summary = "서막 · 이름 없는 숫자들 — 양모 6개를 플리머스에 납품", kind = "deliver", goodId = "wool", portId = "plymouth", amount = 6, nation = "england", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_england_1"] = { [==[양모를 짜는 마을에서 자란 윌은 학자의 관측 기록에 자신의 이름이 빠진 것을 발견한다. 폭풍이 지난 밤의 풍향표에는 서로 어긋나는 화살표가 있다. 플리머스 도선사에게 기록을 보여 주기로 하고 양모 6개 납품을 맡는다.]==], [==[양모 주문을 마쳤다. 도선사는 윌의 기록을 보고 다른 항구의 관측도 찾아보라고 권한다. 윌은 이름을 되찾기 전에 숫자가 무엇을 뜻하는지 알고 싶어진다.]==] }
table.insert(Q, { id = "pr_england_2", loreCardId = "wx_great_storm", name = "바람을 이어 붙이는 밤", summary = "서막 · 이름 없는 숫자들 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "england", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_england_1" })
HAND["pr_england_2"] = { [==[윌은 풍향이 모두 한쪽으로만 불었다는 설명을 의심한다. 항구를 돌아다니며 폭풍의 기록을 비교할 경험을 쌓으려 한다. 1703년 대폭풍 자료는 이런 연구의 역사적 배경이다.]==], [==[항구 방문 목표를 채웠다. 윌은 원형으로 바람이 움직였을 가능성을 노트에 적되 관측이 부족한 곳은 빈칸으로 둔다. 리스본 선주에게 보낼 기록을 준비한다.]==] }
table.insert(Q, { id = "pr_england_3", loreCardId = "goods_linen", name = "리스본에 보내는 답례", summary = "서막 · 이름 없는 숫자들 — 직물 8개를 리스본에 납품", kind = "deliver", goodId = "cloth", portId = "lisbon", amount = 8, nation = "england", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_england_2" })
HAND["pr_england_3"] = { [==[리스본 선주는 폭풍에 관한 윌의 자료를 읽어 보겠다고 한다. 윌을 키운 마을의 직물 주문도 함께 맡겼다. 직물 8개를 리스본에 납품하자.]==], [==[직물 납품이 기록됐다. 윌은 마을에 고마움을 전하는 편지를 쓴다. 선주는 폭풍에 관한 설명이 실제 자료로 검토될 수 있도록 학자를 소개한다.]==] }
table.insert(Q, { id = "pr_england_4", loreCardId = "geo_trade_winds", name = "폭풍의 눈", summary = "서막 · 이름 없는 숫자들 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "england", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_england_3" })
HAND["pr_england_4"] = { [==[학자는 바람의 방향과 그 변화에 관한 기록을 펼쳐 놓고 윌의 원형 그림이 아직 가설이라고 말한다. 지식 세 가지를 이해하며 관측의 근거와 빈칸을 구별해 보자.]==], [==[윌은 세 지식의 보고를 마친다. 자기 이름이 적힌 관측표를 접고 핼리의 바람 연구를 찾아갈 준비를 한다. 빈칸은 틀렸다는 표시가 아니라 다음 질문이다.]==] }
table.insert(Q, { id = "pr_netherlands_1", loreCardId = "good_cheese", name = "쓰지 않은 줄", summary = "서막 · 정해진 줄, 고르는 손 — 치즈 6개를 로테르담에 납품", kind = "deliver", goodId = "cheese", portId = "rotterdam", amount = 6, nation = "netherlands", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_netherlands_1"] = { [==[피터는 쓰지 않은 미래 날짜의 장부에 자신의 필체로 로테르담 치즈 주문이 적혀 있는 것을 발견한다. 예정된 운명인지 누군가의 장난인지 확인하고 싶어 치즈 6개 납품을 맡는다.]==], [==[치즈 주문을 마쳤다. 피터는 장부의 예측과 실제 거래가 닮았다는 점을 기록한다. 한 번 맞았다는 사실만으로 운명이 정해졌다고 말할 수는 없다.]==] }
table.insert(Q, { id = "pr_netherlands_2", loreCardId = "finance_bill_exchange", name = "틀린 줄도 있다", summary = "서막 · 정해진 줄, 고르는 손 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "netherlands", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_netherlands_1" })
HAND["pr_netherlands_2"] = { [==[피터는 장부의 다른 줄도 확인하려 한다. 여러 항구의 거래 경험을 모아 맞은 예측과 틀린 예측을 함께 살펴보자.]==], [==[방문 목표를 달성했다. 피터는 맞은 줄만 기억했던 자신의 습관을 발견한다. 런던의 향신료 주문은 이번에는 예측이 아니라 계약을 기준으로 준비한다.]==] }
table.insert(Q, { id = "pr_netherlands_3", loreCardId = "geo_spice_islands", name = "반만 거는 용기", summary = "서막 · 정해진 줄, 고르는 손 — 향신료 8개를 런던에 납품", kind = "deliver", goodId = "spice", portId = "london", amount = 8, nation = "netherlands", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_netherlands_2" })
HAND["pr_netherlands_3"] = { [==[피터는 향신료 값이 오른다는 장부의 문장을 읽고도 모든 것을 걸지 않기로 한다. 런던의 확정된 향신료 8개 주문을 마치자.]==], [==[납품을 완료했다. 피터는 예측한 시장 가격이 아니라 실제 계약 이행을 장부에 기록한다. 불확실함을 이해할 학자의 조언이 필요하다.]==] }
table.insert(Q, { id = "pr_netherlands_4", loreCardId = "phy_pendulum", name = "확률이라는 이름", summary = "서막 · 정해진 줄, 고르는 손 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "netherlands", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_netherlands_3" })
HAND["pr_netherlands_4"] = { [==[학자는 앞날을 맞히는 일과 시간이나 가능성을 계산하는 일은 다르다고 말한다. 세 가지 지식을 보고하며 피터의 장부를 다시 읽어 보자.]==], [==[지식 목표를 채웠다. 피터는 장부 다음 줄을 자신의 손으로 쓴다. 하위헌스의 연구를 통해 아직 모르는 가능성을 알아보고 싶다.]==] }
table.insert(Q, { id = "pr_france_1", loreCardId = "goods_linen", name = "부두 상자 속의 반지", summary = "서막 · 불탄 영지의 편지 — 직물 6개를 라로셸에 납품", kind = "deliver", goodId = "cloth", portId = "la_rochelle", amount = 6, nation = "france", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_france_1"] = { [==[불탄 영지의 시종 로랑은 라로셸 부두에서 사라진 가문의 인장 반지가 발견됐다는 편지를 받는다. 직물 6개 주문을 맡은 선주에게 반지의 사연도 물어보려 한다.]==], [==[직물 납품을 마쳤다. 선주는 이야기 속 반지의 출처가 가문 자체가 아니라 익명의 의뢰인이라고 전한다. 로랑은 반지 안쪽의 지명을 살펴본다.]==] }
table.insert(Q, { id = "pr_france_2", loreCardId = "nav_portolan", name = "안쪽에 새겨진 이름들", summary = "서막 · 불탄 영지의 편지 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "france", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_france_1" })
HAND["pr_france_2"] = { [==[반지에 새겨진 지명들은 가문과 거래한 사람들의 기록과 닮았다. 로랑은 영지의 명예를 되찾을 단서를 찾으려 항구 방문 경험을 쌓는다.]==], [==[방문 목표를 채웠다. 로랑은 가문을 기억하는 사람들의 사연을 조사할 실마리를 정리한다. 런던에서 마지막 증서를 보관한다는 소식을 듣는다.]==] }
table.insert(Q, { id = "pr_france_3", loreCardId = "good_wine", name = "런던의 마지막 수신인", summary = "서막 · 불탄 영지의 편지 — 와인 8개를 런던에 납품", kind = "deliver", goodId = "wine", portId = "london", amount = 8, nation = "france", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_france_2" })
HAND["pr_france_3"] = { [==[영지의 포도밭을 기억하는 로랑에게 런던 상인이 포도주 8개 주문을 보냈다. 그는 납품을 마치고 가문의 증서가 말하는 과거를 확인하고 싶다.]==], [==[포도주 주문을 마쳤다. 이야기 속 증서는 영지의 화재가 의도적인 결정이었을 가능성을 보여 준다. 로랑은 아버지의 명예를 위해서라도 문서의 진위를 검토하려 한다.]==] }
table.insert(Q, { id = "pr_france_4", loreCardId = "lang_manuscript_reading", name = "먹이 말해 주는 것", summary = "서막 · 불탄 영지의 편지 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "france", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_france_3" })
HAND["pr_france_4"] = { [==[로랑은 증서의 날짜와 가문의 기록이 맞지 않는 것을 발견한다. 세 가지 지식을 이해해 필사본과 문서의 근거를 비교하자.]==], [==[지식 보고를 마쳤다. 증서가 후대에 덧쓰였을 가능성을 남겼다. 로랑은 카시니의 관측 기록과 비교해 다음 조사를 준비한다.]==] }
table.insert(Q, { id = "pr_portugal_1", loreCardId = "good_salt_trade", name = "아버지의 필체로 적힌 새 장", summary = "서막 · 사우다드의 계산표 — 소금 6개를 포르투에 납품", kind = "deliver", goodId = "salt", portId = "porto", amount = 6, nation = "portugal", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_portugal_1"] = { [==[바다에서 돌아오지 않은 아버지를 기다리던 페드루는 일지에서 실종 뒤 날짜가 적힌 계산표를 발견한다. 포르투 도선사에게 보여 주기로 하고 소금 6개 주문을 맡는다.]==], [==[소금 납품을 마쳤다. 도선사는 이 표가 미래 날짜를 미리 적은 관측 계획일 수 있다고 말한다. 페드루는 아버지의 옛 항로를 더 알고 싶다.]==] }
table.insert(Q, { id = "pr_portugal_2", loreCardId = "nav_cross_staff", name = "표식이 찍힌 항구들", summary = "서막 · 사우다드의 계산표 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "portugal", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_portugal_1" })
HAND["pr_portugal_2"] = { [==[페드루는 일지의 항구 표식과 천체 그림이 어떤 관계인지 궁금하다. 여러 항구의 방문 경험을 쌓으며 옛 도선사의 관측 기록을 비교할 준비를 한다.]==], [==[방문 목표를 채웠다. 아버지가 해와 별의 움직임을 연구했을 가능성을 기록한다. 마지막 장의 리스본 후추 주문을 살펴본다.]==] }
table.insert(Q, { id = "pr_portugal_3", loreCardId = "good_pepper", name = "후추를 고향으로", summary = "서막 · 사우다드의 계산표 — 후추 6개를 리스본에 납품", kind = "deliver", goodId = "pepper", portId = "lisbon", amount = 6, nation = "portugal", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_portugal_2" })
HAND["pr_portugal_3"] = { [==[일지에 남은 리스본 후추 주문은 아버지가 마치지 못했던 항해를 떠올리게 한다. 페드루는 후추 6개를 리스본에 납품하기로 한다.]==], [==[후추 주문을 마쳤다. 페드루는 아버지가 남긴 표와 실제 납품 기록을 따로 보관한다. 표의 날짜가 일식 예측인지 학자에게 물어볼 차례다.]==] }
table.insert(Q, { id = "pr_portugal_4", loreCardId = "ast_solar_eclipse", name = "그리움이 남긴 표", summary = "서막 · 사우다드의 계산표 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "portugal", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_portugal_3" })
HAND["pr_portugal_4"] = { [==[페드루는 일식 기록과 계산표를 펼쳐 놓고 아버지의 마지막 항해를 이해하고 싶다. 세 가지 지식을 보고하며 예측표와 실제 사건 기록을 구별하자.]==], [==[지식 목표를 마쳤다. 페드루는 사후의 기적보다 생전에 기록한 아버지의 노력을 기억한다. 누녜스의 항해 수학을 배울 다음 길이 열린다.]==] }
table.insert(Q, { id = "pr_ottoman_1", loreCardId = "goods_linen", name = "세 번째의 우물", summary = "서막 · 환대의 우물 — 융단 5개를 이즈미르에 납품", kind = "deliver", goodId = "carpet", portId = "smyrna", amount = 5, nation = "ottoman", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_ottoman_1"] = { [==[카심은 대상이 같은 우물로 되돌아온 뒤 지도의 방향을 의심한다. 이즈미르 지도상에게 융단 5개를 납품하면서 지도에 남은 이상한 선을 알아보고 싶다.]==], [==[융단 납품이 기록됐다. 지도상은 서로 다른 방향 기준으로 그린 지도를 비교해 보라고 권한다. 카심은 우물이 사라졌다는 설명을 보류한다.]==] }
table.insert(Q, { id = "pr_ottoman_2", loreCardId = "nav_portolan", name = "같은 곳, 다른 자리", summary = "서막 · 환대의 우물 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "ottoman", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_ottoman_1" })
HAND["pr_ottoman_2"] = { [==[카심은 항구마다 해도의 방향과 표기가 다른 이유를 묻는다. 항구 방문 목표를 수행하며 지도 읽기의 여러 관점을 알아볼 토대를 마련하자.]==], [==[방문 목표를 채웠다. 같은 장소라도 지도에 표현되는 방식이 다를 수 있음을 일지에 남겼다. 베네치아 지도 공방의 주문을 준비한다.]==] }
table.insert(Q, { id = "pr_ottoman_3", loreCardId = "good_coffee", name = "베네치아의 새 지도", summary = "서막 · 환대의 우물 — 커피 6개를 베네치아 공화국에 납품", kind = "deliver", goodId = "coffee", portId = "venice", amount = 6, nation = "ottoman", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_ottoman_2" })
HAND["pr_ottoman_3"] = { [==[베네치아 지도 공방에서 커피 주문이 왔다. 카심은 사막에서 길 잃은 여행자를 맞던 가족의 환대 전통을 떠올리며 커피 6개를 납품하려 한다.]==], [==[커피 주문을 마쳤다. 카심은 자신의 여행기를 지도 공방에 전한다. 새 지도가 정확하다고 단정하기 전에 학자의 검토를 받기로 한다.]==] }
table.insert(Q, { id = "pr_ottoman_4", loreCardId = "lang_manuscript_reading", name = "우물이 있던 자리", summary = "서막 · 환대의 우물 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "ottoman", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_ottoman_3" })
HAND["pr_ottoman_4"] = { [==[카심은 우물의 위치를 적은 지도와 필사본을 비교한다. 세 가지 지식을 이해하며 기록의 방향과 기준에 관한 문제를 살펴보자.]==], [==[지식 목표를 채웠다. 우물의 기적을 증명하는 대신 지도에 관한 질문을 정리했다. 카티프 첼레비의 지리 문헌을 찾아가려 한다.]==] }
table.insert(Q, { id = "pr_swahili_1", loreCardId = "geo_monsoon", name = "바람이 약속을 어긴 날", summary = "서막 · 할머니의 노래 — 상아 5개를 몸바사에 납품", kind = "deliver", goodId = "ivory", portId = "mombasa", amount = 5, nation = "swahili", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_swahili_1"] = { [==[주마는 할머니에게 배운 바람 노래와 올해의 항해 기록이 맞지 않아 당황한다. 몸바사의 선원들이 간직한 다른 소절을 듣고 싶어 기존 상아 5개 주문을 맡는다. 상아 교역의 역사와 동물의 삶도 구별해 기록하자.]==], [==[상아 납품을 마쳤다. 주마는 바람 노래의 여러 판본에 관심을 갖는다. 이 역사적 교역을 오늘날의 거래 권유로 기록하지 않는다.]==] }
table.insert(Q, { id = "pr_swahili_2", loreCardId = "culture_oral_history", name = "노래가 달력이었다", summary = "서막 · 할머니의 노래 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "swahili", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_swahili_1" })
HAND["pr_swahili_2"] = { [==[항구마다 전해지는 항해 노래에는 서로 다른 기억이 담겨 있다. 주마는 할머니의 노래를 틀렸다고 지우지 않고 여러 항구의 방문 경험을 쌓으려 한다.]==], [==[방문 목표를 채웠다. 주마는 한 소절이 모든 계절을 설명하지는 않는다고 적는다. 캘리컷의 노래꾼이 알고 있다는 다른 판본이 다음 단서다.]==] }
table.insert(Q, { id = "pr_swahili_3", loreCardId = "bot_clove_tree", name = "바다 건너의 남은 소절", summary = "서막 · 할머니의 노래 — 정향 6개를 캘리컷에 납품", kind = "deliver", goodId = "cloves", portId = "calicut", amount = 6, nation = "swahili", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_swahili_2" })
HAND["pr_swahili_3"] = { [==[캘리컷 상인의 정향 6개 주문을 맡자. 주마는 인도양을 오가던 향신료와 항해 지식의 교류를 기억하며 노래꾼에게 전해 줄 편지를 준비한다.]==], [==[정향 납품을 마쳤다. 주마는 다른 소절을 전해 들었다는 이야기와 실제 바람의 기록을 구별한다. 학자에게 노래를 보여 줄 차례다.]==] }
table.insert(Q, { id = "pr_swahili_4", loreCardId = "geo_monsoon", name = "노래를 적는 학자", summary = "서막 · 할머니의 노래 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "swahili", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_swahili_3" })
HAND["pr_swahili_4"] = { [==[주마는 노래를 글로 옮기면 할머니의 목소리가 사라질까 걱정한다. 세 지식을 이해해 계절풍의 기록과 구술 전통을 함께 살펴보자.]==], [==[지식 목표를 채웠다. 주마는 노래를 바람의 정확한 예언으로 바꾸지 않고 항해 경험을 전하는 기억으로 남겼다. 이븐 마지드의 항해 시를 찾아가려 한다.]==] }
table.insert(Q, { id = "pr_malabar_1", loreCardId = "good_pepper", name = "하루 먼저 우는 종", summary = "서막 · 먼저 우는 종 — 후추 6개를 코친에 납품", kind = "deliver", goodId = "pepper", portId = "cochin", amount = 6, nation = "malabar", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_malabar_1"] = { [==[코친의 거래처는 종소리를 듣고 주문을 앞당겼다고 했다. 이미 말려 둔 후추 여섯 자루를 넘기되, 쿠티는 주문을 처음 적은 날짜와 종이 울린 날짜를 한 장에 써 달라고 한다.]==], [==[거래처 장부에는 종이 울리기 전날부터 값이 내려 있었다. 쿠티는 ‘비를 맞히는 종인 줄 알았는데, 비 오기 전에 사들이는 사람이 있었네요’라며 글씨가 묻은 손을 닦았다.]==] }
table.insert(Q, { id = "pr_malabar_2", loreCardId = "geo_monsoon", name = "바다가 먼저 말한다", summary = "서막 · 먼저 우는 종 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "malabar", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_malabar_1" })
HAND["pr_malabar_2"] = { [==[쿠티가 다른 시장의 종 이야기를 물어본다. 항구를 방문할 때마다 종을 치는 시각과 농부들이 실제로 수확을 멈추는 날이 같은지 비교하자.]==], [==[어느 마을에서는 종이 울리기 전에 덮개를 덮었고, 어디서는 비가 와도 장을 열었다. 쿠티는 그날부터 종이 농부를 재촉하는 소리인지, 농부에게 알려 주는 소리인지 따로 묻는다.]==] }
table.insert(Q, { id = "pr_malabar_3", loreCardId = "bot_pepper_vine", name = "리스본이 사는 소식", summary = "서막 · 먼저 우는 종 — 후추 8개를 리스본에 납품", kind = "deliver", goodId = "pepper", portId = "lisbon", amount = 8, nation = "malabar", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_malabar_2" })
HAND["pr_malabar_3"] = { [==[리스본으로 보낼 후추 주문에 건조 날짜를 적는 빈칸이 있다. 여덟 자루를 맡은 쿠티는 자루마다 언제, 어느 밭에서 말렸는지 쓰자고 한다. 원래는 상인만 적을 수 있던 칸이다.]==], [==[수령인은 모두 같은 후추인 줄 알았다며 자루에 적힌 것 중 하나를 골라 다시 주문했다. 쿠티는 자기 농가가 아닌 이웃 농가 이름부터 소리 내어 읽었다. 그 농가가 값이 가장 많이 깎였던 곳이었다.]==] }
table.insert(Q, { id = "pr_malabar_4", loreCardId = "phi_scientific_method", name = "소리의 이치", summary = "서막 · 먼저 우는 종 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "malabar", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_malabar_3" })
HAND["pr_malabar_4"] = { [==[학자에게는 후추 품질에 관한 기록과 시장 장부를 함께 보여 주되, 둘 중 어느 것도 종소리 자체의 원인을 증명하진 않는다고 설명하자. 쿠티와 지식 세 가지를 보고한다.]==], [==[쿠티는 마을의 종을 없애자고 하지 않았다. 비가 오기 전에 덮개를 올릴 때 울리고, 값을 흥정할 때는 울리지 말자고 했다. 그날부터 첫 종을 칠 사람은 그날 후추를 말리던 농부였다.]==] }
table.insert(Q, { id = "pr_japan_1", loreCardId = "bot_rice_paddy", name = "울음을 터뜨린 칼", summary = "서막 · 한 번뿐인 만남 — 청주 5개를 오사카에 납품", kind = "deliver", goodId = "sake", portId = "osaka", amount = 5, nation = "japan", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_japan_1"] = { [==[주인을 잃은 겐지는 오사카에서 칼이 낮게 울었다는 기이한 경험을 기록한다. 납품할 청주 5개를 준비하고 대장장이에게 칼의 사연을 보여 주고 싶다.]==], [==[청주 납품을 마쳤다. 대장장이는 칼의 울음에 대한 여러 설명을 제시한다. 겐지는 전승을 믿기 전에 관찰할 자료가 필요하다고 생각한다.]==] }
table.insert(Q, { id = "pr_japan_2", loreCardId = "phy_magnetism", name = "끌리는 쪽", summary = "서막 · 한 번뿐인 만남 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "japan", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_japan_1" })
HAND["pr_japan_2"] = { [==[겐지는 칼이 특정 방향을 가리킨다는 이야기와 오래된 나침반의 원리를 비교하고 싶다. 여러 항구를 방문하며 방향 기록을 조사할 경험을 쌓자.]==], [==[방문 목표를 채웠다. 겐지는 방향이 겹치는 것만으로 바다 아래의 물체를 증명할 수 없다고 적는다. 광저우의 금속 상인을 찾으려 한다.]==] }
table.insert(Q, { id = "pr_japan_3", loreCardId = "min_copper_ingot", name = "광저우의 구리 상인", summary = "서막 · 한 번뿐인 만남 — 구리 6개를 광저우에 납품", kind = "deliver", goodId = "copper", portId = "canton", amount = 6, nation = "japan", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_japan_2" })
HAND["pr_japan_3"] = { [==[광저우 금속 상인이 구리 6개를 주문했다. 겐지는 금속 거래를 마치고 칼의 현상과 다른 금속의 성질을 비교할 자료를 알아보려 한다.]==], [==[구리 납품을 완료했다. 겐지는 구리와 자성을 띠는 물질을 같은 것으로 보지 않고 관련 지식을 찾기로 한다.]==] }
table.insert(Q, { id = "pr_japan_4", loreCardId = "phy_magnetism", name = "돌이 쇠를 부르는 이치", summary = "서막 · 한 번뿐인 만남 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "japan", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_japan_3" })
HAND["pr_japan_4"] = { [==[학자는 쇠와 자석의 성질을 설명하며 칼이 실제로 울었다는 기록은 별도의 검토가 필요하다고 말한다. 지식 세 가지를 이해하자.]==], [==[지식 목표를 마쳤다. 겐지는 칼을 주인의 귀환을 예고하는 물건으로 보지 않기로 한다. 세키 다카카즈의 수학을 통해 자신의 방향 기록을 다시 읽고 싶다.]==] }
table.insert(Q, { id = "pr_china_1", loreCardId = "good_tea", name = "바늘이 어긋난 이유", summary = "서막 · 어머니 같은 바다의 신 — 차 6개를 샤먼에 납품", kind = "deliver", goodId = "tea", portId = "amoy", amount = 6, nation = "china", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "trade", rewardXp = 40 })
HAND["pr_china_1"] = { [==[샤먼 앞바다에서 나침반이 어긋났다는 린의 기록은 마조 신앙의 이야기와 얽혀 있다. 차 6개 주문을 맡고 나침반 장인에게 원인을 물어보려 한다.]==], [==[차 납품을 마쳤다. 장인은 나침반의 상태와 지리적 차이를 모두 검토할 필요가 있다고 말한다. 린은 바다의 여신을 탓하지 않는다.]==] }
table.insert(Q, { id = "pr_china_2", loreCardId = "relic_compass", name = "항구마다 다른 각도", summary = "서막 · 어머니 같은 바다의 신 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "china", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 70, after = "pr_china_1" })
HAND["pr_china_2"] = { [==[린은 여러 항구의 방향 기록이 서로 다르다는 사실에 관심을 가진다. 항구 방문 경험을 쌓으며 나침반과 실제 해도의 관계를 조사할 토대를 마련하자.]==], [==[방문 목표를 채웠다. 린은 관측값이 다를 수 있다는 질문을 일지에 남겼다. 리스본의 자기 주문을 준비한다.]==] }
table.insert(Q, { id = "pr_china_3", loreCardId = "good_porcelain", name = "리스본의 자기 값", summary = "서막 · 어머니 같은 바다의 신 — 도자기 8개를 리스본에 납품", kind = "deliver", goodId = "porcelain", portId = "lisbon", amount = 8, nation = "china", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "trade", rewardXp = 120, after = "pr_china_2" })
HAND["pr_china_3"] = { [==[리스본의 교역상은 자기 8개를 주문했다. 린은 바다를 건너는 물품과 항해 지식의 교류를 떠올리며 거래를 마치려 한다.]==], [==[자기 납품을 완료했다. 린은 물품 장부와 방향 기록을 따로 보관한다. 자북과 진북의 차이를 학자에게 물어볼 차례다.]==] }
table.insert(Q, { id = "pr_china_4", loreCardId = "phy_magnetism", name = "북쪽의 두 얼굴", summary = "서막 · 어머니 같은 바다의 신 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "china", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "trade", rewardXp = 200, after = "pr_china_3" })
HAND["pr_china_4"] = { [==[학자는 나침반의 방향과 지리적 북쪽이 항상 같지 않은 이유를 설명한다. 세 가지 지식을 이해하며 린의 관측 가설을 살펴보자.]==], [==[지식 목표를 채웠다. 린은 관측과 신앙을 서로 적으로 만들지 않기로 한다. 송응성의 기술 기록을 찾아가려 한다.]==] }
table.insert(Q, { id = "pr_spain_1", loreCardId = "min_silver_ore", name = "모르는 각인", summary = "서막 · 가난한 손이 캔 도시 — 은 5개를 카디스에 납품", kind = "deliver", goodId = "silver", portId = "cadiz", amount = 5, nation = "spain", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "battle", rewardXp = 40 })
HAND["pr_spain_1"] = { [==[은광에서 자란 알론소는 은괴의 낯선 각인을 보고 그 물건의 출처와 광부의 삶을 궁금해한다. 카디스에 은 5개를 납품하고 감정 기록을 알아보려 한다.]==], [==[은 주문을 마쳤다. 감정사는 각인만으로 광산을 특정하기 어렵다고 말한다. 알론소는 은이 지나온 여러 항구의 역사를 조사하려 한다.]==] }
table.insert(Q, { id = "pr_spain_2", loreCardId = "am_silver_ore_potosi", name = "각인이 있는 항구들", summary = "서막 · 가난한 손이 캔 도시 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "spain", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "battle", rewardXp = 70, after = "pr_spain_1" })
HAND["pr_spain_2"] = { [==[알론소는 은이 다른 항구에서 어떤 값으로 거래되는지 알고 싶다. 항구 방문 경험을 쌓으며 광산에서 시장까지 이어진 역사와 노동을 생각하자.]==], [==[방문 목표를 채웠다. 알론소는 모든 은괴를 추적했다고 주장하지 않고 교역과 노동의 관계를 질문으로 남긴다. 안트베르펜 주문이 다음이다.]==] }
table.insert(Q, { id = "pr_spain_3", loreCardId = "chem_dye", name = "안트베르펜의 감정", summary = "서막 · 가난한 손이 캔 도시 — 코치닐 6개를 안트베르펀에 납품", kind = "deliver", goodId = "cochineal", portId = "antwerp", amount = 6, nation = "spain", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "battle", rewardXp = 120, after = "pr_spain_2" })
HAND["pr_spain_3"] = { [==[안트베르펜 상인이 코치닐 6개를 주문했다. 알론소는 염료의 가치 뒤에 놓인 생산자의 노동을 생각하며 기존 거래를 마치려 한다.]==], [==[코치닐 납품을 완료했다. 알론소는 염료와 은의 장부를 구분하며 생산자의 기록을 더 살펴보기로 한다.]==] }
table.insert(Q, { id = "pr_spain_4", loreCardId = "min_silver_ore", name = "은의 족보", summary = "서막 · 가난한 손이 캔 도시 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "spain", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "battle", rewardXp = 200, after = "pr_spain_3" })
HAND["pr_spain_4"] = { [==[학자는 각인과 광석 성분에 관한 자료가 있어도 정확한 출처를 단정하려면 더 많은 근거가 필요하다고 말한다. 세 지식을 이해하자.]==], [==[지식 목표를 채웠다. 알론소는 광산의 위치보다 그곳에서 일한 사람들의 삶을 잊지 않기로 한다. 아코스타의 기록을 찾아갈 준비를 한다.]==] }
table.insert(Q, { id = "pr_korea_1", loreCardId = "bot_ginseng_root", name = "배가 없는 바다의 포성", summary = "서막 · 들리지 않는 곳에 닿는 소리 — 인삼 5개를 인천에 납품", kind = "deliver", goodId = "ginseng", portId = "incheon", amount = 5, nation = "korea", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "battle", rewardXp = 40 })
HAND["pr_korea_1"] = { [==[도현이 사라진 동료를 찾으러 뛰어가려 하자, 약방 주인이 소매를 잡았다. ‘인천으로 약재를 보내 달라는 편지에도 그저께 네 번 울렸다고 했어.’ 인삼 다섯 단을 기다리는 곳에 전달하고, 편지 아랫줄에 적힌 시각을 확인하자.]==], [==[인삼을 받은 사람은 종이에 소리가 난 시각을 적었다. 같은 시각인데도 부산포에서는 북처럼, 이곳에선 천둥처럼 들렸다고 했다. 도현이 접으려던 일지를 다시 펴고 두 말을 모두 적었다.]==] }
table.insert(Q, { id = "pr_korea_2", loreCardId = "wx_thunderstorm", name = "소리가 오는 길", summary = "서막 · 들리지 않는 곳에 닿는 소리 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "korea", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "battle", rewardXp = 70, after = "pr_korea_1" })
HAND["pr_korea_2"] = { [==[도현은 이제 소리보다 소리가 나지 않은 곳을 묻는다. 여러 곳을 다니며 들었다는 사람과 못 들었다는 사람의 말을 둘 다 기록하자. 가장 가까운 곳에서 못 들었다면 무엇이 달랐을까.]==], [==[도현은 같은 날짜에 적어 둔 바람 방향을 지도 위에 놓았다. 소리가 사람을 따라다닌 게 아니라, 사람마다 다른 자리에 있었을 수도 있다는 생각이 들었다. 나가사키 약방에서 온 주문에 그곳 포대의 일지를 볼 수 있다는 메모가 붙었다.]==] }
table.insert(Q, { id = "pr_korea_3", loreCardId = "bot_ginseng_root", name = "나가사키의 포대", summary = "서막 · 들리지 않는 곳에 닿는 소리 — 인삼 6개를 나가사키에 납품", kind = "deliver", goodId = "ginseng", portId = "nagasaki", amount = 6, nation = "korea", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "battle", rewardXp = 120, after = "pr_korea_2" })
HAND["pr_korea_3"] = { [==[나가사키 약방에 인삼 여섯 단을 보내기로 했다. 도현은 약재 수령증을 쓰는 동안, 사람을 불러 모으는 소리와 당시 실제로 난 소리를 따로 적은 포대 기록을 기다린다.]==], [==[수령증 옆에 날짜가 적힌 포대 일지가 놓였다. 도현이 동료의 신호라고 믿었던 소리 중 하나는 정해 놓은 시험 신호였다. 그는 자기 추억까지 의심해 버릴까 잠시 겁이 났다.]==] }
table.insert(Q, { id = "pr_korea_4", loreCardId = "phi_scientific_method", name = "휘어지는 소리", summary = "서막 · 들리지 않는 곳에 닿는 소리 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "korea", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "battle", rewardXp = 200, after = "pr_korea_3" })
HAND["pr_korea_4"] = { [==[학자는 그날 들은 소리의 원인을 전부 알아낼 수는 없다고 했다. 도현은 지식 세 가지를 보고하면서, 무엇이 맞아떨어졌고 무엇이 아직 남았는지 함께 적자고 한다.]==], [==[그날 저녁 아이들이 다시 북을 쳤다. 도현은 세 번째에 발을 멈췄다가 네 번째에는 아이들 쪽으로 걸어갔다. ‘그건 내 동료가 돌아오라는 신호였어. 이제 너희가 길 잃으면 이렇게 치렴.’]==] }
table.insert(Q, { id = "pr_new_spain_1", loreCardId = "am_cacao_pod", name = "돌에 새겨진 점들", summary = "서막 · 죽은 이들의 하늘 — 카카오 6개를 캄페체에 납품", kind = "deliver", goodId = "cocoa", portId = "campeche", amount = 6, nation = "new_spain", strand = "main",
	rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_new_spain_1"] = { [==[캄페체 거래처의 석공이 물건을 받을 때 돌을 가져오면 보겠다고 했다. 카카오 여섯 자루를 넘기고, 마테오가 낸 그림의 점이 장식인지 글의 일부인지 묻자.]==], [==[석공은 돌 대신 카카오 자루에 찍힌 다른 가문의 표식을 먼저 가리켰다. ‘같은 점이어도 누가 어디에 찍었는지를 봐야 해.’ 마테오는 점만 베끼지 않고 돌 전체를 그리기로 했다.]==] }
table.insert(Q, { id = "pr_new_spain_2", loreCardId = "am_maya_stela", name = "하늘이 새겨진 곳들", summary = "서막 · 죽은 이들의 하늘 — 서로 다른 항구 4곳 방문", kind = "visit", amount = 4, nation = "new_spain", strand = "main",
	rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_new_spain_1" })
HAND["pr_new_spain_2"] = { [==[다른 도시를 다니는 동안 돌, 종이, 거래 장부에 적힌 표시를 나눠 보자. 마테오는 어떤 표식이 하늘과 관련 있고 무엇이 값을 셀 때 쓰였는지 비교하고 싶다.]==], [==[마테오는 별처럼 보인 문양 하나가 전혀 다른 용도로 쓰였다는 기록을 찾아냈다. 그 뒤로는 노트 첫 줄에 자기 답 대신 어머니가 처음 던진 질문을 써 놓는다.]==] }
table.insert(Q, { id = "pr_new_spain_3", loreCardId = "am_silver_ore_potosi", name = "세비야의 눈", summary = "서막 · 죽은 이들의 하늘 — 은 8개를 세비야에 납품", kind = "deliver", goodId = "silver", portId = "seville", amount = 8, nation = "new_spain", strand = "main",
	rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_new_spain_2" })
HAND["pr_new_spain_3"] = { [==[세비야에 은 여덟 단위를 넘기는 계약에는 채굴한 사람의 이름을 적는 칸이 없다. 마테오는 무게가 맞는지 확인하고, 거래 장부 사본에는 누가 실제로 일했는지도 기록하자고 한다.]==], [==[은에는 수량과 값이 적혔지만, 돌의 점 뜻은 여전히 모른다. 마테오는 둘 중 어느 기록도 다른 기록인 척하지 않기로 했다. 가문의 이름은 어머니가 알려 준 방식으로 적었다.]==] }
table.insert(Q, { id = "pr_new_spain_4", loreCardId = "ast_old_observer", name = "돌에 적힌 천문", summary = "서막 · 죽은 이들의 하늘 — 지식 3가지를 학자에게 보고해 이해", kind = "understand", amount = 3, nation = "new_spain", strand = "main",
	rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_new_spain_3" })
HAND["pr_new_spain_4"] = { [==[학자와 지식 세 가지를 검토하자. 마테오는 별인 것, 숫자인 것, 아직 답을 모르는 것을 같은 글씨로 쓰되 서로 다른 줄에 두고 싶다.]==], [==[학자는 마지막 빈칸도 채우겠느냐고 물었다. 마테오는 종이를 반으로 접었다. ‘아니요. 이건 어머니께서 보실 자리예요.’ 마테오가 돌아가 확인할 질문이 하나 남았다.]==] }

table.insert(Q, { id = "pr_denmark_1", name = "물속에서도 울린 종", summary = "서막 · 물속에서도 울린 종 · 외레순 해안 조사", kind = "discover_card", cardId = "min_amber", portId = "copenhagen", exploreSite = "copenhagen_shore", amount = 1, nation = "denmark", strand = "main", story = "닐스는 종을 묶어 둔 밤에 물 쪽에서 세 번 울렸다고 한다. 주점 탁자에 올려 둔 젖은 호박 같은 조각을 외레순 해안의 호박과 대조하고, 두 물 자국 사이의 높이를 적어 보자.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_denmark_1"] = { [==[닐스는 종을 묶어 둔 밤에 물 쪽에서 세 번 울렸다고 한다. 주점 탁자에 올려 둔 젖은 호박 같은 조각을 외레순 해안의 호박과 대조하고, 두 물 자국 사이의 높이를 적어 보자.]==], [==[호박은 같은 물높이에서 두 번 밀려든 흔적을 보여 주었다. 누가 종을 쳤는지도, 소리가 육지에서 났는지도 아직 알 수 없다.]==] }
table.insert(Q, { id = "pr_denmark_2", name = "불이 꺼졌을 때의 깃발", summary = "서막 · 물속에서도 울린 종 · 문서 보관소 조사", kind = "discover_card", cardId = "lang_flag_signals", portId = "copenhagen", exploreSite = "auto_language_copenhagen_low", amount = 1, nation = "denmark", strand = "main", story = "닐스는 떠나는 배를 알릴 때와 물길을 닫을 때 쓰는 신호를 헷갈렸다. 문서 보관소에서 어둠에 앞서 남겨 둔 깃발 신호를 대조하자.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_denmark_1" })
HAND["pr_denmark_2"] = { [==[닐스는 떠나는 배를 알릴 때와 물길을 닫을 때 쓰는 신호를 헷갈렸다. 문서 보관소에서 어둠에 앞서 남겨 둔 깃발 신호를 대조하자.]==], [==[기록에는 물길을 닫은 쪽의 깃발만 있었다. 화물도 배도 그날 떠난 적이 없다. 형에게 씌워진 소문에서 첫 줄을 지워도 된다.]==] }
table.insert(Q, { id = "pr_denmark_3", name = "겹쳐 놓은 물높이", summary = "서막 · 물속에서도 울린 종 · 자작나무 숲 조사", kind = "discover_card", cardId = "bot_birch", portId = "copenhagen", exploreSite = "copenhagen_birch", amount = 1, nation = "denmark", strand = "main", story = "형이 떠났다는 밤, 닐스는 숲에서 강까지 한 번도 돌아보지 않았다고 했다. 자작나무 가장자리 표식과 나무 결을 살펴 물이 닿은 높이와 사람이 남긴 표시를 구별하자.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_denmark_2" })
HAND["pr_denmark_3"] = { [==[형이 떠났다는 밤, 닐스는 숲에서 강까지 한 번도 돌아보지 않았다고 했다. 자작나무 가장자리 표식과 나무 결을 살펴 물이 닿은 높이와 사람이 남긴 표시를 구별하자.]==], [==[깊게 패어 있던 것은 물이 아니라 손자국이었다. 형은 먼저 건넌 게 아니라 뒤따를 사람 눈높이에 길을 남겨 둔 것이었다.]==] }
table.insert(Q, { id = "pr_denmark_4", name = "종을 못 듣는 집", summary = "서막 · 물속에서도 울린 종 · 천문 관측 조사", kind = "discover_card", cardId = "ast_orion", portId = "copenhagen", exploreSite = "auto_astronomy_copenhagen_low", amount = 1, nation = "denmark", strand = "main", story = "밤 종 대신 어느 때 대문을 열어야 할지 알아낼 차례다. 밤하늘에서 같은 별자리를 찾아 닐스의 초소 기록과 기다리는 집의 시간을 맞추자.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_denmark_3" })
HAND["pr_denmark_4"] = { [==[밤 종 대신 어느 때 대문을 열어야 할지 알아낼 차례다. 밤하늘에서 같은 별자리를 찾아 닐스의 초소 기록과 기다리는 집의 시간을 맞추자.]==], [==[닐스는 종을 다시 울려 달라고 하지 않았다. 듣지 못하는 사람도 찾을 수 있도록, 별이 뜨는 쪽의 창에만 불을 켰다.]==] }
table.insert(Q, { id = "pr_sweden_1", name = "못을 숨긴 의자", summary = "서막 · 아버지가 남긴 흠집 · 목재 견학 조사", kind = "discover_card", cardId = "ship_planks", portId = "gothenburg", exploreSite = "auto_shipbuilding_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "에리크의 아버지가 쓴 널빤지와 다른 작업장의 재단 결을 비교한다. 의자의 흠집은 실수처럼 보이기엔 너무 일정하다.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_sweden_1"] = { [==[에리크의 아버지가 쓴 널빤지와 다른 작업장의 재단 결을 비교한다. 의자의 흠집은 실수처럼 보이기엔 너무 일정하다.]==], [==[에리크는 그 자리가 여러 번 나사를 뺀 곳이라는 걸 알아본다. 의자를 망친 흔적이 아니라 오래 수리해 쓴 기록이었다.]==] }
table.insert(Q, { id = "pr_sweden_2", name = "읽지 못하는 글씨", summary = "서막 · 아버지가 남긴 흠집 · 문서 보관소 조사", kind = "discover_card", cardId = "lang_runes", portId = "gothenburg", exploreSite = "auto_language_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "의자 밑의 글자를 대조한다. 에리크는 아버지 이름을 읽고 싶지만, 판독이 되지 않는 부분은 먼저 비워 둔다.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_sweden_1" })
HAND["pr_sweden_2"] = { [==[의자 밑의 글자를 대조한다. 에리크는 아버지 이름을 읽고 싶지만, 판독이 되지 않는 부분은 먼저 비워 둔다.]==], [==[완전한 이름은 없었다. 대신 작업 날짜와 부품마다 다른 표기가 있었다. 에리크는 여러 사람이 돌아가며 이 물건을 고쳐 왔다는 걸 깨닫는다.]==] }
table.insert(Q, { id = "pr_sweden_3", name = "혼자 새긴 이름은 없다", summary = "서막 · 아버지가 남긴 흠집 · 룬석 들판 조사", kind = "discover_card", cardId = "relic_runestone", portId = "gothenburg", exploreSite = "runestone_field", amount = 1, nation = "sweden", strand = "main", story = "들판의 돌에 새긴 글을 조사한다. 이름이 남는 일이 누구를 기억하기 위한 것인지 에리크와 얘기한다.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_sweden_2" })
HAND["pr_sweden_3"] = { [==[들판의 돌에 새긴 글을 조사한다. 이름이 남는 일이 누구를 기억하기 위한 것인지 에리크와 얘기한다.]==], [==[에리크는 돌 앞에서 처음으로 아버지의 이름 대신 함께 일한 사람들의 이름을 읽었다. 모르는 공방 이름은 다른 견습공에게 물어보기로 한다.]==] }
table.insert(Q, { id = "pr_sweden_4", name = "돌아오는 쪽의 불", summary = "서막 · 아버지가 남긴 흠집 · 기록 열람 조사", kind = "discover_card", cardId = "nav_lighthouse", portId = "gothenburg", exploreSite = "auto_navigation_gothenburg_low", amount = 1, nation = "sweden", strand = "main", story = "사람을 기다리던 집들이 남긴 등불의 기록을 읽는다. 에리크는 같은 의자를 새로 만들기보다 오래 고칠 수 있는 의자를 만들고 싶어 한다.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_sweden_3" })
HAND["pr_sweden_4"] = { [==[사람을 기다리던 집들이 남긴 등불의 기록을 읽는다. 에리크는 같은 의자를 새로 만들기보다 오래 고칠 수 있는 의자를 만들고 싶어 한다.]==], [==[에리크는 오래된 못을 그대로 두었다. 새 의자에 첫 번째 흠집이 생기면 어느 손이 먼저 고쳐 줄지, 문 밖을 보며 웃었다.]==] }
table.insert(Q, { id = "pr_venice_1", name = "석호에 앉지 않는 새", summary = "서막 · 물이 기억한 높이 · 베네치아 석호 조사", kind = "discover_card", cardId = "zoo_lagoon_birds", portId = "venice", exploreSite = "venice_lagoon", amount = 1, nation = "venice", strand = "main", story = "마르코는 새들이 앉던 턱을 요즘은 건너뛴다고 한다. 석호를 관찰해 물이 오르내릴 때 새들이 쉬는 높이를 비교하자.", rewardCoins = 300, rewardFame = 8, rewardCareer = "adventure", rewardXp = 40 })
HAND["pr_venice_1"] = { [==[마르코는 새들이 앉던 턱을 요즘은 건너뛴다고 한다. 석호를 관찰해 물이 오르내릴 때 새들이 쉬는 높이를 비교하자.]==], [==[물에 잠기는 턱이 달라진 걸 확인하자, 마르코는 공방 주인이 날마다 벽에 작은 선을 그었던 일을 떠올린다.]==] }
table.insert(Q, { id = "pr_venice_2", name = "벽에 남은 눈금", summary = "서막 · 물이 기억한 높이 · 건축 답사 조사", kind = "discover_card", cardId = "arch_arsenal", portId = "venice", exploreSite = "auto_architecture_venice_low", amount = 1, nation = "venice", strand = "main", story = "오래된 건물 벽의 구조와 물자국을 살핀다. 공방 벽에 남은 표시가 누군가 지워야 할 낙서인지, 남겨야 할 기록인지 확인하자.", rewardCoins = 500, rewardFame = 12, rewardCareer = "adventure", rewardXp = 70, after = "pr_venice_1" })
HAND["pr_venice_2"] = { [==[오래된 건물 벽의 구조와 물자국을 살핀다. 공방 벽에 남은 표시가 누군가 지워야 할 낙서인지, 남겨야 할 기록인지 확인하자.]==], [==[마르코는 벽을 새로 칠하자는 말을 거뒀다. 모르던 사람도 어느 높이까지 물이 찼는지 알 수 있게 눈금을 다시 옮겼다.]==] }
table.insert(Q, { id = "pr_venice_3", name = "떠오르는 물컵", summary = "서막 · 물이 기억한 높이 · 실험 기록 조사", kind = "discover_card", cardId = "phy_buoyancy", portId = "venice", exploreSite = "auto_physics_venice_low", amount = 1, nation = "venice", strand = "main", story = "공방에서 쓰던 빈 물컵을 떠올린 마르코가 부력에 관한 기록을 펼친다. 물이 오르는 걸 멀리서도 알 수 있는 표식을 생각해 보자.", rewardCoins = 900, rewardFame = 20, rewardCareer = "adventure", rewardXp = 120, after = "pr_venice_2" })
HAND["pr_venice_3"] = { [==[공방에서 쓰던 빈 물컵을 떠올린 마르코가 부력에 관한 기록을 펼친다. 물이 오르는 걸 멀리서도 알 수 있는 표식을 생각해 보자.]==], [==[기록을 읽은 마르코는 혼자만 알아보는 눈금 대신, 골목에서 함께 지켜볼 수 있는 표시를 그렸다.]==] }
table.insert(Q, { id = "pr_venice_4", name = "문을 닫는 사람", summary = "서막 · 물이 기억한 높이 · 병원 기록 조사", kind = "discover_card", cardId = "med_plague_quarantine", portId = "venice", exploreSite = "auto_medicine_venice_low", amount = 1, nation = "venice", strand = "main", story = "공방 주인이 문 닫던 날을 마르코와 다시 떠올린다. 병원의 격리 기록에서 누구를 위해 문을 닫았는지 살피자.", rewardCoins = 1500, rewardFame = 35, rewardCareer = "adventure", rewardXp = 200, after = "pr_venice_3" })
HAND["pr_venice_4"] = { [==[공방 주인이 문 닫던 날을 마르코와 다시 떠올린다. 병원의 격리 기록에서 누구를 위해 문을 닫았는지 살피자.]==], [==[마르코는 새 컵을 사지 않았다. 매일 물을 바꾸던 이웃에게 고맙다고 말하고, 벽의 빈칸에는 다음 물자국을 남겨 두었다.]==] }

return { Quests = Q, Hand = HAND }
