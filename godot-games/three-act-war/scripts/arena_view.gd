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
const VIEW_OFFSET := Vector3(0,12.5,24) # only the direction; distance follows view_size
const FOV := 34.0
var view_size := 16.0 # world height visible at the focus point
const UNIT_HEIGHT := 2.4 # every approved 3D model is fitted inside this height.
const MODEL_HEIGHT := 2.15
const RIDER_TORSO := 0.355 # head-to-pelvis length relative to MODEL_HEIGHT on the shared skeleton
const STEP := 0.25 # matches battle.gd fixed step
const LOOPS := ["idle","walk","run"]
const BODY_GAP := 1.0
const SPREAD_MAX := 1.1 # visual offset only
var pace := 1.0 # battle speed; 0 while paused
var model_scenes: Dictionary = {} # card id -> PackedScene, or null when no approved model exists
var model_scales: Dictionary = {}
var actors: Dictionary = {} # unit id -> actor state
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

# 원화에서 오려 낸 세움판. 카메라가 한 방향이라 전장 쪽으로 살짝 돌려 세우면 입체로 보인다.
func _stand(name_:String,pos:Vector3,height:float,turn:=0.0,tint:=Color.WHITE)->void:
	var tex:=load(ROOT+name_+".webp") as Texture2D
	if tex==null:return
	var mesh:=QuadMesh.new()
	mesh.size=Vector2(height*tex.get_width()/float(tex.get_height()),height)
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=tex
	mat.albedo_color=tint
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold=0.5
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mesh.material=mat
	var n:=MeshInstance3D.new()
	n.mesh=mesh
	n.position=pos+Vector3(0,height*0.5-0.05,0)
	n.rotation.y=turn
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	static_instances+=1

func _glow(pos:Vector3,color:Color,size_:float)->void:
	var ramp:=Gradient.new()
	ramp.set_color(0,Color(color,0.85));ramp.set_color(1,Color(color,0.0))
	var tex:=GradientTexture2D.new()
	tex.gradient=ramp;tex.fill=GradientTexture2D.FILL_RADIAL;tex.fill_from=Vector2(0.5,0.5);tex.fill_to=Vector2(0.5,0.0);tex.width=64;tex.height=64
	var s:=Sprite3D.new()
	s.texture=tex;s.pixel_size=size_/64.0;s.billboard=BaseMaterial3D.BILLBOARD_ENABLED;s.position=pos;s.shaded=false
	add_child(s)

func _ready()->void:
	floor_texture=load(ROOT+"floor.webp") as Texture2D
	medallion_texture=load(ROOT+"crest.webp") as Texture2D
	# 바닥: 시안처럼 어두운 돌. 문양은 병사를 가리지 않게 옅게.
	_plane(Vector2(90,42.2),Vector3(0,-0.02,10.2),_material(Color("#cfc6cc"),floor_texture,Vector3(6.4,3.0,1))) # 담장에서 끝난다
	var crest:=_material(Color(0.86,0.80,0.72,0.48),medallion_texture)
	crest.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	_plane(Vector2(11,11),Vector3(0,0.012,0),crest)
	for side in range(2): # 진영 출전선
		var x:float=-14.5 if side==0 else 14.5
		var edge:=_material(Color("#3f5f95") if side==0 else Color("#2f7d73"))
		_plane(Vector2(0.16,15),Vector3(x,0.014,0),edge)
	# 뒤쪽: 하늘과 산
	var sky:=load(ROOT+"backdrop.webp") as Texture2D
	var sky_mat:=StandardMaterial3D.new()
	sky_mat.albedo_texture=sky
	sky_mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	sky_mat.disable_fog=true
	var sky_mesh:=QuadMesh.new()
	sky_mesh.size=Vector2(104,39);sky_mesh.material=sky_mat
	var sky_node:=MeshInstance3D.new()
	sky_node.mesh=sky_mesh
	sky_node.position=Vector3(0,-16.5,-46)
	sky_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky_node)
	static_instances+=1
	# 경계 담장
	for i in range(11):
		var x:=-18.5+i*3.7
		_stand("low_wall",Vector3(x,0,-10.6),1.35,0.0,Color("#a79a94") if x<0 else Color("#8c9a9b"))
	# 왼쪽은 인간의 성, 오른쪽은 언데드의 폐허
	_stand("gate",Vector3(-15.5,0,-12.2),7.6,0.16,Color("#ecd9c6"))
	_stand("castle_wall",Vector3(-22.0,0,-11.2),4.6,0.30,Color("#dcc8ba"))
	_stand("castle_wall",Vector3(-9.3,0,-12.4),4.0,0.0,Color("#dcc8ba"))
	_stand("ruin_arch",Vector3(15.2,0,-12.2),7.8,-0.16,Color("#a9bfc4"))
	_stand("ruin_arch",Vector3(20.2,0,-11.0),6.2,-0.34,Color("#93a9b0"))
	_stand("broken_pillar",Vector3(10.6,0,-12.0),3.6,0.0,Color("#a3b6ba"))
	_stand("dead_tree",Vector3(23.6,0,-13.6),9.0,-0.2,Color("#7f9098"))
	for z in [-7.2]:
		_stand("flag",Vector3(-17.6,0,z),4.4,0.35)
		_stand("graves",Vector3(17.9,0,z),2.3,-0.35,Color("#a8bcc0"))
	for x in [6.6,12.6]:
		_stand("brazier",Vector3(-x,0,-9.9),1.9)
		_glow(Vector3(-x,2.15,-9.8),Color("#ffb04a"),2.2)
		_stand("soul_lantern",Vector3(x,0,-9.9),3.0)
		_glow(Vector3(x,2.2,-9.95),Color("#4fe0cf"),2.0)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#8e8796")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#b9c4de")
	env.environment.ambient_light_energy=0.62
	add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-42,-58,0) # 왼쪽 노을에서 들어오는 빛
	sun.light_color=Color("#ffd2a0")
	sun.light_energy=1.15
	sun.shadow_enabled=true
	sun.directional_shadow_max_distance=60.0
	add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-35,125,0)
	fill.light_color=Color("#7fc9cf")
	fill.light_energy=0.40
	add_child(fill)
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
	if not model_scales.has(u.card):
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
	if OS.has_feature("mobile"):
		for m:MeshInstance3D in node.find_children("*","MeshInstance3D",true,false):m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.scale=Vector3.ONE*float(model_scales[u.card])
	node.position=Vector3(p.x,0,p.z)
	var facing:float=PI*0.5 if int(u.side)==0 else -PI*0.5
	node.rotation.y=facing
	var actor:={"node":node,"anim":anim,"goal":node.position,"step":0.0,"facing":facing,"cool":float(u.cool),"hp":float(u.hp),"busy":0.0,"state":""}
	_play(actor,"idle",randf()) # 같은 병사끼리 박자가 겹치지 않게
	return actor

func _play(a:Dictionary,clip:String,at:=0.0)->void:
	var anim:AnimationPlayer=a.anim
	if not anim.has_animation(clip):return
	if a.state==clip and clip in LOOPS:return
	a.state=clip
	if clip not in LOOPS:anim.stop(true)
	anim.play(clip,0.15)
	if at>0.0:anim.seek(at*anim.current_animation_length,true)
	if clip not in LOOPS:a.busy=anim.current_animation_length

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
		a.step=(a.node as Node3D).position.distance_to(a.goal)
		if float(u.cool)>float(a.cool):
			_face_enemy(a,u,units)
			_play(a,"attack")
		elif float(u.hp)<float(a.hp) and a.busy<=0.0 and a.step<0.05 and float(u.cool)>0.3:_play(a,"hit")
		a.cool=float(u.cool);a.hp=float(u.hp)
	for id in actors.keys():
		if seen.has(id):continue
		var a:Dictionary=actors[id]
		actors.erase(id)
		if a.is_empty():continue
		_play(a,"death")
		a.busy+=0.9
		fallen.append(a)

# 전투 계산상 위치가 겹친 병사들을 화면에서만 벌려 세운다. 판정 위치(발밑 표시)는 바꾸지 않는다.
func _spread(units:Array)->Dictionary:
	var ids:Array[int]=[]
	var base:Array[Vector3]=[]
	for u in units:
		if _scene_for(str(u.card))==null or not last_positions.has(int(u.id)):continue
		ids.append(int(u.id));base.append(Vector3(u.pos.x,0,u.pos.y))
	var at:=base.duplicate()
	for pass_ in range(4):
		for i in range(at.size()):
			for j in range(i+1,at.size()):
				var d:Vector3=at[j]-at[i]
				var gap:=d.length()
				if gap>=BODY_GAP:continue
				if gap<0.02:
					var turn:=float((ids[i]*7+ids[j]*3)%12)/12.0*TAU # 같은 두 병사는 늘 같은 쪽으로 벌어진다
					d=Vector3(cos(turn),0,sin(turn));gap=1.0
				var push:Vector3=d/gap*(BODY_GAP-minf(gap,BODY_GAP)+0.02)*0.5
				at[i]-=push;at[j]+=push
	var result:={}
	for i in range(ids.size()):
		result[ids[i]]=base[i]+(at[i]-base[i]).limit_length(SPREAD_MAX)
	return result

func _face_enemy(a:Dictionary,u:Dictionary,units:Array)->void:
	var best:=INF
	for e in units:
		if e.side==u.side:continue
		var d:Vector2=e.pos-u.pos
		if d.length_squared()<best and d.length_squared()>0.0001:
			best=d.length_squared();a.facing=atan2(d.x,d.y)

func _clear_actors()->void:
	for a:Dictionary in actors.values():
		if not a.is_empty():a.node.queue_free()
	for a in fallen:a.node.queue_free()
	actors.clear();fallen.clear()

func _animate_actors(delta:float)->void:
	var d:=delta*pace
	for a:Dictionary in actors.values():
		if a.is_empty():continue
		(a.anim as AnimationPlayer).speed_scale=pace
		if d<=0.0:continue
		var node:Node3D=a.node
		var gap:Vector3=a.goal-node.position
		var moving:=gap.length()>0.02
		if moving:
			a.facing=atan2(gap.x,gap.z)
			node.position=node.position.move_toward(a.goal,maxf(float(a.step),0.05)/STEP*d)
		node.rotation.y=lerp_angle(node.rotation.y,a.facing,1.0-exp(-d*10.0))
		a.busy=maxf(0.0,a.busy-d)
		if a.busy<=0.0 or (moving and a.state=="hit"):_play(a,("run" if float(a.step)>0.8 else "walk") if moving else "idle")
	for i in range(fallen.size()-1,-1,-1):
		var a:Dictionary=fallen[i]
		(a.anim as AnimationPlayer).speed_scale=pace
		a.busy-=d
		if a.busy<=0.0:
			a.node.queue_free();fallen.remove_at(i)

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
	_frame_camera(delta)

func _frame_camera(delta:float)->void:
	if camera==null:return
	var viewport_size:Vector2=get_viewport().get_visible_rect().size
	var aspect:=maxf(0.5,viewport_size.x/maxf(1.0,viewport_size.y))
	target_center=Vector3(0,0.9,0)
	if focus_enabled and not last_positions.is_empty():
		var lo:=Vector3(INF,0,INF)
		var hi:=Vector3(-INF,0,-INF)
		for p:Vector3 in last_positions.values():
			lo.x=minf(lo.x,p.x);lo.z=minf(lo.z,p.z)
			hi.x=maxf(hi.x,p.x);hi.z=maxf(hi.z,p.z)
		target_center=Vector3((lo.x+hi.x)*0.5,0.9,(lo.z+hi.z)*0.5)
	var blend:=1.0-exp(-delta*8.0)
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
		for p:Vector3 in last_positions.values():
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
		markers[side].multimesh.set_instance_transform(i,Transform3D(Basis.IDENTITY,p))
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
