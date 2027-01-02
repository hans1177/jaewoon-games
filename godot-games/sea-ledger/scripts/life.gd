extends RefCounted
## 생활 엔진 — 조업(LifeFish·DeckFishing) · 사냥(LifeHunt·LandHuntShoot) · 요리 개발(RecipeLab·RecipeDevelop) · 공방(WorkshopOperator·WorkshopCatalog) · 농사(FarmOperations·FarmCultivationPrograms).
## 값·조건은 원판에서 뽑은 data/life.json 그대로. 상태는 GameState.saga.life_* 에 저장. 화면(미니게임)은 결과만 보고하고, 보상 계산은 여기서만 한다.

const Knowledge = preload("res://scripts/knowledge.gd")
const CraftSpecialty = preload("res://scripts/craft_specialty.gd")
const FishKnowledge = preload("res://scripts/fish_knowledge.gd")
const HuntFlight = preload("res://scripts/hunt_bird_flight.gd")
const KINDS := ["hunt", "catch", "harvest", "craft", "cook"]
static var _d: Dictionary = {}


static func data() -> Dictionary:
	if _d.is_empty():
		var f := FileAccess.open("res://data/life.json", FileAccess.READ)
		_d = JSON.parse_string(f.get_as_text()) if f else {}
	return _d

static func here() -> Dictionary:
	return data().ports.get(GameState.port_id, {})

static func log_() -> Dictionary:
	return GameState.saga.life

## 직접 한 생활 활동만 센다(산 물건은 안 센다) — 원판 LifeLog.record
static func record(kind: String, good: String, n: int) -> void:
	if n <= 0:
		return
	var row: Dictionary = log_().get(kind, {})
	row[good] = int(row.get(good, 0)) + n
	row["*"] = int(row.get("*", 0)) + n
	log_()[kind] = row

static func count(kind: String, good := "") -> int:
	return int(log_().get(kind, {}).get(good if good != "" else "*", 0))

## 숙련: 견습·숙련·장인·명장
static func rank(kind: String) -> Dictionary:
	var n := count(kind)
	var at := 0
	for i in data().ranks.size():
		if n >= int(data().ranks[i].need):
			at = i
	return {"i": at, "n": n, "next": int(data().ranks[at + 1].need) if at + 1 < data().ranks.size() else 0}

## 화물에 싣기(빈칸만큼). total = 들인 값 합계 → 평균 원가에 반영. 못 실은 수를 돌려준다.
static func put(good: String, n: int, total := 0.0) -> int:
	var k := mini(n, maxi(0, GameState.cargo_cap() - GameState.cargo_used()))
	if k > 0 and GameState.data.Goods.has(good):
		var old := int(GameState.cargo.get(good, 0))
		GameState.basis[good] = (float(GameState.basis.get(good, 0.0)) * old + total) / float(old + k)
		GameState.cargo[good] = old + k
	return n - k

static func take(good: String, n: int) -> void:
	var left := int(GameState.cargo.get(good, 0)) - n
	if left > 0:
		GameState.cargo[good] = left
	else:
		GameState.cargo.erase(good)
		GameState.basis.erase(good)

static func _day_use(kind: String, limit: int) -> bool:
	var r: Array = GameState.saga.life_day.get(kind, [-1, 0])
	if int(r[0]) != GameState.day:
		r = [GameState.day, 0]
	if int(r[1]) >= limit:
		return false
	r[1] = int(r[1]) + 1
	GameState.saga.life_day[kind] = r
	return true

static func left_today(kind: String) -> int:
	var lim := int(data().fish.per_day if kind == "catch" else data().hunt.per_day)
	var r: Array = GameState.saga.life_day.get(kind, [-1, 0])
	return lim - (int(r[1]) if int(r[0]) == GameState.day else 0)


# ---------- 조업 ----------
static func schools(seed_n: int) -> Array:
	var x := seed_n % 2147483647
	var out: Array = []
	for i in 6:
		x = (x * 48271) % 2147483647
		out.append(2 + (x % 3))
	return out

# A bounded coastal observation on original, exact oyster-bearing sites.
# Shellfish cargo is not in the existing Goods table; never substitute fish.
const TIDAL_OYSTER_SITES := {"rouen":"dunkirk_flats", "rotterdam":"rotterdam_dike"}
const TIDAL_CARD := "zoo_oyster"
const TIDAL_CYCLE := 44.0
const TIDAL_LOW := 16.0
const TIDAL_SEARCH := 2.6

const TIDAL_WORDS := {
	"title":["갯벌 관찰", "Tidal-flat survey", "干潟の観察", "潮滩观察"],
	"intro":["썰물에 굴의 흔적을 조사합니다.", "Observe oyster traces at low tide.", "干潮時にカキの痕跡を調べる。", "在游戏退潮阶段调查牡蛎。"],
	"done":["기록 완료", "Recorded", "記録済み", "已记录"],
	"low":["썰물", "Low tide", "干潮", "低潮"],
	"rising":["밀물 시작", "Rising tide", "上げ潮", "涨潮"],
	"high":["밀물", "High tide", "満潮", "高潮"],
	"falling":["썰물 진행", "Falling tide", "下げ潮", "退潮"],
	"near":["조사 지점으로 이동", "Approach shore", "観察地点へ移動", "前往观察点"],
	"search":["굴 조사", "Observe oyster", "カキを観察", "观察牡蛎"],
	"wait":["다음 썰물 대기", "Wait for low tide", "干潮を待つ", "等待低潮"],
}
static func tidal_word(key: String) -> String:
	var at := ["ko", "en", "ja", "zh_CN"].find(L.lang)
	return str(TIDAL_WORDS.get(key, [key,key,key,key])[at if at >= 0 else 1])

static func tidal_site() -> Dictionary:
	var id := str(TIDAL_OYSTER_SITES.get(GameState.port_id, ""))
	if id == "": return {}
	for site in preload("res://scripts/explore.gd").at(GameState.port_id):
		if str(site.id) == id and (site.pool as Array).has(TIDAL_CARD): return site
	return {}

static func tidal_available() -> bool:
	var site := tidal_site()
	return not site.is_empty() and left_today("catch") > 0 and GameState.site_block(site).is_empty() and GameState.explore_left(site).has(TIDAL_CARD)

static func tidal_start() -> Dictionary:
	if not tidal_available(): return {}
	var site := tidal_site()
	var left: Array = GameState.explore_left(site)
	var pick := (float(left.find(TIDAL_CARD)) + 0.5) / float(left.size())
	# Keep original site, trial witness, prerequisites and selected candidate.
	var run: Dictionary = GameState.explore_begin(site, func(): return pick)
	if run.is_empty() or run.card != TIDAL_CARD or not _day_use("catch", int(data().fish.per_day)): return {}
	run["tidal_oyster"] = true
	run["tidal_depart_day"] = GameState.day
	GameState.save_game()
	return run

static func tidal_phase(elapsed: float) -> Dictionary:
	var t := fposmod(maxf(elapsed, 0.0), TIDAL_CYCLE)
	var height := 0.0
	var key := "low"
	if t >= 36.0:
		height = 1.0 - smoothstep(36.0, TIDAL_CYCLE, t)
		key = "falling"
	elif t >= 24.0:
		height = 1.0
		key = "high"
	elif t >= TIDAL_LOW:
		height = smoothstep(TIDAL_LOW, 24.0, t)
		key = "rising"
	return {"key":key, "height":height, "can_search":t + TIDAL_SEARCH <= TIDAL_LOW, "wait":maxf(0.0, TIDAL_LOW-t) if key == "low" else TIDAL_CYCLE-t}

static func tidal_finish(run: Dictionary, started: float, elapsed: float, rng: Callable) -> Dictionary:
	var site := tidal_site()
	if run.get("tidal_oyster") != true or run.get("tidal_settled") == true or site.is_empty() or run.get("site") != site or run.get("card") != TIDAL_CARD or int(run.get("tidal_depart_day", -1)) != GameState.day:
		return {}
	if not tidal_phase(started).can_search or elapsed < started + TIDAL_SEARCH - 0.07 or elapsed > started + TIDAL_SEARCH + 1.0 or float(tidal_phase(elapsed).height) > 0.01: return {}
	run["tidal_settled"] = true
	return GameState.explore_finish(run, rng)


static func fish_start(seed_n: int) -> Dictionary:
	if not _day_use("catch", int(data().fish.per_day)):
		return {}
	var witness: Dictionary = GameState.livelihood_trial_witness()
	GameState.save_game()
	var run := {"seed": seed_n, "schools": schools(seed_n), "sea": here().sea, "kinds": (here().kinds as Array).duplicate(), "port": GameState.port_id, "duration": float(data().fish.duration)}
	if not witness.is_empty(): run["livelihood_witness"] = witness
	return run

## hauls = [{i: 무리 번호(0부터), q: 1.0|0.5}], elapsed = 실제 걸린 초
static func fish_finish(run: Dictionary, hauls: Array, elapsed: float) -> Dictionary:
	var used := {}
	var accepted: Array = []
	var fish := 0
	var n := 0
	var cap := int(floor(maxf(0.0, elapsed) / float(data().fish.min)))
	for h in hauls:
		if n >= cap:
			break
		var i := int(h.i)
		if i < 0 or i >= run.schools.size() or used.has(i):
			continue
		used[i] = true
		n += 1
		var count_ := maxi(1, int(floor(int(run.schools[i]) * (1.0 if float(h.q) >= 1.0 else 0.5) + 0.5)))
		fish += count_
		# Preserve the old settlement math for all callers. Only its two real haul qualities support scientific evidence.
		accepted.append({"i": i, "count": count_, "eligible": float(h.q) in [1.0, 0.5]})
	var before := GameState.cargo.duplicate()
	var lost := put("fish", fish) if fish > 0 else 0
	var g: Variant = here().get("good")
	if g != null and n >= 3 and int(run.seed) % 100 < int(here().chance) * 2:
		lost += put(str(g), 1)
	var study := {}
	# The observation is attached to this real session and this port, not the port roster alone.
	if run.get("fish_study_settled", false) != true and run.get("lesson", false) != true and str(run.get("port", "")) == GameState.port_id and run.get("kinds") == here().kinds and run.get("sea") == here().sea and run.schools == schools(int(run.seed)):
		run["fish_study_settled"] = true
		var loaded := maxi(0, int(GameState.cargo.get("fish", 0)) - int(before.get("fish", 0)))
		study = FishKnowledge.register(accepted, loaded, run.kinds, here())
		GameState._complete_livelihood_fishing(run, accepted, loaded)
	var out := _done("catch", before, n, lost)
	# Read-only receipt for the UI: exact accepted quota and species order.
	# Existing cargo, science, rewards and settlement arithmetic are unchanged.
	out["fish_hauls"] = accepted
	if not study.is_empty(): out["fish_study"] = study
	return out

## 화물이 는 만큼만 생활 기록에 남긴다(원판 recordCargoGain)
static func _done(kind: String, before: Dictionary, n: int, lost: int) -> Dictionary:
	var got := {}
	for id in GameState.cargo:
		var gain := int(GameState.cargo[id]) - int(before.get(id, 0))
		if gain > 0:
			record(kind, str(id), gain)
			got[id] = gain
	GameState.save_game()
	return {"n": n, "goods": got, "lost": lost}


# ---------- 사냥 ----------
static func spawns(seed_n: int, common: Array, rare: Array) -> Array:
	var x := [seed_n % 2147483647]
	var next := func(n: int) -> int:
		x[0] = (int(x[0]) * 48271) % 2147483647
		return int(x[0]) % n
	var out: Array = []
	for i in 5:
		out.append(common[next.call(common.size())])
	if rare.size() > 0 and int(next.call(10)) + 1 <= 4:
		out.append(rare[next.call(rare.size())])
	else:
		out.append(common[next.call(common.size())])
	return out

## 조우 목록의 종/수/희귀 확률은 그대로 두고, 처음 세 마리에서 같은 종 반복을 줄인다.
## 기존 지역표의 늑대·곰만 제한된 본토 항구에서 먼저 보이게 한다.
## 섬/대양권처럼 원판 서식지가 의심되는 곳은 기존 희귀 조우 순서 그대로(새 종 추가 없음).
const HUNT_RARE_EARLY := {
	"wolf": ["lisbon", "porto", "seville", "cadiz", "rouen", "bordeaux", "marseille", "la_rochelle", "bergen", "stockholm", "helsinki", "oslo", "gothenburg", "gdansk", "tallinn", "riga", "koenigsberg", "st_petersburg", "quebec", "boston", "philadelphia", "new_york", "vancouver"],
	"bear": ["gothenburg", "quebec", "boston", "philadelphia", "new_york", "vancouver", "incheon", "ningbo"]
}
static func hunt_first_wave(rolled: Array, rare: Array, port_id: String, flying_common: Array = [], seed_n := 0) -> Array:
	var out := rolled.duplicate()
	var rare_slot := out.size() - 1 if not out.is_empty() and rare.has(out[-1]) else -1
	if rare_slot >= 3 and HUNT_RARE_EARLY.get(str(out[-1]), []).has(port_id):
		var q = out[2]
		out[2] = out[-1]
		out[-1] = q
		rare_slot = 2
	var seen := {}
	for i in mini(3, out.size()):
		if i != rare_slot and seen.has(out[i]):
			for j in range(i + 1, out.size()):
				if j == rare_slot or seen.has(out[j]): continue
				var q = out[i]
				out[i] = out[j]
				out[j] = q
				break
		seen[out[i]] = true
	return HuntFlight.first_wave(out, flying_common, rare_slot, seed_n)

## 모델이 있는 짐승만 나온다(assets/beasts = 원화로 만든 네발짐승, assets/animals = 그 밖). 하나도 없으면 사냥은 닫힌다.
static func has_beast(id: String) -> bool:
	return not HuntFlight.model_path(id).is_empty() or ResourceLoader.exists("res://assets/beasts/%s.glb" % id)

static func hunt_open() -> bool:
	return here().common.any(has_beast)

static func hunt_start(seed_n: int) -> Dictionary:
	if not hunt_open():
		return {}
	if not _day_use("hunt", int(data().hunt.per_day)):
		return {}
	GameState.save_game()
	var rare: Array = here().rare.filter(has_beast)
	var common: Array = here().common.filter(has_beast)
	var flying_common := common.filter(HuntFlight.has_live_flight)
	return {"ground": here().ground, "spawns": hunt_first_wave(spawns(seed_n, common, rare), rare, GameState.port_id, flying_common, seed_n), "duration": float(data().hunt.duration)}

## kills = [{i, head}]
static func hunt_finish(run: Dictionary, kills: Array, elapsed: float) -> Dictionary:
	var used := {}
	var ok: Array = []
	var cap := int(floor(maxf(0.0, elapsed) / float(data().hunt.min)))
	for k in kills:
		if ok.size() >= cap:
			break
		var i := int(k.i)
		if i >= 0 and i < run.spawns.size() and not used.has(i):
			used[i] = true
			ok.append([str(run.spawns[i]), k.get("head") == true])
	var goods := {}
	var food := 0
	for k in ok:
		var sp: Dictionary = data().species[k[0]]
		var loot: Dictionary = sp.loot if sp.loot is Dictionary else {}
		for g in loot:
			goods[g] = int(goods.get(g, 0)) + int(loot[g]) + (1 if k[1] else 0)
		food += int(sp.food)
		GameState.saga.hunted[k[0]] = int(GameState.saga.hunted.get(k[0], 0)) + 1
	var before := GameState.cargo.duplicate()
	var lost := 0
	for g in goods:
		lost += put(str(g), int(goods[g]))
	GameState.supplies = mini(GameState.MAX_SUPPLIES, GameState.supplies + food)
	if ok.size() > 0 and GameState.cargo == before:
		record("hunt", "game", ok.size())
	var r := _done("hunt", before, ok.size(), lost)
	r["food"] = food
	return r


# ---------- 요리 개발 ----------
static func tags(id: String) -> Array:
	return data().tags.get(id, data().meats.get(id, []))

static func ing_name(id: String) -> String:
	if id.begins_with("game:"):
		return str(data().species.get(id.substr(5), {}).get("name", id)) + "고기"
	return GameState.good_name(id)

static func recipe_key(ings: Array, method: String) -> String:
	var c := ings.duplicate()
	c.sort()
	return "+".join(c) + "|" + method

static func evaluate(ings: Array, method: String) -> Array:
	var n := {}
	var solid := false
	for id in ings:
		var tg := tags(str(id))
		if tg.is_empty():
			return [false, "unknown"]
		for t in tg:
			n[t] = int(n.get(t, 0)) + 1
			if t != "dairy" and t != "sour":
				solid = true
	var c := func(t: String) -> int: return int(n.get(t, 0))
	if c.call("dairy") > 0 and c.call("sour") > 0: return [false, "clash"]
	if c.call("salty") >= 3 or c.call("spicy") >= 3 or c.call("bitter") >= 2: return [false, "excess"]
	if (method == "roast" or method == "smoke") and not solid: return [false, "method"]
	if method == "cure" and c.call("salty") == 0: return [false, "method"]
	if method == "ferment" and c.call("meat") > 0 and c.call("salty") == 0: return [false, "method"]
	var score := 0
	for p in [["umami", "salty"], ["fat", "aroma"], ["sweet", "spicy"], ["meat", "fat"], ["starch", "umami"], ["meat", "aroma"], ["meat", "salty"], ["sweet", "sour"], ["starch", "dairy"]]:
		if c.call(p[0]) > 0 and c.call(p[1]) > 0:
			score += 1
	if method in ["smoke", "cure"] and c.call("meat") + c.call("umami") > 0:
		score += 1
	return [true, 3 if score >= 4 else (2 if score >= 2 else 1)]

static func method_def(id: String) -> Dictionary:
	for m in data().methods:
		if str(m.id) == id:
			return m
	return {}

static func dish_name(ings: Array, method: String, accent: String) -> String:
	for id in ings:
		if str(id).begins_with("game:") and data().special.has(str(id).substr(5)):
			return str(data().special[str(id).substr(5)].name)
	var main := ""
	for id in ings:
		if main == "" and str(id).begins_with("game:"):
			main = str(id)
	if main == "" and ings.has("fish"):
		main = "fish"
	if main == "":
		main = str(ings[0])
	var parts: Array = []
	if accent != "" and accent != main:
		parts.append(ing_name(accent))
	parts.append(ing_name(main))
	parts.append(str(method_def(method).get("noun", "요리")))
	return " ".join(parts)

static func has_ing(id: String) -> bool:
	if tags(id).is_empty():
		return false
	if id.begins_with("game:"):
		return int(GameState.saga.hunted.get(id.substr(5), 0)) > 0
	if int(GameState.cargo.get(id, 0)) >= 1:
		return true
	return KINDS.any(func(k): return count(k, id) > 0)

## 쓸 수 있는 뼈대: 배운 기본 조리법 + 내 요리책
static func bases() -> Array:
	var out: Array = []
	for b in data().bases:
		if b.get("starter") == true or GameState.discovered.has("recipe_tavern_" + str(b.port)):
			out.append({"key": "base:" + str(b.port), "name": str(b.name), "ings": b.ings, "method": str(b.method), "stars": 0})
	for r in GameState.saga.recipes:
		out.append(r)
	return out

static func pantry() -> Array:
	var out: Array = []
	for id in data().tags:
		if has_ing(str(id)): out.append(str(id))
	for id in data().meats:
		if has_ing(str(id)): out.append(str(id))
	return out

## op: swap(slot, ing) · add(ing) · method(ing=조리법). 재료는 줄지 않는다(원판: 경제 불변). 집 부엌이 없어 재료 4개·끓이기/굽기까지.
static func develop(base_key: String, op: String, slot: int, what: String) -> Dictionary:
	var base := {}
	for b in bases():
		if str(b.key) == base_key:
			base = b
	if base.is_empty():
		return {"ok": false, "why": "CK_BASE"}
	var ings: Array = (base.ings as Array).duplicate()
	var method := str(base.method)
	var accent := ""
	match op:
		"swap":
			if slot < 0 or slot >= ings.size() or ings.has(what): return {"ok": false, "why": "CK_SAME"}
			ings[slot] = what
			accent = what
		"add":
			if ings.has(what): return {"ok": false, "why": "CK_SAME"}
			ings.append(what)
			accent = what
		"method":
			if what == method or method_def(what).is_empty(): return {"ok": false, "why": "CK_SAME"}
			method = what
	if ings.size() > 4: return {"ok": false, "why": "CK_MAX"}
	if int(method_def(method).kitchen) > 0: return {"ok": false, "why": "CK_KITCHEN"}
	if accent != "" and not has_ing(accent): return {"ok": false, "why": "CK_HAVE"}
	var key := recipe_key(ings, method)
	if (GameState.saga.recipes as Array).any(func(r): return str(r.key) == key): return {"ok": false, "why": "CK_KNOWN"}
	var ev := evaluate(ings, method)
	if not ev[0]:
		return {"ok": false, "why": "CK_FAIL_" + str(ev[1]).to_upper(), "failed": true}
	if GameState.saga.recipes.size() >= 300: return {"ok": false, "why": "CK_MAX"}
	var legend := {}
	for l in data().legends:
		if recipe_key(l.ings, str(l.method)) == key:
			legend = l
	var want: Array = data().palate.get(str(here().get("culture", "")), [])
	var have := {}
	for id in ings:
		for t in tags(str(id)): have[t] = true
	var local: bool = want.size() == 2 and have.has(want[0]) and have.has(want[1])
	var stars := mini(3, int(ev[1]) + (1 if local else 0) + (0 if legend.is_empty() else 1))
	var name := str(legend.name) if not legend.is_empty() else dish_name(ings, method, accent)
	GameState.saga.recipes.append({"key": key, "name": name, "ings": ings, "method": method, "stars": stars, "port": GameState.port_id, "day": GameState.day})
	GameState._complete_livelihood_recipe(GameState.saga.recipes.back())
	record("cook", "dish", 1)
	GameState.save_game()
	return {"ok": true, "name": name, "stars": stars, "local": local, "legend": not legend.is_empty()}


# ---------- 공방: 런던 양모 연구 → 보고 → 첫 주문 → 견본 직조 → 암스테르담 납품 → 내 공방 ----------
static func shop() -> Dictionary:
	return GameState.saga.workshop

static func shop_slots() -> int:
	var n := 0
	for x in [0, 3, 7, 12, 20]:
		if int(shop().get("xp", 0)) >= x: n += 1
	return n

## 지금 할 공방 일 하나 {key, port, ok, why} (정식 허가 뒤에는 빈 값)
static func _shop_legacy_step() -> Dictionary:
	var s := shop()
	var st := str(s.get("stage", ""))
	if st == "licensed":
		return {}
	var port := "amsterdam" if st == "packed" else "london"
	var here_: bool = GameState.port_id == port
	var key: String = {"": "WS_STUDY", "studied": "WS_REPORT", "reported": "WS_ORDER", "order": "WS_WEAVE", "packed": "WS_DELIVER"}[st]
	var ok: bool = here_ and (st != "order" or int(GameState.cargo.get("wool", 0)) >= 4) and (st in ["order", "packed", "reported"] or GameState.has_scholar(port))
	return {"key": key, "port": port, "ok": ok}

static func _shop_legacy_go() -> Array:
	var step := _shop_legacy_step()
	if step.is_empty() or not step.ok:
		return ["Q_CANT", {}]
	var s := shop()
	match str(s.get("stage", "")):
		"":
			GameState.discovered["study_london_wool_cloth_1517"] = true
			GameState.card_origins["study_london_wool_cloth_1517"] = {"portId": "london", "day": GameState.day, "method": "research", "title": str(data().cards.study_london_wool_cloth_1517.name)}
			s["stage"] = "studied"
		"studied": s["stage"] = "reported"
		"reported": s["stage"] = "order"
		"order":
			take("wool", 4)
			s["stage"] = "packed"
		"packed":
			s["stage"] = "licensed"
			s["ports"] = ["london"]
			s["xp"] = 0
			s["studies"] = {"london": {"r_cloth_wool": true}}
	GameState.save_game()
	return [str(step.key) + "_OK", {}]

## 신규 지역 공방은 원판 가공법, 현지 원료, 기존 지식 발견과 실제 열린 주문처만 이용한다.
## 예전 London→Amsterdam 연습을 진행한 저장(견본 포함)은 원래 경로로 끝낸다.
static func _shop_legacy() -> bool:
	var s := shop()
	if s.has("local_plan"): return false
	return GameState.nation_id == "england" or str(s.get("stage", "")) != "" or GameState.port_id == "london"

static func _shop_distance(a: String, b: String) -> float:
	var km := SeaRoutes.length_km(a, b, GameState.data.get("Ports", {}))
	if km > 0.0: return km
	var pa := GameState.port(a)
	var pb := GameState.port(b)
	return Voyage.distance_km(float(pa.lat), float(pa.lon), float(pb.lat), float(pb.lon))

## 같은 항해 계획으로 현 위치의 안전한 보급 범위만 계산한다(지도 해금/자동 출항 없음).
static func _shop_need(origin: String, target: String, km: float) -> int:
	var sd := GameState.ship_def()
	var a := GameState.port(origin)
	var b := GameState.port(target)
	var w := Voyage.weather(GameState.day, origin)
	var speed: float = GameState.Fleet.speed(float(sd.get("speed", 7))) * float(GameState.data.get("Nations", {}).get(GameState.nation_id, {}).get("speedMult", 1.0)) * GameState.Saga.speed_mult()
	speed *= 1.0 + GameState.Academy.speed()
	var band := Voyage.route_wind_mult(float(a.lat), float(a.lon), float(b.lat), float(b.lon))
	var p: Dictionary
	if bool(sd.get("rowed", false)) or bool(sd.get("steam", false)):
		p = Voyage.plan(speed, GameState.crew + GameState.Fleet.crew(), km, float(w.wind) * band)
	else:
		p = Voyage.ship_plan(speed, GameState.crew + GameState.Fleet.crew(), km, float(w.wind), band, sd.get("trait", {}))
	return int(p.supplies)

## 알려진 항구를 통해 실제 발견처 또는 수요처 방향으로 나아가는 첫 항로만 힌트로 준다.
static func _shop_next_hop(target: String) -> String:
	var origin: String = GameState.port_id
	if target == "" or target == origin or not GameState.data.get("Ports", {}).has(target): return ""
	if not SeaRoutes.has_native_route(origin, target): return ""
	var remaining := SeaRoutes.length_km(origin, target, GameState.data.Ports)
	var nearby: Array = []
	for pid in GameState.data.get("Ports", {}):
		if pid == origin or not GameState.Saga.is_open(pid, GameState.year()) or GameState.knowledge(pid) not in ["visited", "known"]: continue
		if not SeaRoutes.has_native_route(origin, str(pid)): continue
		var km := SeaRoutes.length_km(origin, str(pid), GameState.data.Ports)
		var need := _shop_need(origin, str(pid), km)
		var bill: int = maxi(0, need - GameState.supplies) * GameState.svc_cost(GameState.SUPPLY_COST)
		if need > GameState.MAX_SUPPLIES or bill > GameState.coins: continue
		if pid == target: return str(pid)
		# 대권 직선이 아니라 실제 바닷길이 가까워지는 항구만 후보로 삼는다.
		# 먼 육지 가로지르기·극지름길처럼 보이는 오도는 피한다.
		if not SeaRoutes.has_native_route(str(pid), target) or SeaRoutes.length_km(str(pid), target, GameState.data.Ports) >= remaining - 20.0: continue
		nearby.append({"port": str(pid), "distance": km})
	nearby.sort_custom(func(x, y): return x.distance < y.distance)
	return str(nearby[0].port) if not nearby.is_empty() else ""

## 미래 주문처는 실제 수요 데이터에서만 찾는다. 모르는 항구는 주문 완료처가 아니라 탐색 단서일 뿐.
static func _shop_future_market(home: String, output: String) -> String:
	var best := ""
	var bd := INF
	for pid in GameState.data.get("Ports", {}):
		if pid == home or not GameState.Saga.is_open(pid, GameState.year()): continue
		var p := GameState.port(pid)
		if not (p.get("demands", []) as Array).has(output): continue
		var km := _shop_distance(home, str(pid))
		if km < bd:
			best = str(pid)
			bd = km
	return best

## 주문처는 현재 알려진, 실제로 그 상품을 수요하는 항구. 선박의 보급 한도를 넘는 추천은 제외.
static func _shop_market(home: String, output: String) -> String:
	var best := ""
	var bd := INF
	for pid in GameState.data.get("Ports", {}):
		if pid == home or not GameState.Saga.is_open(pid, GameState.year()) or GameState.knowledge(pid) not in ["visited", "known"]: continue
		var b := GameState.port(pid)
		if not (b.get("demands", []) as Array).has(output): continue
		var km := _shop_distance(home, str(pid))
		if km >= bd: continue
		if _shop_need(home, str(pid), km) > GameState.MAX_SUPPLIES: continue
		best = str(pid)
		bd = km
	return best

static func _shop_card_site(home: String, card: String) -> Dictionary:
	var best := {}
	var bd := INF
	for site in GameState.Explore.data().get("sites", []):
		var pid := str(site.port)
		if not GameState.data.Ports.has(pid) or not (site.pool as Array).has(card) or not GameState.Saga.is_open(pid, GameState.year()): continue
		if site.get("fromYear") != null and GameState.year() < int(site.fromYear): continue
		var km := 0.0 if pid == home else _shop_distance(home, pid)
		if km < bd:
			best = {"port": pid, "km": km, "level": int(site.minLevel)}
			bd = km
	return best

## 메뉴의 지역별 선택지. 조회만 하며 저장·지식·경제를 바꾸지 않는다.
static func shop_local_options() -> Array:
	var home := GameState.start_port(GameState.nation_id)
	var pr: Array = GameState.port(home).get("produces", [])
	var out: Array = []
	for r in data().workshop:
		var raw := ""
		var need := int(r.units) * 2
		for g in r.inputs:
			if not pr.has(g) or not GameState.data.Goods.has(g): continue
			if raw == "": raw = str(g)
			if GameState.buy_lock(home, str(g)).is_empty() or int(GameState.cargo.get(g, 0)) >= need:
				raw = str(g)
				break
		if raw == "" or not GameState.data.Goods.has(str(r.output)): continue
		var extra := ""
		if r.get("extra") is Array:
			for g in r.extra:
				if (pr.has(g) and GameState.buy_lock(home, str(g)).is_empty()) or int(GameState.cargo.get(g, 0)) >= 2:
					extra = str(g)
					break
		var known: bool = GameState.discovered.has(str(r.cardId))
		var site := _shop_card_site(home, str(r.cardId)) if not known else {}
		var dst := _shop_market(home, str(r.output))
		var why := ""
		if not known: why = "WS_LOCAL_NEED_CARD"
		elif not GameState.has_scholar(home): why = "WS_LOCAL_NEED_SCHOLAR"
		elif not GameState.buy_lock(home, raw).is_empty() and int(GameState.cargo.get(raw, 0)) < need: why = "WS_LOCAL_NEED_RAW"
		elif r.get("extra") is Array and extra == "": why = "WS_LOCAL_NEED_EXTRA"
		elif dst == "": why = "WS_LOCAL_NEED_MARKET"
		out.append({"recipe": str(r.id), "home": home, "market": dst, "raw": raw, "extra": extra, "need": need, "output": str(r.output), "card": str(r.cardId), "site": str(site.get("port", "")), "site_km": float(site.get("km", INF)), "site_level": int(site.get("level", 0)), "extra_options": (r.get("extra", []) as Array).duplicate(), "why": why, "ok": why == ""})
	out.sort_custom(func(a, b):
		if a.ok != b.ok: return a.ok
		if a.why != b.why and (a.why == "WS_LOCAL_NEED_CARD" or b.why == "WS_LOCAL_NEED_CARD"): return a.why != "WS_LOCAL_NEED_CARD"
		if a.site_km != b.site_km: return a.site_km < b.site_km
		return str(a.recipe) < str(b.recipe))
	# 가장 우선으로 안내할 막힌 항목에만 실제 경유 힌트를 계산한다(나머지 목록의 비용은 늘리지 않는다).
	if not out.is_empty():
		var p: Dictionary = out[0]
		var target := ""
		if p.why == "WS_LOCAL_NEED_CARD": target = str(p.site)
		elif p.why == "WS_LOCAL_NEED_MARKET":
			target = _shop_future_market(home, str(p.output))
			p["future_market"] = target
		if target != "" and target != GameState.port_id:
			p["next_hop"] = _shop_next_hop(target)
			p["no_hop"] = str(p.next_hop) == ""
	return out

static func shop_local_args(p: Dictionary) -> Dictionary:
	return {"port": GameState.port_name(str(p.get("home", GameState.start_port(GameState.nation_id)))),
		"market": GameState.port_name(str(p.get("market", ""))), "raw": GameState.good_name(str(p.get("raw", ""))),
		"good": GameState.good_name(str(p.get("output", ""))), "n": int(p.get("need", 0)),
		"name": GameState.card_name(str(p.get("card", ""))), "site": GameState.port_name(str(p.get("site", ""))),
		"extra": GameState.good_name(str(p.get("extra", ""))), "extras": " / ".join((p.get("extra_options", []) as Array).map(func(g): return GameState.good_name(str(g)))), "lv": int(p.get("site_level", 0)), "next": GameState.port_name(str(p.get("next_hop", ""))), "future": GameState.port_name(str(p.get("future_market", "")))}

static func shop_local_note(p: Dictionary) -> String:
	var args := shop_local_args(p)
	var note := ""
	if str(p.get("why", "")) == "WS_LOCAL_NEED_CARD" and str(p.get("site", "")) == "":
		note = L.t("WS_NEED_CARD", args)
	elif str(p.get("why", "")) != "": note = L.t(str(p.why), args)
	else: note = L.t("WS_LOCAL_ROUTE", args)
	if str(p.get("why", "")) == "WS_LOCAL_NEED_CARD" and int(p.get("site_level", 0)) > int(GameState.careers.adventure.level):
		note += " " + L.t("WS_LOCAL_LEVEL", args)
	if str(p.get("future_market", "")) != "": note += " " + L.t("WS_LOCAL_FUTURE_MARKET", args)
	if str(p.get("next_hop", "")) != "": note += " " + L.t("WS_LOCAL_NEXT", args)
	elif bool(p.get("no_hop", false)): note += " " + L.t("WS_LOCAL_NO_HOP")
	return note

static func _shop_local_plan(recipe := "") -> Dictionary:
	var s := shop()
	if s.get("local_plan") is Dictionary: return s.local_plan
	for p in shop_local_options():
		if recipe == "" or str(p.recipe) == recipe: return p
	return {}

## 구버전 저장에는 local_plan이 없다. 새 저장의 계획이 깨져 있으면 견본이나 단계를 지우지 않고 안내만 멈춘다.
## 이미 받은 주문은 후속 자료의 수요/생산 목록이 달라져도 원래 항구·견본을 유지한다.
static func _shop_saved_plan_valid(p: Variant) -> bool:
	if not p is Dictionary: return false
	for k in ["recipe", "home", "market", "raw", "extra", "output", "card"]:
		if not p.get(k) is String: return false
	if not (p.get("need") is int or p.get("need") is float) or not is_finite(float(p.need)): return false
	if not GameState.data.get("Ports", {}).has(p.home) or not GameState.data.get("Ports", {}).has(p.market) or p.home == p.market: return false
	var r := shop_recipe(p.recipe)
	if r.is_empty(): return false
	if not (r.inputs as Array).has(p.raw) or str(r.output) != p.output or str(r.cardId) != p.card or float(p.need) != float(r.units) * 2.0: return false
	return (r.extra as Array).has(p.extra) if r.get("extra") is Array else p.extra == ""

static func _shop_saved_block() -> Dictionary:
	return {"key": "WS_LOCAL_SAVE_BLOCK", "port": GameState.port_id, "ok": false, "args": {}}

static func shop_step(recipe := "") -> Dictionary:
	var s := shop()
	var stored_stage: Variant = s.get("stage", "")
	if not stored_stage is String or str(stored_stage) not in ["", "studied", "reported", "order", "packed", "licensed"]: return _shop_saved_block()
	if str(stored_stage) == "licensed": return {}
	if s.has("local_plan") and (str(stored_stage) == "" or not _shop_saved_plan_valid(s.local_plan)): return _shop_saved_block()
	if _shop_legacy():
		var legacy := _shop_legacy_step()
		if str(stored_stage) in ["", "studied"] and not GameState.has_scholar(str(legacy.port)):
			legacy["note"] = L.t("WS_LOCAL_NEED_SCHOLAR", {"port": GameState.port_name(str(legacy.port))})
		return legacy
	var p := _shop_local_plan(recipe)
	if p.is_empty():
		return {"key": "WS_LOCAL_NONE", "port": GameState.start_port(GameState.nation_id), "ok": false, "args": {"port": GameState.port_name(GameState.start_port(GameState.nation_id))}}
	var st := str(shop().get("stage", ""))
	var home := str(p.home)
	var pid := str(p.market) if st == "packed" else home
	var key: String = {"": "WS_LOCAL_STUDY", "studied": "WS_REPORT", "reported": "WS_LOCAL_ORDER", "order": "WS_LOCAL_MAKE", "packed": "WS_DELIVER"}[st]
	var args := shop_local_args(p)
	args.port = GameState.port_name(pid)
	if st == "" and not bool(p.get("ok", false)):
		return {"key": "WS_LOCAL_WAIT", "port": pid, "ok": false, "args": args, "note": shop_local_note(p), "plan": p}
	var ok: bool = GameState.port_id == pid
	if st in ["", "studied"]: ok = ok and GameState.has_scholar(home) and GameState.discovered.has(str(p.card))
	if st == "order": ok = ok and int(GameState.cargo.get(str(p.raw), 0)) >= int(p.need) and (str(p.extra) == "" or int(GameState.cargo.get(str(p.extra), 0)) >= 2)
	if st == "packed": ok = ok and GameState.Saga.is_open(pid, GameState.year())
	var note := L.t("WS_LOCAL_EXTRA", args) if st == "order" and str(p.extra) != "" else ""
	if st in ["", "studied"] and not GameState.has_scholar(home): note = L.t("WS_LOCAL_NEED_SCHOLAR", args)
	elif st in ["", "studied"] and not GameState.discovered.has(str(p.card)): note = L.t("WS_NEED_CARD", args)
	return {"key": key, "port": pid, "ok": ok, "args": args, "plan": p, "trial": st == "order", "note": note}

static func shop_go(recipe := "") -> Array:
	var step := shop_step(recipe)
	if step.is_empty() or not step.ok: return ["Q_CANT", {}]
	if _shop_legacy(): return _shop_legacy_go()
	var s := shop()
	var p: Dictionary = step.plan
	match str(s.get("stage", "")):
		"":
			s["local_plan"] = {"recipe": str(p.recipe), "home": str(p.home), "market": str(p.market), "raw": str(p.raw), "extra": str(p.extra), "need": int(p.need), "output": str(p.output), "card": str(p.card)}
			s["stage"] = "studied"
		"studied": s["stage"] = "reported"
		"reported": s["stage"] = "order"
		"order":
			take(str(p.raw), int(p.need))
			if str(p.extra) != "": take(str(p.extra), 2)
			s["stage"] = "packed"
		"packed":
			s["stage"] = "licensed"
			s["ports"] = [str(p.home)]
			s["xp"] = 0
			s["studies"] = {str(p.home): {str(p.recipe): true}}
	GameState.save_game()
	var key := str(step.key) + "_OK"
	if key == "WS_DELIVER_OK": key = "WS_LOCAL_DELIVER_OK"
	var args: Dictionary = step.args.duplicate()
	args.port = GameState.port_name(str(p.home))
	return [key, args]

static func shop_recipe(id: String) -> Dictionary:
	for r in data().workshop:
		if str(r.id) == id:
			return r
	return {}

static func shop_here() -> bool:
	return (shop().get("ports", []) as Array).has(GameState.port_id)

static func shop_knows(id: String) -> bool:
	return (shop().get("studies", {}) as Dictionary).get(GameState.port_id, {}).get(id) == true

## 이 항구에서 볼 만한 가공법(원료가 있거나 이 항구에서 나거나 지식이 있는 것)
static func shop_list() -> Array:
	var out: Array = []
	var pr: Array = GameState.port(GameState.port_id).get("produces", [])
	for r in data().workshop:
		if GameState.discovered.has(str(r.cardId)) or shop_knows(str(r.id)) or (r.inputs as Array).any(func(g): return pr.has(g) or GameState.cargo.has(g)):
			out.append(r)
	out.sort_custom(func(a, b):
		var al: bool = (a.inputs as Array).any(func(g): return pr.has(g))
		var bl: bool = (b.inputs as Array).any(func(g): return pr.has(g))
		if al != bl: return al
		return str(a.id) < str(b.id))
	return out

static func shop_study(id: String) -> Array:
	var r := shop_recipe(id)
	var why := shop_study_block(r)
	if not why.is_empty():
		return why
	var st: Dictionary = shop().studies
	if not st.has(GameState.port_id): st[GameState.port_id] = {}
	st[GameState.port_id][id] = true
	GameState.save_game()
	return ["WS_LEARNED", {"name": str(r.name)}]

static func shop_study_block(r: Dictionary) -> Array:
	if str(shop().get("stage", "")) != "licensed": return ["WS_NEED_LICENSE", {}]
	if shop_knows(str(r.id)): return ["Q_CANT", {}]
	if not GameState.has_scholar(GameState.port_id): return ["KN_NO_SCHOLAR", {}]
	if not GameState.discovered.has(str(r.cardId)): return ["WS_NEED_CARD", {"name": GameState.card_name(str(r.cardId))}]
	if not shop_here() and (shop().ports as Array).size() >= shop_slots(): return ["WS_NEED_SLOT", {}]
	return []

static func shop_open() -> Array:
	if str(shop().get("stage", "")) != "licensed" or shop_here() or (shop().ports as Array).size() >= shop_slots() or not (shop().studies as Dictionary).has(GameState.port_id):
		return ["WS_NEED_SLOT", {}]
	shop().ports.append(GameState.port_id)
	GameState.save_game()
	return ["WS_OPENED", {"port": GameState.port_name(GameState.port_id)}]

## 원료 고르기: 화물에 있는 첫 원료와 보조 재료 → [원료, 보조, 최대 묶음]
static func shop_pick(r: Dictionary) -> Array:
	for g in r.inputs:
		if int(GameState.cargo.get(g, 0)) < int(r.units):
			continue
		var most := mini(5, int(GameState.cargo[g]) / int(r.units))
		if int(r.fee) > 0:
			most = mini(most, GameState.coins / int(r.fee))
		if r.get("extra") is Array:
			for x in r.extra:
				if int(GameState.cargo.get(x, 0)) >= 1 and most > 0:
					return [str(g), str(x), mini(most, int(GameState.cargo[x]))]
			continue
		if most > 0:
			return [str(g), "", most]
	return []

static func shop_make(id: String, batch: int) -> Array:
	var r := shop_recipe(id)
	if r.is_empty() or not shop_here() or not shop_knows(id):
		return ["WS_NEED_LICENSE", {}]
	var p := shop_pick(r)
	if p.is_empty() or batch < 1 or batch > int(p[2]):
		return ["WS_NEED_GOODS", {}]
	var qty := int(r.units) * batch
	var fee := int(r.fee) * batch
	if GameState.cargo_used() - qty - (batch if p[1] != "" else 0) + batch > GameState.cargo_cap():
		return ["WS_NEED_ROOM", {}]
	var output := str(r.output)
	var before_output := int(GameState.cargo.get(output, 0))
	var before_count := count("craft", output)
	var specialty_started := CraftSpecialty.enabled()
	var cost: float = float(GameState.basis.get(p[0], GameState.data.Goods[p[0]].basePrice)) * qty + fee
	if p[1] != "":
		cost += float(GameState.basis.get(p[1], GameState.data.Goods[p[1]].basePrice)) * batch
		take(p[1], batch)
	take(p[0], qty)
	GameState.coins -= fee
	var overflow := put(output, batch, cost)
	record("craft", output, batch)
	shop()["xp"] = int(shop().get("xp", 0)) + 1
	GameState._complete_crafting_trial(id, output, batch, before_output, before_count, overflow)
	CraftSpecialty.produced(specialty_started, id, output, batch, before_output, before_count, overflow)
	GameState.save_game()
	return ["WS_MADE", {"name": GameState.good_name(str(r.output)), "n": batch}]


# ---------- 농사: 지식 카드 → 현지 학자 연구 → 운영권 실습(심기·돌보기·거두기·보고) → 내 밭 ----------
static func farm() -> Dictionary:
	return GameState.saga.farm

static func farm_slots() -> int:
	var n := 0
	for x in [0, 4, 10, 20, 35]:
		if int(farm().get("xp", 0)) >= x: n += 1
	return n

## 이 항구에서 지을 수 있는 작물. 부산은 현지 논벼, 루앙은 사과 과수원, 농산물이 나는 항구는 감자·옥수수(가져온 씨).
static func farm_sites() -> Array:
	var out: Array = []
	if here().get("farm") != true or not GameState.has_scholar(GameState.port_id):
		return out
	if GameState.port_id == "busan":
		out.append({"id": "busan_rice", "good": "rice", "qty": 2, "care": 1, "grow": 2, "after": 1, "days": 0, "seed": false, "local": true, "cards": ["bot_busan_paddy_specimen"]})
	for k in data().programs:
		var p: Dictionary = data().programs[k]
		if p.get("port") != null and str(p.port) != GameState.port_id:
			continue
		out.append({"id": str(k) + ":" + GameState.port_id, "good": str(p.good), "qty": int(p.qty), "care": int(p.care), "grow": int(p.grow), "after": int(p.after), "days": int(p.days), "seed": p.get("orchard") != true, "local": false, "cards": p.cards, "site": p.get("site")})
	return out

static func _farm_card(f: Dictionary) -> String:
	for c in f.cards:
		if GameState.discovered.has(str(c)) and (f.get("site") == null or str(GameState.card_origins.get(str(c), {}).get("siteId", "")) == str(f.site)):
			return str(c)
	return ""

## 지금 상태와 할 일 {step, why, args}. step 이 비면 기다리거나 조건이 모자란 것
static func farm_state(f: Dictionary) -> Dictionary:
	var fm := farm()
	var st: Dictionary = fm.studies.get(f.id, {})
	if f.local:   # 부산 논: 직접 보기 → 보고 → 연구
		if not GameState.discovered.has("bot_busan_paddy_specimen"): return {"step": "observe"}
		if not st.has("report"): return {"step": "report"}
		if not st.has("day"): return {"step": "study"}
	else:
		if _farm_card(f) == "": return {"step": "", "why": "FM_NEED_CARD", "args": {"name": GameState.card_name(str(f.cards[0]))}}
		if not st.has("day"): return {"step": "study"}
		var left := int(st.day) + int(f.days) - GameState.day
		if left > 0: return {"step": "", "why": "FM_STUDYING", "args": {"days": left}}
	var p: Dictionary = fm.permit
	var trial: bool = not p.is_empty() and str(p.site) == str(f.id) and str(p.phase) != "licensed"
	if p.is_empty(): return {"step": "permit"}
	var row: Dictionary = p if trial else fm.parcels.get(f.id, {})
	if not trial:
		if str(p.phase) != "licensed": return {"step": "", "why": "FM_ELSEWHERE", "args": {}}
		if row.is_empty():
			if fm.parcels.keys().any(func(k): return str(k).ends_with(":" + GameState.port_id) or str(k).begins_with(GameState.port_id + "_")): return {"step": "", "why": "FM_ONE", "args": {}}
			return {"step": "open"} if fm.parcels.size() < farm_slots() else {"step": "", "why": "FM_SLOTS", "args": {}}
	elif str(p.phase) == "in_escrow":
		return {"step": "submit"}
	if not row.has("start"):
		if f.seed and int(GameState.cargo.get(f.good, 0)) < 1: return {"step": "", "why": "FM_SEED", "args": {"good": GameState.good_name(f.good)}}
		return {"step": "plant"}
	if not row.has("tended"):
		var w := int(row.start) + int(f.care) - GameState.day
		if w > 0: return {"step": "", "why": "FM_WAIT", "args": {"days": w}}
		return {"step": "tend"} if GameState.supplies >= 1 else {"step": "", "why": "FM_SUPPLY", "args": {}}
	var ready := maxi(int(row.start) + int(f.grow), int(row.tended) + int(f.after)) - GameState.day
	if ready > 0: return {"step": "", "why": "FM_WAIT", "args": {"days": ready}}
	if not trial and GameState.cargo_cap() - GameState.cargo_used() < int(f.qty): return {"step": "", "why": "WS_NEED_ROOM", "args": {}}
	return {"step": "harvest"}

static func farm_do(f: Dictionary) -> Array:
	var s := farm_state(f)
	var fm := farm()
	var step := str(s.step)
	if step == "":
		return [s.why, s.args]
	var p: Dictionary = fm.permit
	var trial: bool = not p.is_empty() and str(p.site) == str(f.id) and str(p.phase) != "licensed"
	var row: Dictionary = p if trial else fm.parcels.get(f.id, {})
	if not fm.studies.has(f.id): fm.studies[f.id] = {}
	match step:
		"observe":
			GameState.discovered["bot_busan_paddy_specimen"] = true
			GameState.card_origins["bot_busan_paddy_specimen"] = {"portId": "busan", "day": GameState.day, "method": "explore", "siteId": "busan_rice_paddy_visit"}
		"report": fm.studies[f.id]["report"] = GameState.day
		"study":
			fm.studies[f.id]["day"] = GameState.day
			if f.local:
				GameState.discovered["bot_busan_paddy_cultivation"] = true
				GameState.card_origins["bot_busan_paddy_cultivation"] = {"portId": "busan", "day": GameState.day, "method": "research", "title": str(data().cards.bot_busan_paddy_cultivation.name)}
		"permit": fm.permit = {"site": f.id, "phase": "assigned", "day": GameState.day}
		"submit": fm.permit = {"site": f.id, "phase": "licensed", "day": GameState.day}
		"open": fm.parcels[f.id] = {"opened": GameState.day}
		"plant":
			row["start"] = GameState.day
			row["cost"] = 0.0
			if f.seed:
				row["cost"] = float(GameState.basis.get(f.good, 0.0))
				take(f.good, 1)
		"tend":
			GameState.supplies -= 1
			row["tended"] = GameState.day
		"harvest":
			if trial:
				for k in ["start", "tended", "cost"]: p.erase(k)
				p["phase"] = "in_escrow"
			else:
				put(f.good, int(f.qty), float(row.get("cost", 0.0)))
				record("harvest", f.good, int(f.qty))
				for k in ["start", "tended", "cost"]: row.erase(k)
				fm["xp"] = int(fm.get("xp", 0)) + 1
	GameState.save_game()
	return ["FM_" + step.to_upper() + "_OK", {"good": GameState.good_name(f.good), "n": int(f.qty)}]


## 원판 추출 표본과 같은 답이 나오는지(자동 검사)
static func self_test() -> Array:
	var bad: Array = []
	for k in data().test.schools:
		if schools(int(k)) != (data().test.schools[k] as Array).map(func(x): return int(x)): bad.append(["schools", k])
		if spawns(int(k), ["deer", "boar", "quail"], ["wolf", "bear"]) != data().test.spawns[k]: bad.append(["spawns", k, spawns(int(k), ["deer", "boar", "quail"], ["wolf", "bear"])])
	for c in data().test.cook:
		var e := evaluate(c.ings, str(c.method))
		var same: bool = e[0] == c.ok and (int(e[1]) == int(c.r) if c.ok else str(e[1]) == str(c.r)) and recipe_key(c.ings, str(c.method)) == str(c.key)
		if same and c.ok and L.lang == "ko":
			same = dish_name(c.ings, str(c.method), str(c.ings[1])) == str(c.name)
		if not same: bad.append([c, e, dish_name(c.ings, str(c.method), str(c.ings[1]))])
	return bad
