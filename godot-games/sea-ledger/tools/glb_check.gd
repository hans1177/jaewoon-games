extends SceneTree
## 제작기 결과물이 고도(Godot 4.3)에서 실제로 열리는지 자동 확인한다 (오너 2026-12-25 "제작기도 고도 지원 하도록 모두 자동화 체크").
## 사용: godot --headless --script res://tools/glb_check.gd -- <목록.txt> <결과.jsonl>
## 목록 파일 한 줄에 GLB 절대경로 하나. 결과는 한 줄에 JSON 하나:
##   path, ok, error, meshes, tris, bones, anims[], materials, textures, size[x,y,z]
##   + 단계 실측(2026-12-26 제작기 세분화, 판정은 tools/vibe_stage_report.py 가 함 — 여기선 재기만 한다):
##   degenerate(넓이 0 삼각형), uv(UV 있는 면 비율), normals, tex_max(가장 큰 텍스처 변), pbr{albedo,normal,orm},
##   skinned_verts, max_influence(정점당 실제 영향 뼈 수 최대), unweighted(가중치 합<0.01 정점), anim_len{이름:초}
## 프로젝트 가져오기(import) 없이 GLTFDocument 로 바로 읽어서 게임 실행 때와 같은 경로를 탄다.


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() == 3 and args[2] == "beast":
		_probe.call_deferred(args[0], args[1])
		return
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


func _check(path: String, imported: Node = null) -> Dictionary:
	var r := {"path": path, "ok": false, "error": "", "meshes": 0, "tris": 0, "bones": 0, "anims": [], "materials": 0, "textures": 0, "size": [0, 0, 0],
		"degenerate": 0, "uv": 0.0, "normals": 0.0, "tex_max": 0, "pbr": {"albedo": 0, "normal": 0, "orm": 0},
		"skinned_verts": 0, "max_influence": 0, "unweighted": 0, "anim_len": {}}
	var surf_n := 0
	var surf_uv := 0
	var surf_nrm := 0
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
	var root := imported if imported != null else doc.generate_scene(st)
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
				_measure_surface(r, arr)
				surf_n += 1
				var uvs: Variant = arr[Mesh.ARRAY_TEX_UV]
				if uvs is PackedVector2Array and (uvs as PackedVector2Array).size() > 0:
					surf_uv += 1
				var nrm: Variant = arr[Mesh.ARRAY_NORMAL]
				if nrm is PackedVector3Array and (nrm as PackedVector3Array).size() > 0:
					surf_nrm += 1
				var mat := mi.get_active_material(s)
				if mat is BaseMaterial3D:
					var bm := mat as BaseMaterial3D
					for pair in [["albedo", bm.albedo_texture], ["normal", bm.normal_texture if bm.normal_enabled else null], ["orm", bm.roughness_texture if bm.roughness_texture else bm.metallic_texture]]:
						var t: Texture2D = pair[1]
						if t:
							r["pbr"][pair[0]] += 1
							r["tex_max"] = maxi(int(r["tex_max"]), maxi(t.get_width(), t.get_height()))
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
					r["anim_len"][String(a)] = snappedf(ap.get_animation(a).length, 0.01)
	if imported == null: root.free()
	r["uv"] = snappedf(float(surf_uv) / surf_n, 0.01) if surf_n > 0 else 0.0
	r["normals"] = snappedf(float(surf_nrm) / surf_n, 0.01) if surf_n > 0 else 0.0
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


# 넓이 0 삼각형, 정점당 영향 뼈 수·무가중 정점(스킨 메시만)
func _measure_surface(r: Dictionary, arr: Array) -> void:
	var verts: Variant = arr[Mesh.ARRAY_VERTEX]
	if not verts is PackedVector3Array:
		return
	var v := verts as PackedVector3Array
	var idx: Variant = arr[Mesh.ARRAY_INDEX]
	var ix: PackedInt32Array = idx if idx is PackedInt32Array and (idx as PackedInt32Array).size() > 0 else PackedInt32Array(range(v.size()))
	for t in range(0, ix.size() - 2, 3):
		var a := v[ix[t]]
		if (v[ix[t + 1]] - a).cross(v[ix[t + 2]] - a).length_squared() < 1e-14:
			r["degenerate"] += 1
	var w: Variant = arr[Mesh.ARRAY_WEIGHTS]
	if not w is PackedFloat32Array or (w as PackedFloat32Array).is_empty():
		return
	var wf := w as PackedFloat32Array
	var per := wf.size() / v.size() if v.size() > 0 else 4
	r["skinned_verts"] += v.size()
	for i in v.size():
		var cnt := 0
		var sum := 0.0
		for k in per:
			var x := wf[i * per + k]
			sum += x
			if x > 0.001:
				cnt += 1
		r["max_influence"] = maxi(int(r["max_influence"]), cnt)
		if sum < 0.01:
			r["unweighted"] += 1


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

# 실제 임포트 결과와 게임의 클립 목록을 함께 검사한다.
func _probe(id: String, output: String) -> void:
	var base := "res://assets/beasts/"
	var meta: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + "beasts.json"))
	var path := base + id + ".glb"
	var model := (load(path) as PackedScene).instantiate()
	root.add_child(model)
	await process_frame
	var r := _check(ProjectSettings.globalize_path(path), model)
	var ap := model.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	var sk := model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	var valid: bool = load(base + id + "_skin.jpg") is Texture2D and r.ok and r.bones == 39 and r.degenerate == 0 and r.tris > 0 and r.tris <= 16000 and r.skinned_verts > 0 and r.unweighted == 0 and r.max_influence <= 4 and r.normals == 1.0
	for required in ["walk","run","idle","pounce","bite","die","get_up"]:
		if not meta[id].clips.has(required): valid = false
	var start := Time.get_ticks_usec()
	var frames := 0
	for clip in meta[id].clips:
		if not ap.has_animation(clip):
			valid = false
			continue
		ap.play(clip)
		var length := ap.get_animation(clip).length
		if length <= 0 or absf(length - float(meta[id].clips[clip].length)) > 0.05: valid = false
		var first: Array[Transform3D] = []
		var moved := false
		for j in 17:
			ap.seek(length * j / 16.0, true)
			frames += 1
			for i in sk.get_bone_count():
				var pose := sk.get_bone_global_pose(i)
				if not pose.is_finite(): valid = false
				if j == 0: first.append(pose)
				elif not pose.is_equal_approx(first[i]): moved = true
		if not moved:
			print("STATIC ", clip)
			valid = false
	r.sample_us = (Time.get_ticks_usec() - start) / maxi(1, frames)
	r.ok = valid and r.sample_us < 4000
	var file := FileAccess.open(output, FileAccess.WRITE)
	file.store_line(JSON.stringify(r))
	file.close()
	model.free()
	quit(0 if r.ok else 1)
