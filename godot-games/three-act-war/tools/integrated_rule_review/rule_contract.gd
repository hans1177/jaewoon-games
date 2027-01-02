extends SceneTree
const C=preload("res://scripts/cards.gd")
const O=preload("res://scripts/cards_original.gd")
const B=preload("res://scripts/battle.gd")
var checks: Dictionary={}
func check(k:String,value:bool)->void:checks[k]=value
func fresh(h:String="marshal",u:String="immortal")->RefCounted:
	var b=B.new();b.begin(C.HUMAN_DECK,C.UNDEAD_DECK,h,u);return b
func add(b,id:String,side:int,hp_frac:float=1.0)->Dictionary:
	var n:int=b.units.size();b.spawn(id,side,2,true,Vector2.ZERO)
	var e:Dictionary=b.units[n];e.hp=e.max_hp*hp_frac;e.resurrected=false;return e
func _initialize()->void:
	var same:=true
	for id in O.CARDS:
		if O.CARDS[id]!=C.CARDS[id]:same=false
	check("26 existing rows exact plus 7 planned special cards",same and O.CARDS.size()==26 and C.CARDS.size()==33)
	var b:=fresh()
	var u:=add(b,"bone_shield",1)
	check("original undead max_hp and damage exact",u.max_hp==O.CARDS.bone_shield[5] and u.dmg==O.CARDS.bone_shield[6])
	check("leader validation",b.begin(C.HUMAN_DECK,C.UNDEAD_DECK,"plague","marshal")!="" and C.LEADERS.size()==6)
	var cases_ok:=true
	for a in [-1,0,1]:
		for d in [-1,0,1]:
			for e in [-1,0,1]:
				b=fresh()
				var vals:=[a,d,e]
				for i in 3:
					var v:int=vals[i];b.tick=(i+1)*120;b.record_act(1.0 if v==0 else 0.0,1.0 if v==1 else 0.0,i+1)
				b.finished=true
				var r:Dictionary=b.result()
				var winner:int=0 if vals.count(0)>=2 else (1 if vals.count(1)>=2 else -1)
				var exp:String="인간" if winner==0 else ("언데드" if winner==1 else "무승부")
				var lock2:bool=a>=0 and a==d
				if r.winner!=exp or r.match_points.max()>2 or r.visual_act_count!=(1 if lock2 else 0) or r.decided_act!=(2 if lock2 else (3 if winner>=0 else 0)) or bool(r.stages[2].visual_only)!=lock2 or r.provisional_tie!=(winner<0):cases_ok=false
	check("3-act exhaustively 27 win/tie/loss patterns",cases_ok)
	b=fresh("marshal","immortal")
	for i in 4:add(b,"sword",0)
	add(b,"lich",1)
	b.test_leader_actives();b.test_leader_actives()
	check("marshal needs 5 allies",not b.test_h_leader_cast)
	add(b,"sword",0);b.test_leader_actives();b.test_leader_actives()
	check("marshal once",b.test_h_leader_cast and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="marshal").size()==1)
	b=fresh("ironwall","immortal")
	var s:=add(b,"shield",0,0.6);var ally:=add(b,"sword",0,0.8)
	b.test_leader_actives();b.test_leader_actives()
	check("ironwall once protective",s.shield==48.0 and ally.shield==48.0 and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="ironwall").size()==1)
	b=fresh("high_priest","immortal")
	s=add(b,"sword",0,0.5);ally=add(b,"sword",0,0.8);s.poison=6.0
	var old_hp:float=s.hp
	b.test_leader_passive_support()
	check("high priest single periodic passive",s.hp==old_hp+15.0)
	b.test_leader_actives();b.test_leader_actives()
	check("high priest once heal-cleanse",s.poison==0.0 and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="high_priest").size()==1)
	b=fresh()
	for i in 5:
		b.dead.append({"card":"bones","pos":Vector2.ZERO})
		b.souls+=3
	b.test_leader_actives();b.test_leader_actives()
	check("immortal active once two revives",b.test_revived_in_act[0]==2 and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="immortal").size()==1)
	check("immortal single passive revive hp",is_equal_approx(b.units[0].hp,float(C.CARDS.bones[5])*0.66))
	check("revive per act capped3",b.raise_one(1) and not b.raise_one(1))
	b=fresh("marshal","arch_necro")
	add(b,"necromancer",1);b.souls=3
	b.test_leader_actives();b.test_leader_actives()
	check("arch necro one nonrecyclable summon",b.units.size()==2 and b.units[1].card=="bones" and b.units[1].resurrected and b.souls==0 and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="arch_necro").size()==1)
	b=fresh("marshal","plague")
	s=add(b,"sword",0);ally=add(b,"sword",0);var third:=add(b,"sword",0);s.poison=3.0;ally.poison=3.0
	b.test_leader_actives();b.test_leader_actives()
	check("plague once spread",third.poison==4.0 and b.events.filter(func(e):return e.kind=="leader_active" and e.card=="plague").size()==1)
	b=fresh();s=add(b,"shield",0,0.5);ally=add(b,"shield",0,0.5)
	check("ironwall formation actual",b.apply_spell("ironwall_formation",0) and s.formation==15.0 and ally.formation==15.0)
	check("king's command role group",b.apply_spell("kings_command",0) and s.command_tactic==10.0 and ally.command_tactic==10.0)
	old_hp=s.hp;check("emergency healing",b.apply_spell("emergency_healing",0) and s.hp==old_hp+40.0)
	u=add(b,"bones",1,0.5);var u2:=add(b,"bones",1,0.5);b.souls=2
	check("soul shield price",b.apply_spell("soul_shield",1) and b.souls==0 and u.shield==35.0 and u2.shield==35.0)
	b.souls=1;b.dead.append({"card":"bones","pos":Vector2.ZERO})
	check("death pact resource",b.apply_spell("death_pact",1) and u.death_tactic==8.0 and b.souls==0)
	old_hp=u.hp;check("life drain real health",b.apply_spell("life_drain",1) and u.hp>=old_hp)
	b=fresh();s=add(b,"sword",0,0.5);ally=add(b,"sword",0,0.5);add(b,"bone_shield",1);add(b,"bone_shield",1);b.tick=64
	var sid:int=s.id;var saved:float=s.hp
	check("retreat paid first/second act removes same alive IDs",b.apply_spell("tactical_retreat",0) and b.withdrawn.size()==2 and b.alive(0).size()==0 and b.withdrawn[0].id==sid and b.withdrawn[0].hp==saved)
	b.tick=120;b.step()
	check("retreat returns without soul/corpse",b.withdrawn.is_empty() and b.units.filter(func(e):return e.id==sid).size()==1 and b.souls==0 and b.dead.is_empty())
	var fails:=[]
	for k in checks:
		if not checks[k]:fails.append(k)
	print(JSON.stringify({"checks":checks,"failures":fails,"pass":fails.is_empty()}))
	quit(0 if fails.is_empty() else 1)
