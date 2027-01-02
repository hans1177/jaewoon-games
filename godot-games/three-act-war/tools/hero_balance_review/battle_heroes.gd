# battle.gd — 렌더링과 분리된 고정 시간 간격 삼막 전투
extends RefCounted

const Cards = preload("res://scripts/cards_heroes.gd")
# Review only. All current-main battle lines otherwise preserved where possible.
const STEP := 0.25
const TICKS := 360
const CAP := 80
var units: Array[Dictionary] = []
var dead: Array[Dictionary] = []
var events: Array[Dictionary] = []
var stages: Array[Dictionary] = []
var souls := 0
var tick := 0
var next_id := 0
var decks: Array = []
var pending: Array[Dictionary] = []
var finished := false
var peak_units := 0
const HERO_IDS := ["elysia","arden","valen","kyle","nechron","vermos","karmoth","mortia"]
var enabled_hero := true
var active_hero := ""
var params: Dictionary = {}
var state: Dictionary = {}
var metrics: Dictionary = {}
var violations: Array = []

func begin(human: Array, undead: Array) -> String:
	var error := Cards.validate(human, 0)
	if error == "": error = Cards.validate(undead, 1)
	if error != "": return error
	units.clear(); dead.clear(); events.clear(); stages.clear(); pending.clear()
	decks = [human.duplicate(), undead.duplicate()]
	tick = 0; next_id = 0; souls = 0; finished = false; peak_units = 0
	active_hero = ""
	state = {"heal_next":0,"shield_next":0,"counter_next":0,"ky_used":false,"ky_counter":-1,"atk_count":0,"nechron_deaths":0,"nechron_summons":0,"vermos_spread":0,"karmoth_layers":0,"mortia_bonus":0,"valen_counter":0}
	metrics.clear(); violations.clear()
	return ""

func alive(side: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for u in units:
		if u.side == side and u.hp > 0.0: result.append(u)
	return result

func emit_event(kind: String, side: int, id: String, magnitude: float = 0.0) -> void:
	events.append({"tick": tick, "kind": kind, "side": side, "card": id, "value": magnitude})

func spawn(id: String, side: int, slot: int, resurrected: bool = false, death_pos: Vector2 = Vector2.ZERO) -> void:
	var c: Array = Cards.CARDS[id]
	for i in range(1 if resurrected else int(c[4])):
		if units.size() >= CAP: return
		next_id += 1
		var lane := float(slot - 2) * 2.1 + float(i - 1) * 0.55
		units.append({"id":next_id,"card":id,"side":side,"role":c[3],"hp":float(c[5])*(0.6 if resurrected else 1.0),"max_hp":float(c[5]),"dmg":float(c[6]),"range":float(c[7]),"interval":float(c[8]),"cool":0.0,"pos":death_pos if resurrected else Vector2(-12.0 if side == 0 else 12.0,lane),"shield":0.0,"boost":0.0,"poison":0.0,"resurrected":resurrected})
		if enabled_hero and id in HERO_IDS:
			active_hero = id
			var hero: Dictionary = units[-1]
			hero.max_hp *= p("hp_scale", 1.0)
			hero.hp *= p("hp_scale", 1.0)
			hero.dmg *= p("dmg_scale", 1.0)
			if not resurrected:
				state.heal_next = tick
				state.shield_next = tick
		peak_units = maxi(peak_units,units.size())
		emit_event("spawn",side,id)

func score(side: int) -> float:
	var value := 0.0
	for u in alive(side):
		value += u.hp + u.shield * 0.5
	return value

func step() -> void:
	if finished: return
	# 각 막의 다섯 슬롯을 2초 간격으로 투입. 기존 병력과 자원은 유지.
	var within := tick % 120
	if within <= 32 and within % 8 == 0:
		var slot := within / 8
		var phase := tick / 120
		for side in range(2):
			var id: String = decks[side][phase * 5 + slot]
			emit_event("deploy",side,id)
			if Cards.CARDS[id][4] > 0: spawn(id, side, slot)
			else: pending.append({"id":id,"side":side,"expires":(phase+1)*120})
	# 주문은 충족할 때만 1회 발동. 해당 막 종료 시 미사용 주문 만료.
	for i in range(pending.size() - 1, -1, -1):
		var spell: Dictionary = pending[i]
		if tick >= spell.expires:
			emit_event("expire",spell.side,spell.id); pending.remove_at(i)
		elif apply_spell(spell.id,spell.side): pending.remove_at(i)
	if not active_hero.is_empty(): hero_tick()
	var hits: Array[Dictionary] = []
	for u in units.duplicate():
		if u.hp <= 0: continue
		u.cool = maxf(0.0,u.cool-STEP); u.boost = maxf(0.0,u.boost-STEP)
		if u.poison > 0.0:
			if active_hero == "kyle" and u.card == "kyle":
				if not kyle_block_damage(u,5.0*STEP): u.hp -= 5.0*STEP
			else: u.hp -= 5.0 * STEP
			u.poison = maxf(0.0,u.poison-STEP)
		if u.poison <= 0.0 and u.has("vermos_until"): u.erase("vermos_until")
		if u.hp <= 0: continue
		var allies := alive(u.side)
		var enemies := alive(1-u.side)
		if u.role == "raise" and u.cool <= 0.0 and souls >= 2 and raise_one(u.side):
			souls -= 2; u.cool = 4.0; continue
		if u.role == "heal":
			if active_hero == "elysia" and u.card == "elysia":
				elysia_act(u,allies)
				continue
			var patient: Dictionary = {}
			for a in allies:
				if a.hp < a.max_hp and u.pos.distance_to(a.pos) <= u.range and (patient.is_empty() or a.hp/a.max_hp < patient.hp/patient.max_hp): patient = a
			if not patient.is_empty() and u.cool <= 0.0:
				patient.hp = minf(patient.max_hp,patient.hp+u.dmg); u.cool = u.interval; emit_event("heal",u.side,u.card,u.dmg)
			continue
		var target: Dictionary = {}
		var best := INF
		for e in enemies:
			var distance: float = u.pos.distance_to(e.pos)
			var priority := distance
			if u.role == "charge" and e.role in ["ranged","heal","raise"]: priority -= 2.0
			if u.role == "spear" and e.role == "charge": priority -= 2.0
			if priority < best: best = priority; target = e
		if target.is_empty(): continue
		var dist: float = u.pos.distance_to(target.pos)
		if dist > u.range:
			var speed := 3.8 if u.role == "charge" else (1.9 if u.role == "tank" else 2.7)
			if active_hero == "arden" and int(u.get("frost_until",-1)) > tick: speed *= 1.0-p("frost_slow",0.35)
			u.pos = u.pos.move_toward(target.pos, minf(speed * STEP,dist-u.range))
		elif u.cool <= 0.0:
			var damage: float = u.dmg * (1.2 if u.boost > 0.0 else 1.0)
			if u.side == 0:
				for a in allies:
					if a.role == "command" and a.pos.distance_to(u.pos) < 5.0: damage *= 1.15; break
			if u.role == "spear" and target.role == "charge": damage *= 1.4
			if active_hero == "karmoth" and u.card == "karmoth": damage *= 1.0+p("karmoth_step",0.07)*float(state.karmoth_layers)
			var hit: Dictionary = {"target":target,"damage":damage,"side":u.side,"card":u.card,"poison":u.role=="plague"}
			if not active_hero.is_empty(): hit["attacker"] = u
			hits.append(hit)
			u.cool = u.interval
	# 양쪽 공격은 같은 틱의 판정으로 처리한다.
	for h in hits:
		var shield_before: float = h.target.shield
		damage_unit(h.target, h.damage)
		if h.poison:
			h.target.poison = maxf(h.target.poison,4.0)
			if active_hero == "vermos" and h.card == "vermos":
				var duration: float = p("venom_time",4.0)
				h.target.poison = maxf(h.target.poison,duration)
				h.target.vermos_until = tick+int(round(duration/STEP))
				metric("vermos_hit",1.0)
		if active_hero == "valen" and h.target.card == "valen" and h.target.hp > 0.0 and shield_before > h.target.shield:
			valen_counter(h.target,h.attacker)
		if active_hero == "arden" and h.card == "arden": arden_spell(h)
		emit_event("hit",h.side,h.card,h.damage)
	for i in range(units.size()-1,-1,-1):
		var u: Dictionary = units[i]
		if u.hp <= 0:
			emit_event("death",u.side,u.card)
			if u.side == 1 and not u.resurrected:
				dead.append(u.duplicate(true)); souls = mini(20,souls+1)
			if not active_hero.is_empty(): hero_death(u)
			units.remove_at(i)
	# Spawn AFTER reverse removal traversal. No newly summoned unit can trigger a same-tick death.
	if active_hero == "nechron": nechron_summon()
	tick += 1
	if tick % 120 == 0: stages.append({"act":tick/120,"human":score(0),"undead":score(1),"souls":souls})
	# 예비 병력이 남은 동안 전멸로 끝나지 않는다. 90초 최종 판정.
	if tick >= TICKS:
		for spell in pending: emit_event("expire",spell.side,spell.id)
		pending.clear()
		finished = true

func damage_unit(u: Dictionary, damage: float) -> void:
	var actual := damage * (0.78 if u.role == "tank" else 1.0)
	var absorbed := minf(u.shield,actual)
	if active_hero == "kyle" and u.card == "kyle":
		if state.ky_counter > tick:
			metric("kyle_immunity_damage",actual)
			return
		u.shield -= absorbed
		if not kyle_block_damage(u,actual-absorbed): u.hp -= actual-absorbed
		return
	u.shield -= absorbed; u.hp -= actual-absorbed

func raise_one(side: int) -> bool:
	if side != 1 or dead.is_empty() or units.size() >= CAP: return false
	var previous: Dictionary = dead.pop_front()
	spawn(previous.card,side,2,true,previous.pos)
	emit_event("revive",side,previous.card)
	return true

func apply_spell(id: String, side: int) -> bool:
	var c: Array = Cards.CARDS[id]
	var allies := alive(side); var enemies := alive(1-side)
	var effect: String = c[3]
	match effect:
		"shield":
			if allies.is_empty(): return false
			for a in allies: a.shield = minf(60.0,a.shield+float(c[6]))
		"boost":
			if allies.size() < 3: return false
			for a in allies: a.boost = 8.0
		"blast":
			if enemies.size() < 2: return false
			var center: Vector2 = enemies[0].pos
			for e in enemies:
				if e.pos.distance_to(center)<4.0: damage_unit(e,c[6])
		"poison":
			if enemies.is_empty(): return false
			for e in enemies: e.poison = maxf(e.poison,6.0)
		"cleanse":
			var found := false
			for a in allies:
				if a.poison > 0.0:
					a.poison = 0.0; found = true
					a.erase("vermos_until")
			if not found: return false
		"revive":
			if souls < 2 or dead.is_empty(): return false
			var count := 0
			while count < 3 and souls >= 2 and raise_one(side):
				souls -= 2; count += 1
			if count == 0: return false
		_: return false
	emit_event("spell",side,id)
	return true

func result() -> Dictionary:
	var h := score(0); var u := score(1)
	return {"seconds":tick*STEP,"winner":"인간" if h>u else ("언데드" if u>h else "무승부"),"human":h,"undead":u,"stages":stages.duplicate(true),"events":events.size(),"peak_units":peak_units}

# New hero-only hooks, deliberately separate from original card/attack rules.
func p(key: String, fallback: float) -> float:
	return float(params.get(key,fallback))
func metric(key: String, n: float) -> void:
	metrics[key] = float(metrics.get(key,0.0)) + n
func hero_alive() -> Dictionary:
	for u in units:
		if u.card==active_hero and u.hp>0.0: return u
	return {}
func sorted_near(center: Vector2, side: int, radius: float, omit: int = -1) -> Array[Dictionary]:
	var a: Array[Dictionary] = []
	for u in alive(side):
		if u.id != omit and u.pos.distance_to(center)<=radius: a.append(u)
	a.sort_custom(func(x,y): return x.pos.distance_squared_to(center)<y.pos.distance_squared_to(center) if x.pos.distance_squared_to(center)!=y.pos.distance_squared_to(center) else x.id<y.id)
	return a
func elysia_act(u: Dictionary, allies: Array[Dictionary]) -> void:
	var patients: Array[Dictionary] = []
	for a in allies:
		if a.hp<a.max_hp or a.poison>0.0: patients.append(a)
	patients.sort_custom(func(x,y): return x.hp/x.max_hp<y.hp/y.max_hp if x.hp/x.max_hp!=y.hp/y.max_hp else x.id<y.id)
	var local: Array[Dictionary] = []
	for a in patients:
		if u.pos.distance_to(a.pos)<=u.range: local.append(a)
	if not local.is_empty() and u.cool<=0.0:
		var patient: Dictionary = local[0]
		if patient.hp<patient.max_hp:
			var amount: float=minf(patient.max_hp-patient.hp,u.dmg)
			patient.hp+=amount; u.cool=u.interval; emit_event("heal",u.side,u.card,amount); metric("elysia_normal_heal",amount)
	if tick>=int(state.heal_next) and not local.is_empty():
		var count := 0
		var cleanse_used := false
		for a in local:
			if not cleanse_used and a.poison>0.0:
				a.poison=0.0; a.erase("vermos_until"); cleanse_used=true; metric("elysia_cleanse",1.0)
			if a.hp<a.max_hp and count<3:
				var amount: float=minf(a.max_hp-a.hp,p("aoe_heal",28.0)); a.hp+=amount; count+=1
				metric("elysia_aoe_hp",amount)
		if count>0 or cleanse_used:
			state.heal_next=tick+32
			metric("elysia_cast",1.0); emit_event("hero_aoe_heal",0,u.card,float(count))
	# Hero support only: if every active patient outside range, close distance at ordinary speed.
	if local.is_empty() and not patients.is_empty():
		var nearest: Dictionary = patients[0]
		for a in patients:
			if u.pos.distance_squared_to(a.pos)<u.pos.distance_squared_to(nearest.pos):nearest=a
		var dist: float=u.pos.distance_to(nearest.pos)
		u.pos=u.pos.move_toward(nearest.pos,minf(2.7*STEP,maxf(0.0,dist-u.range)))
func arden_spell(h: Dictionary) -> void:
	state.atk_count=int(state.atk_count)+1
	if int(state.atk_count)%3!=0:return
	var element: int=(int(state.atk_count)/3-1)%3
	var target: Dictionary=h.target
	if element==0:
		damage_unit(target,p("fire_bonus",28.0)); metric("arden_fire",1.0)
	elif element==1:
		target.frost_until=tick+16; metric("arden_frost",1.0)
	else:
		var candidates:=sorted_near(target.pos,1-h.side,3.5,target.id)
		for i in range(mini(2,candidates.size())):
			damage_unit(candidates[i],p("lightning_bonus",22.0)*(1.0 if i==0 else 0.65))
			metric("arden_lightning_hits",1.0)
		metric("arden_lightning",1.0)
	emit_event("hero_element",h.side,h.card,float(element))
func hero_tick() -> void:
	var hero:=hero_alive()
	if hero.is_empty():return
	if active_hero=="valen" and tick>=int(state.shield_next):
		var nearby:=sorted_near(hero.pos,0,4.0)
		if nearby.size()>=2:
			var amount:=0.0
			for i in range(mini(3,nearby.size())):
				var u: Dictionary=nearby[i]; var add: float=minf(60.0-u.shield,p("valen_shield",22.0))
				u.shield+=add; amount+=add
			if amount>0:
				state.shield_next=tick+24; metric("valen_shield_hp",amount); metric("valen_shield_cast",1.0)
				emit_event("hero_shield",0,"valen",amount)
	if active_hero=="kyle" and int(state.ky_counter)==tick:
		var enemies:=sorted_near(hero.pos,1,2.4)
		if not enemies.is_empty():
			damage_unit(enemies[0],hero.dmg*p("kyle_counter_factor",2.0)); metric("kyle_counter",1.0)
			emit_event("hero_counter",0,"kyle",hero.dmg*p("kyle_counter_factor",2.0))
func valen_counter(hero: Dictionary, attacker: Dictionary) -> void:
	if int(state.valen_counter)>=8 or tick<int(state.counter_next) or attacker.hp<=0.0 or attacker.pos.distance_to(hero.pos)>2.4:return
	damage_unit(attacker,hero.dmg*p("valen_counter_factor",0.8))
	state.valen_counter=int(state.valen_counter)+1; state.counter_next=tick+4
	metric("valen_counter",1.0); emit_event("hero_counter",0,"valen")
func kyle_block_damage(hero: Dictionary, amount: float) -> bool:
	if int(state.ky_counter)>tick:
		metric("kyle_immunity_damage",amount); return true
	if not bool(state.ky_used) and hero.hp-amount<=0.0 and hero.hp>0.0:
		hero.hp=1.0; state.ky_used=true; state.ky_counter=tick+8
		metric("kyle_survive",1.0); emit_event("hero_survive",0,"kyle")
		return true
	return false
func hero_death(u: Dictionary) -> void:
	var hero:=hero_alive()
	if active_hero=="vermos" and u.side==0 and int(u.get("vermos_until",-1))>=tick and u.poison>0.0 and int(state.vermos_spread)<2 and not hero.is_empty():
		var nearby:=sorted_near(u.pos,0,3.0,u.id)
		for v in nearby:
			if v.poison>0.0:continue
			v.poison=p("venom_time",4.0)
			# Spread never sets origin tag; no recursive chain. 2 triggers per match.
			state.vermos_spread=int(state.vermos_spread)+1
			metric("vermos_spread",1.0);emit_event("hero_plague_spread",1,"vermos")
			break
	if hero.is_empty() or u.resurrected:return
	if active_hero=="nechron" and u.side==1: state.nechron_deaths=int(state.nechron_deaths)+1
	if active_hero=="karmoth" and u.card!="karmoth":
		if int(state.karmoth_layers)<5:
			state.karmoth_layers=int(state.karmoth_layers)+1
			metric("karmoth_layer",1.0)
	if active_hero=="mortia" and u.side==1 and int(state.mortia_bonus)<int(p("mortia_cap",5.0)) and souls<20:
		# Only currently implemented original death effect = soul +1.
		# No extra corpse, no duplicate death event, no revive or recursive bonus.
		souls+=1; state.mortia_bonus=int(state.mortia_bonus)+1
		metric("mortia_soul",1.0); emit_event("hero_death_repeat",1,"mortia")
func nechron_summon() -> void:
	var hero:=hero_alive()
	if hero.is_empty() or int(state.nechron_summons)>=2 or int(state.nechron_deaths)<2 or units.size()>=CAP:return
	state.nechron_deaths=int(state.nechron_deaths)-2
	# Unregistered future elite model: one strengthened existing bone proxy, no corpse/souls.
	spawn("bones",1,2,true,hero.pos+Vector2(-0.5,0.35))
	var spawned: Dictionary=units[-1]
	spawned.max_hp=Cards.CARDS["bones"][5]*p("elite_hp_factor",1.4)
	spawned.hp=spawned.max_hp
	spawned.dmg=Cards.CARDS["bones"][6]*p("elite_dmg_factor",1.3)
	state.nechron_summons=int(state.nechron_summons)+1
	metric("nechron_summon",1.0); emit_event("hero_summon_proxy",1,"nechron")

