extends RefCounted
## Candidate for reviewed source-only scene fidelity. Empty list = HOLD/no change.
## It is intentionally strict and cannot be used on a masked, repacked or unknown asset.
static func apply(vessel:Node3D,source_path:String,profile_path:String,model_id:String)->Array:
 if not is_instance_valid(vessel) or not FileAccess.file_exists(source_path) or not FileAccess.file_exists(profile_path):
  return []
 if source_path.get_file()!=model_id+".glb":return []
 var all_profiles=JSON.parse_string(FileAccess.get_file_as_string(profile_path))
 if not all_profiles is Dictionary or not all_profiles.has(model_id):return []
 var p=all_profiles[model_id]
 if FileAccess.get_sha256(source_path)!=p.get("source_sha256","") or not p.get("source_has_no_animation_skin_or_inactive_children",false):
  return []
 var known=p["expected_native_meshes"]
 var observed={}
 for mi in vessel.find_children("*","MeshInstance3D",true,false):
  var name=String(mi.name)
  if not known.has(name) or observed.has(name) or mi.mesh==null:return []
  var k=known[name]
  if not (mi.get_parent()==vessel and str(mi.transform)==k["local_transform"] and mi.visible==k["visible"]):return []
  var counts=[]
  for i in range(mi.mesh.get_surface_count()):
   var arr=mi.mesh.surface_get_arrays(i);var ix=arr[Mesh.ARRAY_INDEX];var mat=mi.mesh.surface_get_material(i)
   if mat==null:return []
   counts.append([arr[Mesh.ARRAY_VERTEX].size(),ix.size() if ix!=null else 0,mat.resource_name])
  if counts.size()!=k["surfaces"].size():return []
  for j in range(counts.size()):
   var expected=k["surfaces"][j]
   if counts[j][0]!=int(expected[0]) or counts[j][1]!=int(expected[1]) or counts[j][2]!=str(expected[2]):return []
  observed[name]=mi
 if observed.size()!=known.size():return []
 var selected=[]
 for node in p["inactive_nodes"]:
  var nm=node["native_name"]
  if not observed.has(nm):return []
  selected.append(nm)
 # All source/native guards passed before any side effect.
 for nm in selected:observed[nm].visible=false
 return selected
