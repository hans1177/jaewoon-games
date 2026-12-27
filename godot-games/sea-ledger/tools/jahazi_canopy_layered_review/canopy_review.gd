extends SceneTree
var vp:SubViewport
var holder:Node3D
var cam:Camera3D
var template_center:Vector3
var original_arrays:Dictionary={}
var original_transforms:Dictionary={}
var result:Array=[]
func _initialize():call_deferred("run")
func run():
 var args=OS.get_cmdline_user_args()
 if args.size()!=1:push_error("Need directory");quit(2);return
 var out=args[0]
 if FileAccess.file_exists(out.path_join("review.json")):push_error("Output exists");quit(2);return
 DirAccess.make_dir_recursive_absolute(out)
 vp=SubViewport.new();vp.size=Vector2i(900,600);vp.own_world_3d=true;vp.render_target_update_mode=SubViewport.UPDATE_ALWAYS;root.add_child(vp)
 var world=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;vp.add_child(world)
 var sun=DirectionalLight3D.new();vp.add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
 holder=Node3D.new();vp.add_child(holder)
 cam=Camera3D.new();vp.add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=140
 for model_i in range(2):
  var path="res://original.glb" if model_i==0 else "res://canopy_candidate_v2.glb"
  var doc=GLTFDocument.new();var state=GLTFState.new()
  if doc.append_from_file(path,state,64)!=OK:push_error("Load failed "+path);quit(2);return
  var model=doc.generate_scene(state);holder.add_child(model)
  var target:MeshInstance3D=null;var total=0;var untouched=0
  for m in model.find_children("*","MeshInstance3D",true,false):
   var arrs:Array=[]
   for i in range(m.mesh.get_surface_count()):
    var a=m.mesh.surface_get_arrays(i);arrs.append(a);total+=a[Mesh.ARRAY_INDEX].size()/3
   if "makuti palm leaf roof" in m.name:
    target=m
   elif model_i==0:
    original_arrays[str(m.name)]=arrs
    original_transforms[str(m.name)]=m.transform
   else:
    assert(original_arrays.has(str(m.name)))
    assert(arrs==original_arrays[str(m.name)])
    assert(m.transform==original_transforms[str(m.name)])
    untouched+=1
  assert(target!=null)
  var bb=target.global_transform*target.get_aabb()
  if model_i==0:template_center=bb.get_center()
  var row={"file":path,"triangles":total,"other_mesh_arrays_exact_count":untouched,"target_name":str(target.name),"target_bounds_position":[bb.position.x,bb.position.y,bb.position.z],"target_bounds_size":[bb.size.x,bb.size.y,bb.size.z],"target_surfaces":target.mesh.get_surface_count(),"screens":[]}
  for v in ["full","close","top"]:
   if v=="full":
    cam.size=12;cam.look_at_from_position(Vector3(7,7.5,20),Vector3(0,4.6,0))
   elif v=="close":
    cam.size=3.2;cam.look_at_from_position(template_center+Vector3(3.6,2.7,8),template_center)
   else:
    cam.size=2.8;cam.look_at_from_position(template_center+Vector3(2.2,6.5,5),template_center)
   for f in range(5):await process_frame
   await RenderingServer.frame_post_draw
   var im=vp.get_texture().get_image();var name=("%d_"%model_i)+v+".png";assert(im.save_png(out.path_join(name))==OK);row["screens"].append(name)
  result.append(row)
  model.free()
 var f=FileAccess.open(out.path_join("review.json"),FileAccess.WRITE);f.store_string(JSON.stringify({"actual_fixture":true,"active_game":false,"same_camera":true,"rows":result},"\t"));f.close()
 print("CANOPY_NATIVE ",result);quit(0)
