-- 집·동물 동료 원본 데이터 → data/homes.json · data/companions.json (tools/export_life.luau 와 같은 방식)
local function esc(s) return '"' .. s:gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n') .. '"' end
local function enc(v)
	local t = type(v)
	if t == "string" then return esc(v) end
	if t == "number" then return if v % 1 == 0 then string.format("%d", v) else tostring(v) end
	if t == "boolean" then return tostring(v) end
	if t ~= "table" then return "null" end
	local o = {}
	if #v > 0 or next(v) == nil then
		for _, x in v do table.insert(o, enc(x)) end
		return "[" .. table.concat(o, ",") .. "]"
	end
	local ks = {}
	for k in v do table.insert(ks, tostring(k)) end
	table.sort(ks)
	for _, k in ks do table.insert(o, esc(k) .. ":" .. enc(v[k])) end
	return "{" .. table.concat(o, ",") .. "}"
end
local H, A = require("./Homes"), require("./AnimalCompanions")
print("HOMES " .. enc({ types = H.Types, facilities = H.Facilities, culture = H.Culture, decor = H.Decor, sets = H.Sets, slots = H.DecorSlots, perk = H.FacilityPerk }))
print("COMPANIONS " .. enc({ max = A.MAX, stats = A.STATS, stat_names = A.STAT_NAMES, kinds = A.KINDS, groups = A.GROUP_NAMES }))
-- 이식 확인표: 새끼 능력치
local rows = {}
local P = { { "hound", "hound" }, { "jindo", "akita" }, { "falcon", "gyrfalcon" }, { "wolfdog", "cheetah" }, { "saluki", "greyhound" } }
for i, p in P do for _, seed in { 0, 7, 131, 4021, 99991 } do
	local a, b = { kind = p[1], stats = A.ById[p[1]].base, gen = i }, { kind = p[2], stats = A.ById[p[2]].base, gen = 1 }
	local st, g = A.breed(a, b, seed)
	table.insert(rows, { a = p[1], b = p[2], gen = i, seed = seed, out = st, outGen = g })
end end
print("BREED " .. enc(rows))
