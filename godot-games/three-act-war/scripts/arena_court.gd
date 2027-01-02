# arena_court.gd — 둥근 투기장 배경. 승인된 배경 원화 3장(새벽·노을·밤)을 그 그림의 카메라 자리에서
# 바닥·성벽·앞 난간에 비춰(투영) 입체로 만든다. 카메라가 움직이면 바닥·벽·난간이 서로 다르게 움직여 깊이가 생긴다.
extends Node3D
const PLATES := ["res://assets/arena/court_act1.webp","res://assets/arena/court_act2.webp","res://assets/arena/court_act3.webp"]
const SIZE := Vector2(1536,1024)
const FOCAL := 1097.0 # 원화의 초점 거리(픽셀): 바닥 문양의 타원 비율과 원근에서 잰 값
const CREST := Vector2(768,472) # 원화에서 바닥 문양의 가운데
const EYE := Vector3(0,11.77,18.45) # 원화를 그린 자리. 전체 보기 카메라와 같다
const AIM := Vector3(0,0.9,0)
# 성벽이 바닥과 만나는 선(원화 픽셀)
const WALL := [Vector2(-420,760),Vector2(-120,610),Vector2(0,548),Vector2(75,476),Vector2(195,366),Vector2(345,306),Vector2(560,287),Vector2(768,281),Vector2(985,287),Vector2(1190,306),Vector2(1335,366),Vector2(1455,462),Vector2(1536,548),Vector2(1660,610),Vector2(1960,760)]
# 앞 난간의 윗선(원화 픽셀)
const RAIL := [Vector2(-300,715),Vector2(0,714),Vector2(84,742),Vector2(145,722),Vector2(204,764),Vector2(206,818),Vector2(238,846),Vector2(290,824),Vector2(358,850),Vector2(360,904),Vector2(470,930),Vector2(514,902),Vector2(557,913),Vector2(560,950),Vector2(650,960),Vector2(890,960),Vector2(966,950),Vector2(968,912),Vector2(1016,902),Vector2(1062,928),Vector2(1174,906),Vector2(1176,848),Vector2(1236,825),Vector2(1320,870),Vector2(1336,830),Vector2(1350,738),Vector2(1402,717),Vector2(1454,744),Vector2(1536,722),Vector2(1836,722)]
const FIRES := [[Vector2(202,290),Vector2(205,366),0],[Vector2(340,266),Vector2(342,314),0],[Vector2(48,384),Vector2(50,500),0],[Vector2(1127,242),Vector2(1127,294),1],[Vector2(1320,282),Vector2(1318,352),1],[Vector2(1500,372),Vector2(1498,500),1]]
var mats: Array[ShaderMaterial] = []
var plates: Array[Texture2D] = []
var soft: Array[Texture2D] = []
var act := 0
var fade := 1.0
var pieces := 0
var fires: Array[Dictionary] = []
var clock := 0.0
var ref: Transform3D
var shift := 0.0

func setup(tile:Texture2D,crest:Texture2D)->void:
	ref=Transform3D(Basis.IDENTITY,EYE).looking_at(AIM,Vector3.UP)
	var o:=ref.affine_inverse()*Vector3.ZERO
	shift=CREST.y/SIZE.y+FOCAL/SIZE.y*(o.y/-o.z)
	for path:String in PLATES:
		var t:=load(path) as Texture2D
		plates.append(t)
		var small:=t.get_image()
		if small.is_compressed():small.decompress()
		small.resize(60,40,Image.INTERPOLATE_LANCZOS)
		soft.append(ImageTexture.create_from_image(small))
	var ground:=_material(true)
	ground.set_shader_parameter("tile",tile)
	ground.set_shader_parameter("crest",crest)
	var plane:=PlaneMesh.new()
	plane.size=Vector2(80,48)
	_add(plane,ground,Vector3(0,-0.02,6),2)
	_add(_wall(),_material(false),Vector3.ZERO,2)
	var rail:=_material(false)
	rail.render_priority=1
	_add(_rail(),rail,Vector3.ZERO,2)
	for f in FIRES:_fire(f[0],f[1],int(f[2]))
	_apply()

func _material(ground:bool)->ShaderMaterial:
	var sh:=Shader.new()
	sh.code="""shader_type spatial;
render_mode %s,specular_disabled,cull_disabled,fog_disabled;
uniform sampler2D plate_a:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D plate_b:source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D soft_a:source_color,filter_linear,repeat_disable;
uniform sampler2D soft_b:source_color,filter_linear,repeat_disable;
uniform sampler2D tile:source_color,filter_linear_mipmap_anisotropic,repeat_enable;
uniform sampler2D crest:source_color,filter_linear_mipmap,repeat_disable;
uniform mat4 ref_view;
uniform vec2 focal;
uniform float shift;
uniform float blend;
uniform float close_up;
uniform float plate_gain=0.25; // 원화 밝기와 같아지는 값(화면 픽셀로 맞춤)
varying vec3 world;
void vertex(){world=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;}
void fragment(){
	vec3 q=(ref_view*vec4(world,1.0)).xyz;
	vec2 uv=vec2(0.5+focal.x*q.x/-q.z,shift-focal.y*q.y/-q.z);
	uv.x=1.0-abs(1.0-abs(uv.x)); // 그림 바깥은 거울처럼 이어 붙여 끝이 줄무늬로 늘어지지 않게
	vec3 c=mix(texture(plate_a,uv).rgb,texture(plate_b,uv).rgb,blend);
	%s
	ALBEDO=c;
}
%s""" % ([ "ambient_light_disabled","""float inside=1.0-smoothstep(0.72,0.95,length(vec2(world.x/13.0,world.z/8.4)));
	vec3 light_=mix(texture(soft_a,uv).rgb,texture(soft_b,uv).rgb,blend);
	vec3 stone=texture(tile,world.xz/9.0).rgb;
	stone/=max(textureLod(tile,vec2(0.5),9.0).rgb,vec3(0.02));
	vec3 near_=light_*mix(vec3(1.0),stone,0.85);
	vec4 mark=texture(crest,world.xz/9.1+0.5);
	near_=mix(near_,near_*1.9*vec3(1.08,0.95,0.78),mark.a*0.55);
	c=mix(c,near_,close_up*inside);""","""void light(){
	DIFFUSE_LIGHT+=vec3(mix(0.36,1.0,ATTENUATION)*SPECULAR_AMOUNT*plate_gain); // 그림에 이미 빛이 있으므로 병사 그림자만 더한다
}"""] if ground else ["unshaded","",""])
	var m:=ShaderMaterial.new()
	m.shader=sh
	m.set_shader_parameter("ref_view",Projection(ref.affine_inverse()))
	m.set_shader_parameter("focal",Vector2(FOCAL/SIZE.x,FOCAL/SIZE.y))
	m.set_shader_parameter("shift",shift)
	mats.append(m)
	return m

func _add(mesh:Mesh,mat:Material,pos:Vector3,layer:int)->void:
	var n:=MeshInstance3D.new()
	n.mesh=mesh;n.material_override=mat;n.position=pos;n.layers=layer
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	pieces+=1

func _ray(px:Vector2)->Vector3: # 원화 픽셀 → 바라보는 방향
	return ref.basis*Vector3((px.x-SIZE.x*0.5)/FOCAL,(shift*SIZE.y-px.y)/FOCAL,-1.0)

func _on_floor(px:Vector2)->Vector3:
	var d:=_ray(px)
	return EYE+d*(-EYE.y/minf(d.y,-0.02))

func _strip(low:PackedVector3Array,high:PackedVector3Array)->ArrayMesh:
	var v:=PackedVector3Array();var idx:=PackedInt32Array()
	for i in range(low.size()):v.append(low[i]);v.append(high[i])
	for i in range(low.size()-1):idx.append_array([i*2,i*2+1,i*2+2,i*2+1,i*2+3,i*2+2])
	var arr:=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=v;arr[Mesh.ARRAY_INDEX]=idx
	var m:=ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	return m

func _wall()->ArrayMesh:
	var low:=PackedVector3Array();var high:=PackedVector3Array()
	for px:Vector2 in WALL:
		var p:=_on_floor(px)
		low.append(p+Vector3(0,-0.05,0));high.append(p+Vector3(0,34,0))
	return _strip(low,high)

func _rail()->ArrayMesh: # 앞 난간은 바닥보다 카메라에 가까이 떠 있어 카메라가 움직일 때 가장 크게 움직인다
	var low:=PackedVector3Array();var high:=PackedVector3Array()
	for px:Vector2 in RAIL:
		var far:=(_on_floor(px)-EYE).length()/_ray(px).length()
		high.append(EYE+_ray(px)*far*0.80)
		low.append(EYE+_ray(Vector2(px.x,1240))*far*0.80)
	return _strip(low,high)

func _fire(px:Vector2,foot:Vector2,kind:int)->void:
	var depth:=(_on_floor(foot)-EYE).length()/_ray(foot).length()
	var ramp:=Gradient.new()
	var color:=Color("#ffae4a") if kind==0 else Color("#48e6d2")
	ramp.set_color(0,Color(color,0.75));ramp.set_color(1,Color(color,0.0))
	var tex:=GradientTexture2D.new()
	tex.gradient=ramp;tex.fill=GradientTexture2D.FILL_RADIAL;tex.fill_from=Vector2(0.5,0.5);tex.fill_to=Vector2(0.5,0.0);tex.width=64;tex.height=64
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;m.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	m.billboard_mode=BaseMaterial3D.BILLBOARD_ENABLED;m.billboard_keep_scale=true;m.albedo_texture=tex
	var q:=QuadMesh.new()
	q.size=Vector2(3.0,3.0);q.material=m
	var n:=MeshInstance3D.new()
	n.mesh=q;n.position=EYE+_ray(px)*depth*0.97;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	fires.append({"node":n,"mat":m,"seed":px.x})

func set_act(next:int,now:=false)->void:
	next=clampi(next,0,2)
	if next==act and not now:return
	if now:
		act=next;fade=1.0
		_apply()
		return
	for m in mats:
		m.set_shader_parameter("plate_a",plates[act]);m.set_shader_parameter("soft_a",soft[act])
		m.set_shader_parameter("plate_b",plates[next]);m.set_shader_parameter("soft_b",soft[next])
		m.set_shader_parameter("blend",0.0)
	act=next;fade=0.0

func _apply()->void:
	for m in mats:
		for k in ["plate_a","plate_b"]:m.set_shader_parameter(k,plates[act])
		for k in ["soft_a","soft_b"]:m.set_shader_parameter(k,soft[act])
		m.set_shader_parameter("blend",1.0)

func tick(d:float,view_size:float)->void:
	clock+=d
	if fade<1.0:
		fade=minf(1.0,fade+d/2.5) # 막이 바뀌면 하늘이 서서히 넘어간다
		mats[0].set_shader_parameter("blend",smoothstep(0.0,1.0,fade))
		mats[1].set_shader_parameter("blend",smoothstep(0.0,1.0,fade));mats[2].set_shader_parameter("blend",smoothstep(0.0,1.0,fade))
	mats[0].set_shader_parameter("close_up",1.0-smoothstep(11.0,16.0,view_size))
	for f in fires:
		var k:=0.86+0.10*sin(clock*9.0+float(f.seed))+0.06*sin(clock*23.0+float(f.seed)*1.7)
		f.node.scale=Vector3.ONE*k
		f.mat.albedo_color=Color(1,1,1,0.75*k)
