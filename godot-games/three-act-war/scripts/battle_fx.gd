# battle_fx.gd — 전투 연출: 칼 궤적, 타격 불꽃, 화살, 먼지. 피해 계산과 무관하며 이미 정해진 결과를 보여 주기만 한다.
extends Node3D
const TINT := [Color("#ffd27a"),Color("#6ff0dc")] # 인간 금빛, 언데드 청록 (공식 전투 시안)
const MAX_ITEMS := 110
const TRAIL_LIFE := 0.22
var items: Array[Dictionary] = []
var trails: Array[Dictionary] = []
var trail_mesh := ImmediateMesh.new()
var spark_tex: Texture2D
var puff_tex: Texture2D
var flash: StandardMaterial3D
var glow: Array[StandardMaterial3D] = []

func _ready()->void:
	spark_tex=_texture(true)
	puff_tex=_texture(false)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.vertex_color_use_as_albedo=true
	var n:=MeshInstance3D.new()
	n.mesh=trail_mesh;n.material_override=mat
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	n.custom_aabb=AABB(Vector3(-20,-1,-14),Vector3(40,9,28))
	add_child(n)
	flash=StandardMaterial3D.new()
	flash.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	flash.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	flash.albedo_color=Color(1,0.92,0.78,0.34)
	for c in TINT:
		var g:=flash.duplicate() as StandardMaterial3D
		g.albedo_color=Color(c,0.55);glow.append(g)

func _texture(star:bool)->Texture2D:
	var img:=Image.create(96,96,false,Image.FORMAT_RGBA8)
	for y in range(96):
		for x in range(96):
			var d:=Vector2(x-47.5,y-47.5)/47.5
			var r:=d.length()
			var v:=pow(maxf(0.0,1.0-r),1.6)*0.75
			if star:
				var ray:=maxf(pow(absf(cos(d.angle()*3.0+0.2)),22.0),pow(absf(cos(d.angle()*2.0+0.7)),34.0)*0.7)
				v=clampf((1.0-r)*ray*1.7+pow(maxf(0.0,1.0-r*2.4),2.0)*1.8,0.0,1.0)
			img.set_pixel(x,y,Color(1,1,1,v if r<1.0 else 0.0))
	return ImageTexture.create_from_image(img)

func _sprite(tex:Texture2D,tint:Color,add:bool)->Sprite3D:
	var s:=Sprite3D.new()
	s.texture=tex;s.pixel_size=0.96/tex.get_width();s.billboard=BaseMaterial3D.BILLBOARD_ENABLED;s.shaded=false;s.modulate=tint
	if add:
		var m:=StandardMaterial3D.new()
		m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
		m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.billboard_keep_scale=true;m.albedo_texture=tex;m.albedo_color=tint;m.no_depth_test=true;m.render_priority=2 # 몸에 가려지지 않게
		s.material_override=m
	add_child(s)
	return s

func spark(at:Vector3,side:int,power:float)->void:
	if items.size()>=MAX_ITEMS:return
	items.append({"kind":"spark","node":_sprite(spark_tex,TINT[side],true),"at":at,"age":0.0,"life":0.18+0.07*power,"size":0.85+0.75*power,"turn":randf()*TAU})
	for i in range(3 if power<0.8 else 6): # 튀는 불티
		if items.size()>=MAX_ITEMS:return
		var v:=Vector3(randf_range(-1,1),randf_range(0.5,1.6),randf_range(-1,1))*(1.6+1.6*power)
		items.append({"kind":"ember","node":_sprite(puff_tex,TINT[side].lightened(0.3),true),"at":at,"vel":v,"age":0.0,"life":randf_range(0.22,0.38),"size":0.2})

func dust(at:Vector3,size:float)->void:
	if items.size()>=MAX_ITEMS:return
	items.append({"kind":"dust","node":_sprite(art("dust",puff_tex),Color(0.72,0.66,0.60,0.5),false),"at":at+Vector3(randf_range(-0.15,0.15),0.15,randf_range(-0.15,0.15)),"age":0.0,"life":0.5,"size":size})

func beam(at:Vector3,color:Color,wide:float,life:float)->void: # 하늘에서 내려오는 빛기둥
	if items.size()>=MAX_ITEMS:return
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.billboard_mode=BaseMaterial3D.BILLBOARD_FIXED_Y;m.albedo_texture=_shaft();m.albedo_color=color
	var q:=QuadMesh.new()
	q.size=Vector2(wide,7.0);q.material=m
	_hold(q,m,at+Vector3(0,3.4,0),"beam",life,color)

func ring(at:Vector3,color:Color,size:float,life:float)->void: # 바닥에 퍼지는 고리
	if items.size()>=MAX_ITEMS:return
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.albedo_texture=_halo();m.albedo_color=color
	var q:=PlaneMesh.new()
	q.size=Vector2(size,size);q.material=m
	_hold(q,m,at+Vector3(0,0.06,0),"ring",life,color)

# 그림 이펙트: assets/vfx/<이름>.webp 가 있으면 그 그림을, 없으면 코드로 만든 고리·빛을 쓴다
const ART := "res://assets/vfx/%s.webp"
var art_cache := {}
func art(name_:String,fallback:Texture2D)->Texture2D:
	if not art_cache.has(name_):art_cache[name_]=load(ART%name_) if ResourceLoader.exists(ART%name_) else null
	return art_cache[name_] if art_cache[name_]!=null else fallback

func sigil(at:Vector3,side:int,size:float,life:float)->void: # 바닥에 그려지며 천천히 도는 진영 문양
	if items.size()>=MAX_ITEMS:return
	var name_:="sigil_human" if side==0 else "sigil_undead"
	var color:=Color(Color.WHITE if art(name_,null)!=null else TINT[side],0.9 if size<7.0 else 0.75)
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	m.albedo_texture=art(name_,_halo());m.albedo_color=color
	var q:=PlaneMesh.new()
	q.size=Vector2(size,size);q.material=m
	_hold(q,m,at+Vector3(0,0.05,0),"sigil",life,color)

func soul(from:Vector3,to:Vector3)->void: # 쓰러진 언데드의 영혼이 떠올라 아군 뒤쪽으로 흘러간다
	if items.size()>=MAX_ITEMS:return
	items.append({"kind":"soul","node":_sprite(art("soul_flame",puff_tex),Color(1,1,1,0.9) if art("soul_flame",null)!=null else Color(0.42,1.0,0.88,0.9),true),"from":from+Vector3(0,0.5,0),"to":to+Vector3(0,2.6,0),"age":0.0,"life":randf_range(1.5,1.9),"sway":randf()*TAU,"tail":0.0})

func fade_away(at:Vector3,side:int)->void: # 쓰러진 병사가 흩어진다: 인간은 금빛 가루, 언데드는 청록 안개
	if side==1:mist(at+Vector3(0,-0.25,0),Color(0.35,0.75,0.66,0.36),1.8,1.5)
	for i in range(7 if side==0 else 4):
		if items.size()>=MAX_ITEMS:return
		items.append({"kind":"mote","node":_sprite(puff_tex,Color(TINT[side],0.9),true),"at":at+Vector3(randf_range(-0.8,0.8),randf_range(0.05,0.35),randf_range(-0.35,0.35)),"age":-i*0.08,"life":randf_range(0.8,1.3),"size":randf_range(0.12,0.22)})

func flash_art(name_:String,at:Vector3,size:float,life:float,flip:=false,alpha:=0.85,solid:=false)->void: # 그림 한 장이 번쩍였다 사라진다(할퀸 자국·칼자국·방어막)
	var tex:=art(name_,null)
	if tex==null or items.size()>=MAX_ITEMS:return
	var s:=_sprite(tex,Color(1,1,1,alpha),true)
	if solid:_solid(s)
	s.flip_h=flip
	items.append({"kind":"card","node":s,"at":at,"age":0.0,"life":life,"size":size,"alpha":alpha})

func rise_art(name_:String,at:Vector3,size:float,life:float,wait:=0.0,alpha:=0.9,solid:=false)->void: # 땅에서 솟았다가 사라지는 그림(영혼의 손·왕관 불꽃)
	var tex:=art(name_,null)
	if tex==null or items.size()>=MAX_ITEMS:return
	var s:=_sprite(tex,Color(1,1,1,0.0),true)
	if solid:_solid(s)
	items.append({"kind":"rise","node":s,"at":at,"age":-wait,"life":life,"size":size,"alpha":alpha})

func decal(name_:String,at:Vector3,size:float,life:float,color:=Color(1,1,1,0.95),solid:=false)->void: # 바닥에 번지는 그림(갈라진 땅)
	var tex:=art(name_,null)
	if tex==null or items.size()>=MAX_ITEMS:return
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD;m.cull_mode=BaseMaterial3D.CULL_DISABLED
	if solid:m.blend_mode=BaseMaterial3D.BLEND_MODE_MIX
	m.albedo_texture=tex;m.albedo_color=color
	var q:=PlaneMesh.new()
	q.size=Vector2(size,size);q.material=m
	_hold(q,m,at+Vector3(0,0.07,0),"decal",life,color)

func _solid(s:Sprite3D)->void: # 뼈·쇠·돌처럼 비치지 않는 그림
	(s.material_override as StandardMaterial3D).blend_mode=BaseMaterial3D.BLEND_MODE_MIX

func sweep_art(name_:String,from:Vector3,to:Vector3,size:float,life:float,flip:bool,alpha:float,solid:=false)->void: # 전장을 가로지르는 그림(기병 잔상·쏟아지는 화살)
	var tex:=art(name_,null)
	if tex==null or items.size()>=MAX_ITEMS:return
	var s:=_sprite(tex,Color(1,1,1,0.0),true)
	if solid:_solid(s)
	s.flip_h=flip
	items.append({"kind":"sweep","node":s,"from":from,"to":to,"age":0.0,"life":life,"size":size,"alpha":alpha})

func follow_art(name_:String,who:Dictionary,offset:Vector3,size:float,life:float,flip:bool,alpha:float)->void: # 병사를 따라 달리는 그림(금빛 사자)
	var tex:=art(name_,null)
	if tex==null or items.size()>=MAX_ITEMS:return
	var s:=_sprite(tex,Color(1,1,1,0.0),true)
	s.flip_h=flip
	items.append({"kind":"follow","node":s,"who":who,"offset":offset,"age":0.0,"life":life,"size":size,"alpha":alpha})

func explosion(at:Vector3)->void: # 네 칸 그림으로 커지는 폭발
	var tex:=art("explosion",null)
	if tex==null:return
	var s:=_sprite(tex,Color.WHITE,true)
	s.hframes=2;s.vframes=2
	items.append({"kind":"boom","node":s,"at":at+Vector3(0,1.3,0),"age":0.0,"life":0.55,"size":9.5})

func heal(at:Vector3)->void: # 치유: 몸을 감싸며 떠오르는 작은 빛
	if items.size()>=MAX_ITEMS:return
	items.append({"kind":"spark","node":_sprite(art("heal_glow",puff_tex),Color(0.95,1.0,0.8,0.8),true),"at":at+Vector3(0,1.0,0),"age":0.0,"life":0.8,"size":2.0,"turn":0.0})
	for i in range(5):
		if items.size()>=MAX_ITEMS:return
		items.append({"kind":"mote","node":_sprite(puff_tex,Color(0.9,1.0,0.6,0.9),true),"at":at+Vector3(randf_range(-0.45,0.45),randf_range(0.2,0.9),randf_range(-0.45,0.45)),"age":-i*0.07,"life":0.9,"size":0.16})

func _hold(mesh:Mesh,m:StandardMaterial3D,at:Vector3,kind:String,life:float,color:Color)->void:
	var n:=MeshInstance3D.new()
	n.mesh=mesh;n.position=at;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	items.append({"kind":kind,"node":n,"mat":m,"alpha":color.a,"age":0.0,"life":life})

func mist(at:Vector3,color:Color,size:float,life:float)->void: # 바닥에 깔려 흐르는 안개
	if items.size()>=MAX_ITEMS:return
	items.append({"kind":"mist","node":_sprite(puff_tex,color,false),"at":at+Vector3(0,0.5,0),"drift":Vector3(randf_range(-0.5,0.5),0.08,randf_range(-0.3,0.3)),"alpha":color.a,"age":-randf()*0.5,"life":life,"size":size})

func meteor(to:Vector3,landed:Callable)->void:
	items.append({"kind":"meteor","node":_sprite(spark_tex,Color("#ff9a3c"),true),"from":to+Vector3(-5.5,11,-3),"to":to+Vector3(0,0.6,0),"age":0.0,"life":0.55,"landed":landed})

func burst(at:Vector3,color:Color,count:int)->void:
	items.append({"kind":"spark","node":_sprite(spark_tex,color,true),"at":at+Vector3(0,0.9,0),"age":0.0,"life":0.42,"size":4.6,"turn":0.0})
	for i in range(count):
		var v:=Vector3(randf_range(-1,1),randf_range(0.6,1.8),randf_range(-1,1))*4.2
		items.append({"kind":"ember","node":_sprite(puff_tex,color.lightened(0.2),true),"at":at+Vector3(0,0.6,0),"vel":v,"age":0.0,"life":randf_range(0.45,0.8),"size":0.32})

var shaft_tex: Texture2D
var halo_tex: Texture2D
func _shaft()->Texture2D:
	if shaft_tex==null:
		var img:=Image.create(32,64,false,Image.FORMAT_RGBA8)
		for y in range(64):
			for x in range(32):
				var side:=1.0-absf(x-15.5)/15.5
				img.set_pixel(x,y,Color(1,1,1,pow(side,1.8)*smoothstep(0.0,0.45,y/63.0)))
		shaft_tex=ImageTexture.create_from_image(img)
	return shaft_tex

func _halo()->Texture2D:
	if halo_tex==null:
		var img:=Image.create(96,96,false,Image.FORMAT_RGBA8)
		for y in range(96):
			for x in range(96):
				var r:=Vector2(x-47.5,y-47.5).length()/47.5
				img.set_pixel(x,y,Color(1,1,1,clampf(exp(-pow((r-0.82)/0.07,2.0))+exp(-pow((r-0.6)/0.25,2.0))*0.22,0.0,1.0) if r<1.0 else 0.0))
		halo_tex=ImageTexture.create_from_image(img)
	return halo_tex

func arrow(from:Vector3,to:Vector3,side:int,landed:Callable,lob:=0.0)->void:
	var shaft:=BoxMesh.new()
	shaft.size=Vector3(0.035,0.035,0.8)
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;mat.albedo_color=Color("#d8c29a") if side==0 else Color("#a9efe2")
	shaft.material=mat
	var n:=MeshInstance3D.new()
	n.mesh=shaft;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	items.append({"kind":"arrow","node":n,"from":from,"to":to,"age":0.0,"life":clampf(from.distance_to(to)/22.0,0.12,0.45)+lob*0.16,"landed":landed,"lob":lob})

# 칼끝·칼밑이 지나간 자리를 이어 반달 모양 궤적을 만든다
func trail_point(key:int,side:int,tip:Vector3,base:Vector3)->void:
	for t in trails:
		if t.key==key and not t.closed:
			t.pts.append([tip,base,0.0]);return
	trails.append({"key":key,"side":side,"closed":false,"pts":[[tip,base,0.0]]})

func trail_end(key:int)->void:
	for t in trails:
		if t.key==key:t.closed=true

func clear()->void:
	for e in items:e.node.queue_free()
	items.clear();trails.clear();trail_mesh.clear_surfaces()

func tick(d:float)->void:
	if d<=0.0:return
	for i in range(items.size()-1,-1,-1):
		var e:Dictionary=items[i]
		e.age+=d
		var t:float=e.age/e.life
		var node:Node3D=e.node
		if t>=1.0:
			items.remove_at(i);node.queue_free()
			if e.kind in ["arrow","meteor"] and (e.landed as Callable).is_valid():(e.landed as Callable).call()
			continue
		match e.kind:
			"spark":
				node.position=e.at
				node.scale=Vector3.ONE*float(e.size)*(0.55+0.75*sqrt(t))
				_fade(node,1.0-t*t)
			"ember":
				e.vel.y-=9.0*d
				e.at+=e.vel*d
				node.position=e.at;node.scale=Vector3.ONE*float(e.size)
				_fade(node,1.0-t)
			"dust":
				node.position=e.at+Vector3(0,0.35*t,0)
				node.scale=Vector3.ONE*float(e.size)*(0.5+0.9*t)
				(node as Sprite3D).modulate.a=0.42*(1.0-t)
			"beam":
				(e.mat as StandardMaterial3D).albedo_color.a=float(e.alpha)*smoothstep(0.0,0.2,t)*(1.0-smoothstep(0.55,1.0,t))
			"ring":
				node.scale=Vector3.ONE*lerpf(0.25,1.0,1.0-pow(1.0-t,3.0))
				(e.mat as StandardMaterial3D).albedo_color.a=float(e.alpha)*(1.0-t*t)
			"sigil":
				node.rotation.y+=d*0.35;node.scale=Vector3.ONE*lerpf(0.72,1.0,smoothstep(0.0,0.35,t))
				(e.mat as StandardMaterial3D).albedo_color.a=float(e.alpha)*smoothstep(0.0,0.22,t)*(1.0-smoothstep(0.62,1.0,t))
			"soul":
				var flow:=smoothstep(0.25,1.0,t)
				var side_:=Vector3(0,0,sin(e.age*4.0+e.sway)*0.35*sin(t*PI))
				node.position=(e.from as Vector3).lerp(e.to,flow)+Vector3(0,1.5*smoothstep(0.0,0.4,t)*(1.0-flow),0)+side_
				node.scale=Vector3.ONE*(0.95-0.35*t)
				_fade(node,0.9*smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.78,1.0,t)))
				e.tail+=d
				if e.tail>0.07 and items.size()<MAX_ITEMS-20:
					e.tail=0.0;items.append({"kind":"mote","node":_sprite(puff_tex,Color(0.42,1.0,0.88,0.5),true),"at":node.position,"age":0.0,"life":0.45,"size":0.34})
			"card":
				node.position=e.at;node.scale=Vector3.ONE*float(e.size)*(0.82+0.18*smoothstep(0.0,0.4,t))
				_fade(node,float(e.alpha)*smoothstep(0.0,0.12,t)*(1.0-smoothstep(0.45,1.0,t)))
			"rise":
				node.visible=e.age>0.0
				node.position=e.at+Vector3(0,lerpf(-0.45,0.35,smoothstep(0.0,0.5,t))*float(e.size)*0.5,0);node.scale=Vector3.ONE*float(e.size)
				_fade(node,float(e.alpha)*smoothstep(0.0,0.25,t)*(1.0-smoothstep(0.6,1.0,t)))
			"sweep":
				node.position=(e.from as Vector3).lerp(e.to,t);node.scale=Vector3.ONE*float(e.size)
				_fade(node,float(e.alpha)*smoothstep(0.0,0.15,t)*(1.0-smoothstep(0.72,1.0,t)))
			"decal":
				node.scale=Vector3.ONE*lerpf(0.25,1.0,smoothstep(0.0,0.4,t))
				(e.mat as StandardMaterial3D).albedo_color.a=float(e.alpha)*(1.0-smoothstep(0.55,1.0,t))
			"follow":
				node.position=(e.who.at as Vector3)+e.offset+Vector3(0,0.12*absf(sin(e.age*9.0)),0);node.scale=Vector3.ONE*float(e.size)
				_fade(node,float(e.alpha)*smoothstep(0.0,0.2,t)*(1.0-smoothstep(0.7,1.0,t)))
			"boom":
				node.position=e.at;node.scale=Vector3.ONE*float(e.size);(node as Sprite3D).frame=mini(3,int(t*4.6))
				_fade(node,1.0-smoothstep(0.7,1.0,t))
			"mote":
				node.visible=e.age>0.0
				node.position=e.at+Vector3(0,0.9*maxf(t,0.0),0);node.scale=Vector3.ONE*float(e.size)
				_fade(node,0.8*(1.0-maxf(t,0.0)))
			"mist":
				node.visible=e.age>0.0
				node.position=e.at+e.drift*e.age
				node.scale=Vector3.ONE*float(e.size)*(0.7+0.5*maxf(t,0.0))
				(node as Sprite3D).modulate.a=float(e.alpha)*smoothstep(0.0,0.25,t)*(1.0-smoothstep(0.6,1.0,t))
			"meteor":
				node.position=(e.from as Vector3).lerp(e.to,t*t);node.scale=Vector3.ONE*(1.6+1.2*t)
				if items.size()<MAX_ITEMS:items.append({"kind":"ember","node":_sprite(puff_tex,Color("#ffb35c"),true),"at":node.position,"vel":Vector3(randf_range(-0.5,0.5),0.8,randf_range(-0.5,0.5)),"age":0.0,"life":0.32,"size":0.9*(1.0-t*0.4)})
			"arrow":
				var p:=_arc(e,t)
				node.look_at_from_position(p,_arc(e,t+0.05)+Vector3(0.0001,0,0),Vector3.UP)
	_draw_trails(d)

func _fade(node:Node3D,a:float)->void:
	((node as Sprite3D).material_override as StandardMaterial3D).albedo_color.a=clampf(a,0.0,1.0)

func _arc(e:Dictionary,t:float)->Vector3:
	return (e.from as Vector3).lerp(e.to,t)+Vector3(0,sin(t*PI)*(0.35+float(e.get("lob",0.0))),0)

func _draw_trails(d:float)->void:
	trail_mesh.clear_surfaces()
	for i in range(trails.size()-1,-1,-1):
		var t:Dictionary=trails[i]
		var pts:Array=t.pts
		for p in pts:p[2]+=d
		while not pts.is_empty() and pts[0][2]>TRAIL_LIFE:pts.pop_front()
		if pts.is_empty():
			trails.remove_at(i);continue
		if pts.size()<2:continue
		var c:Color=TINT[t.side]
		trail_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for k in range(pts.size()-1):
			for s in range(4): # 프레임 사이를 곡선으로 메워 각지지 않게
				var w:=s/4.0
				var a:Array=pts[maxi(k-1,0)];var b:Array=pts[k];var e:Array=pts[k+1];var f:Array=pts[mini(k+2,pts.size()-1)]
				var fade:=1.0-lerpf(b[2],e[2],w)/TRAIL_LIFE
				_strip((b[0] as Vector3).cubic_interpolate(e[0],a[0],f[0],w),(b[1] as Vector3).cubic_interpolate(e[1],a[1],f[1],w),c,fade)
		_strip(pts[-1][0],pts[-1][1],c,1.0-pts[-1][2]/TRAIL_LIFE)
		trail_mesh.surface_end()

func _strip(tip:Vector3,base:Vector3,c:Color,fade:float)->void:
	trail_mesh.surface_set_color(Color(c.r,c.g,c.b,clampf(fade,0.0,1.0)))
	trail_mesh.surface_add_vertex(tip)
	trail_mesh.surface_set_color(Color(c.r,c.g,c.b,0.0))
	trail_mesh.surface_add_vertex(base)
