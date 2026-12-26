extends RefCounted
class_name ExactHeadPbrRecovery
## Opt-in private candidate for the two owner-ledger CC0 head GLBs only.
## Official Godot 4.3 Linux GLTFDocument import signature. Other imports fail closed.
## No asset registration, animation/rig/geometry edits, or automatic tint changes.
const SOURCE_COMMIT := "007983760f3a7490e3c37eecebf1043193284e89"
const ENGINE_HASH := "77dcf97d82cbfe4e4615475fa52ca03da645dbd8"
const SOURCE_HEADS := {
 "female": {
  "original":"d06a85f877818487ad2a96ea8d4a974d403ccac05210a35ad431d50dbda1b0f9",
  "prepared":"1fc8a64c89f24bd03bfffa1da37ce55285db3af0da0265ec3653b62eab4397b5",
  "import":"3ae25d7aa70a05f69f45376e7fd34803b56944fd470f7ad9909f873d1e601c3b",
  "roles":{"MI_Superhero_Female":"shf","MI_Hair_2":"hair2","MI_Eyes":"eye"},
  "palette":{"shf":"#e8c8b0","hair2":"#8a5a2a"}
 },
 "male": {
  "original":"55d1e522a69a2adf04252229f6a285c61c15b38ab323f764f3675fea3c430231",
  "prepared":"3efb31d63c4dfaba9f621de9631dff19678ad4b598cc0650e4ea2de3fc3abc0b",
  "import":"ece5bd2fe474cc27f2221575ea21ba85bc2d1c1a3fbded70d5c82f4c51fc0b56",
  "roles":{"MI_Superhero_Male":"shm","MI_Hair_1":"hair1","MI_Eyes":"eye"},
  "palette":{"shm":"#e8c8b0","hair1":"#5a3820"}
 }
}
const MAP_SHA := {
 "shf_color":"1db4c0ba299a7b1a09e21a118282907c59d67dd332bbed7e724dc94a309777ea",
 "shf_normal":"a2f51a4947cc5eb240d6a5a646bdfea7b8cbf8aa3c3e04d245aeb7889585a8ea",
 "shf_rough":"28890403d2127bbc96e5e3ca981b517cf27a43b0509e71274cebfb31624e4687",
 "shm_color":"485a89aa1d89e019a7d3e0b4a668737655843c82cae055ad0caaf6ddb74bc315",
 "shm_normal":"624197a263cc7887e75e365160c493ebe76f5f159dee74e77dbfefb531bd0b30",
 "shm_rough":"ff3af88708791d456b7c46f1ffbb04fd293460d7da68619e73100781bb0553c2",
 "hair1_color":"02a590fadea5e031a82dfa340c530b5502ef846518bce233fe0256730778cc25",
 "hair1_normal":"23882aa13e36d76857b202c1b874d7619974d137919ff187c790deccee53225f",
 "hair2_color":"5e0f4771fd01f339f7bb0e2dbc6646da48b6422c96290506daa371d82568005d",
 "hair2_normal":"8cc6ada7615e38d324fdd7d4b7b77f32362d20fbbcda36ca0948991116e950d6",
 "eye_color":"8f1e98711be7112e320389729a30d578f33f51bbfb1e786044746105c4a4b65c",
 "eye_normal":"c1815e5a16e1a1b7836556416b98ddc091f9a36b6b3058dd8cdc1e2c47a62508"
}
func _failure(reason:String)->Dictionary:
 return {"ok":false,"reason":reason,"scene":null}
func _hash(bytes:PackedByteArray)->String:
 var ctx:=HashingContext.new()
 if ctx.start(HashingContext.HASH_SHA256)!=OK:return ""
 if ctx.update(bytes)!=OK:return ""
 return ctx.finish().hex_encode()
func _verified_bytes(path:Variant,sha:String)->PackedByteArray:
 if not path is String or not path.begins_with("res://approved_cc0/") or path.contains("..") or path.contains("\\") or path.find("://",6)!=-1:return PackedByteArray()
 var f:=FileAccess.open(path,FileAccess.READ)
 if f==null:return PackedByteArray()
 if f.get_length()<=0 or f.get_length()>32*1024*1024:return PackedByteArray()
 var data:=f.get_buffer(f.get_length())
 f.close()
 return data if _hash(data)==sha else PackedByteArray()

func import_fingerprint(n:Node)->String:
 if not is_instance_valid(n):return ""
 var data=[]
 for sk in n.find_children("*","Skeleton3D",true,false):
  var bones=[]
  for i in sk.get_bone_count():bones.append([sk.get_bone_name(i),sk.get_bone_parent(i),sk.get_bone_rest(i)])
  data.append([str(n.get_path_to(sk)),sk.transform,bones])
 for m in n.find_children("*","MeshInstance3D",true,false):
  if m.mesh==null or m.skin==null:return ""
  var bindings=[]
  for i in m.skin.get_bind_count():bindings.append([m.skin.get_bind_name(i),m.skin.get_bind_bone(i),m.skin.get_bind_pose(i)])
  data.append([str(n.get_path_to(m)),m.transform,str(m.skeleton),bindings,m.mesh.get_blend_shape_count()])
  for i in m.mesh.get_surface_count():
   var src=m.mesh.surface_get_material(i)
   if not src is StandardMaterial3D:return ""
   data.append([m.mesh.surface_get_primitive_type(i),m.mesh.surface_get_arrays(i),str(src.resource_name)])
 return _hash(var_to_bytes(data))

## Manifest is local trusted configuration, but every file is verified against code pins.
## schema: {"source_commit":..., "gender":"female|male", "original_path":...,
## "prepared_path":..., "maps":{"shf_color":path,...}}
## The exact source default browser tint may be selected ONLY explicitly by caller.
## Without the source-palette opt-in no material's source tint is changed.
## Caller owns the detached scene on success; must free or attach it.
func load_recovered_head(manifest:Dictionary,approved_source_palette:bool=false)->Dictionary:
 if Engine.get_version_info().get("hash","")!=ENGINE_HASH:return _failure("unsupported_engine_import")
 if manifest.get("source_commit","")!=SOURCE_COMMIT:return _failure("source_revision_mismatch")
 var gender:Variant=manifest.get("gender")
 if not gender is String or not SOURCE_HEADS.has(gender):return _failure("unapproved_gender")
 var pins:Dictionary=SOURCE_HEADS[gender]
 var original:=_verified_bytes(manifest.get("original_path"),pins.original)
 if original.is_empty():return _failure("original_hash_mismatch")
 var prepared:=_verified_bytes(manifest.get("prepared_path"),pins.prepared)
 if prepared.is_empty():return _failure("prepared_hash_mismatch")
 var maps:Variant=manifest.get("maps")
 if not maps is Dictionary:return _failure("missing_map_manifest")
 var required:Array[String]=[]
 for role:String in pins.roles.values():
  required.append(role+"_color");required.append(role+"_normal")
  if role in ["shf","shm"]:required.append(role+"_rough")
 if maps.size()!=required.size():return _failure("map_roles_not_exact")
 var verified:Dictionary={}
 for name:String in required:
  var bytes:=_verified_bytes(maps.get(name),MAP_SHA[name])
  if bytes.is_empty():return _failure("map_hash_mismatch:"+name)
  var img:=Image.new()
  if img.load_webp_from_buffer(bytes)!=OK:return _failure("map_decode:"+name)
  var size:=256 if name.begins_with("eye_") else 2048
  if img.get_size()!=Vector2i(size,size):return _failure("map_dimensions:"+name)
  # Keep decoded source color samples as-is; Godot material slots choose sRGB vs data.
  verified[name]=ImageTexture.create_from_image(img)
  if verified[name]==null:return _failure("texture_create:"+name)
 var doc:=GLTFDocument.new()
 var state:=GLTFState.new()
 if doc.append_from_buffer(prepared,"",state)!=OK:return _failure("source_import_failed")
 var n:=doc.generate_scene(state)
 if n==null:return _failure("source_scene_failed")
 if import_fingerprint(n)!=pins.import:
  n.free();return _failure("runtime_import_signature_mismatch")
 var staged:Array=[]
 var seen:Dictionary={}
 for m in n.find_children("*","MeshInstance3D",true,false):
  if m.material_override!=null:
   n.free();return _failure("unexpected_instance_material_override")
  for i in m.mesh.get_surface_count():
   var src:StandardMaterial3D=m.mesh.surface_get_material(i)
   var material_name:=str(src.resource_name)
   if not pins.roles.has(material_name) or seen.has(material_name) or m.get_surface_override_material(i)!=null:
    n.free();return _failure("material_role_mismatch")
   seen[material_name]=true
   if src.albedo_texture!=null or src.normal_texture!=null or src.roughness_texture!=null:
    n.free();return _failure("unexpected_existing_source_map")
   # Duplicate before any edits: shared original mesh/material resources untouched.
   var mat:=src.duplicate(false) as StandardMaterial3D
   if mat==null:
    n.free();return _failure("material_duplicate_failed")
   var role:String=pins.roles[material_name]
   mat.albedo_texture=verified[role+"_color"]
   mat.normal_enabled=true
   mat.normal_texture=verified[role+"_normal"]
   if role in ["shf","shm"]:
    mat.roughness_texture=verified[role+"_rough"]
    mat.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
   if approved_source_palette and pins.palette.has(role):mat.albedo_color=Color(pins.palette[role])
   staged.append([m,i,mat])
 if seen.size()!=pins.roles.size():
  n.free();return _failure("missing_material_role")
 # Commit only after complete verification; no source resources are mutated.
 for change in staged:change[0].set_surface_override_material(change[1],change[2])
 return {"ok":true,"reason":"","scene":n,"gender":gender,"source_commit":SOURCE_COMMIT,"original_sha256":pins.original,"prepared_sha256":pins.prepared,"import_sha256":pins.import,"source_palette_applied":approved_source_palette,"surface_count":staged.size()}
