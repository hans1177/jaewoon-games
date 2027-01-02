extends SceneTree
const Eye=preload("res://knight_eye_emission.gd")
var pre={}
var post={}
func _initialize():call_deferred("run")
func walk(n,rows,active):
 if n is MeshInstance3D:
  for i in range(n.mesh.get_surface_count()):
   var m=n.mesh.surface_get_material(i)
   var uv=n.mesh.surface_get_arrays(i)[Mesh.ARRAY_TEX_UV2]
   assert(uv!=null and uv.size()>0)
   assert(m.emission_enabled==active)
   if active:assert(m.emission_on_uv2 and m.emission_texture==m.albedo_texture)
   var img=m.albedo_texture.get_image()
   var black=0
   var cyan=0
   for p in uv:
    var c=img.get_pixel(clampi(int(p.x*img.get_width()),0,img.get_width()-1),clampi(int(p.y*img.get_height()),0,img.get_height()-1))
    if c.r<0.02 and c.g<0.02 and c.b<0.02:black+=1
    elif c.g>c.r and c.b>c.r:cyan+=1
   assert(black+cyan==uv.size(),"non-eye UV2 is not black")
   rows[n.name]={"uv2_vertices":uv.size(),"black_vertices":black,"cyan_eye_vertices":cyan,"emission_enabled":m.emission_enabled,"emission_on_uv2":m.emission_on_uv2,"same_atlas":m.emission_texture==m.albedo_texture}
 for c in n.get_children():walk(c,rows,active)
func run():
 var d=GLTFDocument.new()
 var s=GLTFState.new()
 assert(d.append_from_file(ProjectSettings.globalize_path("res://output/knight_mount.glb"),s)==OK)
 var n=d.generate_scene(s)
 root.add_child(n)
 walk(n,pre,false)
 Eye.apply(n)
 walk(n,post,true)
 assert(post["open_ribs_and_bone_limbs"]["cyan_eye_vertices"]>0)
 for k in post:
  if k!="open_ribs_and_bone_limbs":assert(post[k]["cyan_eye_vertices"]==0)
 var r={"direct_import_safe":pre,"optional_native_preview_eye_only_emission":post,"note":"Direct GLB emission deliberately disabled because Godot4.3 ignores glTF texCoord1. Optional maker-only helper enables same atlas UV2 masked emission on imported scene, not game integration."}
 var f=FileAccess.open("res://output/knight_emission_native.json",FileAccess.WRITE)
 f.store_string(JSON.stringify(r,"  "))
 print("KNIGHT_EYE_MASK_PASS ",JSON.stringify(r))
 quit()
