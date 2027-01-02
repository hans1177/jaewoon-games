extends SceneTree
const C=preload("res://head_lod_review.gd")
const NEAR_SHA:="970f7f5dc68b4f14985d452fbf9d50706a3aa05f04b564ebbfe922038bad440f"
const FAR_SHA:="00d77b53b481a85f2b47e4aa94d014ea892ecd59f100281bfb30abad6f8398a9"
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func load_model(path:String,hash:String)->Array:
	check(FileAccess.get_sha256(path)==hash,"unexpected input bytes")
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	check(doc.append_from_file(path,state)==OK,"import failure")
	var model:=doc.generate_scene(state)
	root.add_child(model)
	var head:MeshInstance3D
	var meshes:=model.find_children("*","MeshInstance3D",true,false)
	for m in meshes:
		if m.name==C.HEAD_NAME:
			check(head==null,"duplicate head")
			head=m
	check(meshes.size()==31 and head!=null,"mesh count or head missing")
	var skel:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [model,head,skel,player]
func snapshot(player:AnimationPlayer,s:Skeleton3D)->Array:
	var out:=[]
	for i in s.get_bone_count():
		out.append([s.get_bone_name(i),s.get_bone_parent(i),s.get_bone_rest(i)])
	for name in player.get_animation_list():
		var a:=player.get_animation(name)
		var clip:=[name,a.length,a.loop_mode]
		for t in a.get_track_count():
			var keys:=[]
			for k in a.track_get_key_count(t):
				keys.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k)])
			clip.append([a.track_get_path(t),a.track_get_type(t),keys])
		out.append(clip)
	return out
func body_resources(model:Node3D)->Dictionary:
	var out:={}
	for m in model.find_children("*","MeshInstance3D",true,false):
		if m.name!=C.HEAD_NAME:out[String(m.name)]=[m.mesh,m.skin,m.transform,m.material_override,m.skeleton]
	return out
func aim(camera:Camera3D,c:C,pixels:float)->void:
	var center:=c.head_center()
	var vh:=camera.get_viewport().get_visible_rect().size.y
	var distance:=c.head_world_height()*vh/(2.0*tan(deg_to_rad(camera.fov)*0.5)*pixels)
	camera.global_position=center+Vector3(0.0,0.0,distance)
	camera.look_at(center,Vector3.UP)
func compare(near_path:String,far_path:String,hz:int)->Dictionary:
	var a:=load_model(near_path,NEAR_SHA)
	var b:=load_model(far_path,FAR_SHA)
	var baseline:=load_model(near_path,NEAR_SHA)
	var model:Node3D=a[0]
	var head:MeshInstance3D=a[1]
	var skel:Skeleton3D=a[2]
	var ap:AnimationPlayer=a[3]
	var bsp:Skeleton3D=baseline[2]
	var bap:AnimationPlayer=baseline[3]
	var initial:=snapshot(ap,skel)
	check(initial==snapshot(b[3],b[2]),"head donor original clips/rest mismatch")
	var before_body:=body_resources(model)
	var original_skin:=head.skin
	var original_transform:=head.transform
	var original_skeleton_path:=head.skeleton
	var near_mesh:=head.mesh
	var far_mesh:Mesh=b[1].mesh
	# Reject a one-bind mismatch without modifying either source resource.
	var donor_head:MeshInstance3D=b[1]
	var donor_skin:=donor_head.skin
	var tampered:Skin=donor_skin.duplicate()
	var wrong:=tampered.get_bind_pose(0)
	wrong.origin+=Vector3(0.001,0,0)
	tampered.set_bind_pose(0,wrong)
	donor_head.skin=tampered
	var rejected:=C.new()
	check(not rejected.configure(head,skel,donor_head,b[2]),"tampered skin accepted")
	check(head.mesh==near_mesh and head.skin==original_skin,"rejected configure touched live head")
	donor_head.skin=donor_skin
	var lod:=C.new()
	check(lod.configure(head,skel,b[1],b[2]),"compatibility configuration rejected exact assets")
	if failures>0:return {"swaps":-1}
	# Donor freed, only the verified Mesh resource remains.
	b[0].free()
	check(is_instance_valid(far_mesh),"retained far resource died")
	check(model.find_children("*","Skeleton3D",true,false).size()==1 and model.find_children("*","MeshInstance3D",true,false).size()==31,"live body changed")
	var camera:=Camera3D.new()
	camera.fov=60.0
	root.add_child(camera)
	camera.current=true
	ap.play("walk",0.0,1.0)
	bap.play("walk",0.0,1.0)
	ap.advance(0.0)
	bap.advance(0.0)
	var frames:=0
	var switch_times:Array[float]=[]
	var last_swaps:=0
	var max_px_error:=0.0
	var dt:=1.0/float(hz)
	for frame in 3*hz:
		var t:=float(frame)/hz
		# 0-.4 near; .4-.8 far; .8-1.4 jitter within hysteresis band;
		# 1.4-1.8 near; 1.8-2.4 short alternating outside thresholds;
		# last .6s stable near: exactly two legitimate swaps.
		var px:=120.0
		if t>=0.4 and t<0.8:px=65.0
		elif t>=0.8 and t<1.4:px=90.0+7.0*sin(t*37.0)
		elif t>=1.8 and t<2.4:px=65.0 if int(floor((t-1.8)*15.0))%2==0 else 110.0
		if not ap.is_playing():
			ap.play("walk",0.0,1.0)
			bap.play("walk",0.0,1.0)
			ap.advance(0.0)
			bap.advance(0.0)
		ap.advance(dt)
		bap.advance(dt)
		aim(camera,lod,px)
		var measured:=lod.projected_pixels(camera)
		max_px_error=maxf(max_px_error,absf(measured-px))
		check(measured>0 and absf(measured-px)<0.1,"projection error")
		check(lod.tick(camera,dt),"tick")
		if lod.swaps!=last_swaps:
			switch_times.append(t+dt)
			last_swaps=lod.swaps
		check(head.mesh==(near_mesh if lod.is_near() else far_mesh),"wrong selected resource")
		check(head.skin==original_skin and head.transform==original_transform and head.skeleton==original_skeleton_path,"head binding or transform changed")
		check(ap.current_animation==bap.current_animation and ap.current_animation_position==bap.current_animation_position,"body clip clock changed")
		for k in skel.get_bone_count():
			check(skel.get_bone_global_pose(k)==bsp.get_bone_global_pose(k),"body pose matrix changed")
		frames+=1
	check(lod.swaps==2 and lod.is_near(),"unexpected thrashing or wrong final LOD")
	check(body_resources(model)==before_body,"body resources changed")
	check(snapshot(ap,skel)==initial,"body animations or rest changed")
	var swaps_before:=lod.swaps
	camera.global_position=lod.head_center()-Vector3(0,0,2)
	# Camera still points toward -Z, center now behind.
	check(not lod.tick(camera,dt) and lod.swaps==swaps_before,"behind-camera invalid state switched")
	print(hz,"Hz swaps=",lod.swaps," switch_times=",switch_times," frames=",frames," exact_body_matrices_per_frame=17 projection_max_error_px=",max_px_error)
	model.free()
	baseline[0].free()
	camera.free()
	return {"swaps":last_swaps,"switch_times":switch_times}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	root.size=Vector2i(960,540)
	var a:=compare(args[0],args[1],30)
	var b:=compare(args[0],args[1],60)
	check(a.swaps==2 and b.swaps==2,"frame-rate swap count")
	if a.has("switch_times") and b.has("switch_times"):
		for i in 2:check(absf(float(a.switch_times[i])-float(b.switch_times[i]))<=1.0/30.0+0.00001,"frame cadence mismatch")
	print("HEAD_LOD_FAILURES=",failures)
	quit(1 if failures else 0)
