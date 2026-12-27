extends RefCounted
## Isolated candidate helper. Never modifies original scene. Empty Dictionary = HOLD,
## caller should keep using original vessel; no silent fallback to generic sail role.
static func prepare(source_path:String,masked_path:String,profile_path:String,model_id:String,shader:Shader)->Dictionary:
 if shader==null or not FileAccess.file_exists(source_path) or not FileAccess.file_exists(masked_path) or not FileAccess.file_exists(profile_path):
  return {}
 var parsed=JSON.parse_string(FileAccess.get_file_as_string(profile_path))
 if not parsed is Dictionary or not model_id in parsed.get("verified_native_fixture_ids",[]):
  return {}
 var profile=parsed.get("vessels",{}).get(model_id,{})
 if source_path.get_file()!=str(profile.get("path","")).get_file() or masked_path.get_file()!=model_id+"_wind_mask.glb":
  return {}
 if FileAccess.get_sha256(source_path)!=profile.get("source_sha256","") or FileAccess.get_sha256(masked_path)!=profile.get("masked_sha256",""):
  return {}
 var ps=ResourceLoader.load(masked_path)
 if not ps is PackedScene:return {}
 var vessel:Node3D=ps.instantiate()
 var materials:Array[ShaderMaterial]=[]
 var expected:Dictionary={}
 for spec in profile["surfaces"]:
  if spec.get("status","")!="EXACT_MASK_CANDIDATE":
   vessel.free();return {}
  expected[spec["node"]]=spec
 for mi in vessel.find_children("*","MeshInstance3D",true,false):
  if not String(mi.name) in expected:continue
  if mi.mesh==null or mi.mesh.get_surface_count()!=1:
   vessel.free();return {}
  var a=mi.mesh.surface_get_arrays(0)
  if a[Mesh.ARRAY_COLOR]==null or a[Mesh.ARRAY_COLOR].size()!=a[Mesh.ARRAY_VERTEX].size():
   vessel.free();return {}
  var original=mi.mesh.surface_get_material(0)
  if not original is StandardMaterial3D:
   vessel.free();return {}
  var m=ShaderMaterial.new();m.shader=shader
  m.set_shader_parameter("cloth_color",original.albedo_color)
  mi.set_surface_override_material(0,m);materials.append(m);expected.erase(String(mi.name))
 if not expected.is_empty() or materials.is_empty():
  vessel.free();return {}
 return {"node":vessel,"sail_materials":materials}
static func set_weather(review:Dictionary,wind_strength:float,wind_direction:Vector2,wear:float,phase_seconds:float,reduced_motion:bool)->void:
 if not is_finite(wind_strength) or not is_finite(wear) or not is_finite(phase_seconds) or not wind_direction.is_finite():return
 var direction=wind_direction.normalized() if wind_direction.length_squared()>0.000001 else Vector2(1,0)
 var strength=clampf(wind_strength,0,1) if wind_direction.length_squared()>0.000001 else 0.0
 for mat in review.get("sail_materials",[]):
  mat.set_shader_parameter("wind_strength",strength)
  mat.set_shader_parameter("wind_direction",direction)
  mat.set_shader_parameter("condition",clampf(wear,0,1))
  mat.set_shader_parameter("phase_time",maxf(0,phase_seconds))
  mat.set_shader_parameter("reduced_motion",reduced_motion)
