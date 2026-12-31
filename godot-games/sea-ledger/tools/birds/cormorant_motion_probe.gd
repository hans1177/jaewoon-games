extends SceneTree
## Actual Godot imported motion-only proof, no display/visual approval.
const NEW := ["Swim_Surface","Swim_Stroke","Swim_Glide","Dive","Surface"]
const LOOP := ["Swim_Surface","Swim_Stroke","Swim_Glide"]
const LEGS := ["hip","knee","hock","foot"]
const WINGS := ["wing_shoulder","wing_elbow","wing_wrist","wing_tip"]
var errors: Array=[]
func _initialize(): call_deferred("run")
func check(ok:bool, reason:String):
	if not ok and not errors.has(reason): errors.append(reason)
func loaded(path:String)->Array:
	var scene: Node
	if path.begins_with("res://"):
		var packed:=load(path) as PackedScene
		if packed==null: return []
		scene=packed.instantiate()
	else:
		var doc:=GLTFDocument.new()
		var state:=GLTFState.new()
		if doc.append_from_file(path,state)!=OK: return []
		# Explicit rest tracks prevent prior flight pose carrying to a folded wing.
		scene=doc.generate_scene(state,30.,false,false)
	root.add_child(scene)
	var animators:=scene.find_children("*","AnimationPlayer",true,false)
	var skeletons:=scene.find_children("*","Skeleton3D",true,false)
	if animators.size()!=1 or skeletons.size()!=1: return []
	return [scene,animators[0],skeletons[0]]
func at(ap:AnimationPlayer, sk:Skeleton3D, clip:String, f:float)->Array:
	ap.play(clip)
	ap.seek(ap.get_animation(clip).length*f,true)
	ap.advance(0.)
	sk.force_update_all_bone_transforms()
	var p:Array=[]
	for i in sk.get_bone_count():p.append(sk.get_bone_global_pose(i))
	return p
func qdist(a:Quaternion,b:Quaternion)->float:
	var minus:=sqrt(pow(a.x-b.x,2)+pow(a.y-b.y,2)+pow(a.z-b.z,2)+pow(a.w-b.w,2))
	var plus:=sqrt(pow(a.x+b.x,2)+pow(a.y+b.y,2)+pow(a.z+b.z,2)+pow(a.w+b.w,2))
	return 4.*asin(clampf(minf(minus,plus)*.5,0.,1.))
func diff(a:Array,b:Array)->float:
	var m:=0.
	for i in a.size():
		var x:Transform3D=a[i];var y:Transform3D=b[i]
		m=maxf(m,x.origin.distance_to(y.origin))
		m=maxf(m,qdist(x.basis.get_rotation_quaternion(),y.basis.get_rotation_quaternion()))
	return m
func run():
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2);return
	var prior:=loaded(args[0]);var rev:=loaded(args[1])
	if prior.size()!=3 or rev.size()!=3:
		quit(3);return
	var a:AnimationPlayer=prior[1];var b:AnimationPlayer=rev[1]
	var s:Skeleton3D=prior[2];var t:Skeleton3D=rev[2]
	check(s.get_bone_count()==39 and t.get_bone_count()==39,"bone count")
	check(a.get_animation_list().size()==10 and b.get_animation_list().size()==15,"clip count")
	for i in s.get_bone_count():
		check(s.get_bone_name(i)==t.get_bone_name(i) and s.get_bone_parent(i)==t.get_bone_parent(i) and s.get_bone_rest(i).is_equal_approx(t.get_bone_rest(i)),"rest bone "+str(i))
	check(diff(at(a,s,"Fly_Flap",.37),at(b,t,"Fly_Flap",.37))<0.00001,"prior exact flight pose")
	var rest_wings:Dictionary={}
	for side in ["L","R"]:
		for name in WINGS:
			var n:=t.find_bone(name+"_"+side)
			rest_wings[n]=t.get_bone_rest(n).basis.get_rotation_quaternion()
	var phase_legs:=0.
	var rows:Array=[]
	for clip in NEW:
		check(b.has_animation(clip),"missing "+clip)
		if not b.has_animation(clip):continue
		var old:=at(b,t,clip,0.)
		var prev:=old
		var max_step:=0.
		var max_motion:=0.
		var wing_delta:=0.
		var bilateral:=0.
		var foot_l:=t.find_bone("foot_L")
		var foot_r:=t.find_bone("foot_R")
		var count:=int(ceil(b.get_animation(clip).length*120.))+1
		for k in range(1,count):
			var f:=float(k)/float(count-1)
			var now:=at(b,t,clip,f)
			for i in now.size():
				var x:Transform3D=prev[i];var y:Transform3D=now[i]
				max_step=maxf(max_step,x.origin.distance_to(y.origin))
				max_motion=maxf(max_motion,(old[i] as Transform3D).origin.distance_to(y.origin))
			for i in rest_wings:
				wing_delta=maxf(wing_delta, qdist(t.get_bone_pose_rotation(i),rest_wings[i]))
				check(t.get_bone_pose_scale(i).distance_to(Vector3.ONE)<0.00001,clip+" wing scale")
			for name in LEGS:
				var l:=t.get_bone_pose_rotation(t.find_bone(name+"_L"))
				var r:=t.get_bone_pose_rotation(t.find_bone(name+"_R"))
				bilateral=maxf(bilateral,qdist(l,r))
			check((now[foot_l] as Transform3D).origin.x>0. and (now[foot_r] as Transform3D).origin.x<0.,clip+" foot crossing")
			prev=now
		check(max_step<.04,clip+" adjacent joint step")
		check(wing_delta<.0001,clip+" folded wing pose")
		check(max_motion>.005,clip+" actual motion")
		if clip in LOOP:check(diff(old,prev)<.0001,clip+" loop seam")
		if clip=="Swim_Stroke":check(bilateral<.0001,clip+" synchronized feet")
		if clip=="Swim_Surface":check(bilateral>.15,clip+" alternating feet")
		rows.append({"clip":clip,"samples":count,"max_adjacent_step_m":max_step,"maximum_motion_m":max_motion,"folded_wing_delta_rad":wing_delta,"left_right_leg_delta_rad":bilateral,"loop_seam":diff(old,prev) if clip in LOOP else null})
	for pair in [["Swim_Surface","Dive"],["Dive","Swim_Glide"],["Swim_Glide","Surface"],["Surface","Swim_Surface"]]:
		check(diff(at(b,t,pair[0],1.),at(b,t,pair[1],0.))<.0001,"transition "+str(pair))
	print(JSON.stringify({"engine":Engine.get_version_info().string,"bones":t.get_bone_count(),"old_clips":a.get_animation_list().size(),"new_total_clips":b.get_animation_list().size(),"rows":rows,"errors":errors,"native_render_verified":false,"visual_approval":false,"production_activation":false}))
	for model in [prior[0],rev[0]]:
		for child in model.find_children("*","MeshInstance3D",true,false):
			child.mesh=null
		root.remove_child(model)
		model.free()
	await process_frame
	quit(0 if errors.is_empty() else 4)
