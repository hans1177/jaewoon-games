extends SceneTree
const Controller=preload("res://facial_preview_controller.gd")
const EXPECTED:={
	"shield_capped":"6f2c38506f5857d83858b72d08f7a41a6568f34a69d4b4ee5b530eed3d8eb19b",
	"neutral_cc0":"f9ca8f9e1ec8a47058441839065511cb8f99a1a090cf14e31c35208e606e0c3d"}
var failures:=0
func check(ok:bool,msg:String)->void:
	if not ok:
		failures+=1
		push_error(msg)
func _initialize()->void:
	call_deferred("run")
func load_model(path:String,profile:String)->Array:
	check(FileAccess.get_sha256(path)==EXPECTED[profile],"unexpected input bytes")
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	check(doc.append_from_file(path,state)==OK,"import failure")
	var model:=doc.generate_scene(state)
	root.add_child(model)
	var mesh:MeshInstance3D
	if model is MeshInstance3D and model.get_blend_shape_count()==6:
		mesh=model
	else:
		for m in model.find_children("*","MeshInstance3D",true,false):
			if m.get_blend_shape_count()==6:
				check(mesh==null,"multiple candidate face meshes")
				mesh=m
	check(mesh!=null,"face missing")
	var player:AnimationPlayer=model.find_children("*","AnimationPlayer",true,false)[0]
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	var skel:Skeleton3D
	var ss:=model.find_children("*","Skeleton3D",true,false)
	if not ss.is_empty():skel=ss[0]
	return [model,mesh,player,skel]
func snapshot(a:AnimationPlayer,s:Skeleton3D)->Array:
	var data:=[]
	if s!=null:
		for i in s.get_bone_count():
			data.append([s.get_bone_name(i),s.get_bone_parent(i),s.get_bone_rest(i)])
	for name in a.get_animation_list():
		var c:=a.get_animation(name)
		var entry:=[name,c.length,c.loop_mode]
		for t in c.get_track_count():
			var keys:=[]
			for k in c.track_get_key_count(t):
				keys.append([c.track_get_key_time(t,k),c.track_get_key_value(t,k)])
			entry.append([c.track_get_path(t),c.track_get_type(t),keys])
		data.append(entry)
	return data
func simulate(mesh:MeshInstance3D,profile:String,hz:int)->Dictionary:
	var c:=Controller.new()
	check(not c.bind(mesh,"invalid"),"unknown shape profile accepted")
	check(c.bind(mesh,profile),"exact binding")
	check(not c.set_mood("invalid"),"invalid mood accepted")
	check(not c.set_jaw(NAN),"NaN jaw accepted")
	check(not c.tick(-0.1),"negative dt accepted")
	var dt:=1.0/float(hz)
	check(c.set_mood("idle"),"idle")
	var samples:Array=[]
	var max_jump:=0.0
	var blink_starts:Array[float]=[]
	var prev:=c.weights()
	var prev_blink:=false
	var max_blink:=0.0
	var no_jaw:=true
	for frame in 16*hz+1:
		# First advance to this sample timestamp; events then start at the same absolute instant.
		if frame>0:check(c.tick(dt),"tick")
		if frame==2*hz:check(c.set_mood("happy"),"happy")
		if frame==5*hz:check(c.set_mood("alert"),"alert")
		if frame==8*hz:check(c.set_mood("idle"),"idle2")
		if frame==10*hz:check(c.set_jaw(0.65),"explicit jaw")
		if frame==12*hz:check(c.set_jaw(0.0),"jaw release")
		var w:=c.weights()
		for i in w.size():
			check(is_finite(w[i]) and w[i]>=0.0 and w[i]<=1.0,"out-of-range weight")
			max_jump=maxf(max_jump,absf(w[i]-prev[i]))
		check(w[4]+w[5]<=1.000001,"mouth overlap budget")
		if frame<10*hz:no_jaw=no_jaw and w[5]==0.0
		var blink:=w[0]>0.02
		if blink and not prev_blink:blink_starts.append(float(frame)/hz)
		prev_blink=blink
		max_blink=maxf(max_blink,w[0])
		# Sample equivalent 30 Hz points in either simulation.
		if frame%(hz/30)==0:samples.append(w)
		prev=w
	check(no_jaw,"automatic speech invented")
	check(max_blink>0.98,"blink never reached full existing capped weight")
	check(blink_starts.size()==6,"expected six irregular blinks")
	check(blink_starts[1]-blink_starts[0]!=blink_starts[2]-blink_starts[1],"metronomic blink")
	check(max_jump<(0.56 if hz==30 else 0.31),"unsafe frame jump")
	check(samples[3*30][4]>0.73 and samples[3*30][2]<0.001,"happy sample")
	check(samples[6*30][2]>0.63 and samples[6*30][4]<0.001,"alert sample")
	check(samples[11*30][5]>0.64 and samples[13*30][5]<0.001,"explicit jaw sample/release")
	c.reset()
	check(c.weights()==[0.0,0.0,0.0,0.0,0.0,0.0],"reset not neutral")
	print(profile," ",hz,"Hz max_frame_jump=",max_jump," max_blink=",max_blink," blink_starts=",blink_starts)
	return {"samples":samples}
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(2)
		return
	for i in 2:
		var profile:="shield_capped" if i==0 else "neutral_cc0"
		var a:=load_model(args[i],profile)
		var model:Node3D=a[0]
		var mesh:MeshInstance3D=a[1]
		var player:AnimationPlayer=a[2]
		var skel:Skeleton3D=a[3]
		var before:=snapshot(player,skel)
		var slow:=simulate(mesh,profile,30)
		var fast:=simulate(mesh,profile,60)
		var error:=0.0
		check(slow.samples.size()==fast.samples.size(),"sampling mismatch")
		for j in slow.samples.size():
			for k in 6:error=maxf(error,absf(slow.samples[j][k]-fast.samples[j][k]))
		check(error<0.00001,"frame rate dependency")
		print(profile," frame_rate_max_abs_error=",error)
		if profile=="shield_capped":
			check(skel.get_bone_count()==17 and player.get_animation_list().size()==5,"shield original skeleton/clip count")
			# Actual body playback runs concurrently; compare an untouched model
			# at the exact same timestamps without the face controller.
			var b:=load_model(args[i],profile)
			var control_player:AnimationPlayer=b[2]
			var control_skel:Skeleton3D=b[3]
			var c:=Controller.new()
			check(c.bind(mesh,profile) and c.set_mood("happy"),"concurrent face bind")
			player.play("walk",0.0,1.0)
			control_player.play("walk",0.0,1.0)
			player.advance(0.0)
			control_player.advance(0.0)
			for frame in 60:
				player.advance(1.0/60.0)
				control_player.advance(1.0/60.0)
				c.tick(1.0/60.0)
				check(absf(player.current_animation_position-control_player.current_animation_position)<0.00001,"body clock changed")
				for k in skel.get_bone_count():
					check(skel.get_bone_pose(k).is_equal_approx(control_skel.get_bone_pose(k)),"body pose changed")
			c.reset()
			b[0].queue_free()
		check(snapshot(player,skel)==before,"original body/animation data changed")
		model.queue_free()
	print("FACIAL_MIXER_FAILURES=",failures)
	quit(1 if failures else 0)
