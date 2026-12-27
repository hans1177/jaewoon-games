extends Node3D
const Adapter=preload("res://jahazi_hull_adapter.gd")
const PIN:="174efc63159c113aa1b646f29690dd8d7cc4358666c990c2d88c014c90265934"
func _ready()->void:
	var args:=OS.get_cmdline_user_args()
	assert(FileAccess.get_sha256("res://jahazi.glb")==PIN)
	assert(FileAccess.get_sha256("res://overlap_mask_rgba.png")=="7a5bcf9cc2b34582169497840c7dcdd8f5d8fd3a228129bf5b16ffe1062c7cde")
	var doc:=GLTFDocument.new();var state:=GLTFState.new();assert(doc.append_from_file("res://jahazi.glb",state,64)==OK);var model:=doc.generate_scene(state);add_child(model)
	assert(Adapter.apply(model,"res://jahazi.glb"))
	var body:=model.find_child("rowboat_body",true,false) as MeshInstance3D;assert(body!=null and body.mesh.get_surface_count()==1)
	var orig:=body.get_active_material(0) as StandardMaterial3D;assert(orig!=null and orig.resource_name=="rowboat_body_pbr" and orig.albedo_texture!=null)
	var mesh_orig:=body.mesh
	var source:=orig.albedo_texture.get_image();if source.is_compressed():assert(source.decompress()==OK)
	source.convert(Image.FORMAT_RGBA8)
	assert(source.get_size()==Vector2i(2048,2048))
	var mask:=Image.load_from_file("res://overlap_mask_rgba.png");assert(mask.get_size()==source.get_size());mask.convert(Image.FORMAT_RGBA8)
	var d:=source.get_data().slice(0,2048*2048*4)
	assert(FileAccess.get_sha256("res://overlap_mask_indices.bin")=="d3d6f913317b29406f66f9064d302f72881f7b4f5034028512435c001fbb1336")
	var ids:=FileAccess.get_file_as_bytes("res://overlap_mask_indices.bin").to_int32_array()
	assert(ids.size()==20799)
	for i in ids:
		assert(i>=0 and i<2048*2048)
		if "after" in args:d[i*4+3]=0
	print("MASK_PROOF exact original native RGB untouched, same mesh=",body.mesh==mesh_orig," selected texels=",ids.size())
	if "after" in args or "control" in args:
		var teximg:=Image.create_from_data(2048,2048,false,Image.FORMAT_RGBA8,d);teximg.generate_mipmaps()
		var mat:=orig.duplicate() as StandardMaterial3D;mat.albedo_texture=ImageTexture.create_from_image(teximg);mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;mat.alpha_scissor_threshold=.5
		assert(mat.normal_texture==orig.normal_texture and mat.roughness_texture==orig.roughness_texture and mat.metallic_texture==orig.metallic_texture and body.mesh==mesh_orig)
		body.set_surface_override_material(0,mat)
	var world:=WorldEnvironment.new();world.environment=Environment.new();world.environment.background_mode=Environment.BG_COLOR;world.environment.background_color=Color(.38,.46,.53);world.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;world.environment.ambient_light_color=Color(.80,.85,.90);world.environment.ambient_light_energy=.34;add_child(world)
	var sun:=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-42,-22,0);sun.light_energy=.64;sun.shadow_enabled=true;sun.shadow_bias=.15;sun.shadow_normal_bias=.7
	var cam:=Camera3D.new();add_child(cam);cam.current=true;cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.near=.03;cam.far=140
	var view:="full"
	if "close" in args: view="close";cam.size=3.4;cam.position=Vector3(8.,4.,13.);cam.look_at(Vector3(3.2,1.3,0.))
	elif "opposite" in args:view="opposite";cam.size=3.4;cam.position=Vector3(8.,4.,-13.);cam.look_at(Vector3(3.2,1.3,0.))
	elif "deck" in args:view="deck";cam.size=4.8;cam.position=Vector3(4.,12.,4.);cam.look_at(Vector3(2.3,.8,0.))
	else:cam.size=12.;cam.position=Vector3(7.,7.5,20.);cam.look_at(Vector3(0.,4.6,0.))
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var tag:=("after" if "after" in args else ("control" if "control" in args else "before"))+"_"+view;var img:=get_viewport().get_texture().get_image();assert(img.save_png("user://overlap_"+tag+".png")==OK);print("SAVED ",tag," ",img.get_size());get_tree().quit()
