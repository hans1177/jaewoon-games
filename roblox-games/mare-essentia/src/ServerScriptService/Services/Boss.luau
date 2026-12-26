--!nonstrict
-- 해상 전설은 서버에 남은 수기와 실제 항적을 사용하고, 전투·보상은 기존 정산을 따른다.

return function(D, S)
	local handlers = {}

	-- 도전할 수 없는 이유 (가능하면 nil)
	local function blockReason(state, boss, atSea)
		if not atSea and not table.find(boss.portIds, state.portId) then
			return "이 해역에서는 만날 수 없어요"
		end
		if state.careers.battle.level < boss.minBattleLevel then
			return string.format("전투 Lv.%d 필요", boss.minBattleLevel)
		end
		local rec = state.bosses[boss.id]
		if rec then
			local wait = rec.lastDay + boss.cooldownDays - state.day
			if wait > 0 then
				return string.format("%d일 뒤에 다시 나타나요", wait)
			end
		end
		local def = S.State.shipDef(state)
		if state.ship.hull < def.hull * 0.5 then
			return "선체를 수리한 뒤 항해하세요"
		end
		return nil
	end

	local function definition(id)
		return if type(id) == "string" then D.Bosses.ById[id] else nil
	end

	local function storyFor(boss)
		return D.Bosses.Stories and D.Bosses.Stories[boss.id]
	end

	local function record(state, id)
		local rec = state.bosses[id]
		if not rec then
			rec = { defeated = 0, lastDay = -1e6 }
			state.bosses[id] = rec
		end
		return rec
	end

	-- 1. 항해일지에 단서를 기록한다. 떠도는 유령선에는 정해진 항구를 요구하지 않는다.
	function handlers.ReadSeaLegend(state, p)
		local boss = definition(p.bossId)
		local story = boss and storyFor(boss)
		if not story then return false, "기록에 없는 바다 전설이에요" end
		local rec = state.bosses[boss.id]
		if rec and rec.legend then return false, "이미 항해일지에 단서가 있어요" end
		if rec and rec.defeated > 0 then return false, "이미 승리 항적이 기록된 전설이에요" end
		if not story.atSeaOnly and not table.find(boss.portIds, state.portId) then
			return false, "이 전설의 해역에 있는 항구에서 수기를 읽을 수 있어요"
		end
		record(state, boss.id).legend = { cluePort = if story.atSeaOnly then nil else state.portId }
		return true, string.format("【%s】 %s", story.title, story.clue)
	end

	-- 2. 지도 선택만으로 완료되지 않는다. 실제 입항 또는 바다에서의 목격을 기록한다.
	local function recordStoryVoyage(state, fromId, toId, msgs)
		for _, boss in D.Bosses.Bosses do
			local story = storyFor(boss)
			local rec = state.bosses[boss.id]
			local legend = rec and rec.legend
			if story and not story.atSeaOnly and legend and not legend.to and rec.defeated == 0
				and table.find(boss.portIds, toId) then
				legend.from, legend.to = fromId, toId
				table.insert(msgs, string.format("【%s】 수기에 적힌 항적을 확인했다. 항해일지에서 조우를 이어갈 수 있어요.", story.title))
			end
		end
	end

	-- 기존 우연 조우는 살아 있다. 항해 사건 자체가 수기와 목격의 근거다.
	local function recordSeaSighting(state, id, fromId, toId, startsFight, msgs)
		local boss = definition(id)
		local story = boss and storyFor(boss)
		if not story then return end
		local rec = record(state, id)
		if not rec.legend then
			rec.legend = {}
			if rec.defeated == 0 then
				table.insert(msgs, string.format("【%s】 방금의 목격으로 전설 수기를 항해일지에 남겼다.", story.title))
			end
		end
		rec.legend.from, rec.legend.to, rec.legend.sighted = fromId, toId, true
		if startsFight then state.seaBoss = id end
	end

	local function canFollow(state, boss, rec, atSea)
		if atSea then return nil end
		local story = storyFor(boss)
		if not story then return "기록에 없는 바다 전설이에요" end
		if story.atSeaOnly then return "항해 중 안개 속에서 실제로 만났을 때만 이어갈 수 있어요" end
		if not rec or (rec.defeated == 0 and not (rec.legend and rec.legend.to)) then
			return "항해일지에서 단서를 읽고 해당 해역으로 항해하세요"
		end
		return nil
	end

	-- 보스 전투와는 별개로, 실제 서재에 보고한 지식을 후일담 장부로 편찬한다.
	local function studyInfo(state, boss, rec)
		local id = D.CardBook.BOSS_CARD[boss.id]
		if not id or not rec or rec.defeated < 1 then return nil end
		local owned=state.cardbook and state.cardbook.owned
		local source="sea-study:"..boss.id
		local pending=state.stats.storyBattleRewards and state.stats.storyBattleRewards[source]~=nil
		local done=not pending and ((owned and (owned[id] or 0)>0) or (rec.legend and rec.legend.studyDone==true))
		local reported = state.reported and state.reported[boss.cardId] == true or false
		local atScholar=D.Facilities.has("scholar",state.portId,S.Harbor.level(state))
		local withinRegion=table.find(boss.portIds,state.portId)~=nil
		local node=D.KnowledgeTree.ById[boss.cardId]
		local status,missing
		if node then status,missing=D.KnowledgeTree.status(state,node) end
		local needed={}
		for _, need in missing or {} do if D.Cards.ById[need] then table.insert(needed,D.Cards.ById[need].name) end end
		return {cardId=id,knowledgeId=boss.cardId,reported=reported,done=done==true,needed=table.concat(needed," · "),
			canRecord=not pending and not done and reported and atScholar and withinRegion,atScholar=atScholar,withinRegion=withinRegion,
			chest=if pending then source else nil,
			canReport=not reported and status=="ready" and atScholar and withinRegion}
	end

	function handlers.RecordSeaLegendStudy(state, p)
		local boss = definition(p.bossId)
		local rec = boss and state.bosses[boss.id]
		local study = boss and studyInfo(state, boss, rec)
		if not study then return false, "완료한 전설의 후일담만 편찬할 수 있어요" end
		if study.done or study.chest then return false, "이미 편찬된 후일담이에요" end
		if not study.reported then return false, "보스에게서 발견한 지식을 실제 서재에 먼저 보고하세요" end
		if not study.withinRegion then return false,"전설이 시작된 해역의 서재에서 후일담을 편찬하세요" end
		if not study.atScholar then return false,"항구 서재에서 후일담을 편찬하세요" end
		rec.legend = rec.legend or {}
		rec.legend.studyDone = true
		if not S.Quest.queueStoryBattleReward(state,"sea-study:"..boss.id) then
			rec.legend.studyDone = nil
			return false,"후일담을 편찬할 수 없어요"
		end
		return true,"후일담을 편찬했다. 이야기 창에서 배틀 카드 상자를 열 수 있어요."
	end

	local function storyView(state)
		local out = {}
		for _, boss in D.Bosses.Bosses do
			local story = storyFor(boss)
			if not story then continue end
			local rec = state.bosses[boss.id]
			local legend = rec and rec.legend
			local wins = rec and rec.defeated or 0
			local atSea = state.seaBoss == boss.id
			local stage = if wins > 0 then "complete" elseif legend and legend.to then "tracked" elseif legend then "clue" else "unread"
			local blocked = canFollow(state, boss, rec, atSea) or blockReason(state, boss, atSea)
			if not blocked and (state.pendingBattle or state.war) then blocked = "진행 중인 해전을 먼저 마치세요" end
			out[boss.id] = {
				id = boss.id, name = boss.name, title = story.title, region = story.region, clue = story.clue, lead = story.lead,
				ending = story.ending, stage = stage, atSea = atSea, defeated = wins, ports = boss.portIds, blocked = blocked,
				canRead = stage == "unread" and (story.atSeaOnly == true or table.find(boss.portIds, state.portId) ~= nil),
				canEncounter = blocked == nil, study = studyInfo(state, boss, rec),
			}
		end
		return out
	end

	-- 3. 실제 서버 해전에서 이겼을 때만 이야기가 끝나고 기존 보상도 정산된다.
	-- 보스전 결과 반영 (자동 전투와 카드 대결이 함께 쓴다)
	local function settleOutcome(state: any, boss: any, rec: any, winner: string, msgs: {string})
		if winner == "a" then
			local first = rec.defeated == 0
			rec.defeated += 1
			local story = storyFor(boss)
			if first and story then
				table.insert(msgs, string.format("【%s · 완료】 %s", story.title, story.ending))
			end
			state.coins += boss.rewardCoins
			state.fame += boss.rewardFame
			state.stats.battlesWon += 1
			table.insert(msgs, string.format("%s을(를) 물리쳤다! 보상 %d코인, 명성 +%d", boss.name, boss.rewardCoins, boss.rewardFame))
			for _, line in S.Perk.companionLines(state, "win") do
				table.insert(msgs, line)
			end
			local receipt: { [string]: any } = { coins = boss.rewardCoins, fame = boss.rewardFame, career = "battle" }
			if S.Discovery.grantCard(state, boss.cardId, msgs) then
				local card = D.Cards.ById[boss.cardId]
				if card then receipt.discovery = { id = boss.cardId, name = card.name } end
			end
			-- 전설의 결전은 고정 지식 한 종만 준다. 배틀 원본은 별개 서재 후일담에서 편찬한다.
			local beforeLevel, beforeXp = state.careers.battle.level, state.careers.battle.xp
			S.State.gainXp(state, "battle", boss.rewardXp, msgs)
			local after = state.careers.battle
			local xp = after.xp - beforeXp
			for level = beforeLevel, after.level - 1 do xp += D.Careers.xpForNext(level) end
			receipt.xp = math.max(0, xp)
			receipt.beforeLevel, receipt.beforeXp = beforeLevel, beforeXp
			receipt.afterLevel, receipt.afterXp = after.level, after.xp
			receipt.beforeNextXp, receipt.afterNextXp = D.Careers.xpForNext(beforeLevel), D.Careers.xpForNext(after.level)
			receipt.maxLevel = D.Careers.MAX_LEVEL
			state._bossReward = { id = boss.id, name = boss.name, grade = 5, boss = true, bossArt = boss.cardId,
				rewardCareer = "battle", receipt = receipt, ending = if first and story then story.ending else string.format("격파 기록 %d회", rec.defeated) }
			S.Perk.addAffinity(state, 5, msgs)
		elseif winner == "b" then
			local lost = 0
			if state.insured then
				state.insured = false
				table.insert(msgs, "보험이 손실을 막아 주었다 (보험 소멸)")
			else
				lost = math.floor(state.coins * 0.05)
				state.coins -= lost
			end
			state.ship.hull = math.max(1, math.floor(S.State.shipDef(state).hull * 0.2))
			state.stats.battlesLost += 1
			table.insert(msgs, string.format("괴물에게 밀려 %d코인을 잃고 도망쳤다", lost))
			S.State.gainXp(state, "battle", math.floor(boss.rewardXp / 8), msgs)
		else
			table.insert(msgs, "괴물이 바다 속으로 사라졌다. 승부는 나지 않았다")
			S.State.gainXp(state, "battle", math.floor(boss.rewardXp / 10), msgs)
		end
	end

	function handlers.ChallengeBoss(state, p, ctx)
		local boss = definition(p.bossId)
		if not boss or not storyFor(boss) then
			return false, "알 수 없는 바다 전설이에요"
		end
		-- 서버가 이번 항해에 올린 실제 조우만 기존 바다 전투로 이어진다.
		local atSea = state.seaBoss == boss.id and (p.sea == true or p.story == true)
		if not atSea and (p.story ~= true or p.sea == true) then
			return false, "독립 도전은 없어요. 항해일지의 바다 전설에서 이어가세요"
		end
		if state.pendingBattle or state.war then return false, "진행 중인 해전을 먼저 마치세요" end
		local rec = state.bosses[boss.id]
		local reason = canFollow(state, boss, rec, atSea) or blockReason(state, boss, atSea)
		if reason then
			return false, reason
		end
		local nativeLegend = atSea and boss.id == "umibozu"
		if nativeLegend then
			if type(ctx.umibozuModelReady) ~= "function" then return false, "실물 전설 원본이 아직 준비되지 않았어요" end
			local ok, ready = pcall(ctx.umibozuModelReady)
			if not ok or ready ~= true then return false, "실물 전설 원본이 아직 준비되지 않았어요" end
		end
		if atSea then
			state.seaBoss = nil
		end

		local msgs = {}
		if not atSea then
			S.State.advanceDays(state, 2)
		end
		rec = rec or record(state, boss.id)
		rec.lastDay = state.day

		local me = S.Battle.playerFighter(state)
		local startFuel = me.fuel
		local foe = D.Combat.boss(boss, me.steam)
		table.insert(msgs, string.format("%s이(가) 모습을 드러냈다!", boss.name))
		for _, line in S.Perk.companionLines(state, "battle") do
			table.insert(msgs, line)
		end
		if me.steam then
			table.insert(msgs, "증기 엔진 소리에 괴물이 더 사나워졌다")
		end
		local result = D.Combat.run(me, foe, ctx.rng)

		-- 실시간 해전: 클라이언트가 직접 싸우고, 서버는 결과가 말이 되는지만 확인한 뒤 정산한다.
		-- (싸우지 않고 끝내면 서버가 미리 돌려 둔 자동 해전 결과로 정산한다)
		local keep = function(f)
			return { name = f.name, hull = f.hull, maxHull = f.maxHull, crew = f.crew, maxCrew = f.maxCrew, cannons = f.cannons, speed = f.speed, cannonMult = f.cannonMult, meleeMult = f.meleeMult, pumpReduction = f.pumpReduction, level = f.level, steam = f.steam, fuel = f.fuel, skills = table.clone(f.skills), duty = f.duty, escortCount = f.escortCount }
		end
		local sim = { me = keep(me), foe = keep(foe), done = false }
		state.pendingBattle = {
			bossId = boss.id,
			hull = result.a.hull, crew = result.a.crew, fuel = result.a.fuel, startFuel = startFuel,
			winner = result.winner, reason = result.reason,
			startHull = state.ship.hull, startCrew = state.ship.crew, medic = me.cardSupport.medic,
			duty = me.duty,
			sim = sim,
		}
		state.lastBattle = { log = result.log, winner = result.winner, reason = result.reason, enemy = boss.name, bossId = boss.id, canFlee = false, pending = true, sim = { me = sim.me, foe = sim.foe }, nativeSeaLegend = if nativeLegend then "umibozu" else nil }
		return true, table.concat(msgs, "\n")
	end

	-- 카드 대결로 정해진 보스전 결과를 반영한다 (Battle.resolve 에서 부른다)
	local function settlePending(state, pb, msgs)
		local boss = D.Bosses.ById[pb.bossId]
		local rec = state.bosses[pb.bossId]
		if not boss or not rec then return end
		S.Battle.applyHullDamage(state, pb.hull)
		state.ship.crew = math.max(1, math.floor(pb.crew))
		local used = pb.startFuel - pb.fuel
		if used > 0 then
			S.State.removeCargo(state, "coal", math.min(used, state.cargo.coal or 0))
		end
		S.Perk.settleNavalDuty(state, pb, msgs)
		settleOutcome(state, boss, rec, pb.winner, msgs)
	end

	return { handlers = handlers, blockReason = blockReason, settlePending = settlePending, storyView = storyView,
		recordStoryVoyage = recordStoryVoyage, recordSeaSighting = recordSeaSighting }
end
