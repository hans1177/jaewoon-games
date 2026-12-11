--!nonstrict
-- Read-only cabin scenes. Only currently embarked companions speak.
local Cabin = {}
local VOICE = {
 h_england = { "웃음거리라도 제 이름으로 남길래요. 이번 일지엔 틀린 날도 넣어 주세요.", "그 기록을 읽을 때 제 이름보다, 우리가 무엇을 보았는지 먼저 물어봐 주세요.", "기록에서 지워진 사람도 우리가 읽을 수 있게요." },
 h_netherlands = { "장부에는 늦었다는 한 줄이면 충분하오. 돈을 받는 사람에게는 그렇지.", "내 판단으로 고른 거래였소. 결과가 나쁘다고 남의 서명으로 바꾸진 않겠소.", "그럼 거래 날짜 옆에 누가 기다렸는지도 쓰겠소." },
 h_france = { "가문 깃발에 이름은 하나인데, 창고엔 밥을 기다리는 이름이 스물이었어요.", "선장, 다음 주문에는 우리 집 문장보다 짐을 내린 사람 이름을 먼저 적어 주세요.", "이번엔 사람을 남겨 둔 채로 명예만 챙기진 않을래요." },
 h_ottoman = { "어머니는 저울이 잠잠해질 때까지 기다렸어요. 저는 단골이 사라질까 봐 늘 먼저 손을 댔고요.", "선장, 오늘은 손님이 보는 앞에서 무게를 달고 싶어요.", "저울이 너무 빨리 멈추면 먼저 손을 의심해야죠." },
 h_swahili = { "스승은 바람에 고향 이름을 붙였소. 바람은 그 이름을 모르는 부두에도 불더군.", "선장, 내가 아는 바람 이름 옆에 오늘 들은 이름도 써도 되겠소?", "길이 틀렸다는 말이 아니오. 그 길이 전부는 아니었다는 말이지." },
 h_malabar = { "상인은 자루를 셌고, 어머니는 그 자루를 채우는 데 걸린 계절을 셌네.", "선장, 값은 네가 적게. 그 아래 농가 이름은 내가 쓰겠네.", "이름을 남겨야 다음 해에 다시 값을 물을 수 있지." },
 h_japan = { "집에서는 모르는 잎을 예전 책에서 가장 닮은 그림에 붙였어요. 그렇게 하면 모르는 게 하나도 없었죠.", "선장, 제 책 한 칸을 비워 둬도 괜찮을까요?", "그 빈칸을 아끼고 싶어요. 다음에 질문할 자리니까요." },
 h_new_spain = { "세비야 장부에서는 은이 어디서 왔는지 보이는데, 누가 캐냈는지는 보이지 않소.", "선장, 숫자 옆에 마을 이름도 같이 적어 주시오.", "모두 갚았다고 쓰진 맙시다. 아직 그 누구도 그렇게 말하지 않았소." },
 h_portugal = { "누가 쓴 ‘늦음’이라는 한 줄을 읽고 우리 집은 몇 해를 기다렸어요.", "선장, 아버지 일지의 빈 장과 내 일지의 첫 장을 같은 종이로 치면 안 돼요.", "돌아오지 않았다고, 돌아오지 않으려고 떠났다고 쓸 순 없어요." },
}
function Cabin.scene(crew)
	local cast, seen = {}, {}
	for _, c in crew or {} do
		if c.joined and type(c.id) == "string" and not seen[c.id] and VOICE[c.id] and type(c.name) == "string" then
			seen[c.id] = true
			table.insert(cast, c)
		end
	end
	local a, b = cast[1], cast[2]
	if not a then return nil end
	local lines = { { name = a.name, text = if b then VOICE[a.id][1] else VOICE[a.id][2] } }
	if b then
		table.insert(lines, { name = b.name, text = VOICE[b.id][3] })
		table.insert(lines, { name = a.name, text = "선장이라면 이 줄을 어떻게 남기겠어요?" })
	end
	return { lines = lines, answers = {
		{ text = "본 것부터 쓴다", line = "먼저 본 것만 쓰자. 나머지는 우리가 다시 묻자.", reply = "그럼 모르는 건 모른다고 남겨 둘게요." },
		{ text = "기다린 사람도 쓴다", line = "누가 기다렸는지부터 쓰자. 바다에 있었던 배만 이야기는 아니니까.", reply = "그 사람 이름부터 적을게요. 급히 지우지 않도록." },
	}, respondent = (b or a).name }
end
return Cabin
