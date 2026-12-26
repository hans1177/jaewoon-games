--!nonstrict
-- Perk.luau · 전문 분야·동료·선박 직책의 실제 효과 집계
-- 전문 분야와 동료 효과를 한 곳에서 합산한다. 다른 서비스는 여기서만 보너스를 읽는다.

return function(D, S)
	local handlers = {}
	local Sp = D.Specialties

	local NUMERIC = { "discoverBonus", "coinMult", "speedMult", "sellBonus", "cannonMult", "healMult" }

	local function scaled(perk, k)
		if k == 1 then
			return perk
		end
		local c = table.clone(perk)
		for _, key in NUMERIC do
			if c[key] then
				c[key] = c[key] * k
			end
		end
		return c
	end

	-- 전문 분야 레벨 (아직 한 번도 안 올렸으면 1)
	local function specLevel(state, specId)
		local rec = state.specLevels[specId]
		return if rec then rec.level else 1
	end

	local function affinityOf(state, companionId)
		return state.affinity[companionId] or 0
	end

	-- 해전 직책 패시브: 기존 친밀도·직책 보정과 분리, 적합하게 배치한 동료만 활성.
	-- 소폭의 숙련 보너스(1~3%), 응급 정비·치료는 승리 후 해당 전투 손실에 한해 한 번.
	local DUTY = {
		helm = { name = "항로 조율", effect = "해전 이동 속도", field = "speed" },
		gunner = { name = "정밀 포격", effect = "포격 위력", field = "cannon" },
		mate = { name = "전술 지휘", effect = "백병전 위력", field = "melee" },
		scholar = { name = "피해 분석", effect = "해전 선체 피해 감소", field = "pump" },
		boatswain = { name = "응급 정비", effect = "승리 후 이번 전투 기함 손실 일부 복구", field = "repair" },
		surgeon = { name = "부상자 치료", effect = "승리 후 이번 전투 선원 손실 일부 복구", field = "medic" },
	}
	-- 동료의 해전 지원은 배치된 직책과 별개다. 기존 고유 전문 분야와 선박 직책 추천은 보존한다.
	local COMBAT_PROFESSION = {
		t_priest = "clergy", t_nun = "clergy", t_monk = "clergy", t_bhikkhuni = "clergy", t_pilgrim = "clergy",
		t_purser = "merchant", h_netherlands = "merchant", h_ottoman = "merchant", n_ottoman = "merchant", n_netherlands = "merchant",
		h_england = "scholar", h_japan = "scholar", h_portugal = "helm",
	}
	local COMBAT_SUPPORT = {
		clergy = { name = "위로의 기도", effect = "승리 후 선원 손실에 비례한 사기 회복", field = "morale" },
		merchant = { name = "비상 보급", effect = "승리 후 보급품을 사용해 부상 선원 추가 치료", field = "supplies" },
	}
	local DUTY_THRESHOLDS = { 0, 5, 15, 30, 50 }
	local DUTY_NAMES = { "초보", "숙련", "전문가", "달인", "거장" }
	local function dutyInfo(state, id, companionCombat)
		local station = Sp.CompanionStation[id]
		local profession = if companionCombat then COMBAT_PROFESSION[id] or station else station
		local def = profession and (COMBAT_SUPPORT[profession] or DUTY[profession])
		if not def then return nil end
		local xp = math.clamp((state.companionDutyXp or {})[id] or 0, 0, 50)
		local level = 1
		for i, threshold in DUTY_THRESHOLDS do if xp >= threshold then level = i end end
		local recovery = def.field == "repair" or def.field == "medic" or def.field == "morale" or def.field == "supplies"
		local rate = if recovery then 0.05 + 0.025 * (level - 1) else 0.01 + 0.005 * (level - 1)
		return { id = id, companionName = Sp.CompanionById[id].name, station = station, name = def.name, effect = def.effect, field = def.field, rate = rate,
			level = level, rank = DUTY_NAMES[level], xp = xp, nextXp = DUTY_THRESHOLDS[level + 1],
			active = table.find(state.companions, id) ~= nil and (companionCombat == true or state.stations[station] == id),
			condition = if recovery then "승리 및 해당 손실 발생 시 전투당 1회" else "해전 중 상시" }
	end

	local function navalDuty(state, companionCombat)
		local out = { speed = 0, cannon = 0, melee = 0, pump = 0, repair = 0, medic = 0, morale = 0, supplies = 0, entries = {} }
		local byField = {}
		for _, station in Sp.Stations do
			local id = state.stations[station.id]
			local info = id and dutyInfo(state, id)
			if info and info.active then
				out[info.field] = info.rate
				byField[info.field] = info
			end
		end
		if companionCombat then
			for _, id in state.companions do
				local info = dutyInfo(state, id, true)
				-- 동일 효과는 가장 강한 한 명만 적용해 기존 직책 효과와 이중 가산하지 않는다.
				if info and info.active and info.rate > out[info.field] then
					out[info.field] = info.rate
					byField[info.field] = info
				end
			end
		end
		for _, field in { "speed", "cannon", "melee", "pump", "repair", "medic", "morale", "supplies" } do
			if byField[field] then table.insert(out.entries, byField[field]) end
		end
		return out
	end

	-- 일반 해전과 보스전의 승리 정산에서만 실행. 출격 당시 직책과 실제 손실을 기준으로 한 번 복구.
	local function settleNavalDuty(state, pb, msgs)
		if pb.winner ~= "a" or not pb.duty then return end
		state.companionDutyXp = state.companionDutyXp or {}
		-- 이번 해전 정산의 실제 발동 결과. 저장 키나 클라이언트 보상 권한은 추가하지 않는다.
		local applied = {}
		if state.lastBattle then state.lastBattle.companionSupport = applied end
		local crewLoss = math.max(0, pb.startCrew - state.ship.crew)
		local trained = {}
		for _, info in pb.duty.entries do
			local amount = 0
			if info.field == "repair" then
				amount = math.floor(math.max(0, pb.startHull - state.ship.hull) * info.rate)
				state.ship.hull += amount
			elseif info.field == "medic" then
				amount = math.floor(math.max(0, pb.startCrew - state.ship.crew) * info.rate)
				state.ship.crew += amount
			elseif info.field == "morale" then
				amount = math.min(100 - state.morale, math.floor(crewLoss * info.rate))
				state.morale += amount
			elseif info.field == "supplies" then
				amount = math.min(state.ship.supplies, math.max(0, pb.startCrew - state.ship.crew), math.floor(crewLoss * info.rate))
				state.ship.supplies -= amount
				state.ship.crew += amount
				if amount > 0 and msgs then table.insert(msgs, string.format("%s: 비상 식량을 나누겠소! · 보급품 -%d", info.companionName, amount)) end
			end
			if amount > 0 then
				table.insert(applied, { id = info.id, companionName = info.companionName, name = info.name, field = info.field, amount = amount })
				if msgs then table.insert(msgs, string.format("%s · 패시브 %s +%d", Sp.CompanionById[info.id].name, info.name, amount)) end
			end
			local id = info.id
			local current = dutyInfo(state, id, true)
			if current and current.active and not trained[id] then
				trained[id] = true
				state.companionDutyXp[id] = math.min(50, current.xp + 1)
				local after = dutyInfo(state, id, true)
				if after.level > current.level and msgs then
					table.insert(msgs, Sp.CompanionById[id].name .. " 직책 숙련 " .. after.rank)
				end
			end
		end
	end

	-- 기존 보정의 단일 계산 경로: 능력치 집계와 동료 상세가 같은 값을 읽는다.
	local function companionPerk(state, id)
		local companion = Sp.CompanionById[id]
		if not companion then return nil end
		local seat = nil
		for stId, who in state.stations do
			if who == id then seat = stId end
		end
		local fit = if seat ~= nil and seat == Sp.CompanionStation[id] then Sp.STATION_MATCH else Sp.STATION_MISMATCH
		local affinity = Sp.affinityMult(affinityOf(state, id))
		return scaled(companion.perk, affinity * fit), fit, affinity
	end

	local function activePerks(state)
		local list = {}
		if state.specialty and Sp.SpecialtyById[state.specialty] then
			local k = Sp.levelMult(specLevel(state, state.specialty))
			table.insert(list, scaled(Sp.SpecialtyById[state.specialty].perk, k))
		end
		if state.subSpecialty and Sp.SpecialtyById[state.subSpecialty] and specLevel(state, state.specialty or "") >= Sp.SUB_LEVEL then
			table.insert(list, scaled(Sp.SpecialtyById[state.subSpecialty].perk, Sp.SUB_MULT)) -- 부직업: 절반 효과
		end
		local origin = state.origin and Sp.OriginById[state.origin]
		if origin and origin.perk then
			table.insert(list, origin.perk)
		end
		for _, id in state.companions do
			local perk = companionPerk(state, id)
			if perk then table.insert(list, perk) end
		end
		for _ = 1, state.escorts do
			table.insert(list, { cannonMult = 0.08, speedMult = -0.03 })
		end
		-- [집 시설 효과] 시설 단계 합(시설별 최대 6단계까지만 셈) × 단계당 효과
		local Hm = D.Gear and D.Gear.Homes
		if Hm and Hm.FacilityPerk and state.homes then
			local levels = {}
			for _, home in state.homes do
				for fid, lv in home.facilities or {} do levels[fid] = math.min(6, (levels[fid] or 0) + lv) end
			end
			for fid, lv in levels do
				local base = Hm.FacilityPerk[fid]
				if base and lv > 0 then
					local perk = {}
					for k, val in base do perk[k] = if type(val) == "number" then val * lv else val end
					table.insert(list, perk)
				end
			end
		end
		for _, id in state.gear.equipped do
			local g = D.Gear.ById[id]
			if g then
				table.insert(list, g.perk)
			end
		end
		return list
	end

	local function sum(state, key)
		local total = 0
		for _, p in activePerks(state) do
			total += p[key] or 0
		end
		return total
	end

	local function inFields(fields, field)
		return fields ~= nil and table.find(fields, field) ~= nil
	end

	-- 이 분야 카드를 찾을 확률 보너스
	local function discoverBonus(state, field)
		local total = 0
		for _, p in activePerks(state) do
			if inFields(p.discoverFields, field) then
				total += p.discoverBonus or 0
			end
		end
		return total
	end

	-- 카드 등록 코인 배율 (1 = 그대로)
	local function coinMult(state, field)
		local total = 1
		for _, p in activePerks(state) do
			if inFields(p.coinFields, field) then
				total += p.coinMult or 0
			end
		end
		return total
	end

	-- 중형 이상 배에서 조타수·포술장 자리가 비면 작은 감점
	local function vacancy(state)
		if S.State.shipDef(state).class < 2 then
			return 0, 0
		end
		return (if state.stations.helm then 0 else D.Specialties.VACANT_SPEED), (if state.stations.gunner then 0 else D.Specialties.VACANT_CANNON)
	end

	local function speedMult(state)
		return 1 + (vacancy(state)) + sum(state, "speedMult") + (if S.Knowledge then S.Knowledge.speedBonus(state) else 0) + (if S.Build then S.Build.speedBonus(state) else 0)
	end

	local function sellBonus(state)
		return sum(state, "sellBonus")
	end

	local function cannonBonus(state)
		local _, vc = vacancy(state)
		return vc + sum(state, "cannonMult") + (if S.Knowledge then D.KnowledgeTree.cannonBonus(state) else 0) + (if S.Build then S.Build.cannonBonus(state) else 0) + (if S.Village then S.Village.battleBonus(state) else 0)
	end

	-- [학문 공동 연구] 성장 계열·전문 분야·동료 직업은 서로 다른 축이다.
	-- 선택 전문 분야는 연구 기여만 더한다. 배의 직책은 기존 선박 효과에만 쓰고 육상 연구는 모든 탑승 동료가 돕는다.
	-- 연구할 학문을 직업으로 잠그지 않고 기존 지식/퀘스트/보상 규칙도 유지한다.
	local function researchAssist(state, discId)
		local focus = state.specialty and Sp.SpecialtyById[state.specialty]
		local focusPoint = if focus and table.find(focus.disciplines or {}, discId) then 1 else 0
		local crewPoint, names = 0, {}
		for _, id in state.companions do
			local c = Sp.CompanionById[id]
			if c and table.find(c.disciplines or {}, discId) then
				-- 여러 명이 같은 학문을 돕더라도 중복 가산 폭증을 막는다.
				local base = if affinityOf(state, id) >= 70 then 2 else 1
				local signature = c.finalResearch
				local finalDone = signature and signature.disc == discId and state.quests and state.quests.done and state.quests.done[signature.quest] == true
				crewPoint = math.max(crewPoint, base + (if finalDone then 2 else 0))
				table.insert(names, c.name .. (if finalDone then " · " .. signature.name else ""))
			end
		end
		return focusPoint + crewPoint, names
	end

	-- 전문 분야 경험치: kind 는 카드 분야 또는 "voyage" / "trade"
	local function gainSpec(state, kind, amount, msgs)
		local sp = state.specialty and Sp.SpecialtyById[state.specialty]
		if not sp or amount <= 0 or not table.find(sp.xpOn, kind) then
			return false
		end
		local rec = state.specLevels[sp.id]
		if not rec then
			rec = { level = 1, xp = 0 }
			state.specLevels[sp.id] = rec
		end
		if rec.level >= Sp.MAX_LEVEL then
			return false
		end
		rec.xp += math.floor(amount)
		local up = false
		while rec.level < Sp.MAX_LEVEL and rec.xp >= Sp.xpForNext(rec.level) do
			rec.xp -= Sp.xpForNext(rec.level)
			rec.level += 1
			up = true
			if msgs then
				table.insert(msgs, string.format("%s 전문 레벨 %d!%s", sp.name, rec.level, if rec.level == Sp.SKILL_LEVEL then " (전용 스킬 해금)" else ""))
			end
		end
		if rec.level >= Sp.MAX_LEVEL then
			rec.xp = 0
		end
		return up
	end

	-- 함께하는 동료 모두와 호감도가 오른다. 단계가 오르면 메시지를 남긴다.
	local function addAffinity(state, amount, msgs)
		for _, id in state.companions do
			local c = Sp.CompanionById[id]
			if c then
				local before = affinityOf(state, id)
				local after = math.min(Sp.MAX_AFFINITY, before + amount)
				state.affinity[id] = after
				if msgs and Sp.affinityTier(after) > Sp.affinityTier(before) then
					table.insert(msgs, string.format("%s와(과)의 유대가 깊어졌다 (효과 x%.2f)", c.name, Sp.affinityMult(after)))
				end
			end
		end
	end

	-- 이 직업 계열(xpOn 중 카드 분야)의 발견 카드 수
	local function cardsIn(state, sp)
		local n = 0
		for id in state.discovered do
			local card = D.Cards.ById[id]
			if card and table.find(sp.xpOn, card.field) then
				n += 1
			end
		end
		return n
	end

	local function unlocked(state, sp)
		return sp.free == true or cardsIn(state, sp) >= Sp.UNLOCK_CARDS
	end

	-- 카드를 가장 많이 모은 계열의 직업 (동률이면 표의 앞쪽, 하나도 없으면 nil)
	local function recommend(state, minCards, exceptId)
		local best, bestN = nil, 0
		for _, sp in Sp.Specialties do
			if sp.id ~= exceptId then
				local n = cardsIn(state, sp)
				if n >= minCards and n > bestN then
					best, bestN = sp, n
				end
			end
		end
		return best, bestN
	end

	function handlers.SetSpecialty(state, p)
		local sp = type(p.specialtyId) == "string" and Sp.SpecialtyById[p.specialtyId]
		if not sp then
			return false, "잘못된 전문 분야예요"
		end
		if state.specialty == sp.id then
			return false, "이미 이 분야예요"
		end
		if not unlocked(state, sp) then
			return false, string.format("%s는 관련 카드를 %d장 이상 발견해야 고를 수 있어요 (현재 %d장)", sp.name, Sp.UNLOCK_CARDS, cardsIn(state, sp))
		end
		local fee = if state.specialty and not state.specAuto then Sp.CHANGE_FEE else 0
		if state.coins < fee then
			return false, string.format("분야를 바꾸려면 %d코인이 필요해요", fee)
		end
		state.coins -= fee
		state.specialty = sp.id
		state.specAuto = false
		if state.subSpecialty == sp.id then
			state.subSpecialty = nil
		end
		return true, string.format("전문 분야: %s%s", sp.name, if fee > 0 then string.format(" (-%d코인)", fee) else "")
	end

	-- 부직업: 주직업이 거장(Lv.5)이면 하나 더 고른다 (효과 절반). 같은 id 를 다시 보내면 해제.
	function handlers.SetSubSpecialty(state, p)
		local sp = type(p.specialtyId) == "string" and Sp.SpecialtyById[p.specialtyId]
		if not sp then
			return false, "잘못된 전문 분야예요"
		end
		if not state.specialty or specLevel(state, state.specialty) < Sp.SUB_LEVEL then
			return false, "주직업이 거장(전문 Lv.5)이 되어야 부직업을 가질 수 있어요"
		end
		if sp.id == state.specialty then
			return false, "주직업과 같은 분야는 고를 수 없어요"
		end
		if state.subSpecialty == sp.id then
			state.subSpecialty = nil
			return true, "부직업을 해제했어요"
		end
		if not unlocked(state, sp) then
			return false, string.format("%s는 관련 카드를 %d장 이상 발견해야 해요 (현재 %d장)", sp.name, Sp.UNLOCK_CARDS, cardsIn(state, sp))
		end
		state.subSpecialty = sp.id
		return true, string.format("부직업: %s (효과 절반)", sp.name)
	end

	-- Exact story and chapter proof come from saved server actions, never from the recruit payload.
	local function recruitmentInfo(state, c)
		local rule = Sp.CompanionRecruitment[c.id]
		if not rule then return nil, nil end
		local quest = D.Quests.ById[rule.questId]
		local port = c.homePort and D.Ports.Ports[c.homePort]
		local result = {
			storyId = c.requiresStory, questId = rule.questId, questName = quest and quest.name,
			portId = c.homePort, portName = port and port.name, stage = "ready",
		}
		if table.find(state.companions, c.id) then
			result.stage = "joined"
			return result, nil
		end
		if not quest or not port or quest.portId ~= c.homePort or not c.requiresStory then
			result.stage = "pending"
			return result, "이 동료의 영입 이야기를 준비하고 있어요"
		end
		-- Only previously joined crew can earn affinity. Do not erase their prior entitlement.
		local previouslyJoined = (state.affinity[c.id] or 0) > 0
		if not previouslyJoined then
			if not state.story[c.requiresStory] then
				result.stage = "encounter"
				return result, string.format("%s에서 %s의 사연을 먼저 들어 주세요", port.name, c.name)
			end
			if state.quests.done[rule.questId] ~= true then
				result.stage = "quest"
				return result, string.format("동료 이야기 「%s」를 먼저 끝내 주세요", quest.name)
			end
		end
		if state.portId ~= c.homePort then
			result.stage = "harbor"
			return result, string.format("%s에서 함께 항해하자고 제안하세요", port.name)
		end
		return result, nil
	end

	-- 영입 불가 사유 (가능하면 nil)
	local function recruitBlock(state, c)
		if table.find(state.companions, c.id) then
			return "이미 함께하고 있어요"
		end
		local slots = Sp.slotsFor(S.State.shipDef(state).class)
		if #state.companions >= slots then
			return string.format("이 배에는 동료가 %d명까지 탈 수 있어요 (큰 배일수록 자리가 많아요)", slots)
		end
		local recruitment, storyBlock = recruitmentInfo(state, c)
		if storyBlock then return storyBlock end
		if not recruitment and c.requiresStory and not state.story[c.requiresStory] then
			local port = c.homePort and D.Ports.Ports[c.homePort]
			return string.format("%s 주점에서 이 사람의 사연을 먼저 들어야 해요", port and port.name or "고향")
		end
		if c.nation and c.nation ~= state.nationId then
			return "다른 주인공의 동료예요"
		end
		local origin=Sp.OriginCompanionByNation[state.nationId]
		if origin==c then
			if not state.intro or not state.intro.name then return "먼저 교역소에서 선장 이름을 장부에 올려요" end
			local nation=D.Ports.Nations[state.nationId]
			local home=nation and D.PortEras.startPortFor(nation,state.startYear)
			if home~=state.portId and not D.Facilities.has("tavern",state.portId,S.Harbor.level(state)) then
				return "고향이나 주점이 있는 항구에서 이 동료를 만날 수 있어요"
			end
		end
		if c.scholarId ~= "" and not state.scholarsMet[c.scholarId] then
			return "먼저 이 학자를 만나 지식을 전수받아야 해요"
		end
		if state.fame < c.minFame then
			return string.format("명성 %d 이상이 필요해요", c.minFame)
		end
		if state.coins < c.fee then
			return string.format("%d코인이 필요해요", c.fee)
		end
		return nil
	end

	local seatFor

	function handlers.Recruit(state, p)
		local id = type(p) == "table" and p.companionId
		local c = type(id) == "string" and Sp.CompanionById[id]
		if not c then
			return false, "알 수 없는 동료예요"
		end
		local reason = recruitBlock(state, c)
		if reason then
			return false, reason
		end
		state.coins -= c.fee
		table.insert(state.companions, c.id)
		local seat = seatFor(state, c.id)
		if Sp.OriginCompanionByNation[state.nationId]==c then
			state.allyJoined=true
			state.intro.companion=true
			state.intro.companionDeferred=nil
			return true,string.format("%s이(가) 무료로 합류했다! %s 자리에 앉았다",c.name,Sp.StationById[seat].name)
		end
		return true, string.format("%s이(가) 동료가 되었다! (-%d코인) %s 자리에 앉았다", c.name, c.fee, Sp.StationById[seat].name)
	end

	-- 이 동료를 앉힐 자리: 맞는 직책이 비어 있으면 그 자리, 아니면 처음 빈 자리 (모두 차면 맞는 직책 자리의 주인과 바꾼다)
	function seatFor(state, id)
		local want = Sp.CompanionStation[id] or "boatswain"
		if state.stations[want] == nil then
			state.stations[want] = id
			return want
		end
		for _, st in Sp.Stations do
			if state.stations[st.id] == nil then
				state.stations[st.id] = id
				return st.id
			end
		end
		return want
	end

	-- 동료를 직책에 가장 잘 맞게 한 번에 앉힌다: 맞는 직책 자리를 먼저 채우고, 남은 동료는 빈 자리에 앉힌다.
	function handlers.AutoStations(state, p)
		local mode = p and p.mode or "battle"
		if mode ~= "battle" and mode ~= "trade" and mode ~= "explore" then
			return false, "알 수 없는 배치 목적이에요"
		end
		-- 같은 추천 직책 후보끼리만 비교한다. 점수는 선택용이며 실제 효과나 저장 규칙은 변경하지 않는다.
		local function priority(id)
			local perk = Sp.CompanionById[id].perk
			local affinity = Sp.affinityMult(affinityOf(state, id))
			if mode == "trade" then
				return (perk.sellBonus or 0) * affinity, (perk.speedMult or 0) * affinity, (perk.healMult or 0) * affinity
			elseif mode == "explore" then
				return (perk.discoverBonus or 0) * #(perk.discoverFields or {}) * affinity, (perk.coinMult or 0) * #(perk.coinFields or {}) * affinity, (perk.speedMult or 0) * affinity
			end
			local duty = dutyInfo(state, id)
			return duty and duty.rate or 0, 0, 0
		end
		if #state.companions == 0 then
			return false, "함께하는 동료가 없어요"
		end
		local newSeat, placed = {}, {}
		for _, id in state.companions do
			local want = Sp.CompanionStation[id]
			if want then
				local incumbent = newSeat[want]
				local better = not incumbent
				if incumbent then
					local a, b, d = priority(id)
					local x, y, z = priority(incumbent)
					if a ~= x then better = a > x
					elseif b ~= y then better = b > y
					elseif d ~= z then better = d > z
					else
						local af, bf = affinityOf(state, id), affinityOf(state, incumbent)
						better = af > bf or (af == bf and state.stations[want] == id)
					end
				end
				if better then newSeat[want] = id end
			end
		end
		for _, id in newSeat do placed[id] = true end
		for _, id in state.companions do
			if not placed[id] then
				for _, st in Sp.Stations do
					if newSeat[st.id] == nil then
						newSeat[st.id] = id
						placed[id] = true
						break
					end
				end
			end
		end
		local matched = 0
		for stId, who in newSeat do
			if Sp.CompanionStation[who] == stId then
				matched += 1
			end
		end
		state.stations = newSeat
		return true, string.format("동료 %d명을 앉혔어요 (직책에 딱 맞는 자리 %d명)", #state.companions, matched)
	end

	-- 동료를 다른 자리에 앉힌다. 그 자리에 앉은 동료가 있으면 서로 자리를 바꾼다.
	function handlers.Station(state, p)
		local id = type(p.companionId) == "string" and p.companionId
		local to = type(p.station) == "string" and Sp.StationById[p.station]
		if not id or not to or not table.find(state.companions, id) then
			return false, "함께하고 있지 않은 동료예요"
		end
		local from = nil
		for stId, who in state.stations do
			if who == id then
				from = stId
			end
		end
		if from == to.id then
			return false, "이미 그 자리에 앉아 있어요"
		end
		local other = state.stations[to.id]
		state.stations[to.id] = id
		if from then
			state.stations[from] = other
		end
		local name = Sp.CompanionById[id].name
		local good = Sp.CompanionStation[id] == to.id
		return true, string.format("%s을(를) %s 자리에 앉혔다%s", name, to.name, if good then " (직책에 딱 맞아요, 효과 x1.2)" else " (직책과 달라 효과가 줄어요, x0.6)")
	end

	-- 동료 전체 효과와 직책 변경 미리보기. 실제 집계·자리 교환 함수를 재사용하며 저장 상태는 건드리지 않는다.
	local function fleetPassive(state)
		local totals = {}
		local function add(key, value)
			totals[key] = (totals[key] or 0) + (value or 0)
		end
		for _, id in state.companions do
			local p = companionPerk(state, id)
			if p then
				for _, spec in { {"speedMult", "항해 속도"}, {"sellBonus", "판매 비율"}, {"cannonMult", "상시 포격 위력"}, {"healMult", "질병·사기 하락 감소"} } do
					add(spec[2], p[spec[1]])
				end
				for _, spec in { {"discoverBonus", "discoverFields", "발견 확률"}, {"coinMult", "coinFields", "카드 등록 보상"} } do
					for _, fieldId in p[spec[2]] or {} do
						local field = D.Fields.ById[fieldId]
						add((field and field.name or fieldId) .. " " .. spec[3], p[spec[1]])
					end
				end
			end
		end
		local vs, vc = vacancy(state)
		add("빈 직책 항해 감점", vs)
		add("빈 직책 포격 감점", vc)
		local duty = navalDuty(state)
		for _, def in DUTY do
			add(def.effect, duty[def.field])
		end
		return totals
	end

	local function stationPreview(state, id, station, mode)
		local trial = table.clone(state)
		trial.stations = table.clone(state.stations)
		local ok
		if id == nil and station == nil then
			ok = handlers.AutoStations(trial, { mode = mode })
		else
			ok = handlers.Station(trial, { companionId = id, station = station })
		end
		if not ok then return nil end
		local before, after = fleetPassive(state), fleetPassive(trial)
		local changes = {}
		for label, value in before do
			local nextValue = after[label] or 0
			if math.abs(nextValue - value) > 0.000001 then
				table.insert(changes, { label = label, before = value, after = nextValue })
			end
		end
		for label, value in after do
			if before[label] == nil and math.abs(value) > 0.000001 then
				table.insert(changes, { label = label, before = 0, after = value })
			end
		end
		table.sort(changes, function(a, b) return a.label < b.label end)
		return changes, trial.stations
	end

	-- 동료와 대화: 하루에 한 번 호감도 +2. 호감 단계에 따라 다른 이야기를 한다.
	function handlers.Talk(state, p, ctx)
		local id = p.companionId
		local c = type(id) == "string" and Sp.CompanionById[id]
		if not c or not table.find(state.companions, id) then
			return false, "함께하고 있지 않아요"
		end
		local tier = Sp.affinityTier(affinityOf(state, id))
		local pool = D.CompanionTalk.Talk[id][tier]
		local line = pool[math.min(#pool, math.floor(ctx.rng() * #pool) + 1)]
		local msgs = {}
		local fresh = state.talked[id] ~= state.day
		if fresh then
			state.talked[id] = state.day
			local before = affinityOf(state, id)
			state.affinity[id] = math.min(Sp.MAX_AFFINITY, before + 2)
			table.insert(msgs, "호감도 +2")
			if Sp.affinityTier(state.affinity[id]) > Sp.affinityTier(before) then
				table.insert(msgs, string.format("%s와(과)의 유대가 깊어졌다 (효과 x%.2f)", c.name, Sp.affinityMult(state.affinity[id])))
			end
		else
			table.insert(msgs, "(오늘은 이미 깊은 이야기를 나눴어요)")
		end
		-- 호감 단계가 오른 뒤 처음 대화하면 개인 이야기를 들려준다 (한 번, 보상 포함)
		for t = 2, tier do
			local key = id .. "_" .. t
			local story = D.CompanionTalk.Stories[id] and D.CompanionTalk.Stories[id][t]
			if story and not state.storySeen[key] then
				state.storySeen[key] = true
				line = story.line
				table.insert(msgs, "★ 동료의 이야기")
				if story.coins then
					state.coins += story.coins
					table.insert(msgs, string.format("+%d코인", story.coins))
				end
				if story.fame then
					state.fame += story.fame
					table.insert(msgs, string.format("명성 +%d", story.fame))
				end
				if story.morale then
					state.morale = math.min(100, state.morale + story.morale)
					table.insert(msgs, string.format("사기 +%d", story.morale))
				end
				break
			end
		end
		state.talk = { name = c.name, line = line, note = table.concat(msgs, " · ") }
		local ch = D.CompanionTalk.Choices[id]
		if ch and state.chatted[id] ~= state.day then
			state.talk.pending = id
			state.talk.question = ch.q
			state.talk.options = {}
			for i, o in ch.opts do
				state.talk.options[i] = o.text
			end
		end
		return true, string.format("%s: \"%s\"", c.name, line)
	end

	-- 대화 끝 질문에 대답: 반응과 보상이 대답마다 다르다 (동료마다 하루 한 번)
	function handlers.TalkChoice(state, p)
		local id = state.talk and state.talk.pending
		local ch = id and D.CompanionTalk.Choices[id]
		local o = ch and type(p.index) == "number" and ch.opts[p.index]
		if not o or not table.find(state.companions, id) or state.chatted[id] == state.day then
			return false, "대답할 수 있는 질문이 없어요"
		end
		local c = Sp.CompanionById[id]
		state.chatted[id] = state.day
		local note
		if o.kind == "bond" then
			state.affinity[id] = math.min(Sp.MAX_AFFINITY, affinityOf(state, id) + o.amount)
			note = string.format("호감도 +%d", o.amount)
		elseif o.kind == "coins" then
			state.coins += o.amount
			note = string.format("+%d코인", o.amount)
		elseif o.kind == "fame" then
			state.fame += o.amount
			note = string.format("명성 +%d", o.amount)
		elseif o.kind == "morale" then
			state.morale = math.min(100, state.morale + o.amount)
			note = string.format("사기 +%d", o.amount)
		end
		state.talk = { name = c.name, line = o.reply, note = note }
		return true, string.format("%s: \"%s\"", c.name, o.reply)
	end

	-- ── [집 L-HOME 2026-12-24] 구매·시설 설치/성장·진열. 성장과 진열은 직접 얻은 카드·격파 기록·이야기 유물로만 열린다.
	local function homesData() return D.Gear and D.Gear.Homes end
	local function fieldCount(state, field)
		local n = 0
		for id in state.discovered or {} do
			local c = D.Cards.ById[id]
			if c and c.field == field then n += 1 end
		end
		return n
	end
	local function decorUnlocked(state, d)
		local need = d.need or {}
		if need.field then return fieldCount(state, need.field) >= (need.count or 1) end
		if need.card then return state.discovered[need.card] == true end
		if need.boss then local r = state.bosses and state.bosses[need.boss]; return r ~= nil and (r.defeated or 0) >= 1 end
		if need.quest then return state.quests.done[need.quest] == true end
		if need.gearAny then
			for _, id in state.gear.owned do local g = D.Gear.ById[id]; if g and g.rewardOnly then return true end end
			return false
		end
		return false
	end
	function handlers.BuyHome(state, p)
		local H = homesData()
		local t = H and type(p) == "table" and type(p.typeId) == "string" and H.ById[p.typeId]
		if not t then return false, "알 수 없는 집이에요" end
		local here = state.portId
		state.homes = state.homes or {}
		local cur = state.homes[here]
		if cur and H.ById[cur.type] and H.ById[cur.type].price >= t.price then return false, "이 항구에 이미 같은 급 이상의 집이 있어요" end
		if state.fame < t.minFame then return false, string.format("명성 %d 이상이 필요해요", t.minFame) end
		local cost = t.price - (if cur and H.ById[cur.type] then math.floor(H.ById[cur.type].price * 0.5) else 0)
		if state.coins < cost then return false, string.format("%d코인이 필요해요", cost) end
		state.coins -= cost
		state.homes[here] = { type = t.id, facilities = (cur and cur.facilities) or {}, decor = (cur and cur.decor) or {} }
		return true, string.format("%s을(를) 마련했다 (-%d코인)", t.name, cost)
	end
	function handlers.InstallHomeFacility(state, p)
		local H = homesData()
		local home = state.homes and state.homes[state.portId]
		local f = H and type(p) == "table" and type(p.facilityId) == "string" and H.FacilityById[p.facilityId]
		if not home then return false, "이 항구에 집이 없어요" end
		if not f then return false, "알 수 없는 시설이에요" end
		local t = H.ById[home.type]
		local lv = home.facilities[f.id] or 0
		if lv >= 3 then return false, "이미 최고 단계예요" end
		if lv == 0 then
			local used = 0
			for _ in home.facilities do used += 1 end
			if used >= t.slots then return false, string.format("시설 칸이 가득 찼어요(%d칸)", t.slots) end
		end
		local needCount = f.need[lv + 1] or 0
		if f.field and needCount > 0 and fieldCount(state, f.field) < needCount then
			return false, string.format("%s 단계는 해당 분야 카드 %d장을 직접 발견해야 열려요", f.tiers[lv + 1], needCount)
		end
		local cost = f.price * (lv + 1)
		if state.coins < cost then return false, string.format("%d코인이 필요해요", cost) end
		state.coins -= cost
		home.facilities[f.id] = lv + 1
		return true, string.format("%s → %s (-%d코인)", f.name, f.tiers[lv + 1], cost)
	end
	function handlers.ToggleHomeDecor(state, p)
		local H = homesData()
		local home = state.homes and state.homes[state.portId]
		local d = H and type(p) == "table" and type(p.decorId) == "string" and H.DecorById[p.decorId]
		if not home then return false, "이 항구에 집이 없어요" end
		if not d then return false, "알 수 없는 진열품이에요" end
		local at = table.find(home.decor, d.id)
		if at then table.remove(home.decor, at); return true, d.name .. " 치움" end
		if not decorUnlocked(state, d) then return false, "직접 얻은 기록이 있어야 진열할 수 있어요" end
		if #home.decor >= (H.DecorSlots[home.type] or 6) then return false, "진열 칸이 가득 찼어요" end
		table.insert(home.decor, d.id)
		return true, d.name .. " 진열"
	end


	-- [요리 개발 2026-12-24] 뼈대 레시피 + 변형 하나(바꾸기·더하기·조리법) → 새 레시피. 재료는 소모하지 않는다(보유·직접 생산 재료만).
	local function recipeKitchen(state)
		local home = state.homes and state.homes[state.portId]
		return if home and home.facilities then (home.facilities.kitchen or 0) else 0
	end
	local function recipeHasIng(state, id)
		local RL = D.RecipeLab
		if not RL.tagsOf(id) then return false end
		local sp = string.match(id, "^game:(.+)$")
		if sp then local h = (state.stats :: any).hunted; return h ~= nil and (h[sp] or 0) > 0 end
		if (state.cargo[id] or 0) >= 1 then return true end
		local life = (state.stats :: any).life
		if type(life) == "table" then
			for _, row in life do if type(row) == "table" and (row[id] or 0) > 0 then return true end end
		end
		return false
	end
	-- [이웃 주문서 2026-12-25] 오늘 이 항구 이웃이 부탁한 물건을 건넨다. 돈은 받지 않고 단골 관계만 쌓인다.
	function handlers.DeliverNeighborOrder(state, p)
		local LD = D.LifeDetail
		if not LD or type(p) ~= "table" then return false, "주문서를 열 수 없어요" end
		local day = state.day or 0
		local order
		for _, o in LD.ordersFor(state.stats, state.portId, day, D.Ports.Goods) do
			if tostring(o.id) == tostring(p.id) then order = o end
		end
		if not order then return false, "오늘 그런 주문은 없어요" end
		local st = state.stats :: any
		local rec = st.neighborDone
		if type(rec) ~= "table" or rec.day ~= day or rec.port ~= state.portId then rec = { day = day, port = state.portId, ids = {} }; st.neighborDone = rec end
		if rec.ids[tostring(order.id)] then return false, "이미 건넨 주문이에요" end
		if (state.cargo[order.good] or 0) < order.qty then return false, string.format("%s %d개가 필요해요", order.goodName, order.qty) end
		state.cargo[order.good] -= order.qty
		if state.cargo[order.good] <= 0 then state.cargo[order.good] = nil end
		rec.ids[tostring(order.id)] = true
		st.neighbors = st.neighbors or {}
		local before = st.neighbors[order.npcKey] or 0
		st.neighbors[order.npcKey] = before + 1
		local nowName, oldName = LD.bondName(before + 1), LD.bondName(before)
		return true, string.format("%s에게 %s %d개를 건넸다. \"고마워요, 꼭 필요했어요!\" · 납품 %d회%s", order.npc, order.goodName, order.qty, before + 1,
			if nowName ~= oldName then " · 이제 '" .. nowName .. "' 사이" else "")
	end
	function handlers.RecipeDevelop(state, p)
		local RL = D.RecipeLab
		if not RL or type(p) ~= "table" then return false, "요리 개발을 열 수 없어요" end
		state.recipes = state.recipes or { book = {}, fails = 0 }
		local book = state.recipes.book
		local baseIngs, baseMethod
		local b = type(p.baseKey) == "string" and RL.BaseByKey[p.baseKey]
		if b then
			if not (b.starter or state.discovered["recipe_tavern_" .. b.port]) then return false, "이 기본 레시피는 그 항구 주점에서 먼저 배워야 해요" end
			baseIngs, baseMethod = b.ings, b.method
		else
			for _, r in book do if r.key == p.baseKey then baseIngs, baseMethod = r.ings, r.method break end end
		end
		if not baseIngs then return false, "뼈대 레시피를 고르세요" end
		local ings, method, accent = RL.apply(baseIngs, baseMethod, p.op, tonumber(p.slot), p.ing, p.method)
		if not ings then return false, "바꿀 재료나 조리법을 고르세요" end
		local kitchen = recipeKitchen(state)
		if #ings > RL.maxIngs(kitchen) then return false, string.format("재료는 %d개까지예요(집 부엌을 키우면 늘어나요)", RL.maxIngs(kitchen)) end
		local m = RL.MethodById[method]
		if kitchen < m.kitchen then return false, string.format("%s은(는) 이 항구 집 부엌 %d단계부터 할 수 있어요", m.name, m.kitchen) end
		if accent and not recipeHasIng(state, accent) then return false, "가진 재료(화물·직접 얻은 것)만 쓸 수 있어요" end
		local key = RL.keyOf(ings, method)
		for _, r in book do if r.key == key then return false, "이미 요리책에 있는 레시피예요: " .. r.name end end
		local ok, starsOrKind, line = RL.evaluate(ings, method)
		if not ok then
			state.recipes.fails = (state.recipes.fails or 0) + 1
			state.recipes.lastFail = line
			local salvage = D.LifeDetail and D.LifeDetail.salvage(starsOrKind)
			return false, "실패! " .. line .. (if salvage then "\n♻ " .. salvage else "")
		end
		if #book >= RL.MAX_BOOK then return false, "요리책이 가득 찼어요" end
		local legend = RL.legendFor(key)
		local name = if legend then legend.name else RL.nameFor(ings, method, accent, D.Ports.Goods)
		local rare = RL.isRareGame(ings)
		local culture = D.CultureRegions and D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
		local local_ = RL.palateHit(ings, culture)
		local stars = math.min(3, starsOrKind + (if local_ then 1 else 0) + (if legend then 1 else 0))
		table.insert(book, { key = key, name = name, parent = p.baseKey, ings = ings, method = method, stars = stars, rare = rare, port = state.portId, day = state.day })
		-- 새 레시피 개발 = 직접 요리 1회(생활 퀘스트 진행). 이미 있는 조합·실패는 세지 않는다.
		if D.LifeLog then D.LifeLog.record(state.stats, "cook", "dish", 1) end
		return true, string.format("%s %s %s — %s%s", if legend then "전설의 레시피 발견!" else "새 레시피!", name, string.rep("★", stars), line, if local_ then " 현지인이 반했다!" else "")
	end

	-- [동물 동료 2026-12-24] 사육장 단계 + 직접 사냥 기록으로 들이고, 같은 종 둘로 새끼(능력치 개량)를 얻는다. 코인 소모 없음.
	local function kennelLevel(state)
		local best = 0
		for _, h in state.homes or {} do best = math.max(best, (h.facilities and h.facilities.kennel) or 0) end
		return best
	end
	local function animalsOf(state)
		state.animals = state.animals or { list = {}, seq = 0 }
		return state.animals
	end
	function handlers.AdoptAnimal(state, p)
		local AC = D.AnimalCompanions
		local k = AC and type(p) == "table" and type(p.kind) == "string" and AC.ById[p.kind]
		if not k then return false, "알 수 없는 동물이에요" end
		local an = animalsOf(state)
		if #an.list >= AC.MAX then return false, string.format("사육장이 가득 찼어요(%d마리)", AC.MAX) end
		for _, a in an.list do if a.kind == k.id and a.gen == 1 then return false, "이 종의 첫 동물은 이미 들였어요. 새끼를 얻어 늘려 보세요" end end
		local culture = D.CultureRegions and D.CultureRegions.ofPort(D.Ports.Ports, state.portId)
		local ok, why = AC.canAdopt(k, kennelLevel(state), (state.stats :: any).hunted, culture)
		if not ok then return false, why end
		an.seq += 1
		local id = "a" .. an.seq
		table.insert(an.list, { id = id, kind = k.id, name = k.names[1 + (an.seq - 1) % #k.names], stats = table.clone(k.base), gen = 1, bond = 0, bredDay = -1 })
		if not an.active then an.active = id end
		return true, string.format("%s %s을(를) 들였다", k.name, k.names[1 + (an.seq - 1) % #k.names])
	end
	function handlers.BreedAnimal(state, p)
		local AC = D.AnimalCompanions
		local an = animalsOf(state)
		local a
		for _, x in an.list do if type(p) == "table" and x.id == p.id then a = x end end
		if not a then return false, "동물을 고르세요" end
		if #an.list >= AC.MAX then return false, string.format("사육장이 가득 찼어요(%d마리)", AC.MAX) end
		if a.bredDay == state.day then return false, "오늘은 이미 짝을 지었어요. 다음 날 다시" end
		-- 짝: 고른 개체(같은 무리면 다른 품종도 가능 → 믹스), 안 고르면 같은 품종 중 능력치 합이 가장 높은 개체
		local b
		local ka = AC.ById[a.kind]
		if type(p.partnerId) == "string" then
			for _, x in an.list do if x ~= a and x.id == p.partnerId then b = x end end
			if not b then return false, "짝을 찾을 수 없어요" end
			local kb = AC.ById[b.kind]
			if not (kb and ka and kb.group == ka.group) then return false, "같은 무리(개·맹금류·맹수)끼리만 짝을 지을 수 있어요" end
			if b.bredDay == state.day then return false, "짝도 오늘은 쉬어야 해요" end
		else
			local bs = -1
			for _, x in an.list do if x ~= a and x.kind == a.kind and AC.score(x.stats) > bs then b, bs = x, AC.score(x.stats) end end
		end
		if not b then
			-- 짝이 없으면 같은 품종 기본 혈통의 짝을 사육장에서 들인다(첫 개체만 직접 들인다)
			b = { stats = ka.base, gen = 1 }
		end
		local stats, gen = AC.breed(a, b, state.day * 131 + an.seq * 17 + #an.list)
		an.seq += 1
		-- 품종: 능력치 합이 높은 부모 쪽 품종을 잇고, 다른 품종이면 믹스 표시(부모 품종 둘)
		local kind = if b.kind and AC.score(b.stats) > AC.score(a.stats) then b.kind else a.kind
		local mix = nil
		if b.kind and b.kind ~= a.kind then
			mix = { a.kind, b.kind }
		elseif type(a.mix) == "table" then
			mix = a.mix
		elseif type(b.mix) == "table" then
			mix = b.mix
		end
		local k = AC.ById[kind]
		local name = k.names[1 + (an.seq - 1) % #k.names] .. " " .. gen .. "세"
		table.insert(an.list, { id = "a" .. an.seq, kind = kind, name = name, stats = stats, gen = gen, bond = 0, bredDay = state.day, mix = mix,
			parents = { a.name, b.name or "사육장 기본 혈통" } })
		a.bredDay = state.day
		if b.id then b.bredDay = state.day end
		local parts = {}
		for _, s in AC.STATS do table.insert(parts, AC.STAT_NAMES[s] .. " " .. stats[s]) end
		return true, string.format("새끼 %s(%s) 탄생! %s", name, AC.breedName({ kind = kind, mix = mix, gen = gen }), table.concat(parts, " · "))
	end
	function handlers.SetActiveAnimal(state, p)
		local an = animalsOf(state)
		if type(p) == "table" and p.id == false then an.active = nil; return true, "동물 동료를 사육장에서 쉬게 했다" end
		for _, x in an.list do
			if type(p) == "table" and x.id == p.id then an.active = x.id; return true, x.name .. "을(를) 탐험에 데려간다" end
		end
		return false, "동물을 고르세요"
	end
	function handlers.ReleaseAnimal(state, p)
		local an = animalsOf(state)
		for i, x in an.list do
			if type(p) == "table" and x.id == p.id then
				table.remove(an.list, i)
				if an.active == x.id then an.active = nil end
				return true, x.name .. "을(를) 좋은 주인에게 보냈다"
			end
		end
		return false, "동물을 고르세요"
	end

	function handlers.BuyGear(state, p)
		local g = type(p.gearId) == "string" and D.Gear.ById[p.gearId]
		if not g then
			return false, "알 수 없는 장비예요"
		end
		if table.find(state.gear.owned, g.id) then
			return false, "이미 가지고 있어요"
		end
		if g.rewardOnly then
			return false, "이야기 보상으로만 얻는 유물이에요"
		end
		if state.fame < g.minFame then
			return false, string.format("명성 %d 이상이 필요해요", g.minFame)
		end
		if state.coins < g.price then
			return false, string.format("%d코인이 필요해요", g.price)
		end
		state.coins -= g.price
		table.insert(state.gear.owned, g.id)
		local msg = string.format("%s을(를) 샀다 (-%d코인)", g.name, g.price)
		if #state.gear.equipped < D.Gear.SLOTS then
			table.insert(state.gear.equipped, g.id)
			msg ..= " · 자동으로 장착했다"
		end
		return true, msg
	end

	-- 개인물품 상자는 후보를 먼저 보여 준다. 기존 구매·가격·명성·장착 로직이 금액을 정한다.
	function handlers.GearBoxOpen(state)
		local gear = state.gear
		if gear.itemBox then
			for _, id in gear.itemBox.ids do
				if D.Gear.ById[id] and not table.find(gear.owned, id) then
					return true, "이미 본 후보에서 한 가지를 고르세요"
				end
			end
			gear.itemBox = nil -- 이전 직접 구매 등으로 모든 후보를 이미 보유한 경우만 새 제안.
		end
		local pool = {}
		for _, item in D.Gear.Items do
			if not item.rewardOnly and not table.find(gear.owned, item.id) then table.insert(pool, item) end
		end
		if #pool == 0 then return false, "구매할 새 개인물품이 없어요" end
		table.sort(pool, function(a, b)
			if a.minFame ~= b.minFame then return a.minFame < b.minFame end
			if a.price ~= b.price then return a.price < b.price end
			return a.id < b.id
		end)
		local ids = {}
		for i = 1, math.min(3, #pool) do ids[i] = pool[i].id end
		gear.itemBoxSerial = (gear.itemBoxSerial or 0) + 1
		gear.itemBox = { token = gear.itemBoxSerial, ids = ids }
		return true, "후보의 가격을 확인한 뒤 한 가지를 골라 주세요", gear.itemBox.token
	end

	function handlers.GearBoxBuy(state, p)
		if type(p) ~= "table" or type(p.id) ~= "string" or type(p.token) ~= "number" then return false, "물품을 먼저 골라 주세요" end
		local box = state.gear.itemBox
		local item = D.Gear.ById[p.id]
		if not box or box.token ~= p.token or not table.find(box.ids, p.id) or not item then
			return false, "이미 처리했거나 다른 물품 상자예요"
		end
		if p.price ~= item.price then return false, "물품의 현재 가격을 다시 확인해 주세요" end
		local ok, msg = handlers.BuyGear(state, { gearId = p.id })
		if ok then state.gear.itemBox = nil end
		return ok, msg
	end

	function handlers.ToggleGear(state, p)
		local id = p.gearId
		if type(id) ~= "string" or not table.find(state.gear.owned, id) then
			return false, "가지고 있지 않아요"
		end
		local idx = table.find(state.gear.equipped, id)
		if idx then
			table.remove(state.gear.equipped, idx)
			return true, D.Gear.ById[id].name .. " 해제"
		end
		if #state.gear.equipped >= D.Gear.SLOTS then
			return false, string.format("장비는 %d개까지 장착해요", D.Gear.SLOTS)
		end
		table.insert(state.gear.equipped, id)
		return true, D.Gear.ById[id].name .. " 장착"
	end

	function handlers.Dismiss(state, p)
		local idx = type(p.companionId) == "string" and table.find(state.companions, p.companionId)
		if not idx then
			return false, "함께하고 있지 않아요"
		end
		table.remove(state.companions, idx)
		-- 해고한 동료의 미응답 질문은 닫고 호감·퀘스트·하루 보상 기록은 보존한다.
		if state.talk and state.talk.pending == p.companionId then state.talk = nil end
		for stId, who in state.stations do
			if who == p.companionId then
				state.stations[stId] = nil
			end
		end
		return true, "동료와 헤어졌다. 다시 영입할 수 있다"
	end

	-- 전투 시작/승리 때 동료들이 하는 말
	local function companionLines(state, kind)
		local lines = {}
		for _, id in state.companions do
			local c = Sp.CompanionById[id]
			if c then
				table.insert(lines, string.format("%s: \"%s\"", c.name, if kind == "win" then c.winLine else c.battleLine))
			end
		end
		return lines
	end

	return {
		homeDecorUnlocked = decorUnlocked,
		homeFieldCount = fieldCount,
		handlers = handlers,
		companionLines = companionLines,
		companionPerk = companionPerk,
		fleetPassive = fleetPassive,
		stationPreview = stationPreview,
		dutyInfo = dutyInfo,
		navalDuty = navalDuty,
		settleNavalDuty = settleNavalDuty,
		gainSpec = gainSpec,
		researchAssist = researchAssist,
		cardsIn = cardsIn,
		specUnlocked = unlocked,
		recommendSpec = recommend,
		addAffinity = addAffinity,
		specLevel = specLevel,
		affinityOf = affinityOf,
		discoverBonus = discoverBonus,
		coinMult = coinMult,
		speedMult = speedMult,
		vacancy = vacancy,
		sellBonus = sellBonus,
		cannonBonus = cannonBonus,
		recruitBlock = recruitBlock,
	recruitmentInfo = recruitmentInfo,
		-- 의사 동료: 열병·괴혈병·사기 하락을 줄이는 비율 (최대 80%)
		seatFor = function(state, id)
			return seatFor(state, id)
		end,
		healReduction = function(state)
			return math.min(0.8, sum(state, "healMult"))
		end,
	}
end
