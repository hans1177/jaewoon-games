extends SceneTree
const Adapter=preload("res://review_adapter.gd")
func _initialize(): call_deferred("run")
func run():
 root.size=Vector2i(900,540)
 var env=Environment.new()
 env.background_mode=Environment.BG_COLOR
 env.background_color=Color("#182734")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
 env.ambient_light_color=Color("#d5dce2")
 env.ambient_light_energy=.45
 var world=WorldEnvironment.new()
 world.environment=env
 root.add_child(world)
 var key=DirectionalLight3D.new()
 key.rotation_degrees=Vector3(-32,-30,0)
 key.light_color=Color("#fff0dd")
 key.light_energy=1.05
 root.add_child(key)
 var fill=DirectionalLight3D.new()
 fill.rotation_degrees=Vector3(-25,125,0)
 fill.light_energy=.25
 root.add_child(fill)
 var camera=Camera3D.new()
 camera.projection=Camera3D.PROJECTION_ORTHOGONAL
 root.add_child(camera)
 camera.current=true
 for phase in [0.0,1.4]:
  for detail in [false,true]:
   var sh=load("res://carrack_textile.gdshader" if detail else "res://sail_wind.gdshader")
   var selected=Adapter.prepare("res://carrack.glb","res://carrack_wind_mask.glb","res://profiles.json","carrack",sh)
   if selected.is_empty(): push_error("guard failed");quit(1);return
   var model:Node3D=selected.node
   root.add_child(model)
   if model.find_children("*","MeshInstance3D",true,false).size()!=41: quit(2);return
   if selected.sail_materials.size()!=2: quit(3);return
   for mat in selected.sail_materials:
    if detail:
     mat.set_shader_parameter("linen_albedo",load("res://textures/one_cloth.webp"))
     mat.set_shader_parameter("linen_normal",load("res://textures/one_cloth_n.webp"))
     mat.set_shader_parameter("textile_detail",1.0)
     mat.set_shader_parameter("edge_atlas",load("res://textures/edge_atlas.png"))
   if detail:
    for mesh in model.find_children("*","MeshInstance3D",true,false):
     var mode=1 if str(mesh.name)=="carrack_sails_sail" else (2 if str(mesh.name)=="carrack_sails_sailbright" else 0)
     if mode!=0:
      mesh.get_surface_override_material(0).set_shader_parameter("sail_edge_mode",mode)
   Adapter.set_weather(selected,.65,Vector2(.8,.6),.65,phase,false)
   for view in ["full","close","textile"] if phase==0.0 else ["full"]:
    var center=Vector3(0,17,0) if view=="full" else (Vector3(7,19,0) if view=="close" else Vector3(12,19,0))
    camera.size=32.0 if view=="full" else (18.0 if view=="close" else 8.5)
    camera.position=center+Vector3(58,6,80)
    camera.look_at(center)
    for i in range(3):
     await process_frame
     await RenderingServer.frame_post_draw
    var out="res://captures/%s_%s_%s.png"%["after" if detail else "before",str(phase),view]
    var im=root.get_texture().get_image()
    if im.save_png(out)!=OK:quit(4);return
    print("CAPTURE ",out," size=",im.get_size()," mats=",selected.sail_materials.size())
   model.queue_free()
   await process_frame
 print("FIXTURE_DONE")
 quit()
