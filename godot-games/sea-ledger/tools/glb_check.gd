extends SceneTree
## 제작기 결과물이 고도(Godot 4.3)에서 실제로 열리는지 자동 확인한다 (오너 2026-12-25 "제작기도 고도 지원 하도록 모두 자동화 체크").
## 사용: godot --headless --script res://tools/glb_check.gd -- <목록.txt> <결과.jsonl>
## 목록 파일 한 줄에 GLB 절대경로 하나. 결과는 한 줄에 JSON 하나:
##   path, ok, error, meshes, tris, bones, anims[], materials, textures, size[x,y,z]
## 프로젝트 가져오기(import) 없이 GLTFDocument 로 바로 읽어서 게임 실행 때와 같은 경로를 탄다.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("usage: -- <list.txt> <out.jsonl>")
		quit(2)
		return
	var lines := FileAccess.get_file_as_string(args[0]).split("\n", false)
	var out := FileAccess.open(args[1], FileAccess.WRITE)
	var bad := 0
	for p in lines:
		var r := _check(p.strip_edges())
		if not r["ok"]:
			bad += 1
		out.store_line(JSON.stringify(r))
	out.close()
	print("GODOT_GLB_CHECK total=%d bad=%d" % [lines.size(), bad])
	quit(0)


func _check(path: String) -> Dictionary:
	var r := {"path": path, "ok": false, "error": "", "meshes": 0, "tris": 0, "bones": 0, "anims": [], "materials": 0, "textures": 0, "size": [0, 0, 0]}
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	var need := _required_ext(path)
	for e in ["EXT_meshopt_compression", "KHR_mesh_quantization"]:
		if e in need:
			r["error"] = "고도 변환 필요 %s (tools/glb_godot_ready.mjs)" % e
			r["convert"] = true
			return r
	var err := doc.append_from_file(path, st)
	if err != OK:
		r["error"] = "열기 실패 %s" % error_string(err)
		return r
	var root := doc.generate_scene(st)
	if root == null:
		r["error"] = "장면 생성 실패"
		return r
	r["textures"] = st.get_textures().size()
	r["materials"] = st.get_materials().size()
	var aabb := AABB()
	var first := true
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi := n as MeshInstance3D
			if mi.mesh == null:
				continue
			r["meshes"] += 1
			for s in mi.mesh.get_surface_count():
				var arr := mi.mesh.surface_get_arrays(s)
				var idx: Variant = arr[Mesh.ARRAY_INDEX]
				var verts: Variant = arr[Mesh.ARRAY_VERTEX]
				if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0:
					r["tris"] += (idx as PackedInt32Array).size() / 3
				elif verts is PackedVector3Array:
					r["tris"] += (verts as PackedVector3Array).size() / 3
			var b := mi.get_aabb()
			b = mi.transform * b
			aabb = b if first else aabb.merge(b)
			first = false
		elif n is Skeleton3D:
			r["bones"] = max(int(r["bones"]), (n as Skeleton3D).get_bone_count())
		elif n is AnimationPlayer:
			var ap := n as AnimationPlayer
			var names: Array = r["anims"]
			for a in ap.get_animation_list():
				if a != "RESET":
					names.append(String(a))
	root.free()
	r["size"] = [snappedf(aabb.size.x, 0.01), snappedf(aabb.size.y, 0.01), snappedf(aabb.size.z, 0.01)]
	r["nodes"] = st.get_nodes().size()
	if r["meshes"] == 0 and (int(r["bones"]) > 0 or not (r["anims"] as Array).is_empty() or int(r["nodes"]) >= 10):
		r["ok"] = true
		r["kind"] = "rig_or_clip"  # 메시 없는 뼈대(노드 계층)·동작 클립은 정상
	elif r["meshes"] == 0:
		r["error"] = "메시 없음"
	elif r["tris"] == 0:
		r["error"] = "삼각형 0"
	elif aabb.size.length() < 0.001:
		r["error"] = "크기 0"
	else:
		r["ok"] = true
	return r


func _required_ext(path: String) -> Array:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 20 or f.get_buffer(4).get_string_from_ascii() != "glTF":
		return []
	f.seek(12)
	var clen := f.get_32()
	f.get_32()
	var js: Variant = JSON.parse_string(f.get_buffer(clen).get_string_from_utf8())
	if js is Dictionary:
		return (js as Dictionary).get("extensionsRequired", [])
	return []
