# Real 3D stone courtyard; tactical discs are explicit data markers, not character models.
extends Node3D

const ROOT := "res://assets/arena/"
const COLORS := [Color("#568bea"),Color("#57d4bb")]
const MAX_UNITS := 80
var markers: Array[MultiMeshInstance3D] = []
var last_positions: Dictionary = {}
var marker_count := 0
var floor_texture: Texture2D
var medallion_texture: Texture2D
var static_instances := 0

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

func _boxes(size_:Vector3,positions:Array[Vector3],mat:Material)->void:
	var mesh:=BoxMesh.new()
	mesh.size=size_
	mesh.material=mat
	var mm:=MultiMesh.new()
	mm.transform_format=MultiMesh.TRANSFORM_3D
	mm.mesh=mesh
	mm.instance_count=positions.size()
	for i in range(positions.size()): mm.set_instance_transform(i,Transform3D(Basis.IDENTITY,positions[i]))
	var n:=MultiMeshInstance3D.new()
	n.multimesh=mm
	add_child(n)
	static_instances+=positions.size()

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
	var n:=MultiMeshInstance3D.new()
	n.multimesh=mm
	n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)
	return n

func _ready()->void:
	floor_texture=load(ROOT+"stone.webp") as Texture2D
	medallion_texture=load(ROOT+"medallion.webp") as Texture2D
	var floor_mat:=_material(Color.WHITE,floor_texture,Vector3(6,4,1))
	var stone:=_material(Color("#948b7d"),floor_texture)
	var trim:=_material(Color("#c3aa83"),floor_texture)
	_plane(Vector2(34,20),Vector3(0,0,0),floor_mat)
	_plane(Vector2(11,11),Vector3(0,0.012,0),_material(Color.WHITE,medallion_texture))
	# Surrounding stepped platform and low stone parapet: all gameplay positions remain inside the open court.
	var bases:Array[Vector3]=[]
	var crowns:Array[Vector3]=[]
	var towers:Array[Vector3]=[]
	var plinths:Array[Vector3]=[]
	var caps:Array[Vector3]=[]
	for x in range(-16,17,2):
		for z in [-10.0,10.0]:
			bases.append(Vector3(x,0.4,z));crowns.append(Vector3(x,0.87,z))
	for z in range(-8,9,2):
		if abs(z)<4: continue # open left/right deployment entries
		for x in [-17.0,17.0]:
			bases.append(Vector3(x,0.4,z));crowns.append(Vector3(x,0.87,z))
	for x in [-15.0,-9.0,-3.0,3.0,9.0,15.0]:
		for z in [-10.0,10.0]:
			towers.append(Vector3(x,1.25,z));plinths.append(Vector3(x,0.16,z));caps.append(Vector3(x,2.55,z))
	_boxes(Vector3(1.94,0.8,0.8),bases,stone)
	_boxes(Vector3(2.0,0.14,1.0),crowns,trim)
	_boxes(Vector3(0.82,2.45,0.86),towers,stone)
	_boxes(Vector3(1.28,0.24,1.3),plinths,trim)
	_boxes(Vector3(1.2,0.22,1.2),caps,trim)
	var steps:Array[Vector3]=[Vector3(-18.0,-0.16,0),Vector3(18.0,-0.16,0)]
	_boxes(Vector3(2.0,0.30,7.0),steps,stone)
	var env:=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#263444")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#c7d5ed")
	env.environment.ambient_light_energy=0.7
	add_child(env)
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-55,-30,0)
	sun.light_color=Color("#ffe1b6")
	sun.light_energy=1.15
	sun.shadow_enabled=true
	add_child(sun)
	var fill:=DirectionalLight3D.new()
	fill.rotation_degrees=Vector3(-45,140,0)
	fill.light_color=Color("#83bec4")
	fill.light_energy=0.48
	add_child(fill)
	var cam:=Camera3D.new()
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=24.0
	cam.position=Vector3(0,20,20)
	add_child(cam)
	cam.look_at(Vector3(0,0,0),Vector3.UP)
	cam.current=true
	for side in range(2): markers.append(_disc_batch(side))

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

func check_units(units:Array)->bool:
	if marker_count!=units.size() or last_positions.size()!=units.size():return false
	for u in units:
		if not last_positions.has(int(u.id)):return false
		if last_positions[int(u.id)].distance_to(Vector3(u.pos.x,0.06,u.pos.y))>0.0001:return false
	return floor_texture!=null and medallion_texture!=null and static_instances>0
