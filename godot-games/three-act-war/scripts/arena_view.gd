# Real 3D stone courtyard; tactical discs are team markers under approved character models.
extends Node3D

const Models = preload("res://scripts/models.gd")

const ROOT := "res://assets/arena/"
const COLORS := [Color("#568bea"),Color("#57d4bb")]
const MAX_UNITS := 80
var markers: Array[MultiMeshInstance3D] = []
var last_positions: Dictionary = {}
var marker_count := 0
var floor_texture: Texture2D
var medallion_texture: Texture2D
var static_instances := 0
var camera: Camera3D
var focus_enabled := false
var camera_center := Vector3(0,0.9,0)
var target_center := Vector3(0,0.9,0)
const VIEW_OFFSET := Vector3(0,10.87,18.45) # only the direction; distance follows view_size
const FOV := 43.0
var view_size := 16.0 # world height visible at the focus point
const UNIT_HEIGHT := 2.4 # every approved 3D model is fitted inside this height.
const MODEL_HEIGHT := 2.15
const RIDER_TORSO := 0.355 # head-to-pelvis length relative to MODEL_HEIGHT on the shared skeleton
const STEP := 0.25 # matches battle.gd fixed step
const LOOPS := ["idle","walk","run","ready"]
const READY_RANGE := 6.5 # 적이 이만큼 가까우면 몸을 낮춰 전투 준비 자세를 잡는다
const BODY_GAP := 1.0
const SPREAD_MAX := 1.1 # visual offset only
var pace := 1.0 # battle speed; 0 while paused
var model_scenes: Dictionary = {} # card id -> PackedScene, or null when no approved model exists
var model_scales: Dictionary = {}
var actors: Dictionary = {} # unit id -> actor state
const Fx = preload("res://scripts/battle_fx.gd")
const Skills = preload("res://scripts/skill_stage.gd")
var skills: RefCounted
const BLEND := {"idle":0.42,"ready":0.45,"victory":0.40,"walk":0.34,"run":0.32,"attack":0.26,"attack2":0.28,"attack3":0.28,"hit":0.16,"block":0.18,"death":0.34,"death2":0.36,"death3":0.34,"death4":0.32,"knockdown":0.20,"getup":0.22,"parry":0.12,"counter":0.16,"clash":0.18,"stagger":0.14,"roll":0.14,"slip":0.14}
const SWINGS := ["attack","attack2","attack3"]
# 쓰러지는 모습: 무엇에 맞았는지에 따라 고른다. 모델에 그 동작이 없으면 death 를 쓴다
const DEATHS := {"charge":["death","death4"],"fire":["death","death4"],"ranged":["death2","death3"],"melee":["death4","death2","death","death3"]}
const FLOORED := ["knockdown","getup","clash"] # 이 동작 중에는 새 공격 동작을 시작하지 않는다
const HEROES := ["leon","morden"] # 영웅: 조금 크고 발밑이 은은하게 빛난다. 화려한 장면은 등장과 기술을 쓸 때만
const HERO_SCALE := 1.18
# 체격표: 뼈대마다 머리뼈 자리가 달라 같은 식으로 재면 언데드가 26% 커진다. 서 있는 키(정수리)를 재서 맞춘 값
const BUILD := {"sword":1.08,"spear":1.08,"shield":1.12,"archer":0.97,"priest":0.98,"royal":1.17,"standard":1.13,"paladin":1.18,"cavalry":0.9,"leon":0.9,"knight":0.9,
	"bones":0.91,"bone_shield":0.93,"bone_archer":0.91,"zombie":0.93,"ghoul":0.93,"soul":0.94,"necromancer":0.91,"lich":0.97,"morden":0.93}
const MAX_CLASH := 2 # 힘겨루기는 한 화면에 두 쌍까지
var clashes: Array[Dictionary] = []
var tempo := 1.0
var slow := 0.0 # 영웅이 쓰러질 때 잠깐 느려지는 시간
const TINTS := [Color("#ffd27a"),Color("#6ff0dc")]
const HIT_STOP := 0.035 # 닿는 순간 때린 쪽과 맞은 쪽이 함께 멈칫하는 시간
const Court = preload("res://scripts/arena_court.gd")
# 막마다 달라지는 빛: [해 색, 세기, 둘레 색, 둘레 세기, 반대편 색, 세기]
const SKIES := [[Color("#ffd2a0"),1.15,Color("#b9c4de"),0.60,Color("#7fc9cf"),0.38],[Color("#ff9c66"),1.15,Color("#b593a6"),0.55,Color("#8a6fb0"),0.40],[Color("#a9c2ff"),0.85,Color("#8fa4cf"),0.58,Color("#5fb8c4"),0.45]]
var court: Node3D
var env_: Environment
var sun_: DirectionalLight3D
var fill_: DirectionalLight3D
var fx: Node3D
var shake := 0.0
var weapon_info: Dictionary = {} # card id -> {bone,tip,base,strike:{clip:seconds}}
var fallen: Array[Dictionary] = [] # units already removed by the battle, finishing their death motion


func _material(color:Color,texture:Texture2D=null,uv:Vector3=Vector3.ONE)->StandardMaterial3D:
	var m:=StandardMaterial3D.new()
	m.albedo_color=color
	m.albedo_texture=texture
	m.uv1_scale=uv
	m.roughness=0.88
	return m

func _plane(size_:Vector2,pos:Vector3,mat:Material)->void:
	var mesh:=PlaneMesh.new()
	mesh.size=size_
	mesh.material=mat
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.position=pos
	add_child(n)
	static_instances+=1

func _disc_batch(side:int)->MultiMeshInstance3D:
	var mesh:=CylinderMesh.new()
	mesh.top_radius=0.25
	mesh.bottom_radius=0.25
	mesh.height=0.055
	mesh.radial_segments=16
	var mat:=_material(COLORS[side])
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material=mat
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=MAX_UNITS
	mm.visible_instance_count=0
	mm.custom_aabb=AABB(Vector3(-16,-0.2,-8),Vector3(32,1.2,16))
	var n:=MultiMeshInstance3D.new()
	n.multimesh=mm
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _ready()->void:
	fx=Fx.new()
	add_child(fx)
	skills=Skills.new(fx)
	floor_texture=load(ROOT+"floor.webp") as Texture2D
	medallion_texture=load(ROOT+"crest.webp") as Texture2D
	court=Court.new() # 승인된 배경 원화를 입체로 비춘 투기장
	add_child(court)
	court.setup(floor_texture,medallion_texture)
	static_instances+=court.pieces
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#8e8796")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#b9c4de")
	env.environment.ambient_light_energy=0.62
	add_child(env)
	env_=env.environment
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-58,0) # 왼쪽 노을에서 들어오는 빛
	sun.light_color=Color("#ffd2a0")
	sun.light_energy=1.15
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=60.0
	sun.light_cull_mask=3;sun.light_specular=1.0
	add_child(sun)
	sun_=sun
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-35,125,0)
	fill.light_color=Color("#7fc9cf")
	fill.light_energy=0.40
	fill.light_specular=0.0;fill.light_cull_mask=1 # 바닥 그림에는 해 그림자만 얹는다
	add_child(fill)
	fill_=fill
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_PERSPECTIVE # 시안처럼 먼 병사는 작게, 가까운 병사는 크게
	camera.keep_aspect=Camera3D.KEEP_HEIGHT
	camera.fov=FOV
	camera.far=140.0
	add_child(camera)
	camera.current=true
	_frame_camera(0.0)
	for side in range(2): markers.append(_disc_batch(side))
	for id in Models.Cards.CARDS: # 전투 중 끊기지 않게 승인된 모델을 미리 연다
		if int(Models.Cards.CARDS[id][4])>0:_scene_for(id)

# ── 3D 병사 ── 전투 계산은 battle.gd 가 하고, 여기서는 보이는 것만 맡는다.
func _scene_for(id:String)->PackedScene:
	if not model_scenes.has(id):
		var path:=Models.path_for(id)
		model_scenes[id]=(load(path) as PackedScene) if ResourceLoader.exists(path,"PackedScene") else null
	return model_scenes[id]

func _spawn_actor(u:Dictionary,p:Vector3)->Dictionary:
	var scene:=_scene_for(str(u.card))
	if scene==null:return {}
	var node:=scene.instantiate() as Node3D
	var anim:AnimationPlayer=null
	var found:=node.find_children("*","AnimationPlayer",true,false)
	if not found.is_empty():anim=found[0]
	if anim==null:
		node.free();return {}
	for clip in LOOPS:
		if anim.has_animation(clip):anim.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	add_child(node)
	var first:=not model_scales.has(u.card)
	if first:
		var skel:=node.find_children("*","Skeleton3D",true,false)
		var head:=0
		if not skel.is_empty():head=(skel[0] as Skeleton3D).find_bone("head")
		var top:float=(skel[0] as Skeleton3D).get_bone_global_rest(head).origin.y+0.28 if head>0 else 1.9
		model_scales[u.card]=clampf(MODEL_HEIGHT/top,0.5,2.0)
		for sk:Skeleton3D in skel: # mounted units: match the rider's body to foot soldiers, not the total height
			var rh:=sk.find_bone("rider_head")
			var rp:=sk.find_bone("rider_pelvis")
			if rh>=0 and rp>=0:
				var torso:float=sk.get_bone_global_rest(rh).origin.distance_to(sk.get_bone_global_rest(rp).origin)
				if torso>0.05:model_scales[u.card]=clampf(MODEL_HEIGHT*RIDER_TORSO/torso,0.3,3.0)
	if first:model_scales[u.card]*=(HERO_SCALE if str(u.card) in HEROES else 1.0)*float(BUILD.get(str(u.card),1.0))
	if OS.has_feature("mobile"):
		for m:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale=Vector3.ONE*float(model_scales[u.card])
	node.position=Vector3(p.x,0,p.z)
	var meshes:=node.find_children("*","MeshInstance3D",true,false)
	var facing:float=PI*0.5 if int(u.side)==0 else -PI*0.5
	node.rotation.y=facing
	var actor:={"node":node,"anim":anim,"goal":node.position,"step":0.0,"facing":facing,"cool":float(u.cool),"hp":float(u.hp),"busy":0.0,"state":"","id":int(u.id),"card":str(u.card),"side":int(u.side),"role":str(u.role),"at":node.position,"dir":Vector3.ZERO,"push":Vector3.ZERO,"combo":int(u.id)%3,"rate":1.0,"wait":-1.0,"clock":0.0,"strike":-1.0,"target":-1,"stop":0.0,"flash":0.0,"interval":float(u.interval),"ranged":float(u.range)>3.0,"meshes":meshes,"dust":0.0,"dead":false,"cause":"melee","blow":Vector3.ZERO,"air":0.0,"lift":0.0,"gone":0.0,"next":"","alert":-1.0,"tempo":randf_range(0.82,1.16),"cheer":-1.0,"hero":0,"back":false,"speed":0.0,"calm":0.0,"rise":1.0 if bool(u.get("resurrected",false)) else 0.0,"soul":int(u.side)==1 and not bool(u.get("resurrected",false))}
	if actor.rise>0.0: # 되살아난 병사는 땅에서 일어난다
		fx.ring(node.position,Color(0.3,1.0,0.86,0.9),2.6,1.1);fx.beam(node.position,Color(0.3,1.0,0.86,0.45),1.3,1.2);fx.dust(node.position,1.4)
	elif int(u.side)==1:fx.mist(node.position,Color(0.30,0.62,0.55,0.38),2.4,2.2) # 언데드는 안개 속에서 나온다
	else:fx.dust(node.position,1.5) # 인간은 먼지를 일으키며 달려 나온다
	if str(u.card) in HEROES:_hero_enter(actor)
	_measure_weapon(actor)
	_play(actor,"idle",randf()) # 같은 병사끼리 박자가 겹치지 않게
	return actor

# ── 영웅 장면 ── 등장 때와 기술이 실제로 쓰일 때만 1~2초
func _hero_enter(a:Dictionary)->void:
	slow=maxf(slow,0.9);a.hero=1
	var aura:=MeshInstance3D.new()
	var q:=PlaneMesh.new()
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_texture=fx.art("sigil_human" if a.side==0 else "sigil_undead",fx._halo());m.albedo_color=Color(1,1,1,0.30)
	q.size=Vector2(2.3,2.3);q.material=m;aura.mesh=q;aura.position.y=0.04;aura.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(a.node as Node3D).add_child(aura)
	_skill("enter+"+str(a.card),{"mid":a.at,"hero":a.at,"who":a,"side":int(a.side)})

func _hero(side:int,card:String)->Dictionary:
	for a:Dictionary in actors.values():
		if not a.is_empty() and a.side==side and a.card==card:return a
	return {}

func _play(a:Dictionary,clip:String,at:=0.0,rate:=1.0)->void:
	var anim:AnimationPlayer=a.anim
	if not anim.has_animation(clip):return
	if a.state==clip and clip in LOOPS:return
	a.state=clip;a.rate=rate
	var again:=anim.current_animation==clip
	anim.play(clip,BLEND.get(clip,0.2)) # 앞 동작과 섞이며 넘어간다
	if again and clip not in LOOPS:anim.seek(0.0)
	if at>0.0:anim.seek(at*anim.current_animation_length,true)
	if clip not in LOOPS:a.busy=anim.current_animation_length/rate

func _sync_actors(units:Array)->void:
	var seen:={}
	var spots:=_spread(units)
	for u in units:
		var id:int=u.id
		seen[id]=true
		if not last_positions.has(id):continue
		var p:Vector3=last_positions[id]
		if not actors.has(id):
			actors[id]=_spawn_actor(u,spots.get(id,p))
			continue
		var a:Dictionary=actors[id]
		if a.is_empty():continue
		a.goal=spots.get(id,Vector3(p.x,0,p.z))
		a.step=(a.at as Vector3).distance_to(a.goal)
		if float(u.cool)>float(a.cool):
			var foe:int=_face_enemy(a)
			if a.strike>=0.0 and float(a.busy)>0.30:
				a.cool=float(u.cool);a.hp=float(u.hp);continue # 휘두르던 동작을 끝까지 잇는다
			if foe<0:
				a.cool=float(u.cool);a.hp=float(u.hp);continue # 뒷줄
			a.target=foe
			if a.ranged and a.side==0:a.wait=fposmod(-beat,1.6) # 궁수는 박자를 맞춰 일제히 쏜다
			else:a.wait=fmod(float(id)*0.37,1.0)*0.30*float(a.interval) # 같은 병사끼리 동시에 휘두르지 않게
		if float(u.hp)>float(a.hp)+4.0:fx.heal(a.at) # 체력이 실제로 회복된 병사에게만
		a.cool=float(u.cool);a.hp=float(u.hp)
	for id in actors.keys():
		if seen.has(id):continue
		var a:Dictionary=actors[id]
		actors.erase(id)
		if a.is_empty():continue
		a.dead=true;a.wait=0.34;a.strike=-1.0;_break_clash(int(a.id)) # 때린 병사의 칼이 닿을 때까지 기다렸다가 쓰러진다
		fallen.append(a)

# ── 대열 ── 전투 계산의 위치는 그대로 두고, 화면에서만 군대답게 세운다.
# 인간은 줄을 맞춘 군대(방패·검 앞줄, 창 둘째 줄, 활·지원 뒷줄), 언데드는 흩어져 몰려오는 떼.
const RANK := {"tank":0,"melee":0,"spear":1,"charge":0,"command":2,"heal":3,"ranged":3,"raise":3,"soul":3,"plague":1}
const FILE_GAP := 1.15 # 옆 사람과의 가장 좁은 간격
const ROW_GAP := 1.45
const STAGE_Z := 1.3 # 싸움터 한가운데를 화면 앞쪽으로 당긴 거리
const EASY := 1.5 # 병사가 적을 때는 이만큼 널찍하게 서고, 많아질수록 좁혀 선다
const PER_ROW := 6
var lines := [-12.0,12.0] # 두 군대의 앞줄 x (부드럽게 움직인다)
var beat := 0.0
var rally := [0.0,0.0] # 총공격 때 앞으로 몰아치는 시간

func _spread(units:Array)->Dictionary:
	var sides:=[[],[]]
	var front:=[-INF,INF]
	var middle:=[0.0,0.0]
	for u in units:
		if _scene_for(str(u.card))==null or not last_positions.has(int(u.id)):continue
		sides[u.side].append(u)
		if int(RANK.get(u.role,1))<3:
			front[0 if u.side==0 else 1]=maxf(front[0],u.pos.x) if u.side==0 else minf(front[1],u.pos.x)
	for side in range(2):
		if absf(front[side])==INF:
			for u in sides[side]:front[side]=(maxf(front[0],u.pos.x) if side==0 else minf(front[1],u.pos.x))
		for u in sides[side]:middle[side]+=u.pos.y/maxf(1.0,sides[side].size())
	if absf(front[0])<INF and absf(front[1])<INF: # 맞붙으면 두 앞줄 사이를 벌려 서로 마주 서게 한다
		var half:=1.0
		if front[1]-front[0]<half*2.0:
			var m:float=(front[0]+front[1])*0.5
			front[0]=m-half;front[1]=m+half
	var out:={}
	for side in range(2):
		if sides[side].is_empty():continue
		var ease_:=lerpf(EASY,1.0,clampf((sides[side].size()-14.0)/16.0,0.0,1.0))
		lines[side]=lerpf(lines[side],front[side],0.5) if absf(lines[side]-front[side])<6.0 else front[side]
		var way:=-1.0 if side==0 else 1.0
		var x0:float=lines[side]
		var z0:float=clampf((middle[0]+middle[1])*0.5,-1.0,1.0)+STAGE_Z
		if side==0:
			var rows:=[[],[],[],[]]
			for u in sides[0]:rows[int(RANK.get(u.role,1))].append(u)
			var depth:=0.0
			for row:Array in rows:
				if row.is_empty():continue
				row.sort_custom(func(a,b):return a.role=="tank" and b.role!="tank" if a.role!=b.role else a.id<b.id)
				for k in range(0,row.size(),PER_ROW):
					var file:Array=row.slice(k,k+PER_ROW)
					file.sort_custom(func(a,b):return a.pos.y<b.pos.y if absf(a.pos.y-b.pos.y)>0.01 else a.id<b.id)
					var span:=0.0
					var wide:Array[float]=[]
					for u in file:wide.append((2.3 if u.role=="charge" else FILE_GAP)*ease_);span+=wide[-1]
					var z:=z0-span*0.5
					for n in range(file.size()):
						out[int(file[n].id)]=Vector3(x0+way*depth,0,z+wide[n]*0.5)
						z+=wide[n]
					depth+=(2.5 if row[0].role=="charge" else ROW_GAP)*ease_
		else:
			var horde:Array=sides[1]
			horde.sort_custom(func(a,b):return a.id<b.id)
			var placed:Array[Vector3]=[]
			var lead:=0
			for u in horde:
				var h:=fposmod(float(u.id)*0.6180339,1.0)
				var h2:=fposmod(float(u.id)*0.7548776,1.0)
				var far:bool=int(RANK.get(u.role,1))>=3
				var p:=Vector3(x0+(3.6+h*1.6 if far else (h*0.7 if lead<5 else 1.3+h*1.9))*ease_,0,z0+(h2-0.5)*(7.6 if far else 6.4)*ease_)
				if not far:lead+=1
				var size:=(1.2 if u.role=="charge" else 0.55)*ease_
				for pass_ in range(10): # 서로 겹치지 않게 밀어 낸다
					var hit:=false
					for q:Vector3 in placed:
						var d:=p-Vector3(q.x,0,q.z)
						var need:=size+q.y
						if d.length()<need:
							p+=(d.normalized() if d.length()>0.02 else Vector3(0.4,0,1).normalized())*(need-d.length()+0.03);hit=true
					p.x=maxf(p.x,x0)
					if not hit:break
				placed.append(Vector3(p.x,size,p.z))
				out[int(u.id)]=p
	return out

# 보이는 자리에서 가장 가까운 상대를 마주 본다. 닿지 않는 뒷줄은 -1 (자세를 잡고 차례를 기다린다)
func _face_enemy(a:Dictionary)->int:
	var best:=INF
	var found:=-1
	for foe:Dictionary in actors.values():
		if foe.is_empty() or foe.side==a.side:continue
		var d:Vector3=foe.at-a.at
		if d.length()<best:
			best=d.length();found=int(foe.id);a.dir=d.normalized()
	if found<0:return -1
	var reach:=99.0 if a.ranged else (4.0 if a.role=="charge" else (3.9 if a.role=="spear" else 2.7))
	a.facing=atan2(a.dir.x,a.dir.z)
	return found if best<=reach else -1

func _clear_actors()->void:
	for a:Dictionary in actors.values():
		if not a.is_empty():a.node.queue_free()
	for a in fallen:a.node.queue_free()
	actors.clear();fallen.clear();clashes.clear();skills.clear();slow=0.0;tempo=1.0
	fx.clear();shake=0.0
	court.set_act(0,true)
	seen_events=0;beat=0.0;lines=[-12.0,12.0];rally=[0.0,0.0]

# 무기 끝과 밑의 자리를 모델에서 한 번만 재고, 공격 동작마다 칼끝이 가장 빠른 때(닿는 순간)를 찾는다.
func _measure_weapon(a:Dictionary)->void:
	var id:String=a.card
	if weapon_info.has(id):return
	var info:={"bone":"","tip":Vector3.ZERO,"base":Vector3.ZERO,"strike":{}}
	weapon_info[id]=info
	var bones:=["rider_hand_r","hand_r"]
	for mi:MeshInstance3D in a.meshes:
		var sk:=mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk==null or mi.skin==null or not (mi.mesh is ArrayMesh):continue
		for bone:String in bones:
			var bi:=sk.find_bone(bone)
			if bi<0:continue
			var bind:=-1
			for b in range(mi.skin.get_bind_count()):
				if mi.skin.get_bind_bone(b)==bi or str(mi.skin.get_bind_name(b))==bone:bind=b
			if bind<0:continue
			var inv:=mi.skin.get_bind_pose(bind)
			for sf in range(mi.mesh.get_surface_count()):
				var arr:=mi.mesh.surface_get_arrays(sf)
				var vs:PackedVector3Array=arr[Mesh.ARRAY_VERTEX]
				var bs:PackedInt32Array=arr[Mesh.ARRAY_BONES]
				var ws:PackedFloat32Array=arr[Mesh.ARRAY_WEIGHTS]
				var per:=bs.size()/maxi(vs.size(),1)
				for v in range(vs.size()):
					for k in range(per):
						if bs[v*per+k]==bind and ws[v*per+k]>0.9:
							var q:Vector3=inv*vs[v]
							if q.length()>(info.tip as Vector3).length():info.tip=q
			if (info.tip as Vector3).length()>0.3:
				info.bone=bone;info.base=(info.tip as Vector3)*0.30
				break
		if info.bone!="":break
	var anim:AnimationPlayer=a.anim
	for clip:String in SWINGS+["counter"]:
		if not anim.has_animation(clip):continue
		var length:float=anim.get_animation(clip).length
		var best:=0.0
		var when:=length*(0.58 if a.ranged else 0.42)
		if info.bone!="" and not a.ranged:
			anim.play(clip)
			var last:=Vector3.INF
			for i in range(31):
				anim.seek(length*i/30.0,true)
				var p:=_weapon_point(a,info.tip)
				if last!=Vector3.INF and i>4 and i<25 and p.distance_to(last)>best:best=p.distance_to(last);when=length*i/30.0
				last=p
			anim.stop()
		info.strike[clip]=when
	info["gait"]={"walk":_stride(a,"walk",1.5),"run":_stride(a,"run",3.2)}

# 제자리 걷기 동작에서 디딘 발이 뒤로 가는 빠르기 = 이 걸음으로 나아가야 할 빠르기(m/s)
func _stride(a:Dictionary,clip:String,fallback:float)->float:
	var anim:AnimationPlayer=a.anim
	if not anim.has_animation(clip):return fallback
	var sk:Skeleton3D=null
	var feet:Array[int]=[]
	for mi:MeshInstance3D in a.meshes:
		sk=mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk!=null:break
	if sk==null:return fallback
	for b in range(sk.get_bone_count()):
		var nm:=sk.get_bone_name(b).to_lower()
		if nm in ["ball_l","ball_r"] or (nm.contains("hoof") and not nm.contains("end")):feet.append(b)
	if feet.is_empty():
		for b in range(sk.get_bone_count()):
			if sk.get_bone_name(b).to_lower() in ["foot_l","foot_r"]:feet.append(b)
	if feet.is_empty():return fallback
	var length:float=anim.get_animation(clip).length
	var turn:=Basis(Vector3.UP,-(a.node as Node3D).rotation.y)
	var got:Array[float]=[]
	anim.play(clip)
	for f:int in feet:
		var path:Array[Vector3]=[]
		for i in range(33):
			anim.seek(length*i/32.0*0.999,true)
			path.append(turn*((sk.global_transform*sk.get_bone_global_pose(f)).origin-(a.node as Node3D).global_position))
		var low:=INF;var high:=-INF
		for q in path:low=minf(low,q.y);high=maxf(high,q.y)
		for i in range(32): # 바닥에 붙은 동안만 본다
			if maxf(path[i].y,path[i+1].y)<low+(high-low)*0.22:got.append((path[i].z-path[i+1].z)/(length/32.0))
	anim.stop()
	if got.size()<3:return fallback
	got.sort()
	var v:float=got[got.size()/2]
	return v if v>0.3 and v<9.0 else fallback

func _weapon_point(a:Dictionary,local:Vector3)->Vector3:
	var bone:String=weapon_info[a.card].bone
	for mi:MeshInstance3D in a.meshes:
		var sk:=mi.get_node_or_null(mi.skeleton) as Skeleton3D
		if sk==null:continue
		var bi:=sk.find_bone(bone)
		if bi>=0:return sk.global_transform*(sk.get_bone_global_pose(bi)*local)
	return (a.node as Node3D).global_position

func _begin_swing(a:Dictionary)->void:
	var anim:AnimationPlayer=a.anim
	var choices:Array[String]=[]
	for clip:String in SWINGS:
		if anim.has_animation(clip):choices.append(clip)
	if choices.is_empty() or str(a.state) in FLOORED:return # 넘어졌거나 힘겨루기 중
	var clip:String=choices[int(a.combo)%choices.size()]
	if a.next!="" and anim.has_animation(a.next):clip=a.next # 막은 다음에는 바로 되받아친다
	a.next=""
	a.combo+=1
	var rate:=clampf(anim.get_animation(clip).length/maxf(0.8,float(a.interval)*1.5),0.92,1.15) # 사람이 휘두르는 원래 빠르기를 지킨다
	_play(a,clip,0.0,rate)
	a.clock=0.0
	a.strike=float(weapon_info[a.card].strike.get(clip,0.5))/rate

# 칼이 닿는 순간: 불꽃, 둘 다 멈칫, 맞은 쪽은 밀리거나 막는다
func _land(a:Dictionary,target:int,dir:Vector3)->void:
	var foe:Dictionary=actors.get(target,{})
	if foe.is_empty():
		for f in fallen:
			if int(f.id)==target:foe=f
	var heavy:bool=a.role=="charge"
	var at:Vector3=last_positions.get(target,a.at+dir*1.2)
	if not foe.is_empty():at=foe.at
	var spot:=Vector3(at.x,0,at.z).lerp(a.at,0.28 if not a.ranged else 0.05)+Vector3(0,1.25+randf_range(-0.2,0.25),0)
	fx.spark(spot,int(a.side),1.0 if heavy else (0.25 if a.ranged else 0.55))
	if a.card=="ghoul":fx.flash_art("claw",spot,1.7,0.34,a.side==1)
	elif heavy or a.state=="counter":fx.flash_art("slash_human" if a.side==0 else "slash_undead",spot,2.3,0.30,a.side==1,0.7)
	if a.hero==2:
		a.hero=3;_skill("strike+leon",{"mid":at,"hero":Vector3(at.x,0,at.z),"who":a,"side":int(a.side)})
	if heavy:
		shake=maxf(shake,1.0);fx.dust(Vector3(at.x,0,at.z),1.6)
	if heavy and a.combo<=int(a.id)%3+1: # 첫 돌격은 대열을 뚫는다
		fx.ring(Vector3(at.x,0,at.z),Color(TINTS[a.side],0.8),4.2,0.5)
		for n:Dictionary in actors.values():
			if n.is_empty() or n.side==a.side or n.at.distance_to(at)>2.4:continue
			n.push+=((n.at-a.at) as Vector3).normalized()*3.2
			if n.calm<=0.0:n.calm=0.9;n.strike=-1.0;_play(n,"hit")
	if not a.ranged:a.stop=HIT_STOP*(1.6 if heavy else 1.0)
	if foe.is_empty():return
	foe.push+=dir*(2.4 if heavy else (0.35 if a.ranged else 0.8))*(0.6 if foe.role=="tank" else 1.0)
	if foe.calm<=0.0:foe.stop=maxf(float(foe.stop),HIT_STOP*(1.6 if heavy else 1.0));foe.flash=0.09
	foe.cause="charge" if heavy else ("ranged" if a.ranged else "melee");foe.blow=dir
	if foe.dead:
		if float(foe.wait)>=0.0:foe.wait=minf(float(foe.wait),0.05)
		return
	if foe.calm>0.0 or str(foe.state) in FLOORED:return
	if not a.ranged and not heavy and _try_clash(a,foe,dir):return # 둘 다 휘두르던 순간이 칼이 맞부딪히는 순간이다
	var swinging:bool=(str(foe.state) in SWINGS or foe.state=="counter") and float(foe.busy)>0.15 and float(foe.strike)>=0.0
	var early:bool=swinging and foe.target>=0 and float(foe.clock)<float(foe.strike)*0.45 # 막 들어 올린 참
	if swinging and not heavy and not early and float(foe.clock)<float(foe.strike)+0.22:return # 한창 휘두르는 공격은 끊지 않는다
	var held:int=foe.target if early else -1 # 끊긴 공격은 되받아치기로 이어서 마저 한다
	foe.calm=0.85
	var can:AnimationPlayer=foe.anim
	if heavy and foe.role!="tank" and can.has_animation("knockdown") and can.has_animation("getup"): # 돌진에 받히면 넘어졌다가 일어난다
		foe.strike=-1.0;foe.calm=2.4;fx.trail_end(int(foe.id));foe.facing=atan2(-dir.x,-dir.z);_play(foe,"knockdown",0.0,1.1);return
	if early and not (foe.role=="melee" and can.has_animation("parry")) and foe.role!="tank":return
	if not a.ranged and foe.ranged and can.has_animation("roll"): # 궁수는 붙잡히면 뒤로 굴러 물러난다
		foe.push+=dir*3.2;foe.calm=1.6;foe.facing=atan2(dir.x,dir.z);_play(foe,"roll",0.0,1.1);return
	if foe.side==1 and foe.role!="tank" and randf()<0.55:return # 언데드는 맞으면서도 계속 밀고 들어온다
	var luck:=randf()
	if not a.ranged and foe.role=="melee" and can.has_animation("parry") and luck<0.46: # 칼로 쳐내고 되받아친다
		fx.spark(spot,int(foe.side),0.9);foe.next="counter";_play(foe,"parry",0.0,1.0);_resume(foe,held,0.42);return
	if early and foe.role!="tank":return
	if not a.ranged and foe.role=="melee" and can.has_animation("slip") and luck<0.62:
		foe.push+=dir.cross(Vector3.UP)*(1.3 if int(foe.id)%2==0 else -1.3);_play(foe,"slip",0.0,1.25);return
	var guard:bool=can.has_animation("block") and (foe.role=="tank" or luck<0.84)
	if guard and foe.role=="tank":foe.next="counter" if can.has_animation("counter") else ""
	_resume(foe,held,0.45)
	_play(foe,"block" if guard else ("stagger" if can.has_animation("stagger") and luck>0.92 else "hit"),0.0,0.95)

func _resume(foe:Dictionary,held:int,after:float)->void:
	foe.strike=-1.0;fx.trail_end(int(foe.id))
	if held>=0:foe.target=held;foe.wait=after

# ── 힘겨루기 ── 칼을 맞대고 밀다가 한쪽이 밀려난다. 결과(체력·승패)는 바꾸지 않는 화면 연출이다
func _try_clash(a:Dictionary,foe:Dictionary,dir:Vector3)->bool:
	if clashes.size()>=MAX_CLASH or a.role!="melee" or foe.role not in ["melee","tank"] or a.at.distance_to(foe.at)>4.2:return false
	if weapon_info[a.card].bone=="" or weapon_info[foe.card].bone=="" or randf()>0.14:return false
	for c:Dictionary in [a,foe]:
		c.strike=-1.0;c.calm=2.2;c.wait=-1.0;c.target=-1;fx.trail_end(int(c.id))
		c.busy=0.0;_play(c,"walk",0.0,1.5);c.state="clash";c.busy=9.0 # 먼저 한 발 다가선다
	a.facing=atan2(dir.x,dir.z);foe.facing=atan2(-dir.x,-dir.z)
	clashes.append({"a":a,"b":foe,"dir":dir,"t":0.0,"spark":0.0,"met":false,"long":randf_range(0.9,1.35)})
	return true

const CLASH_GAP := 1.85
const CLASH_POSE := 0.94
func _blades(c:Dictionary)->Vector3: # 두 칼이 만나는 자리
	var p:=Vector3.ZERO
	for w:Dictionary in [c.a,c.b]:
		p+=_weapon_point(w,weapon_info[w.card].tip*0.62) if weapon_info[w.card].bone!="" else (w.at as Vector3)+Vector3(0,1.3,0)
	return p*0.5

func _break_clash(id:int)->void:
	for i in range(clashes.size()-1,-1,-1):
		if int(clashes[i].a.id)==id or int(clashes[i].b.id)==id:
			for c:Dictionary in [clashes[i].a,clashes[i].b]:
				if c.state=="clash":c.state="";c.busy=0.0
				c.node.rotation.x=0.0
			clashes.remove_at(i)

func _tick_clashes(d:float)->void:
	for i in range(clashes.size()-1,-1,-1):
		var c:Dictionary=clashes[i]
		var gap:float=c.a.at.distance_to(c.b.at)
		if not c.met: # 서로 걸어 들어가 칼이 닿는 거리까지
			var step:=minf(2.6*d,maxf(0.0,(gap-CLASH_GAP)*0.5))
			c.a.at+=c.dir*step;c.b.at-=c.dir*step
			if gap>CLASH_GAP+0.05:continue
			c.met=true
			for w:Dictionary in [c.a,c.b]: # 내려치는 순간의 자세로 굳은 채 칼을 맞댄다
				w.rate=0.02;(w.anim as AnimationPlayer).play("attack",0.0) # 바로 그 자세로(섞으면 느린 빠르기 때문에 영영 안 넘어온다)
				(w.anim as AnimationPlayer).seek(float(weapon_info[w.card].strike.get("attack",0.5))*CLASH_POSE,true);w.state="clash";w.busy=9.0
			fx.spark(_blades(c),int(c.a.side),1.0);shake=maxf(shake,0.25)
		c.t+=d;c.spark-=d
		if c.spark<=0.0:
			c.spark=randf_range(0.14,0.30);fx.spark(_blades(c)+Vector3(0,randf_range(-0.05,0.05),0),int(c.a.side) if randf()<0.5 else int(c.b.side),0.3)
		var lean:=sin(float(c.t)*6.5)*0.07+0.10 # 발은 디딘 채 몸으로 밀고 버틴다
		c.a.node.rotation.x=lean;c.b.node.rotation.x=0.20-lean
		if c.t<c.long:continue
		clashes.remove_at(i)
		var loser:Dictionary=c.b if randf()<0.5 else c.a
		var out:Vector3=c.dir if loser==c.b else -c.dir
		fx.spark(_blades(c),int(c.a.side),1.0)
		for w:Dictionary in [c.a,c.b]:w.state="";w.busy=0.0;w.node.rotation.x=0.0
		loser.push+=out*1.9
		_play(loser,"stagger" if (loser.anim as AnimationPlayer).has_animation("stagger") else "hit")

# 쓰러지는 동작 고르기
func _fall(a:Dictionary)->void:
	var anim:AnimationPlayer=a.anim
	var choices:Array[String]=[]
	for clip:String in DEATHS[a.cause]:
		if anim.has_animation(clip):choices.append(clip)
	var clip:String=choices[int(a.id)%choices.size()] if not choices.is_empty() else "death"
	a.busy=0.0;_play(a,clip,0.0,randf_range(0.90,1.05)) # 사람마다 빠르기가 다르다
	a.state="death"
	if a.cause in ["charge","fire"]:
		a.lift=3.0 if a.cause=="charge" else 3.8;a.push+=(a.blow as Vector3)*(3.4 if a.cause=="charge" else 4.2)
		if (a.blow as Vector3).length()>0.1:a.facing=atan2(-a.blow.x,-a.blow.z) # 날아온 쪽을 보며 뒤로 날아간다
	if a.card in ["leon","morden"]:slow=1.1;shake=maxf(shake,0.8)
	a.gone=0.0;a.busy+=0.75 # 누운 채로 잠깐 머문다

func _animate_actors(delta:float)->void:
	var d:=delta*pace
	if slow>0.0:
		slow-=delta;tempo=lerpf(1.0,0.32,smoothstep(0.0,0.25,slow))
	else:tempo=1.0
	d*=tempo
	_tick_clashes(d)
	for a:Dictionary in actors.values():
		if a.is_empty():continue
		_animate_one(a,d,true)
	for i in range(fallen.size()-1,-1,-1):
		var a:Dictionary=fallen[i]
		_animate_one(a,d,false)
		if a.state=="death" and a.busy<=0.0: # 인간은 금빛 가루로, 언데드는 안개로 흩어진다
			if a.gone==0.0:fx.fade_away(a.at,int(a.side))
			a.gone+=d/1.1
			for m:MeshInstance3D in a.meshes:m.material_overlay=fx.glow[a.side] # 빛으로 변하며 작아진다(바닥에 잠기면 몸이 끊겨 보인다)
			a.node.scale=Vector3.ONE*float(model_scales[a.card])*maxf(0.02,1.0-smoothstep(0.45,1.0,a.gone))
			if a.gone>=1.0:
				a.node.queue_free();fallen.remove_at(i)

func _animate_one(a:Dictionary,d:float,alive:bool)->void:
	var anim:AnimationPlayer=a.anim
	if d<=0.0:
		anim.speed_scale=0.0;return
	if a.flash>0.0:
		a.flash-=d
		for m:MeshInstance3D in a.meshes:m.material_overlay=fx.flash if a.flash>0.0 else null
	if a.stop>0.0: # 멈칫: 동작만 멈추고 살짝 떨린다
		a.stop-=d;d*=0.12
	anim.speed_scale=pace*tempo*float(a.rate)
	if a.stop>0.0:anim.speed_scale*=0.12
	a.busy=maxf(0.0,a.busy-d);a.calm-=d
	var node:Node3D=a.node
	if a.wait>=0.0:
		a.wait-=d
		if a.wait<0.0:
			if alive:_begin_swing(a)
			else:
				_fall(a)
				if a.soul:fx.soul(a.at,Vector3(clampf(float(lines[1])+4.5,4.0,12.0),0,a.at.z*0.4)) # 규칙상 영혼이 쌓이는 죽음에만
				fx.dust(a.at,1.1)
	var moving:=false
	if alive: # 발을 디딘 동안(공격·막기·대기)에는 자리를 지키고, 옮길 때는 반드시 걷거나 뛴다
		var goal:Vector3=a.goal+a.dir*(0.9*smoothstep(0.0,0.5,rally[a.side]))
		var gap:Vector3=(goal-a.at)*Vector3(1,0,1)
		var far_:=gap.length()
		var front:=Vector3(1.0 if a.side==0 else -1.0,0,0)
		var stepping:bool=a.state in ["walk","run"]
		moving=a.strike<0.0 and a.busy<=(0.0 if not stepping else INF) and far_>(0.10 if stepping else 0.55)
		var want:=0.0
		if moving:
			var back:bool=far_<2.2 and gap.normalized().dot(front)<-0.25
			a.back=back
			a.facing=atan2(-gap.x,-gap.z) if back else atan2(gap.x,gap.z) # 물러설 때는 적을 본 채 뒷걸음
			want=clampf(far_*1.9,0.75,1.5 if back else (7.0 if a.role=="charge" else 4.4))
			if far_<2.4 and a.state!="run" and a.role!="charge":want=minf(want,float(weapon_info[a.card].gait.walk)*1.3) # 몇 걸음 거리는 걸어서 간다
		elif a.strike<0.0 and a.state in ["idle","ready"]:
			a.facing=(PI*0.5 if a.side==0 else -PI*0.5+sin(float(a.id)*2.3)*0.35)
		a.speed=move_toward(a.speed,want,(9.0 if want>float(a.speed) else 14.0)*d)
		if moving:a.at+=gap.normalized()*minf(float(a.speed)*d,far_)
		if a.hero==1 and a.card=="leon" and a.state=="run": # 첫 돌진에 금빛 사자가 함께 달린다
			a.hero=2;_skill("charge+leon",{"mid":a.at,"hero":a.at,"who":a,"side":int(a.side)})
		if a.rise>0.0:a.rise=maxf(0.0,a.rise-d/1.1)
	var reach:=0.0
	if a.strike>=0.0: # 뒤로 당겼다가(준비) 파고들며 베고, 천천히 제자리로
		a.clock+=d
		var t:float=a.clock/maxf(0.05,a.strike)
		var far:=0.0 if a.ranged else (0.34 if a.role=="charge" else 0.08)
		if far>0.0:
			if t<0.5:reach=-0.07*smoothstep(0.0,0.5,t)
			elif t<1.0:reach=lerpf(-0.07,far,smoothstep(0.5,1.0,t))
			else:
				var back:float=(a.clock-a.strike)/0.85
				reach=far*(1.0-smoothstep(0.0,1.0,back))
		if not a.ranged and t>0.60 and a.clock<a.strike+0.12 and weapon_info[a.card].bone!="":
			fx.trail_point(int(a.id),int(a.side),_weapon_point(a,weapon_info[a.card].tip),_weapon_point(a,weapon_info[a.card].base))
		if a.target>=0 and a.clock>=a.strike:
			var target:int=a.target
			var dir:Vector3=a.dir
			a.target=-1
			if a.ranged:
				var goal:Vector3=last_positions.get(target,a.at+dir*6.0)
				fx.arrow(node.position+dir*0.5+Vector3(0,1.45,0),Vector3(goal.x,1.15,goal.z),int(a.side),_land.bind(a,target,dir),1.9 if a.side==0 else 0.5)
			else:_land(a,target,dir)
		if a.clock>a.strike+0.10:fx.trail_end(int(a.id))
		if a.clock>a.strike+0.9 or a.busy<=0.0:
			a.strike=-1.0;fx.trail_end(int(a.id))
	if a.lift!=0.0 or a.air>0.0: # 붕 떴다가 떨어진다
		a.air+=a.lift*d;a.lift-=9.8*d
		if a.air<=0.0:a.air=0.0;a.lift=0.0;fx.dust(a.at,1.5)
	a.push=(a.push as Vector3)*exp(-d*3.6)
	var loose:float=0.62 if (a.air>0.0 or a.state in ["knockdown","roll","slip"] or (not alive and a.cause in ["charge","fire"])) else (0.24 if a.state=="stagger" else 0.07)
	a.at+=(a.push as Vector3)*d*loose*3.6*0.45 # 밀린 자리에서 다시 시작한다
	node.position=a.at+a.dir*reach+Vector3(0,-2.3*smoothstep(0.0,1.0,a.rise)+float(a.air),0)
	node.rotation.y=lerp_angle(node.rotation.y,a.facing,1.0-exp(-d*6.0))
	if not alive:return
	if moving and a.state=="run":
		a.dust-=d
		if a.dust<=0.0:a.dust=0.24 if a.role=="charge" else 0.42;fx.dust(a.at,0.9 if a.role=="charge" else 0.5)
	if a.state=="knockdown" and a.busy<=0.0: # 넘어진 뒤에는 반드시 일어난다
		fx.dust(a.at,1.2);_play(a,"getup",0.0,1.15);return
	if a.state in FLOORED and a.busy>0.0:return
	if a.cheer>=0.0 and a.busy<=0.0 and not moving:
		a.cheer-=d
		if a.cheer<0.0:
			_play(a,"victory",0.0,float(a.tempo));a.cheer=randf_range(0.3,1.2);return
	if a.busy<=0.0 or (moving and a.busy<0.2 and a.state in ["hit","block"]):
		if not moving and a.role=="spear" and (a.anim as AnimationPlayer).has_animation("block") and _charger_near(a):
			_play(a,"block",0.0,0.7);return
		var gait:Dictionary=weapon_info[a.card].gait
		var quick:bool=float(a.speed)>(float(gait.walk)*1.25 if a.state=="run" else float(gait.walk)*1.55) and not a.back
		_play(a,("run" if quick else "walk") if moving else _stance(a,d))
		if moving:a.rate=clampf(float(a.speed)/maxf(0.3,float(gait["run" if quick else "walk"])),0.55,1.9)*(-1.0 if a.back else 1.0) # 걸음 빠르기를 실제 발 움직임에 맞춘다
		else:a.rate=float(a.tempo) # 숨 쉬는 박자가 사람마다 다르다

# 서 있는 모습: 적이 멀면 편하게, 가까우면 준비 자세. 신호가 번지듯 앞줄부터 차례로 몸을 낮춘다
func _stance(a:Dictionary,d:float)->String:
	if not (a.anim as AnimationPlayer).has_animation("ready"):return "idle"
	var near:=INF
	for foe:Dictionary in actors.values():
		if not foe.is_empty() and foe.side!=a.side:near=minf(near,a.at.distance_to(foe.at))
	near-=3.0 if a.ranged else (1.8 if a.role=="spear" else 0.0) # 뒷줄도 앞줄과 함께 자세를 잡는다
	if near>READY_RANGE+(1.5 if a.state=="ready" else 0.0):
		a.alert=-1.0;return "idle"
	if a.alert<0.0:a.alert=0.06*absf(a.at.x-float(lines[a.side]))*2.0+fposmod(float(a.id)*0.137,0.35)
	if a.alert>0.0:
		a.alert=maxf(0.0,a.alert-maxf(d,0.016))
		return "ready" if a.state=="ready" else "idle"
	return "ready"

# 전투가 끝나면 이긴 쪽이 차례로 무기를 들어 올린다
func celebrate(side:int)->void:
	for a:Dictionary in actors.values():
		if not a.is_empty() and int(a.side)==side and (a.anim as AnimationPlayer).has_animation("victory"):a.cheer=randf_range(0.1,0.9)

func _charger_near(a:Dictionary)->bool:
	for foe:Dictionary in actors.values():
		if not foe.is_empty() and foe.side!=a.side and foe.role=="charge" and foe.at.distance_to(a.at)<6.5:return true
	return false

# ── 카드 장면 ── 전투가 남긴 기록(주문·부활)을 읽어 그 카드에 맞는 장면을 보여 준다.
var seen_events := 0
func show_events(events:Array,units:Array)->void:
	if events.size()<seen_events:seen_events=0
	for i in range(seen_events,events.size()):
		var e:Dictionary=events[i]
		if e.kind=="spell":_cast(str(e.card),int(e.side),units)
		elif e.kind=="leader_active":_cast("leader+"+str(e.card),int(e.side),units)
		elif e.kind=="deploy" and _scene_for(str(e.card))!=null: # 새 부대가 나오는 자리에 진영 문양
			fx.sigil(Vector3(-11.2 if int(e.side)==0 else 11.2,0,0),int(e.side),5.6,1.9)
	seen_events=events.size()

func _spots(side:int,units:Array,limit:int)->Array[Vector3]:
	var out:Array[Vector3]=[]
	for u in units:
		if int(u.side)!=side or out.size()>=limit:continue
		var a:Dictionary=actors.get(int(u.id),{})
		out.append(a.at if not a.is_empty() else Vector3(u.pos.x,0,u.pos.y))
	return out

func _cast(card:String,side:int,units:Array)->void:
	var own:=_spots(side,units,14)
	var foes:=_spots(1-side,units,14)
	var mid:=Vector3.ZERO
	for p in own:mid+=p/maxf(1.0,own.size())
	match card:
		"order":rally[side]=1.6 # 총공격: 모두 앞으로 몰아친다
		"fire": # 화염구: 하늘에서 떨어져 터진다
			if not foes.is_empty():
				var to:Vector3=foes[0]
				for a:Dictionary in fallen: # 화염구가 떨어질 때까지 버티다가 튕겨 나간다
					if a.side!=side and a.state!="death" and a.at.distance_to(to)<4.5:a.cause="fire";a.wait=0.56;a.blow=((a.at-to)*Vector3(1,0,1)+Vector3(1.0 if side==0 else -1.0,0,0)).normalized()
				fx.meteor(to,func()->void:
					fx.explosion(to);fx.burst(to,Color("#ff9a3c"),14);fx.ring(to,Color(1.0,0.55,0.2,0.9),7.5,0.6);fx.dust(to,2.6);shake=maxf(shake,1.0)
					for a:Dictionary in actors.values():
						if not a.is_empty() and a.side!=side and a.at.distance_to(to)<3.6:a.push+=((a.at-to) as Vector3).normalized()*3.0)
		"mist": # 부패의 안개: 적의 발밑에 깔린다
			for p in foes:
				for k in range(2):fx.mist(p+Vector3(randf_range(-0.8,0.8),0,randf_range(-0.8,0.8)),Color(0.45,0.85,0.45,0.42),3.0,4.5)
	var place:={"mid":mid,"own":own,"foes":foes,"side":side}
	for name_:String in HEROES: # 함께 쓰면 더 커지는 기술: 표에 "카드+영웅" 이 있으면 같이 보여 준다
		var h:=_hero(side,name_)
		if not h.is_empty() and skills.has(card+"+"+name_):_skill(card+"+"+name_,place.merged({"hero":h.at,"who":h}),h)
	_skill(card,place)

func _skill(key:String,place:Dictionary,who:={})->void:
	var page:Dictionary=skills.play(key,place)
	if page.is_empty():return
	slow=maxf(slow,float(page.get("느림",0.0)));shake=maxf(shake,float(page.get("흔들림",0.0)))
	if not who.is_empty() and page.has("몸짓") and (who.anim as AnimationPlayer).has_animation(str(page["몸짓"])):
		who.strike=-1.0;who.busy=0.0;_play(who,str(page["몸짓"]),0.0,0.9)

func set_act(act:int)->void:
	court.set_act(act)

func actor_count()->int:
	var n:=0
	for a:Dictionary in actors.values():
		if not a.is_empty():n+=1
	return n

func set_focus(enabled:bool)->void:
	focus_enabled=enabled
	_frame_camera(0.0)

func _process(delta:float)->void:
	_animate_actors(delta)
	beat+=delta*pace
	for i in range(2):rally[i]=maxf(0.0,rally[i]-delta*pace)
	skills.tick(delta*pace);fx.tick(delta*pace)
	court.tick(delta,view_size)
	var sky:Array=SKIES[court.act]
	var k:=1.0-exp(-delta*1.4)
	sun_.light_color=sun_.light_color.lerp(sky[0],k);sun_.light_energy=lerpf(sun_.light_energy,sky[1],k)
	env_.ambient_light_color=env_.ambient_light_color.lerp(sky[2],k);env_.ambient_light_energy=lerpf(env_.ambient_light_energy,sky[3],k)
	fill_.light_color=fill_.light_color.lerp(sky[4],k);fill_.light_energy=lerpf(fill_.light_energy,sky[5],k)
	shake=maxf(0.0,shake-delta*3.6)
	camera.h_offset=sin(Time.get_ticks_msec()*0.071)*0.07*shake*shake
	camera.v_offset=cos(Time.get_ticks_msec()*0.093)*0.07*shake*shake
	_frame_camera(delta)

func _frame_camera(delta:float)->void:
	if camera==null:return
	var viewport_size:Vector2=get_viewport().get_visible_rect().size
	var aspect:=maxf(0.5,viewport_size.x/maxf(1.0,viewport_size.y))
	target_center=Vector3(0,0.9,0)
	if focus_enabled and not last_positions.is_empty():
		var lo:=Vector3(INF,0,INF)
		var hi:=Vector3(-INF,0,-INF)
		var all_:=last_positions.values()
		for a:Dictionary in actors.values():
			if not a.is_empty():all_.append(a.at)
		for p:Vector3 in all_:
			lo.x=minf(lo.x,p.x);lo.z=minf(lo.z,p.z)
			hi.x=maxf(hi.x,p.x);hi.z=maxf(hi.z,p.z)
		target_center=Vector3((lo.x+hi.x)*0.5,0.9,(lo.z+hi.z)*0.5)
	var blend:=1.0-exp(-delta*3.0) # 영화처럼 천천히 따라간다
	camera_center=camera_center.lerp(target_center,blend)
	if not focus_enabled:camera_center=target_center
	_place_camera()
	# Full view includes the court. Focus view reserves all live units' entire model bounds,
	# expanding immediately rather than cutting off units, then easing in.
	var required:=maxf(13.0,30.0/aspect)
	if focus_enabled and not last_positions.is_empty():
		var horizontal:=0.0
		var vertical:=0.0
		var right:=camera.global_basis.x
		var up:=camera.global_basis.y
		var ahead:=-camera.global_basis.z
		var slope:=tan(deg_to_rad(FOV*0.5))
		var stand:=last_positions.values()
		for a:Dictionary in actors.values():
			if not a.is_empty():stand.append(a.at)
		for p:Vector3 in stand:
			for h in [0.0,UNIT_HEIGHT]:
				var d:=p+Vector3(0,h,0)-camera_center
				# 카메라에 가까운 병사일수록 화면 가장자리에 먼저 닿는다
				var near:=-d.dot(ahead)*slope
				horizontal=maxf(horizontal,absf(d.dot(right))+1.1+maxf(0.0,near)*aspect)
				vertical=maxf(vertical,absf(d.dot(up))+1.1+maxf(0.0,near))
		required=maxf(7.8,maxf(2.0*horizontal/aspect,2.0*vertical))
	if required>view_size:view_size=required
	else:view_size=lerpf(view_size,required,blend)
	_place_camera()

func _place_camera()->void:
	camera.position=camera_center+VIEW_OFFSET.normalized()*(view_size*0.5/tan(deg_to_rad(FOV*0.5)))
	camera.look_at(camera_center,Vector3.UP)

func check_camera_bounds()->bool:
	if camera==null:return false
	var size_:Vector2=get_viewport().get_visible_rect().size
	var rect:=Rect2(Vector2.ZERO,size_)
	for p:Vector3 in last_positions.values():
		for h in [0.0,UNIT_HEIGHT]:
			if not rect.has_point(camera.unproject_position(p+Vector3(0,h,0))):return false
	return true

func sync_units(units:Array)->void:
	if markers.size()!=2:return
	last_positions.clear()
	var counts:=[0,0]
	for u in units:
		var side:int=u.side
		var i:int=counts[side]
		if i>=MAX_UNITS: continue
		var p:=Vector3(u.pos.x,0.06,u.pos.y)
		markers[side].multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY if _scene_for(str(u.card))==null else Basis.from_scale(Vector3.ONE*0.001),p))
		last_positions[int(u.id)]=p
		counts[side]+=1
	for side in range(2): markers[side].multimesh.visible_instance_count=counts[side]
	marker_count=counts[0]+counts[1]
	if units.is_empty():_clear_actors()
	else:_sync_actors(units)
	_frame_camera(0.0)

func check_units(units:Array)->bool:
	if marker_count!=units.size() or last_positions.size()!=units.size():return false
	for u in units:
		if not last_positions.has(int(u.id)):return false
		if last_positions[int(u.id)].distance_to(Vector3(u.pos.x,0.06,u.pos.y))>0.0001:return false
	return floor_texture!=null and medallion_texture!=null and static_instances>0
