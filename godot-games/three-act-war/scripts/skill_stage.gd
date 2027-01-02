# skill_stage.gd — 스킬 장면 재생기: assets/skills/skills.json 의 표(언제·무엇을·어디에)를 읽어 이펙트를 차례로 띄운다.
# 화면 연출만 한다. 피해·회복·부활은 battle.gd 가 이미 정한 결과다.
extends RefCounted
const PATH := "res://assets/skills/skills.json"
var book := {}
var queue: Array[Dictionary] = []
var fx: Node3D

func _init(effects:Node3D)->void:
	fx=effects
	var f:=FileAccess.open(PATH,FileAccess.READ)
	if f!=null:
		var d:Variant=JSON.parse_string(f.get_as_text())
		if d is Dictionary:book=d.get("스킬",{})

func has(key:String)->bool:
	return book.has(key)

# place: {"mid":Vector3,"own":[..],"foes":[..],"hero":Vector3,"who":Dictionary,"side":int}
func play(key:String,place:Dictionary)->Dictionary:
	if not book.has(key):return {}
	for step:Dictionary in book[key].get("차례",[]):
		queue.append({"wait":float(step.get("t",0.0)),"step":step,"place":place})
	return book[key]

func clear()->void:
	queue.clear()

func tick(d:float)->void:
	for i in range(queue.size()-1,-1,-1):
		queue[i].wait-=d
		if queue[i].wait<=0.0:
			var q:Dictionary=queue[i]
			queue.remove_at(i);_do(q.step,q.place)

func _spots(step:Dictionary,place:Dictionary)->Array:
	var at:String=step.get("at","mid")
	var out:Array=[]
	if at in ["own","foes"]:
		for p in place.get(at,[]):
			if out.size()>=int(step.get("count",14)):break
			out.append(p)
	elif at in ["foe_mid","foe_back"]:
		var far:Array=place.get("foes",[]).duplicate()
		if far.is_empty():return out
		if at=="foe_back": # 상대 뒷줄: 우리에게서 가장 먼 절반
			var way:=1.0 if int(place.get("side",0))==0 else -1.0
			far.sort_custom(func(a,b):return a.x*way>b.x*way);far=far.slice(0,maxi(1,far.size()/2))
			if step.has("count"):
				for p in far:
					if out.size()<int(step.count):out.append(p)
				return out
		var c:=Vector3.ZERO
		for p in far:c+=p/float(far.size())
		out.append(c)
	elif place.has(at):out.append(place[at])
	elif place.has("mid"):out.append(place.mid)
	return out

func _do(step:Dictionary,place:Dictionary)->void:
	var side:int=place.get("side",0)
	var way:=1.0 if side==0 else -1.0
	var size:float=step.get("size",2.0)
	var life:float=step.get("life",1.2)
	var alpha:float=step.get("alpha",0.8)
	var tint:=Color(str(step.get("color","#ffffff")));tint.a=alpha
	var up:=Vector3(float(step.get("forward",0.0))*way,float(step.get("up",0.0)),float(step.get("z",0.0)))
	var spread:float=step.get("spread",0.0)
	var n:=0
	for p:Vector3 in _spots(step,place):
		var q:=p+up+Vector3(randf_range(-spread,spread),0,randf_range(-spread,spread))
		match str(step.get("do","")):
			"문양":fx.sigil(q,int(step.get("side",side)),size,life)
			"고리":fx.ring(q,tint,size,life)
			"빛기둥":fx.beam(q,tint,size,life)
			"안개":fx.mist(q,tint,size,life)
			"폭발":fx.explosion(q);fx.burst(q,tint,int(step.get("sparks",10)))
			"불티":fx.burst(q,tint,int(step.get("sparks",10)))
			"치유":fx.heal(q)
			"그림":fx.flash_art(str(step.get("art","")),q,size,life,side==1,alpha,bool(step.get("단단",false)))
			"솟음":fx.rise_art(str(step.get("art","")),q,size,life,n*float(step.get("stagger",0.0)),alpha,bool(step.get("단단",false)))
			"바닥":fx.decal(str(step.get("art","")),q,size,life,tint,bool(step.get("단단",false)))
			"가로":
				var a:=Vector3(float(step.get("x0",-5.0))*way,float(step.get("y0",1.2)),0);var b:=Vector3(float(step.get("x1",5.0))*way,float(step.get("y1",1.2)),0)
				fx.sweep_art(str(step.get("art","")),q+a,q+b,size,life,side==1,alpha,bool(step.get("단단",false)))
			"따라감":
				if place.has("who"):fx.follow_art(str(step.get("art","")),place.who,up,size,life,side==1,alpha)
		n+=1
