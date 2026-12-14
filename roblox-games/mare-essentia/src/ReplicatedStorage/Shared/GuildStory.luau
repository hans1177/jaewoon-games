--!strict
-- 리스본 상인 길드의 창작 이야기. 기존 시설, 현장, 정식 운송 계약만 사용한다.
local Port = "lisbon"
local Key = "discovery:local_lisbon_guild"
local FieldQuest = "q_side_lisbon_guild_1"
local ContractQuest = "q_side_lisbon_guild_2"
local CloseQuest = "q_side_lisbon_guild_3"
local Site = "auto_relic_lisbon_low"
local Card = "relic_ship_log"
local ArcName = "빈칸으로 남은 이름"

return {
	Port = Port, Key = Key, FieldQuest = FieldQuest, ContractQuest = ContractQuest, CloseQuest = CloseQuest,
	ArcName = ArcName,
	Lead = {
		facility = "guild", port = Port, quest = FieldQuest, journal = Key, category = "history",
		site = Site, card = Card, title = "리스본 길드 · " .. ArcName,
		line = "장부의 출항란에는 화물이 올랐는데, 건너편에는 받은 사람 이름이 없어요. 리스본 유물 조사에서 원래 선박 일지의 두 칸을 대조해 주세요.",
	},
	Quests = {
		{
			id = FieldQuest, name = "두 장부의 빈칸", kind = "discover_card", portId = Port,
			facilityGiver = "guild", exploreSite = Site, cardId = Card, amount = 1, difficulty = 1,
			strand = "history", routeName = ArcName, leadSource = "리스본 상인 길드",
			summary = "리스본 유물 조사에서 선박 일지 확인",
			speaker = "길드 서기", speakerRole = "리스본 상인 길드",
			story = "출항을 적은 장부와 물품을 받은 장부 사이에서 하역인의 이름이 빠졌다. 원래 선박 일지를 찾아 각 장부가 무엇을 기록했는지 대조하자.",
			result = "선박 일지에는 배에 실은 때와 건너편에서 인수한 때가 나뉘어 있었다. 빈 인수란을 분실의 증거로 삼을 수 없었다.",
			rewardCoins = 0, rewardFame = 0, rewardXp = 0,
		},
		{
			id = ContractQuest, name = "두 곳에서 적은 이름", kind = "guild_contract", portId = Port,
			facilityGiver = "guild", storyAfter = FieldQuest, amount = 1, difficulty = 2,
			strand = "history", routeName = ArcName, leadSource = "리스본 상인 길드",
			summary = "리스본 길드에서 새 운송 계약을 맺고 기한 내 납품한 뒤 리스본에 보고",
			speaker = "길드 서기", speakerRole = "리스본 상인 길드",
			story = "두 장부가 한 거래를 제대로 기록할 수 있는지 확인하려 한다. 리스본 길드에서 새 정식 계약을 맺고 지정된 곳에 납품하자.",
			result = "리스본에서 만든 출발 기록과 실제 목적지에서 발행한 납품 기록을 함께 확인했다. 떠난 화물과 도착한 화물의 이름이 처음으로 한 문서에 나란히 남았다.",
			loreCardId = Card, rewardCoins = 0, rewardFame = 0, rewardXp = 0,
		},
		{
			id = CloseQuest, name = "빗물에 젖지 않는 자리", kind = "deliver", portId = Port,
			facilityGiver = "guild", goodId = "timber", storyAfter = ContractQuest, amount = 1, difficulty = 2,
			strand = "history", routeName = ArcName, leadSource = "리스본 상인 길드",
			summary = "리스본 상인 길드에 장부 받침 수리용 목재 1개 납품",
			speaker = "길드 서기", speakerRole = "리스본 상인 길드",
			story = "기록을 정리할 낮은 탁자 위로 여전히 빗물이 떨어진다. 장부를 제때 펼쳐 놓을 수 있도록 수리에 쓸 목재를 한 개 가져오자.",
			result = "길드 서기는 목재를 인수하고 탁자를 수리할 장인에게 넘겼다. 장부에는 짐을 나른 사람과 받은 사람을 함께 적을 두 칸이 남았다.",
			loreCardId = Card, rewardCoins = 0, rewardFame = 0, rewardXp = 0,
		},
	},
}
