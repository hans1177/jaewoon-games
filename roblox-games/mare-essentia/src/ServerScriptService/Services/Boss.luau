--!nonstrict
-- 신화 보스: 특정 항구 해역에서 전설 속 괴물에게 도전한다. 격파하면 큰 보상과 도감 카드를 얻는다.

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
			return "선체를 수리한 뒤 도전하세요"
		end
		return nil
	end

	-- 보스전 결과 반영 (자동 전투와 카드 대결이 함께 쓴다)
	local function settleOutcome(state: any, boss: any, rec: any, winner: string, msgs: {string})
		if winner == "a" then
			rec.defeated += 1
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
			S.Cardbook.offer(state, "boss", msgs, nil, nil, D.CardBook.BOSS_CARD[boss.id])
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
				rewardCareer = "battle", receipt = receipt, ending = string.format("격파 기록 %d회", rec.defeated) }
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
		local boss = type(p.bossId) == "string" and D.Bosses.ById[p.bossId]
		if not boss then
			return false, "알 수 없는 괴물이에요"
		end
		-- 바다에서 만난 괴물(크라켄·유령선)은 항해가 끝난 뒤 한 번만 도전할 수 있다
		local atSea = p.sea == true and state.seaBoss == boss.id
		local reason = blockReason(state, boss, atSea)
		if reason then
			return false, reason
		end
		if atSea then
			state.seaBoss = nil
		end

		local msgs = {}
		if not atSea then
			S.State.advanceDays(state, 2)
		end
		local rec = state.bosses[boss.id] or { defeated = 0, lastDay = -1e6 }
		rec.lastDay = state.day
		state.bosses[boss.id] = rec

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
		state.lastBattle = { log = result.log, winner = result.winner, reason = result.reason, enemy = boss.name, bossId = boss.id, canFlee = false, pending = true, sim = { me = sim.me, foe = sim.foe } }
		return true, table.concat(msgs, "\n")
	end

	-- 카드 대결로 정해진 보스전 결과를 반영한다 (Battle.resolve 에서 부른다)
	local function settlePending(state, pb, msgs)
		local boss = D.Bosses.ById[pb.bossId]
		local rec = state.bosses[pb.bossId]
		if not boss or not rec then return end
		state.ship.hull = math.max(1, math.floor(pb.hull))
		state.ship.crew = math.max(1, math.floor(pb.crew))
		local used = pb.startFuel - pb.fuel
		if used > 0 then
			S.State.removeCargo(state, "coal", math.min(used, state.cargo.coal or 0))
		end
		S.Perk.settleNavalDuty(state, pb, msgs)
		settleOutcome(state, boss, rec, pb.winner, msgs)
	end

	return { handlers = handlers, blockReason = blockReason, settlePending = settlePending }
end
