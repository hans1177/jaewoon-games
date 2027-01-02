extends SceneTree
var fail:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		fail+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func imported(path:String)->Array:
	var d:=GLTFDocument.new()
	var st:=GLTFState.new()
	check(d.append_from_file(path,st)==OK,"GLB import failed")
	var m:=d.generate_scene(st)
	root.add_child(m)
	var s:Skeleton3D=m.find_children("*","Skeleton3D",true,false)[0]
	var a:AnimationPlayer=m.find_children("*","AnimationPlayer",true,false)[0]
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	return [m,s,a]
func snapshot(s:Skeleton3D,a:AnimationPlayer,clips:PackedStringArray)->Array:
	var data:=[]
	for i in s.get_bone_count():
		data.append([s.get_bone_name(i),s.get_bone_parent(i),s.get_bone_rest(i)])
	for name in clips:
		var c:=a.get_animation(name)
		var q:=[name,c.length,c.loop_mode]
		for tr in c.get_track_count():
			var vals:=[]
			for k in c.track_get_key_count(tr):
				vals.append([c.track_get_key_time(tr,k),c.track_get_key_value(tr,k)])
			q.append([c.track_get_path(tr),c.track_get_type(tr),vals])
		data.append(q)
	return data
func pose(s:Skeleton3D)->Array:
	var p:=[]
	for i in s.get_bone_count():p.append(s.get_bone_global_pose(i))
	return p
func motion(s:Skeleton3D,p:Array)->float:
	var d:=0.0
	for i in s.get_bone_count():
		var t:=s.get_bone_global_pose(i)
		check(t.origin.is_finite() and t.basis.x.is_finite() and t.basis.y.is_finite() and t.basis.z.is_finite(),"nonfinite pose")
		d=maxf(d,t.origin.distance_to(p[i].origin))
		d=maxf(d,t.basis.x.distance_to(p[i].basis.x))
		d=maxf(d,t.basis.y.distance_to(p[i].basis.y))
		d=maxf(d,t.basis.z.distance_to(p[i].basis.z))
	return d
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=3:
		quit(2)
		return
	var manifest=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
	check(manifest.source_clips==132 and manifest.source_total_times==13826 and not manifest.activation,"manifest count/state")
	check(FileAccess.get_sha256(args[0])==manifest.target_base_sha256 and FileAccess.get_sha256(args[1])==manifest.result_sha256,"SHA mismatch")
	var old:=imported(args[0])
	var new:=imported(args[1])
	var os:Skeleton3D=old[1]
	var ns:Skeleton3D=new[1]
	var oa:AnimationPlayer=old[2]
	var na:AnimationPlayer=new[2]
	check(os.get_bone_count()==17 and ns.get_bone_count()==17,"rig count")
	check(oa.get_animation_list().size()==6 and na.get_animation_list().size()==137,"clip count")
	check(snapshot(os,oa,oa.get_animation_list())==snapshot(ns,na,oa.get_animation_list()),"original 5+walk or rest modified")
	check(old[0].find_children("*","MeshInstance3D",true,false).size()==31 and new[0].find_children("*","MeshInstance3D",true,false).size()==31,"mesh count")
	var unique:={}
	var moving:=0
	var duration_max_error:=0.0
	var min_movement:=INF
	var max_movement:=0.0
	var tracks_min:=1000
	var tracks_max:=0
	var family_count:={}
	var selected:={}
	for item in manifest.entries:
		var name:String=item.review_clip
		check(not unique.has(name) and na.has_animation(name),"missing/duplicate "+name)
		unique[name]=true
		var c:=na.get_animation(name)
		check(c!=null,"missing clip")
		if c==null:continue
		var err:=absf(c.length-float(item.duration_seconds))
		duration_max_error=maxf(duration_max_error,err)
		check(err<0.0001,"length "+name)
		tracks_min=mini(tracks_min,c.get_track_count())
		tracks_max=maxi(tracks_max,c.get_track_count())
		check(c.get_track_count()>0,"no active tracks "+name)
		family_count[item.family]=int(family_count.get(item.family,0))+1
		# Explicit direct sample of actual imported clip; no new motion or events.
		na.stop()
		na.play(name,0.0,1.0)
		na.advance(0.0)
		var before:=pose(ns)
		var q:=0.0
		for fraction in [0.2,0.4,0.6,0.8]:
			na.seek(c.length*float(fraction),true)
			q=maxf(q,motion(ns,before))
		if q>0.0001:moving+=1
		min_movement=minf(min_movement,q)
		max_movement=maxf(max_movement,q)
		if item.source_clip in ["idle_shield","walk_shield","run_shield","shield_1","shield_chain","ult_shield","hit","die_back","farm_harvest","walk_blade","dg_roll","fire"]:
			selected[item.source_clip]={"duration":c.length,"tracks":c.get_track_count(),"motion":q}
	check(unique.size()==132 and moving==132,"not all 132 native clips have motion")
	print("ALL_MARE_NATIVE count=",unique.size()," moving=",moving," duration_error=",duration_max_error," track_min_max=",tracks_min,"/",tracks_max," motion_min_max=",min_movement,"/",max_movement)
	print("FAMILY_NATIVE ",family_count)
	print("REPRESENTATIVE_NATIVE ",selected)
	print("MARE_BATCH_FAILURES=",fail)
	quit(1 if fail else 0)
