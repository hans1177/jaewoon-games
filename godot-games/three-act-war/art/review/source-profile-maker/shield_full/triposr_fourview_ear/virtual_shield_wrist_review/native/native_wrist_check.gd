extends SceneTree
func gather(n: Node, cls: String, out: Array):
 if n.get_class() == cls:
  out.append(n)
 for ch in n.get_children():
  gather(ch,cls,out)
func _initialize():
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 var e=doc.append_from_file("/workspace/scratch/dbeb5ea28591/shield-wrist-review/wrist_pose_candidate.glb",state)
 if e != OK:
  print("LOAD_FAIL ",e)
  quit(1)
  return
 var n=doc.generate_scene(state)
 root.add_child(n)
 var aps=[]
 var sks=[]
 gather(n,"AnimationPlayer",aps)
 gather(n,"Skeleton3D",sks)
 print("NATIVE_SKELETONS ",sks.size()," ANIM_PLAYERS ",aps.size())
 var fail=0
 if aps.size()!=1 or sks.size()!=1:
  quit(2)
  return
 var ap:AnimationPlayer=aps[0]
 var sk:Skeleton3D=sks[0]
 print("ANIMATION_COUNT ",ap.get_animation_list().size()," BONE_COUNT ",sk.get_bone_count())
 if ap.get_animation_list().size()!=143:
  fail+=1
 var fore=sk.find_bone("forearm.L")
 var hand=sk.find_bone("hand.L")
 var plate=sk.find_bone("ReviewShieldPlateAttach")
 var grip=sk.find_bone("ReviewShieldGripAttach")
 print("BONE_IDS ",fore," ",hand," ",plate," ",grip)
 if min(min(fore,hand),min(plate,grip))<0:
  quit(3)
  return
 for name in ["mare_walk_shield_both_grip_review","mare_run_shield_both_grip_review","mare_shield_2_both_grip_review"]:
  if not ap.has_animation(name):
   fail+=1
   continue
  var an=ap.get_animation(name)
  var found={"forearm.L":false,"hand.L":false,"ReviewShieldPlateAttach":false}
  for i in an.get_track_count():
   var path=str(an.track_get_path(i))
   for k in found.keys():
    if path.contains(k):
     found[k]=true
  for k in found.keys():
   if not found[k]: fail+=1
  ap.play(name)
  var sum=0.0
  var prev=Vector3.ZERO
  for phase in [0.0,.25,.5,.75,1.0]:
   ap.seek(an.length*phase,true)
   sk.force_update_all_bone_transforms()
   for bi in [fore,hand,plate,grip]:
    var pose=sk.get_bone_global_pose(bi)
    if not pose.origin.is_finite() or not pose.basis.x.is_finite():fail+=1
   var p=sk.get_bone_global_pose(plate).origin
   if phase>0.0:sum+=p.distance_to(prev)
   prev=p
  print("NATIVE_REVIEW_CLIP ",name," tracks=",an.get_track_count()," duration=",an.length," plate_origin_total_motion=",sum," found=",found)
 print("WRIST_NATIVE_FAILURES=",fail)
 quit(fail)
