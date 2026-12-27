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

local K,E,D,P,T=require("./KnowledgeTree"),require("./EconomyBuildings"),require("./DisciplineFacilities"),require("./ProductionChains"),require("./Tech")
print(enc({domains=K.Domains,disciplines=K.Disciplines,domainOf=K.DomainOf,taxonomy=K.Taxonomy,planned=K.Planned,fused=K.FusedDisciplines,promoted=K.Promoted,techstudies=K.TechnologyStudies,goods=K.DisciplineGoods,gates=K.RegionGates,landmarks=K.Landmarks,buildings=E.List,facilities=D.List,military=D.Military,recipes=P.Recipes,classof=P.ClassOf,brands=P.Brands,tech=T.Tech or T}))
