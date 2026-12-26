-- 후속 가상 사건 12종. 기존 세계 수치·도감·발견 경로는 읽기 전용이다.
-- reference는 실제 등록된 참고 자료일 뿐, 해당 가상 사건의 증거가 아니다.
local function val(row, id)
	return if type(row) == "table" then row[id] else nil
end

local function num(row, id)
	local x = val(row, id)
	return if type(x) == "number" and x == x and x >= 0 and x < 1e14 then x else nil
end

local function ratio(a, b)
	return if a and b and b > 0 then a / b else nil
end

local function less(x, threshold)
	return x ~= nil and x < threshold
end

local function atLeast(x, threshold)
	return x ~= nil and x >= threshold
end

local function cover(t, id)
	return ratio(num(t.stock, id), num(t.dem, id))
end

local function outputDemand(t, id)
	return ratio(num(t.out, id), num(t.dem, id))
end

local function action(id, label, detail, target)
	return { id = id, label = label, detail = detail, target = target, mode = "existing" }
end

local function proposal(id, label, detail)
	return { id = id, label = label, detail = detail, mode = "proposal" }
end

local function result(code, headline, summary)
	return { code = code, headline = headline, summary = summary }
end

local function notWired()
	return nil
end

local function pending(d)
	d.detect, d.resolve = notWired, notWired
	return d
end

local MINED = { "coal", "iron", "copper", "silver" }
local DYES = { "indigo", "cochineal", "brazilwood", "logwood" }
local CROPS = { "maize", "rice" }
local DYE_NAME = { indigo = "쪽", cochineal = "코치닐", brazilwood = "브라질우드", logwood = "로그우드" }
local ORE_NAME = { coal = "석탄", iron = "철", copper = "구리", silver = "은" }

return {
	{
		id = "fish_left_bay", title = "물고기가 떠난 만", scope = "city",
		origin = "어시장", route = "trade", minDays = 3,
		summary = "연일 빈 바구니가 들어오자 어시장 상인들은 생선이 되돌아오기를 기다릴지, 가까운 곳에서 들여올지 논의한다.",
		reason = "생선 생산 거점의 실제 생선 공급이 평소 소비를 채우지 못하고 재고가 수요 5일분 미만.",
		reference = { siteId = "barcelona_market", cardId = "zoo_tuna" },
		supplyGoods = { fish = true }, durationDays = 60, cooldownDays = 145,
		choices = {
			action("buy_local_fish_supply", "외부 생선을 시장에 공급", "실제 시장에 생선을 팔아 재고를 보충한다.", "trade:fish"),
			proposal("survey_fishing_places", "어획 기록과 물때 비교", "지금은 어획량 반등만 확인할 수 있다. 어종 이동이나 원인을 단정하지 않는다."),
		},
		detect = function(_, _, t)
			if t.coastal == true and val(t.produces, "fish") == true and less(cover(t, "fish"), 5)
				and less(outputDemand(t, "fish"), 0.70) then return "fish" end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			if arc.fingerprint ~= "fish" then return nil end
			if atLeast(cover(t, "fish"), 9) and atLeast(outputDemand(t, "fish"), 0.90) then
				return result("fish_landings_recovered", "어획과 시장 재고가 함께 회복됐다", "집계된 어획과 생선 재고가 회복됐다. 특정 어종이 만으로 돌아왔다는 뜻은 아니다.")
			end
			if atLeast(cover(t, "fish"), 10) then
				return result("fish_market_restocked", "어시장 바구니가 채워졌다", "생선 재고가 열흘 수요를 넘었다. 현지 어획 부족의 원인은 확인되지 않았다.")
			end
			return nil
		end,
	},
	pending({
		id = "old_market_below_coast", title = "해안 아래의 옛 시장", scope = "exploration",
		origin = "해안 절개지", route = "pending",
		summary = "모래가 깎인 비탈에서 깨진 추와 기둥 자리가 드러난다. 장터였다는 말과 창고였다는 말이 엇갈린다.",
		reason = "같은 조사 구획에서 출토 위치가 남은 유물과 시장 바닥·저장 시설 증거를 대조해야 한다.",
		blockedBy = "유적 탐사와 유물 도감은 있지만 이 가상 지층의 기록과 표본 간 위치 결합은 미연결.",
		reference = { siteId = "tunis_ruins2", cardId = "relic_carthage_coin" },
		durationDays = 100, cooldownDays = 240,
		choices = {
			action("reference_coastal_ruins", "기존 해안 유적 조사", "카르타고 항구 터는 비교할 실제 기존 탐사 장소다. 이 사건의 유물은 지급하지 않는다.", "site:tunis_ruins2"),
			proposal("record_strata_in_place", "모래층과 바닥 위치를 따로 기록", "같은 층에서 나왔는지 확인하기 전에는 시장으로 지정하거나 표본을 옮기지 않는다."),
		},
	}),
	pending({
		id = "bilingual_receipts", title = "두 언어 영수증", scope = "research",
		origin = "문서 보관소", route = "pending",
		summary = "같은 장부 번호를 적은 영수증 두 장이 서로 다른 수량을 말한다. 이름이 아니라 단위와 눈금을 먼저 맞춰야 한다.",
		reason = "두 실제 거래 증빙의 번호·단위·수량을 확인하고 독립 판독 결과를 비교해야 한다.",
		blockedBy = "현재 교역 기록과 일반 장부 지식은 이 사건의 두 영수증과 번역문을 제공하지 않는다.",
		reference = { siteId = "auto_language_genoa_low", cardId = "lang_ledger" },
		durationDays = 120, cooldownDays = 250,
		choices = {
			action("read_existing_ledgers", "기존 장부 기록 읽기", "제노바 문서 보관소의 원래 비교 자료를 살핀다.", "site:auto_language_genoa_low"),
			proposal("keep_units_in_both_langs", "양쪽 단위를 병기하자는 수정안", "원 단위가 확인되기 전에는 금액·채무·관세를 바꾸지 않는다."),
		},
	}),
	{
		id = "first_unfamiliar_harvest", title = "낯선 작물 첫 수확", scope = "city",
		origin = "농장 시험밭", route = "world_news",
		summary = "농부들은 낯선 씨앗을 넓게 뿌리기 전에 시험밭의 수확량부터 보자고 한다. 장터에 내놓을지 다음 해 씨앗을 남길지도 걸려 있다.",
		reason = "개량 농업을 실제 채택한 도시의 등록 작물 생산과 수요가 확인되고 재고·생산 여력이 적음.",
		reference = { cardId = "am_maize_plant" },
		durationDays = 120, cooldownDays = 245,
		choices = {
			action("compare_crop_market", "실제 작물 수급 장부 확인", "기존 교역소에서 해당 지역 쌀·옥수수 생산량과 재고를 확인한다.", "trade"),
			proposal("reserve_seed_stock", "시험밭 씨앗을 다음 철까지 보존", "식물 표본만으로 현지 도입·재배법 개발이나 신상품 등록을 인정하지 않는다."),
		},
		detect = function(_, _, t)
			if val(t.civTech, "scientific_farming") ~= true then return nil end
			for _, id in ipairs(CROPS) do
				if val(t.produces, id) == true and less(cover(t, id), 9) and less(outputDemand(t, id), 0.82) then
					return id, num(t.out, id)
				end
			end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			local id, before = arc.fingerprint, arc.baseline
			if (id == "maize" or id == "rice") and val(t.produces, id) == true and type(before) == "number" and before >= 0
				and atLeast(num(t.out, id), math.max(0.01, before * 1.12)) and atLeast(cover(t, id), 10)
				and atLeast(outputDemand(t, id), 0.90) then
				local name = if id == "maize" then "옥수수" else "쌀"
				return result("harvest_observed", "시험밭의 수확 장부가 돌아왔다", name .. " 생산과 재고 증가를 모두 확인했다. 그 지역에서 처음 재배했다는 역사 기록은 아니다.")
			end
			return nil
		end,
	},
	pending({
		id = "winter_without_lighthouse", title = "등대 없는 겨울", scope = "exploration",
		origin = "해안 봉화 언덕", route = "pending",
		summary = "밤길을 밝히는 불이 꺼진다. 지상의 마을은 언덕에 임시 불을 둘지, 조난을 피하도록 길을 닫을지 다툰다.",
		reason = "해당 해안의 혹한 신호와 같은 시각 실제 항로 표지의 작동 중단이 모두 확인되어야 한다.",
		blockedBy = "혹한 세계 사건은 존재하지만 등대의 운영·고장·임시 신호 계약은 미연결.",
		reference = { siteId = "auto_navigation_gothenburg_low", cardId = "nav_lighthouse" },
		durationDays = 65, cooldownDays = 210,
		choices = {
			action("review_known_beacon_history", "기존 등대 기록을 찾아보기", "등대 지식은 이 사건의 장비 상태와 별도다.", "site:auto_navigation_gothenburg_low"),
			proposal("temporary_beacon", "임시 신호·야간 우회안 제안", "실제 항로의 위험·입항 상태는 변경하지 않는다."),
		},
	}),
	pending({
		id = "unlabelled_specimens", title = "출처 잃은 표본 상자", scope = "research",
		origin = "표본 보관실", route = "pending",
		summary = "관찰일과 채집지 표찰이 따로 떨어져 버렸다. 이름표를 맞히는 것보다 누구의 기록인지 확인하는 일이 먼저다.",
		reason = "실제 표본의 감정과 채집 장소를 연결하는 최소 두 개의 독립 기록이 필요.",
		blockedBy = "기존 박람회 출품은 표본 종류를 확인하지만 이 상자의 개체별 표찰·채집자 서명은 기록하지 않는다.",
		reference = { cardId = "bot_oak" },
		durationDays = 120, cooldownDays = 245,
		choices = {
			action("read_existing_specimen_cards", "분류에 쓰는 기존 표본 자료 확인", "학자창의 보유 자료는 구분용 참고다. 확인되지 않은 산지는 수정하지 않는다.", "knowledge:bot_oak"),
			proposal("hold_specimen_without_origin", "출처 미확인으로 별도 보관", "원본이 확인되면 다시 전시를 검토하고 그 전에는 카드나 점수를 지급하지 않는다."),
		},
	}),
	pending({
		id = "two_mountain_boundary_stones", title = "산골 두 경계석", scope = "exploration",
		origin = "산골 공유 목초지", route = "pending",
		summary = "한 목초지에 서로 다른 방향을 가리키는 서 있는 돌 두 개가 있다. 오래된 길의 표시인지 마을 경계인지 먼저 따져야 한다.",
		reason = "서로 다른 돌의 실제 위치·각인과 두 마을의 지상 측량 기록이 필요.",
		blockedBy = "비석 지식 자체는 현재 가상 지상 경계 두 지점이나 공동 관할 증거가 아니다.",
		reference = { siteId = "stockholm_runes", cardId = "relic_rune_stone" },
		durationDays = 110, cooldownDays = 260,
		choices = {
			action("compare_existing_inscriptions", "비석의 표식과 뜻 조사", "룬 비석 들판은 기존 판독 연습의 출처다. 이 사건 산골로 자동 이동하지 않는다.", "site:stockholm_runes"),
			proposal("provisional_communal_path", "공동 목초 길을 우선 남기기 제안", "측량·합의 전에는 영토, 지분, 마을 소유를 변경하지 않는다."),
		},
	}),
	{
		id = "empty_ore_shift", title = "광산 빈 교대조", scope = "city",
		origin = "광산 갱구의 교대실", route = "trade", minDays = 3,
		summary = "광물을 기다리는 주문서는 남았는데 수레가 비었다. 우선 재고를 보충할지 생산 교대를 다시 짤지 논의한다.",
		reason = "등록된 채굴 도시에서 해당 광물 생산이 수요를 못 채우고 재고 부족·도시 순유출이 동시에 발생.",
		reference = { siteId = "stockholm_mine", cardId = "min_swedish_iron" },
		supplyGoods = { coal = true, iron = true, copper = true, silver = true },
		durationDays = 90, cooldownDays = 210,
		choices = {
			action("buy_neighboring_ore", "부족한 광물을 실제로 조달", "남은 작업을 위해 기존 시장에서 필요한 광물을 공급한다.", "trade"),
			proposal("review_mine_shifts", "교대 시간·임금 장부 재검토", "광산 노동자의 명부는 없으므로 도시 순이주만으로 누가 떠났는지 단정하지 않는다."),
		},
		detect = function(_, _, t)
			local a, b = num(t, "migOut"), num(t, "migIn")
			if not (a and b and a - b >= 0.5) then return nil end
			for _, id in ipairs(MINED) do
				if val(t.produces, id) == true and less(cover(t, id), 5)
					and less(outputDemand(t, id), 0.75) then return id end
			end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			local id = arc.fingerprint
			if ORE_NAME[id] then
				if atLeast(outputDemand(t, id), 0.95) and atLeast(cover(t, id), 8) then
					return result("mine_output_recovered", "광석 수레가 다시 들어왔다", "현지 " .. ORE_NAME[id] .. " 생산과 재고가 모두 회복됐다. 노동자 명부가 바뀌었는지는 확인되지 않았다.")
				end
				if atLeast(cover(t, id), 11) then
					return result("ore_market_restocked", "광물 비축이 채워졌다", "기존 시장 " .. ORE_NAME[id] .. " 재고가 충분해졌다. 현지 광산 조업 자체를 복구한 것은 아니다.")
				end
			end
			return nil
		end,
	},
	{
		id = "missing_workshop_colour", title = "공방 사라진 색", scope = "city",
		origin = "염색 공방", route = "trade", minDays = 3,
		summary = "두 번째 염색 물에 넣을 재료가 더 들어오지 않는다. 공방은 기존 색을 기다릴지 만들 수 있는 색의 주문부터 받을지 고민한다.",
		reason = "현지 등록 염색 공정과 실제 기술이 있고, 쓰는 색소가 수요 5일분 미만이며 기존 염색품 생산도 적음.",
		supplyGoods = { indigo = true, cochineal = true, brazilwood = true, logwood = true },
		durationDays = 75, cooldownDays = 175,
		choices = {
			action("supply_missing_dye", "비어 있는 색소를 공급", "현재 시장이 쓰는 등록 원료를 실제로 보충한다.", "trade"),
			proposal("test_alternate_colour", "다른 원료의 색을 소량 시험", "실제 품질 시험·공방 채택 없이 기술, 주문, 납품 가격을 바꾸지 않는다."),
		},
		detect = function(_, _, t)
			if val(t.produces, "p_dye") ~= true or not atLeast(num(t, "stage"), 3) or not atLeast(num(t.tech, "craft"), 1.12)
				or not less(outputDemand(t, "p_dye"), 0.70) then return nil end
			for _, id in ipairs(DYES) do
				if less(cover(t, id), 5) then return id, num(t.out, "p_dye") end
			end
			return nil
		end,
		resolve = function(_, _, t, _, arc)
			local id = arc.fingerprint
			if DYE_NAME[id] and atLeast(cover(t, id), 10) then
				if atLeast(outputDemand(t, "p_dye"), 0.92) then
					return result("dye_output_recovered", "염색 주문을 다시 받는다", DYE_NAME[id] .. " 원료 재고와 기존 염색품 생산이 모두 회복됐다.")
				end
				return result("dye_stock_recovered", "비어 있던 재료 통이 채워졌다", DYE_NAME[id] .. " 재고가 차올랐다. 아직 새 색 배합이나 완제품 생산을 확인한 것은 아니다.")
			end
			return nil
		end,
	},
	pending({
		id = "courtroom_books", title = "법정 장부", scope = "research",
		origin = "도시 법정의 기록탁", route = "pending",
		summary = "빚을 받았다는 장부와 갚았다는 장부가 맞서 있다. 다른 날의 사본을 같은 거래 증거로 쓸 수 있을까?",
		reason = "같은 사건번호, 원장·반대 당사자의 증빙 및 실제 판정이 필요.",
		blockedBy = "기존 법학과 시장 거래 로그는 모의 재판의 사건번호·판정 서명·채무 양도 기록이 아니다.",
		reference = { cardId = "law_code_interpretation" },
		durationDays = 150, cooldownDays = 310,
		choices = {
			action("review_known_law", "기존 법 해석 자료 비교", "학자창의 법학 자료를 읽되 어떤 실존 사건으로 오인해 덮어쓰지 않는다.", "knowledge:law_code_interpretation"),
			proposal("independent_book_audit", "독립 장부 대조·판결 연기 제안", "판결 또는 동의가 없다면 평판과 지갑을 바꾸지 않는다."),
		},
	}),
	pending({
		id = "mountaintop_calendar", title = "산 위 달력", scope = "research",
		origin = "산마루 관측 지점", route = "pending",
		summary = "해가 산 능선의 이빨 사이로 드는 날을 적은 돌이 있다. 제일 먼저 맞혀야 할 것은 행사 날짜보다 관측한 자리다.",
		reason = "같은 관측점의 방향과 실제 관측일, 비교 가능한 달력 기록이 필요.",
		blockedBy = "달력 카드나 천문 지식의 보유만으로 산 위 특정 관측 위치와 시각이 증명되지 않는다.",
		reference = { siteId = "veracruz_road", cardId = "am_aztec_calendar" },
		durationDays = 135, cooldownDays = 275,
		choices = {
			action("look_at_existing_calendar", "기존 달력 자료 확인", "멕시코시티 가는 길의 기존 달력 자료는 비교용이다. 달력의 실제 기원을 바꾸지 않는다.", "site:veracruz_road"),
			proposal("compare_two_observation_dates", "관측 날짜와 관측 지점 다시 맞추기", "두 관측 기록이 맞기 전에는 새 달력이나 문화 발전을 부여하지 않는다."),
		},
	}),
	pending({
		id = "forest_path_bell", title = "숲길 종소리", scope = "exploration",
		origin = "숲길 갈림목", route = "pending",
		summary = "길잡이는 안개 속에서 울리는 소리를 마을 쪽이라 믿었다. 소리를 따라가면 반대편 숲길이 나온다는 아이도 있다.",
		reason = "현지 숲길 노드의 청취 기록, 현장 신호물의 위치, 별도 목격이 필요.",
		blockedBy = "기존 숲 탐사와 음향 자산은 같은 위치의 실제 길찾기 사건 증거가 아니다.",
		reference = { siteId = "gothenburg_forest", cardId = "bot_oak" },
		durationDays = 100, cooldownDays = 240,
		choices = {
			action("visit_existing_forests", "기존 숲 탐사 방법 확인", "서스웨덴 숲은 실제 관련 탐사지만 종소리 사건의 장소로 자동 확정하지 않는다.", "site:gothenburg_forest"),
			proposal("mark_path_without_signal", "소리와 다른 표식을 따로 지도에 기록", "목격과 물증이 모이기 전에는 지름길·이동 보너스·배후를 확정하지 않는다."),
		},
	}),
}
