--!strict
-- Optional surface samples. This service never grants a card, cargo, coins or XP.
local size = 3
type Deposit = {
	port: string, site: string, card: string, assetName: string, assetId: number,
	title: string, sample: string, rumor: string, taps: number, target: number, maxBoards: number,
}
local deposits: {[string]: Deposit} = {
	stockholm_mine = {
		port = "stockholm", site = "stockholm_mine", card = "min_swedish_iron",
		assetName = "field_stockholm_mine", assetId = 110244651070225,
		title = "철광 표본 발굴", sample = "철광석",
		rumor = "광산에서 돌아온 짐꾼이 붉은 띠가 밴 돌을 내려놓았다. 먼저 스톡홀름 철광에 가서 그 층의 기록을 확인해 보자.",
		taps = 5, target = 2, maxBoards = 2,
	},
}
local byPort: {[string]: Deposit} = {}
for _, deposit in deposits do byPort[deposit.port] = deposit end

type Board = {
	id: string, expires: number, status: string,
	revealed: {[number]: boolean}, ore: {[number]: boolean}, hits: number, remaining: number,
}
type Visit = {campaign: string, day: number, used: number, board: Board?}
type Context = {
	now: (() -> number)?, mineralSiteReady: ((string, number) -> boolean)?,
	mineralRoundId: (() -> string)?, mineralIndex: ((number) -> number)?,
}

local function mark(deposit: Deposit, part: string): string
	return "mineral:" .. deposit.site .. ":" .. part
end
local function neighbors(a: number, b: number): boolean
	return a ~= b and math.abs((a - 1) % size - (b - 1) % size) <= 1
		and math.abs(math.floor((a - 1) / size) - math.floor((b - 1) / size)) <= 1
end
local function tileNumber(i: any): boolean
	return type(i) == "number" and i >= 1 and i <= size * size and i == math.floor(i)
end
local function validToken(value: any): boolean
	return type(value) == "string" and #value == 36 and string.match(value, "^[%x%-]+$") ~= nil
end
local function exactPayload(p: any): boolean
	if type(p) ~= "table" then return false end
	if p.verb ~= "hear" and p.verb ~= "enter" and p.verb ~= "dig" and p.verb ~= "pause" then return false end
	if type(p.site) ~= "string" or #p.site > 40 then return false end
	local usesRound = p.verb == "dig" or p.verb == "pause"
	if usesRound and not validToken(p.id) then return false end
	if p.verb == "dig" and not tileNumber(p.tile) then return false end
	for key in p do
		if key ~= "verb" and key ~= "site" and not (usesRound and key == "id")
			and not (p.verb == "dig" and key == "tile") then return false end
	end
	return true
end

return function(D: any, S: any)
	local visits: {[any]: Visit} = setmetatable({}, {__mode = "k"})

	local function profile(state: any): (Deposit?, any)
		local deposit = byPort[state.portId]
		if not deposit or D.AssetIds["Terrain/" .. deposit.assetName] ~= deposit.assetId then return nil, nil end
		local card = D.Cards.ById[deposit.card]
		if not card or card.field ~= "Mineral" then return nil, nil end
		for _, site in D.Sites.Sites do
			if site.id == deposit.site and site.portId == deposit.port and table.find(site.pool, deposit.card) then
				return deposit, site
			end
		end
		return nil, nil
	end
	local function found(state: any, d: Deposit): boolean
		local origin = state.cardOrigins and state.cardOrigins[d.card]
		return state.discovered[d.card] == true and type(origin) == "table"
			and origin.method == "explore" and origin.portId == d.port and origin.siteId == d.site
			and type(origin.day) == "number" and origin.day >= 0 and origin.day <= state.day
	end
	local function nativeReady(ctx: Context, d: Deposit): boolean
		return ctx.mineralSiteReady ~= nil and ctx.mineralSiteReady(d.assetName, d.assetId) == true
	end
	local function unavailable(state: any): boolean
		return not not (state.pendingBattle or (state.lastBattle and state.lastBattle.pending == true))
	end
	local function current(state: any): Visit?
		local v = visits[state]
		return if v and v.campaign == state.campaignId and v.day == state.day then v else nil
	end
	local function live(v: Visit?, now: number): Board?
		local b = v and v.board
		return if b and now < b.expires then b else nil
	end
	local function projection(b: Board, target: number): {[string]: any}
		local tiles: {{[string]: any}} = {}
		for i = 1, size * size do
			if not b.revealed[i] then
				tiles[i] = { status = "covered" }
			elseif b.ore[i] then
				tiles[i] = { status = "sample" }
			else
				local count = 0
				for j in b.ore do if neighbors(i, j) then count += 1 end end
				tiles[i] = { status = "hint", nearby = count }
			end
		end
		return { id = b.id, remaining = b.remaining, found = b.hits, target = target, tiles = tiles }
	end

	local A = {}
	-- Same canonical records, readable from the Journal after leaving the harbor.
	function A.episodeEvidence(state: any): {[string]: boolean}?
		local d = deposits.stockholm_mine
		if not validToken(state.campaignId) or not profile({portId=d.port}) then return nil end
		local heard = state.storySeen[mark(d,"lead")] == true
		local surveyed = found(state,d)
		return {rumor=heard,survey=heard and surveyed,sample=heard and surveyed and state.storySeen[mark(d,"sample")] == true,
			otherOrigin=state.discovered[d.card] == true and not surveyed}
	end
	function A.view(state: any, ctx: Context): {[string]: any}?
		if not validToken(state.campaignId) or ctx.now == nil then return nil end
		local d = profile(state)
		if not d then return nil end
		local heard = state.storySeen[mark(d, "lead")] == true
		local surveyed = found(state, d)
		local won = state.storySeen[mark(d, "sample")] == true and surveyed
		local native = nativeReady(ctx, d)
		local v = current(state)
		local b = live(v, ctx.now())
		local retries = math.max(0, d.maxBoards - (v and v.used or 0))
		local phase = if not heard then "rumor" elseif not surveyed then "survey"
			elseif won then "complete" elseif not native then "unavailable"
			elseif b and b.status == "active" then "board" elseif b and b.status == "paused" then "paused"
			elseif retries == 0 or (b and b.status == "miss") then "retry" else "ready"
		return {
			site = d.site, title = d.title, sample = d.sample, rumor = if heard then d.rumor else nil,
			phase = phase, canRetry = retries > 0 and native, startsLeft = retries, taps = d.taps, target = d.target,
			board = if phase == "board" and b then projection(b, d.target) else nil,
		}
	end

	local function build(d: Deposit, ctx: Context): Board?
		if ctx.now == nil or ctx.mineralRoundId == nil or ctx.mineralIndex == nil then return nil end
		local id = ctx.mineralRoundId()
		if not validToken(id) then return nil end
		local corners = {1, 3, 7, 9}
		local clue = corners[ctx.mineralIndex(#corners)]
		if not clue then return nil end
		local nearby = {}
		for i = 1, size * size do if neighbors(clue, i) then table.insert(nearby, i) end end
		local first = nearby[ctx.mineralIndex(#nearby)]
		if not first then return nil end
		local other = {}
		for i = 1, size * size do if i ~= clue and i ~= first then table.insert(other, i) end end
		local ore: {[number]: boolean} = {[first] = true}
		for _ = 2, d.target do
			local index = ctx.mineralIndex(#other)
			local chosen = other[index]
			if not chosen then return nil end
			table.remove(other, index)
			ore[chosen] = true
		end
		return { id = id, expires = ctx.now() + 600,
			status = "active", revealed = {[clue] = true}, ore = ore,
			hits = 0, remaining = d.taps }
	end

	function A.input(state: any, p: any, ctx: Context): (boolean, string, boolean)
		if not exactPayload(p) or not validToken(state.campaignId) then return false, "이 발굴 요청은 유효하지 않아요.", false end
		local d = profile(state)
		if not d or p.site ~= d.site or unavailable(state) then return false, "해당 항구에서 다시 확인해 주세요.", false end
		local lead, receipt = mark(d,"lead"), mark(d,"sample")
		if p.verb == "hear" then
			-- The existing Journal tavern tab serves this port, even without a physical indoor venue.
			if not D.Ports.Ports[d.port] or not S.Tavern or not S.Tavern.handlers.TavernRumor then
				return false, "현지 주점에서 들을 수 있어요.", false
			end
			if state.storySeen[lead] then return true, d.rumor, false end
			state.storySeen[lead] = true
			return true, d.rumor, true
		end
		if not state.storySeen[lead] or not found(state, d) then return false, "주점에서 단서를 듣고 현장 조사를 먼저 끝내 주세요.", false end
		if state.storySeen[receipt] then return false, "이 항해에서는 이미 발굴 기록을 남겼어요.", false end
		if ctx.now == nil or not nativeReady(ctx,d) then return false, "광산 배경이 아직 준비되지 않았어요.", false end
		local v = current(state)
		local b = live(v, ctx.now())
		if p.verb == "enter" then
			if b and (b.status == "active" or b.status == "paused") then
				b.status = "active"
				return true, "숫자는 주변 여덟 칸에 처음 들어 있던 표본 수예요.", false
			end
			if v and v.used >= d.maxBoards then return false, "오늘은 발굴 시도를 모두 사용했어요. 다음 게임 날짜에 다시 올 수 있어요.", false end
			local board = build(d, ctx)
			if not board then return false, "발굴판을 열지 못했어요. 잠시 뒤 다시 시도해 주세요.", false end
			visits[state] = { campaign = state.campaignId, day = state.day, used = (v and v.used or 0) + 1, board = board }
			return true, string.format("%d번 안에 표본 %d개를 찾으세요.", d.taps, d.target), false
		end
		if not b or b.status ~= "active" or b.id ~= p.id then return false, "열린 발굴판에서만 이어갈 수 있어요.", false end
		if p.verb == "pause" then
			b.status = "paused"
			return true, "발굴을 멈췄어요. 이 발굴판이 열려 있는 동안은 남은 횟수부터 이어갈 수 있어요.", false
		end
		if b.revealed[p.tile] then return false, "이미 확인한 칸이에요.", false end
		b.revealed[p.tile] = true
		b.remaining -= 1
		if b.ore[p.tile] then b.hits += 1 end
		if b.hits == d.target then
			state.storySeen[receipt] = true
			b.status = "complete"
			return true, "표본을 대조해 현장 기록을 남겼어요.", true
		end
		if b.remaining == 0 then
			b.status = "miss"
			return true, "표본을 모두 찾지 못했어요. 새 발굴판이 남았는지 확인해 주세요.", false
		end
		return true, if b.ore[p.tile] then "표본을 찾았어요." else "주변 표본 수를 표시했어요.", false
	end
	return A
end
