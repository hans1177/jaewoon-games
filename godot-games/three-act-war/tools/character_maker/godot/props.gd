extends "res://taw/shot.gd"
func _ready() -> void:
	stage(); vp.size = Vector2i(1400, 620); var x := -1.55
	for n in ["bone_sword", "bone_sword", "bone_sword_lite", "bone_head", "bone_head", "bone_head", "bone_head_lite", "sun_shield", "sun_shield"]:
		var d := GLTFDocument.new(); var s := GLTFState.new(); if d.append_from_file(OS.get_environment("TAW") + "/props_out/%s.glb" % n, s) != OK: continue
		var q := d.generate_scene(s); vp.add_child(q); var i := int(round((x + 1.55) / 0.38)); q.position = Vector3(x, 1.0, 0); q.rotation.y = deg_to_rad([0, 65, 25, -15, -70, 180, -35, 15, 65][i]); x += 0.38
	c.fov = 30; c.position = Vector3(0, 1.05, 3.1); c.look_at(Vector3(0, 1.0, 0)); await get_tree().process_frame; await get_tree().process_frame; await get_tree().process_frame
	vp.get_texture().get_image().save_png(OS.get_environment("TAW") + "/props.png"); get_tree().quit()
