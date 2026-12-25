--!nonstrict
-- These exercises use declared market cases and the actual server Sell/revision paths.
return function(Eco: any, check: (string, any, any?) -> ())
	local Runtime = require("./Shared/AlternateHistory")
	local Defs = require("./Shared/AlternateHistoryEvents")
	local Server = require("./Services/Econ")
	local Ports = require("./Shared/Ports")
	local D: any = {
		Economy = Eco, Ports = Ports, TradeMath = require("./Shared/TradeMath"),
		Careers = { sellBonus = function() return 0 end },
		Quests = { BattleChest = { creditTrade = function() return {} end } },
	}
	local dock
	for _, d in ipairs(Defs) do
		if d.id == "dock_bottleneck" then
			dock = d
			break
		end
	end
	assert(dock, "real dock event definition")
	local portId = "basra"
	local w = Eco.newWorld({ seed = 399, year = 1650 })
	local function dockNews(world)
		for _, row in ipairs(Eco.alternateHistoryView(world, portId)) do
			if row.portId == portId and row.id:sub(1, #"dock_bottleneck:") == "dock_bottleneck:" then return row end
		end
		return nil
	end
	w.day = 3
	Runtime.step(w, { dock }, Eco)
	check("대체역사: 재고가 정상일 때는 달력만 지나도 사건 없음", not dockNews(w))
	local t = w.towns[portId]
	assert(t.stock.rice, "real rice stock")
	t.stock.rice, t.dem.rice, t.out.rice, t.cov.dock = 1, 1, 0, 0.2
	w.day = 6
	Runtime.step(w, { dock }, Eco)
	Runtime.step(w, { dock }, Eco)
	check("대체역사: 같은 날 두 번 읽어도 하루 부족으로 발동 안 함", not dockNews(w))
	w.day = 9
	Runtime.step(w, { dock }, Eco)
	local initial = dockNews(w)
	check("대체역사: 지속 부족 후 화면·교역소 경로 열림", initial and initial.active and initial.here and initial.route == "trade" and initial.hint ~= nil)
	local old = Eco.snapshot(w)
	check("대체역사: 옛 역사 fired와 독립 프리뷰", old.fired.dock_bottleneck == nil and old.alternateHistory.lastDay == 9)
	local new = Eco.restoreWorld(old)
	check("대체역사: 저장 후 열려 있던 사건과 ID 유지", new and dockNews(new) and dockNews(new).id == initial.id)
	local oldTown = old.towns[portId]
	local badTown = table.clone(oldTown)
	badTown.dem = table.clone(oldTown.dem)
	badTown.dem["not_a_known_good"] = 25
	badTown.out = table.clone(oldTown.out)
	badTown.out.rice = -5
	local badMaps = table.clone(old)
	badMaps.towns = table.clone(old.towns)
	badMaps.towns[portId] = badTown
	local repairedTown = Eco.restoreWorld(badMaps).towns[portId]
	check("대체역사: 실제 수요·생산은 저장 재현, 유효하지 않은 재고 신호는 배제",
		new.towns[portId].dem.rice == 1 and new.towns[portId].out.rice == 0
		and repairedTown.dem.not_a_known_good == nil and repairedTown.out.rice == nil)
	local bad = table.clone(old)
	bad.alternateHistory = { lastDay = 1 / 0, cases = { bogus_event = { fake_port = {} } }, recent = { { eventId = "bogus_event", portId = portId } } }
	check("대체역사: 손상 스냅샷만 무시, 기존 세계 보존", Eco.restoreWorld(bad) ~= nil and #Eco.alternateHistoryView(Eco.restoreWorld(bad), portId) == 0)
	local keep = old
	local store: any = {
		GetAsync = function() return keep end,
		UpdateAsync = function(_, _, transform)
			local candidate = transform(keep)
			if candidate then keep = candidate end
			return keep
		end,
	}
	local econ, other = Server(D, {}), Server(D, {})
	econ.bindStore(store, "alternate-history-seller")
	other.bindStore(store, "alternate-history-conflict")
	local state: any = { portId = portId, nationId = "ottoman", startYear = 1650, day = 9, coins = 0,
		rep = {}, careers = { trade = { level = 1 } }, cargo = { rice = 9 }, basis = { rice = 1000 } }
	local function zero() return 0 end
	local services: any = {
		Econ = econ, State = {
			removeCargo = function(s, id, n) s.cargo[id] -= n end,
			shipDef = function() return {} end, gainXp = zero,
		}, Perk = { sellBonus = zero, gainSpec = zero },
		Harbor = { sellBonus = zero }, Order = { sellBonus = zero }, Facility = { titleBonus = zero },
		Build = { sellBonus = zero }, History = { mult = function() return 1 end },
		Knowledge = { goodsMult = function() return 1 end },
	}
	local trade: any = require("./Services/Trade")(D, services)
	local market = require("./Services/Market")(D).new()
	local ctx = { market = market }
	assert(#econ.alternateHistory(state) == 1 and #other.alternateHistory(state) == 1)
	-- The competitor saves a real unrelated same-day stock operation first; the local Sell will be rebased.
	other.give(state, portId, "rice", 1)
	check("대체역사: 다른 서버의 소량 거래는 여전히 진행 중", other.alternateHistory(state)[1].active == true and other.sync(state, true))
	local invalidSale = trade.handlers.Sell(state, { goodId = "rice", amount = 10 }, ctx)
	check("대체역사: 실패한 판매나 다른 재고로는 해결 불가", not invalidSale and state.cargo.rice == 9 and econ.alternateHistory(state)[1].active == true)
	local okA, msgA = trade.handlers.Sell(state, { goodId = "rice", amount = 2 }, ctx)
	check("대체역사: 실제 거래했어도 기준 미달이면 진행 유지", okA and not msgA:find("도시 소식", 1, true) and econ.alternateHistory(state)[1].active == true)
	local okB, msgB = trade.handlers.Sell(state, { goodId = "rice", amount = 5 }, ctx)
	local resolved = econ.alternateHistory(state)[1]
	check("대체역사: 비축 기준 충족한 실제 판매만 해결·알림", okB and state.cargo.rice == 2
		and resolved.id == initial.id and not resolved.active and not resolved.expired and msgB:find(resolved.reason, 1, true) ~= nil)
	check("대체역사: 저장 경합 뒤 실제 판매 원장만 재생", not econ.sync(state, true)
		and econ.alternateHistory(state)[1].id == initial.id and #econ.alternateHistory(state) == 1)
	local okC, msgC = trade.handlers.Sell(state, { goodId = "rice", amount = 1 }, ctx)
	check("대체역사: 같은 사건에서 후속 판매·저장 재시도해도 중복 결과 없음", okC and not msgC:find("도시 소식", 1, true)
		and econ.sync(state, true) and keep.towns[portId].stock.rice == 10
		and #keep.alternateHistory.recent == 1 and dockNews(Eco.restoreWorld(keep)).id == initial.id)

	local open = Eco.restoreWorld(old)
	open.day = initial.day + dock.durationDays + 1
	Runtime.step(open, { dock }, Eco)
	check("대체역사: 구매·공급 미완이면 완료가 아닌 기한 종료", dockNews(open).expired == true)
	open.day += dock.cooldownDays + 2
	Runtime.step(open, { dock }, Eco)
	Runtime.step(open, { dock }, Eco)
	check("대체역사: 잠시 회복하지 않은 같은 원인으로 중복 발동 금지", #Eco.alternateHistoryView(open, portId) == 1 and dockNews(open).expired == true)
end
