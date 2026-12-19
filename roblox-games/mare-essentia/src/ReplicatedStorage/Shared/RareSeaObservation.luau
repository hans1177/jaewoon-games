--!strict
-- Optional species-specific observations. This module never pays loot, mints cards,
-- chooses the player's destination, or turns a registered scenery asset into prey.
local R = {}
type Choice = { id: string, text: string }
type Stage = { cue: string, early: number, late: number, right: string, choices: { Choice } }
export type Profile = {
	id: string, name: string, assetKey: string, odds: number,
	size: number, approach: number, stages: { Stage }, observed: string, missed: string,
}
export type Run = { id: string, route: string, profile: Profile, stage: number, startAt: number, expires: number, result: string? }
export type Approval = { assetId: number, sourceSha256: string, usePermissionGranted: boolean, nativeObservationVerified: boolean }
export type Insight = { known: { [string]: boolean }, shipSkill: boolean }

local profiles: { Profile } = {
	{
		id = "zoo_squid_giant", name = "대왕오징어", assetKey = "Animals/zoo_squid_giant",
		odds = 0.025, size = 31, approach = -1,
		stages = {
			{ cue = "왼편에 긴 그림자가 떠올라요. 한가운데서 왼쪽으로 조금만 비켜요.",
				early = 1, late = 9, right = "idle", choices = { { id = "idle", text = "속도를 낮춰 기다린다" }, { id = "cross", text = "그림자를 가로질러 간다" } } },
			{ cue = "두 촉수가 접혀요. 왼편 그 자리에서 조타를 잦추고 모양을 살펴봐요.",
				early = 1, late = 7, right = "observe", choices = { { id = "observe", text = "따라가지 않고 관찰한다" }, { id = "pursue", text = "잠수한 쪽으로 쫓아간다" } } },
		},
		observed = "두 긴 촉수와 길쭉한 몸통을 확인했다. 대왕오징어가 심해로 돌아간다.",
		missed = "그림자가 깊은 곳으로 사라졌다. 배는 원래 항로를 계속 간다.",
	},
	{
		id = "zoo_sperm_whale", name = "향유고래", assetKey = "Animals/zoo_sperm_whale",
		odds = 0.035, size = 42, approach = 1,
		stages = {
			{ cue = "오른쪽에 비스듬한 물기둥! 선수를 왼쪽 가장자리로 비켜요.",
				early = 1, late = 10, right = "parallel", choices = { { id = "parallel", text = "거리를 두고 나란히 간다" }, { id = "cross", text = "물기둥 앞을 가로지른다" } } },
			{ cue = "꼬리가 올라와요. 왼쪽 가장자리에서 더 돌지 말고 잠수를 살펴봐요.",
				early = 1, late = 8, right = "observe", choices = { { id = "observe", text = "거리를 유지하며 관찰한다" }, { id = "pursue", text = "꼬리 바로 뒤로 방향을 튼다" } } },
		},
		observed = "비스듬한 숨과 넓은 머리를 확인했다. 향유고래는 배 곁을 벗어나 잠수한다.",
		missed = "남은 것은 수면 위의 잔물결뿐이다. 배는 원래 항로를 계속 간다.",
	},
	{
		id = "zoo_orca", name = "범고래", assetKey = "Animals/zoo_orca",
		odds = 0.045, size = 27, approach = -1,
		stages = {
			{ cue = "범고래 무리가 선수 앞을 지나가요. 한가운데로 배를 바로잡고 기다려요.",
				early = 1, late = 8, right = "yield", choices = { { id = "yield", text = "무리가 모두 지나가게 둔다" }, { id = "cross", text = "지느러미 사이로 지나간다" } } },
			{ cue = "마지막 지느러미가 왼쪽으로 돌아요. 오른쪽 물길로 조용히 비켜요.",
				early = 1, late = 8, right = "outside", choices = { { id = "outside", text = "무리 바깥쪽으로 거리를 둔다" }, { id = "pursue", text = "무리 뒤로 방향을 튼다" } } },
		},
		observed = "마지막 범고래까지 안전하게 통과했다. 무리의 검고 흰 몸과 등지느러미를 확인했다.",
		missed = "무리가 넓은 물길로 방향을 바꿨다. 배는 원래 항로를 계속 간다.",
	},
}
local byId: { [string]: Profile } = {}
for _, row in profiles do
	byId[row.id] = row
	for _, stage in row.stages do
		for _, choice in stage.choices do table.freeze(choice) end
		table.freeze(stage.choices)
		table.freeze(stage)
	end
	table.freeze(row.stages)
	table.freeze(row)
end
table.freeze(profiles)
table.freeze(byId)

-- These are named existing native itineraries; reverse sailing shares the
-- same observation population. There is no open-ocean/global fallback.
-- Geography sources: North Atlantic islands doi:10.3389/fmars.2022.1021635;
-- Smithsonian/DFO squid records and COSEWIC Newfoundland orca assessment;
-- South Atlantic sperm whale ecology PMC7518163, doi:10.3389/fmars.2021.660152;
-- Northeast Pacific orcas: COSEWIC 2023 and NOAA; Tasman squid: Australian Museum;
-- Indian Ocean sperm whales: doi:10.4038/rjs.v14i1.134, PMC8074673.
local pools: { [string]: { string } } = {
	["funchal>ponta_delgada"] = { "zoo_squid_giant", "zoo_sperm_whale" },
	["funchal>las_palmas"] = { "zoo_squid_giant", "zoo_sperm_whale" },
	["las_palmas>ponta_delgada"] = { "zoo_squid_giant", "zoo_sperm_whale" },
	["dublin>st_johns"] = { "zoo_orca", "zoo_squid_giant" },
	["halifax>st_johns"] = { "zoo_orca", "zoo_squid_giant" },
	["cape_town>st_helena"] = { "zoo_sperm_whale" },
	["benguela>cape_town"] = { "zoo_sperm_whale" },
	["sitka>vancouver"] = { "zoo_orca" },
	["san_francisco>vancouver"] = { "zoo_orca" },
	["auckland>sydney"] = { "zoo_squid_giant", "zoo_sperm_whale" },
	["colombo>port_louis"] = { "zoo_sperm_whale" },
	["cape_town>port_louis"] = { "zoo_sperm_whale" },
}
for _, items in pools do table.freeze(items) end
table.freeze(pools)

-- Empty intentionally. Activation requires the exact approved source / numerical
-- Roblox ID and native verification for that very model. Registration by itself
-- does not add anything to this table or validate observation.
R.approvals = table.freeze({}) :: { [string]: Approval }

local function finite(value: number): boolean
	return type(value) == "number" and value == value and math.abs(value) < math.huge
end

function R.isId(id: string): boolean
	return type(id) == "string" and #id == 36 and id:match("^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

local function routeKey(from: string, to: string): string
	if from < to then return from .. ">" .. to end
	return to .. ">" .. from
end

function R.pool(from: string, to: string): { string }?
	return pools[routeKey(from, to)]
end

function R.profile(id: string): Profile?
	return byId[id]
end

function R.pick(from: string, to: string, day: number, campaign: string, insight: Insight?): Profile?
	local key = routeKey(from, to)
	local items = pools[key]
	if not items or not finite(day) or day < 0 or day % 1 ~= 0
		or type(campaign) ~= "string" or #campaign == 0 or #campaign > 128 then return nil end
	-- Exactly one draw per departure day/campaign/canonical route, separate from
	-- the game's ordinary RNG. Unavailable species retain their slots; no reroll.
	local hash = (day * 8191 + 31) % 2147483647
	for i = 1, #campaign do hash = (hash * 131 + string.byte(campaign, i)) % 2147483647 end
	for i = 1, #key do hash = (hash * 131 + string.byte(key, i)) % 2147483647 end
	local draw = hash % 10000
	for _, id in items do
		local row = byId[id]
		local width = math.floor(row.odds * 10000 + 0.5)
		-- Reserve the maximum possible interval for this species. More knowledge
		-- can turn a miss into this species, but never steal another species' slot.
		local interval = width + math.floor(width / 2)
		local boosters = if insight and insight.shipSkill == true then 1 else 0
		if insight and insight.known[id] == true then boosters += 1 end
		if draw < interval then
			return if draw < width + math.floor(width * boosters / 4) then row else nil
		end
		draw -= interval
	end
	return nil
end

function R.canOffer(approval: Approval?, registered: number?, nativeReady: boolean): boolean
	if not approval or not registered or not finite(registered) or registered <= 0 or registered % 1 ~= 0
		or approval.assetId ~= registered or approval.usePermissionGranted ~= true or approval.nativeObservationVerified ~= true
		or type(approval.sourceSha256) ~= "string" or #approval.sourceSha256 ~= 64
		or not approval.sourceSha256:match("^[a-f0-9]+$") or nativeReady ~= true then
		return false
	end
	return true
end

function R.begin(row: Profile, id: string, route: string, now: number): Run?
	if not R.isId(id) or not finite(now) or now <= 0 or byId[row.id] ~= row then return nil end
	local from, to = route:match("^([%w_]+)>([%w_]+)$")
	local items = from and to and R.pool(from, to)
	if not items or not table.find(items, row.id) then return nil end
	return { id = id, route = route, profile = row, startAt = now, expires = now + 180, stage = 0 }
end

function R.view(run: Run, now: number?)
	local row = run.profile
	local step = row.stages[run.stage]
	return {
		id = run.id, cardId = row.id, assetKey = row.assetKey, name = row.name,
		stage = run.stage, size = row.size, side = row.approach, result = run.result,
		cue = if run.result == "observed" then row.observed
			elseif run.result then row.missed
			elseif step then step.cue else nil,
		choices = if step and not run.result then step.choices else nil,
		readyAt = if step and not run.result then run.startAt + step.early else nil,
		untilAt = if step and not run.result then math.min(run.expires, run.startAt + step.late) else run.expires,
		serverNow = now,
	}
end

function R.apply(run: Run, action: string, now: number, expected: number): (boolean, string)
	if not finite(now) or now < run.startAt then return false, "시계를 다시 확인해 주세요." end
	if run.result then return false, "관찰 장면이 이미 끝났어요." end
	if expected ~= run.stage then return false, "이전 선택은 반영되지 않아요." end
	if action == "leave" then run.result = "skipped"; return true, "" end
	local step = run.profile.stages[run.stage]
	if now >= run.expires or (step and now >= run.startAt + step.late) then
		run.result = "missed"
		return true, ""
	end
	if run.stage == 0 then
		if action ~= "start" then return false, "아직 관찰을 시작하지 않았어요." end
		run.stage, run.startAt = 1, now
		return true, ""
	end
	if not step then return false, "관찰 단계를 확인하지 못했어요." end
	if action == "poll" then return true, "" end
	if now < run.startAt + step.early then return false, "징후가 드러날 때까지 잠깐 기다려요." end
	local valid = false
	for _, choice in step.choices do
		if action == choice.id then valid = true; break end
	end
	if not valid then return false, "이 장면에 없는 선택이에요." end
	if action ~= step.right then
		run.result = "missed"
	elseif run.stage == #run.profile.stages then
		run.result = "observed"
	else
		run.stage += 1
		run.startAt = now
	end
	return true, ""
end

-- Merely identifying the squid never starts #2 or marks a catch. A future
-- genuine adult encounter adapter and settlement remain mandatory and separate.
function R.mayRequestCaptureProvider(run: Run): boolean
	return run.profile.id == "zoo_squid_giant" and run.result == "observed"
end

return table.freeze(R)
