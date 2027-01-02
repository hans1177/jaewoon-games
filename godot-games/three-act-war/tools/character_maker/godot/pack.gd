extends Node3D
## 병사 공용 동작 묶음: 쓰러짐·넘어짐·일어남·쳐내기·되받아치기·밀기·구르기 → out_<ID>_pack.glb (겉모습 없음). game_models.py --from 으로 각 병사에게 옮긴다
func _ready() -> void:
	var id := OS.get_environment("ID"); var S = load("res://taw/soldier.gd"); var D := "res://taw/%s/" % id; S.DIR = D
	var H = load("res://scripts/human.gd").new(); add_child(H); S.dress(H); await get_tree().process_frame; H.set_process(false)
	var sk: Skeleton3D = H.skel; var q: Dictionary = {}
	# 방패·칼 자리를 기본 자세 기준으로 옮긴다
	for b in sk.get_bone_count(): sk.reset_bone_pose(b)
	sk.force_update_all_bone_transforms(); await get_tree().process_frame
	var a := []; a.resize(Mesh.ARRAY_MAX); a[0] = PackedVector3Array([Vector3.ZERO, Vector3(0.01, 0, 0), Vector3(0, 0.01, 0)]); a[Mesh.ARRAY_BONES] = PackedInt32Array([0,0,0,0,0,0,0,0,0,0,0,0]); a[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1,0,0,0,1,0,0,0,1,0,0,0])
	var me := ArrayMesh.new(); me.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	var rc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(D + "info.json")).rc
	var plan := {}   # 이름: 원본 동작
	for w in OS.get_environment("PACK").split(","): var z := w.split("="); plan[z[0]] = z[1]
	rc["motion"] = {"family": "blade", "clips": plan, "tune": {}}; for z in plan: rc.motion.tune[z] = {"body": 1.1, "arm": 1.1, "smooth": 1.0}
	load("res://taw/toon.gd").all(H, rc, false)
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
	var gd := GLTFDocument.new(); var gs := GLTFState.new(); var e := gd.append_from_scene(root, gs); var out := OS.get_environment("TAW") + "/out_%s_pack.glb" % id; e += gd.write_to_filesystem(gs, out); print("GLB ", e, " ", FileAccess.get_file_as_bytes(out).size() / 1024, "KB"); get_tree().quit()
