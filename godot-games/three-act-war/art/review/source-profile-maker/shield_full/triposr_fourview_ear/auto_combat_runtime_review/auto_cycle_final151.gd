extends SceneTree
# Review-only controller. Actual imported source pose sampling and eased runtime transitions.
const IDLE="mare_idle_shield_review"
const APPROACH="mare_walk_run_shield2_phase_guard_thumb_boot_grounded_review"
const ATTACK=APPROACH
const APPROACH_SEC=2.9666622956593818
const ACTION_SEC=1.5
const READY_SEC=.5
const PREP_SEC=.35
const RECOVER_SEC=.40
const UP_FADE=.10
var sk:Skeleton3D
var ap:AnimationPlayer
var boots:Array=[]
var left:Array[int]=[]
var digit:Array[int]=[]
var guard:Array=[]
var first:Array=[]
var end:Array=[]
var hips:int
var idle_length:float
var phase_in:float
var phase_out:float
var fails=0
func gather(n:Node):
 if n is Skeleton3D:sk=n
 if n is AnimationPlayer:ap=n
 if n is MeshInstance3D and n.name.begins_with("Boot"):
  var a=n.mesh.surface_get_arrays(0)
  boots.append({"v":a[Mesh.ARRAY_VERTEX],"j":a[Mesh.ARRAY_BONES],"w":a[Mesh.ARRAY_WEIGHTS],"skin":n.skin})
 for c in n.get_children():gather(c)
func pose()->Array:
 var result=[]
 for i in sk.get_bone_count():result.append([sk.get_bone_pose_position(i),sk.get_bone_pose_rotation(i),sk.get_bone_pose_scale(i)])
 return result
func assign(p:Array):
 for i in p.size():
  sk.set_bone_pose_position(i,p[i][0]);sk.set_bone_pose_rotation(i,p[i][1]);sk.set_bone_pose_scale(i,p[i][2])
 sk.force_update_all_bone_transforms()
func source(name:String,t:float)->Array:
 sk.reset_bone_poses()
 ap.play(name,0.0,1.0)
 ap.seek(clampf(t,0,ap.get_animation(name).length),true)
 sk.force_update_all_bone_transforms()
 return pose()
func idle_at(t:float)->Array:
 var p=source(IDLE,fposmod(t,idle_length))
 for i in left+digit:p[i]=guard[i].duplicate()
 return p
func ease5(t:float)->float:
 var u=clampf(t,0,1)
 return u*u*u*(u*(u*6.-15.)+10.)
func blend(a:Array,b:Array,w:float)->Array:
 var p=[]
 for i in a.size():p.append([a[i][0].lerp(b[i][0],w),a[i][1].slerp(b[i][1],w).normalized(),a[i][2].lerp(b[i][2],w)])
 return p
func floor_min()->float:
 sk.force_update_all_bone_transforms()
 var mn=INF
 for bo in boots:
  var transforms:Array[Transform3D]=[]
  var skin:Skin=bo.skin
  for k in skin.get_bind_count():
   var bi=skin.get_bind_bone(k)
   if bi<0:bi=sk.find_bone(skin.get_bind_name(k))
   if bi<0:fails+=1;return 99.
   transforms.append(sk.get_bone_global_pose(bi)*skin.get_bind_pose(k))
  for i in bo.v.size():
   var v=Vector3.ZERO
   for k in 4:
    var w:float=bo.w[i*4+k]
    if w>0:v+= (transforms[bo.j[i*4+k]]*bo.v[i])*w
   mn=minf(mn,v.y)
 return mn
func delta(a:Array,b:Array)->float:
 var d=0.
 for i in a.size():
  var angle:float=a[i][1].angle_to(b[i][1]);d+=angle*angle
 return d
func nearest_idle(target:Array)->float:
 var best=INF;var tbest=0.
 for i in 61:
  var t=idle_length*i/61.;var d=delta(idle_at(t),target)
  if d<best:best=d;tbest=t
 return tbest
func sample_cycle(t:float,pin:float)->Dictionary:
 var t0=READY_SEC;var t1=t0+PREP_SEC;var t2=t1+APPROACH_SEC;var t3=t2+ACTION_SEC;var t4=t3+RECOVER_SEC
 var p:Array;var state:String;var fw=0.
 if t<t0:p=idle_at(pin-t0+t);state="ready";fw=1.
 elif t<t1:p=blend(idle_at(pin),first,ease5((t-t0)/PREP_SEC));state="prepare";fw=1.-ease5((t-(t1-UP_FADE))/UP_FADE)
 elif t<t2:p=source(APPROACH,t-t1);state="approach"
 elif t<t3:p=source(ATTACK,APPROACH_SEC+t-t2);state="attack"
 elif t<t4:p=blend(end,idle_at(phase_out),ease5((t-t3)/RECOVER_SEC));state="recover";fw=ease5((t-t3)/UP_FADE)
 else:p=idle_at(phase_out+t-t4);state="ready_return";fw=1.
 assign(p);var floor0=floor_min();var y=-floor0*fw
 if fw>0.:
  p[hips][0].y+=y;assign(p)
 return {"pose":p,"state":state,"floor0":floor0,"offset":y,"floor":floor_min()}
func _initialize():
 call_deferred("run")
func run():
 var d=GLTFDocument.new();var s=GLTFState.new();var e=d.append_from_file("../full-character-review/phase_boot_thumb_grounded_review.glb",s)
 if e!=OK:quit(1);return
 var n=d.generate_scene(s);root.add_child(n);gather(n)
 if sk==null or ap==null or boots.size()!=2:quit(2);return
 ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 for k in ["upper_arm.L","forearm.L","hand.L","ReviewShieldPlateAttach"]:
  var i=sk.find_bone(k);if i<0:quit(3);return
  left.append(i)
 for i in sk.get_bone_count():
  var name=sk.get_bone_name(i)
  if name.begins_with("thumb.") or name.begins_with("index.") or name.begins_with("middle.") or name.begins_with("ring.") or name.begins_with("little."):digit.append(i)
 hips=sk.find_bone("hips");assert(digit.size()==30 and hips>=0)
 idle_length=ap.get_animation(IDLE).length;guard=source(ATTACK,APPROACH_SEC);first=source(APPROACH,0.);end=source(ATTACK,APPROACH_SEC+ACTION_SEC)
 phase_in=nearest_idle(first);phase_out=nearest_idle(end)
 var duration=READY_SEC+PREP_SEC+APPROACH_SEC+ACTION_SEC+RECOVER_SEC+READY_SEC
 print("AUTO_NATIVE_SOURCE ",ap.get_animation_list().size()," bones=",sk.get_bone_count()," phase_in=",phase_in," phase_out=",phase_out," duration=",duration)
 var rows=[];var pose_rows=[];var prev:Array=[];var plate=sk.find_bone("ReviewShieldPlateAttach");var prev_plate=Vector3.ZERO;var maxstep=0.;var maxrot=0.;var maxroot=0.;var minfloor=INF
 for repeat in 2:
  var pin=phase_in if repeat==0 else fposmod(phase_out+READY_SEC+READY_SEC,idle_length)
  for k in 374:
   var t=duration*k/373.;var v=sample_cycle(t,pin);var p:Array=v.pose;var pg=sk.get_bone_global_pose(plate).origin;var step=0.;var rot=0.;var rs=0.
   if prev.size()>0:
    step=pg.distance_to(prev_plate);rs=p[hips][0].distance_to(prev[hips][0])
    for bi in p.size():rot=maxf(rot,rad_to_deg(p[bi][1].angle_to(prev[bi][1])))
   if not pg.is_finite() or not is_finite(v.floor):fails+=1
   minfloor=minf(minfloor,v.floor);maxstep=maxf(maxstep,step);maxrot=maxf(maxrot,rot);maxroot=maxf(maxroot,rs)
   rows.append({"repeat":repeat,"t":t,"state":v.state,"floor":v.floor,"floor0":v.floor0,"offset":v.offset,"plate_step_m":step,"root_step_m":rs,"max_bone_step_deg":rot})
   pose_rows.append({"repeat":repeat,"t":t,"state":v.state,"pose":serialize_pose(p)})
   prev=p;prev_plate=pg
 var out={"status":"HOLD_REVIEW_NATIVE_AUTO_CYCLE","source_clip_count":ap.get_animation_list().size(),"bones":sk.get_bone_count(),"sample_count":rows.size(),"cycle_duration":duration,"phase_in":phase_in,"phase_out":phase_out,"min_floor_m":minfloor,"max_plate_step_m":maxstep,"max_root_step_m":maxroot,"max_bone_step_deg":maxrot,"failures":fails,"rows":rows}
 print("AUTO_NATIVE_RESULT ",rows.size()," floor=",minfloor," plate_step=",maxstep," root_step=",maxroot," rot_step=",maxrot," failures=",fails)
 var f=FileAccess.open("native-auto-cycle-final151.json",FileAccess.WRITE);f.store_string(JSON.stringify(out,"  "))
 var names=[]
 for bi in sk.get_bone_count():names.append(sk.get_bone_name(bi))
 var frames=[]
 for fi in 150:
  var t=minf(fi/24.,duration);frames.append({"t":t,"pose":serialize_pose(sample_cycle(t,phase_in).pose)})
 var pf=FileAccess.open("native-final151-poses.json",FileAccess.WRITE);pf.store_string(JSON.stringify({"names":names,"source":serialize_pose(source(APPROACH,0.)),"samples":pose_rows,"render_frames":frames}));quit(fails)
func serialize_pose(p:Array)->Array:
 var a=[]
 for x in p:a.append([[x[0].x,x[0].y,x[0].z],[x[1].x,x[1].y,x[1].z,x[1].w],[x[2].x,x[2].y,x[2].z]])
 return a
