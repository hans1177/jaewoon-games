--!nonstrict
-- 새 세계 첫날의 시설 구성만 바꾼다. 기존 발전 단계·역할별 실제 시설 해금은 그대로다.
local I = {}

-- 코펜하겐의 기존 원형 천문탑/학술 정체성(PortIdentity), 수치·기관 개설연도는 게임에서 주장하지 않는다.
-- 출처: https://www.rundetaarn.dk/en/article/the-observatory-through-time/
local AUTHORED = { copenhagen = "scholar" }
local STAPLES = { rice = true, maize = true, grain = true }
local TEXTILE_WORKSHOPS = { cloth = true, linen = true, silk = true }

function I.profile(port, goods)
	local staple, fishery, industry = false, false, false
	for _, id in ipairs(port.produces) do
		local kind = goods[id] and goods[id].resourceKind
		staple = staple or STAPLES[id] == true
		fishery = fishery or id == "fish" or id == "whale_oil"
		industry = industry or TEXTILE_WORKSHOPS[id] == true or kind == "crafted" or kind == "ore"
	end
	if port.coastal == false then return if staple then "grain" else "inland" end
	if AUTHORED[port.id] then return AUTHORED[port.id] end
	if staple then return "grain" end
	if port.shipyard then return "harbor" end
	if fishery then return "fishery" end
	if industry then return "industry" end
	return "market"
end

-- 목표 시설은 기존 단계에서 이미 건설 가능한 것뿐이다. 주택, 방어, 치안 및 단계 상한은 조정하지 않는다.
-- 시설 개수는 경제 시뮬의 연속 단위. 늘리는 건축비와 줄이는 건축비를 정확히 같게 한다.
local PROFILES = {
	harbor = { up = { { "dock", 0.12 }, { "workshop", 0.05 } }, down = { "farm", "warehouse" } },
	grain = { up = { { "farm", 0.08 }, { "warehouse", 0.14 } }, down = { "workshop", "dock" } },
	scholar = { up = { { "school", 0.15 }, { "market", 0.10 } }, down = { "workshop", "dock" } },
	fishery = { up = { { "dock", 0.08 }, { "warehouse", 0.12 } }, down = { "farm", "workshop" } },
	industry = { up = { { "workshop", 0.13 }, { "market", 0.10 } }, down = { "farm", "dock" } },
	market = { up = { { "market", 0.12 }, { "warehouse", 0.12 } }, down = { "farm", "workshop" } },
	inland = { up = { { "market", 0.12 }, { "warehouse", 0.12 } }, down = { "farm", "workshop" } },
}
local MAX_DONOR_SHARE = 0.10

function I.seed(port, goods, buildings, definitions)
	local profile = PROFILES[I.profile(port, goods)]
	local need, capacity = 0, 0
	for _, target in ipairs(profile.up) do
		local id, share = target[1], target[2]
		need += (buildings[id] or 0) * definitions[id].cost * share
	end
	for _, id in ipairs(profile.down) do
		capacity += (buildings[id] or 0) * definitions[id].cost * MAX_DONOR_SHARE
	end
	if need <= 0 or capacity <= 0 then return end
	local exchange = math.min(need, capacity)
	for _, target in ipairs(profile.up) do
		local id, share = target[1], target[2]
		buildings[id] += buildings[id] * share * exchange / need
	end
	for _, id in ipairs(profile.down) do
		buildings[id] -= buildings[id] * MAX_DONOR_SHARE * exchange / capacity
	end
end

return I
