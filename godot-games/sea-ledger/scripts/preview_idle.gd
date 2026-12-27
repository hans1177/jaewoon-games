extends RefCounted
## Captain fitting-room preview clip derived from native authored animation tracks.
## Keep default pelvis/spine/head and every lower-body track. Only arm/shoulder
## rotations are blended with idle_b at matching normalized time.
const ARMS := ["clavicle_l","clavicle_r","upperarm_l","upperarm_r","lowerarm_l","lowerarm_r","hand_l","hand_r","elbow_h_l","elbow_h_r","shoulder_h_l","shoulder_h_r","wrist_h_l","wrist_h_r","forearm_tw_l","forearm_tw_r","upperarm_tw_l","upperarm_tw_r"]
static func make(player: AnimationPlayer) -> String:
	if player == null or not player.has_animation("idle") or not player.has_animation("idle_b"): return ""
	if player.has_animation("preview/relaxed_idle"): return "preview/relaxed_idle"
	if player.has_animation_library("preview"): return ""
	var base:Animation=player.get_animation("idle")
	var alt:Animation=player.get_animation("idle_b")
	var mixed:Animation=base.duplicate(true)
	var changed:=0
	var seam_max:=0.0
	for i in mixed.get_track_count():
		var path:=mixed.track_get_path(i)
		if mixed.track_get_type(i)!=Animation.TYPE_ROTATION_3D or path.get_subname_count()==0 or str(path.get_subname(path.get_subname_count()-1)) not in ARMS: continue
		var ai:=alt.find_track(path,Animation.TYPE_ROTATION_3D)
		if ai<0: continue
		while mixed.track_get_key_count(i)>0:
			mixed.track_remove_key(i,mixed.track_get_key_count(i)-1)
		var count:=maxi(2,ceili(base.length*30.0))
		var first:=Quaternion.IDENTITY
		for k in range(count+1):
			var t:=base.length*float(k)/float(count)
			var a:=base.rotation_track_interpolate(i,t)
			var b:=alt.rotation_track_interpolate(ai,t/base.length*alt.length)
			var v:=a.slerp(b,0.85).normalized()
			if k==0: first=v
			if k==count:
				seam_max=maxf(seam_max,rad_to_deg(first.angle_to(v)))
				v=first
			mixed.rotation_track_insert_key(i,t,v)
		changed+=1
	var untouched:=0
	for i in mixed.get_track_count():
		var path:=mixed.track_get_path(i)
		if mixed.track_get_type(i)==Animation.TYPE_ROTATION_3D and path.get_subname_count()>0 and str(path.get_subname(path.get_subname_count()-1)) in ARMS: continue
		if mixed.track_get_key_count(i)!=base.track_get_key_count(i): return ""
		for k in mixed.track_get_key_count(i):
			if mixed.track_get_key_time(i,k)!=base.track_get_key_time(i,k): return ""
			if mixed.track_get_key_value(i,k)!=base.track_get_key_value(i,k): return ""
		untouched+=1
	if changed != ARMS.size(): return ""
	mixed.loop_mode=Animation.LOOP_LINEAR
	var lib:=AnimationLibrary.new()
	lib.add_animation("relaxed_idle",mixed)
	if player.add_animation_library("preview",lib) != OK: return ""
	return "preview/relaxed_idle"
