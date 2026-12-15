--!strict
-- Pure, in-game arena prop rules. No authority over hull, crew, quest or server receipts.
local M = {}

export type Kind = "water" | "mine" | "barrel"
export type TimedProp = {kind: Kind, expires: number, burstAt: number?}

local order: {Kind} = {"water", "mine", "barrel"}

function M.kind(serial: number): Kind
	return order[(serial - 1) % #order + 1]
end

-- The stock virtual hull is a short rounded rectangle facing its current course.
-- A float at the bow/side can touch it without a Roblox physics callback.
function M.touches(dx: number, dz: number, headingX: number, headingZ: number, length: number, propRadius: number): boolean
	local halfBeam = math.clamp(length * 0.16, 4, 8)
	local halfSpine = math.max(0, length * 0.5 - halfBeam)
	local along = dx * headingX + dz * headingZ
	local cross = -dx * headingZ + dz * headingX
	local pastEnd = math.max(0, math.abs(along) - halfSpine)
	local contact = halfBeam + propRadius
	return pastEnd * pastEnd + cross * cross <= contact * contact
end

function M.splashTouches(dx: number, dy: number, dz: number, radius: number): boolean
	return dy >= 0 and dy <= 3.4 and dx * dx + dz * dz <= radius * radius
end

function M.arm(item: TimedProp, now: number): boolean
	if item.kind ~= "barrel" or item.burstAt ~= nil or now >= item.expires then return false end
	item.burstAt = now + 1.4
	return true
end

function M.expired(item: TimedProp, now: number): boolean
	-- A legitimate arm may finish its countdown even when the nominal idle expiry passes.
	return item.burstAt == nil and now >= item.expires
end

return M
