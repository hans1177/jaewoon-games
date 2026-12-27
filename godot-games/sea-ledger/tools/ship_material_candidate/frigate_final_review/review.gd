extends Node3D
func _ready():
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 assert(doc.append_from_file("res://frigate_final_weathered_private.glb",state)==OK)
 var ship=doc.generate_scene(state);add_child(ship)
 var camera=Camera3D.new();add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.keep_aspect=Camera3D.KEEP_WIDTH;camera.current=true
 var we=WorldEnvironment.new();we.environment=Environment.new();we.environment.background_mode=Environment.BG_COLOR;we.environment.background_color=Color(0.49,0.52,0.55);we.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;we.environment.ambient_light_color=Color(0.87,0.93,1.0);we.environment.ambient_light_energy=0.68;add_child(we)
 var key=DirectionalLight3D.new();key.rotation_degrees=Vector3(-55,-27,0);key.light_color=Color(1.0,0.96,0.91);key.light_energy=0.75;key.shadow_enabled=false;add_child(key)
 var fill=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-36,150,0);fill.light_color=Color(0.88,0.94,1.0);fill.light_energy=0.30;fill.shadow_enabled=false;add_child(fill)
 for args in [[Vector3(3,16,0),Vector3(37,23,63),59.0,"whole"],[Vector3(0,3.7,0),Vector3(18,13,40),28.0,"close"]]:
  var target:Vector3=args[0];camera.position=target+args[1];camera.look_at(target);camera.size=args[2]
  await get_tree().process_frame
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("res://native_final_%s.png"%args[3])
 print("NATIVE_RENDER_OK ",ship.find_children("*","MeshInstance3D",true,false).size()," meshes");get_tree().quit()
