extends SceneTree
func collect(model,type:String):
 return model.find_children("*",type,true,false)
func load_model(path:String):
 var doc=GLTFDocument.new()
 var st=GLTFState.new()
 if doc.append_from_file(path,st)!=OK:return null
 return doc.generate_scene(st,24.0)
func bone_delta(a:Transform3D,b:Transform3D)->float:
 return max(a.origin.distance_to(b.origin),a.basis.x.distance_to(b.basis.x),a.basis.y.distance_to(b.basis.y),a.basis.z.distance_to(b.basis.z))
func _initialize():
 var args=OS.get_cmdline_user_args()
 var m0=load_model(args[0])
 var m1=load_model(args[1])
 if m0==null or m1==null:print("IMPORT_HOLD");quit(2);return
 root.add_child(m0);root.add_child(m1)
 var sk0=collect(m0,"Skeleton3D")
 var sk1=collect(m1,"Skeleton3D")
 var ap0=collect(m0,"AnimationPlayer")
 var ap1=collect(m1,"AnimationPlayer")
 print("SKELETON_COUNTS ",sk0.size()," ",sk1.size()," ANIM_COUNT ",ap0.size()," ",ap1.size())
 for sk in sk1:print("NEW_SKEL ",sk.name," bones=",sk.get_bone_count())
 if sk0.size()!=1 or sk1.size()!=1 or ap0.size()!=1 or ap1.size()!=1:quit(3);return
 var s0:Skeleton3D=sk0[0]
 var s1:Skeleton3D=sk1[0]
 var p0:AnimationPlayer=ap0[0]
 var p1:AnimationPlayer=ap1[0]
 print("CLIPS ",p1.get_animation_list())
 if s0.get_bone_count()!=17 or s1.get_bone_count()!=49:quit(4);return
 var names=[]
 var rest_delta=0.0
 for i in s0.get_bone_count():
  var n=s0.get_bone_name(i)
  names.append(n)
  var k=s1.find_bone(n)
  if k<0:quit(5);return
  rest_delta=max(rest_delta,bone_delta(s0.get_bone_rest(i),s1.get_bone_rest(k)))
 var body_err=0.0
 var samples=0
 var clip_report={}
 for clip in ["idle","walk","attack","hit","death"]:
  var a0=p0.get_animation(clip)
  var a1=p1.get_animation(clip)
  if a0==null or a1==null or a0.length!=a1.length or a0.get_track_count()!=a1.get_track_count():print("CLIP_FAIL ",clip);quit(6);return
  p0.play(clip);p1.play(clip)
  var e=0.0
  for phase in [0.0,0.25,0.5,0.75,0.999]:
   p0.seek(a0.length*phase,true);p1.seek(a1.length*phase,true)
   s0.force_update_all_bone_transforms();s1.force_update_all_bone_transforms()
   for n in names:
    e=max(e,bone_delta(s0.get_bone_global_pose(s0.find_bone(n)),s1.get_bone_global_pose(s1.find_bone(n))))
    samples+=1
  body_err=max(body_err,e)
  clip_report[clip]={"tracks":a0.get_track_count(),"duration":a0.length,"pose_delta":e}
 # independent finger clip, compare displacement only in actual neutral hand
 # meshes via native Skin bind and bone global pose using Godot LBS formula.
 p1.stop()
 for k in s1.get_bone_count():s1.reset_bone_pose(k)
 s1.force_update_all_bone_transforms()
 var body_rest=[]
 for n in names:body_rest.append(s1.get_bone_global_pose(s1.find_bone(n)))
 var meshes={}
 for mi in collect(m1,"MeshInstance3D"):
  if str(mi.name).begins_with("CC0 neutral finger review"):
   meshes["L" if str(mi.name).ends_with("L") else "R"]=mi
 print("NEUTRAL_MESHES ",meshes.keys())
 if meshes.size()!=2:quit(7);return
 var reference={}
 var neutral={}
 for s in ["L","R"]:
  neutral[s]=skin_vertices(meshes[s],s1)
  reference[s]=neutral[s]
 p1.play("finger_index_left_review")
 p1.seek(11.0/24.0,true)
 s1.force_update_all_bone_transforms()
 var index_delta={}
 for s in ["L","R"]:
  var vv=skin_vertices(meshes[s],s1)
  var dist=0.0
  for k in vv.size():dist=max(dist,v3(vv[k]).distance_to(v3(neutral[s][k])))
  index_delta[s]=dist
 var independent_body_delta=0.0
 for i in names.size():independent_body_delta=max(independent_body_delta,bone_delta(body_rest[i],s1.get_bone_global_pose(s1.find_bone(names[i]))))
 p1.stop()
 for k in s1.get_bone_count():s1.reset_bone_pose(k)
 p1.play("finger_curl_review")
 p1.seek(11.0/24.0,true)
 s1.force_update_all_bone_transforms()
 var native_curl={}
 for s in ["L","R"]:native_curl[s]=skin_vertices(meshes[s],s1)
 var out={"skeletons":sk1.size(),"joints":s1.get_bone_count(),"old_body_joints":names.size(),"body_rest_delta":rest_delta,"original_pose_samples":samples,"old_body_pose_delta":body_err,"old_clips":clip_report,"independent_index_LBS_delta_m":index_delta,"independent_body_delta":independent_body_delta,"neutral_positions":neutral,"curl_positions":native_curl,"actual_native_meshes":collect(m1,"MeshInstance3D").size(),"new_animation_count":p1.get_animation_list().size(),"native_raster":false}
 var file=FileAccess.open(args[2],FileAccess.WRITE)
 file.store_string(JSON.stringify(out))
 print("ORIGINAL_PROOF rest=",rest_delta," pose=",body_err," samples=",samples," independent=",index_delta," body=",independent_body_delta)
 quit(0 if rest_delta<0.00001 and body_err<0.00001 and samples==425 and index_delta["L"]>.004 and index_delta["R"]<0.000001 and independent_body_delta<0.00001 else 8)
func v3(a)->Vector3:
 return Vector3(a[0],a[1],a[2])
func skin_vertices(mi:MeshInstance3D,sk:Skeleton3D)->Array:
 var arr=mi.mesh.surface_get_arrays(0)
 var vv=arr[Mesh.ARRAY_VERTEX]
 var bones=arr[Mesh.ARRAY_BONES]
 var weights=arr[Mesh.ARRAY_WEIGHTS]
 var skin=mi.skin
 var out=[]
 var n=int(bones.size()/vv.size())
 assert(n==4 or n==8)
 for i in vv.size():
  var point=Vector3.ZERO
  for k in n:
   var w=weights[i*n+k]
   if w<=0.0:continue
   var bind=bones[i*n+k]
   var b=skin.get_bind_bone(bind)
   var name=skin.get_bind_name(bind)
   if not name.is_empty():b=sk.find_bone(name)
   assert(b>=0)
   point+=(sk.get_bone_global_pose(b)*skin.get_bind_pose(bind)*vv[i])*w
  out.append([point.x,point.y,point.z])
 return out
