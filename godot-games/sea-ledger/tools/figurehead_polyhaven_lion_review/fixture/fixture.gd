extends Node3D
var holder:Node3D
var camera:Camera3D
func bounds(n:Node3D) -> AABB:
	var acc:=AABB()
	var first:=true
	for m in n.find_children("*","MeshInstance3D",true,false):
		var a: AABB=(n.global_transform.affine_inverse()*m.global_transform)*m.get_aabb()
		acc=a if first else acc.merge(a)
		first=false
	return acc
func model(id:String)->Node3D:
	var s=load("res://assets/"+id+".glb").instantiate()
	holder.add_child(s)
	return s
func snap(id:String):
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img=get_viewport().get_texture().get_image()
	img.save_png("user://"+id+".png")
	print("NATIVE ",id," ",img.get_size())
func _ready():
	var env=WorldEnvironment.new()
	env.environment=Environment.new()
	env.environment.background_mode=Environment.BG_COLOR
	env.environment.background_color=Color("#292420")
	env.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color=Color("#e0c5a7")
	env.environment.ambient_light_energy=0.42
	add_child(env)
	for i in range(2):
		var light=DirectionalLight3D.new()
		add_child(light)
		light.rotation_degrees=Vector3(-42, -35 if i==0 else 140,0)
		light.light_energy=0.9 if i==0 else 0.45
	holder=Node3D.new()
	add_child(holder)
	camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.current=true
	for id in ["lion_source_exact","lion_polyhaven_decorative_candidate"]:
		for suffix in [""]:
			var s=model(id+suffix)
			var bb=bounds(s)
			print("BOUNDS ",id+suffix," ",bb)
			s.position=-bb.get_center()
			camera.position=Vector3(0.35,0.15,1).normalized()*20
			camera.look_at(Vector3.ZERO)
			camera.size=maxf(bb.size.length(),0.1)*1.20
			await snap(id+suffix)
			camera.position=Vector3(15,1,1)
			camera.look_at(Vector3.ZERO)
			await snap(id+suffix+"_face")
			holder.remove_child(s)
			s.queue_free()
	var ship=model("caravel")
	var bb=bounds(ship)
	var sc=30.0/maxf(0.01,maxf(bb.size.x,bb.size.z))
	ship.scale=Vector3.ONE*sc
	ship.rotation_degrees.y=90.0 if bb.size.x>bb.size.z else 0.0
	ship.position.y=-bb.position.y*sc-minf(bb.size.y*sc*0.18,30.0*0.075)
	print("SHIP_BOUNDS ",bb," SCALE ",sc," ROOT ",ship.transform)
	var anchor=ship.transform*Vector3(19.13232994,4.21994495,0)
	print("UPPER_STEM_VERTEX_RAW ",Vector3(19.13232994,4.21994495,0)," ROOT ",anchor)
	camera.position=anchor+Vector3(7,3,-4)
	camera.look_at(anchor)
	camera.size=7
	await snap("caravel_stock_close")
	var lion=load("res://assets/lion.glb").instantiate()
	ship.add_child(lion)
	await snap("caravel_lion_direct_mount_close")
	ship.remove_child(lion)
	lion.queue_free()
	var carved=load("res://assets/lion_polyhaven_decorative_candidate.glb").instantiate()
	ship.add_child(carved)
	await snap("caravel_polyhaven_close")
	camera.position=anchor+Vector3(-7,3,-4)
	camera.look_at(anchor)
	await snap("caravel_polyhaven_opposite")
	camera.position=Vector3(33,19,-18)
	camera.look_at(Vector3(0,9,0))
	camera.size=35
	await snap("caravel_polyhaven_whole")
	get_tree().quit()
