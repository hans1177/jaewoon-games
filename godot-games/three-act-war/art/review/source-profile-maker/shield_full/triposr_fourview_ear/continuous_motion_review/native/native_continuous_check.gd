extends SceneTree
func gather(n:Node, cls:String, out:Array):
 if n.get_class()==cls: out.append(n)
 for c in n.get_children(): gather(c,cls,out)
func snap(ap: AnimationPlayer,sk: Skeleton3D,name:String,t:float,ids:Array):
 ap.play(name)
 ap.seek(t,true)
 sk.force_update_all_bone_transforms()
 var out=[]
 for q in ids:out.append(sk.get_bone_global_pose(q))
 return out
func _initialize():
 var g=GLTFDocument.new()
 var st=GLTFState.new()
 var e=g.append_from_file("/workspace/scratch/dbeb5ea28591/continuous-shield-review/continuous_review.glb",st)
 if e!=OK:
  print("FAIL_LOAD ",e)
  quit(1)
  return
 var n=g.generate_scene(st)
 root.add_child(n)
 var aps=[];var sks=[]
 gather(n,"AnimationPlayer",aps);gather(n,"Skeleton3D",sks)
 if aps.size()!=1 or sks.size()!=1:quit(2);return
 var ap:AnimationPlayer=aps[0];var sk:Skeleton3D=sks[0]
 var name="mare_walk_run_shield2_continuous_review"
 print("NATIVE ",ap.get_animation_list().size()," clips ",sk.get_bone_count()," bones")
 if ap.get_animation_list().size()!=147 or not ap.has_animation(name):quit(3);return
 var an=ap.get_animation(name)
 print("CONTINUOUS ",an.length," sec tracks ",an.get_track_count())
 if an.get_track_count()!=49 or abs(an.length-4.466662)>.0001:quit(4);return
 var ids=[]
 for nm in ["foot.L","foot.R","hips","forearm.L","hand.L","ReviewShieldPlateAttach"]:
  var id=sk.find_bone(nm)
  if id<0:quit(5);return
  ids.append(id)
 var prev=[];var fail=0;var mx1=0.0;var mx2=0.0;var plate1=0.0;var plate2=0.0
 for k in range(int(ceil(an.length*60))+1):
  var t=min(float(k)/60.,an.length);var ps=snap(ap,sk,name,t,ids)
  for p in ps:
   if not p.origin.is_finite() or not p.basis.x.is_finite():fail+=1
  if k>0:
   var delta=max(ps[0].origin.distance_to(prev[0].origin),ps[1].origin.distance_to(prev[1].origin));var pd=ps[5].basis.get_rotation_quaternion().angle_to(prev[5].basis.get_rotation_quaternion())
   if t>=1.116 and t<=1.385:mx1=max(mx1,delta);plate1=max(plate1,pd)
   if t>=2.666 and t<=2.985:mx2=max(mx2,delta);plate2=max(plate2,pd)
  prev=ps
 print("NATIVE_TRANSITION_FOOT_DELTA_MAX_M ",mx1," ",mx2," PLATE_ROT_DEG ",rad_to_deg(plate1)," ",rad_to_deg(plate2))
 print("CONTINUOUS_NATIVE_FAILURES=",fail)
 quit(fail)
