--!nonstrict
-- Insert these two exact new defs before D.Quests.ById is built.
-- The first is standard server TurnIn (cheese sample consumed) -> Quest completion.
-- The second is starter_event ONLY fed by the verified kitchen guest receipt.
local Recipes = require(script.Parent.TavernRecipeCards)
local quests = {
	{ id="q_tavern_amsterdam_recipe", portId="amsterdam", kind="deliver", goodId="cheese", amount=1,
		name="주점 장부의 첫 줄", routeName="암스테르담 주방",
		summary="암스테르담 주점 주인에게 치즈 한 개를 건네고 조리법을 배운다.",
		story="아침 우유를 받은 주점 주인은 빈 메뉴판을 내민다. 손님에게 내놓을 수프의 바탕은 이 도시에서 흔히 구하는 치즈다. 교역소에서 치즈를 마련해 주방으로 가져오면, 주인은 오래 쓰던 조리 노트를 펼친다.",
		result="주점 주인은 치즈를 받아 한 칸 남은 조리 노트에 네 이름을 적는다. 이제 치즈 우유 수프의 조리법을 쓸 수 있다.",
		speaker="주점 주인", loreCardId="good_cheese", rewardCardId=Recipes.ByPort.amsterdam.cardId,
		rewardCoins=0,rewardFame=0,rewardXp=0 },
	{ id="q_tavern_amsterdam_first_order", portId="amsterdam", kind="starter_event", amount=1, storyAfter="q_tavern_amsterdam_recipe",
		name="처음 내놓는 한 그릇", routeName="암스테르담 주방",
		summary="배운 수프를 실제 재료로 조리해 손님에게 대접하고 주방 운영권을 확인한다.",
		story="주인이 저녁 손님의 주문을 네게 맡긴다. 빈 냄비를 올리는 것만으로는 안 된다. 네 화물에서 치즈와 우유를 꺼내 수프를 만들고, 기다리는 손님에게 한 그릇을 내어 주자.",
		result="손님은 빈 그릇을 돌려주고 다음에도 이 주방을 찾아오겠다고 한다. 주점 주인이 첫 운영권을 장부에 올려 주었다.",
		speaker="주점 주인", loreCardId="good_cheese", rewardCoins=0,rewardFame=0,rewardXp=0 },
}

-- Existing standard TurnIn + Claim complete each exact regional lesson.
-- These are game dishes using real cargo, not new goods, spirits or paid outlets.
local lessons = {
	{"london","런던 주점의 선창 냄비","fish","우유 생선 스튜","생선 한 개","zoo_flying_fish",
		"새벽 장사가 끝나자 주인은 선창에서 돌아온 손님들이 선반에 걸어 둔 젖은 외투를 거둔다. 차가운 손을 데울 냄비에 생선부터 마련해 달라고 한다."},
	{"lisbon","리스본 주점의 소금 손질","salt","올리브유 소금 생선","소금 한 개","min_rock_salt",
		"집집마다 생선을 손질하는 방법이 다르다며 주인은 먼저 빈 접시와 소금 그릇을 보여 준다. 교역소에서 소금을 마련해 오면 접시 한 장부터 배울 수 있다."},
	{"venice","베네치아 주점의 석호 냄비","olive_oil","석호 생선 국물","올리브유 한 개","bot_olive",
		"좁은 수로를 건너온 주인은 생선 냄비를 작은 불에 올린다. 기름을 아껴야 여러 손님이 돌아가며 한 그릇씩 먹을 수 있다며 네게 남은 병을 보여 준다."},
	{"istanbul","이스탄불 주점의 노란 쌀밥","saffron","사프란 쌀밥","사프란 한 개","bot_rice_paddy",
		"주인은 시장을 둘러본 여행자에게 밥 냄비의 색이 어떻게 나는지 묻는다. 사프란을 마련해 돌아오면 가게에서 쓰는 소박한 쌀밥을 함께 준비하자고 한다."},
	{"busan","부산 주점의 저녁 쌀죽","rice","생선 쌀죽","쌀 한 개","bot_rice_paddy",
		"바닷바람이 심한 저녁, 주인은 배에서 내린 사람들이 젓가락보다 숟가락을 먼저 찾는다고 말한다. 쌀을 마련하면 시장 생선을 곁들인 첫 그릇을 배울 차례다."},
	{"nagasaki","나가사키 주점의 손바닥 한 끼","rice","소금 생선 주먹밥","쌀 한 개","bot_rice_paddy",
		"길이 급한 손님은 자리에 앉는 대신 손에 들고 가는 한 끼를 부탁했다. 주인은 생선과 소금을 쓸 자리를 비워 두고, 처음에는 밥을 준비할 쌀부터 부탁한다."},
	{"rouen","루앙 주점의 포도주 냄비","wine","포도주 생선 냄비","포도주 한 개","good_wine",
		"센 강을 거슬러 온 뱃사람들이 젖은 모자를 턴다. 주인은 남은 포도주로 생선을 졸이는 집 맛을 알려 주겠다며 먼저 포도주 한 병을 부탁한다."},
	{"copenhagen","코펜하겐 주점의 소금 청어","salt","소금 절인 청어","소금 한 개","good_herring",
		"해협을 건너온 바람에 손이 곱은 손님들이 들어온다. 주인은 겨울을 나는 소금 청어를 불려 익히는 법을 보여 주겠다며 소금 한 자루부터 가져오라고 한다."},
	{"gothenburg","예테보리 주점의 소금 절임","fish","소금 절인 생선","생선 한 개","zoo_cod",
		"겨울을 나려면 생선을 오래 두어야 한다고 주인이 말한다. 소금으로 재우는 북쪽 방식을 배우려면 먼저 싱싱한 생선 한 마리가 필요하다."},
	{"zanzibar","잔지바르 주점의 생선 쌀밥","rice","생선 쌀밥","쌀 한 개","bot_rice_paddy",
		"계절풍을 기다리는 선원들이 주점에 모였다. 주인은 바다에서 갓 잡은 생선을 쌀밥에 곁들이는 것이 이 해안의 맛이라며 쌀 한 자루부터 부탁한다."},
	{"calicut","캘리컷 주점의 후추 생선","pepper","후추 생선 커리","후추 한 개","good_pepper",
		"후추 자루를 내려놓은 상인들이 매운 냄비를 찾는다. 주인은 갓 딴 후추로 생선을 끓이는 법을 알려 주겠다며 후추 한 줌을 가져오라고 한다."},
	{"veracruz","베라크루스 주점의 타말","cocoa","옥수수 타말과 카카오 음료","카카오 한 개","am_cacao_pod",
		"부두 일꾼들이 손에 들고 먹을 한 끼를 찾는다. 주인은 잎에 싸서 찐 옥수수 타말에 카카오 음료를 곁들이는 이 땅의 맛을 보여 주겠다며 카카오 한 꼬투리를 부탁한다."},
	{"canton","광저우 주점의 생선 찜","tea","생선 찜과 쌀밥","차 한 개","good_tea",
		"강가 주점의 주인은 생선 찜과 쌀밥에는 진한 차가 어울린다고 말한다. 먼저 손님에게 낼 차 한 봉지를 구해 오라고 한다."},
	{"seville","세비야 주점의 포도주 올리브 생선","wine","올리브 포도주 생선","포도주 한 개","good_wine",
		"과달키비르 강을 오가는 사람들로 주점이 붐빈다. 주인은 올리브유와 포도주로 생선을 굽는 집 맛을 알려 주겠다며 포도주 한 병부터 부탁한다."},
}
for _, row in ipairs(lessons) do
	local port,title,good,dish,sample,lore,story=table.unpack(row)
	table.insert(quests,{id="q_tavern_"..port.."_recipe",portId=port,kind="deliver",goodId=good,amount=1,
		name=title,routeName=title,summary=sample.."를 실제 주점에 건네고 "..dish.." 조리법을 배운다.",
		story=story,result="표본을 받은 주인이 "..dish.." 조리법을 보여 주었다. 이제 이 주점에서 보유 화물을 써 첫 한 그릇을 준비할 수 있다.",
		speaker="주점 주인",loreCardId=lore,rewardCardId=Recipes.ByPort[port].cardId,rewardCoins=0,rewardFame=0,rewardXp=0})
end
return quests
