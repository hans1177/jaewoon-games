extends SceneTree
func _initialize(): call_deferred("run")
func digest(v:Variant)->String:
 var h=HashingContext.new()
 h.start(HashingContext.HASH_SHA256)
 h.update(var_to_bytes(v))
 return h.finish().hex_encode()
func load_map(p:String)->ImageTexture:
 var im=Image.load_from_file(p)
 if im==null or im.is_empty(): return null
 return ImageTexture.create_from_image(im)
func run():
 var args=OS.get_cmdline_user_args()
 var doc=GLTFDocument.new();var state=GLTFState.new()
 if doc.append_from_file(args[0],state)!=OK:quit(2);return
 var actor=doc.generate_scene(state)
 root.add_child(actor)
 await process_frame
 var skels=actor.find_children("*","Skeleton3D",true,false)
 var aps=actor.find_children("*","AnimationPlayer",true,false)
 if skels.size()!=1 or aps.is_empty():quit(2);return
 var sk:Skeleton3D=skels[0];var ap:AnimationPlayer=aps[0]
 var result={"bones":sk.get_bone_count(),"clips":[],"parts":[]}
 var meta:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(args[2]))
 var expected: Array = ["shawl"] if meta.get("role") == "f_fishwife" else ["doublet","doublet_in"] if meta.get("role") == "m_farmer" else []
 if expected.is_empty() or meta.selected_parts.size()!=expected.size():quit(3);return
 var found:Dictionary={}
 for mi in actor.find_children("*","MeshInstance3D",true,false):
  if str(mi.name) in expected:found[str(mi.name)]=mi
 if found.size()!=expected.size() or sk.get_bone_count()!=69:quit(3);return
 var poses:Array=[]
 var original_mats:Dictionary={}
 var candidate_mats:Dictionary={}
 for row in meta.selected_parts:
  if row.piece not in expected or candidate_mats.has(row.piece):quit(3);return
  var mi:MeshInstance3D=found[row.piece]
  var before=digest(mi.mesh.surface_get_arrays(0));var skin=[]
  for i in mi.skin.get_bind_count():skin.append([mi.skin.get_bind_name(i),mi.skin.get_bind_pose(i)])
  var bind_hash=digest(skin)
  var mat=ShaderMaterial.new();mat.shader=load("res://shaders/cloth.gdshader");mat.set_shader_parameter("tint",Color(.24,.05,.04) if meta.role=="f_fishwife" else Color(.24,.20,.13));mat.set_shader_parameter("uvs",1.0 if meta.role=="f_fishwife" else 7.0)
  var t=row.shader_transform
  mat.set_shader_parameter("bake_uv",Vector4(t[0],t[1],t[2],t[3]))
  var widths=[]
  for f in row.files:
   var map=load_map(args[1]+"/"+f.file)
   if map==null or map.get_width()!=512 or map.get_height()!=512:quit(5);return
   var key="tex" if f.file.ends_with("_dif.jpg") else "nor" if f.file.ends_with("_nor.jpg") else "rou"
   mat.set_shader_parameter(key,map);widths.append(map.get_width())
  original_mats[row.piece]=mi.material_override
  candidate_mats[row.piece]=mat
  mi.material_override=mat
  var after=digest(mi.mesh.surface_get_arrays(0))
  if before!=after:quit(6);return
  mi.material_override=original_mats[row.piece]
  result.parts.append({"piece":row.piece,"surface_sha256":before,"bind_sha256":bind_hash,"bind_count":mi.skin.get_bind_count(),"material_widths":widths,"shader":mat.shader.resource_path,"uv_unchanged":true})
 # Compare within each actual clip sample, not replaying partially keyed
 # animations from a different prior state. Material assignment only.
 for clip in ["idle","walk","run","hammer"]:
  if not ap.has_animation(clip):quit(4);return
  var hashes=[]
  for phase in [.12,.35,.60,.85]:
   ap.play(clip);ap.seek(ap.get_animation(clip).length*phase,true);ap.pause();sk.force_update_all_bone_transforms()
   var sample=[]
   for j in sk.get_bone_count(): sample.append(sk.get_bone_global_pose(j))
   var first=digest(sample);hashes.append(first)
   for part_name in found:found[part_name].material_override=candidate_mats[part_name]
   sk.force_update_all_bone_transforms()
   sample=[]
   for j in sk.get_bone_count():sample.append(sk.get_bone_global_pose(j))
   if digest(sample)!=first:quit(7);return
   for part_name in found:found[part_name].material_override=original_mats[part_name]
  var distinct={}
  for item in hashes:distinct[item]=true
  if distinct.size()<2:quit(8);return
  result.clips.append({"clip":clip,"distinct_poses":distinct.size(),"pose_sha256":digest(hashes)})
 result.pose_samples_unchanged=16
 result.native_actual_import=true
 result.rendered=false
 var f=FileAccess.open(args[3],FileAccess.WRITE);f.store_string(JSON.stringify(result));f.close()
 print("SOURCE_ROLE_NATIVE_PASS ",JSON.stringify(result));actor.free();quit()
