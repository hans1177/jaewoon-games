-- 가상 세계 사건의 이야기·판정 정의. 실제 역사, 카드, 재화, 관세나 영토는 변경하지 않는다.
-- detect(world, portId, town, ctx) -> fingerprint?, baseline?
-- resolve(world, portId, town, ctx, arc) -> {code, headline, summary}?
-- 선택지는 실제 기능 안내(action) 또는 아직 실행할 수 없는 제안(proposal)이다.
local function value(record, key)
	return if type(record) == "table" then record[key] else nil
end

local function number(x)
	return type(x) == "number" and x == x and x > -1e14 and x < 1e14
end

local function measure(record, key)
	local x = value(record, key)
	return if number(x) and x >= 0 then x else nil
end

local function ratio(a, b)
	return if number(a) and number(b) and a >= 0 and b > 0 then a / b else nil
end

local function below(x, cutoff)
	return x ~= nil and x < cutoff
end

local function atLeast(x, cutoff)
	return x ~= nil and x >= cutoff
end

local function cover(t, good)
	return ratio(measure(t.stock, good), measure(t.dem, good))
end

local function tradeShare(t)
	local incoming, outgoing = measure(t, "tradeIn"), measure(t, "tradeOut")
	return if incoming and outgoing then ratio(incoming + outgoing, measure(t, "gdp")) else nil
end

local function stage(t, minimum)
	return atLeast(measure(t, "stage"), minimum)
end

local function owner(w, id, town)
	local n = w.nations
	if type(n) ~= "table" then return nil end
	local sovereign = value(n.owner, id)
	if sovereign and value(n.states, sovereign) then return sovereign end
	sovereign = value(n.liege, town.country) or town.country
	return if value(n.states, sovereign) then sovereign else nil
end

local function pact(w, a, b, kind)
	local n = w.nations
	if not a or not b or a == b or not n or not number(n.day) then return false end
	local A, B = value(n.states, a), value(n.states, b)
	if not A or not B or value(A.war, "foe") == b or value(B.war, "foe") == a then return false end
	local AB, BA = value(A.pacts, b), value(B.pacts, a)
	local expiry = measure(AB, "untilDay")
	return value(AB, "kind") == kind and value(BA, "kind") == kind and expiry ~= nil
		and expiry == measure(BA, "untilDay") and expiry > n.day
end

local function neighbor(w, t, limit, predicate)
	local best, bestDistance = nil, math.huge
	for _, row in ipairs(t.neighbors or {}) do
		local id, distance = row.id, measure(row, "d")
		local peer = value(w.towns, id)
		if type(id) == "string" and id ~= t.id and peer and distance and distance <= limit
			and (distance < bestDistance or (distance == bestDistance and (not best or id < best)))
			and predicate(id, peer) then
			best, bestDistance = id, distance
		end
	end
	return best
end

local function outcome(code, headline, summary)
	return { code = code, headline = headline, summary = summary }
end

local function action(id, label, detail, target)
	return { id = id, label = label, detail = detail, target = target, mode = "existing" }
end

local function proposal(id, label, detail)
	return { id = id, label = label, detail = detail, mode = "proposal" }
end

local function unavailable()
	return nil
end

local function portWithGlass(t)
	return value(t.produces, "p_glass") == true and stage(t, 3)
end

local function foodGood(t, maxCover)
	for _, good in ipairs({ "rice", "maize" }) do
		if below(cover(t, good), maxCover) and below(ratio(measure(t.out, good), measure(t.dem, good)), 0.85) then
			return good
		end
	end
	return nil
end

local function alternateRelay(w, id, t, good)
	local own = owner(w, id, t)
	if not own then return nil end
	return neighbor(w, t, 470, function(peerId, peer)
		return owner(w, peerId, peer) == own and stage(peer, 2)
			and atLeast(measure(peer.cov, "dock"), 0.95) and atLeast(cover(peer, good), 12)
	end)
end

-- 장면 시작점은 이야기의 장소다. route만 실존 UI 경로이고, 내부 건물 생성·텔레포트는 하지 않는다.
local function expoView(w, id, ctx)
	return if ctx and type(ctx.worldExpoView) == "function" then ctx.worldExpoView(w, id) else nil
end

return {
	{
		id = "silver_confidence", title = "은화 신뢰 위기", scope = "city",
		origin = "제련 공방", route = "trade",
		summary = "은화 공방은 주화용 은이 모자라자 무게를 다시 달자고 한다. 상인들은 납품과 장부 결제 중 무엇이 먼저인지 다툰다.",
		reason = "주화 가공 도시의 은 보유량이 수요 7일분 미만이고 시장 거래가 둔화.",
		durationDays = 75, cooldownDays = 150,
		choices = {
			action("supply_silver", "은 원료 들여오기", "거래소에서 은 재고를 보충한다. 실제 거래·가공 규칙을 따른다.", "trade:silver"),
			proposal("assay_or_ledger", "공동 검정·장부안 제안", "검정 기관이나 새 결제 규칙이 채택됐다고 처리하지 않는다."),
		},
		detect = function(_, _, t)
			if stage(t, 3) and value(t.produces, "p_silver_coin") == true and below(cover(t, "silver"), 7)
				and below(tradeShare(t), 0.24) then return "silver", measure(t.out, "p_silver_coin") or 0 end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			if atLeast(cover(t, "silver"), 12) and atLeast(measure(t.out, "p_silver_coin"), math.max(0.001, arc.baseline or 0)) then
				return outcome("silver_supply_recovered", "저울 위에 다시 오른 은", "은 재고가 회복됐고 주화 공방의 실제 생산도 확인됐다. 교환 비율이나 화폐 가치는 바뀌지 않았다.")
			end
			return nil
		end,
	},
	{
		id = "workshop_exodus", title = "공방 대이동", scope = "city", minDays = 3,
		supplyGoods = { coal = true },
		origin = "유리 공방", route = "trade",
		summary = "가마가 식기 시작하자 일감을 맡던 집안들이 짐을 싼다. 유리공은 여기서 연료를 구할지 다른 도시로 갈지 고민한다.",
		reason = "유리 가공 도시의 석탄이 수요 6일분 미만이고 실제 순유출이 발생.",
		durationDays = 90, cooldownDays = 180,
		choices = {
			action("supply_fuel", "남은 가마에 연료 공급", "기존 거래소의 석탄 판매로 재고를 보충한다.", "trade:coal"),
			action("look_for_neighbor", "이웃 유리 공방 찾기", "연료에 여유 있고 유리 생산이 확인되는 이웃 거래소를 살핀다.", "map:neighbor"),
		},
		detect = function(w, _, t)
			local leaving, arriving = measure(t, "migOut"), measure(t, "migIn")
			if not (portWithGlass(t) and below(cover(t, "coal"), 6) and leaving and arriving and leaving > arriving) then return nil end
			local peer = neighbor(w, t, 850, function(_, b) return portWithGlass(b) and atLeast(cover(b, "coal"), 14) end)
			return peer or "fuel", measure(t.out, "p_glass") or 0
		end,
		resolve = function(w, _, t, _, arc)
			if atLeast(cover(t, "coal"), 12) and atLeast(measure(t.out, "p_glass"), math.max(0.001, arc.baseline or 0)) then
				return outcome("kilns_recovered", "다시 불이 붙은 가마", "석탄 재고와 유리 생산이 회복됐다. 이주한 사람이 돌아왔다고 단정하지 않는다.")
			end
			local peer = value(w.towns, arc.fingerprint)
			if peer and portWithGlass(peer) and atLeast(cover(peer, "coal"), 14)
				and atLeast(measure(peer.out, "p_glass"), 0.001) and below(cover(t, "coal"), 6)
				and atLeast(measure(peer, "migIn"), 0.01) then
				return outcome("neighbor_workshops_available", "이웃 유리 공방의 주문서", "이웃 시장의 유리 생산과 인구 유입이 확인됐다. 특정 기술자나 가구의 이주는 별도로 확인되지 않았다.")
			end
			return nil
		end,
	},
	{
		id = "dock_bottleneck", title = "부두 병목", scope = "city", minDays = 3,
		origin = "부두", route = "trade",
		supplyGoods = { rice = true, maize = true },
		summary = "하역이 늦어지며 시장의 곡물이 끊긴다. 이 항구로 들여올지, 여유 있는 같은 관할의 부두를 찾을지 결정해야 한다.",
		reason = "부두 충족도 82% 미만, 실제 교역품 쌀·옥수수 중 한 품목 재고 4일치 미만, 현지 생산으로 수요를 충족하지 못함.",
		durationDays = 60, cooldownDays = 120,
		choices = {
			action("grain_delivery", "곡물을 이 항구에 공급", "부족한 쌀 또는 옥수수를 거래소에서 판매한다.", "trade"),
			action("check_relay_port", "여유 있는 부두 찾아보기", "같은 관할이고 여유 시설·곡물 재고가 있는 이웃 항구를 확인한다. 자동 항로 변경은 없다.", "map:neighbor"),
		},
		detect = function(w, id, t)
			if stage(t, 2) and t.coastal == true and below(measure(t.cov, "dock"), 0.82) then
				local good = foodGood(t, 4)
				if good then return good, alternateRelay(w, id, t, good) end
			end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			local good = arc.fingerprint
			if good ~= "rice" and good ~= "maize" then return nil end
			local crop = if good == "rice" then "쌀" else "옥수수"
			if atLeast(cover(t, good), 8) then
				return outcome("food_supply_recovered", "곡물이 시장에 돌아왔다", "시장의 " .. crop .. " 재고가 여드레 수요에 도달했다. 공급 주체와 부두 확장 여부는 재고만으로 판정하지 않는다.")
			end
			if atLeast(measure(t.cov, "dock"), 0.96) and atLeast(cover(t, good), 5) then
				return outcome("dock_recovered", "하역이 정상으로 돌아왔다", "부두 충족도와 " .. crop .. " 재고가 함께 회복됐다.")
			end
			return nil
		end,
	},
	{
		id = "border_market_union", title = "두 도시의 시장 통합", scope = "bilateral",
		origin = "시장 조합", route = "diplomacy",
		summary = "한 시장에서 매긴 비용을 다른 시장은 인정하지 않는다. 상인들은 두 관청의 답을 기다린다.",
		reason = "무역 규모가 있는 가까운 두 도시가 서로 다른 관할에 있고 실제 통상 제도·체제가 다름.",
		durationDays = 150, cooldownDays = 270,
		choices = {
			proposal("common_market_rules", "두 관청에 공통 규격 제안", "두 나라에 실제 무역 협정이 생긴 경우만 합의로 기록한다."),
			action("compare_local_routes", "다른 시장의 거래 조건 비교", "해도와 교역소에서 기존 우회 항구·실제 가격과 관세를 확인한다.", "map:market"),
		},
		detect = function(w, id, t)
			local own = owner(w, id, t)
			local state = own and value(value(w.nations, "states"), own)
			if not (state and type(state.regime) == "string" and stage(t, 2) and atLeast(tradeShare(t), 0.16)) then return nil end
			local peer = neighbor(w, t, 550, function(peerId, b)
				local other = owner(w, peerId, b)
				local B = other and value(w.nations.states, other)
				return id < peerId and B and own ~= other and type(B.regime) == "string" and B.regime ~= state.regime
					and stage(b, 2) and atLeast(tradeShare(b), 0.16)
					and value(state.war, "foe") ~= other and value(B.war, "foe") ~= own
					and not pact(w, own, other, "trade")
			end)
			if not peer then return nil end
			return peer, own .. ":" .. owner(w, peer, w.towns[peer])
		end,
		resolve = function(w, id, t, _, arc)
			local b = value(w.towns, arc.fingerprint)
			local own = owner(w, id, t)
			local other = b and owner(w, arc.fingerprint, b)
			if own and other and own .. ":" .. other == arc.baseline and pact(w, own, other, "trade") then
				return outcome("bilateral_trade_pact", "양국이 무역 협정에 서명", "두 나라 장부에 같은 무역 협정이 확인됐다. 두 도시가 하나의 국가나 시장이 된 것은 아니다.")
			end
			return nil
		end,
	},
	{
		id = "vassal_petition", title = "속국 자치 청원", scope = "nation",
		origin = "관청", route = "diplomacy",
		summary = "도시의 상인과 주민이 항구 운영과 통행 조건을 함께 논의하자는 청원을 올린다.",
		reason = "공식 종속국의 도시에서 높은 불안도와 성장 지표가 함께 확인됨. 점유지 일반에는 적용하지 않음.",
		durationDays = 180, cooldownDays = 360,
		choices = {
			proposal("seek_charter", "자치 항구 헌장 제안", "별도 자치법·세율·통행권은 당사자가 합의하기 전 변경하지 않는다."),
			action("check_neighbor_markets", "이웃 교역 조건 확인", "기존 외교·교역 화면에서 통과 가능 여부를 확인한다.", "map:diplomacy"),
		},
		detect = function(w, id, t)
			local n = w.nations
			local liege = value(value(n, "liege"), t.country)
			local port = value(value(n, "ports"), id)
			if type(liege) == "string" and owner(w, id, t) == liege and stage(t, 3)
				and atLeast(measure(port, "unrest"), 0.45) and atLeast(measure(t, "prosperity"), 0.95) then
				return liege, t.country
			end
			return nil
		end,
		resolve = function(w, id, t, _, arc)
			local n = w.nations
			if t.country == arc.baseline and not value(value(n, "liege"), t.country) and owner(w, id, t) == t.country then
				return outcome("new_native_government", "새 정부가 확인됐다", "이전 종속 관계가 끝나고 자국 정부가 기록됐다. 이 청원이 독립을 일으켰다고 판정하지 않는다.")
			end
			local current = value(value(n, "ports"), id)
			if owner(w, id, t) == arc.fingerprint and below(measure(current, "unrest"), 0.29) then
				return outcome("petition_deferred", "논의는 계속된다", "도시의 불안은 잦아들었지만 자치 헌장과 지정 관세는 아직 합의되지 않았다.")
			end
			return nil
		end,
	},
	{
		id = "shared_channel_dispute", title = "공동 수로 분쟁", scope = "bilateral",
		origin = "수로 관리소", route = "pending",
		summary = "상류와 하류의 관리가 서로 다른 공사 장부를 펼친다. 물길의 폭인지 통항 시간인지부터 따져야 한다.",
		reason = "두 관청이 실제로 관리하는 동일 수로와 공사·통항 제한 기록, 양측 동의가 필요.",
		blockedBy = "지도상의 가까운 항구를 공유 수로로 간주하지 않는다. 수로 소유·공사·통항 이력 미연결.",
		durationDays = 150, cooldownDays = 270,
		choices = {
			proposal("inspect_channel", "공동 수로 실측제 제안", "한쪽 지도만으로 상대 관할이나 공사 책임을 인정하지 않는다."),
			proposal("shared_channel_dues", "통항 시간·비용 분담안 제안", "합의 기록 없이는 통행료나 통항권을 바꾸지 않는다."),
		},
		detect = unavailable, resolve = unavailable,
	},
	{
		id = "divergent_observations", title = "서로 다른 관측 기록", scope = "research",
		origin = "관측실", route = "scholar",
		summary = "같은 천체를 적은 두 장부의 위치가 어긋난다. 날짜인지, 기구인지, 관측한 하늘이 달랐는지 확인해야 한다.",
		reason = "서로 다른 두 관측 주체가 남긴 같은 대상의 시각·장소·관측법이 필요.",
		blockedBy = "서재의 지식 보고는 실제 관측의 원본이나 국가 간 공동 연구 접수 기록이 아니다.",
		durationDays = 120, cooldownDays = 240,
		choices = {
			action("read_observation_record", "관측 기록 지식 살피기", "기존 학자창에서 준비된 관측 기록을 읽거나 보고한다.", "knowledge:ast_old_observer"),
			proposal("replicate_observation", "같은 조건으로 재관측 제안", "결과 공유와 공동 연구는 실제 두 관측을 대조한 뒤에만 판정한다."),
		},
		detect = unavailable, resolve = unavailable,
	},
	{
		id = "two_book_editions", title = "잃어버린 책의 두 판본", scope = "research",
		origin = "서재", route = "scholar",
		summary = "한 판본의 끝 문장이 다른 판본에는 여백에 적혀 있다. 누가 언제 고쳤는지는 아무도 확신하지 못한다.",
		reason = "같은 문헌에 대한 서로 다른 판본 두 건과 출처·번역 대조 기록이 필요.",
		blockedBy = "일반 문헌 지식이나 자동 분류만으로 특정 책의 실제 판본 둘이 있다고 판정하지 않는다.",
		durationDays = 120, cooldownDays = 240,
		choices = {
			action("compare_existing_reference", "판독·번역 지식 살피기", "학자창에서 기존 언어·문헌 자료를 확인한다.", "knowledge:lang_latin"),
			proposal("keep_both_editions", "두 판본 나란히 보존 제안", "원본 증거 없이 정본을 선포하거나 백과를 바꾸지 않는다."),
		},
		detect = unavailable, resolve = unavailable,
	},
	{
		id = "world_expo_bid", title = "박람회 개최권", scope = "nation",
		origin = "박람회장", route = "world_expo",
		summary = "한 도시가 새 공예를, 다른 도시가 문화와 교류를 내세운다. 승자가 정해져도 이웃 전시품은 출품할 수 있다.",
		reason = "세계 박람회가 확정·진행 중인 실제 개최지에서만 시작.",
		durationDays = 35, cooldownDays = 310,
		choices = {
			action("view_expo", "확정 개최지의 전시품 보기", "실제로 도착한 기존 전시품을 확인한다.", "expo:world"),
			proposal("joint_expo", "이웃 도시와 공동 개최 제안", "현재는 확정 개최지와 이웃 출품을 구분한다. 공동 개최·우승 처리는 하지 않는다."),
		},
		detect = function(w, id, _, ctx)
			local view, cycle = expoView(w, id, ctx), measure(w.worldExpo, "cycle")
			if view and view.state == "open" and view.hostId == id and view.atHost and cycle then
				for _, offer in ipairs(view.offers or {}) do
					if offer.arrived == true then return nil end
				end
				return id, cycle
			end
			return nil
		end,
		resolve = function(w, id, _, ctx, arc)
			local view = expoView(w, id, ctx)
			if view and view.hostId == id and view.atHost and measure(w.worldExpo, "cycle") == arc.baseline then
				if view.state == "open" then
					for _, offer in ipairs(view.offers or {}) do
						if offer.arrived == true and type(offer.originId) == "string" and offer.originId ~= id then
							return outcome("delegation_arrived", "다른 도시의 전시품이 도착", "박람회에 출품 물량이 실제 도착했다. 확정 개최권은 그대로이며 공동 개최로 기록하지 않는다.")
						end
					end
				elseif view.state == "closed" then
					return outcome("exhibition_closed", "박람회가 막을 내렸다", "시뮬레이션의 기존 박람회가 종료됐다. 대체 개최지나 추가 보상을 만들지 않는다.")
				end
			end
			return nil
		end,
	},
	{
		id = "apprentice_petition", title = "공방 도제들의 청원", scope = "city",
		origin = "공공 학당", route = "world_news",
		summary = "일은 있는데 배울 자리가 줄자 어린 견습생과 공방 조합이 야간 수업과 이름 없는 시험을 놓고 논의한다.",
		reason = "공공 학당을 채택한 도시에서 공방과 학교 수용률이 동시에 부족.",
		durationDays = 100, cooldownDays = 220,
		choices = {
			proposal("expand_school_access", "학당의 야간 수업 제안", "도시의 기존 학당 수용률을 지켜본다. 도제 자격을 임의로 낮추지 않는다."),
			proposal("retain_trial", "기존 숙련 기준 유지 검토", "시험 기준은 보존하고 훈련 자리 부족에 대한 별도 의견을 남긴다."),
		},
		detect = function(_, _, t)
			if stage(t, 3) and value(t.civTech, "public_schools") == true
				and below(measure(t.cov, "workshop"), 0.88) and below(measure(t.cov, "school"), 0.84) then
				return "public_schools"
			end
			return nil
		end,
		resolve = function(_, _, t)
			if atLeast(measure(t.cov, "school"), 0.96) and atLeast(measure(t.cov, "workshop"), 0.93) then
				return outcome("training_capacity_recovered", "배울 자리와 일할 자리가 회복됐다", "학당·공방 충족도가 회복됐다. 도제의 자격 기준이 바뀌었다는 뜻은 아니다.")
			end
			return nil
		end,
	},
	{
		id = "wandering_troupe", title = "떠돌던 악단의 정착", scope = "culture",
		origin = "장터 무대", route = "pending",
		summary = "연주자들이 짐을 풀고 첫 공연 장소를 찾는다. 한 철만 무대에 설지 이곳에서 계속 연주할지는 아직 정하지 않았다.",
		reason = "확인된 악단 방문과 실제 공연장 여유, 또는 정기 공연 예약 기록이 필요.",
		blockedBy = "일반 선술집·음악 카드·인구만으로 특정 악단이나 계약을 만들어 내지 않는다.",
		durationDays = 90, cooldownDays = 210,
		choices = {
			proposal("one_time_performance", "이번 장날 한 번 공연 제안", "한 차례 공연은 실제 방문한 악단의 수락을 기다린다."),
			proposal("recurring_play", "계절마다 열리는 공연 제안", "실제 무대·공연단 계약 없이 축제나 문화 점수를 추가하지 않는다."),
		},
		detect = unavailable, resolve = unavailable,
	},
	{
		id = "newcomer_quarter", title = "이주민의 새 거리", scope = "city",
		origin = "주택 골목", route = "world_news",
		summary = "새로 온 주민이 장터에 음식과 공예를 내놓는다. 새 시장 골목보다 지금 필요한 것은 집과 가판대일지도 모른다.",
		reason = "주민 순유입과 실제 주택 또는 시장 부족이 겹침.",
		durationDays = 110, cooldownDays = 220,
		choices = {
			proposal("share_market_stalls", "기존 시장의 자리를 함께 쓰기 제안", "시장의 실제 수용력을 확인한다. 시뮬레이션 밖의 독점·특혜를 추가하지 않는다."),
			proposal("new_market_lane", "새 골목의 가판대 허가 제안", "새 구역은 주거와 시장 여력이 확인된 다음 검토한다. 문화권을 일괄 변경하지 않는다."),
		},
		detect = function(_, _, t)
			local arriving, leaving, population = measure(t, "migIn"), measure(t, "migOut"), measure(t, "pop")
			if stage(t, 2) and population and arriving and leaving and arriving - leaving >= math.max(0.5, population * 0.00010)
				and (below(measure(t, "housingRatio"), 0.89) or below(measure(t.cov, "market"), 0.85)) then
				return "settlement"
			end
			return nil
		end,
		resolve = function(_, _, t)
			if atLeast(measure(t, "housingRatio"), 0.97) and atLeast(measure(t.cov, "market"), 0.95) then
				return outcome("market_and_housing_ready", "집과 시장에 자리가 났다", "시뮬레이션에서 주거와 시장 여력이 모두 확인됐다. 새 구역의 법적 승인이나 주민의 국적을 단정하지 않는다.")
			end
			return nil
		end,
	},
}
