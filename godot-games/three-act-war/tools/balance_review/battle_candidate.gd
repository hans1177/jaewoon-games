# battle.gd — 렌더링과 분리된 고정 시간 간격 삼막 전투
extends RefCounted

const Cards = preload("res://scripts/cards.gd")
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
# EXPERIMENT ONLY — off by default; candidate numbers are not accepted game balance.
var test_order_speed := false
var test_human_links := false
var test_undead_links := false
var test_undead_hp_scale := 1.0
var test_undead_damage_scale := 1.0
var test_morden_cast := false

func begin(human: Array, undead: Array) -> String:
	var error := Cards.validate(human, 0)
	if error == "": error = Cards.validate(undead, 1)
	if error != "": return error
	units.clear(); dead.clear(); events.clear(); stages.clear(); pending.clear()
	decks = [human.duplicate(), undead.duplicate()]
	tick = 0; next_id = 0; souls = 0; finished = false; peak_units = 0
	test_morden_cast = false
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
	var hp_scale: float = test_undead_hp_scale if side == 1 else 1.0
	var dmg_scale: float = test_undead_damage_scale if side == 1 else 1.0
	for i in range(1 if resurrected else int(c[4])):
		if units.size() >= CAP: return
		next_id += 1
		var lane := float(slot - 2) * 2.1 + float(i - 1) * 0.55
		units.append({"id":next_id,"card":id,"side":side,"role":c[3],"hp":float(c[5])*hp_scale*(0.6 if resurrected else 1.0),"max_hp":float(c[5])*hp_scale,"dmg":float(c[6])*dmg_scale,"range":float(c[7]),"interval":float(c[8]),"cool":0.0,"pos":death_pos if resurrected else Vector2(-12.0 if side == 0 else 12.0,lane),"shield":0.0,"boost":0.0,"poison":0.0,"resurrected":resurrected})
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
	var hits: Array[Dictionary] = []
	for u in units.duplicate():
		if u.hp <= 0: continue
		var cooldown_speed: float = 1.2 if test_order_speed and u.boost > 0.0 else 1.0
		u.cool = maxf(0.0,u.cool-STEP*cooldown_speed); u.boost = maxf(0.0,u.boost-STEP)
		if u.poison > 0.0:
			u.hp -= 5.0 * STEP; u.poison = maxf(0.0,u.poison-STEP)
		if u.hp <= 0: continue
		var allies := alive(u.side)
		var enemies := alive(1-u.side)
		if test_undead_links and u.card == "morden" and not test_morden_cast and u.cool <= 0.0 and souls >= 4 and dead.size() >= 2:
			var count: int = 0
			while count < 3 and souls >= 2 and raise_one(u.side):
				souls -= 2; count += 1
			if count > 0:
				test_morden_cast = true; u.cool = u.interval
				emit_event("morden_group_revive",u.side,u.card,float(count))
				continue
		if u.role == "raise" and u.cool <= 0.0 and souls >= 2 and raise_one(u.side):
			souls -= 2; u.cool = 4.0; continue
		if u.role == "heal":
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
			u.pos = u.pos.move_toward(target.pos, minf(speed * STEP,dist-u.range))
		elif u.cool <= 0.0:
			var damage: float = u.dmg * (1.2 if u.boost > 0.0 and not test_order_speed else 1.0)
			if u.side == 0:
				for a in allies:
					if a.role == "command" and a.pos.distance_to(u.pos) < 5.0: damage *= 1.15; break
			if u.role == "spear" and target.role == "charge": damage *= 1.4
			hits.append({"target":target,"damage":damage,"side":u.side,"card":u.card,"poison":u.role=="plague","attacker_id":u.id,"role":u.role})
			u.cool = u.interval
	# 양쪽 공격은 같은 틱의 판정으로 처리한다.
	for h in hits:
		var resolved: float = h.damage
		if test_human_links and h.side == 0 and h.card == "sword":
			for other in hits:
				if other.side == 0 and other.attacker_id != h.attacker_id and other.target.id == h.target.id and other.role in ["melee","spear","tank"]:
					resolved *= 1.10
					emit_event("sword_cooperate",h.side,h.card,resolved-h.damage)
					break
		damage_unit(h.target,resolved,true)
		if h.poison: h.target.poison = maxf(h.target.poison,4.0)
		emit_event("hit",h.side,h.card,resolved)
	for i in range(units.size()-1,-1,-1):
		var u: Dictionary = units[i]
		if u.hp <= 0:
			emit_event("death",u.side,u.card)
			if u.side == 1 and not u.resurrected:
				dead.append(u.duplicate(true)); souls = mini(20,souls+1)
				if test_undead_links:
					for a in alive(1):
						if a.card == "soul" and a.pos.distance_to(u.pos) <= 4.0 and souls < 20:
							souls += 1; emit_event("soul_collected",1,"soul",1.0); break
			units.remove_at(i)
	tick += 1
	if tick % 120 == 0: stages.append({"act":tick/120,"human":score(0),"undead":score(1),"souls":souls})
	# 예비 병력이 남은 동안 전멸로 끝나지 않는다. 90초 최종 판정.
	if tick >= TICKS:
		for spell in pending: emit_event("expire",spell.side,spell.id)
		pending.clear()
		finished = true

func damage_unit(u: Dictionary, damage: float, direct: bool = false) -> void:
	if test_human_links and direct and u.side == 0 and u.role in ["ranged","heal"] and u.hp > 0.0:
		var cover: Dictionary = {}
		var best: float = INF
		for a in alive(0):
			if a.card != "shield" or a.pos.x <= u.pos.x: continue
			var dist: float = a.pos.distance_to(u.pos)
			if dist <= 3.0 and dist < best: cover = a; best = dist
		if not cover.is_empty():
			var redirected: float = damage * 0.20
			damage_unit(cover,redirected,false)
			damage -= redirected
			emit_event("shield_cover",0,"shield",redirected)
	var actual := damage * (0.78 if u.role == "tank" else 1.0)
	var absorbed := minf(u.shield,actual)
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
				if a.poison > 0.0: a.poison = 0.0; found = true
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
