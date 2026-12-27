extends Node3D
var cache={}
var mipmap_records=[]
func with_mips(tex:Texture2D,normal:bool)->Texture2D:
 if tex==null:return tex
 var key=str(tex.get_instance_id())+":"+str(normal)
 if cache.has(key):return cache[key]
 var im=tex.get_image()
 var was=im.has_mipmaps()
 var before_bytes=im.get_data_size()
 if not was:assert(im.generate_mipmaps(normal)==OK)
 var fresh=ImageTexture.create_from_image(im)
 assert(fresh.get_image().has_mipmaps())
 cache[key]=fresh
 mipmap_records.append({"source_id":tex.get_instance_id(),"normal_renorm":normal,"before":was,"after":fresh.get_image().has_mipmaps(),"levels":fresh.get_image().get_mipmap_count(),"source_image_bytes":before_bytes,"mipmapped_image_bytes":im.get_data_size(),"size":[im.get_width(),im.get_height()]})
 return fresh
func _ready():
 var doc=GLTFDocument.new()
 var state=GLTFState.new()
 assert(doc.append_from_file("res://frigate_final_weathered_private.glb",state)==OK)
 var ship=doc.generate_scene(state);add_child(ship)
 get_viewport().msaa_3d=Viewport.MSAA_4X
 var seen={}
 for mi in ship.find_children("*","MeshInstance3D",true,false):
  for k in range(mi.mesh.get_surface_count()):
   var m=mi.mesh.surface_get_material(k)
   if m is StandardMaterial3D and not seen.has(m.get_instance_id()):
    seen[m.get_instance_id()]=true
    m.albedo_texture=with_mips(m.albedo_texture,false)
    m.normal_texture=with_mips(m.normal_texture,true)
    m.roughness_texture=with_mips(m.roughness_texture,false)
    m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
 var f=FileAccess.open("res://mipmap_review_receipt.json",FileAccess.WRITE);f.store_string(JSON.stringify({"asset":"exact unchanged final GLB","unique_textures":cache.size(),"materials":seen.size(),"msaa":get_viewport().msaa_3d,"records":mipmap_records},"  "));f.close()
 var camera=Camera3D.new();add_child(camera);camera.projection=Camera3D.PROJECTION_ORTHOGONAL;camera.keep_aspect=Camera3D.KEEP_WIDTH;camera.current=true;camera.near=0.5;camera.far=180.0
 var we=WorldEnvironment.new();we.environment=Environment.new();we.environment.background_mode=Environment.BG_COLOR;we.environment.background_color=Color(0.49,0.52,0.55);we.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;we.environment.ambient_light_color=Color(0.87,0.93,1.0);we.environment.ambient_light_energy=0.68;add_child(we)
 var key=DirectionalLight3D.new();key.rotation_degrees=Vector3(-55,-27,0);key.light_color=Color(1.0,0.96,0.91);key.light_energy=0.75;key.shadow_enabled=false;add_child(key)
 var fill=DirectionalLight3D.new();fill.rotation_degrees=Vector3(-36,150,0);fill.light_color=Color(0.88,0.94,1.0);fill.light_energy=0.30;fill.shadow_enabled=false;add_child(fill)
 for args in [[Vector3(3,16,0),Vector3(37,23,63),59.0,"whole"],[Vector3(0,3.7,0),Vector3(18,13,40),28.0,"close"]]:
  var target:Vector3=args[0];camera.position=target+args[1];camera.look_at(target);camera.size=args[2]
  await get_tree().process_frame
  await RenderingServer.frame_post_draw
  get_viewport().get_texture().get_image().save_png("res://native_mipmapped_%s.png"%args[3])
 print("MIPMAP_RENDER_OK ",ship.find_children("*","MeshInstance3D",true,false).size()," meshes");get_tree().quit()
