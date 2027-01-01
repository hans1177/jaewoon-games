extends SceneTree
func _initialize():call_deferred("run")
func run():
 var base=loadglb("../mare-full-source-review/arm_shield.glb");var v=loadglb("arm_shield_navy_heraldic_review.glb");root.add_child(base);root.add_child(v)
 var a=base.find_children("*","MeshInstance3D",true,false);var b=v.find_children("*","MeshInstance3D",true,false);assert(a.size()==2 and b.size()==2);var result=[]
 for i in 2:
  var x=a[i].mesh.surface_get_arrays(0);var y=b[i].mesh.surface_get_arrays(0)
  for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:assert(x[k]==y[k])
  var m=b[i].mesh.surface_get_material(0);assert(m is StandardMaterial3D);assert(m.albedo_texture!=null);var row={"mesh":b[i].name,"vertices":y[Mesh.ARRAY_VERTEX].size(),"uv0_exact":true,"uv2_size":y[Mesh.ARRAY_TEX_UV2].size(),"albedo_tex_size":[m.albedo_texture.get_width(),m.albedo_texture.get_height()],"material":m.resource_name};result.append(row);print(row)
 var f=FileAccess.open("native-shield-cosmetic.json",FileAccess.WRITE);f.store_string(JSON.stringify(result));quit()
func loadglb(path:String):
 var d=GLTFDocument.new();var s=GLTFState.new();assert(d.append_from_file(path,s)==OK);return d.generate_scene(s)
