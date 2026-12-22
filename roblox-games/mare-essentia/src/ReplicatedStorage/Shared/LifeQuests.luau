--!strict
-- [생활 콘텐츠 퀘스트 2026-12-23] 직접 사냥·잡기·수확·제작해야 진행되는 이야기 줄기.
-- 각 줄기는 "문제 → 원인 → 직접 한 일 → 결과"가 이어지게 쓴다. 산 물건은 진행으로 치지 않는다(LifeLog).
-- goodId 를 비우면 그 종류의 직접 활동 전체를 센다.
local Q = {}

Q.Quests = {
	-- 조업: 베르겐 — 늦은 대구 떼와 빈 저장고
	{ id = "q_life_bergen_cod_1", loreCardId = "zoo_cod", name = "늦게 온 대구 떼", routeName = "겨울 저장고", speaker = "잉그리드", kind = "catch", portId = "bergen", amount = 6,
		summary = "베르겐 앞바다에서 직접 물고기 6마리를 잡는다(시장에서 산 생선은 세지 않는다).",
		problem = "올해 대구 떼가 늦게 와서 마을 저장고가 비어 간다.", cause = "낡은 그물과 일손 부족으로 어선 절반이 바다에 나가지 못했다.",
		story = "잉그리드가 빈 염장통을 두드린다. \"그물 한 번 던져 줄 사람만 있으면 돼. 첫 무리가 지나가기 전에.\"",
		result = "직접 잡은 생선이 부두에 올라오자 선창 사람들이 모였다. 하지만 이대로는 겨울까지 버티지 못한다.",
		rewardCoins = 300, rewardFame = 6, rewardCareer = "trade", rewardXp = 60 },
	{ id = "q_life_bergen_cod_2", loreCardId = "zoo_herring", name = "소금과 바람의 시간", routeName = "겨울 저장고", speaker = "잉그리드", kind = "craft", portId = "bergen", amount = 3, storyAfter = "q_life_bergen_cod_1",
		summary = "공방에서 물건을 직접 3번 가공해 오래 두고 먹을 몫을 만든다.",
		problem = "갓 잡은 생선은 며칠이면 상한다.", cause = "염장과 건조를 해야 겨울을 난다.",
		story = "\"말리고 소금에 절이면 봄까지 간다.\" 잉그리드가 공방 문을 열어 준다.",
		result = "가공한 몫이 저장고 선반을 채웠다. 베르겐 사람들은 이번 겨울 대구 걱정을 덜었다.",
		rewardCoins = 500, rewardFame = 10, rewardCareer = "trade", rewardXp = 90 },

	-- 사냥: 오슬로 — 목장을 덮치는 늑대
	{ id = "q_life_oslo_wolves_1", loreCardId = "zoo_elk", name = "울타리 너머 발자국", routeName = "목장의 밤", speaker = "하랄", kind = "hunt", portId = "oslo", amount = 3,
		summary = "오슬로 근교 사냥터에서 직접 사냥해 재료 3개를 얻는다.",
		problem = "밤마다 목장 울타리가 부서지고 양이 줄어든다.", cause = "혹독한 겨울로 산의 먹이가 줄어 늑대가 마을 가까이 내려왔다.",
		story = "하랄이 눈 위 발자국을 가리킨다. \"한두 마리가 아니야. 사냥꾼이 숲을 지켜 줘야 해.\"",
		result = "사냥터에서 무리가 물러났다. 목장 주인들이 처음으로 밤새 잠을 잤다.",
		rewardCoins = 350, rewardFame = 8, rewardCareer = "adventure", rewardXp = 70 },
	{ id = "q_life_oslo_wolves_2", loreCardId = "clothing_wool_cloak", name = "가죽으로 지은 겨울", routeName = "목장의 밤", speaker = "하랄", kind = "craft", portId = "oslo", amount = 2, storyAfter = "q_life_oslo_wolves_1",
		summary = "사냥 재료를 공방에서 직접 2번 가공한다.",
		problem = "양을 잃은 집은 겨울옷을 만들 털이 모자라다.", cause = "사냥으로 얻은 가죽과 털을 쓸모 있게 바꿔야 한다.",
		story = "\"버릴 것 하나 없어. 가죽은 장화가 되고 털은 외투가 되지.\"",
		result = "가공한 가죽과 털이 마을에 돌았다. 늑대에게 잃은 몫을 조금이나마 되찾았다.",
		rewardCoins = 450, rewardFame = 10, rewardCareer = "trade", rewardXp = 80 },

	-- 농사: 세비야 — 흉년 소문
	{ id = "q_life_seville_harvest_1", loreCardId = "arch_windmill", name = "흉년이라는 소문", routeName = "빵값의 계절", speaker = "카르멘", kind = "harvest", portId = "seville", amount = 2,
		summary = "세비야 근교 농장에서 직접 작물을 2번 수확한다.",
		problem = "흉년이 든다는 소문에 빵값이 하루가 다르게 오른다.", cause = "가뭄 걱정에 농가가 씨를 덜 뿌렸고, 상인들은 곡식을 쌓아 두었다.",
		story = "카르멘이 빈 빵 바구니를 보인다. \"소문이 정말인지 밭에서 확인해 보면 돼.\"",
		result = "직접 거둔 곡식이 시장에 나오자 소문은 반쯤 거짓이었음이 드러났다.",
		rewardCoins = 300, rewardFame = 6, rewardCareer = "trade", rewardXp = 60 },
	{ id = "q_life_seville_harvest_2", loreCardId = "industry_watermill", name = "밀가루 한 포대의 무게", routeName = "빵값의 계절", speaker = "카르멘", kind = "craft", portId = "seville", amount = 2, storyAfter = "q_life_seville_harvest_1",
		summary = "수확물을 공방에서 직접 2번 가공해 시장에 내놓을 몫을 만든다.",
		problem = "곡식이 있어도 방앗간이 멈추면 빵이 안 나온다.", cause = "방앗간 주인이 값이 더 오를 때까지 기다리고 있었다.",
		story = "\"우리가 먼저 빻아서 내놓으면, 쌓아 둔 사람들도 내놓을 수밖에 없지.\"",
		result = "가공한 몫이 풀리자 빵값이 내려갔다. 소문을 퍼뜨린 상인들의 창고 문도 열렸다.",
		rewardCoins = 500, rewardFame = 12, rewardCareer = "trade", rewardXp = 90 },
}

return Q
