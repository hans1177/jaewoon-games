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
}
for _, row in ipairs(lessons) do
	local port,title,good,dish,sample,lore,story=table.unpack(row)
	table.insert(quests,{id="q_tavern_"..port.."_recipe",portId=port,kind="deliver",goodId=good,amount=1,
		name=title,routeName=title,summary=sample.."를 실제 주점에 건네고 "..dish.." 조리법을 배운다.",
		story=story,result="표본을 받은 주인이 "..dish.." 조리법을 보여 주었다. 이제 이 주점에서 보유 화물을 써 첫 한 그릇을 준비할 수 있다.",
		speaker="주점 주인",loreCardId=lore,rewardCardId=Recipes.ByPort[port].cardId,rewardCoins=0,rewardFame=0,rewardXp=0})
end
return quests
