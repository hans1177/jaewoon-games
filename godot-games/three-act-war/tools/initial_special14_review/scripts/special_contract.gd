extends SceneTree
const C=preload("res://scripts/cards.gd")
const O=preload("res://scripts/cards_original.gd")
const B=preload("res://scripts/battle.gd")
var checks:Dictionary={}
func expect(k:String,b:bool)->void:checks[k]=b
func fresh(hl:String="marshal",ul:String="immortal")->RefCounted:
	var b=B.new();b.begin(C.HUMAN_DECK,C.UNDEAD_DECK,hl,ul);return b
func add(b,id:String,side:int,pos:Vector2)->Dictionary:
	var n:int=b.units.size();b.spawn(id,side,2,true,pos)
	var u:Dictionary=b.units[n];u.hp=u.max_hp;u.resurrected=false;return u
func _initialize()->void:
	var oldsame:=true
	for id in O.CARDS:
		if C.CARDS[id]!=O.CARDS[id]:oldsame=false
	var actual:=[]
	for id in C.CARDS:
		if int(C.CARDS[id][4])==0:actual.append(id)
	expect("exact 26 old card rows and 14 initial specials",oldsame and C.CARDS.size()==34 and actual.size()==14 and not C.CARDS.has("tactical_retreat"))
	var ids:=["ironwall_formation","cavalry_charge","arrow_rain","bone_prison","plague_spread","skeleton_legion","earthquake","silence"]
	for id in ids:expect("initial_"+id,id in actual)
	var b:=fresh()
	for id in ids:
		var s:int=int(C.CARDS[id][0]);expect("absent_target_no_cast_"+id,not b.apply_spell(id,0 if s<0 else s))
	var s:=add(b,"shield",0,Vector2.ZERO);var t:=add(b,"sword",0,Vector2(0.5,0.0))
	expect("ironwall existing support",b.apply_spell("ironwall_formation",0) and s.formation==15.0 and t.formation==15.0)
	var mounted:=add(b,"cavalry",0,Vector2(0.6,0.0));var m2:=add(b,"cavalry",0,Vector2(0.8,0.0));var m3:=add(b,"cavalry",0,Vector2(0.1,0.0))
	var enemy:=add(b,"bone_shield",1,Vector2(1.2,0.0));mounted.cool=1.0;m2.cool=1.0;m3.cool=1.0
	expect("cavalry max2 next strike",b.apply_spell("cavalry_charge",0) and mounted.charge_until==32 and m2.charge_until==32 and m3.charge_until<=0 and mounted.cool==0.25)
	expect("prison cancels two recharge and no stacking",b.apply_spell("bone_prison",1) and m2.bound_until==24 and mounted.bound_until==24 and mounted.charge_until==-1 and m2.charge_until==-1)
	b=fresh()
	var front:=add(b,"bone_shield",1,Vector2(0,0));var e1:=add(b,"bone_archer",1,Vector2(4,0));var e2:=add(b,"lich",1,Vector2(4,1))
	var orig:float=front.hp;var hp1:float=e1.hp;var hp2:float=e2.hp
	expect("arrow rain back only",b.apply_spell("arrow_rain",0) and e1.hp==hp1-38.0 and absf(e2.hp-(hp2-38.0))<0.0001 and front.hp==orig)
	b=fresh();s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(3.0,0));var far:=add(b,"sword",0,Vector2(6.0,0));s.poison=3.0
	expect("plague one hop no same-cast recursion",b.apply_spell("plague_spread",1) and t.poison==6.0 and far.poison==0.0)
	b=fresh();b.souls=2
	expect("legion requires3 souls",not b.apply_spell("skeleton_legion",1))
	b.souls=3;expect("legion 3 fresh nonrecyclable original skeletons",b.apply_spell("skeleton_legion",1) and b.units.size()==3 and b.souls==0 and b.dead.is_empty() and b.test_revived_in_act==[0,0,0])
	var every:=true
	for u in b.units:
		if not u.summoned or not u.resurrected or u.hp!=C.CARDS.bones[5] or u.dmg!=C.CARDS.bones[6]:every=false
	expect("summons base stats and no revive passive",every)
	b=fresh();s=add(b,"shield",0,Vector2.ZERO);t=add(b,"sword",0,Vector2(0.5,0.0));s.formation=12.0;t.formation=12.0;s.shield=38.0
	var p:Vector2=t.pos
	expect("earthquake disperses and breaks formation but not shield",b.apply_spell("earthquake",1) and s.formation==0.0 and t.formation==0.0 and t.pos.distance_to(p)>1.9 and s.shield==38.0)
	b=fresh();e1=add(b,"necromancer",1,Vector2(0,1));e2=add(b,"lich",1,Vector2(0,2));var e3:=add(b,"morden",1,Vector2(0,3))
	b.pending.append({"id":"revive","side":1,"expires":120})
	expect("silence two caster 6s + magic4s",b.apply_spell("silence",0) and e1.silenced_until==24 and e2.silenced_until==24 and e3.silenced_until==-1 and b.magic_lock_until[1]==16 and not b.apply_spell("silence",0))
	b.tick=7;b.step()
	expect("magic pending delayed not erased",b.pending.size()==1 and b.events.filter(func(e):return e.kind=="spell_delayed_silence").size()==1)
	var combos:=true
	for a in [-1,0,1]:
		for z in [-1,0,1]:
			for e in [-1,0,1]:
				b=fresh();var vals:=[a,z,e]
				for i in 3:
					b.tick=(i+1)*120;b.record_act(1.0 if vals[i]==0 else 0.0,1.0 if vals[i]==1 else 0.0,i+1)
				b.finished=true
				var r:Dictionary=b.result()
				var expected:String="인간" if vals.count(0)>=2 else ("언데드" if vals.count(1)>=2 else "무승부")
				if r.winner!=expected or r.match_points.max()>2 or r.visual_act_count!=(1 if a==z and a>=0 else 0):combos=false
	expect("27 score patterns first to2 and visual lock exact",combos)
	var fail:=[]
	for k in checks:
		if not checks[k]:fail.append(k)
	print(JSON.stringify({"checks":checks,"failures":fail,"pass":fail.is_empty()}))
	quit(0 if fail.is_empty() else 1)
