extends SceneTree
## Native 4.3 existing actor probe for optional texture-only outfit adoption.
## No screenshot, game play, asset export, or save writes. Wrapper isolates user://.
const Human = preload("res://scripts/human.gd")

func _initialize() -> void:
 call_deferred("run")

func sha_variant(value: Variant) -> String:
 var ctx := HashingContext.new()
 ctx.start(HashingContext.HASH_SHA256)
 ctx.update(var_to_bytes(value))
 return ctx.finish().hex_encode()

func v4(v: Vector4) -> Array:
 return [v.x,v.y,v.z,v.w]

func tex_state(value: Variant) -> Dictionary:
 if not value is Texture2D: return {}
 var t := value as Texture2D
 return {"path":t.resource_path,"width":t.get_width(),"height":t.get_height()}

func part_state(actor: Variant, part: String) -> Dictionary:
 if not actor.parts.has(part): return {"present":false}
 var mi: MeshInstance3D = actor.parts[part]
 var mesh := mi.mesh as ArrayMesh
 if mesh == null: return {"present":true,"valid_mesh":false,"visible":mi.visible}
 var surfaces := []
 var uv_bounds := []
 for i in mesh.get_surface_count():
  var arrays: Array = mesh.surface_get_arrays(i)
  surfaces.append(sha_variant(arrays))
  var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
  if uvs is PackedVector2Array and not uvs.is_empty():
   var lo: Vector2 = uvs[0]
   var hi: Vector2 = lo
   for uv in uvs:
    lo = lo.min(uv)
    hi = hi.max(uv)
   uv_bounds.append([lo.x,lo.y,hi.x,hi.y])
 var bind := []
 if mi.skin != null:
  for i in mi.skin.get_bind_count():
   bind.append([str(mi.skin.get_bind_name(i)),mi.skin.get_bind_pose(i)])
 var morph := []
 for i in mi.get_blend_shape_count():
  morph.append([str(mesh.get_blend_shape_name(i)),mi.get_blend_shape_value(i)])
 var material := mi.material_override as ShaderMaterial
 var route := {}
 if material != null and material.shader != null:
  route["shader"] = material.shader.resource_path
  if route["shader"] in ["res://shaders/cloth.gdshader","res://shaders/cloth_sway.gdshader"]:
   route["tex"] = tex_state(material.get_shader_parameter("tex"))
   route["nor"] = tex_state(material.get_shader_parameter("nor"))
   route["rou"] = tex_state(material.get_shader_parameter("rou"))
   var uv: Variant = material.get_shader_parameter("bake_uv")
   if uv is Vector4: route["bake_uv"] = v4(uv)
   route["tint"] = str(material.get_shader_parameter("tint"))
   route["gain"] = material.get_shader_parameter("gain")
   route["uvs"] = material.get_shader_parameter("uvs")
   route["rough"] = material.get_shader_parameter("rough")
   route["wear"] = material.get_shader_parameter("wear")
   if route["shader"] == "res://shaders/cloth.gdshader":
    route["own_k"] = material.get_shader_parameter("own_k")
    route["fold_k"] = material.get_shader_parameter("fold_k")
    route["brocade_k"] = material.get_shader_parameter("brocade_k")
 return {"present":true,"valid_mesh":true,"visible":mi.visible,"surface_hashes":surfaces,"uv_bounds":uv_bounds,
         "skin_bind_sha256":sha_variant(bind),"morph_sha256":sha_variant(morph),"material":route}

func sample(sex: String, outfit: String, parts: Array, shape: String, shoe: String, control: bool) -> Array:
 var result := []
 var actor = Human.new()
 root.add_child(actor)
 var look: Dictionary = Human.DEFAULT.duplicate(true)
 look.sex = sex
 look.outfit = outfit
 look.shoes = shoe
 look.arms = ""
 if shape == "heavy":
  look.build = 0.8
  look.strong = 1.0
  look.height = 1.08
 elif shape == "thin":
  look.build = -0.75
  look.height = 0.94
 actor.build(look)
 var clips: Array = ["idle"] if control else ["idle","walk","run","hammer"]
 var phases: Array = [0.35] if control else [0.12,0.60]
 for clip in clips:
  if not actor.anim.has_animation(clip):
   actor.free()
   return []
  for phase in phases:
   actor.anim.play(clip)
   actor.anim.seek(actor.anim.get_animation(clip).length * phase,true)
   actor.anim.pause()
   actor.skel.force_update_all_bone_transforms()
   var poses := []
   for i in actor.skel.get_bone_count():
    poses.append([actor.skel.get_bone_name(i),actor.skel.get_bone_global_pose(i)])
   var visible := []
   for name in actor.parts:
    if actor.parts[name].visible: visible.append(name)
   visible.sort()
   var state := {}
   for part in parts: state[part] = part_state(actor,part)
   state["body"] = part_state(actor,"body")
   result.append({"outfit":outfit,"control":control,"shape":shape,"shoe":shoe,"clip":clip,"phase":phase,
                  "pose_sha256":sha_variant(poses),"visible_parts":visible,"parts":state})
 actor.free()
 return result

func run() -> void:
 var args := OS.get_cmdline_user_args()
 if args.size() != 4 or args[0] not in ["m","f"] or not Human.CLOTH.has(args[1]):
  quit(2)
  return
 var sex: String = args[0]
 var outfit: String = args[1]
 var parts: Array = Array(args[2].split(",",false))
 if parts.is_empty() or parts.size() > 16 or not parts.all(func(p): return p != "body"):
  quit(2)
  return
 var rows := []
 for shape in ["normal","heavy","thin"]:
  for shoe in ["boots_tall","shoes_low"]:
   var captures := sample(sex,outfit,parts,shape,shoe,false)
   if captures.size() != 8:
    quit(2)
    return
   rows.append_array(captures)
 var control_outfit := "hunter" if outfit == "voyager" else "voyager"
 for shoe in ["boots_tall","shoes_low"]:
  var controls := sample(sex,control_outfit,parts,"normal",shoe,true)
  if controls.size() != 1:
   quit(2)
   return
  rows.append_array(controls)
 var file := FileAccess.open(args[3],FileAccess.WRITE)
 if file == null:
  quit(2)
  return
 file.store_string(JSON.stringify({"sex":sex,"outfit":outfit,"samples":rows}))
 file.close()
 print("OUTFIT_NATIVE_POSES ",rows.size())
 quit()
