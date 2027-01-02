extends SceneTree
const Body=preload("res://body_layer.gd")
const Adapter=preload("res://source_adapter.gd")
var man:Node3D
var sk:Skeleton3D
var ap:AnimationPlayer
var names=[]
func gather(n:Node):
 if n is AnimationPlayer:ap=n
 if n is Skeleton3D:sk=n
 for c in n.get_children():gather(c)
func _initialize():call_deferred("run")
func serialize()->Array:
 var a=[]
 for i in sk.get_bone_count():
  var p=sk.get_bone_pose_position(i);var q=sk.get_bone_pose_rotation(i);var s=sk.get_bone_pose_scale(i)
  a.append([[p.x,p.y,p.z],[q.x,q.y,q.z,q.w],[s.x,s.y,s.z]])
 return a
func run():
 seed(42);man=Adapter.new();root.add_child(man);man.gait=JSON.parse_string(FileAccess.get_file_as_string("gait.json")).m
 var d=GLTFDocument.new();var s=GLTFState.new();assert(d.append_from_file("../mare-full-source-review/human_m.glb",s)==OK);var model=d.generate_scene(s);man.add_child(model);gather(model)
 assert(ap!=null and sk!=null and sk.get_bone_count()==69 and ap.get_animation_list().size()==132)
 man.skel=sk;man.anim=ap;ap.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
 for i in sk.get_bone_count():names.append(sk.get_bone_name(i))
 var clips=[]
 for name in ["idle_shield","block_shield"]:
  ap.stop();sk.reset_bone_poses();man.position=Vector3.ZERO;man._go=0.;man._state="idle" if name=="idle_shield" else "block"
  var anim=ap.get_animation(name);var old_loop=anim.loop_mode;anim.loop_mode=Animation.LOOP_NONE;ap.play(name,0.);ap.advance(0.);sk.force_update_all_bone_transforms()
  var body=Body.new(man);body.ground=func(_x,_z):return 0.0
  var frames=[];var last=0.;var end=anim.length
  for k in range(ceili(end*60.)+1):
   var t=minf(float(k)/60.,end)
   ap.seek(t,true);sk.force_update_all_bone_transforms();body.tick(t-last if k>0 else 1./60.);sk.force_update_all_bone_transforms()
   frames.append({"i":k,"time":t,"pose":serialize(),"root":[man.position.x,man.position.y,man.position.z]})
   last=t
  clips.append({"clip":name,"duration":end,"frames":frames});anim.loop_mode=old_loop
 var out={"names":names,"clips":clips,"source_model_sha256":"072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661","source_joints":69,"source_clips":132}
 var f=FileAccess.open("native_idle_block_capture.json",FileAccess.WRITE);f.store_string(JSON.stringify(out));f.close()
 print("SOURCE_IDLE_BLOCK ",clips[0].frames.size()," ",clips[1].frames.size());quit()
