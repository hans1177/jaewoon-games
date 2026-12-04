--!nonstrict
-- gen_save_fixtures.luau · 저장 표본 만들기(바이브 엔진 v5). 실행: run.sh 와 같은 임시 폴더에서 luau gen_save_fixtures.luau > save_fixtures.luau
local D: { [string]: any } = {
	Ports = require("./Shared/Ports"),
	PortEras = require("./Shared/PortEras"),
	SeaCards = require("./Shared/SeaCards"),
	Ships = require("./Shared/Ships"),
	CultureRegions = require("./Shared/CultureRegions"),
	Tech = require("./Shared/Tech"),
	Skills = require("./Shared/Skills"),
	Cards = require("./Shared/KnowledgeCards"),
	Sites = require("./Shared/Sites"),
	Scholars = require("./Shared/Scholars"),
	Quests = require("./Shared/Quests"),
	TradeMath = require("./Shared/TradeMath"),
	Careers = require("./Shared/Careers"),
	Voyage = require("./Shared/Voyage"),
	Combat = require("./Shared/Combat"),
	BoardingCards = require("./Shared/BoardingCards"),
	CardBook = require("./Shared/CardBook"),
	Bosses = require("./Shared/Bosses"),
	Specialties = require("./Shared/Specialties"),
	CompanionTalk = require("./Shared/CompanionTalk"),
	Narrative = require("./Shared/Narrative"),
	Gear = require("./Shared/Gear"),
	Bounties = require("./Shared/Bounties"),
	Fields = require("./Shared/Fields"),
	Collection = require("./Shared/Collection"),
	CardArt = require("./Shared/CardArt"),
	Facilities = require("./Shared/Facilities"),
	Story = require("./Shared/Story"),
	Harbor = require("./Shared/Harbor"),
	SeaRoutes = require("./Shared/SeaRoutes"),
	Regions = require("./Shared/Regions"),
	KnowledgeTree = require("./Shared/KnowledgeTree"),
	KnowledgeTaxonomy = require("./Shared/KnowledgeTaxonomy"),
	HistoryEvents = require("./Shared/HistoryEvents"),
	WorldChronicle = require("./Shared/WorldChronicle"),
	EconomyBuildings = require("./Shared/EconomyBuildings"),
	DisciplineFacilities = require("./Shared/DisciplineFacilities"),
	ProductionChains = require("./Shared/ProductionChains"),
	Stocks = require("./Shared/Stocks"),
	WorldEvents = require("./Shared/WorldEvents"),
	People = require("./Shared/People"),
	PeopleTalk = require("./Shared/PeopleTalk"),
	PortOrder = require("./Shared/PortOrder"),
	RoomClock = require("./Shared/RoomClock"),
	WonderScenes = require("./Shared/WonderScenes"),
	PortBuildings = require("./Shared/PortBuildings"),
	Economy = require("./Shared/Economy"),
}
-- [교역 재미] 타입 검사기 한도 때문에 D 표 밖에서 붙인다.
;(D :: any).TradeFun = require("./Shared/TradeFun")
;(D :: any).ActionCombat = require("./Shared/ActionCombat")
-- 서비스 등록 경계에서 이종 모듈 사전의 구조적 타입 확장을 제한한다. 기존 검사와 런타임 값은 유지한다.
local Registry = (require("./Services/Registry") :: (any) -> any)(D)
local S, handlers = Registry.S, Registry.handlers

local function dump(v, ind)
	ind = ind or ""
	local t = type(v)
	if t == "string" then return string.format("%q", v) end
	if t == "number" then
		if v ~= v then return "0/0" end
		if math.floor(v) == v and math.abs(v) < 1e15 then return tostring(math.floor(v)) end
		return string.format("%.17g", v)
	end
	if t == "boolean" or t == "nil" then return tostring(v) end
	if t ~= "table" then return "nil" end
	local keys = {}
	for k in v do table.insert(keys, k) end
	table.sort(keys, function(a, b)
		if type(a) == type(b) then return tostring(a) < tostring(b) end
		return type(a) == "number"
	end)
	local parts = {}
	local inner = ind .. "\t"
	for _, k in keys do
		local ks = if type(k) == "string" and string.match(k, "^[%a_][%w_]*$") then k else "[" .. dump(k) .. "]"
		table.insert(parts, inner .. ks .. " = " .. dump(v[k], inner))
	end
	if #parts == 0 then return "{}" end
	return "{\n" .. table.concat(parts, ",\n") .. "\n" .. ind .. "}"
end
local fx = {}
-- 1) 새 게임
fx.fresh = S.State.serialize(S.State.new("england", 1700))
-- 2) 중반: 돈·명성·화물·의뢰·동료·날짜
local mid = S.State.new("netherlands", 1650)
mid.coins, mid.fame = 12345, 678
mid.portId = "lisbon"
mid.cargo = { pepper = 12, wool = 5 }
mid.basis = { pepper = 40, wool = 20 }
mid.quests.done["ch1_2"] = true
mid.quests.done["ch1_1"] = true
table.insert(mid.companions, "n_netherlands")
mid.affinity["n_netherlands"] = 35
S.State.advanceDays(mid, 120)
fx.mid = S.State.serialize(mid)
-- 3) 다른 나라·늦은 시대
local late = S.State.new("korea", 1780)
late.coins = 999999
late.portId = "busan"
fx.late = S.State.serialize(late)
print("--!nonstrict")
print("-- save_fixtures.luau · 2026-11-29 저장 형식 표본(고정). 새 코드가 이 저장을 불러와도 핵심 값이 그대로여야 한다.")
print("-- 다시 만들지 말 것: 옛 형식 보존이 목적이다. 형식이 의도적으로 바뀌면 새 표본을 '추가'한다.")
print("return " .. dump(fx))
