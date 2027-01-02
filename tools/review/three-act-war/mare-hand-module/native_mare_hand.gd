extends SceneTree
const BASE:="d581089b7e57d2428ac9f87ce32cb0599d4a02052f2a961793b9c8b8f934797f"
const FIX:="3ca4d032353c3b51472bdb6340145094190b62a5e4736d49676ddb069720463b"
var fail:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		fail+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func imported(path:String,hash:String)->Array:
	check(FileAccess.get_sha256(path)==hash,"SHA mismatch")
	var d:=GLTFDocument.new()
	var st:=GLTFState.new()
	check(d.append_from_file(path,st)==OK,"GLB import")
	var m:=d.generate_scene(st)
	root.add_child(m)
	var s:Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
	var a:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false)[0]
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [m,s,a]
func clip(a:Animation)->Array:
	var out:=[a.length,a.loop_mode]
	for t in a.get_track_count():
		var tr:=[a.track_get_type(t),a.track_get_path(t),a.track_get_interpolation_type(t)]
		for k in a.track_get_key_count(t):tr.append([a.track_get_key_time(t,k),a.track_get_key_value(t,k)])
		out.append(tr)
	return out
func meshes(m:Node3D)->Dictionary:
	var out:={}
	for n in m.find_children("*","MeshInstance3D",true,false):
		var d:=[]
		for i in n.mesh.get_surface_count():
			d.append(n.mesh.surface_get_arrays(i))
		var bind:=[]
		if n.skin!=null:
			for i in n.skin.get_bind_count():bind.append([n.skin.get_bind_bone(i),n.skin.get_bind_name(i),n.skin.get_bind_pose(i)])
		out[String(n.name)]={"arrays":d,"bind":bind}
	return out
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	var o:=imported(args[0],BASE)
	var n:=imported(args[1],FIX)
	var os:Skeleton3D=o[1]
	var ns:Skeleton3D=n[1]
	var oa:AnimationPlayer=o[2]
	var na:AnimationPlayer=n[2]
	check(os.get_bone_count()==49 and ns.get_bone_count()==49,"rig count")
	var digit_count:=0
	var digits:=[]
	for i in os.get_bone_count():
		check(os.get_bone_name(i)==ns.get_bone_name(i) and os.get_bone_parent(i)==ns.get_bone_parent(i),"hierarchy changed")
		var name:=os.get_bone_name(i)
		if name.begins_with("thumb.") or name.begins_with("index.") or name.begins_with("middle.") or name.begins_with("ring.") or name.begins_with("little."):
			digits.append(i)
			if os.get_bone_rest(i)!=ns.get_bone_rest(i): digit_count+=1
		else: check(os.get_bone_rest(i)==ns.get_bone_rest(i),"body rest changed "+name)
	check(digit_count==30,"digit count")
	check(oa.get_animation_list().size()==139 and oa.get_animation_list()==na.get_animation_list(),"animation names/count")
	for name in oa.get_animation_list():
		check(clip(oa.get_animation(name))==clip(na.get_animation(name)),"clip changed "+name)
	var om:=meshes(o[0])
	var nm:=meshes(n[0])
	print("actual imported mesh counts ",om.size(),"/",nm.size())
	check(om.size()==nm.size() and om.keys().size()==nm.keys().size(),"mesh count")
	var changed:=[]
	for name in om:
		check(nm.has(name),"mesh missing "+name)
		if not nm.has(name):continue
		var aa:Array=om[name].bind
		var bb:Array=nm[name].bind
		check(aa.size()==bb.size(),"binding count changed "+name)
		for k in range(min(aa.size(),bb.size())):
			check(aa[k][0]==bb[k][0] and aa[k][1]==bb[k][1],"binding identity changed "+name)
			if aa[k][2]!=bb[k][2]:
				var bi:int=aa[k][0]
				if bi<0:bi=os.find_bone(aa[k][1])
				check(bi in digits,"non-digit inverse bind changed "+name)
		if om[name].arrays!=nm[name].arrays:
			changed.append(name)
			check(name.begins_with("CC0 neutral finger review"),"unrelated mesh changed "+name)
	check(changed.size()==2,"expected two hand meshes")
	var pose_count:=0
	for name in ["idle","mare_walk_shield_review","mare_run_shield_review","mare_shield_1_review","finger_curl_review"]:
		check(oa.has_animation(name),"representative missing")
		oa.stop();na.stop();oa.play(name,0,1);na.play(name,0,1);oa.advance(0);na.advance(0)
		var length:=oa.current_animation_length
		for k in 17:
			var sec:=length*float(k)/16
			oa.seek(sec,true);na.seek(sec,true)
			check(oa.current_animation_position==na.current_animation_position,"clip timing changed")
			for i in os.get_bone_count():
				if i not in digits:check(os.get_bone_global_pose(i)==ns.get_bone_global_pose(i),"body pose changed "+name)
			pose_count+=1
	print("MARE_HAND_NATIVE 139 clips exact; 19 non-digit rest exact; 30 digit rest changed, body bind exact, changed meshes=",changed," representative pose samples=",pose_count)
	print("MARE_HAND_FAILURES=",fail)
	quit(1 if fail else 0)
