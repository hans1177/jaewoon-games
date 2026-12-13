--!strict
-- Standalone regional stories. Person, dialogue and conflicts are original game fiction.
-- Neither a scene opening nor reading the ledger buys, activates or grants a card.
-- Both rewards are native battle definitions; the shared earned/locked reward path owns payout.
-- These are gameplay stages, not two-part asset keys.
local CARGO = "Cargo"
local GROUND = "Ground"
local VOYAGE = "Voyage"
return {
	{
		key = "southeast_asia_vietnam_hoi_an_porcelain",
		region = "southeast_asia",
		name = "베트남 · 등불 아래 빈 이름",
		openingArt = "CardArt/event_merchant_hoi_an",
		port = "hoi_an",
		relay = "hoi_an",
		groundPort = "hoi_an",
		finishPort = "hoi_an",
		good = "porcelain",
		qty = 2,
		site = "hoi_an_lanterns",
		observation = "relic_lacquer_box",
		leader = "tranhungdao", -- Valid roster metadata; this route has no duel or leader scene.
		reward = "sa_11",
		steps = { CARGO, GROUND },
		difficulty = 2,
		summary = "호이안에 도자기 2개를 인계하고 옛 거리에서 칠기 상자 기록을 확인한다.",
		opening = "호이안의 등불 장인 란은 수리비 대신 그릇 두 점을 맡았다. 도매상은 자기 이름을 먼저 쓰라며 인수증을 밀었다. 뒷골목에서 그릇을 포장한 집들의 이름은 어디에도 없었다.",
		Cargo = "도자기 두 점을 호이안에 인계했다. 란은 인수증에 받는 사람은 적었지만, 포장한 집의 칸은 그대로 비워 두었다.",
		Ground = "옛 거리에서 확인한 칠기 상자 기록을 인수증 곁에 놓았다. 란은 상자 바닥에 남은 두 공방의 표지를 알아보고 빈칸에 이름을 적기 시작했다.",
		ending = "란은 그릇을 사 간 상인의 이름을 지우지 않았다. 그 아래에 포장한 집의 이름도 적었다. 이튿날 새 인수증이 등불 아래 매달렸고, 두 집은 처음으로 자기 몫의 품삯을 확인했다.",
	},
	{
		key = "southeast_asia_siam_barge",
		region = "southeast_asia",
		name = "시암 · 쌀 세 자루의 자리",
		openingArt = "CardArt/event_chart_southeast_asia",
		port = "bangkok",
		relay = "malacca",
		groundPort = "bangkok",
		finishPort = "malacca",
		good = "rice",
		qty = 3,
		site = "bangkok_temples",
		observation = "site_ayutthaya",
		leader = "rajaraja", -- Valid roster metadata; this route has no duel or leader scene.
		reward = "sa_08",
		steps = { GROUND, VOYAGE, CARGO },
		difficulty = 2,
		summary = "방콕 사원에서 아유타야 관련 기록을 확인한 뒤 말라카로 항해해 쌀 3개를 납품한다.",
		opening = "시암의 사공 말리에게는 선창 하나와 운송 장부 한 권이 있었다. 큰 상단은 돈을 더 얹을 테니 쌀부터 자기 창고에 내리라고 했다. 말리가 먼저 약속한 곳은 장부 맨 아래에 적힌 작은 공동 창고였다.",
		Ground = "방콕 사원에서 확인한 아유타야 기록을 덮고 말리는 자기 선창으로 돌아왔다. 큰 창고가 보낸 인수표 대신, 하역할 곳과 맡긴 사람을 자루마다 다시 적었다.",
		Voyage = "방콕에서 떠난 배가 말라카에 닿았다. 말리는 선창을 열기 전에 공동 창고 몫에 매어 둔 끈부터 확인했다.",
		Cargo = "말라카에서 쌀 세 자루가 인계됐다. 공동 창고의 관리인이 인수증에 먼저 도장을 눌렀다.",
		ending = "말리는 빈 선창에서 바닥이 평평한 바지선의 적재도를 한 장 베껴 주었다. 그림 아래에는 다음 항차에도 지울 수 없는 한 줄을 덧붙였다. ‘누가 값을 더 얹었느냐가 아니라, 누구에게 먼저 약속했느냐.’",
	},
}
