--!strict
-- Optional land bird adapter, not mounted by default. Actual site clue, consent,
-- time boundaries, single commitment and settlement are owned by the host service.
local Bird = {}

export type Keyframe = { t: number, across: number, height: number, ahead: number, pose: string }
export type Profile = {
	read cardId: string, read siteId: string, read assetKey: string, read sourceSha256: string, read registeredId: number,
	read flight: { Keyframe },
}
export type Equipment = { id: string, name: string, kind: "bow" | "gun", assetKey: string, assetId: number }
export type NativeReady = (key: string, assetId: number) -> boolean

local glide: { Keyframe } = {
	{ t = 0.00, across = -0.72, height = 0.67, ahead = 0.86, pose = "coastal_glide" },
	{ t = 0.25, across = -0.38, height = 0.63, ahead = 0.61, pose = "coastal_glide" },
	{ t = 0.47, across = 0.03, height = 0.26, ahead = 0.43, pose = "surface_dip" },
	{ t = 0.58, across = 0.19, height = 0.17, ahead = 0.39, pose = "surface_dip" },
	{ t = 0.79, across = 0.47, height = 0.44, ahead = 0.56, pose = "bank_out" },
	{ t = 1.00, across = 0.78, height = 0.61, ahead = 0.88, pose = "bank_out" },
}
for _, point in glide do table.freeze(point) end
table.freeze(glide)
local gull: Profile = table.freeze({
	cardId = "zoo_gull", siteId = "auto_zoology_hamburg_low", assetKey = "Animals/discovery_seagull",
	sourceSha256 = "ece6abb2400c6267115fe0bb168b086491e2ce4ab25751e9759d957b3c70c4d5",
	registeredId = 118471108200598, flight = glide,
})
-- The approved source proof on main does not yet claim native hunting use. Never
-- infer approval from a matching catalogue name (including other birds or an ambient mesh).
function Bird.profile(siteId: string, cardId: string): Profile?
	if siteId == gull.siteId and cardId == gull.cardId then return gull end
	return nil
end

local function positiveId(value: any): boolean
	return type(value) == "number" and value > 0 and value <= 9007199254740991 and value % 1 == 0
end

local function ready(probe: NativeReady, key: string, assetId: number): boolean
	local ok, proven = pcall(probe, key, assetId)
	return ok and proven == true
end

function Bird.approvedAsset(profile: Profile?, approval: any, assets: { [string]: number }, nativeReady: NativeReady): boolean
	return profile == gull and type(approval) == "table"
		and approval.cardId == gull.cardId and approval.siteId == gull.siteId and approval.assetKey == gull.assetKey
		and approval.assetId == gull.registeredId and assets[gull.assetKey] == gull.registeredId
		and approval.sourceSha256 == gull.sourceSha256 and approval.usePermissionGranted == true
		and approval.nativeHuntVerified == true and ready(nativeReady, gull.assetKey, gull.registeredId)
end

-- Same canonical origin loadout used by the existing field scene. Ranged XP,
-- inventory-like client flags, generic ranged family and a registry ID do not grant equipment.
local function device(weapon: any, assets: { [string]: number }, nativeReady: NativeReady): Equipment?
	if type(weapon) ~= "table" or weapon.ranged ~= true or type(weapon.name) ~= "string" then return nil end
	local kind: ("bow" | "gun")?
	if weapon.family == "bow" and weapon.id == "bow" and weapon.model == "weapon-bow" then
		kind = "bow" :: "bow"
	elseif weapon.family == "firearm" and weapon.motion ~= "CROSSBOW" then
		if weapon.id == "flintlock_musket" and weapon.model == "weapon-flintlock-musket" then
			kind = "gun" :: "gun"
		elseif weapon.id == "flintlock_pistol" and weapon.model == "weapon-flintlock-pistol" then
			kind = "gun" :: "gun"
		end
	end
	if not kind then return nil end
	local key = "Relics/" .. weapon.model
	local assetId = assets[key]
	if not positiveId(assetId) or not ready(nativeReady, key, assetId) then return nil end
	return { id = weapon.id, name = weapon.name, kind = kind, assetKey = key, assetId = assetId }
end

function Bird.equipment(weapons: any, origin: string?, year: number, assets: { [string]: number }, nativeReady: NativeReady): Equipment?
	local first = device(weapons.originWeapon(origin, year), assets, nativeReady)
	local second = device(weapons.originSidearm(origin, year), assets, nativeReady)
	if first and first.kind == "gun" then return first end
	if second and second.kind == "gun" then return second end
	return first or second
end

-- Presentation only. Coordinates are fractions of the pre-existing scene's frame,
-- not actual flight distances, fixture timings, device properties or authority.
function Bird.pose(profile: Profile, progress: number, mirror: number): Keyframe?
	if profile ~= gull or type(progress) ~= "number" or progress ~= progress
		or math.abs(progress) == math.huge or (mirror ~= -1 and mirror ~= 1) then return nil end
	local t = math.clamp(progress, 0, 1)
	for i = 2, #profile.flight do
		local a, b = profile.flight[i - 1], profile.flight[i]
		if t <= b.t then
			local f = (t - a.t) / (b.t - a.t)
			return { t = t, across = (a.across + (b.across - a.across) * f) * mirror,
				height = a.height + (b.height - a.height) * f, ahead = a.ahead + (b.ahead - a.ahead) * f,
				pose = if f >= 1 then b.pose else a.pose }
		end
	end
	return nil
end

-- Exact touchscreen actions; server must supply nonce, window and one-attempt
-- ownership. Do not infer a result from client timing, coordinates or render state.
function Bird.command(value: any): (string?, number?)
	if type(value) ~= "table" or type(value.action) ~= "string" then return nil, nil end
	local action = value.action
	if action == "skip" then
		for k in value do if k ~= "action" then return nil, nil end end
		return "skip", nil
	end
	if action ~= "aim" and action ~= "release" then return nil, nil end
	local lane = value.lane
	if lane ~= -1 and lane ~= 0 and lane ~= 1 then return nil, nil end
	for k in value do if k ~= "action" and k ~= "lane" then return nil, nil end end
	return action, lane
end


-- The origin's eligible loadout is not necessarily the item currently equipped.
-- This path requires the server-observed active slot ID and never auto-selects one.
function Bird.equipped(weapons: any, origin: string?, year: number, held: any, assets: { [string]: number }, nativeReady: NativeReady): Equipment?
	if type(held) ~= "string" then return nil end
	local primary, sidearm = weapons.originWeapon(origin, year), weapons.originSidearm(origin, year)
	local weapon = if primary.id == held then primary elseif sidearm.id == held then sidearm else nil
	return if weapon then device(weapon, assets, nativeReady) else nil
end

local LIFETIME = 6 -- abstract in-game input clock, not model flight or tool physics
local function sample(fn: any, ...: any): any
	if type(fn) ~= "function" then return nil end
	local ok, value = pcall(fn, ...)
	return if ok then value else nil
end
local function number(v: any): boolean
	return type(v) == "number" and v == v and v >= 0 and v < math.huge
end
local function ticket(v: any): boolean
	return type(v) == "string" and #v == 36 and string.match(v, "^%x%x%x%x%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%-%x%x%x%x%x%x%x%x%x%x%x%x$") ~= nil
end

-- No caller is wired in this draft. The future server host must supply an
-- existing, scoped voluntary selection; no client receipt, target or equipment
-- flag is trusted. This module has no save, reward, summon or registration path.
function Bird.rounds(deps: any): any
	deps = if type(deps) == "table" then deps else {}
	local active = setmetatable({}, { __mode = "k" }) :: { [any]: any }
	local R = {}
	local function authorized(state: any, id: any, now: any): (Profile?, Equipment?, number?)
		if type(deps) ~= "table" or type(state) ~= "table" or not ticket(id) or not number(now)
			or type(state.campaignId) ~= "string" or state.campaignId == "" or state.pendingBattle or state.war then return nil, nil, nil end
		local receipt = sample(deps.selection, state, id)
		if type(receipt) ~= "table" or receipt.id ~= id or receipt.phase ~= "selected"
			or receipt.campaignId ~= state.campaignId or receipt.day ~= state.day
			or not number(receipt.expiresAt) or now >= receipt.expiresAt then return nil, nil, nil end
		local profile = Bird.profile(receipt.siteId, receipt.cardId)
		local site = profile and deps.sites and deps.sites[profile.siteId]
		local origin = profile and state.cardOrigins and state.cardOrigins[profile.cardId]
		if not (profile and site and site.id == profile.siteId and receipt.sceneId == profile.siteId
			and site.portId == state.portId and receipt.portId == state.portId and type(site.pool) == "table" and table.find(site.pool, profile.cardId)
			and state.discovered and state.discovered[profile.cardId] == true and origin and origin.method == "explore"
			and origin.siteId == profile.siteId and origin.portId == state.portId and origin.day == state.day) then return nil, nil, nil end
		if type(deps.assets) ~= "table" or type(deps.weapons) ~= "table" or type(deps.nativeReady) ~= "function"
			or not Bird.approvedAsset(profile, deps.approval, deps.assets, deps.nativeReady)
			or sample(deps.visibleTarget, state, id, profile.siteId, profile.assetKey, profile.registeredId) ~= true then return nil, nil, nil end
		local held, year = sample(deps.equippedId, state), sample(deps.year, state)
		if not number(year) or year % 1 ~= 0 then return nil, nil, nil end
		local equipment = sample(Bird.equipped, deps.weapons, state.origin, year, held, deps.assets, deps.nativeReady)
		return profile, equipment, receipt.expiresAt
	end

	local function describe(round: any, now: number): any
		local animation = Bird.pose(round.profile, (now - round.startAt) / LIFETIME, 1)
		local cue = if not animation then nil elseif animation.pose == "surface_dip" then 0
			elseif animation.pose == "bank_out" then 1 else -1
		return { id = round.id, phase = round.phase, cue = cue, outcome = round.outcome, pose = animation }
	end

	function R.begin(state: any, id: any): any
		local now = sample(deps and deps.clock)
		local profile, equipped, expiresAt = authorized(state, id, now)
		if not (profile and equipped and expiresAt) then return nil end
		local round = active[state]
		if round and round.campaign == state.campaignId then return nil end
		round = {
			id = id, campaign = state.campaignId, profile = profile, equippedId = equipped.id,
			startAt = now, untilTime = math.min(now + LIFETIME, expiresAt), phase = "tracking",
		}
		active[state] = round
		return describe(round, now)
	end

	local function current(state: any, id: any): (any, any)
		if type(state) ~= "table" then return nil, nil end
		local round = active[state]
		local now = sample(deps and deps.clock)
		if not round or round.id ~= id or round.campaign ~= state.campaignId
			or not number(now) or now < round.startAt or now >= round.untilTime then return nil, nil end
		local _, equipped = authorized(state, id, now)
		if not equipped or equipped.id ~= round.equippedId then return nil, nil end
		return round, now
	end

	function R.view(state: any, id: any): any
		local round, now = current(state, id)
		return if round then describe(round, now) else nil
	end

	function R.step(state: any, id: any, input: any): any
		local round, now = current(state, id)
		if not round or round.phase ~= "tracking" then return nil end
		local action, lane = Bird.command(input)
		if action == "skip" then
			round.phase, round.outcome = "complete", "skipped"
		elseif action == "aim" then
			round.lane = lane
		elseif action == "release" and round.lane ~= nil and lane == round.lane then
			-- Choose a three-symbol UI cue; there is no range/trajectory/realistic aim calculation.
			local cue = describe(round, now).cue
			round.phase, round.outcome = "complete", if lane == cue then "matched" else "missed"
		else
			return nil
		end
		return describe(round, now)
	end
	return table.freeze(R)
end

return table.freeze(Bird)
