-- 지식 이해(원판 KnowledgeTree.luau + Services/Knowledge.luau ReportKnowledge) → data/knowledge.json. 숫자·규칙은 원판 그대로.
local K = require("./KnowledgeTree")
local KC = require("./KnowledgeCards")
local Facilities = require("./Facilities")
local Ports = require("./Ports")
--@@ENC@@
K.autofill(KC.Cards)
local nodes = {}
for _, n in K.Nodes do
	table.insert(nodes, { id = n.id, disc = n.disc, needs = n.needs, fx = n.fx and n.fx.label or nil })
end
local discs = {}
for _, d in K.Disciplines do table.insert(discs, { id = d.id, name = d.name, parent = d.parent, openAt = d.openAt }) end
local fused = {}
for id, r in K.FusedDisciplines or {} do fused[id] = { target = r.target, prerequisites = r.prerequisites } end
-- 노드가 어느 학문에 속하나(원판 belongsToDiscipline, 융합 판정용)
local belongs = {}
for _, n in K.Nodes do
	for _, d in K.Disciplines do
		if K.belongsToDiscipline(n, d.id) and d.id ~= n.disc then
			belongs[n.id] = belongs[n.id] or {}
			table.insert(belongs[n.id], d.id)
		end
	end
end
local rarity = {}
for _, c in KC.Cards do rarity[c.id] = c.rarity end
-- 서재: 원판 Facilities.has("scholar", 항구, 항구 발전도) → 서재가 생기는 최소 발전도
local scholar = {}
for pid in Ports.Ports do
	for lv = 1, 6 do
		if Facilities.has("scholar", pid, lv) then scholar[pid] = lv; break end
	end
end
print("KNOWLEDGE " .. enc({ nodes = nodes, disciplines = discs, fused = fused, belongs = belongs, eras = K.Eras, rarity = rarity,
	fame = { Common = 3, Uncommon = 6, Rare = 12, Epic = 25, Legendary = 50 }, scholar = scholar }))
