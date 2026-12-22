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
	{"rouen","루앙 주점의 사과 우유 수프","apple","사과 우유 수프","사과 한 개","bot_apple",
		"과수원 일꾼이 빈 바구니를 내려놓는다. 오늘 거둔 사과를 나누어 냄비의 첫 몫을 준비하자."},
	{"copenhagen","코펜하겐 주점의 소금 생선 국물","fish","소금 생선 국물","생선 한 개","min_rock_salt",
		"젖은 외투를 걸어 둔 사공이 생선 국물 한 그릇을 주문했다. 어군에서 확보한 몫을 직접 가져가자."},
	{"gothenburg","예테보리 주점의 치즈 생선 스튜","fish","치즈 생선 스튜","생선 한 개","good_cheese",
		"목재를 내려놓은 일꾼들이 저녁 식탁을 기다린다. 직접 거둔 생선에 치즈를 곁들이는 법을 배우자."},
	{"stockholm","스톡홀름 주점의 군도 소금 생선국","fish","군도 소금 생선국","생선 한 개","zoo_flying_fish",
		"섬 사이에서 돌아온 나무꾼이 그릇을 내민다. 차가운 바람을 맞은 저녁에 생선을 익혀 내기로 한다."},
	{"zanzibar","잔지바르 주점의 정향 생선밥","cloves","정향 생선밥","정향 한 개","bot_clove_tree",
		"정향을 손질하던 주마가 빈 밥그릇을 보인다. 향은 적게, 배부를 밥과 생선은 넉넉히 준비해 보자."},
	{"calicut","캘리컷 주점의 후추 생선밥","pepper","후추 생선밥","후추 한 개","bot_pepper_vine",
		"후추 자루를 옮기던 쿠티가 식탁에 들른다. 맵기만 한 그릇이 아니라 밥과 생선의 맛도 살려 보자."},
	{"veracruz","베라크루스 주점의 카카오 단맛 음료","cocoa","카카오 단맛 음료","카카오 한 개","good_cocoa",
		"카카오를 감정하던 상인이 쓴맛과 단맛을 비교해 보자고 한다. 재료를 쓰고 실제 손님에게 음료를 내 보자."},
	{"havana","아바나 주점의 선창의 소금 생선구이","fish","선창의 소금 생선구이","생선 한 개","min_rock_salt",
		"부두에서 돌아온 사공이 작은 접시를 기다린다. 직접 얻은 생선을 익혀 손님에게 대접해 보자."},
	{"canton","광저우 주점의 차 향 생선국","tea","차 향 생선국","차 한 개","bot_tea_plant",
		"차 자루가 도착한 날이다. 차를 마시고 배를 채울 작은 생선 그릇도 함께 마련해 보자."},
	{"seville","세비야 주점의 후추 올리브유 생선","pepper","후추 올리브유 생선","후추 한 개","bot_olive",
		"강에서 돌아온 짐꾼의 빈 접시가 보인다. 후추의 향을 남겨 두고 직접 확보한 생선을 익혀 내기로 한다."},
	{"osaka","오사카 주점의 생선 쌀국","rice","생선 쌀국","쌀 한 개","bot_rice_paddy",
		"쌀 시장의 겐지가 밥그릇을 내민다. 배에서 가져온 생선과 쌀을 직접 넣어 뜨겁게 익혀 보자."},
	{"cadiz","카디스 주점의 수확 식탁","orange","오렌지 시럽 절임","오렌지 한 개","bot_orange","과수원 일꾼이 익은 오렌지 바구니를 내린다. 설탕을 조금 아껴 선창 손님과 나눌 첫 절임을 만들어 보자."},
	{"marseille","마르세유 주점의 수확 식탁","orange","오렌지 올리브유 생선","오렌지 한 개","bot_orange","과수원과 바다를 오가는 손님이 오늘 거둔 열매와 생선을 한 접시에 놓아 달라고 한다."},
	{"genoa","제노바 주점의 수확 식탁","orange","오렌지 올리브유 접시","오렌지 한 개","bot_orange","리구리아 정원의 일꾼이 열매를 내민다. 올리브유를 곁들인 간단한 접시를 함께 준비하자."},
	{"mombasa","몸바사 주점의 수확 식탁","coconut","코코넛 생선밥","코코넛 한 개","bot_coconut","부두의 사공이 코코넛을 내려놓고 밥과 생선을 함께 먹을 그릇을 부탁한다."},
	{"edo","에도 주점의 수확 식탁","rice","쌀 생선 덮밥","쌀 한 개","bot_rice_paddy","논두렁에서 돌아온 일꾼이 밥그릇을 내민다. 익힌 쌀과 생선을 함께 내자."},
	{"incheon","인천 주점의 수확 식탁","rice","쌀 생선죽","쌀 한 개","bot_rice_paddy","부두에서 젖은 손을 털던 일꾼이 따뜻한 한 그릇을 청한다."},
	{"cochin","코친 주점의 수확 식탁","rice","후추 코코넛밥","쌀 한 개","bot_rice_paddy","수로 옆 논에서 돌아온 일꾼이 밥을 부탁한다. 후추와 코코넛으로 향을 살려 주자."},
	{"charleston","찰스턴 주점의 수확 식탁","rice","쌀 생선 스튜","쌀 한 개","bot_rice_paddy","벼를 거두고 선창에 들른 일꾼이 저녁 식탁을 기다린다."},
}
for _, row in ipairs(lessons) do
	local port,title,good,dish,sample,lore,story=table.unpack(row)
	table.insert(quests,{id="q_tavern_"..port.."_recipe",portId=port,kind="deliver",goodId=good,amount=1,
		name=title,routeName=title,summary=sample.."를 실제 주점에 건네고 "..dish.." 조리법을 배운다.",
		story=story,result="표본을 받은 주인이 "..dish.." 조리법을 보여 주었다. 이제 이 주점에서 보유 화물을 써 첫 한 그릇을 준비할 수 있다.",
		speaker="주점 주인",loreCardId=lore,rewardCardId=Recipes.ByPort[port].cardId,rewardCoins=0,rewardFame=0,rewardXp=0})
	table.insert(quests,{id="q_tavern_"..port.."_first_order",portId=port,kind="starter_event",amount=1,storyAfter="q_tavern_"..port.."_recipe",
		name=title.."의 첫 손님",routeName=title,summary="보유한 화물로 "..dish.."을 직접 조리해서 첫 손님에게 대접하세요.",
		story="주점의 빈 그릇이 기다리고 있어요. 재료를 써서 요리를 완성하고, 이 항구의 첫 손님에게 직접 내야 해요.",
		result="손님에게 실제 요리를 대접했어요. 이제 현지 식당 운영권 의뢰를 마칠 수 있어요.",speaker="주점 주인",loreCardId=lore,rewardCoins=0,rewardFame=0,rewardXp=0})
end
return quests
