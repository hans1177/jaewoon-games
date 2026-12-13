local Eco = require("./Shared/Economy")
local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then passed += 1 else failed += 1; print("FAIL: " .. name .. (detail and (" -> " .. tostring(detail)) or "")) end
end

local w = Eco.newWorld({ seed = 7, year = 1650 })
local n = 0
for _ in pairs(w.towns) do n += 1 end
check("모든 항구가 마을로 생성", n > 150, n)
local pop0 = Eco.aggregate(w, "world").pop
Eco.run(w, 365 * 5)
local ag = Eco.aggregate(w, "world")
check("5년 뒤에도 수치가 유한", ag.pop == ag.pop and ag.gdp == ag.gdp and ag.pop > 0 and ag.pop < math.huge, ag.pop)
check("인구가 폭주/붕괴하지 않는다", ag.pop > pop0 * 0.5 and ag.pop < pop0 * 3, ag.pop / pop0)
local lo, hi = 9, 0
for _, t in pairs(w.towns) do
	for _, g in ipairs(t.goods) do
		local r = t.price[g] / (g == "grain" and 10 or require("./Shared/Ports").Goods[g].basePrice)
		lo = math.min(lo, r); hi = math.max(hi, r)
	end
end
check("가격이 범위 안", lo >= 0.39 and hi <= 3.01, lo .. "/" .. hi)
check("무역이 일어난다", ag.tradeIn > 0)
-- 결정적
local a, b = Eco.newWorld({ seed = 3 }), Eco.newWorld({ seed = 3 })
Eco.run(a, 200); Eco.run(b, 200)
check("같은 시드 → 같은 결과", math.abs(Eco.aggregate(a, "world").gdp - Eco.aggregate(b, "world").gdp) < 1e-6)
-- 기근 충격: 인구가 줄고 곡물 가격이 오른다
do
	local x, y = Eco.newWorld({ seed = 5, year = 1650 }), Eco.newWorld({ seed = 5, year = 1650 })
	Eco.run(x, 30); Eco.run(y, 30)
	Eco.addShock(x, { id = "t", title = "t", ports = { "london" }, food = 0.2, prod = 1, trade = 0.3, demand = 1, mort = 0.002, days = 300 })
	Eco.run(x, 300); Eco.run(y, 300)
	check("기근·역병 충격 → 인구 감소", x.towns.london.pop < y.towns.london.pop * 0.9, x.towns.london.pop .. " vs " .. y.towns.london.pop)
	check("곡물 값이 오른다", x.towns.london.price.grain > y.towns.london.price.grain)
end
-- 역사 사건: 시작 연도에 진행 중인 사건이 켜진다
do
	local h = Eco.newWorld({ year = 1625 })
	local found = false
	for _, s in ipairs(h.shocks) do if s.id == "thirty_years" then found = true end end
	check("1625년엔 30년 전쟁 진행 중", found)
	local z = Eco.newWorld({ year = 1664 })
	Eco.run(z, 366)
	local seen = false
	for _, l in ipairs(z.log) do if l.id == "london_plague" then seen = true end end
	check("1665년이 되면 런던 대역병 발생", seen)
end
-- 호황/불황 진동
do
	local c = { seed = 11, cycle = { x = 0, v = 0, lvl = {}, reg = { europe = { x = 0, v = 0 } } } }
	local mn, mx = 1, -1
	for _ = 1, 365 * 30 do Eco.stepCycle(c); mn = math.min(mn, c.cycle.x); mx = math.max(mx, c.cycle.x) end
	check("경기 순환이 오르내린다", mn < -0.1 and mx > 0.1, mn .. "/" .. mx)
end
-- 문명: 기술이 자라고 시설·안정도가 유한
do
	local t = w.towns.amsterdam
	check("기술이 시작값보다 오른다", t.tech.agri > 0.9 and t.civ > 0, t.tech.agri)
	local ag2 = Eco.aggregate(w, "world")
	check("집계: 기술·안정도", ag2.techAvg > 0.5 and ag2.stability > 0 and ag2.stability <= 1, ag2.stability)
	local sec = ag2.sector
	check("부문별 GDP 양수", sec.agri > 0 and sec.industry > 0 and sec.service > 0)
end
-- 직업·외형·집계
do
	local t = w.towns.london
	local jobs = Eco.jobs(t)
	local sum = 0
	for _, v in pairs(jobs) do sum += v end
	check("직업 합 = 인구", math.abs(sum - math.floor(t.pop)) <= 2, sum .. "/" .. t.pop)
	check("NPC 직업 배정", Eco.npcJob(t, 1, 20) == "farmer" and Eco.npcJob(t, 20, 20) == "laborer")
	local v = Eco.visual(t)
	check("외형 값", v.residents >= 6 and v.buildingScale > 0.8)
	check("시설에 농장·시장", table.find(Eco.facilities(t), "farm") ~= nil)
	check("국가 집계", Eco.aggregate(w, "country", "england").towns == 3)
	check("해역 집계", Eco.aggregate(w, "region", "europe").towns > 10)
end
-- 이벤트 변환
do
	local s = Eco.shockFromEvent({ id = "famine", tag = "기근", title = "흉작", days = 70 }, "europe")
	check("기근 이벤트 → 식량 충격", s.food < 1 and s.days == 70)
end
-- 실제 시장 판매가 도시 목재 재고에 반영되고, 기존 채택·창고 확장의 병목을 해소한다.
do
	local Ports = require("./Shared/Ports")
	local TradeMath = require("./Shared/TradeMath")
	local Server = require("./Services/Econ")
	local Trade = require("./Services/Trade")
	local w = Eco.newWorld({seed=55,year=1517})
	local dock, silo = w.towns.lisbon, w.towns.goa
	dock.stock.timber, dock.tech.sea, dock.treasury = 0, 1.5, 10000
	dock.civTech.navigation_charts = true
	local need = Eco.buildingTargets(silo).warehouse
	silo.stock.timber, silo.bld.warehouse, silo.treasury = 0, math.max(0, need-1), 10000
	local oldWarehouse = silo.bld.warehouse
	Eco.stepBuildings(silo, 1000)
	check("곡물 창고: 국고가 있어도 목재 0이면 기존 건설이 멈춤", silo.bld.warehouse == oldWarehouse)
	local function row(rows, id)
		for _, x in ipairs(rows) do if x.id == id then return x end end
		return nil
	end
	local store = Eco.snapshot(w)
	store.revision = 1
	local econ = Server({Economy=Eco,Ports=Ports},{})
	econ.bindStore({
		GetAsync=function(_, key) assert(key=="world"); return store end,
		UpdateAsync=function(_, key, update) assert(key=="world"); store=update(store); return store end,
	}, "native-economy-bottleneck-test")
	local none = function() return 0 end
	local actor = {nationId="portugal",portId="lisbon",day=0,coins=0,cargo={timber=20},basis={},rep={},careers={trade={level=1}}}
	local trade = Trade({
		Ports=Ports,TradeMath=TradeMath,Careers={sellBonus=none},
		Quests={BattleChest={creditTrade=function() return {} end}},
	},{
		Econ=econ,Harbor={sellBonus=none},Order={sellBonus=none},Facility={titleBonus=none},Build={sellBonus=none},
		History={mult=function() return 1 end},Knowledge={goodsMult=function() return 1 end},
		Perk={sellBonus=none,gainSpec=none},State={gainXp=none,shipDef=function() return {trait={}} end,
			removeCargo=function(st,id,n) st.cargo[id]-=n end},
	}).handlers
	local market = {get=function() return 1 end,eventMult=function() return 1 end,set=function() end}
	local ctx = {market=market}
	local before = row(econ.town(actor,"lisbon").infrastructureBottlenecks,"dry_dock")
	check("건선거: 도시 준비 완성·목재만 부족한 경우에 실제 교역 안내", before and before.status=="short" and before.need==1 and before.canSell)
	local blocked = trade.Sell(actor,{goodId="timber",amount=21},ctx)
	check("병목: 정상 주문 한도·화물을 우회하지 않음", not blocked and actor.cargo.timber==20)
	local sold = trade.Sell(actor,{goodId="timber",amount=20},ctx)
	local after = row(econ.town(actor,"lisbon").infrastructureBottlenecks,"dry_dock")
	check("건선거: 실제 기존 판매에서 화물 차감, 목재 병목이 채택 가능으로 전환",
		sold and actor.cargo.timber==0 and actor.coins>0 and after and after.status=="supplied" and not after.canSell)
	check("건선거 실제 시장: 기존 저장 스냅샷에 목재 20", econ.sync(actor,true) and store.towns.lisbon.stock.timber==20)
	local resumed = Eco.restoreWorld(store)
	Eco.step(resumed)
	check("건선거: 납품한 목재로 세계 경제의 실제 기술 채택", resumed.towns.lisbon.civTech.dry_dock == true)

	actor.portId, actor.cargo.timber = "goa", 2 -- 포르투갈 출신 선장이 일반 교역으로 목재 전달
	local empty = row(econ.town(actor,"goa").infrastructureBottlenecks,"warehouse")
	local supply = trade.Sell(actor,{goodId="timber",amount=2},ctx)
	local supplied = row(econ.town(actor,"goa").infrastructureBottlenecks,"warehouse")
	check("곡물 창고: 실제 목재 판매가 같은 세계 재고와 시장 표시를 해소",
		empty and empty.status=="short" and empty.canSell and supply and supplied and supplied.status=="supplied"
		and econ.sync(actor,true) and store.towns.goa.stock.timber==2)
	resumed = Eco.restoreWorld(store)
	silo = resumed.towns.goa
	Eco.stepBuildings(silo, 0)
	check("곡물 창고: 목재만으로 국고 규칙을 우회하지 않음", silo.bld.warehouse==oldWarehouse and silo.stock.timber==2)
	local spend = Eco.stepBuildings(silo,1000)
	check("곡물 창고: 기존 시설 증가·목재 실제 소모·정상 공사비", silo.bld.warehouse>oldWarehouse and silo.stock.timber<2 and spend>0)
end

-- 건축물: 주거·생산·서비스가 인구를 따라간다
do
	local t = w.towns.amsterdam
	local ratio = Eco.housingCap(t) / t.pop
	check("주거 수용력이 인구와 비슷", ratio > 0.7 and ratio < 1.5, ratio)
	check("일자리 수가 양수", Eco.jobsCap(t) > 0 and t.unemp >= 0 and t.unemp <= 0.6, t.unemp)
	local x = Eco.newWorld({ seed = 9, year = 1650 })
	local tx = x.towns.london
	tx.treasury = 0; tx.pop = tx.pop * 1.5 -- 갑자기 늘어난 인구: 집이 모자란다
	local h0 = tx.bld.house
	Eco.run(x, 120)
	check("인구가 늘면 집을 더 짓는다", tx.bld.house > h0, tx.bld.house .. "/" .. h0)
	check("건설 기록", tx.buildSpend >= 0)
end
-- 출발 기반시설: 실제 새 세계에서 한정된 예산을 재배분하되, 기존 발전 한도·저장에는 영향이 없다.
do
	local Infra = require("./Shared/StartingInfrastructure")
	local Ports = require("./Shared/Ports")
	local first = Eco.newWorld({seed=119,year=1650})
	local repeatWorld = Eco.newWorld({seed=119,year=1650})
	local function cost(bld)
		local sum = 0
		for _, def in ipairs(Eco.BUILDINGS) do sum += bld[def.id] * def.cost end
		return sum
	end
	local function specialized(id, role, facility)
		local town = first.towns[id]
		return Infra.profile(Ports.Ports[id], Ports.Goods) == role
			and town.bld[facility] > Eco.buildingTargets(town)[facility]
	end
	check("새 도시 특화: 베네치아 부두, 오사카 농장·창고, 코펜하겐 학교, 베르겐 어업 부두",
		specialized("venice","harbor","dock") and specialized("osaka","grain","farm")
		and specialized("osaka","grain","warehouse") and specialized("copenhagen","scholar","school")
		and specialized("bergen","fishery","dock"))
	local valid = true
	for _, id in ipairs(first.order) do
		local t, twice = first.towns[id], repeatWorld.towns[id]
		local base = Eco.buildingTargets(t)
		valid = valid and math.abs(cost(t.bld)-cost(base)) < 1e-7 and t.stage == Eco.stageOfPop(t.pop)
			and t.infra==t.pop*0.5 and t.infraRef==0.5 and t.bld.house==base.house and t.bld.guard==base.guard
		for _, def in ipairs(Eco.BUILDINGS) do
			local n, target = t.bld[def.id], base[def.id]
			valid = valid and n == twice.bld[def.id]
				and n >= target * 0.90 - 1e-9 and n <= target * 1.15 + 1e-9
		end
	end
	check("전 도시: 예산과 기존 인구 단계 그대로, 시설 범위 90–115%, 결정적", valid)
	-- 아직 등록된 모든 장소는 실제 Ports 목록의 해안·수운 항구다. 미래 내륙 표식은 fixture에서만 확인.
	local inland = { id = "fixture_inland", produces = { "rice" }, demands = {}, lat = 45, lon = 20, country = "england", name = "검사", coastal = false, shipyard = true }
	Ports.Ports[inland.id] = inland
	local sample = Eco.newWorld({seed=119,year=1650}).towns[inland.id]
	Ports.Ports[inland.id] = nil
	check("내륙 표식만 부두·조선소 제외, 현재 수운 도시는 보존", sample and not sample.coastal and not sample.shipyard and sample.bld.dock==0
		and first.towns.basra.coastal and first.towns.basra.bld.dock>0)

	local snap = Eco.snapshot(first)
	local city = snap.towns.venice
	local base = Eco.buildingTargets(first.towns.venice)
	city.bld = table.clone(city.bld)
	city.bld.dock, city.bld.school, city.infra, city.treasury = 1, 0, 17, 777
	local reopen = Eco.restoreWorld(snap)
	local saved = reopen and reopen.towns.venice
	check("도시 저장: 기존 시설·기반자본·국고가 새 역할 초기값에 덮이지 않음",
		saved and saved.bld.dock==1 and saved.bld.school==0 and saved.infra==17 and saved.treasury==777)
	city.bld = nil
	reopen = Eco.restoreWorld(snap)
	check("부분 저장: 없는 시설 데이터는 신규 특화 대신 예전 기본값만 사용",
		reopen and reopen.towns.venice.bld.dock==base.dock)
end

-- 100만 도시: 숫자로만 돈다. 보이는 주민은 표본 60명 이하
do
	local x = Eco.newWorld({ seed = 4, year = 1650 })
	local t = x.towns.london
	t.pop = 1000000; Eco.initBuildings(t); t.stage = Eco.stageOfPop(t.pop)
	Eco.run(x, 30)
	local v = Eco.visual(t)
	check("100만 → 메가시티", t.stage == 6 and v.name == "메가시티", t.stage)
	check("표본 주민 ≤ 60, 한 명이 수만 명 대표", v.residents <= 60 and v.perNpc > 10000, v.residents .. "/" .. v.perNpc)
	local sum = 0
	for _, d in ipairs(v.districts) do sum += d.pop end
	check("구역 인구 합 ≈ 인구", math.abs(sum - t.pop) / t.pop < 0.02 and #v.districts == 6, sum)
	check("집 10만 채 규모를 숫자로", t.bld.house > 50000, t.bld.house)
end
-- 문명 기술 트리: 역사 연도는 정보이며 도시·연구·선행 기술·자원·국고만 실용화를 판정한다.
do
	local branchIds = {}
	local function readyTown(node)
		local town = { civTech = {}, stage = node.stage, tech = { [node.field] = node.level }, produces = {}, stock = {}, treasury = node.cost }
		for _, dependency in ipairs(node.requires or {}) do town.civTech[dependency] = true end
		if node.resource then town.stock[node.resource] = 1 end
		return town
	end
	local function rowAt(town, id, year)
		for _, row in ipairs(Eco.technologyView(town, year).rows) do
			if row.id == id then return row end
		end
	end
	for _, node in ipairs(Eco.CIVIL_TECH) do
		check("발명 고유 식별자 " .. node.id, not branchIds[node.id] and Eco.CIVIL_TECH_BY_ID[node.id] == node)
		branchIds[node.id] = true
		local t = readyTown(node)
		local early = rowAt(t, node.id, 1500)
		local late = rowAt(t, node.id, 1800)
		check("모든 도시 기술의 경쟁 조건은 역사 연대와 무관 " .. node.id,
			early and late and early.status == "ready" and late.status == "ready" and early.since == node.since)
		t.stage = node.stage - 1
		check("이른 해에도 도시 규모 필요 " .. node.id, rowAt(t, node.id, 1500).status == "city")
		t.stage = node.stage
		t.tech[node.field] = node.level - 0.01
		check("이른 해에도 학문 연구 필요 " .. node.id, rowAt(t, node.id, 1500).status == "research")
		t.tech[node.field] = node.level
		t.treasury = node.cost - 1
		check("이른 해에도 국고 필요 " .. node.id, rowAt(t, node.id, 1500).status == "capital")
		t.treasury = node.cost
		for _, dep in ipairs(node.requires or {}) do
			check("선행 발명이 먼저 존재 " .. node.id, branchIds[dep] == true, dep)
			t.civTech[dep] = nil
			check("이른 해에도 선행 발명 필요 " .. node.id, rowAt(t, node.id, 1500).status == "prerequisite")
			t.civTech[dep] = true
		end
		if node.resource then
			t.stock[node.resource] = 0.99
			check("이른 해에도 자원 유무 확인 " .. node.id, rowAt(t, node.id, 1500).status == "resource")
			t.stock[node.resource], t.produces[node.resource] = nil, true
			check("기존 현지 생산이면 재고 없이도 자원 조건 충족 " .. node.id, rowAt(t, node.id, 1500).status == "ready")
		end
	end

	local c = Eco.newWorld({ seed = 19, year = 1650 })
	local t = c.towns.london
	local steam = Eco.CIVIL_TECH_BY_ID.steam_pumping
	local metallurgy = Eco.CIVIL_TECH_BY_ID.industrial_metallurgy
	t.stage = 3
	t.tech.agri, t.tech.commerce, t.tech.sea = 2, 2, 2
	t.tech.craft, t.tech.medicine, t.tech.gov = 2, 2, 2
	t.treasury = 20000
	t.produces.coal, t.stock.coal = nil, nil
	local count = Eco.adoptTechnologies(t)
	check("마을 연구 성과 → 기술 자동 실용화", count > 0 and t.civTech.crop_rotation and t.civTech.guild_accounting and t.civTech.merchant_banking, count)
	check("1650년 증기기관은 연도가 아니라 석탄 부족으로 미실용화",
		not t.civTech.steam_pumping and rowAt(t, steam.id, Eco.year(c)).status == "resource")
	t.stock.coal = 1
	t.civBonus.craft = 1.19
	local treasury = t.treasury
	check("1650년 런던은 조건을 갖추면 광산 증기기관 실용화", Eco.adoptTechnologies(t) == 1 and t.civTech.steam_pumping)
	check("기존 채택 비용과 효과 상한 보존", t.treasury == treasury - steam.cost and t.civBonus.craft == 1.2 and t.stock.coal == 1)
	local second = Eco.adoptTechnologies(t)
	check("기술 재채택 비용·효과 중복 없음", second == 0 and t.treasury == treasury - steam.cost and t.civBonus.craft == 1.2, second)
	local view = Eco.technologyView(t, Eco.year(c))
	check("항구 기술 조회는 현재 연도와 역사 참고값을 함께 보존",
		view.total == #Eco.CIVIL_TECH and view.adopted > 0 and #view.rows == view.total and view.year == 1650
		and rowAt(t, steam.id, view.year).since == 1712 and rowAt(t, steam.id, view.year).status == "adopted")
	check("다른 항구는 자기 조건이 없으면 늦게 실용화", not c.towns.amsterdam.civTech.steam_pumping)
	t.stage = 4
	t.stock.iron, t.produces.iron = nil, nil
	Eco.adoptTechnologies(t)
	check("산업 야금은 철 공급을 확인", rowAt(t, metallurgy.id, view.year).status == "resource")
	t.stock.iron = 1
	treasury = t.treasury
	check("1650년에도 후기 야금의 기존 선행·철·국고 충족 후 실용화",
		Eco.adoptTechnologies(t) == 1 and t.civTech.industrial_metallurgy and t.treasury == treasury - metallurgy.cost)
end

-- [공통 세계 지속성] 서버 재기동과 다른 서버에서도 같은 도시 발전·가격·발명을 이어받는다.
do
	local source = Eco.newWorld({ seed = 18, year = 1650 })
	Eco.run(source, 15)
	local london = source.towns.london
	london.civTech.crop_rotation = true
	london.civBonus.food = 1.02
	local snapshot = Eco.snapshot(source)
	check("세계 스냅샷 형식·항구 수", snapshot.schema == 1 and snapshot.day == 15 and snapshot.towns.london ~= nil)
	local restored = Eco.restoreWorld(snapshot)
	check("세이브 후 시각·인구·주가 아닌 실물가격 복구",
		restored and restored.day == source.day and math.abs(restored.towns.london.pop - london.pop) < 1e-6
		and restored.towns.london.price.grain == london.price.grain)
	check("발명·효과 보존", restored and restored.towns.london.civTech.crop_rotation and restored.towns.london.civBonus.food == 1.02)
	check("비정상 스냅샷 차단", Eco.restoreWorld({ schema = 99, day = 0, seed = 7, startYear = 1650, towns = {} }) == nil)
	Eco.run(restored, 4)
	check("복원 후 경제 연속 진행", restored.day == 19 and restored.towns.london.pop > 0)

	local t = source.towns.amsterdam
	local id = require("./Shared/Ports").Ports.amsterdam.produces[1]
	t.stage, t.prosperity, t.tech.craft, t.tech.agri = 5, 1.2, 2.1, 2.1
	t.civBonus.trade = 1.08
	check("산업 발달에 따라 지역 특산품 단계 상승", Eco.specialtyLevel(t, id) == 4)
	local goods = Eco.specialtyView(t)
	check("특산 경제 화면에 실제 교역품·재고·시세 반영",
		#goods > 0 and goods[1].stock >= 0 and goods[1].price > 0 and goods[1].industry ~= nil)
	check("다른 항구 생산품은 특산품으로 오인하지 않음", Eco.specialtyLevel(t, "__missing__") == 0)
end

-- 저장소 권한이 없어도 기존 지역 경제 조회는 중단되지 않는다.
do
	local offline = { GetAsync = function() error("DataStore disabled") end }
	local server = require("./Services/Econ")({ Economy = Eco }, {})
	server.bindStore(offline, "offline")
	check("저장소 불가 시 기존 경제 조회 유지", server.town({ startYear = 1650, day = 0 }, "london") ~= nil)
	check("저장 불가 환경에서 공동 세계 저장 중단", server.sync({ startYear = 1650, day = 0 }) == false)
end

-- [서버 간 저장] 동일 데이터 저장소를 쓰는 두 서버가 같은 세계를 읽고 최신 판본을 덮지 않는다.
do
	local memory = { value = nil }
	function memory:GetAsync(key)
		check("공통 세계 저장 키 재사용", key == "world")
		return self.value
	end
	function memory:UpdateAsync(key, transform)
		-- [DataStore 동작] 변환 함수가 nil을 반환하면 현재 저장값을 보존하고 쓰기만 취소한다.
		local nextValue = transform(self.value)
		if nextValue ~= nil then self.value = nextValue end
		return nextValue
	end
	local Server = require("./Services/Econ")
	local a = Server({ Economy = Eco }, {})
	local b = Server({ Economy = Eco }, {})
	a.bindStore(memory, "server-a")
	b.bindStore(memory, "server-b")
	local stA, stB = { startYear = 1650, day = 35 }, { startYear = 1700, day = 0 }
	a.advance(stA)
	check("최초 세계 저장", a.sync(stA) and memory.value and memory.value.revision == 1)
	local shared = b.town(stB, "london")
	-- 현실 시계로 초기 진행일이 35일보다 클 수 있으므로 실제 저장한 날과 일치하는지 검사한다.
	check("서버 재접속 시 기존 세계 연도·날짜 공유",
		shared and shared.day == memory.value.day and shared.day >= stA.day and shared.year == 1650)
	local before = shared.tech
	b.teach(stB, "london", "navigation", 10)
	check("연구가 공유 세계에 적용", b.sync(stB) and memory.value.revision == 2)
	a.reset()
	local pulled = a.town(stA, "london")
	check("다른 서버의 학문 연구를 최신 세계에서 읽음", pulled and pulled.tech > before)
	local c, d = Server({ Economy = Eco }, {}), Server({ Economy = Eco }, {})
	c.bindStore(memory, "server-c")
	d.bindStore(memory, "server-d")
	c.town(stB, "london")
	d.town(stB, "london")
	c.teach(stB, "london", "physics", 6)
	d.teach(stB, "london", "botany", 6)
	check("선행 서버의 새 판본 저장", c.sync(stB) and memory.value.revision == 3)
	local latest = memory.value.revision
	check("동시 충돌은 과거 세계 덮기 금지", d.sync(stB) == false and memory.value.revision == latest)
	check("충돌한 연구 사건을 최신 서버 세계에 다시 적용", d.town(stB, "london").tech > pulled.tech)
	check("종료 강제 저장은 충돌을 복구한 연구를 보존", d.sync(stB, true) and memory.value.revision == latest + 1)
end

-- [지역 산업망] 백과 가공법·원산지 브랜드·해외 항구·원료 보존 검증.
do
	local Ports = require("./Shared/Ports")
	local Chains = require("./Shared/ProductionChains")
	local found = 0
	for _, brand in ipairs(Chains.Brands) do
		local port = Ports.Ports[brand.port]
		local recipe = Chains.ById[brand.recipe]
		local id = Chains.brandId(brand)
		local valid = port ~= nil and recipe ~= nil and Ports.Goods[id] ~= nil
			and table.find(port.produces, brand.source) ~= nil
			and table.find(port.produces, Chains.goodId(recipe)) ~= nil
			and table.find(port.produces, id) ~= nil
		check("지역 브랜드 원료·가공·명품 완성 " .. id, valid == true)
		if valid then
			found += 1
			for _, dest in ipairs(brand.destinations) do
				check("국제 수출 수요 등록 " .. brand.port .. "→" .. dest,
					Ports.Ports[dest] ~= nil and table.find(Ports.Ports[dest].demands, id) ~= nil)
			end
		end
	end
	check("기존 지역 생산 기반 브랜드 15종", found == 15, found)

	local x = Eco.newWorld({ seed = 117, year = 1700 })
	local t = x.towns.london
	local brand = Chains.BrandsByPort.london[1]
	local finished = Chains.goodId(Chains.ById[brand.recipe])
	check("브랜드 미개발 시 공짜 가공품·브랜드 재고 없음",
		t.stock[finished] == 0 and t.stock[brand.id] == 0)
	t.stage, t.prosperity = 3, 1.2
	t.tech.craft, t.tech.commerce, t.tech.sea = 2, 2, 2
	t.civBonus.trade = 1.06
	t.stock[brand.source] = 80
	t.stock[finished] = 0
	local raw = t.stock[brand.source]
	local output = Eco.stepIndustries(t)
	check("원료 재고 소비 후 실제 직조·가공",
		t.stock[brand.source] < raw and (output[finished] or 0) > 0)
	check("원료 부족 시 가공품 무단 생성 차단", (function()
		t.stock[brand.source], t.stock[finished] = 0, 0
		local noRaw = Eco.stepIndustries(t)
		return (noRaw[finished] or 0) == 0 and (noRaw[brand.id] or 0) == 0
	end)())
	t.stock[brand.source], t.stock[finished] = 80, 30
	local branded = Eco.stepIndustries(t)
	check("지역 브랜드는 이미 만든 가공품을 소비",
		Eco.industryStage(t, brand) == 3 and (branded[brand.id] or 0) > 0 and t.stock[finished] < 30)
	check("브랜드 단계별 항구 산업 화면", Eco.industryView(t)[1].stage == 3)

	t.stage, t.pop = 4, 55000
	t.tech.commerce, t.tech.sea = 2.2, 2
	t.stock[brand.id] = 200
	Eco.initBuildings(t)
	check("수출 기술 조건 충족 시 산업 4단계", Eco.industryStage(t, brand) == 4)
	Eco.run(x, 1)
	check("국제 항구에 실제 상품 수출 발생", (t.exports[brand.id] or 0) > 0, t.exports[brand.id])
	local copy = Eco.restoreWorld(Eco.snapshot(x))
	check("세계 저장·복원 시 누적 수출량 보존",
		copy ~= nil and copy.towns.london.exports[brand.id] == t.exports[brand.id])
	check("기존 카드·교역품 가격 ID와 브랜드 지식 연결", Ports.Goods[brand.id].knowledgeId == Ports.Goods[brand.source].knowledgeId)
end

-- [산업연관·중력물류] 가공 항구의 부족 원료는 다른 생산 항구의 실제 잉여 재고에서만 보충한다.
do
	local Chains = require("./Shared/ProductionChains")
	local w = Eco.newWorld({ seed = 117, year = 1700 })
	local buyer = w.towns.london
	local brand = Chains.BrandsByPort.london[1]
	local raw = brand.source
	buyer.stage, buyer.prosperity = 3, 1.1
	buyer.tech.craft, buyer.tech.commerce, buyer.tech.sea = 2, 2, 2
	buyer.stock[raw], buyer.dem[raw] = 0, 1
	local supplier = nil
	for _, id in ipairs(w.order) do
		local town = w.towns[id]
		if town ~= buyer and town.produces[raw] then
			town.stock[raw], town.dem[raw] = 0, 1
			if not supplier then supplier = town end
		end
	end
	check("다른 항구에 같은 원료 산지가 존재", supplier ~= nil)
	supplier.stock[raw] = 1000
	supplier.price[raw] = buyer.price[raw] * 0.75
	local before = supplier.stock[raw]
	local importsBefore = buyer.imports[raw] or 0
	Eco.stepSupplyChains(w)
	check("원료 부족 시 실제 공급 항구에서 재고를 빼고 들여옴",
		supplier.stock[raw] < before and buyer.stock[raw] > 0)
	check("원료 수입량은 운송 손실을 반영하고 출처 없는 물량은 금지",
		math.abs(buyer.stock[raw] - (before - supplier.stock[raw]) * 0.97) < 0.00001
		and buyer.imports[raw] > importsBefore)
	check("원료 조달시 국제 교역 실적 발생", buyer.tradeIn > 0 and supplier.tradeOut > 0)
	check("원료 수입·학문·가공 상태를 항구 산업 조회에 연결",
		Eco.industryView(buyer, w)[1].imported > 0
		and Eco.industryView(buyer, w)[1].supplier ~= nil
		and Eco.industryView(buyer, w)[1].research == "textiles")
	local restored = Eco.restoreWorld(Eco.snapshot(w))
	check("기존 세계 저장 형식에서 누적 원료 수입 보존",
		restored ~= nil and restored.towns.london.imports[raw] == buyer.imports[raw])
	buyer.stock[raw] = 0
	supplier.stock[raw] = 0
	local imports = buyer.imports[raw]
	Eco.stepSupplyChains(w)
	check("해외 원료 공급 중단 시 재고·누적 수입 무단 증가 없음",
		buyer.stock[raw] == 0 and buyer.imports[raw] == imports)
	supplier.stock[raw] = 1000
	supplier.price[raw] = buyer.price[raw] * 10
	Eco.stepSupplyChains(w)
	check("운송 원가가 과도한 공급 항구는 수입 중단", buyer.stock[raw] == 0)
end

-- [기존 교역 보존] 가공 공방은 항구가 소비·판매할 원료 20일치를 남겨야 한다.
do
	local x = Eco.newWorld({ seed = 117, year = 1700 })
	local t = x.towns.london
	t.stage, t.tech.craft = 3, 2
	t.dem.wool, t.stock.wool = 2, 45
	Eco.stepIndustries(t)
	check("가공업은 원료 20일치 이상 보존", t.stock.wool >= 40, t.stock.wool)
	t.stock.wool = 40
	local before = t.stock.wool
	Eco.stepIndustries(t)
	check("비축분만 있을 때 가공 원료 소비 없음", t.stock.wool == before, t.stock.wool)
end

-- [동접 20명] 하나의 서버에서 여러 사용자 조회·거래가 한 세계 시뮬 및 저장 요청을 공유한다.
do
	local memory = { value = nil, reads = 0, writes = 0 }
	function memory:GetAsync(_key)
		self.reads += 1
		return self.value
	end
	function memory:UpdateAsync(_key, update)
		self.writes += 1
		self.value = update(self.value)
		return self.value
	end
	local Econ = require("./Services/Econ")
	local room = Econ({ Economy = Eco }, {})
	room.bindStore(memory, "room-20")
	for i = 1, 20 do
		local state = { startYear = 1650, day = 0 }
		check("20명: 동일 항구 경제 화면 조회 " .. i, room.town(state, "london") ~= nil)
		room.give(state, "london", "wool", 1)
	end
	check("20명: 세계 저장소 최초 로드 1회", memory.reads == 1, memory.reads)
	local saved = room.sync({ startYear = 1650, day = 0 }, true)
	check("20명: 누적 거래 20건을 하나의 세계 스냅샷에 저장",
		saved and memory.writes == 1 and memory.value.revision == 1 and memory.value.towns.london.stock.wool > 20)
	local other = Econ({ Economy = Eco }, {})
	other.bindStore(memory, "room-new")
	check("서버 변경: 모든 이용자가 동일 저장 세계를 읽음",
		other.town({ startYear = 1700, day = 0 }, "london").year == 1650 and memory.reads == 2)
end

-- [시계 경합] 서로 다른 서버가 다른 일수까지 시뮬한 경우 새 판본에서 뒤처진 일수를 복원한다.
do
	local memory = { value = nil }
	function memory:GetAsync(_key) return self.value end
	function memory:UpdateAsync(_key, update)
		local nextValue = update(self.value)
		if nextValue ~= nil then self.value = nextValue end
		return nextValue
	end
	local Econ = require("./Services/Econ")
	local first = Econ({ Economy = Eco }, {})
	local second = Econ({ Economy = Eco }, {})
	first.bindStore(memory, "short")
	second.bindStore(memory, "long")
	local early, late = { startYear = 1650, day = 0 }, { startYear = 1650, day = 45 }
	first.advance(early)
	second.advance(late)
	local lateDay = second.town(late, "london").day
	check("낮은 일수 세계 먼저 저장", first.sync(early, true) and memory.value.day <= lateDay)
	second.give(late, "london", "wool", 1)
	check("시계 충돌 시 오래된 판본 덮지 않음", second.sync(late, true) == false)
	check("시계 충돌 시 더 진행한 경제 일수 보전", second.town(late, "london").day >= lateDay)
	check("경합 복구 및 교역 사건 최종 저장", second.sync(late, true)
		and memory.value.day >= lateDay and memory.value.revision == 2)
end

-- [20명 모바일 CPU] 시뮬 전체 레시피 대신 항구별 기존 가공 목록만 검사한다.
-- 세계·저장 형식 변경 없이 기존 전수 순회와 생산 재고·가격이 동일해야 한다.
do
	local Chains = require("./Shared/ProductionChains")
	local a = Eco.newWorld({ seed = 71, year = 1650 })
	local b = Eco.newWorld({ seed = 71, year = 1650 })
	local localCount = 0
	for _, t in pairs(a.towns) do
		for _, recipe in ipairs(t.industryRecipes) do
			check("항구 생산 레시피만 사전 배치 " .. t.id .. ":" .. recipe.id,
				t.produces[Chains.goodId(recipe)] == true)
			localCount += 1
		end
	end
	check("항구별 가공 목록으로 중복 검사 감소", localCount > 0 and localCount < #a.order * #Chains.Recipes)
	for _, t in pairs(b.towns) do t.industryRecipes = nil end -- 변경 전 전체 제작법 순회 방식
	Eco.run(a, 3)
	Eco.run(b, 3)
	for _, id in ipairs(a.order) do
		local t, previous = a.towns[id], b.towns[id]
		for _, g in ipairs(t.goods) do
			check("최적화 후 기존 생산 재고·가격 일치 " .. id .. ":" .. g,
				t.stock[g] == previous.stock[g] and t.price[g] == previous.price[g])
		end
	end
	local copy = Eco.restoreWorld(Eco.snapshot(a))
	check("세계 복원 시 항구별 가공 레시피 재구성", copy ~= nil and #copy.towns.london.industryRecipes > 0)
end

-- 서버 서비스: 날짜를 따라 진행하고 항구 요약을 낸다
do
	local Econ = require("./Services/Econ")({ Economy = Eco }, {})
	local st = { startYear = 1650, day = 100 }
	local n = Econ.advance(st)
	check("서비스: 따라잡기 최대 45일", n == 45, n)
	Econ.advance(st); Econ.advance(st)
	local town = Econ.town(st, "london")
	check("서비스: 항구 요약", town and town.pop > 0 and town.stage >= 1 and town.residents >= 6 and town.jobs.farmer > 0, town and town.pop)
	check("서비스: 건축물·주거·일자리", town.buildings.house > 0 and town.housing.cap > 0 and town.work.jobs > 0 and town.service.market ~= nil)
	-- 세계경제 저장·실제 건설 지출을 바꾸지 않고 항구 시각 건축에만 전달한다.
	local buildingDemand = town.construction
	check("서비스: 실제 건설 수요·지출 전달", buildingDemand ~= nil and type(buildingDemand.active) == "boolean"
		and buildingDemand.spending >= 0 and buildingDemand.house >= 0 and buildingDemand.workshop >= 0)
	local againBuild = Econ.town(st, "london").construction
	check("서비스: 건축 조회 순수성", againBuild.spending == buildingDemand.spending
		and againBuild.house == buildingDemand.house and againBuild.workshop == buildingDemand.workshop)
	do
		local w2 = Econ.macro(st, "world")
		local K = require("./Shared/KnowledgeTree")
		local mapped = 0
		for _, disc in ipairs(K.Disciplines) do
			local m = Econ.DISC_TECH[disc.id]
			local valid = m ~= nil and next(m) ~= nil
			check("활성 학문 경제 연결 " .. disc.id, valid)
			if valid then mapped += 1 end
		end
		check("명록의 모든 활성 학문에 경제 기술 기여가 있다", mapped == #K.Disciplines, mapped)
		check("약용식물학은 기존 의학 경제 기술만 공유한다", Econ.DISC_TECH.medicinal_botany == Econ.DISC_TECH.medicine
			and Econ.DISC_TECH.medicine.medicine == 1 and next(Econ.DISC_TECH.medicine, "medicine") == nil)
		check("백과 기술 상태를 항구 조회에서 노출", Econ.town(st, "london").technology.total == #Eco.CIVIL_TECH)
		check("항구 브랜드 산업 단계를 기존 경제 화면으로 전달", #Econ.town(st, "london").industries > 0)
		local before = Econ.town(st, "london").tech
		Econ.teach(st, "london", "navigation", 10)
		local after = Econ.town(st, "london").tech
		check("지식카드 보고 → 마을 기술 상승", after > before, before .. "->" .. after)
		check("모르는 학문은 무시", Econ.teach(st, "london", "nope", 5) == nil and w2 ~= nil)
	end
	check("서비스: 해역 집계", Econ.macro(st, "region", "europe").pop > 0)
	do
		local Ports = require("./Shared/Ports")
		check("교역 주문 상한: 레벨 1은 20, 30은 크게", Eco.orderCap(1) == 20 and Eco.orderCap(10) > Eco.orderCap(5) and Eco.orderCap(30) > 150 and Eco.orderCap(30) < 600, Eco.orderCap(30))
		local port = Ports.Ports["london"]
		local gid = port.produces[1]
		local lim = Econ.limits(st, "london", gid)
		check("교역 한도: 특산품은 재고가 있고 사줄 양은 적다", lim and lim.supply > 50 and lim.absorb < lim.supply, lim and (lim.supply .. "/" .. lim.absorb))
		local dgid = port.demands[1]
		local dl = Econ.limits(st, "london", dgid)
		-- [교역 상황] 수요품도 세계경제에 따른 과잉재고가 있으면 항상 매입 우위는 아니다.
		-- 실제 서비스의 거래로 재고를 줄인 뒤 부족 상태의 동적 매입 한도를 검사한다.
		check("교역 한도: 수요품은 실물 재고에 따른 한도가 있다", dl and dl.supply >= 0 and dl.absorb >= Eco.MIN_ABSORB, dl and (dl.supply .. "/" .. dl.absorb))
		if dl and dl.supply >= dl.absorb then
			Econ.take(st, "london", dgid, dl.supply)
			dl = Econ.limits(st, "london", dgid)
		end
		check("교역 한도: 재고 부족 수요품은 사줄 양이 재고보다 많다", dl and dl.absorb > dl.supply, dl and (dl.supply .. "/" .. dl.absorb))
		Econ.take(st, "london", gid, lim.supply)
		local after = Econ.limits(st, "london", gid)
		check("산 만큼 마을 재고가 줄어 한도가 줄어든다 (무한 아님)", after.supply < lim.supply and after.supply <= lim.supply * 0.8, lim.supply .. "->" .. after.supply)
		Econ.give(st, "london", dgid, dl.absorb)
		check("판 만큼 마을 재고가 늘어 사줄 양이 줄어든다", Econ.limits(st, "london", dgid).absorb < dl.absorb)
		check("취급 안 하는 물건은 한도 없음(nil)", Econ.limits(st, "london", "__none__") == nil)
	end
	check("서비스: 시뮬 없으면 nil", require("./Services/Econ")({}, {}).town(st, "london") == nil)
end
-- 실제 지식 보고 서비스가 1650년의 요건 준비된 항구에 마지막 공예 연구치를 넣으면 즉시 채택한다.
do
	local c = Eco.newWorld({ seed = 8, year = 1650 })
	local london = c.towns.london
	local steam = Eco.CIVIL_TECH_BY_ID.steam_pumping
	london.stage, london.treasury = steam.stage, steam.cost
	for _, field in ipairs(Eco.TECH_FIELDS) do london.tech[field] = 0.7 end
	london.tech.craft = steam.level - 0.01
	london.civTech.glassmaking = true
	london.stock.coal = 1
	local snapshot = Eco.snapshot(c)
	local Econ = require("./Services/Econ")({ Economy = Eco }, {})
	Econ.bindStore({ GetAsync = function() return snapshot end }, "test")
	local state = { startYear = 1650, day = 0 }
	local taught = Econ.teach(state, "london", "mechanics", 1)
	local client = Econ.town(state, "london").technology
	local row
	for _, candidate in ipairs(client.rows) do if candidate.id == steam.id then row = candidate break end end
	check("지식 보고 서비스가 게임 연도보다 이르게 도시 발명을 실용화",
		taught and taught.civTech[steam.id] and taught.treasury == 0 and taught.tech.craft >= steam.level
		and client.year == 1650 and row and row.status == "adopted" and row.since == steam.since)
	local repeated = Econ.teach(state, "london", "mechanics", 1)
	check("지식 추가 보고가 도시 기술 비용과 효과를 재적용하지 않음",
		repeated and repeated.treasury == 0 and math.abs(repeated.civBonus.craft - 1.06) < 1e-9)
end

-- [국가의 경제 경쟁] 실제 도시 채택과 기존 판매/관세·협정·스냅샷 연결.
do
	local N = Eco.Nations
	local P = require("./Shared/Ports")
	type PolicyService = { tariffPolicy: (state: any, portId: string) -> any }
	type SaleOrder = { goodId: string, amount: number }
	type SaleService = {
		tariffRate: (state: any) -> number,
		handlers: { [string]: (state: any, order: SaleOrder, ctx: any) -> (boolean, string) },
	}
	-- 기존 서비스의 D/S 주입 형식과 이 픽스처가 호출하는 API 경계를 명시한다.
	local CoreEcon: (any, any) -> PolicyService = require("./Services/Econ")
	local CoreTrade: (any, any) -> SaleService = require("./Services/Trade")
	local TM = require("./Shared/TradeMath")
	local function fresh(political)
		local world = Eco.newWorld({ seed = 19, year = 1650 })
		local towns = {}
		for _, id in ipairs({ "amsterdam", "copenhagen", "london", "lisbon" }) do
			local t = assert(world.towns[id], id)
			towns[id] = t
			t.stage, t.stability, t.civTech, t.neighbors = 2, 0.75, {}, {}
		end
		world.order, world.towns = { "amsterdam", "copenhagen", "lisbon", "london" }, towns
		towns.london.neighbors = {{ id = "amsterdam", d = 390 }}
		towns.amsterdam.neighbors = {{ id = "london", d = 390 }, { id = "copenhagen", d = 625 }}
		towns.copenhagen.neighbors = {{ id = "amsterdam", d = 625 }}
		world.nations = N.init(world)
		local st = world.nations
		local home, rival, partner = towns.london.country, towns.amsterdam.country, towns.copenhagen.country
		st.states[home].rel[rival], st.states[rival].rel[home] = 0, 0
		if political then
			local s = st.states[rival]
			s.regime = "parliament"
			for _, f in ipairs(N.FIELDS) do s.focus[f] = if f == "trade" then 0.13 else 0.87 / 6 end
		end
		st.states[rival].rel[partner], st.states[partner].rel[rival] = 32, 22
		return world, home, rival, partner
	end
	local function adopt(world, port)
		local t = world.towns[port]
		t.tech.sea, t.treasury = 1.25, 500
		local before = t.treasury
		Eco.adoptTechnologies(t)
		check("정밀 해도 실채택: 기존 기술·도시·국고 판정으로 비용 차감", t.civTech.navigation_charts and t.treasury < before)
	end
	local function step(world, day)
		world.day = day
		N.step(world)
	end
	local function policy(world, port, home)
		return N.tariffPolicy(world.nations, world, port, home)
	end
	local function settlement(world, port, home)
		local worldE = setmetatable({ newWorld = function() return world end }, { __index = Eco })
		local defs: { [string]: any } = { Ports = P, Economy = worldE, Specialties = { NationPower = { [home] = home } },
			TradeMath = TM, Careers = { sellBonus = function() return 0 end },
			Quests = { BattleChest = { creditTrade = function() return {} end } } }
		local S: { [string]: any } = {
			Econ = { tariffPolicy = CoreEcon(defs, {}).tariffPolicy },
			State = { shipDef = function() return { trait = {} } end, gainXp = function() end,
				removeCargo = function(state, good, amount) state.cargo[good] -= amount end },
			History = { mult = function() return 1 end },
			Perk = { sellBonus = function() return 0 end, gainSpec = function() end },
			Harbor = { sellBonus = function() return 0 end },
			Order = { sellBonus = function() return 0 end }, Facility = { titleBonus = function() return 0 end },
			Build = { sellBonus = function() return 0 end }, Knowledge = { goodsMult = function() return 1 end },
		}
		local service: SaleService = CoreTrade(defs, S)
		local state = { startYear = 1650, day = world.day, nationId = home, portId = port, rep = {},
			coins = 0, cargo = { silk = 20 }, basis = { silk = 0 }, careers = { trade = { level = 1 } } }
		local market = { get = function() return 1 end, eventMult = function() return 1 end, set = function() end }
		local rate = service.tariffRate(state)
		local ok, msgs = service.handlers.Sell(state, { goodId = "silk", amount = 20 }, { market = market })
		check("교역소 실제 판매 경로", ok and state.cargo.silk == 0, msgs)
		return state.coins, rate, msgs
	end

	local world, home, rival, partner = fresh(false)
	step(world, 30)
	check("미채택 도시에는 대응·할인 없음", not world.nations.tradeChartSeen.london and not policy(world, "amsterdam", home).market)
	local base, rate0 = settlement(world, "amsterdam", home)
	adopt(world, "london")
	check("기술 채택만으로 월간 판정 이전 관세는 불변", not policy(world, "amsterdam", home).market)
	step(world, 60)
	local market = policy(world, "amsterdam", home).market
	check("통상형 이웃: 시장 하나에 120일 임시 인하", market and market.kind == "tariff" and market.origin == "london"
		and market.untilDay == 180 and world.nations.states[rival].marketResponseUntil == 240)
	check("항구 해당 판매에만 적용, 자국·다른 항구에는 없음", not policy(world, "copenhagen", home).market and not policy(world, "amsterdam", rival).market)
	local gained, rate1 = settlement(world, "amsterdam", home)
	check("실제 순정산이 달라지고 기초세율 대비 80%", gained > base and math.abs(rate1 - rate0 * 0.80) < 1e-9)
	local shown = N.summary(world.nations, world, "amsterdam", home)
	check("기존 국가 요약에 실제 적용 원인과 기간", shown and string.find(table.concat(shown.lines, " "), "판매 관세를 평소의 80%만", 1, true) ~= nil)
	step(world, 60)
	check("동일 날짜 다시 계산해도 새 대응 없음", policy(world, "amsterdam", home).market == market)
	world.towns.lisbon.neighbors = {{ id = "amsterdam", d = 850 }}
	adopt(world, "lisbon")
	step(world, 90)
	check("다른 채택도 관세 경쟁 대기 중이면 덮어쓰지 않음", world.nations.tradeChartSeen.lisbon and policy(world, "amsterdam", home).market == market)
	local snap = Eco.snapshot(world)
	local restored = Eco.restoreWorld(snap)
	local after = restored and policy(restored, "amsterdam", home).market
	check("기존 세계 저장 왕복 시 취지·만기·관세 유지", after and after.origin == "london" and after.untilDay == 180
		and restored.nations.tradeChartSeen.london and restored.nations.tradeChartSeen.lisbon)
	step(world, 180)
	check("120일 만기 직후 판매 관세 복구", not policy(world, "amsterdam", home).market and world.nations.marketResponses[rival] == nil)
	step(world, 270)
	check("대기 종료 뒤 예전 채택 소급 재실행 없음", next(world.nations.marketResponses) == nil)

	local old = Eco.snapshot(world)
	old.nations.tradeChartSeen, old.nations.marketResponses = nil, nil
	local legacy = Eco.restoreWorld(old)
	step(legacy, 300)
	check("구버전 기존 해도는 복원 직후 새 경제 경쟁 없음", legacy.nations.tradeChartSeen.london
		and next(legacy.nations.marketResponses) == nil)
	old.nations = nil
	local preNation = Eco.restoreWorld(old)
	step(preNation, 300)
	check("국가 필드 없는 세계 저장도 기존 해도 재실행 없음", preNation.nations.tradeChartSeen.london
		and next(preNation.nations.marketResponses) == nil)

	local pactWorld, lead, a, b = fresh(true)
	adopt(pactWorld, "london")
	step(pactWorld, 30)
	local pact = policy(pactWorld, "amsterdam", b).market
	check("정치형 이웃: 상호 신용 있는 다른 교역항과 실제 한시 협정", pact and pact.kind == "pact" and pact.partner == b
		and pact.partnerPort == "copenhagen" and pactWorld.nations.states[a].pacts[b].kind == "trade"
		and pactWorld.nations.states[b].pacts[a].untilDay == 150)
	check("협정 양방향 정산 적용, 원기술 국가엔 할인 없음", policy(pactWorld, "copenhagen", a).market == pact
		and not policy(pactWorld, "amsterdam", lead).market)
	local activePact = Eco.restoreWorld(Eco.snapshot(pactWorld))
	check("한시 협정 저장 왕복과 실제 파트너 확인", activePact and policy(activePact, "amsterdam", b).market
		and policy(activePact, "copenhagen", a).market)
	pactWorld.nations.states[b].pacts[a] = nil
	check("파기된 협정은 양방향 할인 없음", not policy(pactWorld, "amsterdam", b).market and not policy(pactWorld, "copenhagen", a).market)
	step(activePact, 150)
	check("협정 만기 직후 상호 할인과 신규 유형 제거", not policy(activePact, "amsterdam", b).market
		and not policy(activePact, "copenhagen", a).market)
	local noPartner, _, ar, bp = fresh(true)
	noPartner.nations.states[ar].rel[bp], noPartner.nations.states[bp].rel[ar] = 0, 0
	adopt(noPartner, "london")
	step(noPartner, 30)
	check("신용·이해관계 없는 제3국에는 협정/관세/선전포고 없음", next(noPartner.nations.marketResponses) == nil
		and not noPartner.nations.states[ar].pacts[bp] and not noPartner.nations.states[ar].war)
end

-- 세계 박람회는 문화·도시 기술·진짜 등록 상품만 사용한다. 개인 전시 보상과 별개다.
do
	local Expo = require("./Shared/WorldExpo")
	local Ports = require("./Shared/Ports")
	local Chains = require("./Shared/ProductionChains")
	local w = Eco.newWorld({ seed = 19, year = 1650 })
	local origin, host, rival = w.towns.busan, w.towns.lisbon, w.towns.nagasaki
	local good = "b_busan_ginseng_medicine"
	local function onlyCandidates(world)
		for _, city in pairs(world.towns) do city.stage = 1 end
	end
	local function qualify(city, nation, culture, tech)
		city.stage, city.bld.market = 3, 1
		nation.culture.level, nation.dev.culture = 2, culture
		for _, field in ipairs(Eco.TECH_FIELDS) do city.tech[field] = tech end
	end
	onlyCandidates(w)
	qualify(host, w.nations.states.portugal, 80, 1.65)
	qualify(rival, w.nations.states.japan, 40, 1.30)
	w.nations.states.japan.power = 1e9
	w.nations.states.japan.armyPower = 1e9
	w.nations.states.japan.navyPower = 1e9
	origin.stage, origin.bld.market, origin.prosperity = 3, 0, 1
	origin.tech.craft, origin.tech.commerce, origin.tech.sea = 1.4, 1.3, 1.1
	origin.stock[good], origin.dem[good], host.stock[good], host.dem[good] = 100, 2, 0, 0.1
	origin.price[good], host.price[good] = Ports.Goods[good].basePrice * 0.4, Ports.Goods[good].basePrice * 3
	check("세계 박람회 산지·지정 수요·등록 상품 실제 확인", host.demands[good] and origin.produces[good]
		and table.find(Chains.BrandById[good].destinations, host.id) ~= nil and origin.region ~= host.region)

	w.day = Expo.OPEN_DAY - 1
	check("세계 박람회 개막 전 개최 자격과 준비를 구분", Eco.worldExpoView(w, host.id).state == "eligible"
		and Eco.worldExpoView(w, origin.id).state == "pending")
	local beforeSource, beforeHost = origin.stock[good], host.stock[good]
	local coinsWorld = host.treasury
	w.day += 1
	Eco.stepWorldExpo(w)
	local v = Eco.worldExpoView(w, host.id)
	check("세계 박람회는 군사력이 아닌 문화와 기술의 항구를 선택", v.state == "open" and v.hostId == host.id and v.atHost
		and Eco.worldExpoView(w, rival.id).hostId == host.id and #Eco.worldExpoView(w, rival.id).offers == 0)
	local arrival
	for _, offer in ipairs(v.offers) do if offer.id == good then arrival = offer break end end
	check("개막 시 실제 출품의 시장 재고가 생김", arrival and arrival.arrived and arrival.supply > 0 and arrival.originId == origin.id)
	check("출품 재고 보존과 정상 교역 장부", host.stock[good] > beforeHost
		and math.abs((origin.stock[good] + host.stock[good]) - (beforeSource + beforeHost)) < 1e-8
		and origin.exports[good] > 0 and origin.tradeOut > 0 and host.tradeIn > 0 and host.treasury == coinsWorld)
	local afterSource, afterHost, afterValue = origin.stock[good], host.stock[good], host.tradeIn
	Eco.stepWorldExpo(w)
	check("같은 날 재시도 무효", origin.stock[good] == afterSource and host.stock[good] == afterHost and host.tradeIn == afterValue)

	local packed = Eco.snapshot(w)
	local restoredA, restoredB = Eco.restoreWorld(packed), Eco.restoreWorld(packed)
	check("현 세계 저장 형식과 호스트·도착·원산지 복원", packed.schema == Eco.WORLD_SCHEMA
		and restoredA.worldExpo.host == host.id and restoredA.worldExpo.lastDispatchDay == w.day
		and Eco.worldExpoView(restoredA, host.id).offers[1].originId == origin.id)
	Eco.stepWorldExpo(restoredA)
	check("복원한 같은 날에 전시 재고나 장부 재적용 안 함", restoredA.towns.lisbon.stock[good] == afterHost
		and restoredA.towns.lisbon.tradeIn == afterValue)
	restoredA.day += 1
	restoredB.day += 1
	Eco.stepWorldExpo(restoredA)
	Eco.stepWorldExpo(restoredB)
	check("서버 세계 재연산 시 같은 다음 날 결과", restoredA.towns.lisbon.stock[good] == restoredB.towns.lisbon.stock[good]
		and restoredA.towns.busan.stock[good] == restoredB.towns.busan.stock[good])
	local old = table.clone(packed)
	old.worldExpo = nil
	local previous = Eco.restoreWorld(old)
	check("이전 형식도 복원하되 지나간 행사를 소급 개최하지 않음", previous and previous.worldExpo == nil
		and previous.day == w.day and previous.towns.lisbon.stock[good] == afterHost)
	previous.day += 1
	Eco.stepWorldExpo(previous)
	check("구형 저장에서 진행 중 세계 박람회 재생 안 함", previous.worldExpo == nil and previous.towns.lisbon.stock[good] == afterHost)
	local forged = table.clone(packed)
	forged.worldExpo = table.clone(packed.worldExpo)
	forged.worldExpo.offers = { { id = good, origin = "london", sent = 1 } }
	check("위조한 산지/경로 제안은 복구하지 않음", Eco.restoreWorld(forged).worldExpo == nil)

	-- 실물 장부의 정상 구매. 새 Expo 지급이나 구매 엔드포인트는 없다.
	local Econ = require("./Services/Econ")({ Economy = Eco, Ports = Ports, ProductionChains = Chains }, {})
	Econ.bindStore({ GetAsync = function() return packed end }, "expo-fixture")
	local T = require("./Shared/TradeMath")
	local K = require("./Shared/KnowledgeTree")
	local C = require("./Shared/KnowledgeCards")
	local H = require("./Shared/Harbor")
	local Pace = require("./Services/Pace")({}, {})
	local pass = function() return 0 end
	local services = {
		Econ = Econ, Pace = Pace, People = { goodsBonus = function() return 1 end },
		History = { mult = function() return 1 end }, Perk = { sellBonus = pass },
		Harbor = { sellBonus = pass }, Order = { sellBonus = pass }, Facility = { titleBonus = pass }, Build = { sellBonus = pass },
		State = { shipDef = function() return {} end, cargoCapacity = function() return 20 end, cargoUsed = function(st) return st.cargo[good] or 0 end },
	}
	local defs = { Ports = Ports, TradeMath = T, Careers = { sellBonus = pass }, KnowledgeTree = K, Cards = C, Harbor = H }
	local Knowledge = require("./Services/Knowledge")(defs, services)
	services.Knowledge = {
		goodsMult = Knowledge.goodsMult, supplyMult = function() return 1 end,
	}
	local Trade = require("./Services/Trade")(defs, services)
	local state = { portId = host.id, startYear = 1650, day = 0, nationId = "portugal", coins = 500000,
		rep = {}, careers = { trade = { level = 1 } }, cargo = {}, basis = {} }
	local market = { get = function() return 1 end, eventMult = function() return 1 end, set = function() end }
	local openBefore = Econ.worldExpo(state, host.id)
	local supplyBefore = Econ.limits(state, host.id, good).supply
	local cost = T.getPrice(host.id, good, 1, Econ.marketFactor(state, host.id, good))
	local startCoins = state.coins
	local normalPolicy = Econ.tariffPolicy
	Econ.tariffPolicy = function() return { closed = true } end
	check("세계 박람회 출품에도 기존 금수와 코인·화물 보존", not Trade.handlers.Buy(state, { goodId = good, amount = 1 }, { market = market })
		and state.coins == startCoins and state.cargo[good] == nil)
	Econ.tariffPolicy = normalPolicy
	local bought = Trade.handlers.Buy(state, { goodId = good, amount = 1, quotedTotal = cost }, { market = market })
	check("박람회 실제 교역소 구매가 기존 가격과 재고를 사용", openBefore.atHost and supplyBefore > 0 and bought and state.cargo[good] == 1
		and state.coins == startCoins - cost and Econ.limits(state, host.id, good).supply < supplyBefore)
	check("박람회가 등록되지 않은 상품이나 산지 외 재고를 만들지 않음", state.cargo.unknown_expo_good == nil
		and Econ.limits(state, "dublin", good).supply == 0)

	local private = { portId = host.id, day = 0, coins = 10000, fame = 0, harbor = { [host.id] = H.THRESHOLDS[2] },
		discovered = { bot_ginseng_root = true }, reported = {}, cargo = {}, worldExpo = openBefore }
	check("개인 박람회 기존 표본 상금·명성·출품 수 동일", Knowledge.handlers.Expo(private, { form = "specimen" })
		and private.coins == 10144 and private.fame == 12 and private.academy.expos == 1)
	check("세계 박람회 열려도 개인 중복 보상을 열지 않음", not Knowledge.handlers.Expo(private, { form = "specimen" })
		and private.coins == 10144 and private.academy.expos == 1)

	origin.stock[good] = origin.dem[good] * 6
	w.day += 1
	Eco.stepWorldExpo(w)
	check("산지 비축뿐이면 행사라도 새로 운송하지 않음", origin.stock[good] == 12 and host.stock[good] == afterHost)
	origin.stock[good], host.price[good] = 100, origin.price[good]
	w.day += 1
	Eco.stepWorldExpo(w)
	check("운송비를 감안한 시장 가격차가 없으면 강제로 운송하지 않음", origin.stock[good] == 100 and host.stock[good] == afterHost)
	host.price[good] = Ports.Goods[good].basePrice * 3
	for step = w.day + 1, Expo.OPEN_DAY + Expo.DURATION_DAYS - 1 do
		w.day = step
		Eco.stepWorldExpo(w)
	end
	local sent
	for _, offer in ipairs(w.worldExpo.offers) do if offer.id == good then sent = offer.sent end end
	check("여러 날 팔아도 세계 박람회 회차 물량 상한을 넘지 않음", sent == Expo.MAX_PER_OFFER and host.stock[good] <= Expo.MAX_PER_OFFER + 1e-8)
	local closeStock, closeValue = host.stock[good], host.tradeIn
	w.day = Expo.OPEN_DAY + Expo.DURATION_DAYS
	Eco.stepWorldExpo(w)
	check("폐막 후 새 운송·표시는 멈추고 이미 도착한 실물 재고는 보존", Eco.worldExpoView(w, host.id).state == "closed"
		and #Eco.worldExpoView(w, host.id).offers == 0 and host.stock[good] == closeStock and host.tradeIn == closeValue)

	onlyCandidates(w)
	w.day = Expo.YEAR_DAYS + Expo.OPEN_DAY
	Eco.stepWorldExpo(w)
	check("적격 도시 없는 해는 안전하게 미개최", Eco.worldExpoView(w, host.id).state == "no_host" and w.worldExpo.host == nil)
	qualify(rival, w.nations.states.japan, 90, 1.8)
	local nextOrigin, nextGood = w.towns.venice, "b_venice_fine_glass"
	nextOrigin.stage, nextOrigin.bld.market, nextOrigin.prosperity = 3, 0, 1
	nextOrigin.tech.craft, nextOrigin.tech.commerce, nextOrigin.tech.sea = 1.5, 1.3, 1.1
	nextOrigin.stock[nextGood], nextOrigin.dem[nextGood] = 100, 1
	nextOrigin.price[nextGood], rival.price[nextGood] = Ports.Goods[nextGood].basePrice * 0.4, Ports.Goods[nextGood].basePrice * 3
	w.day += 1
	Eco.stepWorldExpo(w)
	check("같은 해에 뒤늦게 두 번째 개최하지 않음", w.worldExpo.host == nil)
	w.day = Expo.YEAR_DAYS * 2 + Expo.OPEN_DAY
	Eco.stepWorldExpo(w)
	check("다음 회차는 같은 승자 고정 없이 새 문화·기술 조건으로 선정", Eco.worldExpoView(w, rival.id).hostId == rival.id)

	-- 더 높은 점수라도 외국 출품이 하나도 없는 도시는 정식 개최가 열리지 않는다.
	local empty = Eco.newWorld({ seed = 32, year = 1650 })
	onlyCandidates(empty)
	qualify(empty.towns.seville, empty.nations.states.spain, 98, 1.9)
	empty.day = Expo.OPEN_DAY - 1
	check("선정 전 도시 자격은 있어도 실제 출품이 없는 경우 구분", Eco.worldExpoView(empty, "seville").state == "eligible")
	empty.day += 1
	Eco.stepWorldExpo(empty)
	check("문화와 기술 경쟁 점수가 높아도 실물 운송이 불가하면 행사 열지 않음", Eco.worldExpoView(empty, "seville").state == "no_host")

	-- 공개 시뮬의 일일 진입점 자체에서도 선정 단계에 도달한다.
	local tick = Eco.newWorld({ seed = 27, year = 1650 })
	onlyCandidates(tick)
	qualify(tick.towns.lisbon, tick.nations.states.portugal, 90, 1.8)
	local supplier = tick.towns.busan
	supplier.stage, supplier.bld.market, supplier.prosperity = 3, 0, 1
	supplier.tech.craft, supplier.tech.commerce, supplier.tech.sea = 1.5, 1.3, 1.1
	supplier.stock[good], supplier.dem[good], supplier.price[good] = 100, 2, Ports.Goods[good].basePrice * 0.4
	tick.towns.lisbon.price[good] = Ports.Goods[good].basePrice * 3
	tick.day = Expo.OPEN_DAY - 1
	Eco.step(tick)
	check("세계 일일 시뮬이 정해진 개막 날 실제 행사를 고름", tick.day == Expo.OPEN_DAY
		and tick.worldExpo and Eco.worldExpoView(tick, "lisbon").hostId == "lisbon")
end

-- 도시 특허: 두 독립한 권위 있는 보고 → NPC의 제한적 집행 → 실제 창고/시 국고 및 충돌 재적용.
do
	local D = { Economy = Eco, Ports = require("./Shared/Ports"), Facilities = require("./Shared/Facilities"),
		KnowledgeTree = require("./Shared/KnowledgeTree"), Cards = require("./Shared/KnowledgeCards") }
	local Econ = require("./Services/Econ")
	local Knowledge = require("./Services/Knowledge")
	local function simulate(w)
		local doc = Eco.snapshot(w)
		doc.revision = 1
		local ds = {}
		function ds:GetAsync(_key) return doc end
		function ds:UpdateAsync(_key, update)
			local nextDoc = update(doc)
			if nextDoc then doc = nextDoc end
			return nextDoc
		end
		local function connect(writer)
			local services = { Harbor = { level = function() return 2 end },
				Village = { portDev = function(state, _portId) return { level = state.visitLevel or 2 } end },
				Pace = { RARITY_DAYS = { Common = 1 }, addMsg = function() end },
				Perk = { addAffinity = function() end } }
			services.Econ = Econ(D, services)
			services.Econ.bindStore(ds, writer)
			return services.Econ, Knowledge(D, services).handlers
		end
		return connect, ds
	end
	local function scenario()
		local w = Eco.newWorld({ seed = 48, year = 1517 })
		local t = w.towns.venice
		t.stage, t.treasury = 3, 100
		t.bld.warehouse = math.max(0, Eco.buildingTargets(t).warehouse - 2)
		return w, t
	end
	local function known()
		return { portId = "venice", nationId = "france", startYear = 1517, day = 0, coins = 1, fame = 0,
			discovered = {}, reported = { law_treaty_discovery = true, pol_assembly_observation = true } }
	end
	local law, politics = "law_treaty_discovery", "pol_assembly_observation"
	local cityWorld, t = scenario()
	local before = t.bld.warehouse
	local connect, ds = simulate(cityWorld)
	local first, client = connect("first")
	local player = known()
	player.reported = {}
	player.discovered[law], player.discovered[politics] = true, true
	check("도시 특허: 실제 세계의 원래 저장에는 허가·증축 영수증 없음", ds:GetAsync("world").urbanCharter == nil)
	check("도시 특허: 발견 또는 위조 권한만으로 지출 불가",
		not client.RequestUrbanCharter(player, { owner = "venice", amount = 900, reports = { law, politics } })
			and first.town(player, "venice").urbanCharter.status == "reports")
	player.portId = "lisbon"
	check("도시 특허: 실제 리스본 서재 보고가 법학 증빙", client.ReportKnowledge(player, { scholarId = "port_report", cardId = law })
		and player.reported[law] == true and D.KnowledgeTree.ById[law].disc == "law")
	check("도시 특허: 다른 도시에서 요청 불가", not client.RequestUrbanCharter(player, { portId = "venice" }))
	player.portId = "venice"
	check("도시 특허: 법학만 보고하면 아직 잠김", not client.RequestUrbanCharter(player, {})
		and first.town(player, "venice").urbanCharter.evidence[1].done
		and not first.town(player, "venice").urbanCharter.evidence[2].done)
	player.portId = "london"
	check("도시 특허: 실제 런던 서재 보고가 별도 정치학 증빙", client.ReportKnowledge(player, { scholarId = "port_report", cardId = politics })
		and player.reported[politics] == true and D.KnowledgeTree.ById[politics].disc == "political_science")
	player.portId, player.visitLevel = "venice", 1
	check("도시 특허: 아직 방문할 수 없는 서재에서는 집행 불가", not client.RequestUrbanCharter(player, {})
		and first.town(player, "venice").urbanCharter.status == "scholar")
	player.visitLevel, player.pendingBattle = 2, {}
	check("도시 특허: 전투 중 무단 요청 불가", not client.RequestUrbanCharter(player, {})
		and first.town(player, "venice").urbanCharter.status == "ashore")
	player.pendingBattle = nil
	local purse, fame = player.coins, player.fame
	local candidate = first.town(player, "venice").urbanCharter
	check("도시 특허: 일반 타국 보고자에게 유효한 시정 심사", candidate.status == "ready"
		and candidate.after > candidate.capacity and candidate.cost > 0)
	check("도시 특허: 제출로 실물 창고를 시 국고에서 증축", client.RequestUrbanCharter(player, {})
		and first.town(player, "venice").urbanCharter.capacity == candidate.after and player.coins == purse and player.fame == fame)
	check("도시 특허: 같은 서버에서 중복 지출 불가", not client.RequestUrbanCharter(player, {}))
	check("도시 특허: 기존 세계 저장 경로로 지급 증빙 저장", first.sync(player, true))
	local saved = ds:GetAsync("world")
	local built = saved.towns.venice
	check("도시 특허: 기존 건설과 동일한 시설당 비용을 정확하게 한 번 차감", math.abs(built.bld.warehouse - before - candidate.amount) < 1e-9
		and math.abs(built.treasury - (100 - candidate.cost)) < 1e-9 and built.cov.warehouse > 0)
	local reset = assert(Eco.restoreWorld(saved))
	check("도시 특허: 재접속에도 실물 효과 영수증 유지, 지급은 재개되지 않음", reset.urbanCharter ~= nil
		and not Eco.applyUrbanCharter(reset, "venice") and not Eco.applyUrbanCharter(reset, "london")
		and reset.towns.venice.treasury == built.treasury)
	local invalid = Eco.snapshot(reset)
	invalid.urbanCharter = { cost = -1 }
	local invalidLoaded = assert(Eco.restoreWorld(invalid))
	check("도시 특허: 손상된 영수증을 성공으로 보이거나 다시 잔액을 차감하지 않음",
		Eco.urbanCharterView(invalidLoaded, "venice").status == "record_unavailable" and not Eco.applyUrbanCharter(invalidLoaded, "venice"))
	local _, reload = connect("reload")
	check("도시 특허: 로드 이후 다른 플레이어도 중복 승인 불가", not reload.RequestUrbanCharter(known(), {}))

	local blocked, poor = scenario()
	poor.treasury = 0
	local poorServer = simulate(blocked)
	local checkPoor, poorActions = poorServer("poor")
	check("도시 특허: 국고 부족하면 재료·기록·예산 변화 없음", not poorActions.RequestUrbanCharter(known(), {})
		and checkPoor.town(known(), "venice").urbanCharter.status == "treasury" and not blocked.urbanCharter)
	poor.treasury, poor.stage = 100, 1
	check("도시 특허: 창고 운영 도시 단계 필요", Eco.urbanCharterView(blocked, "venice").status == "stage")
	poor.stage = 3
	local ordinary = Eco.buildingTargets(poor).warehouse
	poor.bld.warehouse = ordinary
	local reserve = Eco.urbanCharterView(blocked, "venice")
	check("도시 특허: 일상 수요 충족 뒤에도 별도 비축분 1회 제안 가능", reserve.status == "ready"
		and reserve.amount <= math.max(0.05, ordinary * 0.01) and reserve.after > reserve.capacity)
	poor.bld.warehouse = ordinary * 1.02 + 0.1
	check("도시 특허: 비축량까지 충분하면 추가 건축 불가", Eco.urbanCharterView(blocked, "venice").status == "sufficient")
	poor.bld.warehouse = poor.bld.warehouse - 2
	blocked.nations.owner.venice = "france"
	check("도시 특허: 점령 발생 시 기존 시정의 법적 허가 불가", Eco.urbanCharterView(blocked, "venice").status == "authority")
	blocked.nations.owner.venice = nil
	blocked.nations.states.venice.regime = "parliament"
	check("도시 특허: 통치 제도 변경 이후 이전 시정 권한 가정 금지", Eco.urbanCharterView(blocked, "venice").status == "authority")

	local concurrent = scenario()
	local concurrentConnect, concurrentDS = simulate(concurrent)
	local x, one = concurrentConnect("one")
	local y, two = concurrentConnect("two")
	local reporter = known()
	check("도시 특허: 서버 두 곳의 같은 이전 판본에서 재생성 가능한 경쟁", one.RequestUrbanCharter(reporter, {})
		and two.RequestUrbanCharter(reporter, {}))
	check("도시 특허: 경합 후 기존 UpdateAsync 리베이스가 지출을 중복 적용하지 않음",
		x.sync(reporter, true) and not y.sync(reporter, true) and y.sync(reporter, true))
	local final = concurrentDS:GetAsync("world")
	check("도시 특허: 공유 판본에 동일 도시 창고와 시 국고 한 번만 집행", math.abs(final.towns.venice.bld.warehouse - built.bld.warehouse) < 1e-9
		and math.abs(final.towns.venice.treasury - built.treasury) < 1e-9 and final.urbanCharter.cost == saved.urbanCharter.cost)

	-- 데이터 조작 없이 시뮬레이션을 진행한 오래된 도시에서도 기존 100% 수요와 별도로 비축 증축 가능.
	local mature = Eco.newWorld({ seed = 21777, year = 1517 })
	Eco.run(mature, 45)
	local oldTown = mature.towns.venice
	local priorTarget = Eco.buildingTargets(oldTown).warehouse
	local maturePlan = Eco.urbanCharterView(mature, "venice")
	check("도시 특허: 보통 시뮬레이션 45일 뒤 베네치아에서 건설 목표는 유지하고 유료 비축 증축",
		maturePlan.status == "ready" and Eco.applyUrbanCharter(mature, "venice")
			and oldTown.bld.warehouse > priorTarget and Eco.buildingTargets(oldTown).warehouse == priorTarget)

	local rebase = scenario()
	local rebaseConnect, rebaseDS = simulate(rebase)
	local main = rebaseConnect("unrelated")
	local queued, request = rebaseConnect("queued")
	check("도시 특허: 다른 거래와 동시에 기존 시정 작업 제출", request.RequestUrbanCharter(reporter, {}))
	main.give(reporter, "lisbon", "timber", 2)
	check("도시 특허: 다른 도시 거래가 먼저 저장되어도 유효한 안건은 1회 적용",
		main.sync(reporter, true) and not queued.sync(reporter, true) and queued.sync(reporter, true)
		and rebaseDS:GetAsync("world").urbanCharter ~= nil
		and rebaseDS:GetAsync("world").towns.venice.treasury == built.treasury)
end

print(string.format("economy: %d passed, %d failed", passed, failed))
if failed > 0 then error("economy tests failed") end
