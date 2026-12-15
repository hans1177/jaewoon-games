--!nonstrict
-- Insert these two exact new defs before D.Quests.ById is built.
-- The first is standard server TurnIn (cheese sample consumed) -> Quest completion.
-- The second is starter_event ONLY fed by the verified kitchen guest receipt.
return {
	{ id="q_tavern_amsterdam_recipe", portId="amsterdam", kind="deliver", goodId="cheese", amount=1,
		name="주점 장부의 첫 줄", routeName="암스테르담 주방",
		summary="암스테르담 주점 주인에게 치즈 한 개를 건네고 조리법을 배운다.",
		story="아침 우유를 받은 주점 주인은 빈 메뉴판을 내민다. 손님에게 내놓을 수프의 바탕은 이 도시에서 흔히 구하는 치즈다. 교역소에서 치즈를 마련해 주방으로 가져오면, 주인은 오래 쓰던 조리 노트를 펼친다.",
		result="주점 주인은 치즈를 받아 한 칸 남은 조리 노트에 네 이름을 적는다. 이제 치즈 우유 수프의 조리법을 쓸 수 있다.",
		speaker="주점 주인", loreCardId="good_cheese", rewardCoins=0,rewardFame=0,rewardXp=0 },
	{ id="q_tavern_amsterdam_first_order", portId="amsterdam", kind="starter_event", amount=1, storyAfter="q_tavern_amsterdam_recipe",
		name="처음 내놓는 한 그릇", routeName="암스테르담 주방",
		summary="배운 수프를 실제 재료로 조리해 손님에게 대접하고 주방 운영권을 확인한다.",
		story="주인이 저녁 손님의 주문을 네게 맡긴다. 빈 냄비를 올리는 것만으로는 안 된다. 네 화물에서 치즈와 우유를 꺼내 수프를 만들고, 기다리는 손님에게 한 그릇을 내어 주자.",
		result="손님은 빈 그릇을 돌려주고 다음에도 이 주방을 찾아오겠다고 한다. 주점 주인이 첫 운영권을 장부에 올려 주었다.",
		speaker="주점 주인", loreCardId="good_cheese", rewardCoins=0,rewardFame=0,rewardXp=0 },
}
