extends SceneTree
func load_raw(path:String)->Node:
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 var e=doc.append_from_file(path,state)
 assert(e==OK, "native parse error %s"%e)
 return doc.generate_scene(state)
func texture_info(t)->Dictionary:
 if t==null:return {}
 return {"width":t.get_width(),"height":t.get_height(),"class":t.get_class()}
func gather(root:Node)->Dictionary:
 var out={}
 for mi in root.find_children("*","MeshInstance3D",true,false):
  var s=[]
  for i in range(mi.mesh.get_surface_count()):
   var a=mi.mesh.surface_get_arrays(i)
   var m=mi.mesh.surface_get_material(i)
   var md={"name":m.resource_name if m else "null"}
   if m is StandardMaterial3D:
    md["albedo"]=texture_info(m.albedo_texture);md["normal"]=texture_info(m.normal_texture);md["roughness"]=texture_info(m.roughness_texture);md["normal_enabled"]=m.normal_enabled;md["normal_scale"]=m.normal_scale;md["roughness_channel"]=m.roughness_texture_channel
   s.append({"arrays":a,"material":md})
  out[String(mi.name)]={"surfaces":s,"transform":mi.transform}
 return out
func _initialize():
 var ar=load_raw("res://frigate_geometry_v3_private.glb")
 var br=load_raw("res://frigate_final_weathered_private.glb")
 var a=gather(ar);var b=gather(br)
 assert(a.keys().size()==b.keys().size())
 var result={"nodes":a.size(),"surfaces":0,"triangles":0,"changed_geometry_surfaces":0,"changed_transforms":0,"albedo_textured_surfaces":0,"roughness_textured_surfaces":0,"normal_textured_surfaces":0,"changed_texture_size_surfaces":0,"material_surfaces":[]}
 for name in a:
  assert(b.has(name))
  if a[name].transform!=b[name].transform:result.changed_transforms+=1
  var sa=a[name].surfaces;var sb=b[name].surfaces
  assert(sa.size()==sb.size())
  for i in range(sa.size()):
   result.surfaces+=1
   var x=sa[i];var y=sb[i]
   for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
    if x.arrays[k]!=y.arrays[k]:result.changed_geometry_surfaces+=1;break
   result.triangles+=y.arrays[Mesh.ARRAY_INDEX].size()/3
   var md=y.material;var om=x.material
   if md.get("albedo",{})!={}:result.albedo_textured_surfaces+=1
   if md.get("roughness",{})!={}:result.roughness_textured_surfaces+=1
   if md.get("normal",{})!={}:result.normal_textured_surfaces+=1
   if md.get("albedo",{})!=om.get("albedo",{}) or md.get("roughness",{})!=om.get("roughness",{}) or md.get("normal",{})!=om.get("normal",{}):result.changed_texture_size_surfaces+=1
   result.material_surfaces.append({"mesh":name,"surface":i,"source":om,"candidate":md})
 assert(result.changed_geometry_surfaces==0 and result.changed_transforms==0)
 var f=FileAccess.open("res://native_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify(result,"  "));f.close()
 print("NATIVE_RECEIPT_OK ",result.nodes," nodes ",result.surfaces," surfaces ",result.triangles," triangles")
 ar.free();br.free();quit()
