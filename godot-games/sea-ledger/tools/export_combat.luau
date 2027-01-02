-- 해전 규칙 데이터 추출(로블록스 Skills.luau 원본 → data/combat.json). parity.py 가 Shared 옆에서 돌린다.
local Skills = require("./Skills")
local Careers = require("./Careers")
local Ships = require("./Ships")
--@@ENC@@
local out = { Skills = {}, DefaultLoadout = Skills.DefaultLoadout, slotsLv1 = Careers.loadoutSlots(1), Cannons = Ships.Cannons, Plating = Ships.Plating }
for id, s in Skills.Skills do
	out.Skills[id] = { name = s.name, phase = s.phase, cooldown = s.cooldown, steamOnly = s.steamOnly == true }
end
print("COMBAT " .. enc(out))
