extends SceneTree
func model(path:String,fps:float):
 var d=GLTFDocument.new();var st=GLTFState.new();assert(d.append_from_file(path,st)==OK)
 var m=d.generate_scene(st,fps);root.add_child(m);return m
func delta(a:Transform3D,b:Transform3D):
 return max(a.origin.distance_to(b.origin),a.basis.x.distance_to(b.basis.x),a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))
func ang(a:Quaternion,b:Quaternion):return rad_to_deg(a.angle_to(b))
func read_pose(s:Skeleton3D):
 var q=[]
 for i in s.get_bone_count():q.append(s.get_bone_pose_rotation(i))
 return q
func run(path:String,fps:float):
 var m=model(path,fps);var s=m.find_children("*","Skeleton3D",true,false)[0];var p=m.find_children("*","AnimationPlayer",true,false)[0]
 assert(s.get_bone_count()==49 and p.get_animation_list().size()==10)
 var body_ids=[];var digit_ids=[]
 for i in s.get_bone_count():
  var n=str(s.get_bone_name(i));var is_digit=n.begins_with("finger_palm") or n.begins_with("thumb.") or n.begins_with("index.") or n.begins_with("middle.") or n.begins_with("ring.") or n.begins_with("little.")
  if is_digit:digit_ids.append(i)
  else:body_ids.append(i)
 assert(body_ids.size()==17 and digit_ids.size()==32)
 var result={};var phases=[];var labels=["both","left","right"]
 for label in labels:
  var a=p.get_animation("finger_relaxed_curl_release_"+label+"_review");assert(a!=null)
  var track={}
  for i in a.get_track_count():
   var n=str(a.track_get_path(i).get_subname(0));var k=s.find_bone(n);assert(k in digit_ids and a.track_get_type(i)==Animation.TYPE_ROTATION_3D);track[k]=i
  assert(track.size()==(32 if label=="both" else 16));var peak=0.0;var maxstep=0.0;var bodydelta=0.0;var otherdelta=0.0;var endpoint=0.0;var prev={};var peak_by_joint={};var sampled=[]
  for t in range(int(fps*2)+1):
   var time=float(t)/fps
   # Native walk evaluated normally, overlay only native sampled rotation channels on exact digit tracks.
   p.play("walk");p.seek(fmod(time,p.get_animation("walk").length),true)
   for i in digit_ids:s.reset_bone_pose(i)
   s.force_update_all_bone_transforms();var body=[]
   for i in body_ids:body.append(s.get_bone_global_pose(i))
   for k in track:
    var q=a.rotation_track_interpolate(track[k],time);s.set_bone_pose_rotation(k,q)
    var rest=s.get_bone_rest(k).basis.get_rotation_quaternion();var v=ang(rest,q);peak=max(peak,v);peak_by_joint[str(s.get_bone_name(k))]=max(peak_by_joint.get(str(s.get_bone_name(k)),0),v)
    if prev.has(k):maxstep=max(maxstep,ang(prev[k],q))
    prev[k]=q
    if t==0 or t==int(fps*2):endpoint=max(endpoint,v)
   s.force_update_all_bone_transforms()
   for i in body_ids.size():bodydelta=max(bodydelta,delta(body[i],s.get_bone_global_pose(body_ids[i])))
   for i in digit_ids:
    if not track.has(i):otherdelta=max(otherdelta,ang(s.get_bone_rest(i).basis.get_rotation_quaternion(),s.get_bone_pose_rotation(i)))
   if label=="both" and t%(int(fps)/30)==0:sampled.append(digit_ids.map(func(i):return s.get_bone_pose_rotation(i)))
  result[label]={"tracks":track.size(),"peak_deg":peak,"max_step_deg":maxstep,"body_delta":bodydelta,"unselected_digit_delta_deg":otherdelta,"endpoint_deg":endpoint,"peak_by_joint":peak_by_joint}
  if label=="both":phases=sampled
 m.queue_free();return {"fps":fps,"results":result,"phase_samples":phases}
func _initialize():
 var args=OS.get_cmdline_user_args();var A=run(args[0],30.);var B=run(args[0],60.);var maxfps=0.0;assert(A.phase_samples.size()==B.phase_samples.size())
 for t in A.phase_samples.size():
  for i in 32:maxfps=max(maxfps,ang(A.phase_samples[t][i],B.phase_samples[t][i]))
 A.erase("phase_samples");B.erase("phase_samples");var ok=maxfps<0.2
 for r in [A,B]:
  for label in r.results:
   var x=r.results[label];ok=ok and x.body_delta<0.00001 and x.unselected_digit_delta_deg<.1 and x.endpoint_deg<.1 and x.peak_deg>10 and x.max_step_deg<4
 var out={"ok":ok,"sample_30_vs_60_max_deg":maxfps,"30fps":A,"60fps":B,"native_raster":false,"body_overlay_test":"walk sampled then digit only rotations; no runtime integration"};var f=FileAccess.open(args[1],FileAccess.WRITE);f.store_string(JSON.stringify(out));print("FINGER_OVERLAY_RESULT ",JSON.stringify(out));quit(0 if ok else 4)
