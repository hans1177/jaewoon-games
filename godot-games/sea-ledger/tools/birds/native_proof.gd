extends SceneTree
func _initialize():call_deferred("run")
func pose(ap:AnimationPlayer,sk:Skeleton3D,clip:String,tm:float):
	ap.play(clip)
	ap.seek(tm,true)
	ap.advance(0)
	sk.force_update_all_bone_transforms()
func measure(model:Node3D,sk:Skeleton3D,cam:Camera3D)->Dictionary:
	var lo:=Vector3(999,999,999)
	var hi:=Vector3(-999,-999,-999)
	var pl:=Vector2(99999,99999)
	var ph:=Vector2(-99999,-99999)
	var morph:=0.0
	for m0 in model.find_children("*","MeshInstance3D",true,false):
		var m:MeshInstance3D=m0
		if m.get_blend_shape_count()>0:morph=m.get_blend_shape_value(0)
		for si in m.mesh.get_surface_count():
			var a=m.mesh.surface_get_arrays(si)
			var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
			var bs:PackedInt32Array=a[Mesh.ARRAY_BONES]
			var ws:PackedFloat32Array=a[Mesh.ARRAY_WEIGHTS]
			var mv:PackedVector3Array=[]
			var blend=m.mesh.surface_get_blend_shape_arrays(si)
			if not blend.is_empty():mv=blend[0][Mesh.ARRAY_VERTEX]
			for i in vs.size():
				var src:=vs[i]
				if not mv.is_empty():
					if m.mesh.get_blend_shape_mode()==Mesh.BLEND_SHAPE_MODE_RELATIVE:src+=mv[i]*morph
					else:src=src.lerp(mv[i],morph)
				var v:=Vector3.ZERO
				for k in 4:
					var q:=bs[i*4+k]
					var w:=ws[i*4+k]
					if w<=0:continue
					var bone:=m.skin.get_bind_bone(q)
					if bone<0:bone=sk.find_bone(m.skin.get_bind_name(q))
					v+=(sk.get_bone_global_pose(bone)*m.skin.get_bind_pose(q)*src)*w
				lo=lo.min(v);hi=hi.max(v)
				var p:=cam.unproject_position(sk.global_transform*v)
				pl=pl.min(p);ph=ph.max(p)
	return {"lo":lo,"hi":hi,"span":hi-lo,"screen":ph-pl,"morph":morph}
func bone_y(sk:Skeleton3D,name:String)->float:
	return sk.get_bone_global_pose(sk.find_bone(name)).origin.y
func run():
	var files:=OS.get_cmdline_user_args()
	assert(files.size()>=1)
	var vp:=SubViewport.new()
	root.add_child(vp)
	vp.size=Vector2i(800,360)
	var cam:=Camera3D.new()
	vp.add_child(cam);cam.current=true;cam.position=Vector3(0,1.58,0);cam.fov=62
	var hold:=Node3D.new()
	vp.add_child(hold)
	var gd:=GLTFDocument.new()
	var st:=GLTFState.new()
	assert(gd.append_from_file(files[0],st)==OK)
	var model:Node3D=gd.generate_scene(st);hold.add_child(model)
	var ap:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	var sk:Skeleton3D=model.find_children("*","Skeleton3D",true,false)[0]
	assert(sk.get_bone_count()==58)
	assert(ap.get_animation_list().size()==14)
	var tris:=0
	for m in model.find_children("*","MeshInstance3D",true,false):
		for si in m.mesh.get_surface_count():tris+=m.mesh.surface_get_arrays(si)[Mesh.ARRAY_INDEX].size()/3
	model.scale=Vector3.ONE*(.64 if files.size()>1 and files[1]=="goose" else (.468 if files.size()>1 and files[1]=="duck" else .432))
	hold.position=Vector3(0,1.88,-7.2);hold.rotation.y=PI/2
	pose(ap,sk,"Idle",.2)
	var idle:=measure(model,sk,cam)
	pose(ap,sk,"Fly_Glide",.5)
	var glide:=measure(model,sk,cam)
	print("ACTUAL_BOUNDS idle=",idle," glide=",glide)
	assert(idle.morph>.95 and glide.morph<.05)
	assert(idle.span.x<glide.span.x*.52)
	var flapdiff:=0.0
	var prev:=Vector2.ZERO
	for i in range(9):
		pose(ap,sk,"Fly_Flap",float(i)*ap.get_animation("Fly_Flap").length/8.0)
		var x:=Vector2(bone_y(sk,"Wrist_L"),bone_y(sk,"Wrist_R"))
		if i>0:flapdiff=maxf(flapdiff,(x-prev).length())
		prev=x
	assert(flapdiff>.1)
	var gdlen:=ap.get_animation("Fly_Land").length
	var prev_m:=0.0
	for i in range(5):
		pose(ap,sk,"Fly_Land",float(i)*gdlen/4.0)
		var r:=measure(model,sk,cam)
		assert(r.morph>=prev_m-.01)
		prev_m=r.morph
	assert(prev_m>.94)
	var stance_lo:=99.
	var stance_hi:=-99.
	var swing_hi:=-99.
	var duration:=ap.get_animation("Walk").length
	var stance:=0.66 if files.size()>1 and files[1]=="goose" else (0.64 if files.size()>1 and files[1]=="duck" else 0.61)
	for i in range(32):
		var u:=float(i)/32
		pose(ap,sk,"Walk",u*duration)
		var y:=bone_y(sk,"Foot_L")
		if u<stance:stance_lo=minf(stance_lo,y);stance_hi=maxf(stance_hi,y)
		else:swing_hi=maxf(swing_hi,y)
	print("WALK_FEET stance_y_range=",stance_lo,"..",stance_hi," swing_max=",swing_hi," normalized units")
	assert(stance_hi-stance_lo<.035 and swing_hi>stance_hi+.025)
	for dim in [Vector2i(800,360),Vector2i(1280,720)]:
		vp.size=dim
		for fov in [62.,34.]:
			cam.fov=fov
			pose(ap,sk,"Fly_Glide",.5)
			for distance in [7.2,16.0,26.0]:
				hold.position.z=-distance
				var mm:=measure(model,sk,cam)
				print("ACTUAL_CAMERA ",dim," fov=",fov," dist=",distance," px=",mm.screen)
	print("NATIVE_AVIAN_PASS joints=",sk.get_bone_count()," clips=",ap.get_animation_list().size()," tris=",tris," morph=",prev_m," flap_wrist_delta=",flapdiff)
	root.remove_child(vp)
	vp.free()
	quit()
