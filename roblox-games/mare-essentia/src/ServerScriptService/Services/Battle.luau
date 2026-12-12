--!nonstrict
-- 전투: 플레이어 배를 Fighter로 바꿔 자동 해전을 돌리고 결과를 상태에 반영한다.

return function(D, S)
	local handlers = {}
	local deckFaction = setmetatable({}, { __mode = "k" }) -- 그 카드 패의 문화권 덱 (나라에서 정해진다)
	local deckCache = setmetatable({}, { __mode = "k" }) -- View 가 마지막으로 만든 카드 패 (서버가 카드 대결을 검증할 때 쓴다)

	-- 대규모 해전 의뢰(전투 본부): 여러 파도로 이어지는 작전. 파도마다 실시간 해전을 하고, 모두 이기면 큰 보상.
	-- 한 파도를 지면 작전 실패. 이긴 뒤 선체가 너무 상하면 후퇴한다.
	local WARS = {
		{ id = "blockade", name = "항구 봉쇄 돌파", summary = "봉쇄선을 지키는 적 함선 3척을 차례로 돌파하라", minLevel = 3, coins = 900, fame = 12, xp = 300, cooldown = 6,
			waves = { { lvOffset = -1, name = "봉쇄 초계선" }, { lvOffset = 0, name = "봉쇄 호위함" }, { lvOffset = 2, name = "봉쇄 기함" } } },
		{ id = "convoy_raid", name = "적국 호송선단 습격", summary = "호위가 붙은 보급 선단을 덮쳐라 (4연전)", minLevel = 6, coins = 2200, fame = 25, xp = 700, cooldown = 8,
			waves = { { lvOffset = -1, name = "선단 선두 호위함" }, { lvOffset = 0, name = "선단 후미 호위함" }, { lvOffset = 1, name = "무장 보급선" }, { lvOffset = 3, name = "선단 기함" } } },
		{ id = "fleet_decisive", name = "함대 결전", summary = "적 주력 함대와의 결전. 5연전, 선체가 버텨야 해요", minLevel = 10, coins = 5200, fame = 60, xp = 1600, cooldown = 12,
			waves = { { lvOffset = 0, name = "전위 함대" }, { lvOffset = 1, name = "좌익 함대" }, { lvOffset = 1, name = "우익 함대" }, { lvOffset = 2, name = "근위 전열함", shipId = "galleon" }, { lvOffset = 4, name = "적 총사령선" } } },
		-- [해역별 함대전] 해당 해역의 항구에서만 받을 수 있다. 적 이름·파도 구성이 해역마다 다르다.
		{ id = "war_europe", region = "europe", name = "지중해 해상 봉쇄전", summary = "지중해 항로를 막은 사략 함대를 차례로 격파하라", minLevel = 2, coins = 700, fame = 10, xp = 250, cooldown = 6,
			waves = { { lvOffset = -1, name = "바르바리 사략선" }, { lvOffset = 0, name = "갈레아스 호위함", shipId = "galley" }, { lvOffset = 1, name = "지중해 사략 기함" } } },
		{ id = "war_w_africa", region = "w_africa", name = "서아프리카 노예선단 차단", summary = "해안을 오가는 무장 선단을 막아서라", minLevel = 4, coins = 1300, fame = 16, xp = 450, cooldown = 7,
			waves = { { lvOffset = 0, name = "해안 무장선" }, { lvOffset = 1, name = "카라벨 호위함", shipId = "caravel" }, { lvOffset = 2, name = "선단 기함" } } },
		{ id = "war_new_world", region = "new_world", name = "카리브 보물선단 습격", summary = "카리브해에서 은 보물선단을 호위하는 함대를 돌파하라 (4연전)", minLevel = 7, coins = 2600, fame = 28, xp = 800, cooldown = 8,
			waves = { { lvOffset = -1, name = "카리브 해적선" }, { lvOffset = 0, name = "갈레온 호위함", shipId = "galleon" }, { lvOffset = 1, name = "무장 보물선", shipId = "carrack" }, { lvOffset = 3, name = "보물선단 기함" } } },
		{ id = "war_indian", region = "indian", name = "인도양 향신료 항로 수호", summary = "인도양 향신료 항로를 노리는 적 함대를 격퇴하라 (4연전)", minLevel = 10, coins = 3800, fame = 40, xp = 1100, cooldown = 9,
			waves = { { lvOffset = 0, name = "몬순 해적선" }, { lvOffset = 1, name = "무장 다우선", shipId = "dhow" }, { lvOffset = 2, name = "요새 호위함" }, { lvOffset = 3, name = "항로 수비 기함" } } },
		{ id = "war_far_east", region = "far_east", name = "동남아 해협 수비전", summary = "해협을 장악한 해적 연합과의 5연전", minLevel = 14, coins = 5600, fame = 60, xp = 1700, cooldown = 10,
			waves = { { lvOffset = 0, name = "해협 해적선" }, { lvOffset = 1, name = "무장 정크선", shipId = "junk" }, { lvOffset = 1, name = "연합 호위함" }, { lvOffset = 2, name = "해적 연합 전열함", shipId = "galleon" }, { lvOffset = 4, name = "해협 총두목선" } } },
		{ id = "war_pacific", region = "pacific", name = "태평양 원정 함대전", summary = "먼바다에서 적 원정 함대를 맞아 싸우는 5연전", minLevel = 18, coins = 8500, fame = 90, xp = 2600, cooldown = 12,
			waves = { { lvOffset = 1, name = "원정 정찰함" }, { lvOffset = 2, name = "원정 호위함" }, { lvOffset = 2, name = "원정 보급 전열함", shipId = "fluyt" }, { lvOffset = 3, name = "원정 기함" }, { lvOffset = 5, name = "원정 총사령선" } } },
		-- 보물선 회수: 기존 카리브 작전과 별개이며 마지막 보물선은 침몰시키지 않는다.
		{ id = "treasure_convoy", portId = "havana", name = "아바나 보물선 나포", summary = "호위함 2척 돌파 → 마지막 보물선 접현·항복으로 은 보물 회수 (3연전)", minLevel = 7, coins = 2200, fame = 25, xp = 700, cooldown = 8,
			waves = { { lvOffset = 0, name = "보물선단 정찰함", shipId = "caravel" }, { lvOffset = 1, name = "보물선단 호위 갈레온", shipId = "galleon" }, { lvOffset = 2, name = "은 보물선 · 나포 목표", shipId = "carrack", captureRequired = true } } },
		-- [장 이야기 전용] 기존 지역 작전과 보상·파도 규칙은 그대로 보존한다.
		{ id = "war_ch2", region = "europe", portId = "ragusa", questOnly = "ch2_3", name = "유리 항로 봉쇄전", summary = "라구사 앞바다의 원료선 봉쇄 해제", minLevel = 2, coins = 700, fame = 10, xp = 250, cooldown = 6,
			waves = { { lvOffset = -1, name = "사략 초계선" }, { lvOffset = 0, name = "봉쇄 호위함" }, { lvOffset = 1, name = "사략 기함" } } },
		{ id = "war_ch4", region = "far_east", portId = "nagasaki", questOnly = "ch4_3", name = "데지마 해협 수비전", summary = "나가사키 앞바다의 위조 선단 격퇴", minLevel = 14, coins = 5600, fame = 60, xp = 1700, cooldown = 10,
			waves = { { lvOffset = 0, name = "위조 정찰선" }, { lvOffset = 1, name = "무장 정크선", shipId = "junk" }, { lvOffset = 1, name = "선단 호위함" }, { lvOffset = 2, name = "위조 전열함", shipId = "galleon" }, { lvOffset = 4, name = "위조 선단 기함" } } },
		-- [제5~8장 · 2026-11-29] 신화·전설·미스터리·해전 이야기 전용 작전(세 줄 파도 연합)
		{ id = "war_ch5", region = "europe", portId = "bergen", questOnly = "ch5_3", name = "말스트룀 소용돌이전", summary = "레비아탄 소문 뒤에 숨은 고래기름 밀수 선단 격파", minLevel = 5, coins = 1600, fame = 20, xp = 520, cooldown = 6,
			waves = { { lvOffset = -1, name = "소용돌이 약탈선" }, { lvOffset = 0, name = "고래기름 밀수선", shipId = "fluyt" }, { lvOffset = 1, name = "밀수 호위함" }, { lvOffset = 2, name = "검은 등의 거함" } } },
		{ id = "war_ch6", region = "w_africa", portId = "cape_town", questOnly = "ch6_3", name = "희망봉 안개전", summary = "붉은 돛을 단 유령선 사략 선단 격파", minLevel = 7, coins = 2400, fame = 26, xp = 760, cooldown = 7,
			waves = { { lvOffset = 0, name = "안개 속 사략선" }, { lvOffset = 1, name = "등불 끈 호위함" }, { lvOffset = 1, name = "붉은 돛 습격선", shipId = "carrack" }, { lvOffset = 3, name = "붉은 돛의 유령선" } } },
		{ id = "war_ch7", region = "new_world", portId = "havana", questOnly = "ch7_3", name = "가짜 등대 공략전", summary = "은 함대를 삼킨 가짜 등대 해적 선단 격파", minLevel = 9, coins = 3200, fame = 34, xp = 980, cooldown = 8,
			waves = { { lvOffset = 0, name = "난파물 약탈선" }, { lvOffset = 1, name = "해초 바다 매복선" }, { lvOffset = 2, name = "등대 수비 갈레온", shipId = "galleon" }, { lvOffset = 3, name = "은을 실은 해적 기함" } } },
		{ id = "war_ch8a", region = "europe", portId = "lisbon", questOnly = "ch8_2", name = "테주 강 하구 봉쇄 돌파", summary = "리스본 하구를 막은 세 줄 파도 연합 함대 돌파", minLevel = 10, coins = 4000, fame = 42, xp = 1200, cooldown = 8,
			waves = { { lvOffset = 0, name = "봉쇄 초계선" }, { lvOffset = 1, name = "쇠사슬 수비선" }, { lvOffset = 2, name = "연합 호위 전열함", shipId = "galleon" }, { lvOffset = 3, name = "봉쇄 함대 기함" } } },
		{ id = "war_ch8b", region = "europe", portId = "lisbon", questOnly = "ch8_3", name = "대양의 결전", summary = "세 줄 파도 연합 총기함과의 5연전", minLevel = 12, coins = 6000, fame = 70, xp = 1900, cooldown = 10,
			waves = { { lvOffset = 1, name = "연합 전위 함대" }, { lvOffset = 1, name = "레비아탄 깃발 함대" }, { lvOffset = 2, name = "붉은 돛 함대" }, { lvOffset = 3, name = "은빛 갈레온 함대", shipId = "galleon" }, { lvOffset = 5, name = "세 줄 파도 총기함" } } },
	}
	local WAR_BY_ID = {}
	for _, w in WARS do
		WAR_BY_ID[w.id] = w
	end
	local warCooldown = setmetatable({}, { __mode = "k" }) -- 서버가 켜진 동안만 기억하는 의뢰 재도전 대기

	-- 스킬을 쓸 수 없는 이유 (쓸 수 있으면 nil)
	local function skillBlock(state, s)
		if s.techReq and not state.tech[s.techReq] then
			return "연구 필요: " .. D.Tech.Tech[s.techReq].name
		end
		local spDef = s.grantedBy and D.Specialties.SpecialtyById[s.grantedBy]
		if spDef and state.specialty == s.grantedBy and S.Perk.specLevel(state, s.grantedBy) < (s.grantedLevel or 1) then
			return string.format("%s 전문 레벨 %d 필요", spDef.name, s.grantedLevel or 1)
		end
		if s.grantedBy and state.specialty ~= s.grantedBy and not table.find(state.companions, s.grantedBy) then
			local sp = D.Specialties.SpecialtyById[s.grantedBy]
			local co = D.Specialties.CompanionById[s.grantedBy]
			return "필요: " .. (if sp then sp.name .. " 전문 분야" else (if co then co.name .. " 동료" else s.grantedBy))
		end
		return nil
	end

	local function playerFighter(state): any
		local def = S.State.shipDef(state)
		local battleLv = state.careers.battle.level
		local slots = D.Careers.loadoutSlots(battleLv)
		local skills = {}
		for _, id in state.loadout do
			local s = D.Skills.Skills[id]
			if s and skillBlock(state, s) == nil and #skills < slots then
				table.insert(skills, id)
			end
		end
		local bonusHull = S.State.fleetHull(state)
		-- 구매형 호위함은 기존 저장 수량만 사용하며, 소형 브리간틴의 포문을 선단과 같은 60% 비율로 환산한다.
		-- 별도 선체/보상/저장 키는 만들지 않는다.
		local escortCount = math.clamp(math.floor(state.escorts or 0), 0, 3)
		local escortDef = D.Ships.Ships.brigantine
		local escortCannons = if escortDef then math.floor(escortCount * escortDef.cannons * 0.6) else 0
		local trait = def.trait or {}
		local sup: any = S.Cardbook.navalSupport(state) -- 덱의 지식 카드가 자동으로 거드는 효과
		local duty = S.Perk.navalDuty(state, true)
		return {
			name = if #state.fleet > 0 then string.format("우리 선단(%d척)", #state.fleet + 1) else "우리 배",
			hull = state.ship.hull + bonusHull,
			maxHull = def.hull + bonusHull,
			crew = state.ship.crew,
			maxCrew = def.crew,
			cannons = def.cannons + S.State.fleetCannons(state) + escortCannons,
			escortCount = escortCount,
			speed = (def.speed * (1 + (trait.sail or 0)) + sup.speed) * (1 + duty.speed),
			steam = def.steam,
			fuel = if def.steam then (state.cargo.coal or 0) else 0,
			-- [지역별 전투 특화] 서버가 계산한 포격·백병전 결과가 유일한 기준.
			cannonMult = 1 + S.State.techSum(state, "cannonMult") + S.Perk.cannonBonus(state) + S.Shipyard.cannonMult(state) + 0.02 * (battleLv - 1) + sup.cannonMult + (trait.cannon or 0) + duty.cannon,
			meleeMult = 1 + 0.03 * (battleLv - 1) + sup.meleeMult + (trait.melee or 0) + duty.melee,
			pumpReduction = S.State.techSum(state, "pumpReduction") + sup.pump + duty.pump,
			duty = duty,
			cardSupport = sup,
			skills = skills,
			level = battleLv,
		}
	end

	-- 적 레벨: 내 배의 능력치를 해적 레벨로 환산하고, 전투 레벨이 오를수록 조금씩 더 센 적이 나온다. (± 1)
	local function enemyLevel(state, rng)
		local def = S.State.shipDef(state)
		local base = D.Combat.equivalentLevel(def.cannons, def.hull, def.crew) + #state.fleet
		local bonus = math.floor((state.careers.battle.level - 1) / 5)
		return math.max(1, base + bonus + math.floor(rng() * 3) - 1)
	end

	-- 일반 해전과 보스전은 같은 선단 피해 정산을 사용한다.
	local function applyHullDamage(state, battleHull)
		-- 선단의 보태진 선체는 기함이 아니라 선단 전체가 나눠 입는다: 받은 피해를 기함·선단 배에 나눈다
		local bonus = S.State.fleetHull(state)
		local damage = math.max(0, state.ship.hull + bonus - math.floor(battleHull))
		local flagshipShare = if bonus > 0 then math.floor(damage * 0.6) else damage
		state.ship.hull = math.max(1, state.ship.hull - flagshipShare)
		local rest = damage - flagshipShare
		for _, f in state.fleet do
			local take = math.min(rest, math.floor(f.hull * 0.5))
			f.hull = math.max(1, f.hull - take)
			rest -= take
		end
	end

	-- 해전 결과를 상태에 반영한다 (pb: 미리 계산해 둔 전투 결과)
	local function settle(state, msgs, pb)
		applyHullDamage(state, pb.hull)
		state.ship.crew = math.max(1, math.floor(pb.crew))
		local used = pb.startFuel - pb.fuel
		if used > 0 then
			S.State.removeCargo(state, "coal", math.min(used, state.cargo.coal or 0))
		end
		local reward = pb.reward
		if pb.fort then table.insert(msgs, if pb.winner == "a" then "해안 요새 포대 파괴 완료!" else "해안 요새 파괴 실패") end
		if pb.escort then
			local survived = pb.escort.hull > 0 and pb.winner == "a"
			state.lastBattle.escort.hull = pb.escort.hull
			state.lastBattle.escort.status = if survived then "saved" else "failed"
			table.insert(msgs, if survived then string.format("상선 호위 성공! 남은 상선 내구 %d/%d", pb.escort.hull, D.Combat.ESCORT_HULL) else "상선 호위 실패: 상선을 잃었거나 적을 격퇴하지 못했다")
			if not survived and pb.winner == "a" then pb.winner, pb.reason = "draw", "stalemate" end
			state.lastBattle.winner, state.lastBattle.reason = pb.winner, pb.reason
		end
		if pb.huntKind == "smuggler" then
			local captured = pb.winner == "a" and (pb.reason == "boarded" or pb.reason == "surrender")
			state.lastBattle.capture = if captured then "captured" else "failed"
			table.insert(msgs, if captured then "밀수선 나포 성공! 기존 나포 전리품 보너스 적용" elseif pb.winner == "a" then "전투 승리, 그러나 밀수선 나포 실패: 접현 백병전이나 항복이 필요합니다" else "밀수선 나포 실패")
		end
		if pb.winner == "a" then
			S.Perk.settleNavalDuty(state, pb, msgs)
			local coins = if pb.reason == "boarded" or pb.reason == "surrender"
				then math.floor(reward.coins * 1.5)
				else reward.coins
			state.coins += coins
			state.fame += reward.fame
			state.stats.battlesWon += 1
			table.insert(msgs, string.format("승리! 전리품 %d코인, 명성 +%d", coins, reward.fame))
			if math.random() < (if pb.reason == "boarded" or pb.reason == "surrender" then 0.5 else 0.3) then
				S.Cardbook.offerRegional(state, "naval", msgs) -- 해전 승리: 싸운 바다의 지역 카드가 후보에 든다
			end
			for _, line in S.Perk.companionLines(state, "win") do
				table.insert(msgs, line)
			end
			S.State.gainXp(state, "battle", reward.xp, msgs)
			S.Perk.addAffinity(state, 2, msgs)
			return true
		elseif pb.winner == "b" then
			local lost = 0
			local protected = state.insured == true
			if protected then
				state.insured = false
				table.insert(msgs, "보험이 손실을 막아 주었다 (보험 소멸)")
			else
				lost = math.floor(state.coins * 0.1)
				state.coins -= lost
				for goodId, qty in table.clone(state.cargo) do
					S.State.removeCargo(state, goodId, math.floor(qty / 2))
				end
			end
			state.ship.hull = math.max(1, math.floor(S.State.shipDef(state).hull * 0.2))
			state.stats.battlesLost += 1
			table.insert(msgs, if not protected then string.format("패배... 화물 절반과 %d코인을 잃고 간신히 도망쳤다", lost) else "패배... 하지만 보험 덕에 손실은 없었다")
			S.State.gainXp(state, "battle", math.floor(reward.xp / 4), msgs)
			return false
		end
		table.insert(msgs, "승부가 나지 않았다. 서로 물러났다")
		S.State.gainXp(state, "battle", math.floor(reward.xp / 5), msgs)
		return false
	end

	-- [일반 해전 출격] 서버에서 정한 신규 함종만 허용한다. 기존 사략선과 의뢰 보상은 보존한다.
	local HUNT_TYPES = {
		pirate = { name = "해적 습격선", ship = "brigantine", speed = 8, cannon = 0.9, melee = 1.1, skills = { "grapeshot", "broadside", "cutlass_flurry", "pistol_volley" } },
		smuggler = { name = "무장 밀수선", ship = "xebec", speed = 9, cannon = 0.85, melee = 1, skills = { "chain_shot", "broadside", "pistol_volley" } },
		supply = { name = "적 무장 보급선", ship = "fluyt", speed = 5, cannon = 1, melee = 0.9, skills = { "repair", "broadside", "rally" } },
		warship = { name = "적 해군 전열함", ship = "galleon", speed = 6, cannon = 1.15, melee = 0.9, skills = { "broadside", "chain_shot", "pistol_volley" } },
		fort = { name = "해안 요새 포대", speed = 0, cannon = 1.2, melee = 1, skills = { "broadside", "grapeshot" } },
		escort = { name = "상선 습격 해적", ship = "brigantine", speed = 8, cannon = 0.9, melee = 1.1, skills = { "grapeshot", "broadside", "cutlass_flurry", "pistol_volley" } },
	}
	local REGIONAL_HUNT_SHIPS = {
		indian = { pirate = "dhow", smuggler = "pattamar", supply = "baghlah" },
		far_east = { pirate = "prau", smuggler = "sekibune", supply = "junk" },
		new_world = { pirate = "brigantine", smuggler = "privateer", supply = "carrack" },
		pacific = { pirate = "prau", smuggler = "brigantine", supply = "manila_galleon" },
	}
	-- 기존 해전 판정과 정산 경로를 그대로 사용한다.
	local function encounter(state, ctx, msgs, deferred, wave)
		local enemyLv = math.max(1, enemyLevel(state, ctx.rng) + (if wave then wave.lvOffset or 0 else 0))
		local enemy = D.Combat.pirate(enemyLv, ctx.rng)
		local enemyShipId = wave and wave.shipId
		local kind = wave and wave.huntKind
		local profile = kind and HUNT_TYPES[kind]
		if profile then
			local port = D.Ports.Ports[state.portId]
			local region = port and D.Regions.of(port)
			local regional = region and REGIONAL_HUNT_SHIPS[region.id]
			enemyShipId = (regional and regional[kind]) or profile.ship
			enemy.name = profile.name .. " · " .. enemy.name
			enemy.speed, enemy.cannonMult, enemy.meleeMult = profile.speed, profile.cannon, profile.melee
			enemy.skills = table.clone(profile.skills)
		elseif wave and wave.name then
			enemy.name = wave.name
		end
		local me = playerFighter(state)
		if kind == "fort" then
			enemy.name = profile.name
			enemy.hull = math.floor(enemy.hull * 1.4)
			enemy.maxHull = enemy.hull
		end
		local result = D.Combat.run(me, enemy, ctx.rng, kind == "fort")
		-- 카드 대결: 시드와 두 배의 능력을 클라이언트에 알려 주고, 승패는 카드 대결 기록을 서버가 다시 돌려 정한다.
		local card = {
			seed = math.floor(ctx.rng() * 1000000) + 1,
			my = { cannons = me.cannons, cannonMult = me.cannonMult, crew = me.crew, level = me.level },
			foe = { cannons = enemy.cannons, cannonMult = enemy.cannonMult, crew = enemy.crew, level = enemyLv },
		}
		local pb = {
			hull = result.a.hull, fuel = result.a.fuel, startFuel = me.fuel,
			-- 의학 카드: 전투에서 잃은 선원의 일부를 되살린다
			crew = result.a.crew + math.floor(math.max(0, me.crew - result.a.crew) * me.cardSupport.medic),
			winner = result.winner, reason = result.reason, reward = D.Combat.pirateReward(enemyLv),
			fleeChance = math.clamp(0.5 + (me.speed - enemy.speed) * 0.08, 0.15, 0.9),
			startHull = state.ship.hull, startCrew = state.ship.crew, medic = me.cardSupport.medic,
			duty = me.duty,
			job = if wave then wave.job else nil,
			fort = kind == "fort",
			escort = if kind == "escort" then { hull = D.Combat.escortHull(result.rounds * 10) } else nil,
			huntKind = kind,
			cardAcquisitionId = wave and wave.cardAcquisitionId or nil,
		}
		-- 해상전은 카드 대결 없이 원래 전투 판정을 따른다 (카드 대결은 주점의 지식 카드 배틀에서만 한다)
		state.lastBattle = { log = result.log, winner = result.winner, reason = result.reason, enemy = enemy.name, enemyShipId = enemyShipId, enemyKind = kind, capture = if kind == "smuggler" then "pending" else nil, canFlee = deferred == true, pending = deferred == true }
		if pb.escort then
			state.lastBattle.escort = { hull = D.Combat.ESCORT_HULL, maxHull = D.Combat.ESCORT_HULL, shipId = "fluyt", status = "pending" }
		end
		if deferred then
			-- 실시간 해전: 클라이언트가 두 배의 능력으로 직접 싸운다. 서버는 끝난 뒤 결과가 말이 되는지만 확인한다.
			local keep = function(f)
				return { name = f.name, hull = f.hull, maxHull = f.maxHull, crew = f.crew, maxCrew = f.maxCrew, cannons = f.cannons, speed = f.speed, cannonMult = f.cannonMult, meleeMult = f.meleeMult, pumpReduction = f.pumpReduction, level = f.level, steam = f.steam, fuel = f.fuel, skills = table.clone(f.skills), duty = f.duty, escortCount = f.escortCount }
			end
			pb.sim = { me = keep(me), foe = keep(enemy), done = false }
			state.lastBattle.sim = { me = pb.sim.me, foe = pb.sim.foe }
		end
		table.insert(msgs, if wave then string.format("적 '%s'(Lv.%d)와 교전!", enemy.name, enemyLv) else string.format("사략선 '%s'(Lv.%d)와 조우!", enemy.name, enemyLv))
		if pb.fort then table.insert(msgs, "작전 목표: 해안 요새 포대를 포격으로 파괴하세요. 접현 백병전은 불가능합니다") end
		if pb.escort then table.insert(msgs, "호위 목표: 상선이 침몰하기 전에 습격 해적을 격퇴하세요") end
		if kind == "smuggler" then
			table.insert(msgs, "나포 목표: 밀수선을 침몰시키지 말고 접현 백병전 또는 항복으로 제압하세요")
		end
		if wave and wave.captureRequired then
			table.insert(msgs, "작전 목표: 은 보물선을 침몰시키지 말고 접현 백병전 또는 항복으로 나포하세요")
		end
		for _, info in me.duty.entries do
			if info.field ~= "repair" and info.field ~= "medic" and info.field ~= "morale" and info.field ~= "supplies" then
				table.insert(msgs, string.format("%s · 해전 패시브 %s", D.Specialties.CompanionById[info.id].name, info.name))
			end
		end
		if #me.cardSupport.lines > 0 then
			table.insert(msgs, "카드 지원: " .. table.concat(me.cardSupport.lines, " · "))
		end
		for _, line in S.Perk.companionLines(state, "battle") do
			table.insert(msgs, line)
		end
		if deferred then
			state.pendingBattle = pb
			return nil
		end
		return settle(state, msgs, pb)
	end

	-- 보류된 해전 처리. flee면 도망을 시도한다.
	local function resolve(state, ctx, flee)
		local pb = state.pendingBattle
		if not pb then
			return false, "진행 중인 해전이 없어요"
		end
		if flee and (pb.bossId or not pb.fleeChance) then
			return false, "이 전투에서는 도망칠 수 없어요"
		end
		-- [정산 표시] 지급 권한은 그대로 두고 정산 전후 실제 상태만 기록한다.
		local report = { hullBefore = state.ship.hull, crewBefore = state.ship.crew, coinsBefore = state.coins, fameBefore = state.fame }
		state.pendingBattle = nil
		local msgs = {}
		if flee then
			if ctx.rng() < pb.fleeChance then
				state.lastBattle.fled = true
				if pb.escort then state.lastBattle.escort.status = "failed" end
				if pb.huntKind == "smuggler" then state.lastBattle.capture = "failed" end
				state.lastBattle.pending = false
				state.war = nil
				state.ship.hull = math.max(1, math.floor(state.ship.hull * 0.9))
				table.insert(msgs, "도망 성공! 추격을 따돌렸다 (선체 약간 손상)")
				state.lastBattle.settlement = { hullBefore = report.hullBefore, hullAfter = state.ship.hull, crewBefore = report.crewBefore, crewAfter = state.ship.crew, coinsDelta = state.coins - report.coinsBefore, fameDelta = state.fame - report.fameBefore, outcome = "fled" }
				return true, table.concat(msgs, "\n")
			end
			table.insert(msgs, "도망 실패! 해적에게 따라잡혔다")
			state.lastBattle.fled = false
		end
		state.lastBattle.pending = false
		if pb.bossId then
			S.Boss.settlePending(state, pb, msgs)
		else
			settle(state, msgs, pb)
			if pb.localBountyId then S.Harbor.recordBountyHunt(state,pb) end
			if pb.cardAcquisitionId and S.Quest.recordCardNaval(state,pb) then
				table.insert(msgs, "카드 획득 항로 · 해전 완료")
			end
			if pb.job and pb.winner == "a" then
				S.Tavern.settleHunt(state, pb.job, msgs)
			elseif pb.job then
				S.Tavern.failHunt(state, pb.job, msgs)
			end
			-- 대규모 해전 의뢰 중이면 다음 파도로 잇거나 작전을 끝낸다
			local war = state.war
			local def = war and WAR_BY_ID[war.id]
			if def then
				local wave = def.waves[war.wave]
				local captureRequired = wave and wave.captureRequired == true
				local captured = pb.winner == "a" and (pb.reason == "boarded" or pb.reason == "surrender")
				if pb.winner == "a" and captureRequired and not captured then
					state.war = nil
					table.insert(msgs, "작전 실패: 보물선 나포에 실패하여 은 보물을 회수하지 못했다. 작전 보상 없음")
				elseif pb.winner == "a" then
					if captureRequired then table.insert(msgs, "보물선 나포 성공! 은 보물 회수 완료") end
					if war.wave < #def.waves then
						war.wave += 1
						war.next = true
						table.insert(msgs, string.format("작전 %d/%d파도 돌파! 다음 적이 나타난다", war.wave - 1, #def.waves))
					else
						state.coins += def.coins
						state.fame += def.fame
						S.State.gainXp(state, "battle", def.xp, msgs)
						-- [해역별·이야기 함대전 기록] 해역 키와 함대전 id 키를 함께 올린다. 해상·이야기 퀘스트가 읽는다.
						D.Quests.Kit.recordWar(state, def)
						warCooldown[state] = warCooldown[state] or {}
						warCooldown[state][def.id] = state.day
						state.war = nil
						table.insert(msgs, string.format("작전 성공! '%s' 완수 — 보상 %d코인, 명성 +%d", def.name, def.coins, def.fame))
					end
				else
					state.war = nil
					table.insert(msgs, string.format("작전 실패. '%s'는 다음 기회에", def.name))
				end
			end
		end
		state.lastBattle.settlement = { hullBefore = report.hullBefore, hullAfter = state.ship.hull, crewBefore = report.crewBefore, crewAfter = state.ship.crew, coinsDelta = state.coins - report.coinsBefore, fameDelta = state.fame - report.fameBefore, outcome = pb.winner, reason = pb.reason }
		return true, table.concat(msgs, "\n")
	end

	function handlers.Hunt(state, p, ctx)
		local kind = if type(p) == "table" then p.kind else nil
		local acquisition = if type(p) == "table" then p.cardAcquisitionId else nil
		local bountyId=type(p)=="table" and p.bountyId
		if bountyId and (acquisition~=nil or state.pendingBattle or state.war or not S.Harbor.bountyHuntReady(state,bountyId)) then
			return false,"이 항구 게시판의 출격 대상이 아니에요"
		end
		local huntQuestId=type(p)=="table" and p.questId
		local huntQuest=type(huntQuestId)=="string" and D.Quests.ById[huntQuestId]
		if huntQuestId~=nil and huntQuestId~=false and (bountyId or acquisition~=nil or state.pendingBattle or state.war or not S.Quest.readyForAction(state,huntQuest,"hunt")) then
			return false,"이야기의 출격 장소와 앞 단계부터 확인해 주세요"
		end
		if acquisition ~= nil and (state.pendingBattle or state.war or not S.Quest.cardNavalRoute(state, acquisition, kind)) then
			return false, "지정 해전이 아니거나 다른 해전이 진행 중이에요"
		end
		if kind ~= nil and (type(kind) ~= "string" or not HUNT_TYPES[kind]) then return false, "알 수 없는 출격 대상이에요" end
		if state.pendingBattle then
			resolve(state, ctx, false)
		end
		state.war = nil -- 따로 출격하면 대규모 해전 작전은 접는다
		local def = S.State.shipDef(state)
		if state.ship.hull < def.hull * 0.3 then
			return false, "선체가 너무 손상됐어요. 수리가 필요해요"
		end
		local msgs = {}
		if huntQuest then S.Quest.beginAction(state,huntQuest,"hunt") end
		S.State.advanceDays(state,1)
		encounter(state,ctx,msgs,true,if kind then {huntKind=kind,cardAcquisitionId=acquisition} else nil)
		if bountyId then S.Harbor.beginBountyHunt(state,bountyId,state.pendingBattle) end
		return true, table.concat(msgs, "\n")
	end

	-- 해전 기동 점수: 포탄 낙하 경고를 피한 만큼 명성 보너스(전투 결과와는 무관, 한 전투에 한 번, 최대 +4)
	function handlers.BattleFlair(state, p)
		local lb = state.lastBattle
		if not lb or lb.flairClaimed or lb.pending then
			return false, ""
		end
		lb.flairClaimed = true
		local score = if type(p) == "table" and type(p.score) == "number" and p.score == p.score then math.clamp(math.floor(p.score), 0, 400) else 0
		local fame = math.min(4, score // 60)
		if fame <= 0 then
			return true, ""
		end
		state.fame += fame
		return true, string.format("멋진 기동! 명성 +%d", fame)
	end

	-- 카드 대결 결과: 플레이어의 행동 기록을 같은 시드로 처음부터 다시 돌려 승패를 정한다. (카드에서 이기면 전체 승리)
	function handlers.CardBattle(state, p)
		local pb = state.pendingBattle
		if not pb or not pb.card or pb.cardDone then
			return false, "진행 중인 카드 대결이 없어요"
		end
		local actions = type(p) == "table" and p.actions
		if type(actions) ~= "table" or #actions > 200 then
			return false, "잘못된 요청"
		end
		for _, a in actions do
			if type(a) ~= "table" or type(a[1]) ~= "string" then
				return false, "잘못된 요청"
			end
		end
		local c = pb.card
		local r = D.BoardingCards.replay("gunnery", c.seed, { fighter = c.my, deckCards = deckCache[state], faction = deckFaction[state], book = S.Cardbook.deckSpec(state) }, { fighter = c.foe, boss = c.boss }, actions)
		if not r then
			return false, "카드 기록이 규칙에 맞지 않아요"
		end
		pb.cardDone = true
		local lost, took = r.wins.foe, r.wins.me -- 내가 잃은 판 수, 내가 딴 판 수
		pb.hull = math.max(1, math.floor(pb.startHull * (1 - 0.15 * lost)))
		pb.crew = math.max(1, math.floor(pb.startCrew * (1 - 0.1 * lost)))
		if r.winner == "me" then
			pb.winner = "a"
			pb.reason = if lost == 0 then "surrender" else "boarded"
		elseif r.winner == "foe" then
			pb.winner = "b"
			pb.reason = "sunk"
		else
			pb.winner = "draw"
			pb.reason = "stalemate"
		end
		local lb = state.lastBattle
		if lb then
			lb.winner, lb.reason, lb.cardRounds = pb.winner, pb.reason, { me = took, foe = lost }
		end
		return true, ""
	end

	local function warBlock(state, def)
		if state.careers.battle.level < def.minLevel then
			return string.format("전투 Lv.%d 필요", def.minLevel)
		end
		local last = warCooldown[state] and warCooldown[state][def.id]
		if last and state.day - last < def.cooldown then
			return string.format("%d일 뒤에 다시 받을 수 있어요", def.cooldown - (state.day - last))
		end
		if state.ship.hull < S.State.shipDef(state).hull * 0.6 then
			return "선체를 수리한 뒤 나서세요 (60% 이상 필요)"
		end
		if def.questOnly and not S.Quest.readyForAction(state,D.Quests.ById[def.questOnly],"war") then
			return "이야기의 앞 단계와 출전 장소 조건을 확인해 주세요"
		end
		if def.portId and state.portId ~= def.portId then
			return (if def.questOnly then "이야기 작전 출전 장소: " else "작전 출전 장소: ") .. D.Ports.Ports[def.portId].name
		end
		if def.region then
			local port = D.Ports.Ports[state.portId]
			local here = port and D.Regions.of(port)
			if not here or here.id ~= def.region then
				local want = "그 해역"
				for _, r in D.Regions.List do
					if r.id == def.region then
						want = r.name
					end
				end
				return "이 의뢰는 " .. want .. "의 항구에서만 받을 수 있어요"
			end
		end
		return nil
	end

	function handlers.WarStart(state, p, ctx)
		local def = type(p) == "table" and type(p.id) == "string" and WAR_BY_ID[p.id]
		if not def then
			return false, "알 수 없는 의뢰예요"
		end
		if state.pendingBattle then
			resolve(state, ctx, false)
		end
		if state.war then
			return false, "이미 작전 중이에요"
		end
		local block = warBlock(state, def)
		if block then
			return false, block
		end
		local questId=type(p.questId)=="string" and p.questId or def.questOnly
		if questId then
			local q=D.Quests.ById[questId]
			if not q or (q.warId~=def.id and not (q.regionId and q.regionId==def.region))
				or (def.questOnly and questId~=def.questOnly) or not S.Quest.beginAction(state,q,"war") then
				return false,"지금 이어갈 이야기의 정확한 해상 작전이 아니에요"
			end
		end
		state.war={id=def.id,wave=1}
		local msgs = { string.format("대규모 해전 의뢰 '%s' 출전! (1/%d파도)", def.name, #def.waves) }
		S.State.advanceDays(state, 1)
		encounter(state, ctx, msgs, true, def.waves[1])
		return true, table.concat(msgs, "\n")
	end

	function handlers.WarNext(state, _p, ctx)
		local war = state.war
		local def = war and WAR_BY_ID[war.id]
		if not def or not war.next or state.pendingBattle then
			return false, "이어갈 작전이 없어요"
		end
		if state.ship.hull < S.State.shipDef(state).hull * 0.25 then
			state.war = nil
			return false, "선체가 너무 상해 작전에서 후퇴했어요. 수리 후 다시 도전하세요"
		end
		war.next = false
		local msgs = { string.format("작전 계속! (%d/%d파도)", war.wave, #def.waves) }
		encounter(state, ctx, msgs, true, def.waves[war.wave])
		return true, table.concat(msgs, "\n")
	end

	-- 화면에 보여 줄 의뢰 목록과 진행 상황
	local function warView(state)
		local list = {}
		local port=D.Ports.Ports[state.portId]
		local here=port and D.Regions.of(port)
		local names={}
		for _, region in D.Regions.List do names[region.id]=region.name end
		for _, w in WARS do
			if w.questOnly and not state.quests.active[w.questOnly] then
				continue -- 이야기 전용 함대전은 해당 이야기 진행 중에만 보인다
			end
			-- [작전 시각화] 목표와 보상은 실제 전투 정본에서만 읽는다.
			local stages = {}
			for _, stage in w.waves do
				table.insert(stages, { name = stage.name, captureRequired = stage.captureRequired == true })
			end
			local last = warCooldown[state] and warCooldown[state][w.id]
			local cooldownRemaining = if last then math.max(0, w.cooldown - (state.day - last)) else 0
			table.insert(list, { id = w.id, name = w.name, summary = w.summary, waves = #w.waves, coins = w.coins, fame = w.fame, xp = w.xp, stages = stages, cooldownRemaining = cooldownRemaining, minLevel = w.minLevel, region = w.region, portId = w.portId, regionName = names[w.region],
				atPort = (not w.portId or w.portId==state.portId) and (not w.region or (here and here.id==w.region))==true,
				blocked = warBlock(state, w) })
		end
		local war = state.war
		local def = war and WAR_BY_ID[war.id]
		if not def then return list, nil end
		-- wave는 진행 또는 다음 차수다. 실제 승리 완료 수는 항상 wave - 1.
		local stage = def.waves[war.wave]
		return list, { id = def.id, name = def.name, wave = war.wave, total = #def.waves, completed = math.clamp(war.wave - 1, 0, #def.waves), next = war.next == true, currentTarget = stage and stage.name, captureRequired = stage and stage.captureRequired == true or false }
	end

	-- 실시간 해전 결과: 클라이언트가 직접 싸운 결과를 보내오면 서버는 그 시간에 낼 수 있는 피해인지만 확인한다.
	-- 말이 안 되는 보고는 버리고 서버가 미리 돌려 둔 자동 해전 결과를 쓴다.
	function handlers.NavalResult(state, p)
		local pb = state.pendingBattle
		local sim = pb and pb.sim
		if not sim or sim.done then
			return false, "진행 중인 실시간 해전이 없어요"
		end
		sim.done = true
		-- 거부 사유를 상태에 남긴다 (정당한 승리가 거부되어 '이겨도 패배'가 되는지 추적)
		local function reject(msg: string)
			state.lastNavalReject = { msg = msg, winner = p and p.winner, elapsed = p and p.elapsed, meHull = p and p.meHull, foeHull = p and p.foeHull }
			return false, msg
		end
		if type(p) ~= "table" then
			return false, "잘못된 요청"
		end
		local function num(v, lo, hi): number
			if type(v) ~= "number" or v ~= v then
				return -1
			end
			return math.clamp(v, lo, hi)
		end
		local me, foe = sim.me, sim.foe
		local elapsed = num(p.elapsed, 0, 900)
		local meHull = num(p.meHull, 0, me.maxHull)
		local foeHull = num(p.foeHull, 0, foe.maxHull)
		local meCrew = num(p.meCrew, 0, me.maxCrew)
		local foeCrew = num(p.foeCrew, 0, foe.maxCrew)
		if elapsed < 0 or meHull < 0 or foeHull < 0 or meCrew < 0 or foeCrew < 0 then
			return reject("잘못된 보고")
		end
		-- 그 시간 동안 낼 수 있는 피해보다 많이 줬다고 하면 거부
		-- (내가 입은 피해는 이미 입은 선체 손상에서 시작하므로 전투 시작 때의 선체를 기준으로 본다)
		-- 검증 여유 1.6배: 카드·동료 보너스와 프레임 오차 때문에 정당한 승리가 거부되지 않게 한다
		local LEEWAY = 1.6
		local toFoe = (D.Combat.maxHullDamage(me, elapsed) + 1) * LEEWAY
		local toMe = (D.Combat.maxHullDamage(foe, elapsed) + 1) * LEEWAY
		if (foe.hull - foeHull) > toFoe or (me.hull - meHull) > toMe then
			return reject("보고가 규칙에 맞지 않아요")
		end
		-- 포격으로 줄어드는 선원은 선체 피해의 일부뿐이다
		if (foe.crew - foeCrew) > toFoe * 0.25 + 1 or (me.crew - meCrew) > toMe * 0.25 + 1 then
			if not (type(p.board) == "table") then
				return reject("보고가 규칙에 맞지 않아요")
			end
		end
		local winner, reason = p.winner, p.reason
		if winner ~= "a" and winner ~= "b" and winner ~= "draw" then
			return reject("잘못된 보고")
		end
		if pb.fort and p.board ~= nil then return reject("요새는 포격으로만 파괴할 수 있어요") end
		if p.board and type(p.board) == "table" and type(p.board.seed) == "number" then
			-- 접현: 서버가 같은 시드로 백병전을 다시 돌려 승패와 선원 수를 정한다
			local mc = num(p.board.meCrew, 1, me.maxCrew)
			if mc < 0 then
				mc = meCrew
			end
			local fc = num(p.board.foeCrew, 1, foe.maxCrew)
			if fc < 0 then
				fc = foeCrew
			end
			if (foe.crew - fc) > toFoe * 0.25 + 1 or (me.crew - mc) > toMe * 0.25 + 1 then
				return reject("보고가 규칙에 맞지 않아요")
			end
			local a2 = table.clone(me)
			a2.hull, a2.crew = math.max(1, meHull), math.max(1, mc)
			local b2 = table.clone(foe)
			b2.hull, b2.crew = math.max(1, foeHull), math.max(1, fc)
			local r = D.Combat.board(a2, b2, math.floor((p.board.seed :: any) :: number))
			winner, reason = r.winner, r.reason
			meCrew, foeCrew = r.a.crew, r.b.crew
		elseif winner == "a" then
			if foeHull > 0 then
				return reject("승리 보고가 맞지 않아요")
			end
			reason = "sunk"
		elseif winner == "b" then
			if meHull > 0 then
				return reject("패배 보고가 맞지 않아요")
			end
			reason = "sunk"
		else
			reason = "stalemate"
		end
		if winner == "a" and elapsed < 3 then
			return reject("너무 빠른 승리예요")
		end
		if pb.escort then
			pb.escort.hull = D.Combat.escortHull(elapsed)
			state.lastBattle.escort.hull = pb.escort.hull
			if pb.escort.hull <= 0 and winner == "a" then winner, reason = "draw", "stalemate" end
		end
		pb.hull = math.max(1, math.floor(meHull))
		pb.crew = math.max(1, math.floor(meCrew + math.max(0, me.crew - meCrew) * (pb.medic or 0)))
		pb.winner, pb.reason = winner, reason
		local lb = state.lastBattle
		if lb then
			lb.winner, lb.reason = winner, reason
		end
		return true, ""
	end

	function handlers.ResolveBattle(state, p, ctx)
		return resolve(state, ctx, p ~= nil and p.flee == true)
	end

	function handlers.SetLoadout(state, p)
		if type(p.skills) ~= "table" then
			return false, "잘못된 요청"
		end
		local slots = D.Careers.loadoutSlots(state.careers.battle.level)
		local list, seen = {}, {}
		for _, id in p.skills do
			local s = type(id) == "string" and D.Skills.Skills[id]
			if not s or seen[id] then
				return false, "잘못된 스킬이에요"
			end
			local block = S.Battle.skillBlock(state, s)
			if block then
				return false, block
			end
			seen[id] = true
			table.insert(list, id)
		end
		if #list > slots then
			return false, string.format("스킬 슬롯은 %d개예요", slots)
		end
		if #list == 0 then
			return false, "스킬을 하나 이상 장착하세요"
		end
		state.loadout = list
		return true, "자동스킬 우선순위를 저장했어요"
	end

	return { warView = warView, handlers = handlers, deckCache = deckCache, deckFaction = deckFaction, resolve = resolve, skillBlock = skillBlock, playerFighter = playerFighter, applyHullDamage = applyHullDamage, encounter = encounter, enemyLevel = enemyLevel }
end
