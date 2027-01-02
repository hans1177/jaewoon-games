extends SceneTree
## Exact candidate rendered only in an isolated visible GL Compatibility fixture.
var stage:Node3D
var camera:Camera3D
var env:Environment
var meshes:Array
var previous:Array=[]
var ap:AnimationPlayer
var center:Vector3
var span:float
var output:String
var rows:Array=[]
func _initialize():
	call_deferred("run")
func fail(msg:String):
	printerr(msg)
	quit(2)
func setup_model(path:String)->bool:
	var doc=GLTFDocument.new()
	var state=GLTFState.new()
	if doc.append_from_file(path,state)!=OK:return false
	var model=doc.generate_scene(state)
	stage.add_child(model)
	meshes=model.find_children("*","MeshInstance3D",true,false)
	var animators=model.find_children("*","AnimationPlayer",true,false)
	if meshes.is_empty() or animators.size()!=1:return false
	ap=animators[0]
	var first=true
	var bounds=AABB()
	for m in meshes:
		var box=m.global_transform*m.get_aabb()
		bounds=box if first else bounds.merge(box)
		first=false
		previous.append(m.material_override)
	center=bounds.get_center()
	span=bounds.size.length()
	return is_finite(span) and span>0.001 and span<1000.0
func set_pose(clip:String,phase:float)->bool:
	if not ap.has_animation(clip):return false
	# Exact registered mallard: sparse Idle tracks must not inherit the
	# previous flight framing pose. Reset every bone before every clip.
	ap.stop()
	for sk in stage.find_children("*","Skeleton3D",true,false):
		sk.reset_bone_poses()
		sk.force_update_all_bone_transforms()
	var a=ap.get_animation(clip)
	ap.play(clip,0.0)
	ap.seek(a.length*clampf(phase,0.,0.99),true)
	ap.advance(0.)
	ap.pause()
	for sk in stage.find_children("*","Skeleton3D",true,false):
		sk.force_update_all_bone_transforms()
	return true
func frame_image()->Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()
func configure_view(direction:Vector3,up:Vector3):
	camera.position=center+direction.normalized()*span*2.5
	camera.look_at(center,up)
	camera.size=span*1.32
	camera.far=span*8.0
	camera.near=maxf(.0001,span*.001)
func capture(name:String,clip:String,phase:float,direction:Vector3,up:Vector3,mask:bool)->bool:
	if not set_pose(clip,phase):return false
	configure_view(direction,up)
	for i in meshes.size():meshes[i].material_override=previous[i]
	env.background_color=Color(0.20,0.22,0.25)
	var photo=await frame_image()
	if photo==null or photo.is_empty() or photo.save_png(output+"/"+name+".png")!=OK:return false
	if mask:
		var mat=StandardMaterial3D.new()
		mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color=Color.WHITE
		for m in meshes:m.material_override=mat
		env.background_color=Color.BLACK
		var binary=await frame_image()
		if binary==null or binary.is_empty() or binary.save_png(output+"/"+name+"_mask.png")!=OK:return false
		for i in meshes.size():meshes[i].material_override=previous[i]
	var rigs=stage.find_children("*","Skeleton3D",true,false)
	if rigs.size()!=1:return false
	var sk:Skeleton3D=rigs[0]
	if sk.get_bone_count()!=39:return false
	var l=sk.find_bone("wing_tip_L")
	var r=sk.find_bone("wing_tip_R")
	if l<0 or r<0:return false
	var width=absf(sk.get_bone_global_pose(l).origin.x-sk.get_bone_global_pose(r).origin.x)
	rows.append({"name":name,"clip":clip,"phase":phase,"mask":mask,"direction":[direction.x,direction.y,direction.z],"up":[up.x,up.y,up.z],"camera_size":camera.size,"pose_reset_before_capture":true,"wing_span_m":width,"bones":39})
	return true
func run():
	var args=OS.get_cmdline_user_args()
	if args.size()!=3:
		fail("expected model, output and exact species");return
	if DisplayServer.get_name()=="headless" or RenderingServer.get_video_adapter_name().is_empty():
		fail("real native renderer unavailable");return
	output=args[1]
	var species=args[2]
	if species!="wildduck":fail("exact mallard recapture only");return
	var plan={"turkey":["Idle","Fly_Glide","Walk"],"wildduck":["Idle","Fly_Glide","Fly_Flap"],"stingray":["Idle","Idle","Swim_Fast"],"dolphin":["Idle","Idle","Swim_Fast"],"orca":["Idle","Idle","Swim_Fast"],"oyster":["Idle","Idle","Inspect_Open"],"lobster":["Idle","Idle","Walk"],"manta":["Idle","Idle","Swim_Fast"]}
	if not plan.has(species):
		fail("unsupported visual profile");return
	var clips=plan[species]
	root.size=Vector2i(512,512)
	stage=Node3D.new()
	root.add_child(stage)
	env=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color(0.20,0.22,0.25)
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(0.72,0.76,0.82)
	env.ambient_light_energy=0.65
	var world=WorldEnvironment.new()
	world.environment=env
	stage.add_child(world)
	for i in 2:
		var light=DirectionalLight3D.new()
		light.rotation_degrees=Vector3(-38,-32,0) if i==0 else Vector3(-25,145,0)
		light.light_energy=0.85 if i==0 else 0.55
		stage.add_child(light)
	camera=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	stage.add_child(camera)
	camera.make_current()
	if not setup_model(args[0]):
		fail("exact candidate import or animation unavailable");return
	# Wildduck flight extends beyond its folded rest silhouette. Conservative
	# same-camera framing from actual posed rig endpoints, never cropped per frame.
	if species=="wildduck":
		for q in [[clips[1],0.0],[clips[2],0.35],[clips[2],0.85]]:
			if not set_pose(q[0],q[1]):
				fail("wildduck exact flight pose unavailable");return
			for sk in stage.find_children("*","Skeleton3D",true,false):
				for k in sk.get_bone_count():
					var pos: Vector3=sk.global_transform*sk.get_bone_global_pose(k).origin
					span=maxf(span,center.distance_to(pos)*2.3)
	## Source-bound camera convention: +Z=head, +Y=height. For the exact
	## dolphin/lobster horizontal dorsal sheet, image right=-Z, up=-X.
	## Do not derive the rotation by optimizing silhouette overlap.
	var dorsal_up=Vector3(-1,0,0) if species in ["dolphin","lobster"] else Vector3(0,0,1)
	var views=[
		["side",clips[0],0.0,Vector3(1,0,0),Vector3.UP,true],
		["front",clips[0],0.0,Vector3(0,0,1),Vector3.UP,true],
		["dorsal",clips[1],0.0,Vector3(0,1,0),dorsal_up,true],
		["iso",clips[0],0.0,Vector3(1,0.65,1),Vector3.UP,false],
		["motion",clips[2],0.35,Vector3(1,0.25,1),Vector3.UP,false]]
	if species=="wildduck":
		views.append(["motion_phase_b",clips[2],0.85,Vector3(1,0.25,1),Vector3.UP,false])
	if species=="dolphin":
		## Creative hidden-surface diagnostic only; not an observed scan.
		views.insert(3,["ventral",clips[0],0.0,Vector3(0,-1,0),Vector3(1,0,0),true])
	for view in views:
		var ok=await capture(view[0],view[1],view[2],view[3],view[4],view[5])
		if not ok:
			fail("real frame capture failed: "+view[0]);return
	var data={"schema":"sea-ledger-native-render-v1","engine":Engine.get_version_info().string,"engine_hash":Engine.get_version_info().hash,"display":DisplayServer.get_name(),"adapter":RenderingServer.get_video_adapter_name(),"rows":rows,"pose_reset_each_capture":true,"visual_approval":false,"production_activation":false}
	var f=FileAccess.open(output+"/capture.json",FileAccess.WRITE)
	if f==null:
		fail("cannot retain capture record");return
	f.store_string(JSON.stringify(data))
	f.close()
	print(JSON.stringify(data))
	quit()
