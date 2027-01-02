extends Node3D
## 가벼운 모델 하나 + 카툰 동작 → 게임 규격 GLB(idle walk attack hit death …)
func _ready() -> void:
	var id := OS.get_environment("ID"); var S = load("res://taw/soldier.gd"); var D := "res://taw/%s_lite/" % id; S.DIR = D
	var H = load("res://scripts/human.gd").new(); add_child(H); S.dress(H); await get_tree().process_frame; H.set_process(false)
	var sk: Skeleton3D = H.skel; var q: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "one.json")); var n: int = q.v.size() / 3
	# 방패·칼 자리를 기본 자세 기준으로 옮긴다
	for b in sk.get_bone_count(): sk.reset_bone_pose(b)
	sk.force_update_all_bone_transforms(); await get_tree().process_frame
	var X := {}
	for at in sk.get_children():
		if at is BoneAttachment3D and at.bone_name in ["hand_r", "lowerarm_l", "hand_l"]:
			var g: Node3D = at.get_child(0); var w: Node3D = g.get_child(g.get_child_count() - 1); X[at.bone_name] = sk.get_bone_global_rest(sk.find_bone(at.bone_name)) * g.transform * w.transform
	var v := PackedVector3Array(); var nn := PackedVector3Array(); var uv := PackedVector2Array(); var cc := PackedColorArray()
	for i in n: v.append(Vector3(q.v[i*3], q.v[i*3+1], q.v[i*3+2])); nn.append(Vector3(q.n[i*3], q.n[i*3+1], q.n[i*3+2])); uv.append(Vector2(q.u[i*2], q.u[i*2+1])); cc.append(Color(minf(1, q.c[i*3]), minf(1, q.c[i*3+1]), minf(1, q.c[i*3+2])))
	for b in q.rig: for r in q.rig[b]: for i in range(int(r[0]), int(r[1])): v[i] = X[b] * v[i]; nn[i] = (X[b].basis * nn[i]).normalized()
	var a := []; a.resize(Mesh.ARRAY_MAX); a[0] = v; a[1] = nn; a[Mesh.ARRAY_TEX_UV] = uv; a[Mesh.ARRAY_COLOR] = cc; a[Mesh.ARRAY_INDEX] = PackedInt32Array(q.i)
	var bo := PackedInt32Array(); for s in q.b: bo.append(maxi(0, sk.find_bone(s)))
	a[Mesh.ARRAY_BONES] = bo; a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array(q.w)
	var m := StandardMaterial3D.new(); m.albedo_texture = ImageTexture.create_from_image(Image.load_from_file(D + "atlas.png")); m.vertex_color_use_as_albedo = true; m.roughness = 0.9; m.metallic_specular = 0.15; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; m.alpha_scissor_threshold = 0.5
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); me.surface_set_material(0, m)
	var rc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "info.json")).rc; var plan: Dictionary = load("res://taw/toon.gd").all(H, rc, true)
	var root := Node3D.new(); root.name = id; add_child(root); root.scale = H.scale
	var s2 := Skeleton3D.new(); s2.name = "Skeleton3D"; root.add_child(s2); s2.owner = root
	for b in sk.get_bone_count(): s2.add_bone(sk.get_bone_name(b)); s2.set_bone_parent(b, sk.get_bone_parent(b)) if sk.get_bone_parent(b) >= 0 else null; s2.set_bone_rest(b, sk.get_bone_rest(b)); s2.reset_bone_pose(b)
	for b in ["hand_r", "hand_l"]: s2.set_bone_rest(s2.find_bone(b), sk.get_bone_rest(sk.find_bone(b)))
	var mi := MeshInstance3D.new(); mi.name = "Body"; mi.mesh = me; var sn := Skin.new()
	for b in sk.get_bone_count(): sn.add_bind(b, sk.get_bone_global_rest(b).affine_inverse())
	s2.add_child(mi); mi.owner = root; mi.skin = sn; mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new(); ap.name = "AnimationPlayer"; root.add_child(ap); ap.owner = root; var lib := AnimationLibrary.new()
	for k in plan:
		var an: Animation = H.anim.get_animation("toon/" + k).duplicate(true)
		for t in an.get_track_count(): an.track_set_path(t, NodePath("Skeleton3D:" + str(an.track_get_path(t)).get_slice(":", 1)))
		for b in ["hand_r", "hand_l"]: var t := an.add_track(Animation.TYPE_SCALE_3D); an.track_set_path(t, "Skeleton3D:" + b); an.scale_track_insert_key(t, 0.0, Vector3.ONE * 1.34)
		lib.add_animation(k, an)
	ap.add_animation_library("", lib)
	var gd := GLTFDocument.new(); var gs := GLTFState.new(); var e := gd.append_from_scene(root, gs); var out := OS.get_environment("TAW") + "/out_%s.glb" % id; e += gd.write_to_filesystem(gs, out); print("GLB ", e, " ", FileAccess.get_file_as_bytes(out).size() / 1024, "KB"); get_tree().quit()
