extends Node
signal changed
## 저장되는 게임 상태(자동 로드 싱글턴 GameState). 시작 자금·배는 로블록스판 State.new 규칙(500 + 나라 보너스, 캐러벨).
const TradeSpecialty = preload("res://scripts/trade_specialty.gd")
const Homes = preload("res://scripts/homes.gd")
const Explore = preload("res://scripts/explore.gd")
const Quests = preload("res://scripts/quests.gd")
const Knowledge = preload("res://scripts/knowledge.gd")
const Saga = preload("res://scripts/saga.gd")
const CareerInterest = preload("res://scripts/career_interest.gd")
const AppearanceHint = preload("res://scripts/captain_appearance_hint.gd")
const Life = preload("res://scripts/life.gd")
const Fleet = preload("res://scripts/fleet.gd")
const Legends = preload("res://scripts/legends.gd")
const Refit = preload("res://scripts/refit.gd")
const Tongues = preload("res://scripts/tongues.gd")
const Race = preload("res://scripts/nation_race.gd")
const Ties = preload("res://scripts/nation_ties.gd")
const World = preload("res://scripts/world_life.gd")
const Academy = preload("res://scripts/academy.gd")
const Diplo = preload("res://scripts/diplomacy.gd")
const Post = preload("res://scripts/post.gd")
const Wars = preload("res://scripts/wars.gd")
const SAVE_PATH := "user://sea_ledger_save.json"

var data: Dictionary = {}
# Optional v1 hint only; no image, entitlement, price or stats.
var appearance_hint: Dictionary = {}
var nation_id := "portugal"
var coins := 0
var ship_id := "caravel"
var cargo: Dictionary = {}       # 상품 id → 개수
var basis: Dictionary = {}       # 상품 id → 평균 매입가(장부)
var stock: Dictionary = {}       # "항구:상품" → 재고 계수
var day := 0
var ledger: Array = []           # 거래 장부 기록
var first_profit := 0            # 처음 낸 실제 이익(장부 기록 기준, 연출용)
var visited: Dictionary = {}     # 들른 항구
var port_id := "lisbon"          # 지금 정박·근처 항구
var hull := 100                  # 선체(로블록스판 State.new: ship.hull)
var crew := 20
var supplies := 30               # 시작 보급 30(원판)
var discovered: Dictionary = {}    # 도감에 오른 카드(원판 state.discovered)
var card_origins: Dictionary = {}
var morale := 80                  # 사기(원판 state.morale, 0~100)
var title := 0                    # 왕궁 작위 단계(원판 state.title, 0=없음)
var license := 0                  # 항만청 면허 단계(원판 state.license, 0=없음)
var fame := 0                     # 명성(해전 승리 등, 원판 state.fame)
var battles_won := 0
var battles_lost := 0
var order: Dictionary = {}        # 항구 치안 기록 {항구: {v, day, patrolDay}} (원판 state.order)
var order_patrols := 0
var careers: Dictionary = Careers.fresh()  # 원판 state.careers
var last_level_up: Array = []     # 직전 행동에서 오른 경력(화면 알림)
var permits: Dictionary = {}      # 길드 허가증 받은 항구(원판 state.stats.permits)
var no_save := _is_test_run()     # 자동 검사·봇·촬영은 진짜 저장 파일을 읽지도 쓰지도 않는다
var quests_active: Dictionary = {} # 원판 state.quests.active {id: {delivered, baseWins}}
var quests_done: Dictionary = {}   # 원판 state.quests.done {id: true}
var reported: Dictionary = {}      # 원판 state.reported {지식 id: true} — 학자에게 보고해 이해한 지식
var no_fight := false   # 시험에서 전투를 건너뛸 때
var saga: Dictionary = Saga.fresh()  # 이야기 상태(오프닝·동료·항구 이야기·역사 사건·인물)
var era := 1                       # 원판 state.academy.era
var permit_q: Dictionary = {}     # 허가증 의뢰 납품 수(원판 quests.active[permit_항구].delivered)
var rep: Dictionary = {}          # 나라별 우호도 0~100(원판 state.rep)
var last_tariff := 0              # 직전 판매 관세(화면 표시용)
var last_rep_up := false
var harbor: Dictionary = {}       # 항구별 누적 투자(원판 state.harbor)
var harbor_seen: Dictionary = {}  # 항구별 마지막 들른 날(원판 harborSeen)
var harbor_trade: Dictionary = {} # 항구별 최근 교역량(원판 harborTrade)
var harbor_boost: Dictionary = {} # "항구|부흥" → 끝나는 날(원판 harborBoost)
var _grow_port := ""               # 원판 state._growPort(저장 안 함)
var harbor_paid: Dictionary = {}  # 개인 납부 투자(원판 state.harborPaid, 작위 공헌 근거)
var price_seen: Dictionary = {}  # "항구" → {day, goods:{id:[buy,sell]}} 마지막으로 본 시세(B4)
var _smoke_events_only := false

func _ready() -> void:
	var f := FileAccess.open("res://data/ports.json", FileAccess.READ)
	data = JSON.parse_string(f.get_as_text()) if f else {}
	TradeMath.setup(data)
	# The existing developer smoke command uses a disposable in-memory voyage.
	# Do not even read the normal profile when that exact flag is present.
	_smoke_events_only = OS.get_cmdline_user_args().has("--test-events")
	if _smoke_events_only or not load_game():
		new_game(nation_id)

func new_game(nid: String, origin_id := "", starting_port := "", career_interest_id := "") -> void:
	_combat_round_pending = {}
	_trade_trial_pending = {}
	_trade_specialty_pending = {}
	appearance_hint = {}
	nation_id = nid
	var nation: Dictionary = data.get("Nations", {}).get(nid, {})
	coins = int(data.get("Trade", {}).get("START_COINS", 500)) + int(nation.get("startCoins", 0))
	ship_id = str(data.get("Trade", {}).get("START_SHIP", "caravel"))
	cargo = {}
	basis = {}
	stock = {}
	day = 0
	ledger = []
	first_profit = 0
	# 원판 State.new: portId = PortEras.startPortFor(nation, startYear). 고도판 기준 연도 1517(GPT data/port_eras_1517.json 의 effectivePort).
	# 지금까지 모든 나라가 리스본에서 시작하던 버그(자동 플레이 봇이 찾음: 중국·조선·말라바르·스와힐리 서막이 보급 부족으로 시작 불가).
	var effective_port := start_port(nid)
	# Keep existing nation story/effective 1517 port authority. The selected
	# starting port is the existing effective port, not a free teleport.
	port_id = starting_port if starting_port == effective_port and data.get("Ports", {}).has(starting_port) else effective_port
	_era_shelf()
	visited = {port_id: true}
	var sd: Dictionary = data.get("Ships", {}).get(ship_id, {})
	hull = int(sd.get("hull", 100))
	crew = int(sd.get("crew", 20))
	supplies = 30
	price_seen = {}
	harbor = {}
	rep = {}
	permits = {}
	quests_active = {}
	quests_done = {}
	reported = {}
	saga = Saga.fresh()
	saga["career_path"] = CareerInterest.fresh(career_interest_id)
	var origin_data: Dictionary = load("res://scripts/origin.gd").get_info(origin_id)
	if not origin_data.is_empty(): saga.origin = origin_id
	era = 1
	careers = Careers.fresh()
	order = {}
	order_patrols = 0
	permit_q = {}
	harbor_paid = {}
	harbor_seen = {}
	harbor_trade = {}
	harbor_boost = {}
	# 원본 State.new / Core.server: 시작 혜택은 새 게임에만 한 번 적용한다.
	coins += int(origin_data.get("coins", 0))
	fame = int(origin_data.get("fame", 0))
	supplies = mini(MAX_SUPPLIES, supplies + int(origin_data.get("supplies", 0)))
	license = 0
	title = 0
	morale = 80
	discovered = {}
	card_origins = {}
	battles_won = 0
	battles_lost = 0
	_grow_port = port_id
	harbor_seen[port_id] = day
	last_tariff = 0
	last_rep_up = false
	last_level_up = []
	load("res://scripts/personal_equipment.gd").initialize()
	Race.st()
	Race.wake()
	Race.sync()

## Separate prologue career guidance state. Existing village lessons do not
## call these hooks, and no stats/gear/permissions depend on them.
func career_path() -> Dictionary:
	return CareerInterest.restore(saga.get("career_path"))

func record_career_experience(id: String) -> bool:
	# These experiences are recorded only by their real transactions below.
	if id in ["research", "seafaring_trade", "engineering_crafting", "exploration", "livelihood", "management", "arts", "combat"]: return false
	var path := career_path()
	if not CareerInterest.record_experience(path, id):
		return false
	saga["career_path"] = path
	save_game()
	return true

func choose_career(id: String) -> bool:
	var path := career_path()
	if not CareerInterest.choose(path, id):
		return false
	saga["career_path"] = path
	save_game()
	return true

## Optional independent field-research experience. Uses the actual card-grant
## and scholar-report settlement; no second economy, XP or unlock reward.
func start_research_trial() -> bool:
	var path := career_path()
	if path.experienced.get("research") == true or not path.research_trial.is_empty(): return false
	path.research_trial = {"started_day": day, "observations": {}, "result": {}}
	saga["career_path"] = path
	save_game()
	return true

func _research_method_valid(id: String, method: String, site: String) -> bool:
	if not CareerInterest.RESEARCH_METHODS.has(method) or Knowledge.node(id).is_empty() or reported.get(id) == true or not card_block(id).is_empty(): return false
	if method == "explore":
		return Explore.at(port_id).any(func(s): return str(s.id) == site and (s.pool as Array).has(id) and s.get("farm") != true)
	var coast: Dictionary = Life.here()
	return (coast.get("kinds", []) as Array).any(func(k): return Life.FishKnowledge.card_for(str(k), coast) == id)

## Called only after the original grant_card has created a new exact origin.
func _record_research_observation(id: String, method: String, site: String) -> void:
	if not CareerInterest.RESEARCH_METHODS.has(method): return
	var path := career_path()
	var trial: Dictionary = path.research_trial
	if trial.is_empty() or path.experienced.get("research") == true or day < int(trial.started_day): return
	if not _research_method_valid(id, method, site): return
	if trial.observations.size() >= CareerInterest.MAX_RESEARCH_OBSERVATIONS:
		trial.observations.erase(trial.observations.keys()[0])
	trial.observations[id] = {"method": method, "port": port_id, "day": day, "site": site}
	saga["career_path"] = path
	# The original exploration/fishing settlement saves this together with its card.

func _research_witness_matches(id: String, row: Dictionary) -> bool:
	if discovered.get(id) != true or Knowledge.node(id).is_empty() or not data.get("Ports", {}).has(row.get("port")) or day < int(row.day): return false
	var origin: Variant = card_origins.get(id)
	if not origin is Dictionary or not _save_number(origin.get("day"), true): return false
	return origin.get("method") == row.get("method") and origin.get("portId") == row.get("port") and int(origin.day) == int(row.day) and str(origin.get("siteId", "")) == str(row.get("site", ""))

## Invoked only when the canonical scholar report changes this card to reported.
## Record within that same save, without invoking any extra grant or reward.
func _complete_research_trial(id: String) -> bool:
	var path := career_path()
	var trial: Dictionary = path.research_trial
	if trial.is_empty() or path.experienced.get("research") == true or reported.get(id) != true: return false
	if not has_scholar(port_id) or not trial.observations.has(id) or not _research_witness_matches(id, trial.observations[id]): return false
	if not CareerInterest.record_experience(path, "research"): return false
	trial.result = {"card": id, "report_port": port_id, "report_day": day}
	saga["career_path"] = path
	return true

func _research_ready_to_find(id: String) -> bool:
	var node := Knowledge.node(id)
	if node.is_empty() or discovered.has(id) or reported.get(id) == true or not card_block(id).is_empty(): return false
	return Knowledge.discipline_open(reported, str(node.disc)) and (node.needs as Array).all(func(n): return reported.get(str(n)) == true)

func _research_scholar_port() -> String:
	if has_scholar(port_id): return port_id
	var best := ""
	var distance := INF
	var origin := port(port_id)
	for pid in Knowledge.data().get("scholar", {}):
		var target := port(str(pid))
		if target.is_empty() or not Saga.is_open(str(pid), year()) or not has_scholar(str(pid)): continue
		var km := Voyage.distance_km(float(origin.get("lat", 0)), float(origin.get("lon", 0)), float(target.get("lat", 0)), float(target.get("lon", 0)))
		if km < distance:
			distance = km
			best = str(pid)
	return best

## UI guidance only: first prefer an actual locally available reportable marine
## observation, then the same study-target route already used by the scholar.
func research_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.research_trial
	if path.experienced.get("research") == true:
		return {"phase": "complete", "card": str(trial.get("result", {}).get("card", ""))}
	if trial.is_empty(): return {"phase": "idle"}
	var pending := ""
	for id in trial.observations:
		if not _research_witness_matches(str(id), trial.observations[id]): continue
		var state := Knowledge.status(reported, discovered, str(id))
		if state == "ready":
			return {"phase": "report", "card": str(id), "port": _research_scholar_port()}
		if state in ["blocked", "closed"] and pending == "": pending = str(id)
	var coast: Dictionary = Life.here()
	if not coast.is_empty() and Life.left_today("catch") > 0:
		for kind in coast.get("kinds", []):
			var card := Life.FishKnowledge.card_for(str(kind), coast)
			if card != "" and _research_ready_to_find(card):
				return {"phase": "find", "method": "fishery", "port": port_id, "pending": pending}
	var choices := study_targets(1)
	if not choices.is_empty():
		var choice: Dictionary = choices[0]
		return {"phase": "find", "method": "explore", "port": str(choice.site.port), "site": choice.site, "pending": pending}
	return {"phase": "find", "pending": pending}

## Optional seafaring/trade trial: one actual purchase, completed voyage and
## successful sale. The original game remains the only economy/reward source.
var _trade_specialty_pending: Dictionary = {}
var _trade_trial_pending: Dictionary = {} # transient voyage proof; never saved

func start_trade_trial() -> bool:
	var path := career_path()
	if path.experienced.get("seafaring_trade") == true or not path.trade_trial.is_empty(): return false
	path.trade_trial = {"started_day": day, "lot": {}, "result": {}}
	saga["career_path"] = path
	save_game()
	return true

func _trade_trial_lot_valid(lot: Dictionary) -> bool:
	if lot.is_empty() or not data.get("Ports", {}).has(lot.buy_port) or not data.get("Goods", {}).has(lot.good): return false
	var price: Variant = basis.get(lot.good)
	return day >= int(lot.buy_day) and int(cargo.get(lot.good, 0)) == int(lot.qty) and _save_number(price) and absf(float(price) - float(lot.basis)) <= 0.000001

## Every existing save settles cargo changes. A mixed, sold, used, or lost lot
## is deliberately no longer eligible; the player can buy another pure lot.
func _trade_trial_sync() -> void:
	var raw: Variant = saga.get("career_path")
	if not raw is Dictionary or not raw.get("trade_trial") is Dictionary or raw.trade_trial.is_empty(): return
	var path := career_path()
	var trial: Dictionary = path.trade_trial
	if trial.is_empty() or path.experienced.get("seafaring_trade") == true or trial.lot.is_empty(): return
	if not _trade_trial_lot_valid(trial.lot):
		trial.lot = {}
		_trade_trial_pending = {}
		saga["career_path"] = path

func _trade_trial_purchase(pid: String, gid: String, before: int, got: int, spent: int) -> void:
	TradeSpecialty.purchase(pid, gid, before, got, spent)
	var path := career_path()
	var trial: Dictionary = path.trade_trial
	if trial.is_empty() or path.experienced.get("seafaring_trade") == true or not trial.lot.is_empty(): return
	if not _trade_trial_pending.is_empty() or pid != port_id or before != 0 or got <= 0 or spent <= 0 or int(cargo.get(gid, 0)) != got or day < int(trial.started_day): return
	var p := port(pid)
	if p.is_empty() or not data.get("Goods", {}).has(gid) or not ((p.get("produces", []) as Array) + (p.get("demands", []) as Array)).has(gid): return
	var price: Variant = basis.get(gid)
	if not _save_number(price) or float(price) <= 0: return
	trial.lot = {"good": gid, "buy_port": pid, "buy_day": day, "qty": got, "basis": float(price), "arrival_port": "", "arrival_day": -1}
	saga["career_path"] = path

## Called after the real map departure succeeds. Until arrival there is no
## recorded route; reload/reset loses the transient witness, not the bought lot.
func _trade_trial_depart(from: String, to: String, days: int) -> void:
	_trade_specialty_pending = TradeSpecialty.depart(from, to, days)
	_trade_trial_pending = {}
	_trade_trial_sync()
	var path := career_path()
	var lot: Dictionary = path.trade_trial.get("lot", {})
	if path.experienced.get("seafaring_trade") == true or not _trade_trial_lot_valid(lot): return
	if from != port_id or to == from or days <= 0 or not data.get("Ports", {}).has(to) or not Saga.is_open(to, year()): return
	if from != str(lot.buy_port) and from != str(lot.arrival_port): return
	_trade_trial_pending = {"from": from, "to": to, "depart_day": day, "lot": lot.duplicate(true)}

## Called only at the actual map settlement after its port change, before its
## existing mark_visit save. A repeated/stale or incomplete voyage cannot count.
func _trade_trial_arrive(from: String, to: String, days: int, completed: bool) -> void:
	TradeSpecialty.arrive(_trade_specialty_pending, from, to, days, completed)
	_trade_specialty_pending = {}
	var pending := _trade_trial_pending
	_trade_trial_pending = {}
	_trade_trial_sync()
	var path := career_path()
	var trial: Dictionary = path.trade_trial
	var lot: Dictionary = trial.get("lot", {})
	if not completed or pending.is_empty() or path.experienced.get("seafaring_trade") == true or not _trade_trial_lot_valid(lot): return
	if pending.get("from") != from or pending.get("to") != to or pending.get("lot") != lot or to != port_id or from == to or days <= 0 or day < int(pending.depart_day) + days: return
	if to == str(lot.buy_port):
		lot.arrival_port = ""
		lot.arrival_day = -1
	else:
		lot.arrival_port = to
		lot.arrival_day = day
	saga["career_path"] = path

## Capture before the original sale consumes the lot. It has to be at the
## completed destination of that very purchased lot, never merely old cargo.
func _trade_trial_sale_witness(pid: String, gid: String) -> Dictionary:
	var path := career_path()
	var lot: Dictionary = path.trade_trial.get("lot", {})
	if not _trade_trial_pending.is_empty() or path.experienced.get("seafaring_trade") == true or not _trade_trial_lot_valid(lot): return {}
	if pid != port_id or gid != str(lot.good) or pid == str(lot.buy_port) or pid != str(lot.arrival_port) or int(lot.arrival_day) <= int(lot.buy_day) or day < int(lot.arrival_day): return {}
	return lot.duplicate(true)

func _complete_trade_trial(witness: Dictionary, pid: String, gid: String, sold: int) -> void:
	var path := career_path()
	var trial: Dictionary = path.trade_trial
	var lot: Dictionary = trial.get("lot", {})
	if lot != witness or sold <= 0 or sold > int(lot.qty) or int(cargo.get(gid, 0)) != int(lot.qty) - sold: return
	if pid != port_id or gid != str(lot.good) or pid != str(lot.arrival_port) or pid == str(lot.buy_port): return
	if not CareerInterest.record_experience(path, "seafaring_trade"): return
	trial.result = {"good": gid, "buy_port": str(lot.buy_port), "sell_port": pid, "sold_day": day, "quantity": sold}
	saga["career_path"] = path
	_trade_trial_pending = {}

func trade_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.trade_trial
	if path.experienced.get("seafaring_trade") == true:
		return {"phase": "complete", "result": trial.get("result", {})}
	if trial.is_empty(): return {"phase": "idle"}
	var lot: Dictionary = trial.lot
	if not _trade_trial_lot_valid(lot):
		return {"phase": "buy", "port": port_id}
	if str(lot.arrival_port) == port_id and port_id != str(lot.buy_port) and int(lot.arrival_day) > int(lot.buy_day):
		return {"phase": "sell", "good": str(lot.good), "port": port_id}
	return {"phase": "sail", "good": str(lot.good), "port": str(lot.buy_port)}

## Craft experience is only awarded after the real licensed workshop creates
## an actual cargo product and records its craft count. No extra reward/save.
func start_crafting_trial() -> bool:
	var path := career_path()
	if path.experienced.get("engineering_crafting") == true or not path.craft_trial.is_empty(): return false
	path.craft_trial = {"started_day": day, "result": {}}
	saga["career_path"] = path
	save_game()
	return true

# Internal hook of Life.shop_make, invoked after existing input/fee/output,
# life count and skill bookkeeping, before the original single save.
func _complete_crafting_trial(recipe: String, output: String, batch: int, before_output: int, before_count: int, overflow: int) -> void:
	var path := career_path()
	var trial: Dictionary = path.craft_trial
	if trial.is_empty() or path.experienced.get("engineering_crafting") == true or day < int(trial.started_day): return
	if batch <= 0 or batch > 5 or overflow != 0 or before_output < 0 or before_count < 0: return
	var r: Dictionary = Life.shop_recipe(recipe)
	if r.is_empty() or str(r.output) != output or not data.get("Goods", {}).has(output): return
	if str(Life.shop().get("stage", "")) != "licensed" or not Life.shop_here() or not Life.shop_knows(recipe): return
	if int(cargo.get(output, 0)) != before_output + batch or Life.count("craft", output) != before_count + batch: return
	if not CareerInterest.record_experience(path, "engineering_crafting"): return
	trial.result = {"recipe": recipe, "good": output, "port": port_id, "day": day, "quantity": batch}
	saga["career_path"] = path

func crafting_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.craft_trial
	if path.experienced.get("engineering_crafting") == true:
		return {"phase": "complete", "result": trial.get("result", {})}
	if trial.is_empty(): return {"phase": "idle"}
	var shop: Dictionary = Life.shop()
	if str(shop.get("stage", "")) != "licensed":
		var step: Dictionary = Life.shop_step()
		return {"phase": "license", "port": str(step.get("port", port_id))}
	if not Life.shop_here():
		for pid in shop.get("ports", []):
			if not port(str(pid)).is_empty() and Saga.is_open(str(pid), year()):
				return {"phase": "visit", "port": str(pid)}
		return {"phase": "learn", "port": port_id}
	var known := ""
	for r in Life.shop_list():
		var id := str(r.id)
		if not Life.shop_knows(id): continue
		if known == "": known = str(r.output)
		if not Life.shop_pick(r).is_empty():
			return {"phase": "make", "good": str(r.output), "port": port_id}
	# A known recipe may not be on the contextual list if its ingredients
	# are unavailable. Use the existing studied recipes for guidance too.
	if known == "":
		for id in shop.get("studies", {}).get(port_id, {}):
			if not Life.shop_knows(str(id)): continue
			var r: Dictionary = Life.shop_recipe(str(id))
			if not r.is_empty():
				known = str(r.output)
				break
	if known != "": return {"phase": "materials", "good": known, "port": port_id}
	return {"phase": "learn", "port": port_id}

## A full field expedition, not a generic card grant or scholar report.
func start_exploration_trial() -> bool:
	var path := career_path()
	if path.experienced.get("exploration") == true or not path.exploration_trial.is_empty(): return false
	path.exploration_trial = {"started_day": day, "result": {}, "followup": {}}
	saga["career_path"] = path
	save_game()
	return true

func _complete_exploration_trial(run: Dictionary, c: String, depart: int, before_supplies: int) -> void:
	var path := career_path()
	var trial: Dictionary = path.exploration_trial
	if trial.is_empty() or depart < int(trial.started_day): return
	var completed: Dictionary = trial.result
	if not trial.followup.is_empty(): return
	if path.experienced.get("exploration") == true and (completed.is_empty() or depart < int(completed.day)): return
	if int(run.get("trial_start", -1)) != int(trial.started_day) or int(run.get("depart_day", -1)) != depart: return
	if c == "" or discovered.get(c) != true: return
	for site in Explore.at(port_id):
		if site != run.site or site.get("farm") == true or not (site.pool as Array).has(c): continue
		if day != depart + int(site.days) or day <= depart or supplies != before_supplies - explore_need(site): return
		var origin: Dictionary = card_origins.get(c, {})
		if origin.get("method") != "explore" or origin.get("siteId") != site.id or origin.get("portId") != port_id or int(origin.get("day", -1)) != day: return
		var result := {"site": str(site.id), "port": port_id, "card": c, "depart_day": depart, "day": day}
		if path.experienced.get("exploration") == true:
			if str(site.id) == str(completed.site) or c == str(completed.card): return
			trial.followup = result
		elif CareerInterest.record_experience(path, "exploration"):
			trial.result = result
		else: return
		saga["career_path"] = path
		return

func exploration_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.exploration_trial
	var first: Dictionary = trial.get("result", {})
	var second: Dictionary = trial.get("followup", {})
	var recorded: bool = path.experienced.get("exploration") == true
	if recorded and (first.is_empty() or not second.is_empty()):
		return {"phase": "complete", "result": second if not second.is_empty() else first, "followup": not second.is_empty()}
	if trial.is_empty(): return {"phase": "idle"}
	var excluded := str(first.get("site", ""))
	var phase := "followup" if recorded else "explore"
	for s in Explore.at(port_id):
		if str(s.id) != excluded and site_block(s).is_empty(): return {"phase": phase, "port": port_id, "site": s}
	# Other locations are suggestions, not new travel access. Respect existing year/level/card prerequisites.
	for s in Explore.data().sites:
		if str(s.id) != excluded and str(s.port) != port_id and Saga.is_open(str(s.port), year()) and site_block(s).is_empty():
			return {"phase": phase, "port": str(s.port), "site": s}
	return {"phase": "followup_prepare" if recorded else "prepare", "port": port_id}

## Optional livelihood path uses the original actual catch and recipe records.
func start_livelihood_trial() -> bool:
	var path := career_path()
	if path.experienced.get("livelihood") == true or not path.livelihood_trial.is_empty(): return false
	path.livelihood_trial = {"started_day": day, "result": {}, "followup": {}}
	saga["career_path"] = path
	save_game()
	return true

func livelihood_trial_witness() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.livelihood_trial
	if trial.is_empty() or path.experienced.get("livelihood") == true or day < int(trial.started_day): return {}
	return {"started_day": int(trial.started_day), "day": day, "port": port_id}

## Called within the canonical fish settlement, after cargo is actually loaded.
func _complete_livelihood_fishing(run: Dictionary, accepted: Array, loaded: int) -> void:
	var path := career_path()
	var trial: Dictionary = path.livelihood_trial
	if trial.is_empty() or path.experienced.get("livelihood") == true or loaded <= 0: return
	var witness: Variant = run.get("livelihood_witness")
	if not witness is Dictionary or run.get("lesson", false) == true or witness.get("started_day") != trial.started_day or int(witness.get("day", -1)) != day or witness.get("port") != port_id: return
	if str(run.get("port", "")) != port_id or not data.get("Ports", {}).has(port_id): return
	var eligible := 0
	var remaining := loaded
	for h in accepted:
		var actual := mini(remaining, int(h.get("count", 0)))
		if h.get("eligible") == true: eligible += actual
		remaining -= actual
		if remaining <= 0: break
	if eligible <= 0 or eligible > 24 or not CareerInterest.record_experience(path, "livelihood"): return
	trial.result = {"port": port_id, "day": day, "quantity": eligible}
	saga["career_path"] = path
	# Original fish settlement saves once and provides all cargo/XP.

## Called only by the original successful recipe creation, not by a UI click.
func _complete_livelihood_recipe(recipe: Dictionary) -> void:
	var path := career_path()
	var trial: Dictionary = path.livelihood_trial
	var first: Dictionary = trial.get("result", {})
	if path.experienced.get("livelihood") != true or first.is_empty() or not trial.followup.is_empty() or day < int(first.day): return
	if saga.recipes.is_empty() or saga.recipes.back() != recipe or recipe.get("port") != port_id or int(recipe.get("day", -1)) != day: return
	if int(cargo.get("fish", 0)) < 1 or not recipe.get("ings", []).has("fish") or not recipe.get("method") in ["boil", "roast"]: return
	if recipe.get("key") != Life.recipe_key(recipe.ings, str(recipe.method)): return
	trial.followup = {"recipe": str(recipe.key), "port": port_id, "day": day}
	saga["career_path"] = path
	# The original recipe record and record("cook") supply all progress.

func livelihood_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.livelihood_trial
	var first: Dictionary = trial.get("result", {})
	var second: Dictionary = trial.get("followup", {})
	if path.experienced.get("livelihood") == true:
		if first.is_empty() or not second.is_empty():
			return {"phase": "complete", "result": first, "followup": second}
		return {"phase": "cook" if int(cargo.get("fish", 0)) > 0 else "cook_fish_needed", "result": first}
	if trial.is_empty(): return {"phase": "idle"}
	return {"phase": "catch" if Life.left_today("catch") > 0 else "wait", "port": port_id}

## Management is the real crew and port investment workflow, never an added economy.
func start_management_trial() -> bool:
	var path := career_path()
	if path.experienced.get("management") == true or not path.management_trial.is_empty(): return false
	path.management_trial = {"started_day": day, "result": {}, "followup": {}}
	saga["career_path"] = path
	save_game()
	return true

func _record_management_personnel(id: String, method: String, station: String) -> void:
	var path := career_path()
	var trial: Dictionary = path.management_trial
	if trial.is_empty() or path.experienced.get("management") == true or day < int(trial.started_day): return
	if not data.get("Ports", {}).has(port_id) or Saga.comp(id).is_empty() or not saga.companions.has(id): return
	if not CareerInterest.record_experience(path, "management"): return
	trial.result = {"companion": id, "method": method, "station": station, "port": port_id, "day": day}
	saga["career_path"] = path
	# The original personnel action saves this together with actual roster/seat.

func _complete_management_recruit(id: String, before_count: int, before_coins: int, fee: int) -> void:
	var c: Dictionary = Saga.comp(id)
	if c.is_empty() or int(c.fee) != fee or fee < 0 or coins != before_coins - fee or saga.companions.size() != before_count + 1: return
	if saga.companions.count(id) != 1: return
	_record_management_personnel(id, "recruit", Saga.seat_of(id))

func _complete_management_assignment(id: String, from: String, to: String, before_strength: float) -> void:
	if from == to or to == "" or Saga.seat_of(id) != to or str(Saga.data().seat.get(id, "")) != to: return
	if not Saga.data().stations.any(func(st): return str(st.id) == to) or Saga.strength(id) <= before_strength: return
	_record_management_personnel(id, "assign", to)

func _complete_management_investment(amount: int, before_coins: int, before_paid: int, before: int, after: int) -> void:
	var path := career_path()
	var trial: Dictionary = path.management_trial
	var first: Dictionary = trial.get("result", {})
	if path.experienced.get("management") != true or first.is_empty() or not trial.followup.is_empty() or day < int(first.day): return
	if amount <= 0 or coins != before_coins - amount or int(harbor_paid.get(port_id, 0)) != before_paid + amount: return
	if after <= before or harbor_level(port_id) != after or not data.get("Ports", {}).has(port_id): return
	trial.followup = {"port": port_id, "day": day, "amount": amount, "from_level": before, "to_level": after}
	saga["career_path"] = path
	# Existing investment alone pays money, grants fame and upgrades the port.

func management_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.management_trial
	var first: Dictionary = trial.get("result", {})
	var second: Dictionary = trial.get("followup", {})
	if path.experienced.get("management") == true:
		if first.is_empty() or not second.is_empty(): return {"phase": "complete", "result": first, "followup": second}
		var threshold := harbor_next_at(port_id)
		if threshold < 0: return {"phase": "other_port"}
		return {"phase": "invest", "port": port_id, "need": maxi(0, threshold - int(harbor.get(port_id, 0)))}
	if trial.is_empty(): return {"phase": "idle"}
	return {"phase": "crew"}

func start_arts_trial() -> bool:
	var path := career_path()
	if path.experienced.get("arts") == true or not path.arts_trial.is_empty(): return false
	path.arts_trial = {"started_day": day, "result": {}, "followup": {}}
	saga["career_path"] = path
	save_game()
	return true

func _complete_arts_learning(tid: String, prior_book: String) -> void:
	var path := career_path()
	var trial: Dictionary = path.arts_trial
	var nid := Race.nation_of(port_id)
	if trial.is_empty() or path.experienced.get("arts") == true or day < int(trial.started_day): return
	if not Race.live or str(Race.tech(tid).get("field", "")) != "art" or nid == "" or nid == nation_id: return
	if prior_book == tid or str(Race.st().book) != tid or not Race.knows(nid, tid): return
	if not Race.data().nations.keys().any(func(other): return other != nid and not Race.knows(str(other), tid) and not (Race.st().seed.get(other, {}) as Dictionary).has(tid)): return
	if not CareerInterest.record_experience(path, "arts"): return
	trial.result = {"tech": tid, "nation": nid, "port": port_id, "day": day}
	saga["career_path"] = path
	# Saved by the existing technology learning action; no duplicate reward.

func _complete_arts_transfer(tid: String, before_gave: int, before_known: bool, before_seed: bool) -> void:
	var path := career_path()
	var trial: Dictionary = path.arts_trial
	var first: Dictionary = trial.get("result", {})
	var nid := Race.nation_of(port_id)
	if path.experienced.get("arts") != true or first.is_empty() or not trial.followup.is_empty(): return
	if not Race.live or day < int(first.day) or nid == "" or nid == str(first.nation) or tid != str(first.tech): return
	if str(Race.tech(tid).get("field", "")) != "art" or before_known or before_seed: return
	if str(Race.st().book) != "" or int(Race.st().gave) != before_gave + 1: return
	var kind := "known" if Race.knows(nid, tid) else ("seed" if (Race.st().seed.get(nid, {}) as Dictionary).has(tid) else "")
	if kind == "": return
	trial.followup = {"tech": tid, "nation": nid, "port": port_id, "day": day, "kind": kind}
	saga["career_path"] = path

func arts_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.arts_trial
	var first: Dictionary = trial.get("result", {})
	var second: Dictionary = trial.get("followup", {})
	if path.experienced.get("arts") == true:
		if first.is_empty() or not second.is_empty(): return {"phase": "complete", "result": first, "followup": second}
		return {"phase": "transfer" if str(Race.st().book) == str(first.tech) else "relearn", "tech": first.tech}
	if trial.is_empty(): return {"phase": "idle"}
	return {"phase": "learn" if Race.live else "wait"}

## Only a new actual, non-drill naval round opened after the player
## starts this career can furnish a witness. The transient token is never saved.
var _combat_round_pending := {}
var _combat_round_serial := 0

func start_combat_trial() -> bool:
	var path := career_path()
	if path.experienced.get("combat") == true or not path.combat_trial.is_empty(): return false
	path.combat_trial = {"started_day": day, "result": {}, "followup": {}}
	_combat_round_pending = {}
	saga["career_path"] = path
	save_game()
	return true

func begin_combat_trial_round() -> int:
	var path := career_path()
	var trial: Dictionary = path.combat_trial
	if trial.is_empty() or not trial.followup.is_empty(): return 0
	if path.experienced.get("combat") == true and trial.result.is_empty(): return 0
	_combat_round_serial += 1
	_combat_round_pending = {"token": _combat_round_serial, "started_day": int(trial.started_day), "wins": battles_won, "port": port_id, "day": day}
	return _combat_round_serial

func _complete_combat_trial_round(witness: Dictionary) -> void:
	var path := career_path()
	var trial: Dictionary = path.combat_trial
	var first: Dictionary = trial.get("result", {})
	if witness.is_empty() or trial.is_empty() or not trial.followup.is_empty(): return
	if int(witness.started_day) != int(trial.started_day) or int(witness.day) < int(trial.started_day): return
	if str(witness.port) != port_id or day < int(witness.day) or battles_won != int(witness.wins) + 1: return
	if not data.get("Ports", {}).has(port_id): return
	var record := {"wins": battles_won, "port": port_id, "day": day, "kind": "naval"}
	if path.experienced.get("combat") == true:
		if first.is_empty() or battles_won <= int(first.wins) or day < int(first.day): return
		trial.followup = record
	else:
		if not CareerInterest.record_experience(path, "combat"): return
		trial.result = record
	saga["career_path"] = path
	# Only the existing naval victory settlement grants its original reward.

func combat_trial_task() -> Dictionary:
	var path := career_path()
	var trial: Dictionary = path.combat_trial
	var first: Dictionary = trial.get("result", {})
	var second: Dictionary = trial.get("followup", {})
	if path.experienced.get("combat") == true:
		if first.is_empty() or not second.is_empty(): return {"phase": "complete", "result": first, "followup": second}
		return {"phase": "another"}
	return {"phase": "idle" if trial.is_empty() else "win"}

## 지금 배의 고유 성능(원판 Ships.trait): sail·wind·long·cannon·melee·storm·shallow·evade·cargoGuard·cargo·tariff·explore·repair·supplies
func trait_of(k: String) -> float:
	var tr: Variant = ship_def().get("trait")
	return float(tr.get(k, 0.0)) if tr is Dictionary else 0.0

func cargo_cap() -> int:
	return int(floor(float(ship_def().get("cargo", 20)) * (1.0 + trait_of("cargo")) + Fleet.cargo() + 1e-6))

func cargo_used() -> int:
	var n := 0
	for k in cargo:
		n += int(cargo[k])
	return n + (2 if str(saga.workshop.get("stage", "")) == "packed" else 0)   # 봉인한 견본 두 상자

func nation_name(nid: String) -> String:
	return L.name_of("nation", nid, str(data.get("Nations", {}).get(nid, {}).get("name", nid)))

func field_name(f: String) -> String:
	return L.t("FIELD_" + f.to_upper())

func captain_name() -> String:
	return str(saga.captain) if str(saga.get("captain", "")) != "" else L.t("OP_DEFAULT")

func good_name(gid: String) -> String:
	return L.name_of("good", gid, str(data.get("Goods", {}).get(gid, {}).get("name", gid)))

func port_name(pid: String) -> String:
	return L.name_of("port", pid, str(data.get("Ports", {}).get(pid, {}).get("name", pid)))

func stock_mult(pid: String, gid: String) -> float:
	return float(stock.get(pid + ":" + gid, 1.0))

func buy_price(pid: String, gid: String) -> int:
	return TradeMath.get_price(pid, gid, stock_mult(pid, gid), Saga.price_mult(pid, gid) * World.war_mult(pid, gid) * Academy.supply_mult(pid, gid))

func sell_price(pid: String, gid: String) -> int:
	var bonus := float(data.get("Nations", {}).get(nation_id, {}).get("sellBonus", 0.0)) + title_bonus() + harbor_sell_bonus(pid) + rep_bonus(pid) + Careers.sell_bonus(int(careers.trade.level)) + order_sell_bonus(pid) + Saga.perk("sellBonus")
	return TradeMath.sell_price(pid, gid, stock_mult(pid, gid), TradeMath.sell_rate(bonus), Saga.price_mult(pid, gid) * World.war_mult(pid, gid) * Saga.people_goods(gid))

var last_done := 0  # 직전 거래에서 실제 처리된 개수

func buy(pid: String, gid: String, n: int) -> String:
	_trade_trial_sync()
	var cargo_before := int(cargo.get(gid, 0))
	last_done = 0
	last_tariff = 0
	last_rep_up = false
	var lock := buy_lock(pid, gid)
	if not lock.is_empty():
		return L.t(lock[0], lock[1])
	var spent := 0
	var got := 0
	for i in n:
		var p := buy_price(pid, gid)
		if coins < p:
			_apply_haggle_deal(pid, gid, spent, got)
			_trade_trial_purchase(pid, gid, cargo_before, got, spent)
			save_game()
			return "돈이 모자라요"
		if cargo_used() >= cargo_cap():
			_apply_haggle_deal(pid, gid, spent, got)
			_trade_trial_purchase(pid, gid, cargo_before, got, spent)
			save_game()
			return "화물칸이 가득 찼어요"
		var have := int(cargo.get(gid, 0))
		basis[gid] = (float(basis.get(gid, 0.0)) * have + p) / float(have + 1)
		cargo[gid] = have + 1
		coins -= p
		harbor_trade[pid] = int(harbor_trade.get(pid, 0)) + 1  # 원판 Trade: 구매량만큼 harborTrade
		stock[pid + ":" + gid] = TradeMath.next_stock_mult(stock_mult(pid, gid), 1, true)
		ledger.append({"d": day, "port": pid, "good": gid, "q": 1, "p": -p})
		last_done += 1
		spent += p
		got += 1
	_apply_haggle_deal(pid, gid, spent, got)
	_trade_trial_purchase(pid, gid, cargo_before, got, spent)
	save_game()
	return ""

func sell(pid: String, gid: String, n: int) -> String:
	_trade_trial_sync()
	var trial_sale := _trade_trial_sale_witness(pid, gid)
	var specialty_sale := TradeSpecialty.witness(pid, gid, _trade_specialty_pending)
	last_done = 0
	last_tariff = 0
	last_rep_up = false
	# Original Trade.Sell rejects excess quantities before any sale is booked.
	if n <= 0 or n > int(cargo.get(gid, 0)):
		return "팔 물건이 없어요"
	var start := ledger.size()
	for i in n:
		var have := int(cargo.get(gid, 0))
		var p := sell_price(pid, gid)
		var cost := float(basis.get(gid, 0.0))
		cargo[gid] = have - 1
		if cargo[gid] <= 0:
			cargo.erase(gid)
			basis.erase(gid)
		coins += p
		harbor_trade[pid] = int(harbor_trade.get(pid, 0)) + 1  # 원판 Trade: 판매량만큼 harborTrade
		stock[pid + ":" + gid] = TradeMath.next_stock_mult(stock_mult(pid, gid), 1, false)
		ledger.append({"d": day, "port": pid, "good": gid, "q": -1, "p": p, "pl": p - int(round(cost))})
		last_done += 1
	# 원판 Trade.Sell: 묶음 매출에 관세(외국 항구) → 우호도 +min(3, 매출/150)
	if last_done > 0:
		var gross := 0
		for k in range(start, ledger.size()):
			gross += int(ledger[k].p)
		var tariff := int(floor(gross * tariff_rate(pid)))
		if tariff > 0:
			coins -= tariff
			ledger[ledger.size() - 1].p = int(ledger[ledger.size() - 1].p) - tariff
			ledger[ledger.size() - 1].pl = int(ledger[ledger.size() - 1].get("pl", 0)) - tariff
			last_tariff = tariff
		# 원판 Trade.Sell: 실제 순이익이 있으면 교역 경험치 floor(이익/8)+1
		var profit := 0
		for k in range(start, ledger.size()):
			profit += int(ledger[k].get("pl", 0))
		TradeSpecialty.sold(specialty_sale, last_done, profit)
		if profit > 0:
			gain_xp("trade", int(floor(profit / 8.0)) + 1)
			if not saga.drama.is_empty() and int(saga.drama.get("first_profit", 0)) <= 0:
				saga.drama["first_profit"] = profit   # 원판 Trade.Sell: 빚 기간 첫 이익
		var country := str(port(pid).get("country", ""))
		var gain := mini(3, int(floor((gross - tariff) / 150.0)))
		if gain > 0:
			var before := float(rep.get(country, 0))
			rep[country] = minf(100.0, before + gain)
			last_rep_up = floor(float(rep[country]) / 25.0) > floor(before / 25.0)
	# Only a real post-tariff batch profit qualifies; clear old negative sentinels.
	if first_profit <= 0:
		var sum := 0
		for k in range(start, ledger.size()):
			sum += int(ledger[k].get("pl", 0))
		first_profit = maxi(0, sum)
	if last_done > 0 and not trial_sale.is_empty(): _complete_trade_trial(trial_sale, pid, gid, last_done)
	save_game()
	return ""

# ---------- 장부 요약·튜토리얼 ----------
func profit_rows(limit: int) -> Array:
	# 같은 날·항구·상품의 판매를 한 줄로 묶는다(실제 기록만).
	var out: Array = []
	for e in ledger:
		if int(e.get("q", 0)) >= 0 or not e.has("pl"):
			continue
		var last: Dictionary = out[-1] if out.size() > 0 else {}
		if not last.is_empty() and last.day == int(e.d) and last.port == e.port and last.good == e.good:
			last.q += 1
			last.profit += int(e.pl)
		else:
			out.append({"day": int(e.d), "port": e.port, "good": e.good, "q": 1, "profit": int(e.pl)})
	return out.slice(max(0, out.size() - limit))

func total_profit() -> int:
	var t := 0
	for e in ledger:
		if e.has("pl"):
			t += int(e.pl)
	return t

## 시작 목표: 빚 30일 단계와 빚 갚기(원판 OpeningDrama.STAGES). 드라마가 없는 옛 저장은 빈 목록.
func tutorial_goals() -> Array:
	var out: Array = []
	if saga.drama.is_empty():
		return out
	for st in Saga.stages():
		out.append({"key": "GOAL_STAGE", "args": {"t": st.text}, "done": st.done})
	out.append({"key": "GOAL_DEBT", "args": {"n": int(saga.drama.debt), "days": maxi(0, int(saga.drama.deadline) - day)}, "done": saga.drama.paid})
	return out

func tutorial_done() -> bool:
	for g in tutorial_goals():
		if not g.done:
			return false
	return true

func mark_visit(pid: String) -> void:
	visited[pid] = true
	save_game()

func save_game() -> void:
	_trade_trial_sync()
	TradeSpecialty.sync()
	if no_save:
		return
	if _smoke_events_only:
		changed.emit()
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"v": 1, "nation": nation_id, "coins": coins, "ship": ship_id, "cargo": cargo, "basis": basis,
			"stock": stock, "day": day, "ledger": ledger.slice(max(0, ledger.size() - 200)), "first_profit": first_profit, "visited": visited,
			"port": port_id, "hull": hull, "crew": crew, "supplies": supplies, "price_seen": price_seen, "harbor": harbor, "rep": rep, "permits": permits, "careers": careers, "order": order, "order_patrols": order_patrols, "permit_q": permit_q, "harbor_paid": harbor_paid, "harbor_seen": harbor_seen, "harbor_trade": harbor_trade, "harbor_boost": harbor_boost, "fame": fame, "license": license, "title": title, "morale": morale, "discovered": discovered, "card_origins": card_origins, "bw": battles_won, "bl": battles_lost, "quests_active": quests_active, "quests_done": quests_done, "reported": reported, "era": era, "saga": saga, "appearance_hint": AppearanceHint.sanitize(appearance_hint)}))
	changed.emit()

func _save_number(value: Variant, whole := false) -> bool:
	# JSON numbers may be floats even when the writer stored an integer.
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n := float(value)
	if not is_finite(n):
		return false
	if not whole:
		return true
	return typeof(value) == TYPE_INT or (floor(n) == n and n >= -9223372036854775808.0 and n < 9223372036854775808.0)


func _save_known_id(value: Variant, collection: String) -> bool:
	return value is String and data.get(collection, {}).has(value)


func _save_ledger_valid(rows: Array) -> bool:
	for row in rows:
		if not row is Dictionary:
			return false
		if not _save_number(row.get("d"), true) or not _save_known_id(row.get("port"), "Ports"):
			return false
		if row.has("event"):
			# Battle and voyage records have different fields from trade rows.
			if not row.event is String or row.event.is_empty():
				return false
			if row.has("amount") and not _save_number(row.amount):
				return false
			if row.has("lv") and not _save_number(row.lv, true):
				return false
		else:
			if not _save_known_id(row.get("good"), "Goods") or not _save_number(row.get("q"), true) or not _save_number(row.get("p"), true):
				return false
		if row.has("pl") and not _save_number(row.pl, true):
			return false
	return true


func load_game() -> bool:
	_trade_trial_pending = {}
	_trade_specialty_pending = {}
	if no_save:
		return false
	if not FileAccess.file_exists(SAVE_PATH):
		return false
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text()) if f else null
	if not d is Dictionary:
		return false
	# These nine fields are present in the very first S2 v1 writer. Later
	# fields remain optional for real legacy saves, not for damaged core data.
	for key in ["v", "nation", "coins", "ship", "cargo", "basis", "stock", "day", "ledger"]:
		if not d.has(key):
			return false
	if not _save_number(d.v, true) or int(d.v) != 1:
		return false
	var staged := {"port": "lisbon", "first_profit": 0, "visited": {}, "hull": 100, "crew": 20,
		"supplies": 30, "price_seen": {}, "harbor": {}, "rep": {}, "permits": {}, "careers": Careers.fresh(), "order": {}, "order_patrols": 0, "permit_q": {}, "harbor_paid": {}, "harbor_seen": {}, "harbor_trade": {}, "harbor_boost": {}, "fame": 0, "license": 0, "title": 0, "morale": 80, "discovered": {}, "card_origins": {}, "bw": 0, "bl": 0, "quests_active": {}, "quests_done": {}, "reported": {}, "era": 1}
	staged.merge(d, true)
	if not _save_known_id(staged.nation, "Nations") or not _save_known_id(staged.ship, "Ships") or not _save_known_id(staged.port, "Ports"):
		return false
	for key in ["coins", "day", "first_profit", "hull", "crew", "supplies", "fame", "license", "title", "morale", "bw", "bl"]:
		if not _save_number(staged[key], true):
			return false
		staged[key] = int(staged[key])
	for key in ["cargo", "basis", "stock", "visited", "price_seen", "harbor", "harbor_paid", "rep", "permits", "permit_q", "harbor_seen", "harbor_trade", "harbor_boost", "discovered", "card_origins", "quests_active", "quests_done", "reported"]:
		if not staged[key] is Dictionary:
			return false
	if not staged.ledger is Array or not _save_ledger_valid(staged.ledger):
		return false
	for gid in staged.cargo:
		var quantity: Variant = staged.cargo[gid]
		if not _save_known_id(gid, "Goods") or not _save_number(quantity, true) or quantity < 0:
			return false
	for gid in staged.basis:
		if not _save_known_id(gid, "Goods") or not _save_number(staged.basis[gid]):
			return false
	if not staged.order is Dictionary or not _save_number(staged.order_patrols, true):
		return false
	for k in staged.order:
		var ov: Variant = staged.order[k]
		if not _save_known_id(k, "Ports") or not ov is Dictionary or not _save_number(ov.get("v")) or not _save_number(ov.get("day")) or not _save_number(ov.get("patrolDay")):
			return false
	if not staged.careers is Dictionary:
		return false
	for cid in Careers.IDS:
		var cv: Variant = staged.careers.get(cid)
		if not cv is Dictionary or not _save_number(cv.get("level"), true) or not _save_number(cv.get("xp"), true) or int(cv.level) < 1 or int(cv.level) > Careers.MAX_LEVEL or int(cv.xp) < 0:
			return false
	for k in staged.permits:
		if not _save_known_id(k, "Ports") or staged.permits[k] != true:
			return false
	for k in staged.permit_q:
		if not _save_known_id(k, "Ports") or not _save_number(staged.permit_q[k], true) or staged.permit_q[k] < 0:
			return false
	for k in staged.rep:
		if not k is String or not _save_number(staged.rep[k]):
			return false
	for hk in ["harbor_seen", "harbor_trade", "harbor_boost"]:
		for k in staged[hk]:
			if not k is String or not _save_number(staged[hk][k], true):
				return false
	for hk in ["harbor", "harbor_paid"]:
		for pid in staged[hk]:
			if not _save_known_id(pid, "Ports") or not _save_number(staged[hk][pid], true) or staged[hk][pid] < 0:
				return false
	for stock_key in staged.stock:
		if not stock_key is String or not _save_number(staged.stock[stock_key]):
			return false
	# Only commit after the entire candidate has passed. Failed reads leave
	# both the previous runtime state and the file untouched.
	# Match the original State.restore map bounds after all strict shape/type checks.
	for hk in ["harbor", "harbor_paid", "harbor_seen", "harbor_trade", "harbor_boost"]:
		var limit := 10000000 if hk in ["harbor_seen", "harbor_boost"] else 1000000000
		for k in staged[hk].keys():
			if hk == "harbor_boost":
				if k.to_utf8_buffer().size() >= 60:
					staged[hk].erase(k)
					continue
			elif hk in ["harbor_seen", "harbor_trade"] and not _save_known_id(k, "Ports"):
				staged[hk].erase(k)
				continue
			staged[hk][k] = clampi(int(staged[hk][k]), 0, limit)
	# Match original State.restore ship bounds after validating the save.
	var saved_ship: Dictionary = data.get("Ships", {})[staged.ship]
	staged.hull = clampi(staged.hull, 1, int(saved_ship.get("hull", 100)))
	staged.crew = clampi(staged.crew, 1, int(saved_ship.get("crew", 20)))
	staged.supplies = clampi(staged.supplies, 0, MAX_SUPPLIES)
	staged.morale = clampi(staged.morale, 0, 100)
	staged.license = clampi(staged.license, 0, (data.get("Licenses", []) as Array).size())
	staged.title = clampi(staged.title, 0, (data.get("Titles", []) as Array).size())
	# Match original State.restore reputation range and UTF-8 key limit.
	for k in staged.rep.keys():
		if k.to_utf8_buffer().size() >= 30:
			staged.rep.erase(k)
			continue
		staged.rep[k] = floori(clampf(staged.rep[k], 0.0, 100.0))
	# Optional hint errors never invalidate an otherwise valid legacy v1 save.
	appearance_hint = AppearanceHint.sanitize(staged.get("appearance_hint", {}))
	nation_id = staged.nation
	_era_shelf()
	coins = staged.coins
	ship_id = staged.ship
	cargo = staged.cargo
	basis = staged.basis
	stock = staged.stock
	day = staged.day
	ledger = staged.ledger
	first_profit = staged.first_profit
	visited = staged.visited
	port_id = staged.port
	hull = staged.hull
	crew = staged.crew
	supplies = staged.supplies
	price_seen = staged.price_seen
	harbor = staged.harbor
	rep = staged.rep
	permits = staged.permits
	quests_active = {}
	for qid in staged.quests_active:
		var qa = staged.quests_active[qid]
		if not Quests.by_id(str(qid)).is_empty() and qa is Dictionary and _save_number(qa.get("delivered", 0), true) and _save_number(qa.get("baseWins", 0), true):
			quests_active[str(qid)] = {"delivered": int(qa.get("delivered", 0)), "baseWins": int(qa.get("baseWins", 0)), "baseLife": int(qa.get("baseLife", 0)) if _save_number(qa.get("baseLife", 0), true) else 0}
	reported = {}
	for kid in staged.reported:
		if staged.reported[kid] == true and not Knowledge.node(str(kid)).is_empty():
			reported[str(kid)] = true
	era = clampi(int(staged.get("era", 1)) if _save_number(staged.get("era", 1), true) else 1, 1, 5)
	saga = Saga.restore(d.get("saga"))
	_combat_round_pending = {}
	quests_done = {}
	for qid in staged.quests_done:
		if not Quests.by_id(str(qid)).is_empty() and staged.quests_done[qid] == true:
			quests_done[str(qid)] = true
	# Recover exact legacy combat loadout and completed-story rewards without charging coins.
	load("res://scripts/personal_equipment.gd").initialize()
	order = staged.order
	order_patrols = int(staged.order_patrols)
	careers = {}
	for cid in Careers.IDS:
		careers[cid] = {"level": int(staged.careers[cid].level), "xp": int(staged.careers[cid].xp)}
	permit_q = staged.permit_q
	harbor_paid = staged.harbor_paid
	harbor_seen = staged.harbor_seen
	harbor_trade = staged.harbor_trade
	harbor_boost = staged.harbor_boost
	fame = staged.fame
	license = int(staged.get("license", 0))
	title = int(staged.get("title", 0))
	morale = staged.morale
	discovered = staged.discovered
	card_origins = staged.card_origins
	battles_won = staged.bw
	battles_lost = staged.bl
	_grow_port = port_id
	if not harbor_seen.has(port_id):
		harbor_seen[port_id] = day
	last_tariff = 0
	last_rep_up = false
	Race.wake()
	Race.sync()   # 연구로 늘어난 교역품을 기술·발전도에서 다시 센다
	return true

func ship_def() -> Dictionary:   # 원판 State.shipDef: 대포·보강이 반영된 배
	var d: Dictionary = data.get("Ships", {}).get(ship_id, {})
	return d if d.is_empty() else Refit.fit(d, str(Refit.st().cannon), int(Refit.st().plating))

func port(pid: String) -> Dictionary:
	return data.get("Ports", {}).get(pid, {})

## 시세 기억(B4): 교역소를 열 때 그 항구의 실제 가격을 기록한다.
func remember_prices(pid: String) -> void:
	var g := {}
	var p := port(pid)
	for gid in (p.get("produces", []) as Array) + (p.get("demands", []) as Array):
		if data.get("Goods", {}).has(gid):
			g[gid] = [buy_price(pid, gid), sell_price(pid, gid)]
	price_seen[pid] = {"day": day, "goods": g}

## 1517 포르투갈 선장이 아는 항구(S3 초안: 들른 곳 + 리스본 기준 대서양·지중해·서아프리카 범위).
## GPT의 known/rumored/unknown 고증표가 오면 그 표로 바꾼다.
func _nearest_visited(pid: String) -> float:
	var a := port(pid)
	var best := 1e9
	for v in visited:
		var b := port(v)
		best = minf(best, Voyage.distance_km(float(a.get("lat", 0)), float(a.get("lon", 0)), float(b.get("lat", 0)), float(b.get("lon", 0))))
	return best

func knowledge(pid: String) -> String:
	if visited.has(pid):
		return "visited"
	if not Saga.is_open(pid, year()):
		return "unknown"   # 아직 세워지지 않은 항구
	# 들른 항구에서 가까우면 뱃사람들에게서 듣게 된다 → 다닐수록 지도가 넓어진다
	var near := _nearest_visited(pid)
	if near < 2500.0:
		return "known"
	if near < 6000.0 and nation_id != "portugal":
		return "rumored"
	if nation_id != "portugal":
		return "unknown"
	var p := port(pid)
	var lat := float(p.get("lat", 0))
	var lon := float(p.get("lon", 0))
	if lon > -32 and lon < 42 and lat > -36 and lat < 62:
		return "known"
	if lon >= 42 and lon < 80 and lat > -36 and lat < 30:
		return "rumored"
	return "unknown"


# ---------- 해전(S4) — 원판 Services/Battle.luau 의 playerFighter·enemyLevel·settle 중 데모에 있는 부분만 그대로 ----------
# 선단·기술·카드 지원·동료 임무·보험·경험치는 아직 고도판에 없어서 0/없음으로 둔다(원판 기본값과 같음).
func player_fighter() -> Dictionary:
	var def := ship_def()
	var cdata := Combat.load_data()
	var slots := int(cdata.get("slotsLv1", 3))
	var skills: Array = []
	for id in cdata.get("DefaultLoadout", []):
		if skills.size() < slots:
			skills.append(id)
	var lv := int(careers.battle.level)   # 원판 Services/Battle.fighter: 전투 레벨 + 배 고유 성능
	return {"name": "우리 배" if Fleet.size() == 0 else "우리 선단(%d척)" % (Fleet.size() + 1), "hull": hull + Fleet.hull(), "maxHull": int(def.get("hull", 100)) + Fleet.hull(), "crew": crew, "maxCrew": int(def.get("crew", 20)),
		"cannons": int(def.get("cannons", 4)) + Fleet.cannons(), "speed": float(def.get("speed", 7)) * (1.0 + trait_of("sail")), "steam": false, "fuel": 0,
		"cannonMult": 1.0 + Saga.cannon_bonus() + Refit.bonus() + 0.02 * (lv - 1) + trait_of("cannon"), "meleeMult": 1.0 + 0.03 * (lv - 1) + trait_of("melee"), "pumpReduction": 0.0, "skills": skills, "level": lv}

func enemy_level(rng: Callable) -> int:
	var def := ship_def()
	var base := Combat.equivalent_level(float(def.get("cannons", 4)), float(def.get("hull", 100)), float(def.get("crew", 20))) + Fleet.size()
	return maxi(1, base + (int(careers.battle.level) - 1) / 5 + int(floor(rng.call() * 3)) - 1)

## 의뢰로 나가는 해전: 함대전(wars.gd)과 같은 조건 — 선체 60% 이상, 하루가 간다
func fight_block() -> Array:
	return ["WR_HULL", {}] if hull < int(ship_def().get("hull", 100)) * 0.6 else []

# 결과 반영. 돌려주는 값: 화면에 띄울 문장들
func battle_settle(result: Dictionary, level: int, career_round := 0) -> Array:
	var witness := {}
	if career_round > 0:
		# A consumed or stale round cannot be settled a second time.
		if int(_combat_round_pending.get("token", 0)) != career_round: return []
		witness = _combat_round_pending
		_combat_round_pending = {}
	var msgs: Array = []
	hull = Fleet.share_damage(hull, float(result.a.hull))
	crew = maxi(1, int(floor(result.a.crew)))
	var reward := Combat.pirate_reward(level)
	if result.winner == "a":
		var got: int = int(floor(reward.coins * 1.5)) if result.reason in ["boarded", "surrender"] else int(reward.coins)
		coins += got
		fame += int(reward.fame)
		battles_won += 1
		_complete_combat_trial_round(witness)
		msgs.append(["BATTLE_WIN", {"coins": got, "fame": reward.fame}])
		_xp_msgs(msgs, "battle", int(reward.xp))
		Saga.add_affinity(2, msgs)
	elif result.winner == "b":
		var lost := int(floor(coins * 0.1))
		coins -= lost
		for gid in cargo.keys():
			var q := int(cargo[gid])
			var take := q / 2
			cargo[gid] = q - take
			if cargo[gid] <= 0:
				cargo.erase(gid)
				basis.erase(gid)
		hull = maxi(1, int(floor(int(ship_def().get("hull", 100)) * 0.2)))
		battles_lost += 1
		msgs.append(["BATTLE_LOSE", {"coins": lost}])
		_xp_msgs(msgs, "battle", int(floor(int(reward.xp) / 4.0)))
	else:
		msgs.append(["BATTLE_DRAW", {}])
		_xp_msgs(msgs, "battle", int(floor(int(reward.xp) / 5.0)))
	ledger.append({"d": day, "port": port_id, "event": "battle", "winner": result.winner, "reason": result.reason, "lv": level})
	save_game()
	return msgs


# ---------- 항해 사건 효과 — 원판 Services/Sailing.luau 사건 분기를 그대로 ----------
# 원판에 있지만 고도판에 아직 없는 것: 기술·선박 특성 감면(0), 의사 동료 감면(0), 지도·도감 카드 지급, 유령선/크라켄 보스전,
# 상선·봉쇄 선택(VoyageChoice). 이 경우 원판과 같은 문장만 남기고 돈·물건은 주지 않는다(지어내지 않음).
const MAX_SUPPLIES := 300   # 원판 State.MAX_SUPPLIES
var voyage_choice := {}   # 원판 state.voyageChoice — 상선·봉쇄를 만나면 도착 전에 고른다(저장 안 함)

func morale_add(n: int) -> void:
	if n < 0:
		n = int(floor(n * (1.0 - Saga.heal()) - 0.5))
	morale = clampi(morale + n, 0, 100)

func morale_drop(n: int) -> void:
	morale = clampi(morale - n, 0, 100)

# 출항할 때(원판: 보급 소모 → 장거리 사기 하락 → 괴혈병)
func voyage_depart(days: int, need: int, msgs: Array) -> void:
	if supplies >= need:
		supplies -= need
	else:
		var missing := need - supplies
		supplies = 0
		var loss := mini(crew - 1, int(ceil(missing / 3.0)))
		crew -= loss
		msgs.append(["VE_SUPPLY_SHORT", {"n": loss}])
	morale_drop(int(floor(days * 1.5 * (1.0 - Saga.heal()) + 0.5)))

func voyage_scurvy(days: int, event_kind: String, msgs: Array) -> void:
	var fresh := int(cargo.get("fish", 0)) + int(cargo.get("dates", 0)) + int(cargo.get("raisins", 0))
	if days >= 15 and fresh == 0 and event_kind != "school":
		var loss := mini(crew - 1, int(floor((1 + crew * 0.08) * (1.0 - Saga.heal()))))
		if loss > 0:
			crew -= loss
			morale_add(-8)
			msgs.append(["VE_SCURVY", {"n": loss}])

func apply_voyage_event(ev: Dictionary, rng: Callable) -> Array:
	var msgs: Array = []
	var k := str(ev.kind)
	var amt: float = float(ev.amount)
	var def := ship_def()
	var max_hull := int(def.get("hull", 100))
	match k:
		"calm":
			msgs.append(["VE_CALM", {}])
		"tailwind":
			msgs.append(["VE_TAILWIND", {}])
		"storm":
			var dmg := int(floor(max_hull * amt * (1.0 - trait_of("storm"))))
			hull = maxi(1, hull - dmg); msgs.append(["VE_STORM", {"n": dmg}]); morale_add(-6)
		"drift":
			coins += int(amt); msgs.append(["VE_DRIFT", {"n": int(amt)}])
		"fever":
			var loss := mini(int(amt), crew - 1)
			if loss > 0:
				crew -= loss; msgs.append(["VE_FEVER", {"n": loss}])
		"school":
			var n := maxi(0, mini(int(amt), MAX_SUPPLIES - supplies))
			supplies += n; msgs.append(["VE_SCHOOL", {"n": n}]); morale_add(6)
		"merchant":
			msgs.append(["VE_MERCHANT", {}])
			voyage_choice = {"kind": "merchant", "amount": amt}
		"fog":
			msgs.append(["VE_FOG", {}]); morale_add(-3)
		"reef":
			var dmg := maxi(1, int(floor(max_hull * amt * (1.0 - trait_of("shallow")))))
			hull = maxi(1, hull - dmg); msgs.append(["VE_REEF", {"n": dmg}])
		"rescue":
			var n := mini(int(amt), int(def.get("crew", 20)) - crew)
			if n > 0:
				crew += n; msgs.append(["VE_RESCUE", {"n": n}])
			else:
				coins += 30; msgs.append(["VE_RESCUE_PAY", {}])
		"island":
			coins += int(amt); fame += 1; msgs.append(["VE_ISLAND", {"n": int(amt)}]); morale_add(8)
			rng.call()  # 원판: 35% 지도 판정(지도 체계 없음, 난수 순서만 맞춤)
		"blockade":
			msgs.append(["VE_BLOCKADE", {}])
			voyage_choice = {"kind": "blockade", "amount": amt}
		"ghost":
			fame += int(amt); msgs.append(["VE_GHOST", {"n": int(amt)}]); morale_add(-8)
			rng.call()  # 원판: 50% 유령선 보스전 판정(보스전 없음)
		"dolphins":
			msgs.append(["VE_DOLPHINS", {}]); morale_add(int(amt))
		"whale":
			fame += 1; msgs.append(["VE_WHALE", {}]); morale_add(int(amt))
		"current":
			msgs.append(["VE_CURRENT", {}]); morale_add(4)
		"wreck":
			var c := int(floor(80 + 170 * rng.call()))
			coins += c; msgs.append(["VE_WRECK", {"n": c}])
			rng.call()
		"rainbow":
			fame += 1; msgs.append(["VE_RAINBOW", {}]); morale_add(6)
		"mermaid":
			msgs.append(["VE_MERMAID", {}]); morale_add(10)
			rng.call()
		"pigeon":
			coins += 25; msgs.append(["VE_PIGEON", {}]); morale_add(3)
		"bottle":
			msgs.append(["VE_BOTTLE", {}])
		"rats":
			var lost := mini(supplies, int(floor((8 + 12 * rng.call()) * (1.0 - trait_of("cargoGuard")))))
			supplies -= lost; msgs.append(["VE_RATS", {"n": lost}]); morale_add(-3)
		"vortex":
			msgs.append(["VE_VORTEX", {}]); morale_add(-3)
		"fire":
			var dmg := maxi(1, int(floor(max_hull * 0.05)))
			hull = maxi(1, hull - dmg); msgs.append(["VE_FIRE", {"n": dmg}]); morale_add(-4)
		"mutiny":
			if morale < 50:
				var loss := mini(crew - 1, 1 + int(floor(2 * rng.call())))
				if loss > 0:
					crew -= loss
				msgs.append(["VE_MUTINY", {"n": maxi(loss, 0)}]); morale_add(-10)
			else:
				msgs.append(["VE_MUTINY_CALM", {}]); morale_add(-3)
		"shark":
			var loss := 1 if crew > 2 and rng.call() < 0.5 else 0
			crew -= loss
			supplies -= mini(supplies, 5)
			msgs.append(["VE_SHARK_LOSS" if loss > 0 else "VE_SHARK", {}]); morale_add(-3)
		"cursed":
			var c := int(floor(150 + 150 * rng.call()))
			coins += c; msgs.append(["VE_CURSED", {"n": c}]); morale_add(-12)
		"phantom":
			var c := int(floor(100 + 150 * rng.call()))
			coins += c; fame += 1; msgs.append(["VE_PHANTOM", {"n": c}]); morale_add(-4)
			rng.call()
		"kraken":
			if hull > max_hull * 0.6:
				fame += 3; msgs.append(["VE_KRAKEN_WIN", {}]); morale_add(6)
				rng.call()
			else:
				var dmg := maxi(1, int(floor(max_hull * 0.25)))
				hull = maxi(1, hull - dmg); msgs.append(["VE_KRAKEN_HURT", {"n": dmg}]); morale_add(-8)
		"volcano":
			fame += 2; coins += 50; msgs.append(["VE_VOLCANO", {}]); morale_add(5)
		"meteor":
			fame += 1; msgs.append(["VE_METEOR", {}]); morale_add(5)
		"rival":
			if rng.call() < 0.5:
				coins += 100; fame += 1; msgs.append(["VE_RIVAL_WIN", {}]); morale_add(5)
			else:
				var c := mini(coins, 50)
				coins -= c; msgs.append(["VE_RIVAL_LOSE", {"n": c}]); morale_add(-3)
	if k != "none":
		ledger.append({"d": day, "port": port_id, "event": k, "amount": amt})
	return msgs


# 원판 Sailing.luau handlers.VoyageChoice 그대로. idx 1~3. 돌려주는 값: [문구 키, 값]
func resolve_voyage_choice(idx: int, rng: Callable) -> Array:
	var vc := voyage_choice
	voyage_choice = {}
	if vc.is_empty() or idx < 1 or idx > 3:
		return ["VC_NONE", {}]
	var max_hull := int(ship_def().get("hull", 100))
	var mor := func(n: int) -> void: morale = clampi(morale + n, 0, 100)
	var amount := int(vc.amount)
	if vc.kind == "merchant":
		if idx == 1:
			coins += amount
			return ["VC_M1", {"n": amount}]
		elif idx == 2:
			if rng.call() < 0.55:
				coins += amount * 2
				mor.call(-4)
				return ["VC_M2_OK", {"n": amount * 2}]
			var dmg := maxi(1, int(floor(max_hull * 0.12)))
			hull = maxi(1, hull - dmg)
			fame = maxi(0, fame - 1)
			return ["VC_M2_FAIL", {"n": dmg}]
		fame += 1
		mor.call(5)
		return ["VC_M3", {}]
	var toll := mini(200, int(floor(coins * float(vc.amount))))
	if idx == 1:
		coins -= toll
		return ["VC_B1", {"n": toll}]
	elif idx == 2:
		if rng.call() < 0.5:
			fame += 2
			return ["VC_B2_OK", {}]
		var dmg := maxi(1, int(floor(max_hull * 0.2)))
		hull = maxi(1, hull - dmg)
		coins -= toll
		return ["VC_B2_FAIL", {"n": dmg, "toll": toll}]
	day += 1
	mor.call(-3)
	return ["VC_B3", {}]


# ---------- 도감(원판 Discovery.grantCard 중 데모 범위: 등록·출처 기록·보상 코인/명성) ----------
func card_def(id: String) -> Dictionary:
	var c: Dictionary = Voyage.sea_data().get("cards", {}).get(id, {})
	if c.is_empty():
		c = Life.data().get("cards", {}).get(id, {})
	if c.is_empty():
		c = Explore.data().get("cards", {}).get(id, {})
	return c if not c.is_empty() else Saga.data().get("cards", {}).get(id, {})

const RARITY_XP := {"Common": 15, "Uncommon": 25, "Rare": 45, "Epic": 80, "Legendary": 150}   # 원판 Discovery.luau

## 카드는 까닭이 있을 때만 준다: method(explore·voyage…)와 장소(site)를 함께 남겨 도감에서 다시 볼 수 있다.
func grant_card(id: String, method: String, msgs: Array, site := "", title_of := "") -> bool:
	var c := card_def(id)
	if c.is_empty() or discovered.has(id):
		return false
	discovered[id] = true
	card_origins[id] = {"portId": port_id, "day": day, "method": method}
	if site != "":
		card_origins[id]["siteId"] = site
	if title_of != "":
		card_origins[id]["title"] = title_of
	_record_research_observation(id, method, site)
	var got := int(floor(float(c.coins) * (1.0 + Saga.perk("coinMult", str(c.field), "coinFields"))))
	coins += got
	fame += int(c.fame)
	msgs.append(["CARD_GOT", {"name": card_name(id), "rarity": rarity_name(str(c.rarity)), "coins": got, "fame": int(c.fame)}])
	Saga.add_affinity(1, msgs)
	_xp_msgs(msgs, "adventure", int(RARITY_XP.get(str(c.rarity), 15)))   # 원판 grantCard 와 같이 모험 경험치
	changed.emit()
	return true


# ---------- 탐험 — 원판 Services/Discovery.luau siteBlockReason·Explore(현장 전투·이야기 전용 단서 경로는 아직 없음) ----------
func explore_need(site: Dictionary) -> int:
	return maxi(1, int(ceil(crew / 10.0))) * int(site.days)

## 카드별 막힘 까닭. [] = 얻을 수 있음
func card_block(id: String) -> Array:
	var c: Dictionary = Explore.data().cards.get(id, {})
	if c.is_empty() or c.get("study") == true:
		return ["EX_NEED_OTHER", {}]
	if c.get("fromYear") != null and year() < int(c.fromYear):
		return ["EX_NEED_YEAR", {"year": int(c.fromYear)}]
	var node := Knowledge.node(id)
	if not node.is_empty() and (Knowledge.data().get("fused", {}) as Dictionary).has(str(node.disc)):
		return ["EX_NEED_OTHER", {}]   # 융합 지식은 서재 연구로만(원판 grantCard)
	for need in c.get("found", []) if c.get("found") is Array else []:
		if not discovered.has(str(need)):
			return ["EX_NEED_CARD", {"name": Explore.card_label(str(need))}]
	for need in c.get("reported", []) if c.get("reported") is Array else []:
		if reported.get(str(need)) != true:
			return ["EX_NEED_CARD", {"name": Explore.card_label(str(need))}]
	if c.get("quest") != null and not quests_done.has(str(c.quest)):
		return ["EX_NEED_OTHER", {}]
	if c.get("assist") != null and not (c.get("allow") != null and reported.get(str(c.allow)) == true):
		return ["EX_NEED_OTHER", {}]
	return []

func explore_left(site: Dictionary) -> Array:
	return (site.pool as Array).filter(func(id): return not discovered.has(str(id)) and card_block(str(id)).is_empty())

func site_block(site: Dictionary) -> Array:
	if site.get("farm") == true:
		return ["EX_NEED_OTHER", {}]
	if site.get("fromYear") != null and year() < int(site.fromYear):
		return ["EX_NEED_YEAR", {"year": int(site.fromYear)}]
	if int(careers.adventure.level) < int(site.minLevel):
		return ["EX_NEED_LV", {"lv": int(site.minLevel)}]
	if explore_left(site).is_empty():
		for id in site.pool:
			if not discovered.has(str(id)):
				return card_block(str(id))
		return ["EX_ALL", {}]
	if supplies < explore_need(site):
		return ["EX_NEED_SUP", {"need": explore_need(site), "have": supplies}]
	return []

## 발견 확률: 원판 min(0.95, 0.55 + 모험 레벨 보너스). 학문 특기 보너스는 아직 없어 0.
func explore_chance(card := "") -> float:
	var bonus := Saga.perk("discoverBonus", str(card_def(card).get("field", "")), "discoverFields") if card != "" else 0.0
	return minf(0.95, 0.55 + Careers.discover_bonus(int(careers.adventure.level)) + bonus)

## 떠나기: 이번에 마주칠 후보를 원판과 같은 순서의 주사위로 고른다(장면의 증거를 이 후보에 맞추려고 먼저 뽑음). 아직 아무것도 쓰거나 주지 않는다.
func explore_begin(site: Dictionary, rng: Callable) -> Dictionary:
	if str(site.port) != port_id or not site_block(site).is_empty():
		return {}
	var left := explore_left(site)
	rng.call()   # 원판의 빈 주사위(순서 보존)
	var run := {"site": site, "card": str(left[int(floor(rng.call() * left.size())) % left.size()])}
	var trial: Dictionary = career_path().exploration_trial
	if not trial.is_empty():
		run["trial_start"] = int(trial.started_day)
		run["depart_day"] = day
	return run

## 마지막 구역에서 정산: 보급·날짜를 쓰고, 확률에 들면 그 후보 카드를 준다. 못 찾아도 모험 경험치 5.
func explore_finish(run: Dictionary, rng: Callable) -> Dictionary:
	var out := {"ok": false, "card": "", "msgs": [], "coins": 0, "fame": 0, "xp": 0}
	if run.is_empty() or str(run.site.port) != port_id or not site_block(run.site).is_empty() or discovered.has(run.card):
		return out
	out.ok = true
	var depart := day
	var before_supplies := supplies
	supplies -= explore_need(run.site)
	day += int(run.site.days)
	var c0 := coins
	var f0 := fame
	if rng.call() < explore_chance(str(run.card)) and grant_card(run.card, "explore", out.msgs, str(run.site.id)):
		out.card = run.card
		out.xp = int(RARITY_XP.get(str(card_def(run.card).rarity), 15))
	else:
		out.msgs.append(["EX_FAIL", {}])
		_xp_msgs(out.msgs, "adventure", 5)
		out.xp = 5
	saga.explored = int(saga.explored) + 1
	if out.card != "": _complete_exploration_trial(run, str(out.card), depart, before_supplies)
	out.coins = coins - c0
	out.fame = fame - f0
	save_game()
	changed.emit()
	return out

# 도착 때 발견(원판 Sailing 순서: 해상 도감 굴림 → 10일 이상이면 35% 해류 카드)
func voyage_discoveries(from_id: String, to_id: String, days: int, event_kind: String, rng: Callable, msgs: Array) -> void:
	var a := port(from_id)
	var b := port(to_id)
	var sea := Voyage.sea_card_roll(float(a.get("lat", 0)), float(a.get("lon", 0)), float(b.get("lat", 0)), float(b.get("lon", 0)), event_kind, days, rng, discovered)
	if sea != "":
		msgs.append(["CARD_SEA_SEEN", {}])
		grant_card(sea, "voyage", msgs)
	if days >= 10 and rng.call() < 0.35:
		if not discovered.has("geo_gulfstream"):
			msgs.append(["CARD_GULF_WHY", {}])
		grant_card("geo_gulfstream", "voyage", msgs)


# 도감 이름·설명·등급 4언어(GPT #21934 용어집 card/card_desc). 저장은 ID 그대로, 보일 때만 번역.
func card_name(id: String) -> String:
	return L.name_of("card", id, str(card_def(id).get("name", id)))

func card_desc(id: String) -> String:
	return L.name_of("card_desc", id, str(card_def(id).get("description", "")))

func rarity_name(r: String) -> String:
	return L.t("RARITY_" + r.to_upper())


# ---------- 항구 정비 — 원판 Services/Shipyard.luau Repair·HireCrew·BuySupplies·Resupply 그대로 ----------
# 항구 투자 단계 할인은 원판 cost() 그대로(아래 svc_cost). 선단·선박 특성 수리 배율은 아직 없어 1.
const REPAIR_COST := 2   # 선체 1당
const HIRE_COST := 8     # 선원 1명당
const SUPPLY_COST := 4   # 보급품 1개당
const FIELD_CAP := 0.6   # 조선소 없는 항구 응급 수리 한도
const FIELD_MULT := 2

func repair() -> Array:
	var yard := bool(port(port_id).get("shipyard", false))
	var max_hull := int(ship_def().get("hull", 100))
	var cap := max_hull if yard else int(floor(max_hull * FIELD_CAP))
	var unit := svc_cost(REPAIR_COST) * (1 if yard else FIELD_MULT)
	# Original Shipyard repair trait, without unimplemented wharf/fleet modifiers.
	var repair_mult := 1.0 + float(ship_def().get("trait", {}).get("repair", 0.0))
	var missing := maxi(0, cap - hull)
	var cap_of := func(f: Dictionary) -> int: return int(floor(int(Fleet.ships()[f.id].hull) * (1.0 if yard else float(FIELD_CAP))))
	for f in Fleet.st().ships:
		missing += maxi(0, cap_of.call(f) - int(f.hull))
	if missing <= 0:
		return ["SVC_REPAIR_NONE" if yard else "SVC_REPAIR_FIELD_CAP", {}]
	var points := mini(missing, floori(coins / (float(unit) * repair_mult)))
	if points <= 0:
		return ["SVC_NO_COINS", {}]
	var bill := floori(points * unit * repair_mult + 0.5)
	coins -= bill
	var left := points   # 기함부터, 남는 만큼 선단 배(원판)
	var own := mini(left, maxi(0, cap - hull))
	hull += own
	left -= own
	for f in Fleet.st().ships:
		var fix := mini(left, maxi(0, cap_of.call(f) - int(f.hull)))
		f.hull = int(f.hull) + fix
		left -= fix
	save_game()
	return ["SVC_REPAIR_OK" if yard else "SVC_REPAIR_FIELD_OK", {"n": points, "cost": bill}]

## 필요한 만큼만 보급(값은 원판 1개 4두카트 그대로). 통째로 채우는 단추만 있으면 500두카트로 시작한 선장이 첫 보급에 빈털터리가 된다.
func resupply_to(want: int) -> Array:
	var n := mini(mini(want, MAX_SUPPLIES) - supplies, int(floor(coins / float(svc_cost(SUPPLY_COST)))))
	if n <= 0:
		return [["SVC_FULL" if supplies >= mini(want, MAX_SUPPLIES) else "SVC_NO_COINS", {}]]
	coins -= n * svc_cost(SUPPLY_COST)
	supplies += n
	save_game()
	return [["SVC_SUP_OK", {"n": n, "cost": n * svc_cost(SUPPLY_COST)}]]

func resupply(what: String) -> Array:
	# Match the original Shipyard.Resupply request allowlist.
	if what not in ["crew", "supplies", "both"]:
		return [["SHIP_BAD", {}]]
	var lines: Array = []
	if what != "supplies":
		var n := mini(int(ship_def().get("crew", 20)) - crew, int(floor(coins / float(svc_cost(HIRE_COST)))))
		if n > 0:
			coins -= n * svc_cost(HIRE_COST)
			crew += n
			lines.append(["SVC_CREW_OK", {"n": n, "cost": n * svc_cost(HIRE_COST)}])
	if what != "crew":
		var n := mini(MAX_SUPPLIES - supplies, int(floor(coins / float(svc_cost(SUPPLY_COST)))))
		if n > 0:
			coins -= n * svc_cost(SUPPLY_COST)
			supplies += n
			lines.append(["SVC_SUP_OK", {"n": n, "cost": n * svc_cost(SUPPLY_COST)}])
	if lines.is_empty():
		return [["SVC_FULL", {}]]
	save_game()
	return lines


# ---------- 조선소 배 구매 — 원판 Services/Shipyard.luau BuyShip + Ships.saleBlock 그대로 ----------
# 고도판에 아직 없는 것: 기술 연구, 항만청 면허(→ 2등급 이상 막힘), 모험 레벨(1), 동료 정원, 대포·장갑 개조.
const TRADE_IN_RATE := 0.5
static var _regions := {}

func port_region(pid: String) -> String:
	if _regions.is_empty():
		var f := FileAccess.open("res://data/port_regions.json", FileAccess.READ)
		_regions = JSON.parse_string(f.get_as_text()) if f else {}
	return str(_regions.get(pid, ""))

func ship_block(sid: String, for_fleet := false) -> Array:   # for_fleet: 선단에 들일 때(원판 BuyFleetShip 은 같은 배도 되고 값은 따로 본다)
	var d: Dictionary = data.get("Ships", {}).get(sid, {})
	if d.is_empty():
		return ["SHIP_BAD", {}]
	if not bool(port(port_id).get("shipyard", false)):
		return ["SHIP_NO_YARD", {}]
	if ship_id == sid and not for_fleet:
		return ["SHIP_OWNED", {}]
	if d.get("specialPort") != null and str(d.specialPort) != port_id:
		return ["SHIP_SPECIAL", {}]
	if d.get("minAdventure") != null and int(careers.adventure.level) < int(d.minAdventure):
		return ["SHIP_ADVENTURE", {"lv": int(d.minAdventure)}]
	if d.get("nation") != null and str(d.nation) != nation_id:
		return ["SHIP_NATION", {}]
	if d.get("regions") != null and not (d.regions as Array).has(port_region(port_id)):
		return ["SHIP_REGION", {}]
	if d.get("techReq") != null:
		return ["SHIP_TECH", {}]
	if int(d.get("class", 1)) >= 2 and license < int(d.class) - 1:
		return ["SHIP_LICENSE", {"name": license_name(int(d.class) - 2)}]
	if for_fleet:
		return []
	var net := ship_net_price(sid)
	if net > coins:
		return ["SHIP_COINS", {"n": net}]
	var tr: Variant = d.get("trait")
	if cargo_used() > int(floor(float(d.get("cargo", 0)) * (1.0 + (float(tr.get("cargo", 0.0)) if tr is Dictionary else 0.0)) + Fleet.cargo() + 1e-6)):
		return ["SHIP_CARGO", {}]
	return []

func ship_net_price(sid: String) -> int:
	var d: Dictionary = data.get("Ships", {}).get(sid, {})
	return int(d.get("price", 0)) - int(floor(int(ship_def().get("price", 0)) * TRADE_IN_RATE))

func buy_ship(sid: String) -> Array:
	var blk := ship_block(sid)
	if not blk.is_empty():
		return blk
	var d: Dictionary = data.get("Ships", {}).get(sid, {})
	var net := ship_net_price(sid)
	var previous_ship := ship_id
	coins -= net
	ship_id = sid
	saga.refit = {"cannon": "basic", "plating": 0}   # 원판 BuyShip: 새 배는 기본 대포·보강 없음
	hull = int(d.get("hull", 100))
	crew = mini(crew, int(d.get("crew", 20)))
	TradeSpecialty.upgraded(previous_ship, sid, net)
	save_game()
	return ["SHIP_BOUGHT", {"name": L.name_of("ship", sid, str(d.get("name", sid))), "n": net, "delta": ("+" + str(-net)) if net < 0 else str(-net)}]


# ---------- 항만청 면허 — 원판 Facility.luau BuyLicense 그대로 ----------
func license_name(i: int) -> String:
	var lics: Array = data.get("Licenses", [])
	if i < 0 or i >= lics.size():
		return ""
	return L.t("LIC_NAME_%d" % (i + 1))

func has_harbormaster(pid: String) -> bool:
	return data.get("Harbormaster", {}).has(pid)

func next_license() -> Dictionary:
	var lics: Array = data.get("Licenses", [])
	return lics[license] if license < lics.size() else {}

func license_block(pid: String) -> Array:
	if not has_harbormaster(pid):
		return ["LIC_NO_OFFICE", {}]
	var lic := next_license()
	if lic.is_empty():
		return ["LIC_MAX", {}]
	if fame < int(lic.fame):
		return ["LIC_FAME", {"need": int(lic.fame), "now": fame}]
	if coins < int(lic.fee):
		return ["LIC_FEE", {"fee": int(lic.fee)}]
	return []


func buy_license() -> Array:
	var b := license_block(port_id)
	if not b.is_empty(): return b
	var lic := next_license()
	coins -= int(lic.fee)
	license += 1
	save_game()
	return ["LIC_GOT", {"name": license_name(license - 1), "fee": int(lic.fee), "cls": license + 1}]


# ---------- 왕궁 알현·작위 — 원판 Facility.luau Audience + titleBonus 그대로 ----------
# 원판 자격 = 명성 또는 그 나라 항구 투자·순찰 공헌. 고도판엔 항구 투자·순찰이 아직 없어 명성 조건만 남는다.
func title_bonus() -> float:
	return title * float(data.get("TitleSellBonus", {}).get("value", 0.0))

func has_palace(pid: String) -> bool:
	# Original Facility: normal ports unlock a governor’s residence at harbor level 5.
	return (not port(pid).is_empty() and (data.get("Palace", {}).has(pid)
		or (pid not in ["busan", "nagasaki"] and harbor_level(pid) >= 5)))

func title_name(i: int) -> String:
	return L.t("TITLE_NAME_%d" % (i + 1)) if i >= 0 and i < (data.get("Titles", []) as Array).size() else ""

func next_title() -> Dictionary:
	var ts: Array = data.get("Titles", [])
	return ts[title] if title < ts.size() else {}

func audience_block(pid: String) -> Array:
	if not has_palace(pid):
		return ["AUD_NO_PALACE", {}]
	var nt := next_title()
	if nt.is_empty():
		return ["AUD_MAX", {}]
	var need_inv: Array = data.get("TitleInvestment", {}).get("value", [])
	var merit := title < need_inv.size() and nation_paid(str(port(pid).get("country", ""))) >= int(need_inv[title])
	merit = merit or (title == 0 and nation_patrolled(str(port(pid).get("country", ""))))  # 원판 courtMerit: 첫 작위는 그 나라 항구 순찰로도
	if fame < int(nt.fame) and not merit:
		return ["AUD_NEED", {"fame": int(nt.fame), "inv": int(need_inv[title]) if title < need_inv.size() else 0}]
	return []


func audience() -> Array:
	var b := audience_block(port_id)
	if not b.is_empty(): return b
	var nt := next_title()
	title += 1
	coins += int(nt.coins)
	save_game()
	return ["AUD_GOT", {"palace": L.t("PALACE_" + port_id if data.get("Palace", {}).has(port_id) else "PALACE_GENERIC"), "name": title_name(title - 1), "coins": int(nt.coins), "pct": "%.1f" % (float(data.get("TitleSellBonus", {}).get("value", 0.0)) * 100.0)}]


# ---------- 항구 투자 — 원판 Shared/Harbor.luau + Services/Harbor.Invest 그대로 ----------
# 아직 없는 것: 새 특산품 해금(newlyOpen), 공사 단축, 무역 숙련, 항구 자연 성장·세금. 숫자는 바꾸지 않는다.
func _hi(key: String) -> Array:
	return data.get("HarborInvest", {}).get(key, [])

func harbor_level(pid: String) -> int:
	var inv := int(harbor.get(pid, 0))
	var lv := 1
	var th := _hi("THRESHOLDS")
	for i in th.size():
		if inv >= int(th[i]):
			lv = i + 1
	return lv

func harbor_sell_bonus(pid: String) -> float:
	var sb := _hi("SELL_BONUS")
	var lv := harbor_level(pid)
	return float(sb[lv - 1]) if lv - 1 < sb.size() else 0.0

func svc_cost(base: int) -> int:
	var cd := _hi("COST_DISCOUNT")
	var lv := harbor_level(port_id)
	var disc := float(cd[lv - 1]) if lv - 1 < cd.size() else 0.0
	return maxi(1, int(floor(base * (1.0 - disc))))

func nation_paid(nid: String) -> int:
	var total := 0
	for pid in harbor_paid:
		if str(port(pid).get("country", "")) == nid:
			total += int(harbor_paid[pid])
	return total

func harbor_next_at(pid: String) -> int:
	var th := _hi("THRESHOLDS")
	var lv := harbor_level(pid)
	return int(th[lv]) if lv < th.size() else -1

func invest(amount: int) -> Array:
	if not _hi("OPTIONS").any(func(o): return int(o) == amount):  # JSON 숫자는 float
		return [["INV_BAD", {}]]
	if amount > coins:
		return [["INV_COINS", {}]]
	var before := harbor_level(port_id)
	var before_coins := coins
	var before_paid := int(harbor_paid.get(port_id, 0))
	coins -= amount
	harbor[port_id] = int(harbor.get(port_id, 0)) + amount
	harbor_paid[port_id] = int(harbor_paid.get(port_id, 0)) + amount
	var got := int(floor(amount / 100.0))
	fame += got
	var msgs: Array = [["INV_DONE", {"port": port_name(port_id), "n": amount}], ["INV_FAME", {"n": got}]]
	var after := harbor_level(port_id)
	if after > before:
		msgs.append(["INV_LEVEL", {"name": L.t("HARBOR_LV_%d" % after)}])
		_complete_management_investment(amount, before_coins, before_paid, before, after)
		Race.sync(msgs)
	save_game()
	return msgs


# ---------- 항구 자연 성장·세금 — 원판 Services/Harbor.luau grow 그대로 ----------
# 고도판에 없는 것: 학자 자율 연구(학자 기술은 공동 발표로만 쌓인다 — academy.gd),
# 세계 사건(spillover·windfall 1, 재해·행운 없음). 특산품 해금 메시지는 아직 없음.
const REVIVAL_BAD := ["depression", "bust", "deflation", "recession"]

func year() -> int:
	return 1517 + int(floor(day / 365.0))

func harbor_grow() -> Array:
	var msgs: Array = []
	if _grow_port == port_id:
		return msgs
	var first := _grow_port == ""
	_grow_port = port_id
	var hg: Dictionary = data.get("HarborGrow", {})
	var had := harbor_seen.has(port_id)
	var seen := int(harbor_seen.get(port_id, 0))
	harbor_seen[port_id] = day
	if first or not had:
		return msgs
	var elapsed := mini(day - seen, 180)
	if elapsed <= 0:
		harbor_seen[port_id] = seen
		return msgs
	var inv := int(harbor.get(port_id, 0))
	var before := harbor_level(port_id)
	var y := year()
	var regime_row: Array = []
	for r in hg.get("regime", []):
		if y >= int(r[0]):
			regime_row = r
	var regime_id := str(regime_row[1]) if not regime_row.is_empty() else "normal"
	var regime_kind := str(regime_row[2]) if not regime_row.is_empty() else "normal"
	var prev_kind := "normal"
	for r in hg.get("regime", []):
		if y - 3 >= int(r[0]):
			prev_kind = str(r[2])
	var activity := float(harbor_trade.get(port_id, 0)) / 150.0
	harbor_trade.erase(port_id)
	var region := str(hg.get("region", {}).get(port_id, ""))
	var vit := float(HarborGrow.at_year(hg.get("vit0", {}).get(port_id, []), y)) * (1.0 + 0.8 * clampf(activity, 0.0, 1.0))
	# 부흥: 원판 조건을 고도판 상태로 그대로 평가(학자 기술 = 이 항구에서 함께 발표한 학문 단계의 합)
	var tech: int = Academy.tech_sum(port_id)
	var nav_tech: int = Academy.level(port_id, "geography") + Academy.level(port_id, "shipbuilding")
	for rv in hg.get("REVIVALS", []):
		var key := port_id + "|" + str(rv.id)
		var cond := false
		match str(rv.id):
			"culture": cond = before >= 3 and tech >= 12
			"economic": cond = prev_kind in REVIVAL_BAD and not (regime_kind in REVIVAL_BAD) and activity >= 0.3
			"scholarly": cond = tech >= 18 and before >= 4
			"fair": cond = activity >= 0.8 and before >= 2
			"maritime": cond = bool(port(port_id).get("shipyard", false)) and nav_tech >= 2
		if harbor_boost.has(key) and int(harbor_boost[key]) >= day:
			vit *= float(rv.vit)
		elif (not harbor_boost.has(key) or day >= int(harbor_boost[key]) + int(hg.get("REVIVAL_COOLDOWN", 365))) and cond:
			harbor_boost[key] = day + int(rv.days)
			vit *= float(rv.vit)
			msgs.append(["HG_REVIVAL", {"port": port_name(port_id), "name": L.t("REVIVAL_" + str(rv.id)), "text": L.t("REVIVAL_TXT_" + str(rv.id))}])
	vit *= HarborGrow.port_wave(port_id, day)
	var fest := HarborGrow.festival_at(hg.get("FESTIVALS", {}), region, day)
	if not fest.is_empty():
		vit *= 1.25
		msgs.append(["HG_FEST", {"port": port_name(port_id), "name": L.t("FEST_%s_%d" % [region, int(fest.day)])}])
	var cap := int(hg.get("SELF_GROW_CAP", 5999))
	if vit >= 0.5 and inv < cap:
		var gain := int(floor(elapsed * (1.2 + before * 1.5) * vit))
		if gain > 0:
			harbor[port_id] = mini(cap, inv + gain)
			msgs.append(["HG_GROW", {"port": port_name(port_id), "regime": L.t("REGIME_" + regime_id), "n": gain}])
	elif vit < 0.5:
		var floor_at := int(harbor_paid.get(port_id, 0))
		var loss := int(floor(elapsed * (0.8 + before * 0.6) * (0.5 - vit)))
		if loss > 0 and inv > floor_at:
			harbor[port_id] = maxi(floor_at, inv - loss)
			msgs.append(["HG_SHRINK", {"port": port_name(port_id), "regime": L.t("REGIME_" + regime_id), "n": mini(loss, inv - floor_at)}])
	var after := harbor_level(port_id)
	if after > before:
		msgs.append(["INV_LEVEL", {"name": L.t("HARBOR_LV_%d" % after)}])
	elif after < before:
		msgs.append(["HG_DOWN", {"name": L.t("HARBOR_LV_%d" % after)}])
	var stake := int(harbor.get(port_id, 0))
	if stake >= int(_hi("OPTIONS")[0]):
		var tax := int(floor(stake * 0.0006 * mini(elapsed, 120)))
		if tax > 0:
			coins += tax
			msgs.append(["HG_TAX", {"n": tax}])
	save_game()
	return msgs


# ---------- 우호도·관세·특산품 허가 — 원판 Services/Trade.luau repBonus·tariffRate·lockOf 그대로 ----------
# 아직 없는 것: 나라 시뮬 관세 정책(동맹·적대 배율), 상회 등급 관세 할인, 선박 특성 관세, 산지 발견 잠금.
const SPECIAL_REP := 25
const PREMIUM_REP := 50
const PREMIUM_LEVEL := 3
const SPECIAL_LEVEL := 2

func rep_of(pid: String) -> float:
	return float(rep.get(str(port(pid).get("country", "")), 0))

func rep_bonus(pid: String) -> float:
	return minf(0.03, rep_of(pid) / 100.0 * 0.03)

func tariff_rate(pid: String) -> float:
	if str(port(pid).get("country", "")) == nation_id:
		return 0.0
	return maxf(0.0, maxf(0.0, 0.05 - rep_of(pid) / 100.0 * 0.05) * (1.0 - trait_of("tariff")))

func premium_of(pid: String) -> String:
	var prod: Array = Race.base_goods(pid)   # 연구로 늘어난 물건은 으뜸 특산품을 바꾸지 않는다
	if prod.size() < 2:
		return ""
	var best := ""
	var price := -1.0
	for g in prod:
		var d: Dictionary = data.get("Goods", {}).get(g, {})
		if not d.is_empty() and float(d.get("basePrice", 0)) > price:
			best = g
			price = float(d.get("basePrice", 0))
	return best

func buy_lock(pid: String, gid: String) -> Array:
	var prod: Array = port(pid).get("produces", [])
	if not prod.has(gid):
		return []
	var r := int(rep_of(pid))
	var lv := harbor_level(pid)
	var home := start_port(nation_id) == pid   # 1517년 실제 출발 항구(일본은 나가사키 대신 오사카). 표의 startPort 를 쓰면 일본 선장은 고향 물건도 잠겼다
	var permit: bool = permits.get(pid, false) == true
	if gid == premium_of(pid):
		if permit and (r >= PREMIUM_REP or lv >= PREMIUM_LEVEL):
			return []
		return ["LOCK_PREMIUM", {"permit": L.t("YES_MARK") if permit else L.t("NO_MARK"), "rep": r, "need": PREMIUM_REP, "lv": lv, "nlv": PREMIUM_LEVEL}]
	if home or permit or r >= SPECIAL_REP or lv >= SPECIAL_LEVEL:
		return []
	return ["LOCK_SPECIAL", {"rep": r, "need": SPECIAL_REP, "lv": SPECIAL_LEVEL}]


# ---------- 길드 허가증 의뢰 — 원판 Quest.TurnIn·Claim(deliver)·payout(rewardPermit) 그대로 ----------
# 원판은 주점 게시판에서 보인다. 고도판엔 주점이 아직 없어 교역소 '길드' 화면에서 같은 의뢰를 진행한다.
func permit_quest(pid: String) -> Dictionary:
	return data.get("Permits", {}).get(pid, {})

func permit_turn_in() -> Array:
	var q := permit_quest(port_id)
	if q.is_empty() or permits.get(port_id, false) == true:
		return ["PQ_NONE", {}]
	var done_n := int(permit_q.get(port_id, 0))
	var n := mini(int(q.amount) - done_n, int(cargo.get(str(q.goodId), 0)))
	if n <= 0:
		return ["PQ_NO_GOODS", {}]
	var gid := str(q.goodId)
	cargo[gid] = int(cargo[gid]) - n
	if int(cargo[gid]) <= 0:
		cargo.erase(gid)
		basis.erase(gid)
	permit_q[port_id] = done_n + n
	save_game()
	return ["PQ_DELIVERED", {"good": good_name(gid), "n": n, "have": done_n + n, "need": int(q.amount)}]

func permit_claim() -> Array:
	var q := permit_quest(port_id)
	if q.is_empty() or permits.get(port_id, false) == true:
		return ["PQ_NONE", {}]
	if int(permit_q.get(port_id, 0)) < int(q.amount):
		return ["PQ_NOT_YET", {}]
	coins += int(q.rewardCoins)
	fame += int(q.rewardFame)
	permits[port_id] = true
	permit_q.erase(port_id)
	gain_xp("trade", 50)  # 원판 rewardCareer trade · rewardXp 50
	save_game()
	return ["PQ_DONE", {"port": port_name(port_id), "coins": int(q.rewardCoins), "fame": int(q.rewardFame)}]


# ---------- 경력 경험치 — 원판 State.gainXp 그대로(나라 배율: 모험·전투) ----------
func gain_xp(cid: String, amount: int) -> int:
	var nat: Dictionary = data.get("Nations", {}).get(nation_id, {})
	var mult := 1.0
	if cid == "adventure":
		mult = float(nat.get("adventureXpMult", 1))
	elif cid == "battle":
		mult = float(nat.get("battleXpMult", 1))
	var got := Careers.add_xp(careers[cid], amount * mult)
	if got > 0:
		last_level_up.append([cid, int(careers[cid].level)])
	return got

func _xp_msgs(msgs: Array, cid: String, amount: int) -> void:
	last_level_up = []
	if gain_xp(cid, amount) > 0:
		msgs.append(["CAREER_UP", {"name": L.t("CAREER_" + cid), "lv": int(careers[cid].level)}])


# ---------- 항구 치안 — 원판 Services/Order.luau currentOf·OrderPatrol·sellBonus 그대로 ----------
# 아직 없는 것: 방어 건물 단계(guard 0), 세계 사건 재해 충격.
func order_target(pid: String) -> float:
	var o: Dictionary = data.get("PortOrder", {})
	var region := str(data.get("HarborGrow", {}).get("region", {}).get(pid, ""))
	return PortOrder.target(o, region, pid, 1517.0 + day / 365.0, 0, harbor_level(pid))

func order_current(pid: String) -> float:
	var o: Dictionary = data.get("PortOrder", {})
	var t := order_target(pid)
	if not order.has(pid):
		return t
	var rec: Dictionary = order[pid]
	var step := maxf(0.0, day - float(rec.day)) * float(o.DRIFT_PER_DAY)
	var v := float(rec.v)
	return minf(t, v + step) if v < t else maxf(t, v - step)

func order_sell_bonus(pid: String) -> float:
	return (order_current(pid) - 50.0) * float(data.get("PortOrder", {}).get("SELL_PER_POINT", 0.0))

func order_label(v: float) -> String:
	return L.t("ORDER_LV_%d" % PortOrder.label_idx(data.get("PortOrder", {}), v))

func nation_patrolled(nid: String) -> bool:
	for pid in order:
		if str(port(pid).get("country", "")) == nid and float(order[pid].get("patrolDay", -1)) >= 0:
			return true
	return false

func order_patrol() -> Array:
	var o: Dictionary = data.get("PortOrder", {})
	var rec: Dictionary = order.get(port_id, {})
	var last := int(rec.get("patrolDay", -1000))
	var cd := int(o.PATROL_COOLDOWN)
	if day - last < cd:
		return ["ORDER_COOLDOWN", {"cd": cd, "left": cd - (day - last)}]
	if coins < int(o.PATROL_COST):
		return ["INV_COINS", {}]
	var cur := order_current(port_id)
	if cur >= 100:
		return ["ORDER_MAX", {}]
	coins -= int(o.PATROL_COST)
	var nv := clampf(cur + float(o.PATROL_GAIN), 0.0, 100.0)
	order[port_id] = {"v": nv, "day": day, "patrolDay": day}
	order_patrols += 1
	fame += 1
	save_game()
	var now := order_current(port_id)
	return ["ORDER_DONE", {"from": int(floor(cur)), "to": int(floor(now)), "name": order_label(now)}]


# ---------- 흥정 — 원판 Trade.HaggleStart·HagglePlay·Buy(deal) 그대로 ----------
# 물건마다 항구에서 한 번(다른 항구에 가면 다시), 성공하면 그 물건 '다음 구매 한 번'의 합계가 pct% 싸진다.
# 원판 견적 유효 120초는 고도판에선 '이 항구에 있는 동안'(창을 닫고 다시 와도 유지).
var haggle := {"port": "", "tried": {}, "deal": {}}
var last_haggle_saved := 0

func _haggle_state() -> Dictionary:
	if str(haggle.port) != port_id:
		haggle = {"port": port_id, "tried": {}, "deal": {}}
	return haggle

func haggle_block(gid: String) -> String:
	var h := _haggle_state()
	if not buy_lock(port_id, gid).is_empty():
		return "HAG_LOCKED"
	if not h.deal.is_empty() and str(h.deal.goodId) == gid:
		return "HAG_HAVE_DEAL"
	if h.tried.has(gid):
		return "HAG_TRIED"
	if not h.deal.is_empty():
		return "HAG_OTHER_DEAL"
	return ""

func haggle_start(gid: String) -> bool:
	if haggle_block(gid) != "":
		return false
	_haggle_state().tried[gid] = true
	return true

func haggle_finish(gid: String, pct: int) -> void:
	pct = clampi(pct, 0, 12)
	if pct > 0:
		_haggle_state().deal = {"goodId": gid, "mult": 1.0 - pct / 100.0, "pct": pct}
		saga.tour["haggle"] = true

func haggle_deal_pct(gid: String) -> int:
	var h := _haggle_state()
	return int(h.deal.get("pct", 0)) if not h.deal.is_empty() and str(h.deal.goodId) == gid else 0

func _apply_haggle_deal(pid: String, gid: String, spent: int, got: int) -> void:
	last_haggle_saved = 0
	if got <= 0 or pid != port_id:
		return
	var h := _haggle_state()
	if h.deal.is_empty() or str(h.deal.goodId) != gid:
		return
	var after := maxi(1, int(floor(spent * float(h.deal.mult))))
	var save := spent - after
	h.deal = {}
	if save <= 0:
		return
	coins += save
	ledger[ledger.size() - 1].p = int(ledger[ledger.size() - 1].p) + save
	var have := int(cargo.get(gid, 0))
	if have > 0:
		basis[gid] = maxf(0.0, (float(basis.get(gid, 0.0)) * have - save) / have)
	last_haggle_saved = save


# ---------- 퀘스트 — 원판 Services/Quest.luau(visible·progressWith·TurnIn·claim·payout) ----------
## 공개 조건. "" = 보임, 아니면 이유 키(원판 visible 과 같은 순서)
func quest_visible(q: Dictionary) -> String:
	var id := str(q.id)
	if quests_done.has(id):
		return "Q_DONE"
	var why := Quests.unported(q)
	if why != "":
		return why
	if q.get("nation") != null and str(q.nation) != nation_id:
		return "Q_NEED_NATION"
	if q.get("starterGiver") != null and q.get("after") == null and not quests_active.has(id) and quests_done.has("pr_%s_4" % nation_id):
		return "Q_DONE"   # 서막을 마친 선장에게 입문 의뢰를 강제하지 않는다
	if q.get("after") != null and not quests_done.has(str(q.after)):
		return "Q_NEED_AFTER"
	if q.get("afterPrologue") == true and not quests_done.has("pr_%s_4" % nation_id):
		return "Q_NEED_PROLOGUE"
	if q.get("afterAny") is Array and not (q.afterAny as Array).any(func(x): return quests_done.has(str(x))):
		return "Q_NEED_AFTER_ANY"
	if q.get("needChoice") != null and not Saga.choice_met(str(q.needChoice)):
		return "Q_NEED_CHOICE"
	var active := quests_active.has(id)
	var here: bool = q.get("portId") == null or str(q.portId) == port_id
	if q.get("portRequest") == true and not active and not here:
		return "Q_NEED_PORT"
	if q.get("exploreSite") != null and q.get("chapter") == null and not here:
		return "Q_NEED_PORT"
	if not active and q.get("storyAfter") != null and not quests_done.has(str(q.storyAfter)):
		return "Q_NEED_AFTER"
	if not active and q.get("discoveryClue") is Dictionary:
		var clue: Dictionary = q.discoveryClue
		if not discovered.has(str(clue.cardId)):
			return "Q_NEED_CLUE"
		var from := str(card_origins.get(str(clue.cardId), {}).get("siteId", ""))
		if from != "" and from != str(clue.get("siteId", "")):
			return "Q_NEED_CLUE"
	if not active and q.get("linked") == true and q.get("exploreSite") != null and q.get("cardId") != null and not discovered.has(str(q.cardId)):
		if not card_block(str(q.cardId)).is_empty():
			return "Q_NEED_CLUE"
	if q.get("needNewWorld") == true and not Quests.new_world.keys().any(func(p): return visited.has(p)):
		return "Q_NEED_NEWWORLD"
	if q.get("companionId") != null and Saga.affinity(str(q.companionId)) < int(q.get("minAffinity", 0) if q.get("minAffinity") != null else 0):
		return "Q_NEED_BOND"
	# 나라의 서막은 빚 30일을 마친 뒤에 열린다(갚았거나 기한이 지남). 드라마 없는 옛 저장은 그대로.
	var dr: Dictionary = saga.drama
	if q.get("strand") == "main" and q.get("nation") != null and q.get("after") == null and not dr.is_empty() and not dr.paid and day <= int(dr.deadline):
		return "Q_NEED_DEBT"
	return ""

## 원판 progressWith/progressAny
func quest_progress(q: Dictionary) -> int:
	var a: Dictionary = quests_active.get(str(q.id), {})
	var k := str(q.kind)
	if a.is_empty() and Quests.ACTION.has(k):
		return 0
	if q.get("join") == true and q.get("exploreSite") != null:
		return 1 if _found_at(q) else 0
	if Quests.LIFE.has(k):
		return maxi(0, Life.count(k, str(q.goodId) if q.get("goodId") != null else "") - int(a.get("baseLife", 0)))
	if k.begins_with("starter_"):
		return _starter_progress(k, q)
	match k:
		"home", "home_facility", "home_decor":
			# 소유한 집만 집계한다. 이전 저장의 시설과 진열품도 인정한다.
			var total := 0
			for pid in Homes.all():
				if not Homes.owned(str(pid)): continue
				var house := Homes.here(str(pid))
				if k == "home":
					total += 1
				elif k == "home_decor":
					total += house.get("decor", []).size()
				else:
					for level in house.get("facilities", {}).values():
						total += int(level)
			return total
		"deliver":
			return int(a.get("delivered", 0))
		"win":
			return battles_won - int(a.get("baseWins", battles_won))
		"visit":
			return visited.size()
		"order_patrol":
			return order_patrols
		"discover":
			return discovered.size()
		"discover_card":
			if q.get("portId") != null and (q.get("chapter") != null or q.get("exploreSite") != null) and str(q.portId) != port_id:
				return 0
			if q.get("exploreSite") != null and q.get("linked") == true and not _found_at(q):
				return 0
			return 1 if q.get("cardId") != null and discovered.has(str(q.cardId)) else 0
		"field":
			var c := 0
			for id in discovered:
				if str(card_def(str(id)).get("field", "")) == str(q.get("fieldId", "")):
					c += 1
			return c
		"quests_done":
			return (q.questIds as Array).filter(func(x): return quests_done.has(str(x))).size() if q.get("questIds") is Array else 0
		"choice":
			return 1 if saga.choices.has(Quests.choice_key(q)) else 0
		"history":
			return saga.history.seen.size()
		"people":
			return Saga.people_known(str(q.get("cat", "")) if q.get("cat") != null else "").size()
		"people_talk":
			return saga.people_talked.size()
		"war_clear", "duel_leader":
			return Wars.progress(q)
		"understand_card":
			return 1 if reported.get(str(q.get("cardId", ""))) == true else 0
		"understand":
			var n := 0
			for id in reported:
				var nd := Knowledge.node(str(id))
				if not nd.is_empty() and (q.get("disc") == null or str(nd.disc) == str(q.disc)):
					n += 1
			return n
	return 0

## 입문 의뢰(원판 starter_*): 지금 상태로 판정
func _starter_progress(k: String, q: Dictionary) -> int:
	match k:
		"starter_crew": return saga.companions.size()
		"starter_pet": return 0 if saga.get("pet", {}).is_empty() else 1
		"starter_home":
			var dr: Dictionary = saga.drama
			return 1 if port_id == start_port(nation_id) and (dr.is_empty() or bool(dr.get("paid", false))) else 0
		"starter_station": return 1 if saga.tour.get("seat") == true and not saga.stations.is_empty() else 0
		"starter_support": return 1 if saga.stations.keys().any(func(st): return str(Saga.data().seat.get(str(saga.stations[st]), "")) == str(st)) else 0
		"starter_cargo": return cargo_used()
		"starter_profit": return maxi(0, total_profit())
		"starter_repair": return 1 if hull >= int(ship_def().get("hull", 100)) else 0
		"starter_supply": return supplies
		"starter_explore": return int(saga.explored)
		"starter_fame": return fame
		"starter_title": return title
		"starter_event": return 1 if saga.tour.get("haggle") == true else 0
		"starter_gear": return 1 if load("res://scripts/personal_equipment.gd").equipped_gear_count() > 0 else 0
	return 0

func _found_at(q: Dictionary) -> bool:
	var o: Dictionary = card_origins.get(str(q.get("cardId", "")), {})
	return discovered.has(str(q.get("cardId", ""))) and str(o.get("siteId", "")) == str(q.exploreSite) and str(o.get("portId", "")) == str(q.get("portId", ""))

## 이야기 갈래 고르기(원판 StoryKit.choose): 한 번 고르면 바꿀 수 없다
func quest_choose(qid: String, i: int) -> Array:
	var q := Quests.by_id(qid)
	if q.is_empty() or str(q.kind) != "choice" or quest_visible(q) != "" or saga.choices.has(Quests.choice_key(q)) or i < 0 or i >= (q.choices as Array).size() or saga.choices.size() >= 64:
		return ["Q_CANT", {}]
	if q.get("portId") != null and str(q.portId) != port_id:
		return ["Q_NEED_PORT", {"port": port_name(str(q.portId))}]
	saga.choices[Quests.choice_key(q)] = str(q.choices[i].value)
	save_game()
	return ["Q_CHOSEN", {"text": str(q.choices[i].get("result", q.choices[i].label))}]

## 보이는 퀘스트 목록(완료 제외): [{q, prog, ready, here}]
func quest_board() -> Array:
	var out: Array = []
	for q in Quests.all():
		if quest_visible(q) != "":
			continue
		var prog := quest_progress(q)
		var here: bool = q.get("portId") == null or str(q.portId) == port_id
		out.append({"q": q, "prog": prog, "ready": prog >= int(q.amount), "here": here, "active": quests_active.has(str(q.id))})
	return out

## 원판 acceptRecord(baseWins = 지금 승리 수)
func _quest_accept(q: Dictionary) -> Dictionary:
	var a := {"delivered": 0, "baseWins": battles_won, "baseLife": Life.count(str(q.kind), str(q.get("goodId", "")) if q.get("goodId") != null else "")}
	quests_active[str(q.id)] = a
	return a

## 해전 의뢰 시작(원판: 사냥(hunt) 행동으로 시작 — 고도판엔 사냥 메뉴가 없어 의뢰판에서 같은 기록을 만든다)
func quest_start(qid: String) -> Array:
	var q := Quests.by_id(qid)
	if q.is_empty() or (str(q.kind) != "win" and not Quests.LIFE.has(str(q.kind))) or quest_visible(q) != "":
		return ["Q_CANT", {}]
	if q.get("portId") != null and str(q.portId) != port_id:
		return ["Q_NEED_PORT", {"port": port_name(str(q.portId))}]
	if not quests_active.has(qid):
		_quest_accept(q)
		save_game()
	return ["Q_STARTED", {"name": str(q.name)}]

## 원판 TurnIn(delivery): 지정 항구에서 가진 만큼(남은 수까지) 납품
func quest_turn_in(qid: String) -> Array:
	var q := Quests.by_id(qid)
	if q.is_empty() or quests_done.has(qid):
		return ["Q_CANT", {}]
	if q.get("portId") != null and str(q.portId) != port_id:
		return ["Q_NEED_PORT", {"port": port_name(str(q.portId))}]
	if str(q.kind) != "deliver" or quest_visible(q) != "":
		return ["Q_CANT", {}]
	var a: Dictionary = quests_active.get(qid, {})
	var gid := str(q.goodId)
	var amount := mini(int(q.amount) - int(a.get("delivered", 0)), int(cargo.get(gid, 0)))
	if amount <= 0:
		return ["Q_NO_GOODS", {}]
	if a.is_empty():
		a = _quest_accept(q)
	var left := int(cargo.get(gid, 0)) - amount
	if left > 0:
		cargo[gid] = left
	else:
		cargo.erase(gid)
		basis.erase(gid)
	a.delivered = int(a.delivered) + amount
	save_game()
	return ["Q_DELIVERED", {"good": good_name(gid), "n": amount, "have": int(a.delivered), "need": int(q.amount)}]

## 원판 claim + payout: 돈·명성·경력 경험치·길드 허가증. 고도판에 없는 보상(도감 카드·유물)은 원판도 그 시스템이 없으면 지급 0.
func quest_claim(qid: String) -> Array:
	var q := Quests.by_id(qid)
	if q.is_empty() or quests_done.has(qid):
		return ["Q_CANT", {}]
	if quest_visible(q) != "":
		return ["Q_CANT", {}]
	if q.get("portId") != null and str(q.portId) != port_id and (str(q.kind) == "deliver" or q.get("exploreSite") != null):
		return ["Q_NEED_PORT", {"port": port_name(str(q.portId))}]
	if quest_progress(q) < int(q.amount):
		return ["Q_NOT_YET", {}]
	quests_active.erase(qid)
	quests_done[qid] = true
	if str(q.kind) == "starter_home": Homes.reclaim_family(start_port(nation_id))
	coins += int(q.rewardCoins)
	fame += int(q.rewardFame)
	var msgs: Array = [["Q_DONE_MSG", {"name": str(q.name), "coins": int(q.rewardCoins), "fame": int(q.rewardFame)}]]
	if q.get("rewardCareer") != null and int(q.get("rewardXp", 0)) > 0:
		_xp_msgs(msgs, str(q.rewardCareer), int(q.rewardXp))
	if q.get("rewardPermit") != null:
		var pid := str(q.rewardPermit)
		permits[pid] = true
		msgs.append(["Q_PERMIT", {"port": port_name(pid)}])
	if q.get("rewardCardId") != null:
		grant_card(str(q.rewardCardId), "quest", msgs, "", str(q.name))
	if q.get("rewardGearId") != null:
		var gear_msg: Array = load("res://scripts/personal_equipment.gd").reward(qid, str(q.rewardGearId))
		if not gear_msg.is_empty(): msgs.append(gear_msg)
	if q.get("result") != null:
		msgs.append(["Q_RESULT", {"text": str(q.result)}])
	save_game()
	return msgs


## 1517년 고향 진열대에 더 올리는 물건. 누에바에스파냐는 베라크루스(1519년)가 아직 없어 하바나에서 떠나는데,
## 서막 첫 의뢰의 카카오를 허가 없이 살 곳이 하나도 없었다. 유카탄에서 건너온 카카오를 하바나에 둔다.
const ERA_SHELF := {"new_spain": ["havana", "cocoa"]}
func _era_shelf() -> void:
	for nid in ERA_SHELF:
		var p: Array = data.get("Ports", {}).get(ERA_SHELF[nid][0], {}).get("produces", [])
		p.erase(ERA_SHELF[nid][1])
		if nid == nation_id: p.append(ERA_SHELF[nid][1])

## 원판 PortEras.startPortFor(nation, 1517)
func start_port(nid: String) -> String:
	var f := FileAccess.open("res://data/port_eras_1517.json", FileAccess.READ)
	if f:
		var d: Dictionary = JSON.parse_string(f.get_as_text())
		var e: Dictionary = d.get("nationStartsAt1517", {}).get(nid, {})
		if e.has("effectivePort") and data.get("Ports", {}).has(str(e.effectivePort)):
			return str(e.effectivePort)
	var sp := str(data.get("Nations", {}).get(nid, {}).get("startPort", "lisbon"))
	return sp if data.get("Ports", {}).has(sp) else "lisbon"


# ---------- 지식 보고 — 원판 Knowledge.ReportKnowledge(항구 서재 일반 보고 port_report) ----------
func has_scholar(pid: String) -> bool:
	var lv = Knowledge.data().get("scholar", {}).get(pid)
	return lv != null and harbor_level(pid) >= int(lv)

## 지금 배우면 바로 이해할 수 있는 지식과 그 자리(가까운 차례). 학문은 차례로 열리므로 아무 데나 뒤지면 헛걸음이 된다.
func study_targets(limit := 3, discipline := "") -> Array:
	var out: Array = []
	for s in Explore.data().sites:
		if int(s.minLevel) > int(careers.adventure.level) + (1 if discipline == "" else 0) or not Saga.is_open(str(s.port), year()) or s.get("farm") == true:
			continue
		if s.get("fromYear") != null and year() < int(s.fromYear):
			continue
		for id in s.pool:
			var n := Knowledge.node(str(id))
			if n.is_empty() or (discipline != "" and str(n.disc) != discipline) or discovered.has(str(id)) or not card_block(str(id)).is_empty() or not Knowledge.discipline_open(reported, str(n.disc)):
				continue
			if not (n.needs as Array).all(func(x): return reported.get(str(x)) == true):
				continue
			var a := port(port_id)
			var b := port(str(s.port))
			out.append({"site": s, "card": str(id), "km": 0.0 if str(s.port) == port_id else Voyage.distance_km(float(a.lat), float(a.lon), float(b.lat), float(b.lon))})
			break
	out.sort_custom(func(x, y): return x.km < y.km)
	return out.slice(0, limit)

func knowledge_ready() -> Array:
	var out: Array = []
	for id in discovered:
		if Knowledge.status(reported, discovered, str(id)) == "ready":
			out.append(str(id))
	return out

## 원판: 새로 이해한 지식 덕에 다음 지식도 이어서 보고(반복). 노드마다 명성 = 등급표, 돈 = 명성×8. 시대가 바뀌면 시대 보상.
## 원판 Pace(역사 앞당김)·Econ.teach(항구 기술)·Perk 호감도는 고도판에 그 시스템이 없어 0.
func report_knowledge() -> Array:
	if not has_scholar(port_id):
		return [["KN_NO_SCHOLAR", {}]]
	var kd := Knowledge.data()
	var fame_t: Dictionary = kd.get("fame", {})
	var msgs: Array = []
	var tf := 0
	var tc := 0
	for _i in kd.nodes.size():
		var progressed := false
		for n in kd.nodes:
			var id := str(n.id)
			if reported.get(id) != true and Knowledge.status(reported, discovered, id) == "ready":
				reported[id] = true
				progressed = true
				var f := int(fame_t.get(str(kd.get("rarity", {}).get(id, "Common")), 3))
				fame += f
				coins += f * 8
				tf += f
				tc += f * 8
				Saga.add_affinity(1, msgs)
				msgs.append(["KN_REPORTED", {"name": card_name(id), "fx": str(n.fx) if n.get("fx") != null else ""}])
				if _complete_research_trial(id): msgs.append(["CR_TRIAL_RESEARCH_COMPLETE", {"name": card_name(id)}])
		if not progressed:
			break
	if msgs.is_empty():
		for id in discovered:
			if Knowledge.status(reported, discovered, str(id)) == "blocked":
				var miss: Array = (Knowledge.node(str(id)).needs as Array).filter(func(x): return reported.get(str(x)) != true).map(func(x): return card_name(str(x)))
				return [["KN_BLOCKED", {"name": card_name(str(id)), "need": ", ".join(miss)}]]
			if Knowledge.status(reported, discovered, str(id)) == "closed":
				return [["KN_CLOSED", {"name": card_name(str(id))}]]
		return [["KN_NONE", {}]]
	msgs.push_front(["KN_HEAD", {}])
	msgs.append(["KN_REWARD", {"fame": tf, "coins": tc}])
	var idx := Knowledge.era_index(reported)
	while era < idx:
		era += 1
		var e: Dictionary = kd.eras[era - 1]
		var r := int(e.reward)
		coins += 600 * r * r
		fame += 30 * r
		msgs.append(["KN_ERA", {"name": str(e.name), "story": str(e.story), "fame": 30 * r, "coins": 600 * r * r}])
	save_game()
	return msgs


static func _is_test_run() -> bool:
	for a in OS.get_cmdline_user_args():
		if a == "--test-events" or a == "--playtest" or a.begins_with("--shot") or a.begins_with("--gallery"):
			return true
	return false
