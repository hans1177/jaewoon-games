extends SceneTree
func _initialize(): call_deferred("run")
func digest(v:Variant)->String:
 var h=HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 h.update(var_to_bytes(v))
 return h.finish().hex_encode()
func actor(path:String)->Node:
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 if doc.append_from_file(path,state)!=OK:return null
 return doc.generate_scene(state)
func first(node:Node,type:String)->Node:
 var a=node.find_children("*",type,true,false)
 return a[0] if not a.is_empty() else null
func apron(node:Node,piece:String)->MeshInstance3D:
 for x in node.find_children("*","MeshInstance3D",true,false):
  if x.name==piece:return x
 return null
func binds(mi:MeshInstance3D)->String:
 var data=[]
 for i in mi.skin.get_bind_count():data.append([mi.skin.get_bind_name(i),mi.skin.get_bind_pose(i)])
 return digest(data)
func poses(sk:Skeleton3D,ap:AnimationPlayer,clip:String,phase:float)->String:
 ap.play(clip)
 ap.seek(ap.get_animation(clip).length*phase,true)
 ap.pause()
 sk.force_update_all_bone_transforms()
 var data=[]
 for i in sk.get_bone_count():data.append(sk.get_bone_global_pose(i))
 return digest(data)
func run():
 var args=OS.get_cmdline_user_args()
 var role:String=args[4] if args.size()>4 else "m_cooper"
 if role not in ["m_cooper","f_fishwife"]:quit(2);return
 var piece:String="apron" if role=="f_fishwife" else "apron_long"
 var sex:String="f" if role=="f_fishwife" else "m"
 var left=actor(args[0])
 var right=actor(args[1])
 if left==null or right==null:quit(2);return
 root.add_child(left)
 root.add_child(right)
 await process_frame
 var ls:Skeleton3D=first(left,"Skeleton3D")
 var rs:Skeleton3D=first(right,"Skeleton3D")
 var la:AnimationPlayer=first(left,"AnimationPlayer")
 var ra:AnimationPlayer=first(right,"AnimationPlayer")
 var lm=apron(left,piece)
 var rm=apron(right,piece)
 if ls==null or rs==null or la==null or ra==null or lm==null or rm==null:quit(3);return
 if ls.get_bone_count()!=69 or rs.get_bone_count()!=69 or binds(lm)!=binds(rm):quit(4);return
 var a=lm.mesh.surface_get_arrays(0)
 var b=rm.mesh.surface_get_arrays(0)
 var exact=[]
 for i in range(Mesh.ARRAY_MAX):
  if i in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TANGENT]:continue
  if digest(a[i])!=digest(b[i]):print("ARRAY_DIFF ",i);quit(5);return
  exact.append(i)
 if digest(a[Mesh.ARRAY_TEX_UV])==digest(b[Mesh.ARRAY_TEX_UV]):quit(6);return
 var mat=ShaderMaterial.new()
 mat.shader=load("res://shaders/cloth.gdshader")
 mat.set_shader_parameter("tint",Color(.34,.32,.27) if role=="f_fishwife" else Color(.20,.11,.055))
 mat.set_shader_parameter("uvs",2.0 if role=="f_fishwife" else .8)
 mat.set_shader_parameter("wear",1.0)
 mat.set_shader_parameter("bake_uv",Vector4(0,0,1,1))
 for pair in [["dif","tex"],["nor","nor"],["rou","rou"]]:
  var im=Image.load_from_file(args[2]+"/bake_"+piece+"_"+sex+"_"+pair[0]+".jpg")
  if im==null or im.get_width()!=512 or im.get_height()!=512:quit(7);return
  mat.set_shader_parameter(pair[1],ImageTexture.create_from_image(im))
 rm.material_override=mat
 var samples=[]
 for clip in ["idle","walk","run","hammer"]:
  if not la.has_animation(clip) or not ra.has_animation(clip):quit(8);return
  for phase in [.12,.35,.60,.85]:
   var pa=poses(ls,la,clip,phase)
   var pb=poses(rs,ra,clip,phase)
   if pa!=pb:print("POSE_DIFF ",clip," ",phase);quit(9);return
   samples.append(pa)
 var report={"native_actual_import":true,"godot_version":Engine.get_version_info().string,
  "bone_count":rs.get_bone_count(),"skin_binds_sha256":binds(rm),"native_equal_array_indices":exact,
  "native_tangent_hash_equal":digest(a[Mesh.ARRAY_TANGENT])==digest(b[Mesh.ARRAY_TANGENT]),
  "uv_changed":true,"before_uv_sha256":digest(a[Mesh.ARRAY_TEX_UV]),"candidate_uv_sha256":digest(b[Mesh.ARRAY_TEX_UV]),
  "pose_samples_unchanged":samples.size(),"pose_hashes_sha256":digest(samples),"apron_maps_loaded":3,
  "rendered":false,"visual_approval":false,"production_activation":false}
 var f=FileAccess.open(args[3],FileAccess.WRITE)
 f.store_string(JSON.stringify(report))
 f.close()
 print("UV_REPACK_NATIVE_PASS ",JSON.stringify(report))
 left.free()
 right.free()
 quit()
