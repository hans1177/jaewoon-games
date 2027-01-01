extends SceneTree
const BASE_SHA:="98db27b6c8fc1f815a4435f2b1f0618a990b4c79fab4a61482fa4eaa53b419b2"
const FIX_SHA:="5904866136540deb2a06b242bef00bffa42f0f2f5886544a532e57c3a1537829"
const BODY:=["root","hips","spine","neck","head","upper_arm.L","forearm.L","hand.L","upper_arm.R","forearm.R","hand.R","thigh.L","shin.L","foot.L","thigh.R","shin.R","foot.R"]
var fail:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		fail+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func imported(path:String,hash:String)->Array:
	check(FileAccess.get_sha256(path)==hash,"unexpected file hash")
	var d:=GLTFDocument.new()
	var st:=GLTFState.new()
	check(d.append_from_file(path,st)==OK,"GLB import")
	var m:=d.generate_scene(st)
	root.add_child(m)
	var skels:=m.find_children("*","Skeleton3D",true,false)
	var a:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false)[0]
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [m,skels,a]
func all_rests(skeletons:Array)->Array:
	var out:=[]
	for s in skeletons:
		var rest:=[s.name,s.get_bone_count()]
		for i in s.get_bone_count():rest.append([s.get_bone_name(i),s.get_bone_parent(i),s.get_bone_rest(i)])
		out.append(rest)
	return out
func bind_info(m:Node3D)->Dictionary:
	var out:={}
	for n in m.find_children("*","MeshInstance3D",true,false):
		if n.skin==null:continue
		var binds:=[]
		for i in n.skin.get_bind_count():binds.append([n.skin.get_bind_name(i),n.skin.get_bind_bone(i),n.skin.get_bind_pose(i)])
		out[String(n.name)]=binds
	return out
func clip(a:Animation)->Array:
	var out:=[a.length,a.loop_mode]
	for t in a.get_track_count():
		var tr:=[a.track_get_type(t),a.track_get_path(t),a.track_get_interpolation_type(t)]
		for k in a.track_get_key_count(t):tr.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k)])
		out.append(tr)
	return out
func pose(s:Skeleton3D)->Dictionary:
	var out:={}
	for name in BODY:
		var t:=s.get_bone_global_pose(s.find_bone(name))
		check(t.origin.is_finite() and t.basis.x.is_finite() and t.basis.y.is_finite() and t.basis.z.is_finite(),"nonfinite body pose")
		out[name]=t
	return out
func delta(a:Dictionary,b:Dictionary)->float:
	var d:=0.0
	for name in BODY:
		d=maxf(d,a[name].origin.distance_to(b[name].origin))
		d=maxf(d,a[name].basis.x.distance_to(b[name].basis.x))
		d=maxf(d,a[name].basis.y.distance_to(b[name].basis.y))
		d=maxf(d,a[name].basis.z.distance_to(b[name].basis.z))
	return d
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:
		quit(2)
		return
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	var o:=imported(args[0],BASE_SHA)
	var n:=imported(args[1],FIX_SHA)
	var os:Array=o[1]
	var ns:Array=n[1]
	var oa:AnimationPlayer=o[2]
	var na:AnimationPlayer=n[2]
	check(all_rests(os)==all_rests(ns),"native skeletons/rest changed")
	var target:Skeleton3D
	for s in ns:
		if s.get_bone_count()==49:target=s
	check(target!=null,"49-bone skeleton missing")
	if target==null:
		quit(1)
		return
	for name in BODY:check(target.find_bone(name)>=0,"body bone missing "+name)
	var ob:=bind_info(o[0])
	var nb:=bind_info(n[0])
	check(ob==nb and ob.size()==33,"native skin binds changed or mesh count")
	check(oa.get_animation_list().size()==7 and na.get_animation_list().size()==139,"clip count")
	for name in oa.get_animation_list():
		check(na.has_animation(name) and clip(oa.get_animation(name))==clip(na.get_animation(name)),"V5 original clip changed "+name)
	var found:={}
	var moving:=0
	var duration_error:=0.0
	var min_tracks:=1000
	var max_tracks:=0
	for item in manifest.entries:
		var name:String=item.review_clip
		check(not found.has(name) and na.has_animation(name),"missing or duplicate "+name)
		found[name]=true
		if not na.has_animation(name):continue
		var c:=na.get_animation(name)
		var e:=absf(c.length-float(item.duration_seconds))
		duration_error=maxf(duration_error,e)
		check(e<0.0001,"source duration changed "+name)
		min_tracks=mini(min_tracks,c.get_track_count())
		max_tracks=maxi(max_tracks,c.get_track_count())
		for tr in c.get_track_count():
			var path:=String(c.track_get_path(tr))
			var role:=path.get_slice(":",1)
			check(BODY.has(role),"non-source digit/other track added "+path)
		na.stop()
		na.play(name,0.0,1.0)
		na.advance(0.0)
		var p:=pose(target)
		var d:=0.0
		for f in [0.2,0.4,0.6,0.8]:
			na.seek(c.length*float(f),true)
			d=maxf(d,delta(p,pose(target)))
		if d>0.0001:moving+=1
	check(found.size()==132 and moving==132,"not all added motions moved actual 49-bone rig")
	print("V5_NATIVE skeleton_counts=",ns.map(func(s):return s.get_bone_count())," original_clips=",oa.get_animation_list().size()," total=",na.get_animation_list().size()," actual_mare_moving=",moving," duration_error=",duration_error," native_tracks=",min_tracks,"/",max_tracks," native_mesh_binds=",nb.size())
	print("V5_MARE_APPEND_FAILURES=",fail)
	quit(1 if fail else 0)
