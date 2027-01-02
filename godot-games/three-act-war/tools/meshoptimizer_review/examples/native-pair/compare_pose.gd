extends SceneTree
func _initialize():
 var sa=load("res://models/original.glb")
 var sb=load("res://models/optimized.glb")
 if sa==null or sb==null:
  print("PAIR_LOAD_FAILED")
  quit(2)
  return
 var a=sa.instantiate()
 var b=sb.instantiate()
 root.add_child(a)
 root.add_child(b)
 var ma=a.find_children("*","MeshInstance3D",true,false)
 var mb=b.find_children("*","MeshInstance3D",true,false)
 var ska=a.find_children("*","Skeleton3D",true,false)
 var skb=b.find_children("*","Skeleton3D",true,false)
 var apa=a.find_children("*","AnimationPlayer",true,false)
 var apb=b.find_children("*","AnimationPlayer",true,false)
 if ska.size()!=1 or skb.size()!=1 or apa.size()!=1 or apb.size()!=1:
  print("PAIR_STRUCTURE_FAILED")
  quit(3)
  return
 var sk1:Skeleton3D=ska[0]
 var sk2:Skeleton3D=skb[0]
 var p1:AnimationPlayer=apa[0]
 var p2:AnimationPlayer=apb[0]
 var ok:bool=ma.size()==31 and mb.size()==1 and sk1.get_bone_count()==sk2.get_bone_count()
 var names=[]
 for k in range(sk1.get_bone_count()):
  names.append(sk1.get_bone_name(k))
  ok=ok and sk1.get_bone_name(k)==sk2.get_bone_name(k) and sk1.get_bone_parent(k)==sk2.get_bone_parent(k) and sk1.get_bone_rest(k)==sk2.get_bone_rest(k)
 print("PAIR meshes=",ma.size()," -> ",mb.size()," skeleton names/rest exact=",ok," bones=",names)
 var maxerr:float=0.0
 var samples:int=0
 for clip in ["idle","walk","attack","hit","death"]:
  if not p1.has_animation(clip) or not p2.has_animation(clip):
   ok=false
   continue
  var ca=p1.get_animation(clip)
  var cb=p2.get_animation(clip)
  ok=ok and ca.length==cb.length and ca.get_track_count()==cb.get_track_count()
  var cliperr:float=0.0
  p1.play(clip)
  p2.play(clip)
  for t in [0.0,0.12,0.30,0.37,0.50,0.72,0.91,0.999]:
   p1.seek(ca.length*t,true)
   p2.seek(cb.length*t,true)
   for k in range(sk1.get_bone_count()):
    var x=sk1.get_bone_pose_rotation(k)
    var y=sk2.get_bone_pose_rotation(k)
    var e:float=max(abs(x.x-y.x),abs(x.y-y.y),abs(x.z-y.z),abs(x.w-y.w))
    e=max(e,sk1.get_bone_pose_position(k).distance_to(sk2.get_bone_pose_position(k)),sk1.get_bone_pose_scale(k).distance_to(sk2.get_bone_pose_scale(k)))
    cliperr=max(cliperr,e)
    samples+=1
  maxerr=max(maxerr,cliperr)
  print("PAIR clip=",clip," duration=",ca.length," tracks=",ca.get_track_count()," sampled pose max component delta=",cliperr)
 ok=ok and maxerr<0.000001 and samples==680
 print("PAIR_RESULT ok=",ok," bone_pose_samples=",samples," max_component_delta=",maxerr)
 quit(0 if ok else 4)
