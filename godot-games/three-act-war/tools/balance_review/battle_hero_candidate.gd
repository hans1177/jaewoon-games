# battle.gd — 렌더링과 분리된 고정 시간 간격 삼막 전투
extends RefCounted

const Cards = preload("res://scripts/cards_retreat_candidate.gd")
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
var test_leon_chain := false
var test_leon_chain_count: int = 0
var test_leon_last_tick: int = -10000
# Experimental faction trait tuning; no base stat scaling.
var test_human_support := false
var test_leader_broad := false
var test_cohesion_guard: float = 0.0
var withdrawn: Array[Dictionary] = []
var retreated_ids: Dictionary = {}
var retreat_peak_total: int = 0
var test_leader_affinity := false
var test_affinity_human_only := false
var affinity_used_act: Array[int] = [-1,-1]
var test_revive_cost: int = 2
var test_revive_per_act_cap: int = 80
var test_revived_in_act: Array[int] = [0,0,0]
# Review-only leader and faction special candidates. Base unit stats unchanged.
var test_leader_h := ""
var test_leader_u := ""
var test_human_special := false
var test_h_leader_cast := false
var test_u_leader_cast := false

func begin(human: Array, undead: Array) -> String:
	var error := Cards.validate(human, 0)
	if error == "": error = Cards.validate(undead, 1)
	if error != "": return error
	units.clear(); dead.clear(); events.clear(); stages.clear(); pending.clear()
	decks = [human.duplicate(), undead.duplicate()]
	tick = 0; next_id = 0; souls = 0; finished = false; peak_units = 0
	test_morden_cast = false
	test_leon_chain_count=0;test_leon_last_tick=-10000
	test_revived_in_act = [0,0,0]
	withdrawn.clear(); retreated_ids.clear(); retreat_peak_total=0
	affinity_used_act=[-1,-1]
	test_h_leader_cast = false; test_u_leader_cast = false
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
		if units.size()+withdrawn.size() >= CAP: return
		next_id += 1
		var lane := float(slot - 2) * 2.1 + float(i - 1) * 0.55
		units.append({"id":next_id,"card":id,"side":side,"role":c[3],"hp":float(c[5])*hp_scale*((0.66 if test_leader_u == "immortal" else 0.60) if resurrected else 1.0),"max_hp":float(c[5])*hp_scale,"dmg":float(c[6])*dmg_scale,"range":float(c[7]),"interval":float(c[8]),"cool":0.0,"pos":death_pos if resurrected else Vector2(-12.0 if side == 0 else 12.0,lane),"shield":0.0,"boost":0.0,"poison":0.0,"formation":0.0,"command_tactic":0.0,"death_tactic":0.0,"resurrected":resurrected})
		peak_units = maxi(peak_units,units.size())
		retreat_peak_total=maxi(retreat_peak_total,units.size()+withdrawn.size())
		emit_event("spawn",side,id)

func score(side: int) -> float:
	var value := 0.0
	for u in alive(side):
		value += u.hp + u.shield * 0.5
	return value

func step() -> void:
	if finished: return
	# Review-only strategic withdrawal: same live instance returns next act.
	for i in range(withdrawn.size()-1,-1,-1):
		var reserve: Dictionary=withdrawn[i]
		if tick >= int(reserve.return_tick):
			reserve.pos=Vector2(-12.0 if reserve.side==0 else 12.0,clampf(reserve.pos.y,-4.2,4.2))
			withdrawn.remove_at(i); units.append(reserve); peak_units=maxi(peak_units,units.size())
			emit_event("retreat_return",reserve.side,reserve.card,reserve.hp)
		else:
			reserve.cool=maxf(0.0,reserve.cool-STEP); reserve.boost=maxf(0.0,reserve.boost-STEP)
			reserve.formation=maxf(0.0,reserve.formation-STEP); reserve.command_tactic=maxf(0.0,reserve.command_tactic-STEP); reserve.death_tactic=maxf(0.0,reserve.death_tactic-STEP)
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
	test_leader_passive_support()
	test_leader_actives()
	# 주문은 충족할 때만 1회 발동. 해당 막 종료 시 미사용 주문 만료.
	for i in range(pending.size() - 1, -1, -1):
		var spell: Dictionary = pending[i]
		if tick >= spell.expires:
			emit_event("expire",spell.side,spell.id); pending.remove_at(i)
		elif apply_spell(spell.id,spell.side): pending.remove_at(i)
	var hits: Array[Dictionary] = []
	for u in units.duplicate():
		if u.hp <= 0: continue
		var cooldown_speed: float = (1.35 if test_human_special and u.side == 0 else 1.20) if test_order_speed and u.boost > 0.0 else 1.0
		u.cool = maxf(0.0,u.cool-STEP*cooldown_speed); u.boost = maxf(0.0,u.boost-STEP)
		u.formation = maxf(0.0,u.formation-STEP); u.command_tactic = maxf(0.0,u.command_tactic-STEP); u.death_tactic=maxf(0.0,u.death_tactic-STEP)
		if u.poison > 0.0:
			u.hp -= 5.0 * STEP; u.poison = maxf(0.0,u.poison-STEP)
		if u.hp <= 0: continue
		var allies := alive(u.side)
		var enemies := alive(1-u.side)
		if test_undead_links and u.card == "morden" and not test_morden_cast and u.cool <= 0.0 and souls >= 2*test_revive_cost and dead.size() >= 2:
			var count: int = 0
			while count < 3 and souls >= test_revive_cost and raise_one(u.side):
				souls -= test_revive_cost; count += 1
			if count > 0:
				test_morden_cast = true; u.cool = u.interval
				emit_event("morden_group_revive",u.side,u.card,float(count))
				continue
		if u.role == "raise" and u.cool <= 0.0 and souls >= test_revive_cost and raise_one(u.side):
			souls -= test_revive_cost; u.cool = 4.0; continue
		if u.role == "heal":
			var patient: Dictionary = {}
			for a in allies:
				if a.hp < a.max_hp and u.pos.distance_to(a.pos) <= u.range and (patient.is_empty() or a.hp/a.max_hp < patient.hp/patient.max_hp): patient = a
			if not patient.is_empty() and u.cool <= 0.0:
				var healing: float = u.dmg * (1.20 if test_leader_h == "high_priest" and u.side == 0 else 1.0)
				patient.hp = minf(patient.max_hp,patient.hp+healing); u.cool = u.interval; emit_event("heal",u.side,u.card,healing)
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
				var command_factor: float = (1.45 if test_human_support else 1.35) if u.command_tactic > 0.0 else 1.0
				for a in allies:
					if a.role == "command" and a.pos.distance_to(u.pos) < 5.0: command_factor=maxf(command_factor,1.25 if test_human_support else 1.15); break
				damage *= command_factor
			elif u.death_tactic > 0.0: damage *= 1.20
			if u.side == 0 and test_leader_h == "marshal":
				var near_count: int = 0
				for a in allies:
					if a.id != u.id and a.pos.distance_to(u.pos) <= 4.0: near_count += 1
				if near_count >= 2: damage *= 1.15
			if u.role == "spear" and target.role == "charge": damage *= 1.4
			hits.append({"target":target,"damage":damage,"side":u.side,"card":u.card,"poison":u.role=="plague","attacker_id":u.id,"role":u.role})
			u.cool = u.interval
	# 양쪽 공격은 같은 틱의 판정으로 처리한다.
	for h in hits:
		if test_leon_chain and h.side==0 and h.card=="leon" and test_leon_chain_count<2 and tick-test_leon_last_tick>=24:
			var hero: Dictionary={}
			for own in alive(0):
				if own.id==h.attacker_id:hero=own;break
			if not hero.is_empty():
				var chosen: Dictionary={}
				for a in alive(0):
					if a.id==hero.id or a.role!="charge" or a.cool<=STEP or a.pos.distance_to(hero.pos)>5.0:continue
					if a.pos.distance_to(h.target.pos)>a.range+1.0:continue
					if chosen.is_empty() or a.cool>chosen.cool or (a.cool==chosen.cool and a.id<chosen.id):chosen=a
				if not chosen.is_empty():
					var before:float=chosen.cool
					chosen.cool=maxf(STEP,chosen.cool-0.6)
					test_leon_chain_count+=1;test_leon_last_tick=tick
					emit_event("leon_chain",0,"leon",before-chosen.cool)
		var resolved: float = h.damage
		if test_human_links and h.side == 0 and h.card == "sword":
			for other in hits:
				if other.side == 0 and other.attacker_id != h.attacker_id and other.target.id == h.target.id and other.role in ["melee","spear","tank"]:
					resolved *= (1.15 if test_human_support else 1.10)
					emit_event("sword_cooperate",h.side,h.card,resolved-h.damage)
					break
		damage_unit(h.target,resolved,true)
		if h.poison: h.target.poison = maxf(h.target.poison,5.0 if test_leader_u == "plague" and h.side == 1 else 4.0)
		emit_event("hit",h.side,h.card,resolved)
	for i in range(units.size()-1,-1,-1):
		var u: Dictionary = units[i]
		if u.hp <= 0:
			emit_event("death",u.side,u.card)
			if u.side == 1 and not u.resurrected:
				dead.append(u.duplicate(true)); souls = mini(20,souls+1)
				if test_undead_links:
					for a in alive(1):
						if a.card == "soul" and a.pos.distance_to(u.pos) <= (6.0 if test_leader_u == "arch_necro" else 4.0) and souls < 20:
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
			if dist <= (5.0 if test_human_support else 3.0) and dist < best: cover = a; best = dist
		if not cover.is_empty():
			var redirected: float = damage * (0.35 if test_human_support else 0.20)
			damage_unit(cover,redirected,false)
			damage -= redirected
			emit_event("shield_cover",0,"shield",redirected)
	var actual := damage * (0.78 if u.role == "tank" else 1.0)
	if test_leader_h == "ironwall" and u.side == 0:
		if u.role == "tank": actual *= 0.85
		elif test_leader_broad and u.role in ["melee","spear"]:
			for a in alive(0):
				if a.id != u.id and a.role in ["tank","melee","spear"] and a.pos.distance_to(u.pos)<=4.0:
					actual *= 0.80; break
	if u.formation > 0.0: actual *= (0.60 if test_human_support else 0.70)
	if test_cohesion_guard > 0.0 and direct and u.side == 0 and u.hp > 0.0 and actual > damage*0.50:
		var allies_near: int=0
		for a in alive(0):
			if a.id!=u.id and a.pos.distance_to(u.pos)<=4.0: allies_near+=1
		if allies_near>=2:
			var before: float=actual
			actual=maxf(0.50*damage,actual*(1.0-test_cohesion_guard))
			emit_event("cohesion_guard",0,u.card,before-actual)
	var absorbed := minf(u.shield,actual)
	u.shield -= absorbed; u.hp -= actual-absorbed

func raise_one(side: int) -> bool:
	var stage: int = clampi(int(tick/120),0,2)
	if side != 1 or dead.is_empty() or units.size()+withdrawn.size() >= CAP or test_revived_in_act[stage]>=test_revive_per_act_cap: return false
	test_revived_in_act[stage]+=1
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
			for a in allies: a.shield = minf(60.0,a.shield+float(c[6])*(1.25 if test_human_special and side == 0 else 1.0))
		"boost":
			if allies.size() < 3: return false
			for a in allies: a.boost = maxf(a.boost,10.0 if test_human_special and side == 0 else 8.0)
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
			if souls < test_revive_cost or dead.is_empty(): return false
			var count := 0
			while count < 3 and souls >= test_revive_cost and raise_one(side):
				souls -= test_revive_cost; count += 1
			if count == 0: return false
		"tactic_ironwall":
			var frontline := []
			for a in allies:
				if a.role in ["tank","melee","spear"]: frontline.append(a)
			if frontline.size() < 2: return false
			frontline.sort_custom(func(a,b): return a.hp/a.max_hp < b.hp/b.max_hp if a.hp/a.max_hp != b.hp/b.max_hp else a.id < b.id)
			for i in range(mini(frontline.size(),4)): frontline[i].formation = maxf(frontline[i].formation,15.0 if test_human_support else 12.0)
		"tactic_command":
			var groups: Dictionary = {}
			for a in allies:
				if a.role in ["tank","melee","spear","ranged","charge"]:
					if not groups.has(a.role): groups[a.role]=[]
					groups[a.role].append(a)
			var best_group: Array = []
			for role in ["tank","melee","spear","ranged","charge"]:
				if groups.has(role) and groups[role].size()>best_group.size(): best_group=groups[role]
			if best_group.size()<2: return false
			for i in range(mini(best_group.size(),4)): best_group[i].command_tactic=maxf(best_group[i].command_tactic,10.0)
		"tactic_heal":
			var injured := []
			for a in allies:
				if a.hp<a.max_hp: injured.append(a)
			if injured.size()<2: return false
			injured.sort_custom(func(a,b): return a.hp/a.max_hp < b.hp/b.max_hp if a.hp/a.max_hp != b.hp/b.max_hp else a.id < b.id)
			for i in range(mini(injured.size(),3)): injured[i].hp=minf(injured[i].max_hp,injured[i].hp+40.0)
		"tactic_soul_shield":
			if allies.is_empty() or souls<1: return false
			allies.sort_custom(func(a,b): return a.hp/a.max_hp < b.hp/b.max_hp if a.hp/a.max_hp != b.hp/b.max_hp else a.id < b.id)
			var shielded := 0
			for a in allies:
				if shielded>=3 or souls<1: break
				if a.shield>=60.0: continue
				a.shield=minf(60.0,a.shield+35.0); souls-=1; shielded+=1
			if shielded==0: return false
		"tactic_death_pact":
			if souls < 1 or dead.is_empty() or allies.size()<2: return false
			var count := 0
			for a in allies:
				if count>=3: break
				a.death_tactic=maxf(a.death_tactic,8.0); count+=1
			souls-=1
		"tactic_life_drain":
			var injured := []
			for a in allies:
				if a.hp<a.max_hp: injured.append(a)
			if injured.is_empty(): return false
			injured.sort_custom(func(a,b): return a.hp/a.max_hp < b.hp/b.max_hp if a.hp/a.max_hp != b.hp/b.max_hp else a.id < b.id)
			var target: Dictionary = {}
			for a in enemies:
				if a.shield<(19.5 if a.role=="tank" else 25.0): target=a; break
			if target.is_empty(): return false
			var before: float=target.hp
			damage_unit(target,25.0)
			var recovered: float=maxf(0.0,before-maxf(0.0,target.hp))
			var patient: Dictionary=injured[0]
			patient.hp=minf(patient.max_hp,patient.hp+recovered)
		"tactic_retreat":
			if tick>=240 or tick%120<64 or score(side)>=score(1-side)*0.90:return false
			var injured: Array[Dictionary]=[]
			for a in allies:
				if a.hp/a.max_hp<=0.70 and a.poison<=0.0 and not retreated_ids.has(a.id):injured.append(a)
			if injured.is_empty(): return false
			injured.sort_custom(func(a,b):return a.hp/a.max_hp<b.hp/b.max_hp if a.hp/a.max_hp!=b.hp/b.max_hp else a.id<b.id)
			for i in range(mini(2,injured.size())):
				var a: Dictionary=injured[i]
				retreated_ids[a.id]=true
				a.return_tick=(int(tick/120)+1)*120
				for x in range(units.size()-1,-1,-1):
					if units[x].id==a.id:units.remove_at(x);break
				withdrawn.append(a)
				emit_event("retreat_withdraw",side,a.card,a.hp)
			retreat_peak_total=maxi(retreat_peak_total,units.size()+withdrawn.size())
		_: return false
	emit_event("spell",side,id)
	if test_leader_affinity: apply_leader_affinity(id,side)
	return true


# Review-only leader passive, healing one injured ally periodically even without a priest card.
func test_leader_passive_support() -> void:
	if not test_leader_broad or test_leader_h != "high_priest" or tick%12!=0: return
	var allies:=alive(0)
	if allies.size()<2:return
	var patient: Dictionary={}
	for a in allies:
		if a.hp<a.max_hp and (patient.is_empty() or a.hp/a.max_hp < patient.hp/patient.max_hp):patient=a
	if not patient.is_empty():
		var amount: float=minf(15.0,patient.max_hp-patient.hp)
		patient.hp+=amount; emit_event("leader_passive_heal",0,"high_priest",amount)

# Deterministic once/match active candidates, identical condition checks for corresponding faction.
func test_leader_actives() -> void:
	if not test_h_leader_cast and test_leader_h != "":
		var allies := alive(0)
		if test_leader_h == "marshal" and allies.size() >= 5 and not alive(1).is_empty():
			for a in allies: a.boost = maxf(a.boost,8.0)
			test_h_leader_cast = true
			emit_event("leader_active",0,"marshal",float(allies.size()))
		elif test_leader_h == "ironwall":
			var tanks: Array[Dictionary] = []
			var triggered := false
			for a in allies:
				if a.role == "tank" or (test_leader_broad and a.role in ["melee","spear"]):
					tanks.append(a)
					if a.hp/a.max_hp <= 0.7: triggered = true
			if triggered:
				var count := 0
				for a in tanks:
					if count >= (4 if test_leader_broad else 3): break
					a.shield = minf(60.0,a.shield+(48.0 if test_leader_broad else 38.0)); count += 1
				test_h_leader_cast = true
				emit_event("leader_active",0,"ironwall",float(count))
		elif test_leader_h == "high_priest":
			var patients: Array[Dictionary] = []
			for a in allies:
				if a.hp/a.max_hp <= 0.8 or a.poison > 0.0: patients.append(a)
			if patients.size() >= 2:
				var count := 0
				for a in patients:
					if count >= (4 if test_leader_broad else 3): break
					a.hp = minf(a.max_hp,a.hp+(45.0 if test_leader_broad else 25.0)); a.poison = 0.0; count += 1
				test_h_leader_cast = true
				emit_event("leader_active",0,"high_priest",float(count))
	if not test_u_leader_cast and test_leader_u != "":
		if test_leader_u == "immortal" and souls >= 2*test_revive_cost and dead.size() >= 2:
			var count := 0
			while count < 2 and souls >= test_revive_cost and raise_one(1):
				souls -= test_revive_cost; count += 1
			if count > 0:
				test_u_leader_cast = true
				emit_event("leader_active",1,"immortal",float(count))
		elif test_leader_u == "arch_necro" and souls >= 3 and units.size()+withdrawn.size() < CAP:
			for a in alive(1):
				if a.card in ["necromancer","lich"]:
					spawn("bones",1,2,true,a.pos)
					souls -= 3; test_u_leader_cast = true
					emit_event("leader_active",1,"arch_necro",1.0)
					break
		elif test_leader_u == "plague":
			var infected: Array[Dictionary] = []
			var living := alive(0)
			for a in living:
				if a.poison > 0.0: infected.append(a)
			if infected.size() >= 2:
				var count := 0
				for a in living:
					if count >= 3: break
					if a.poison > 0.0: continue
					for origin in infected:
						if origin.pos.distance_to(a.pos) <= 4.0:
							a.poison = 4.0; count += 1; break
				if count > 0:
					test_u_leader_cast = true
					emit_event("leader_active",1,"plague",float(count))


# Role-family matching only, once per act/side, no specific unit pair or extra resource.
func apply_leader_affinity(id:String,side:int)->void:
	if side==1 and test_affinity_human_only:return
	var act:int=clampi(int(tick/120),0,2)
	if affinity_used_act[side]==act:return
	var amount:float=0.0
	var count:int=0
	var allies:=alive(side)
	if side==0 and test_leader_h=="marshal" and id in ["order","kings_command"]:
		for a in allies:
			if count>=4:break
			if a.boost>0.0:a.boost+=2.0;amount+=2.0;count+=1
			elif a.command_tactic>0.0:a.command_tactic+=2.0;amount+=2.0;count+=1
	elif side==0 and test_leader_h=="ironwall" and id in ["bless","ironwall_formation"]:
		for a in allies:
			if count>=3:break
			if a.role not in ["tank","spear","melee"]:continue
			if a.formation>0.0:a.formation+=2.0;amount+=2.0;count+=1
			elif a.shield>0.0 and a.shield<60.0:
				var add:float=minf(8.0,60.0-a.shield);a.shield+=add;amount+=add;count+=1
	elif side==0 and test_leader_h=="high_priest" and id in ["cleanse","emergency_healing"]:
		allies.sort_custom(func(a,b):return a.hp/a.max_hp<b.hp/b.max_hp if a.hp/a.max_hp!=b.hp/b.max_hp else a.id<b.id)
		for a in allies:
			if count>=2:break
			if a.hp>=a.max_hp:continue
			var add:float=minf(10.0,a.max_hp-a.hp);a.hp+=add;amount+=add;count+=1
	elif side==1 and test_leader_u=="immortal" and id in ["revive","death_pact"]:
		for a in allies:
			if count>=2:break
			if id=="revive" and a.resurrected and a.hp<a.max_hp:
				var add:float=minf(10.0,a.max_hp-a.hp);a.hp+=add;amount+=add;count+=1
			elif id=="death_pact" and a.death_tactic>0.0:a.death_tactic+=2.0;amount+=2.0;count+=1
	elif side==1 and test_leader_u=="arch_necro" and id in ["soul_shield","life_drain"]:
		for a in allies:
			if count>=2:break
			if id=="soul_shield" and a.shield>0.0 and a.shield<60.0:
				var add:float=minf(8.0,60.0-a.shield);a.shield+=add;amount+=add;count+=1
			elif id=="life_drain" and a.hp<a.max_hp:
				var add:float=minf(8.0,a.max_hp-a.hp);a.hp+=add;amount+=add;count+=1
	elif side==1 and test_leader_u=="plague" and id=="mist":
		for a in alive(0):
			if count>=3:break
			if a.poison>0.0 and a.poison<7.0:
				a.poison=minf(7.0,a.poison+1.0);amount+=1.0;count+=1
	if amount>0.0:
		affinity_used_act[side]=act
		emit_event("leader_affinity",side,id,amount)

func result() -> Dictionary:
	var h := score(0); var u := score(1)
	return {"seconds":tick*STEP,"winner":"인간" if h>u else ("언데드" if u>h else "무승부"),"human":h,"undead":u,"stages":stages.duplicate(true),"events":events.size(),"peak_units":peak_units}
