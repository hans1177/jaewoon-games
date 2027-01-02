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
# Single integrated review profile from #23747 and earlier tested #23686; default ON.
# No stat-scale knob: exact existing CARDS rows determine every normal spawn.
const TEST_ORDER_SPEED := true
const TEST_HUMAN_LINKS := true
const TEST_UNDEAD_LINKS := true
var test_morden_cast := false
const TEST_LEON_CHAIN := true
var test_leon_chain_count: int = 0
var test_leon_last_tick: int = -10000
# Approved candidate family: conditional support, one leader passive and one active.
const TEST_HUMAN_SUPPORT := true
const TEST_LEADER_BROAD := true
const TEST_COHESION_GUARD := 0.15
var magic_lock_until: Array[int] = [-1,-1]
const TEST_REVIVE_COST := 3
const TEST_REVIVE_PER_ACT_CAP := 3
var test_revived_in_act: Array[int] = [0,0,0]
# Review-only leader and faction special candidates. Base unit stats unchanged.
var test_leader_h := ""
var test_leader_u := ""
const TEST_HUMAN_SPECIAL := true
var test_h_leader_cast := false
var test_u_leader_cast := false

# Keep the public begin/step/result interface, add an optional explicit choice for each leader.
var match_points: Array[int] = [0,0]
var locked_winner: int = -1
var decided_act: int = 0
var visual_act_count: int = 0 # legacy result field: always zero in immediate-finish rule
var outcome_resolution: String = "pending"
var tiebreak_used: bool = false

func begin(human: Array, undead: Array, human_leader: String = "marshal", undead_leader: String = "immortal") -> String:
	var error := Cards.validate(human, 0)
	if error == "": error = Cards.validate(undead, 1)
	if error != "": return error
	if not Cards.validate_leader(human_leader,0) or not Cards.validate_leader(undead_leader,1): return "리더 종족 또는 ID 오류"
	test_leader_h=human_leader;test_leader_u=undead_leader
	units.clear(); dead.clear(); events.clear(); stages.clear(); pending.clear()
	decks = [human.duplicate(), undead.duplicate()]
	tick = 0; next_id = 0; souls = 0; finished = false; peak_units = 0
	test_morden_cast = false
	test_leon_chain_count=0;test_leon_last_tick=-10000
	test_revived_in_act = [0,0,0]
	magic_lock_until=[-1,-1]
	test_h_leader_cast = false; test_u_leader_cast = false
	match_points=[0,0];locked_winner=-1;decided_act=0;visual_act_count=0;outcome_resolution="pending";tiebreak_used=false
	emit_event("leader_selected",0,test_leader_h)
	emit_event("leader_selected",1,test_leader_u)
	return ""

func alive(side: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for u in units:
		if u.side == side and u.hp > 0.0: result.append(u)
	return result

func emit_event(kind: String, side: int, id: String, magnitude: float = 0.0) -> void:
	if finished:return
	events.append({"tick": tick, "kind": kind, "side": side, "card": id, "value": magnitude})

func spawn(id: String, side: int, slot: int, resurrected: bool = false, death_pos: Vector2 = Vector2.ZERO, summoned: bool = false) -> void:
	var c: Array = Cards.CARDS[id]
	for i in range(1 if resurrected or summoned else int(c[4])):
		if units.size() >= CAP: return
		next_id += 1
		var lane := float(slot - 2) * 2.1 + float(i - 1) * 0.55
		units.append({"id":next_id,"card":id,"side":side,"role":c[3],"hp":float(c[5])*((0.66 if test_leader_u == "immortal" else 0.60) if resurrected else 1.0),"max_hp":float(c[5]),"dmg":float(c[6]),"range":float(c[7]),"interval":float(c[8]),"cool":0.0,"pos":death_pos if resurrected or summoned else Vector2(-12.0 if side == 0 else 12.0,lane),"shield":0.0,"boost":0.0,"poison":0.0,"formation":0.0,"bound_until":-1,"silenced_until":-1,"charge_until":-1,"resurrected":resurrected or summoned,"summoned":summoned})
		peak_units = maxi(peak_units,units.size())
		emit_event("spawn",side,id)
		if resurrected and side==1 and test_leader_u=="immortal":emit_event("leader_passive",1,"immortal",float(c[5])*0.06)

func score(side: int) -> float:
	var value := 0.0
	for u in alive(side):
		value += u.hp + u.shield * 0.5
	return value

func step() -> void:
	if finished: return
	if tick%120==0:
		var start_act:=int(tick/120)+1
		emit_event("act_start",-1,"act_"+str(start_act),float(start_act))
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
		elif magic_lock_until[spell.side]>tick and is_magic_spell(spell.id):
			if int(spell.get("silence_notified_until",-1))!=magic_lock_until[spell.side]:
				spell.silence_notified_until=magic_lock_until[spell.side]
				emit_event("spell_delayed_silence",spell.side,spell.id)
		elif apply_spell(spell.id,spell.side): pending.remove_at(i)
	var hits: Array[Dictionary] = []
	for u in units.duplicate():
		if u.hp <= 0: continue
		var cooldown_speed: float = (1.35 if TEST_HUMAN_SPECIAL and u.side == 0 else 1.20) if TEST_ORDER_SPEED and u.boost > 0.0 else 1.0
		u.cool = maxf(0.0,u.cool-STEP*cooldown_speed); u.boost = maxf(0.0,u.boost-STEP)
		u.formation = maxf(0.0,u.formation-STEP)
		if u.poison > 0.0:
			u.hp -= 5.0 * STEP; u.poison = maxf(0.0,u.poison-STEP)
		if u.hp <= 0: continue
		var allies := alive(u.side)
		var enemies := alive(1-u.side)
		if TEST_UNDEAD_LINKS and u.card == "morden" and int(u.silenced_until)<=tick and not test_morden_cast and u.cool <= 0.0 and souls >= 2*TEST_REVIVE_COST and dead.size() >= 2:
			var count: int = 0
			while count < 3 and souls >= TEST_REVIVE_COST and raise_one(u.side):
				souls -= TEST_REVIVE_COST; count += 1
			if count > 0:
				test_morden_cast = true; u.cool = u.interval
				emit_event("morden_group_revive",u.side,u.card,float(count))
				continue
		if u.role == "raise" and int(u.silenced_until)<=tick and u.cool <= 0.0 and souls >= TEST_REVIVE_COST and raise_one(u.side):
			souls -= TEST_REVIVE_COST; u.cool = 4.0; continue
		if u.role == "heal":
			if int(u.silenced_until)>tick:continue
			var patient: Dictionary = {}
			for a in allies:
				if a.hp < a.max_hp and u.pos.distance_to(a.pos) <= u.range and (patient.is_empty() or a.hp/a.max_hp < patient.hp/patient.max_hp): patient = a
			if not patient.is_empty() and u.cool <= 0.0:
				# 대사제 has one passive: independent periodic support, no second +20% healer buff.
				var healing: float = u.dmg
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
			if int(u.bound_until)>tick:continue
			var speed := 3.8 if u.role == "charge" else (1.9 if u.role == "tank" else 2.7)
			u.pos = u.pos.move_toward(target.pos, minf(speed * STEP,dist-u.range))
		elif u.cool <= 0.0:
			var damage: float = u.dmg * (1.2 if u.boost > 0.0 and not TEST_ORDER_SPEED else 1.0)
			if u.side == 0:
				var command_factor: float = 1.0
				for a in allies:
					if a.role == "command" and int(a.silenced_until)<=tick and a.pos.distance_to(u.pos) < 5.0: command_factor=maxf(command_factor,1.25 if TEST_HUMAN_SUPPORT else 1.15); break
				damage *= command_factor
			if u.side == 0 and test_leader_h == "marshal":
				var near_count: int = 0
				for a in allies:
					if a.id != u.id and a.pos.distance_to(u.pos) <= 4.0: near_count += 1
				if near_count >= 2:
					var before: float=damage
					damage*=1.15
					emit_event("leader_passive",0,"marshal",damage-before)
			if u.role == "spear" and target.role == "charge": damage *= 1.4
			if u.role=="charge" and int(u.charge_until)>tick and int(u.bound_until)<=tick:
				u.charge_until=-1;damage*=1.60;emit_event("special_effect",u.side,"cavalry_charge",damage)
			hits.append({"target":target,"damage":damage,"side":u.side,"card":u.card,"poison":u.role=="plague" and int(u.silenced_until)<=tick,"attacker_id":u.id,"role":u.role})
			u.cool = u.interval
	# 양쪽 공격은 같은 틱의 판정으로 처리한다.
	for h in hits:
		if TEST_LEON_CHAIN and h.side==0 and h.card=="leon" and test_leon_chain_count<2 and tick-test_leon_last_tick>=24:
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
		if TEST_HUMAN_LINKS and h.side == 0 and h.card == "sword":
			for other in hits:
				if other.side == 0 and other.attacker_id != h.attacker_id and other.target.id == h.target.id and other.role in ["melee","spear","tank"]:
					resolved *= (1.15 if TEST_HUMAN_SUPPORT else 1.10)
					emit_event("sword_cooperate",h.side,h.card,resolved-h.damage)
					break
		damage_unit(h.target,resolved,true)
		if h.poison:
			var old_poison: float=h.target.poison
			h.target.poison=maxf(old_poison,5.0 if test_leader_u=="plague" and h.side==1 else 4.0)
			if test_leader_u=="plague" and h.side==1 and h.target.poison>maxf(old_poison,4.0):emit_event("leader_passive",1,"plague",h.target.poison-maxf(old_poison,4.0))
		emit_event("hit",h.side,h.card,resolved)
	for i in range(units.size()-1,-1,-1):
		var u: Dictionary = units[i]
		if u.hp <= 0:
			emit_event("death",u.side,u.card)
			if u.side == 1 and not u.resurrected:
				dead.append(u.duplicate(true)); souls = mini(20,souls+1)
				if TEST_UNDEAD_LINKS:
					for a in alive(1):
						if a.card == "soul" and int(a.silenced_until)<=tick and a.pos.distance_to(u.pos) <= (6.0 if test_leader_u == "arch_necro" else 4.0) and souls < 20:
							souls += 1; emit_event("soul_collected",1,"soul",1.0)
							if test_leader_u=="arch_necro" and a.pos.distance_to(u.pos)>4.0:emit_event("leader_passive",1,"arch_necro",1.0)
							break
			units.remove_at(i)
	tick += 1
	if tick % 120 == 0: record_act(score(0),score(1),int(tick/120))
	# record_act completes immediately when a second win is scored, or at final act.

func damage_unit(u: Dictionary, damage: float, direct: bool = false) -> void:
	if TEST_HUMAN_LINKS and direct and u.side == 0 and u.role in ["ranged","heal"] and u.hp > 0.0:
		var cover: Dictionary = {}
		var best: float = INF
		for a in alive(0):
			if a.card != "shield" or a.pos.x <= u.pos.x: continue
			var dist: float = a.pos.distance_to(u.pos)
			if dist <= (5.0 if TEST_HUMAN_SUPPORT else 3.0) and dist < best: cover = a; best = dist
		if not cover.is_empty():
			var redirected: float = damage * (0.35 if TEST_HUMAN_SUPPORT else 0.20)
			damage_unit(cover,redirected,false)
			damage -= redirected
			emit_event("shield_cover",0,"shield",redirected)
	var actual := damage * (0.78 if u.role == "tank" else 1.0)
	if test_leader_h == "ironwall" and u.side == 0:
		var before: float=actual
		if u.role == "tank": actual *= 0.85
		elif TEST_LEADER_BROAD and u.role in ["melee","spear"]:
			for a in alive(0):
				if a.id != u.id and a.role in ["tank","melee","spear"] and a.pos.distance_to(u.pos)<=4.0:
					actual *= 0.80; break
		if actual<before:emit_event("leader_passive",0,"ironwall",before-actual)
	if u.formation > 0.0: actual *= (0.60 if TEST_HUMAN_SUPPORT else 0.70)
	if TEST_COHESION_GUARD > 0.0 and direct and u.side == 0 and u.hp > 0.0 and actual > damage*0.50:
		var allies_near: int=0
		for a in alive(0):
			if a.id!=u.id and a.pos.distance_to(u.pos)<=4.0: allies_near+=1
		if allies_near>=2:
			var before: float=actual
			actual=maxf(0.50*damage,actual*(1.0-TEST_COHESION_GUARD))
			emit_event("cohesion_guard",0,u.card,before-actual)
	var absorbed := minf(u.shield,actual)
	u.shield -= absorbed; u.hp -= actual-absorbed

func raise_one(side: int) -> bool:
	var stage: int = clampi(int(tick/120),0,2)
	if side != 1 or dead.is_empty() or units.size() >= CAP or test_revived_in_act[stage]>=TEST_REVIVE_PER_ACT_CAP: return false
	test_revived_in_act[stage]+=1
	var previous: Dictionary = dead.pop_front()
	spawn(previous.card,side,2,true,previous.pos)
	emit_event("revive",side,previous.card)
	return true

func is_magic_spell(id:String)->bool:
	if not Cards.CARDS.has(id):return false
	return Cards.CARDS[id][3] in ["shield","blast","poison","cleanse","revive","tactic_bone_prison","tactic_plague_spread","tactic_skeleton_legion","tactic_earthquake","tactic_silence"]

func apply_spell(id: String, side: int) -> bool:
	var c: Array = Cards.CARDS[id]
	var allies := alive(side); var enemies := alive(1-side)
	var effect: String = c[3]
	match effect:
		"shield":
			if allies.is_empty(): return false
			for a in allies: a.shield = minf(60.0,a.shield+float(c[6])*(1.25 if TEST_HUMAN_SPECIAL and side == 0 else 1.0))
		"boost":
			if allies.size() < 3: return false
			for a in allies: a.boost = maxf(a.boost,10.0 if TEST_HUMAN_SPECIAL and side == 0 else 8.0)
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
			if souls < TEST_REVIVE_COST or dead.is_empty(): return false
			var count := 0
			while count < 3 and souls >= TEST_REVIVE_COST and raise_one(side):
				souls -= TEST_REVIVE_COST; count += 1
			if count == 0: return false
		"tactic_ironwall":
			var frontline := []
			for a in allies:
				if a.role in ["tank","melee","spear"]: frontline.append(a)
			if frontline.size() < 2: return false
			frontline.sort_custom(func(a,b): return a.hp/a.max_hp < b.hp/b.max_hp if a.hp/a.max_hp != b.hp/b.max_hp else a.id < b.id)
			for i in range(mini(frontline.size(),4)): frontline[i].formation = maxf(frontline[i].formation,15.0 if TEST_HUMAN_SUPPORT else 12.0)
		"tactic_recharge":
			if enemies.is_empty():return false
			var mounted: Array[Dictionary]=[]
			for a in allies:
				if a.role=="charge" and int(a.charge_until)<=tick and int(a.bound_until)<=tick:mounted.append(a)
			if mounted.is_empty():return false
			mounted.sort_custom(func(a,b):return a.pos.x>b.pos.x if a.pos.x!=b.pos.x else a.id<b.id)
			for i in range(mini(2,mounted.size())):
				var a:Dictionary=mounted[i]
				a.charge_until=tick+32;a.cool=minf(a.cool,STEP)
		"tactic_arrow_rain":
			var back: Array[Dictionary]=[]
			for e in enemies:
				if e.role in ["ranged","heal","raise","command","soul"] or float(e.range)>=4.0:back.append(e)
			if back.size()<2:return false
			back.sort_custom(func(a,b):return a.pos.x>b.pos.x if a.pos.x!=b.pos.x else a.id<b.id)
			for i in range(mini(4,back.size())):damage_unit(back[i],float(c[6]),false)
			emit_event("special_effect",side,id,float(mini(4,back.size())))
		"tactic_bone_prison":
			var mounted: Array[Dictionary]=[]
			for e in enemies:
				if e.role=="charge" and int(e.bound_until)<=tick:mounted.append(e)
			if mounted.is_empty():return false
			mounted.sort_custom(func(a,b):return a.pos.x>b.pos.x if a.pos.x!=b.pos.x else a.id<b.id)
			for i in range(mini(2,mounted.size())):
				var e:Dictionary=mounted[i]; e.bound_until=tick+24;e.charge_until=-1
			emit_event("special_effect",side,id,float(mini(2,mounted.size())))
		"tactic_plague_spread":
			var infected: Array[Dictionary]=[]
			var targets: Array[Dictionary]=[]
			for e in enemies:
				if e.poison>0.0:infected.append(e)
			if infected.is_empty():return false
			for e in enemies:
				if e.poison>0.0:continue
				for v in infected:
					if e.pos.distance_to(v.pos)<=4.0:targets.append(e);break
			if targets.is_empty():return false
			targets.sort_custom(func(a,b):return a.id<b.id)
			for i in range(mini(4,targets.size())):targets[i].poison=6.0
			emit_event("special_effect",side,id,float(mini(4,targets.size())))
		"tactic_skeleton_legion":
			if souls<3 or units.size()+3>CAP:return false
			souls-=3
			for i in range(3):
				spawn("bones",side,2,false,Vector2(12.0,float(i-1)*0.65),true)
			emit_event("special_effect",side,id,3.0)
		"tactic_earthquake":
			# Disperse a genuine compact wall (no hidden damage or shield removal).
			var wall:Dictionary={}
			var largest:=0
			for e in enemies:
				if e.role!="tank" and e.formation<=0.0:continue
				var count:=0
				for v in enemies:
					if v.pos.distance_to(e.pos)<=3.0:count+=1
				if count>largest:largest=count;wall=e
			if largest<2 or wall.is_empty():return false
			var center:Vector2=wall.pos
			var cluster: Array[Dictionary]=[]
			for e in enemies:
				if e.pos.distance_to(center)<=3.0:cluster.append(e)
			cluster.sort_custom(func(a,b):return a.pos.distance_squared_to(center)<b.pos.distance_squared_to(center) if a.pos.distance_squared_to(center)!=b.pos.distance_squared_to(center) else a.id<b.id)
			for i in range(mini(4,cluster.size())):
				var e:Dictionary=cluster[i]
				var delta:Vector2=e.pos-center
				if delta.length()<0.001:delta=Vector2(0.0,1.0 if int(e.id)%2==0 else -1.0)
				var shifted:Vector2=e.pos+delta.normalized()*2.0
				e.pos=Vector2(clampf(shifted.x,-12.0,12.0),clampf(shifted.y,-5.5,5.5))
				e.formation=0.0
			emit_event("special_effect",side,id,float(mini(4,cluster.size())))
		"tactic_silence":
			# One bounded anti-caster effect. Leadership outside deck stays active.
			if magic_lock_until[1-side]>tick:return false
			var casters: Array[Dictionary]=[]
			var has_magic_pending:=false
			for e in enemies:
				if e.role in ["heal","raise","command","soul","plague"] and int(e.silenced_until)<=tick:casters.append(e)
			for spell in pending:
				if spell.side==1-side and is_magic_spell(spell.id):has_magic_pending=true;break
			if casters.is_empty() and not has_magic_pending:return false
			casters.sort_custom(func(a,b):return a.id<b.id)
			for i in range(mini(2,casters.size())):casters[i].silenced_until=tick+24
			magic_lock_until[1-side]=tick+16
			emit_event("special_effect",side,id,float(mini(2,casters.size())))
		_: return false
	emit_event("spell",side,id)
	return true


# Review-only leader passive, healing one injured ally periodically even without a priest card.
func test_leader_passive_support() -> void:
	if not TEST_LEADER_BROAD or test_leader_h != "high_priest" or tick%12!=0: return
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
				if a.role == "tank" or (TEST_LEADER_BROAD and a.role in ["melee","spear"]):
					tanks.append(a)
					if a.hp/a.max_hp <= 0.7: triggered = true
			if triggered:
				var count := 0
				for a in tanks:
					if count >= (4 if TEST_LEADER_BROAD else 3): break
					a.shield = minf(60.0,a.shield+(48.0 if TEST_LEADER_BROAD else 38.0)); count += 1
				test_h_leader_cast = true
				emit_event("leader_active",0,"ironwall",float(count))
		elif test_leader_h == "high_priest":
			var patients: Array[Dictionary] = []
			for a in allies:
				if a.hp/a.max_hp <= 0.8 or a.poison > 0.0: patients.append(a)
			if patients.size() >= 2:
				var count := 0
				for a in patients:
					if count >= (4 if TEST_LEADER_BROAD else 3): break
					a.hp = minf(a.max_hp,a.hp+(45.0 if TEST_LEADER_BROAD else 25.0)); a.poison = 0.0; count += 1
				test_h_leader_cast = true
				emit_event("leader_active",0,"high_priest",float(count))
	if not test_u_leader_cast and test_leader_u != "":
		if test_leader_u == "immortal" and souls >= 2*TEST_REVIVE_COST and dead.size() >= 2:
			var count := 0
			while count < 2 and souls >= TEST_REVIVE_COST and raise_one(1):
				souls -= TEST_REVIVE_COST; count += 1
			if count > 0:
				test_u_leader_cast = true
				emit_event("leader_active",1,"immortal",float(count))
		elif test_leader_u == "arch_necro" and souls >= 3 and units.size() < CAP:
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



# At the exact act boundary close pending cards first, then end the act.
# Spell success/invalid remain the existing canonical "spell"/"expire" kinds.
# No target that never becomes valid in the act yields one expire, not one per tick.
func expire_at_boundary() -> void:
	for i in range(pending.size()-1,-1,-1):
		var spell:Dictionary=pending[i]
		if tick>=int(spell.expires):
			emit_event("expire",spell.side,spell.id)
			pending.remove_at(i)

# Owner-confirmed two points ends the match immediately. Director-candidate tie
# rule: after 3 played acts without two wins, compare final remaining power.
# For drawn first/second acts, continue only while no two-win result exists.
func record_act(h: float, u: float, act: int) -> void:
	if finished or act!=stages.size()+1 or act<1 or act>3:return
	expire_at_boundary()
	var act_winner: int=0 if h>u else (1 if u>h else -1)
	if act_winner>=0:match_points[act_winner]+=1
	var terminal:=false
	if match_points.max()>=2:
		locked_winner=act_winner
		decided_act=act
		outcome_resolution="two_act_wins"
		terminal=true
	elif act==3:
		# Director-approved test candidate; owner has not separately resolved draw edges.
		tiebreak_used=true
		locked_winner=0 if h>u else (1 if u>h else -1)
		decided_act=act
		outcome_resolution="remaining_power" if locked_winner>=0 else "remaining_power_draw"
		terminal=true
	stages.append({"act":act,"human":h,"undead":u,"souls":souls,"act_winner":act_winner,"points":match_points.duplicate(),"visual_only":false,"match_locked":terminal})
	emit_event("act_end",act_winner,"act_"+str(act),0.0 if act_winner<0 else 1.0)
	if terminal:
		# All actual pending cards should expire at this boundary; no extra deployment or event.
		assert(pending.is_empty())
		emit_event("match_decided",locked_winner,"act_"+str(act),float(match_points.max()))
		finished=true

func result() -> Dictionary:
	var h:=score(0);var u:=score(1)
	var winner:String="인간" if locked_winner==0 else ("언데드" if locked_winner==1 else ("무승부" if finished else "진행중"))
	return {"seconds":tick*STEP,"winner":winner,"human":h,"undead":u,"stages":stages.duplicate(true),"events":events.size(),"peak_units":peak_units,
		"match_points":match_points.duplicate(),"decided_act":decided_act,"visual_act_count":visual_act_count,
		"provisional_tie":false,"tie_break_candidate":tiebreak_used,"outcome_resolution":outcome_resolution,
		"survivor_winner_diagnostic":"인간" if h>u else ("언데드" if u>h else "무승부")}
