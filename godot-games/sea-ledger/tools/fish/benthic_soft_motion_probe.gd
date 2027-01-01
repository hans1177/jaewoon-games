extends SceneTree
## Actual isolated soft-body animation import, not ground-contact or game proof.
func _initialize():
 var args=OS.get_cmdline_user_args()
 if args.size()!=1:
  quit(2);return
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 if doc.append_from_file(args[0],state)!=OK:
  quit(2);return
 var scene=doc.generate_scene(state)
 root.add_child(scene)
 await process_frame
 var aps=scene.find_children("*","AnimationPlayer",true,false)
 var sks=scene.find_children("*","Skeleton3D",true,false)
 if aps.size()!=1 or sks.size()!=1:
  quit(2);return
 var ap:AnimationPlayer=aps[0]
 var sk:Skeleton3D=sks[0]
 var h=sk.find_bone("segment_00")
 var t=sk.find_bone("segment_10")
 var mid=sk.find_bone("segment_05")
 var foot=sk.find_bone("tube_foot_group_05")
 var oral=sk.find_bone("oral_00")
 if min(h,t,mid,foot,oral)<0:
  quit(2);return
 var rows=[]
 var failures=0
 for name in ["Idle","Crawl_Slow","Crawl_Start","Crawl_Stop","Contract","Extend","Feeding_Tentacles","Rest"]:
  if not ap.has_animation(name):
   failures+=1;continue
  var an=ap.get_animation(name)
  var loop=name in ["Idle","Crawl_Slow","Feeding_Tentacles","Rest"]
  an.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
  ap.play(name,0.0,1.0)
  ap.advance(0)
  sk.force_update_all_bone_transforms()
  var min_len=INF
  var max_len=0.0
  var min_scale=INF
  var max_scale=0.0
  var foot_min=INF
  var foot_max=-INF
  var oral_min=INF
  var oral_max=-INF
  var start=sk.get_bone_global_pose(h).origin.distance_to(sk.get_bone_global_pose(t).origin)
  for k in range(25):
   if k>0:
    ap.advance(an.length/24.0)
   sk.force_update_all_bone_transforms()
   var length=sk.get_bone_global_pose(h).origin.distance_to(sk.get_bone_global_pose(t).origin)
   min_len=minf(min_len,length);max_len=maxf(max_len,length)
   var scale=sk.get_bone_pose_scale(mid).x
   min_scale=minf(min_scale,scale);max_scale=maxf(max_scale,scale)
   var fy=sk.get_bone_pose_position(foot).y
   foot_min=minf(foot_min,fy);foot_max=maxf(foot_max,fy)
   var ang=sk.get_bone_pose_rotation(oral).get_euler().x
   oral_min=minf(oral_min,ang);oral_max=maxf(oral_max,ang)
  var end=sk.get_bone_global_pose(h).origin.distance_to(sk.get_bone_global_pose(t).origin)
  var ok=max_len-min_len>0.0001 and max_scale-min_scale>0.0001 and foot_max-foot_min>0.00005 and oral_max-oral_min>0.001 and (not loop or abs(end-start)<0.0001)
  if name=="Contract":ok=ok and end<start-0.01
  if name=="Extend":ok=ok and end>start+0.01
  if not ok:failures+=1
  rows.append({"clip":name,"length_span_m":max_len-min_len,"radial_scale_span":max_scale-min_scale,"foot_local_extension_m":foot_max-foot_min,"oral_flex_rad":oral_max-oral_min,"endpoint_length_change_m":end-start,"loop_endpoint_length_delta_m":abs(end-start),"pass":ok})
 var tris=0
 var surfaces=0
 for m in scene.find_children("*","MeshInstance3D",true,false):
  surfaces+=m.mesh.get_surface_count()
  for i in range(m.mesh.get_surface_count()):
   tris+=m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX].size()/3
 print(JSON.stringify({"bones":sk.get_bone_count(),"triangles":tris,"surfaces":surfaces,"rows":rows,"failures":failures}))
 scene.queue_free()
 quit(0 if failures==0 and rows.size()==8 and sk.get_bone_count()==32 else 1)
