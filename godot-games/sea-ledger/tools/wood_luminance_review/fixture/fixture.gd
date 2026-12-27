extends Node3D
func _ready()->void:
	assert(FileAccess.get_sha256("res://wood_Diffuse.jpg")=="d758be23e8fe7bfbd73bc4ab257cfd59406e1835f6557c12a67cd4fdb15de0d8")
	var j:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://samples.json"));var xy:=PackedVector2Array();var sr:=PackedVector3Array();var lr:=PackedVector3Array()
	for s in j.samples:
		xy.append(Vector2(s.xy[0],s.xy[1]));sr.append(Vector3(s.encoded_rgb[0],s.encoded_rgb[1],s.encoded_rgb[2]));lr.append(Vector3(s.linear_rgb[0],s.linear_rgb[1],s.linear_rgb[2]))
	var mesh:=QuadMesh.new();mesh.size=Vector2(8,8);var m:=MeshInstance3D.new();m.mesh=mesh;add_child(m)
	var mat:=ShaderMaterial.new();mat.shader=load("res://diagnostic.gdshader");var tex:=load("res://wood_Diffuse.jpg") as Texture2D
	mat.set_shader_parameter("wood_color",tex);mat.set_shader_parameter("wood_data",tex);mat.set_shader_parameter("sample_xy",xy);mat.set_shader_parameter("encoded_ref",sr);mat.set_shader_parameter("linear_ref",lr);mat.set_shader_parameter("median_linear",float(j.normalization_reference.median_linear));mat.set_shader_parameter("p10_linear",float(j.normalization_reference.p10_linear));mat.set_shader_parameter("p90_linear",float(j.normalization_reference.p90_linear));m.material_override=mat
	var c:=Camera3D.new();add_child(c);c.current=true;c.projection=Camera3D.PROJECTION_ORTHOGONAL;c.size=8.;c.position=Vector3(0,0,2.);c.look_at(Vector3.ZERO)
	if "qa" in OS.get_cmdline_user_args():print("DIAG_QUAD_READY");get_tree().quit();return
	for i in 4:await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image();assert(im.save_png("user://wood_sample_native.png")==OK);print("DIAG_SAVED ",im.get_size());get_tree().quit()
