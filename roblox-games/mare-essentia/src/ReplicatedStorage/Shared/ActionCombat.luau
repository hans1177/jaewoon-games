--!strict
-- 쿼터뷰 액션 전투의 규칙 (엔진과 상관없는 순수 계산).
-- 동작 이름·쿨타임·모션은 마력숲(fantasy-survival)의 검증된 값을 가져왔다. 출처 id 는 src 칸에 남긴다.
-- 적은 R15 휴머노이드로 만들고(ServerScriptService/ActionArena), 여기서는 상태 기계와 피해만 계산한다.
local A = {}

A.COMBO_WINDOW = 0.45 -- 이 시간 안에 다시 누르면 다음 타로 이어진다
A.COMBO_MULT = { 1.0, 1.0, 1.6 } -- 3연타, 마지막이 가장 세다
A.STAMINA_MAX = 100
A.STAMINA_REGEN = 12 -- 초당

-- 주인공 동작
A.Moves = {
	rush = { id = "rush", label = "연속권", src = "meadow-unarmed-rush", motion = "LIGHT_ATTACK_1", vfx = "SHAPE_BURST", cooldown = 0, stamina = 0, mult = 1, range = 5, arc = 120 },
	uppercut = { id = "uppercut", label = "어퍼컷", src = "meadow-unarmed-uppercut", motion = "HEAVY_ATTACK_1", vfx = "CRITICAL_BURST", cooldown = 0, stamina = 20, mult = 2.2, range = 5, arc = 90, stagger = true },
	kick = { id = "kick", label = "회전 발차기", src = "meadow-unarmed-kick", motion = "LIGHT_ATTACK_1", vfx = "SHAPE_BURST", cooldown = 0, stamina = 14, mult = 1.4, range = 6, arc = 360 },
	heavy = { id = "heavy", label = "강타", src = "skill-meadow-heavy", motion = "HEAVY_ATTACK_1", vfx = "CRITICAL_BURST", cooldown = 3, stamina = 0, mult = 2.5, range = 5, arc = 90, stagger = true },
	sweep = { id = "sweep", label = "회전 베기", src = "skill-meadow-sweep", motion = "LIGHT_ATTACK_1", vfx = "SHAPE_BURST", cooldown = 5, stamina = 0, mult = 1.6, range = 7, arc = 360 },
	bolt = { id = "bolt", label = "마력 탄환", src = "skill-meadow-bolt", motion = "CAST_BURST", vfx = "IMPACT_FLASH", cooldown = 4, stamina = 0, mult = 1.8, range = 30, arc = 20 },
	guard = { id = "guard", label = "방어 자세", src = "skill-meadow-guard", motion = "BLOCK_HOLD", vfx = "BLOCK_IMPACT", cooldown = 5, stamina = 0, mult = 0, range = 0, arc = 0 },
	parry = { id = "parry", label = "완벽 방어", src = "skill-meadow-parry", motion = "PARRY_PERFECT", vfx = "PARRY_PERFECT_FLASH", cooldown = 4, stamina = 0, mult = 0, range = 0, arc = 0 },
	dodge = { id = "dodge", label = "회피", src = "skill-meadow-dodge-left", motion = "DODGE_LEFT", vfx = "DODGE_EVASION_PULSE", cooldown = 2, stamina = 10, mult = 0, range = 0, arc = 0, invuln = 0.35 },
	sprint = { id = "sprint", label = "질주", src = "skill-meadow-sprint", motion = "SPRINT", vfx = "BUFF_PULSE", cooldown = 5, stamina = 0, mult = 0, range = 0, arc = 0 },
	heal = { id = "heal", label = "회복", src = "skill-meadow-heal", motion = "CAST_BURST", vfx = "HEAL_PULSE", cooldown = 10, stamina = 0, mult = 0, range = 0, arc = 0 },
}

-- 적 (모두 R15). pattern 이름은 마력숲과 같다. 시간은 초.
A.Enemies = {
	grunt = { id = "grunt", name = "해적 졸개", hp = 40, speed = 12, dmg = 6, pattern = "BANDIT_SLASH", windup = 0.7, active = 0.2, recover = 0.8, range = 4, aggro = 45 },
	archer = { id = "archer", name = "사수", hp = 28, speed = 10, dmg = 7, pattern = "ARROW_SHOT", windup = 0.9, active = 0.15, recover = 1.2, range = 28, aggro = 55, keepAway = 14 },
	shield = { id = "shield", name = "방패병", hp = 70, speed = 9, dmg = 8, pattern = "SHIELD_BASH", windup = 0.8, active = 0.25, recover = 1.0, range = 4, aggro = 40, frontGuard = 0.7 },
	charger = { id = "charger", name = "돌진병", hp = 50, speed = 13, dmg = 12, pattern = "BANDIT_SLASH", windup = 1.0, active = 0.25, recover = 1.3, range = 12, aggro = 50, charge = true },
	boss = { id = "boss", name = "거인 두목", hp = 720, -- 2026-11-28 오너 "쉽게 안 죽게": 300→720, 단계 4개·스킬 4종(FieldScene bossSkillTick)
			 speed = 8, dmg = 20, pattern = "GOLEM_SLAM", windup = 1.1, active = 0.3, recover = 1.4, range = 10, aggro = 80, aoe = true, boss = true },
}

-- ── 주인공 상태 ──────────────────────────────────────────────────────────────────
function A.newPlayer(hp: number?, resources: { staminaMax: number, staminaRegen: number }?)
	local cap = if resources then resources.staminaMax else A.STAMINA_MAX
	return { hp = hp or 100, maxHp = hp or 100, stamina = cap, staminaMax = cap,
		staminaRegen = if resources then resources.staminaRegen else A.STAMINA_REGEN,
		combo = 0, lastHit = -100, cd = {} :: { [string]: number }, invulnUntil = -1, guarding = false }
end

function A.regen(p: any, dt: number)
	p.stamina = math.min(p.staminaMax or A.STAMINA_MAX, p.stamina + (p.staminaRegen or A.STAMINA_REGEN) * dt)
end

-- 동작 시도. 성공하면 (true, 피해 배수, 동작표). 콤보 기본 공격은 rush 로 쓴다.
function A.tryMove(p: any, moveId: string, now: number): (boolean, number, any)
	local mv = A.Moves[moveId]
	if not mv then return false, 0, nil end
	if (p.cd[moveId] or -100) > now then return false, 0, mv end
	if p.stamina < mv.stamina then return false, 0, mv end
	p.stamina -= mv.stamina
	if mv.cooldown > 0 then p.cd[moveId] = now + mv.cooldown end
	local mult = mv.mult
	if moveId == "rush" then
		local combo: number = p.combo
		if now - p.lastHit <= A.COMBO_WINDOW and combo < #A.COMBO_MULT then
			p.combo = combo + 1
		else
			p.combo = 1
		end
		p.lastHit = now
		mult = A.COMBO_MULT[p.combo]
		if p.combo >= #A.COMBO_MULT then p.lastHit = -100 end -- 3타 뒤에는 처음부터
	end
	local inv: number? = mv.invuln
	if inv then p.invulnUntil = now + inv end
	if moveId == "guard" then p.guarding = true end
	return true, mult, mv
end

function A.isInvulnerable(p: any, now: number): boolean
	return now < p.invulnUntil
end

-- 적 공격을 맞는다. 회피 중이면 0, 막고 있으면 70% 줄고, 완벽 방어 타이밍이면 반격 신호를 준다.
function A.takeHit(p: any, dmg: number, now: number, parryAt: number?): (number, boolean)
	if A.isInvulnerable(p, now) then return 0, false end
	if parryAt and now - parryAt <= 0.25 then return 0, true end
	local d = if p.guarding then math.floor(dmg * 0.3 + 0.5) else dmg
	p.hp = math.max(0, p.hp - d)
	return d, false
end

-- ── 적 상태 기계 ─────────────────────────────────────────────────────────────────
function A.newEnemy(kind: string)
	local def = A.Enemies[kind]
	if not def then error("알 수 없는 적: " .. tostring(kind)) end
	return { kind = kind, def = def, hp = def.hp, state = "idle", t = 0, struck = false, dead = false, stagger = 0 }
end

-- [지상 편성 정본] 서버 입장과 필드 생성에서 같은 기존 수치와 슬롯을 사용한다.
function A.fieldEnemyCounts(danger: number): (number, number)
	local bossCount = if danger < 3 then 0 else math.clamp(math.floor(danger / 2), 1, 8)
	return math.clamp(20 + (danger - 1) * 6, 20, 100 - bossCount), bossCount
end

function A.fieldEnemyMaxHp(kind: string): number
	local def = A.Enemies[kind]
	if not def then error("알 수 없는 적: " .. tostring(kind)) end
	assert(type(def.hp) == "number", "적 체력 정의 오류: " .. kind)
	return math.floor(def.hp * (if kind == "boss" then 2.75 elseif kind == "shield" or kind == "charger" then 2.55 else 2.35) + 0.5)
end

-- [보스 전투 공용 규칙] 현재 전투 체력으로 기술 단계를 계산하고 기존 능력 변화를 한 번만 적용한다.
-- 재도전은 newEnemy로 새 상태를 만들며 중간 체력·기술 단계는 저장하지 않는다.
-- 호출자가 소유한 전투 상태만 변경한다. 이 함수 자체는 원격 요청이나 저장 권한을 부여하지 않는다.
function A.bossPhase(hp: number, maxHp: number): number
	local ratio = hp / math.max(1, maxHp)
	return if ratio < 0.15 then 4 elseif ratio < 0.4 then 3 elseif ratio < 0.7 then 2 else 1
end

function A.advanceBossAbilities(e: any, maxHp: number): (boolean, boolean, boolean)
	if e.dead or not e.def.boss then return false, false, false end
	local ratio = e.hp / math.max(1, maxHp)
	local faster = ratio < 0.66 and not e.bossPhase2
	local reach = ratio < 0.33 and not e.bossPhase3
	local rage = ratio <= 0.5 and not e.enraged
	if not (faster or reach or rage) then return false, false, false end
	e.def = table.clone(e.def)
	if faster then
		e.bossPhase2 = true
		e.def.speed *= 1.25
		e.def.windup *= 0.85
	end
	if reach then
		e.bossPhase3 = true
		e.def.range *= 1.2
		e.def.recover *= 1.6
	end
	if rage then
		e.enraged = true
		e.def.windup *= 0.7
		e.def.recover *= 0.7
		e.def.speed *= 1.3
	end
	return faster == true, reach == true, rage == true
end

-- 적 한 틱. dist = 주인공과 거리. 돌려주는 값: 이벤트 문자열 ("telegraph" | "strike") 또는 nil,
-- 그리고 "strike" 일 때 이번 공격이 닿았는지(hit). 닿는지는 공격이 시작되는 순간의 거리로 정한다.
function A.stepEnemy(e: any, dt: number, dist: number, canAttack: boolean?): (string?, boolean?)
	if e.dead then return nil, nil end
	local def = e.def
	if e.stagger > 0 then
		e.stagger = math.max(0, e.stagger - dt)
		e.state = "stagger"
		return nil, nil
	end
	if e.state == "stagger" then e.state = "chase" end
	e.t += dt
	if e.state == "idle" then
		if dist <= def.aggro then e.state = "chase"; e.t = 0 end
	elseif e.state == "chase" then
		if dist > def.aggro * 1.5 then
			e.state = "idle"
		elseif dist <= def.range and canAttack ~= false then
			e.state = "windup"; e.t = 0; e.struck = false
			return "telegraph", nil
		end
	elseif e.state == "windup" then
		if e.t >= def.windup then
			e.state = "active"; e.t = 0; e.struck = true
			return "strike", dist <= def.range * 1.2
		end
	elseif e.state == "active" then
		if e.t >= def.active then e.state = "recover"; e.t = 0 end
	elseif e.state == "recover" then
		if e.t >= def.recover then e.state = "chase"; e.t = 0 end
	end
	return nil, nil
end

-- 적이 얼마나 움직여야 하는지: 사수는 거리를 두고, 나머지는 사거리까지 다가온다.
function A.moveWish(e: any, dist: number): number
	if e.dead or e.state ~= "chase" then return 0 end
	local def = e.def
	if def.keepAway and dist < def.keepAway then return -1 end
	if dist > def.range * 0.9 then return 1 end
	return 0
end

-- 동시에 공격 동작(준비·타격)에 들어간 적을 센다. 근접 공격은 MELEE_TOKENS 명까지만 허용(나머지는 주위를 돈다).
A.MELEE_TOKENS = 2
function A.attackersCount(list: {any}): number
	local n = 0
	for _, row in list do
		-- [전투 프레임] 정본 AC 상태와 원래 적 엔트리를 같은 책임 함수에서 직접 집계한다.
		-- 기존 호출부는 유지하고 적 스캔용 임시 배열 생성만 생략할 수 있다.
		local e = row.ac or row
		if not e.dead and (e.state == "windup" or e.state == "active") then n += 1 end
	end
	return n
end

-- 주인공이 적을 친다. fromFront 가 true 이고 방패병이면 피해가 줄어든다. 돌려주는 값: 들어간 피해, 쓰러졌는지.
-- 필드 피해 보정은 동일한 소유 전투 상태에서 계산한 값만 호출자가 전달한다.
-- 원격 요청 데이터 자체를 이 보정 인수로 넘기지 않는다. 기존 일반 전투 호출은 그대로 동작한다.
function A.damageEnemy(e: any, base: number, mult: number, fromFront: boolean, stagger: boolean?,
	fieldPower: number?, buffed: boolean?, parried: boolean?, weakMult: number?, counterHit: boolean?, armored: boolean?): (number, boolean)
	if e.dead then return 0, false end
	if fieldPower ~= nil then
		base = base * fieldPower * (if buffed then 1.3 else 1)
			* (if parried then 0.52 else 1) * (weakMult or 1) * (if counterHit then 2 else 1)
			* (if armored then 0.6 else 1)
	end
	local d = base * mult
	if fromFront and e.def.frontGuard then d *= (1 - e.def.frontGuard) end
	d = math.max(1, math.floor(d + 0.5))
	e.hp = math.max(0, e.hp - d)
	if e.hp <= 0 then
		e.dead = true
		e.state = "dead"
		return d, true
	end
	if stagger and not e.def.boss then
		e.stagger = 0.8
		e.state = "stagger"
	end
	return d, false
end

-- [적마다 약점 · 2026-11-28 오너 지시: 단순 때리기 대신 노릴 곳] 돌려주는 값: 피해 배수, 약점 이름(없으면 nil).
-- 방패병=등 뒤·옆, 돌진병=돌진 뒤 빈틈(회복 중), 사수=가까이 붙기, 졸개=공격 준비 중 끊기, 두목=내려친 뒤 빈틈.
A.WEAK = {
	shield = { label = "등 뒤", mult = 1.6 }, charger = { label = "돌진 뒤 빈틈", mult = 2.0 },
	archer = { label = "가까이 붙기", mult = 1.6 }, grunt = { label = "공격 준비 중 끊기", mult = 1.4 },
	boss = { label = "내려친 뒤 빈틈", mult = 1.8 },
}
function A.weakness(e: any, fromFront: boolean, dist: number): (number, string?)
	if e.dead then return 1, nil end
	local w = A.WEAK[e.kind]
	if not w then return 1, nil end
	local hit = (e.kind == "shield" and not fromFront)
		or ((e.kind == "charger" or e.kind == "boss") and e.state == "recover")
		or (e.kind == "archer" and dist <= 6)
		or (e.kind == "grunt" and e.state == "windup")
	if hit then return w.mult, w.label end
	return 1, nil
end

-- 공격 범위 판정: 거리와 정면 각도(도). arc 360 은 사방.
function A.inReach(range: number, arc: number, dist: number, angleDeg: number): boolean
	if dist > range then return false end
	if arc >= 360 then return true end
	return math.abs(angleDeg) <= arc / 2
end

return A
