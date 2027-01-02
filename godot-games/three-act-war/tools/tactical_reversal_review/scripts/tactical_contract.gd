extends SceneTree
const B=preload("res://scripts/battle.gd")
const C=preload("res://scripts/cards.gd")
var results:Array=[]
func check(name:String,v:bool)->void:
	results.append({"name":name,"ok":v})
func init(ul:String="immortal")->RefCounted:
	var b:=B.new()
	assert(b.begin(C.HUMAN_DECK,C.UNDEAD_DECK,"ironwall",ul)=="")
	return b
func _initialize()->void:
	for cap in [3,4,5]:
		var b:RefCounted=init()
		b.diagnostic_revive_cap=cap
		for i in range(6):b.dead.append({"card":"bones","pos":Vector2(2,0)})
		b.souls=20
		b.test_leader_actives()
		var first:int=b.test_revived_in_act[0]
		var soul0:int=b.souls
		b.test_leader_actives()
		check("immortal_once_active_"+str(cap),first==2 and b.test_revived_in_act[0]==2 and b.souls==soul0)
		while b.souls>=3 and b.raise_one(1):b.souls-=3
		check("immortal_cap_cost_"+str(cap),b.test_revived_in_act[0]==cap and b.souls==20-3*cap)
		var all_flagged:bool=true
		for u in b.units:
			if not u.resurrected:all_flagged=false
		check("immortal_revived_nonrecursive_flag_"+str(cap),all_flagged)
	var other:RefCounted=init("plague")
	other.diagnostic_revive_cap=5;other.souls=20
	for i in range(6):other.dead.append({"card":"bones","pos":Vector2(2,0)})
	while other.souls>=3 and other.raise_one(1):other.souls-=3
	check("nonimmortal_cap_unchanged",other.test_revived_in_act[0]==3 and other.souls==11)
	var fire:RefCounted=init()
	fire.diagnostic_area_min=3;fire.diagnostic_area_side=0;fire.diagnostic_area_card="fire"
	fire.spawn("necromancer",1,2);fire.spawn("soul",1,2)
	check("fire_2_targets_HOLD",not fire.apply_spell("fire",0))
	fire.spawn("lich",1,2)
	check("fire_3_targets_activates",fire.apply_spell("fire",0))
	var quake:RefCounted=init()
	quake.diagnostic_area_min=3;quake.diagnostic_area_side=1;quake.diagnostic_area_card="earthquake"
	quake.spawn("royal",0,2)
	check("quake_2_targets_HOLD",not quake.apply_spell("earthquake",1))
	quake.spawn("priest",0,2)
	check("quake_3_targets_activates",quake.apply_spell("earthquake",1))
	var lock:RefCounted=init()
	lock.record_act(2.0,1.0,1);lock.record_act(2.0,1.0,2);lock.record_act(1.0,2.0,3)
	check("two_act_lock",lock.locked_winner==0 and lock.match_points==[2,0] and lock.stages[2].visual_only)
	var ties:RefCounted=init()
	ties.record_act(2.0,1.0,1);ties.record_act(1.0,1.0,2)
	check("draw_does_not_lock",ties.locked_winner<0 and ties.match_points==[1,0])
	var failures:int=0
	for r in results:
		if not r.ok:failures+=1
	print(JSON.stringify({"checks":results,"failures":failures}))
	quit(1 if failures else 0)
