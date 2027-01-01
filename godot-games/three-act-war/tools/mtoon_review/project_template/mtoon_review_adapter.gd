extends RefCounted
## Review-only optional MToon material override. Never mutates original mesh/material resources.
const BASE:Shader=preload("res://addons/Godot-MToon-Shader/mtoon.gdshader")
const OUTLINE:Shader=preload("res://addons/Godot-MToon-Shader/mtoon_outline.gdshader")
const PROFILES={
 "shield":{"shade":Color(0.70,0.75,0.86,1),"shift":-0.10,"toony":0.84,"rim":Color(0.10,0.12,0.18,1),"rim_mix":0.18,"rim_power":4.0,"rim_lift":-0.02,"indirect":0.10,"light_atten":0.08},
 "bones":{"shade":Color(0.68,0.73,0.82,1),"shift":-0.05,"toony":0.82,"rim":Color(0.09,0.12,0.16,1),"rim_mix":0.20,"rim_power":4.0,"rim_lift":-0.02,"indirect":0.10,"light_atten":0.08}
}
static func _accept(m:Material)->bool:
 if not m is StandardMaterial3D:return false
 var p=m as StandardMaterial3D
 # Only opaque, UV1, non-triplanar materials supported by this narrow review adapter.
 return p.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and not p.uv1_triplanar and not p.uv2_triplanar

static func _copy_common(dst:ShaderMaterial,src:StandardMaterial3D,profile:Dictionary)->void:
 dst.set_shader_parameter("_Color",src.albedo_color)
 dst.set_shader_parameter("_ShadeColor",profile.shade*src.albedo_color)
 if src.albedo_texture!=null:
  dst.set_shader_parameter("_MainTex",src.albedo_texture)
  dst.set_shader_parameter("_ShadeTexture",src.albedo_texture)
 dst.set_shader_parameter("_MainTex_ST",Vector4(src.uv1_scale.x,src.uv1_scale.y,src.uv1_offset.x,src.uv1_offset.y))
 dst.set_shader_parameter("_ShadeShift",profile.shift)
 dst.set_shader_parameter("_ShadeToony",profile.toony)
 dst.set_shader_parameter("_IndirectLightIntensity",profile.indirect)
 dst.set_shader_parameter("_LightColorAttenuation",profile.light_atten)
 dst.set_shader_parameter("_RimColor",profile.rim)
 dst.set_shader_parameter("_RimLightingMix",profile.rim_mix)
 dst.set_shader_parameter("_RimFresnelPower",profile.rim_power)
 dst.set_shader_parameter("_RimLift",profile.rim_lift)
 if src.normal_enabled and src.normal_texture!=null:
  dst.set_shader_parameter("_BumpMap",src.normal_texture)
  dst.set_shader_parameter("_BumpScale",src.normal_scale)
 else:
  dst.set_shader_parameter("_BumpScale",0.0)
 if src.emission_enabled:
  dst.set_shader_parameter("_EmissionColor",src.emission)
  dst.set_shader_parameter("_EmissionMultiplier",src.emission_energy_multiplier)
  if src.emission_texture!=null:dst.set_shader_parameter("_EmissionMap",src.emission_texture)
 else:dst.set_shader_parameter("_EmissionColor",Color.BLACK)

static func _make(src:StandardMaterial3D,kind:String,with_outline:bool)->ShaderMaterial:
 var p=PROFILES[kind]
 var dst=ShaderMaterial.new()
 dst.shader=BASE
 _copy_common(dst,src,p)
 # One optional extra pass per surface. Default disabled for army counts and mobile.
 if with_outline:
  var outline=ShaderMaterial.new()
  outline.shader=OUTLINE
  _copy_common(outline,src,p)
  outline.set_shader_parameter("_OutlineWidthMode",1.0)
  outline.set_shader_parameter("_OutlineWidth",0.14)
  outline.set_shader_parameter("_OutlineColorMode",0.0)
  outline.set_shader_parameter("_OutlineColor",Color(0.055,0.06,0.09,1))
  outline.set_shader_parameter("_OutlineLightingMix",0.0)
  dst.next_pass=outline
 return dst

static func apply_to_review_instance(root:Node,kind:String,with_outline:bool=false)->Dictionary:
 if not PROFILES.has(kind):return {"ok":false,"reason":"unsupported profile"}
 var meshes=root.find_children("*","MeshInstance3D",true,false)
 if root is MeshInstance3D:meshes.push_front(root)
 var todo=[]
 var cache={}
 # Validate all surfaces before writing any instance-local override.
 for m in meshes:
  if m.mesh==null:return {"ok":false,"reason":"missing mesh"}
  if m.material_override!=null:return {"ok":false,"reason":"existing global override unsupported"}
  for s in range(m.mesh.get_surface_count()):
   var original=m.get_active_material(s)
   if not _accept(original):return {"ok":false,"reason":"unsupported non-opaque or nonstandard material"}
   var id=original.get_instance_id()
   if not cache.has(id):cache[id]=_make(original,kind,with_outline)
   todo.append([m,s,original,cache[id],m.get_surface_override_material(s)])
 if todo.is_empty():return {"ok":false,"reason":"no mesh surfaces"}
 for t in todo:t[0].set_surface_override_material(t[1],t[3])
 return {"ok":true,"rows":todo,"meshes":meshes.size(),"surfaces":todo.size(),"unique_materials":cache.size(),"outline":with_outline,"review_only":true}
static func restore_review_instance(applied:Dictionary)->void:
 if not applied.get("ok",false):return
 for t in applied.rows:t[0].set_surface_override_material(t[1],t[4])
