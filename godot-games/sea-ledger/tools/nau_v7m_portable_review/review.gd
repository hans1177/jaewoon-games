extends Node3D
const Adapter=preload("res://nau_material_adapter.gd")
var original:Node3D
func _ready():
 var args=OS.get_cmdline_user_args()
 var enable=args.has("after")
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 var err=doc.append_from_file("res://nau_v7m_review.glb",state,64)
 assert(err==OK)
 original=doc.generate_scene(state)
 add_child(original)
 var roles:Array=[]
 if enable:roles=Adapter.new().apply(original,args.has("cloth_back"))
 var tris=0;var meshes=0;var native=[]
 for n in original.find_children("*","MeshInstance3D",true,false):
  meshes+=1
  for i in n.mesh.get_surface_count():
   var a=n.mesh.surface_get_arrays(i)
   tris+=a[Mesh.ARRAY_INDEX].size()/3
   if DisplayServer.get_name()=="headless":
    var pp=[];var uu=[];var nn=[];var ii=[]
    for v in a[Mesh.ARRAY_VERTEX]:pp.append([v.x,v.y,v.z])
    if a[Mesh.ARRAY_NORMAL]!=null:
     for v in a[Mesh.ARRAY_NORMAL]:nn.append([v.x,v.y,v.z])
    if a[Mesh.ARRAY_TEX_UV]!=null:
     for v in a[Mesh.ARRAY_TEX_UV]:uu.append([v.x,v.y])
    for v in a[Mesh.ARRAY_INDEX]:ii.append(v)
    var tr=original.global_transform.affine_inverse()*n.global_transform
    native.append({"name":String(n.name),"surface":i,"position":pp,"normal":nn,"uv":uu,"index":ii,"origin":[tr.origin.x,tr.origin.y,tr.origin.z],"basis":[[tr.basis.x.x,tr.basis.x.y,tr.basis.x.z],[tr.basis.y.x,tr.basis.y.y,tr.basis.y.z],[tr.basis.z.x,tr.basis.z.y,tr.basis.z.z]]})
 print("NATIVE_IMPORT meshes=",meshes," triangles=",tris," assigned=",JSON.stringify(roles))
 assert(meshes==14 and tris==21654)
 if enable:assert(roles.size()==13)
 var cam=Camera3D.new();add_child(cam);cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=22.1;cam.position=Vector3(44,23,-24 if args.has("back_view") else 26);cam.look_at(Vector3(0,11,1));cam.current=true
 var w=WorldEnvironment.new();var env=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color(.47,.54,.61)
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color(.75,.80,.87);env.ambient_light_energy=.78;w.environment=env;add_child(w)
 var sun=DirectionalLight3D.new();add_child(sun);sun.light_energy=.78;sun.light_color=Color(.98,.95,.88);sun.rotation_degrees=Vector3(-49,-33,0);sun.shadow_enabled=args.has("shadow");sun.shadow_bias=.15;sun.shadow_normal_bias=1.35
 if DisplayServer.get_name()=="headless":
  var file=FileAccess.open("res://native_arrays.json",FileAccess.WRITE);file.store_string(JSON.stringify(native));file.close()
  get_tree().quit();return
 await get_tree().process_frame;await get_tree().process_frame;await get_tree().process_frame
 var image=get_viewport().get_texture().get_image()
 var tag=("shadow_" if args.has("shadow") else "neutral_")+("after" if enable else "before")
 if args.has("back_view"):tag+="_backview"
 if args.has("cloth_back"):tag+="_clothcull"
 var path="user://nau_native_"+tag+".png"
 image.save_png(path);print("SAVED ",ProjectSettings.globalize_path(path));get_tree().quit()
