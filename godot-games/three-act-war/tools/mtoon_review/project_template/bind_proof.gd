extends SceneTree
const ADAPTER=preload("res://mtoon_review_adapter.gd")
func _initialize():
 var ok=true
 var total=0
 for kind in ["shield","bones"]:
  var p=load("res://models/"+kind+"_review.glb")
  if p==null:
   ok=false
   continue
  var baseline=p.instantiate()
  var toon=p.instantiate()
  root.add_child(baseline);root.add_child(toon)
  var res=ADAPTER.apply_to_review_instance(toon,kind,false)
  if not res.get("ok",false):
   print("BIND_HOLD ",kind," ",res)
   ok=false;continue
  var bm=baseline.find_children("*","MeshInstance3D",true,false)
  var tm=toon.find_children("*","MeshInstance3D",true,false)
  var same=true
  var idx=0
  for j in range(tm.size()):
   if tm[j].mesh!=bm[j].mesh:same=false
   for s in range(tm[j].mesh.get_surface_count()):
    var src=bm[j].get_active_material(s)
    var dst=tm[j].get_active_material(s)
    if not (src is StandardMaterial3D and dst is ShaderMaterial):same=false;continue
    if dst.shader!=ADAPTER.BASE:same=false
    if src.albedo_texture!=dst.get_shader_parameter("_MainTex") or src.albedo_texture!=dst.get_shader_parameter("_ShadeTexture"):same=false
    if src.albedo_color!=dst.get_shader_parameter("_Color"):same=false
    if dst.next_pass!=null:same=false
    idx+=1
  var sk=toon.find_children("*","Skeleton3D",true,false)
  var ap=toon.find_children("*","AnimationPlayer",true,false)
  var clips=[]
  if ap.size()==1:clips=ap[0].get_animation_list()
  print("MTOON_BIND kind=",kind," meshes=",tm.size()," surfaces=",res.surfaces," unique=",res.unique_materials," same_mesh_texture_color=",same," skeletons=",sk.size()," clips=",clips)
  ok=ok and same and idx==res.surfaces and sk.size()==1 and ap.size()==1
  total+=idx
  ADAPTER.restore_review_instance(res)
  for j in range(tm.size()):
   for s in range(tm[j].mesh.get_surface_count()):ok=ok and tm[j].get_active_material(s)==bm[j].get_active_material(s)
  baseline.queue_free();toon.queue_free()
 print("MTOON_BIND_RESULT ok=",ok," surfaces=",total," renderer=",DisplayServer.get_name()," shader_uniform_count=",ADAPTER.BASE.get_shader_uniform_list().size()," NO_RASTER_PROOF")
 quit(0 if ok and total>0 else 3)
