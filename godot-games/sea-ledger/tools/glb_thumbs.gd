extends SceneTree
## 자산 눈검사용 썸네일을 고도에서 직접 찍는다 (오너 2026-12-25 "불량 못쓰게 싶을정도 자산은 제거나 수정 니가판단 특히 건축물").
## 사용(xvfb 필요): godot --path <빈 프로젝트> --rendering-method gl_compatibility --script res://glb_thumbs.gd -- <목록.txt> <출력폴더> [크기]
## 3/4 비스듬한 각도 한 장. 같은 조명·같은 하늘이라 자산끼리 비교할 수 있다.
## 4번째 인자 clear = 배경 투명(상품 아이콘용, 2026-12-26 원판 GOOD_ICON 3D 대체 그림을 2D 아이콘으로)

var paths: PackedStringArray
var out_dir := ""
var px := 256
var i := 0
var vp: SubViewport
var holder: Node3D
var cam: Camera3D
var front := false   # 5번째 인자 front = 원화 정면(+x, TripoSR 입력 카메라 쪽)에서 찍기(교역품 3D 제작부)
var frames := 0


func _init() -> void:
	var a := OS.get_cmdline_user_args()
	paths = FileAccess.get_file_as_string(a[0]).split("\n", false)
	out_dir = a[1]
	if a.size() > 2:
		px = int(a[2])
	var clear := a.size() > 3 and a[3] == "clear"
	front = a.size() > 4 and a[4] == "front"
	DirAccess.make_dir_recursive_absolute(out_dir)
	vp = SubViewport.new()
	vp.size = Vector2i(px, px)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.own_world_3d = true
	vp.transparent_bg = clear
	root.add_child(vp)
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_CLEAR_COLOR if clear else Environment.BG_COLOR
	e.background_color = Color(0.78, 0.84, 0.9)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.75, 0.75, 0.8)
	e.ambient_light_energy = 0.6
	env.environment = e
	vp.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_energy = 1.2
	vp.add_child(sun)
	cam = Camera3D.new()
	vp.add_child(cam)
	holder = Node3D.new()
	vp.add_child(holder)


func _process(_d: float) -> bool:
	if frames == 0:
		if i >= paths.size():
			print("THUMBS_DONE %d" % paths.size())
			quit(0)
			return true
		_load(paths[i])
	frames += 1
	if frames >= 3:
		var img := vp.get_texture().get_image()
		img.save_png("%s/%04d.png" % [out_dir, i])
		i += 1
		frames = 0
	return false


func _load(p: String) -> void:
	for c in holder.get_children():
		c.free()
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if doc.append_from_file(p, st) != OK:
		return
	var n := doc.generate_scene(st)
	if n == null:
		return
	holder.add_child(n)
	var box := AABB()
	var first := true
	var stack: Array[Node] = [n]
	while not stack.is_empty():
		var x: Node = stack.pop_back()
		for c in x.get_children():
			stack.append(c)
		if x is MeshInstance3D and (x as MeshInstance3D).mesh:
			var b := (x as MeshInstance3D).global_transform * (x as MeshInstance3D).get_aabb()
			box = b if first else box.merge(b)
			first = false
	if first:
		return
	var c := box.get_center()
	var r := maxf(box.size.length() * 0.5, 0.01)
	cam.fov = 40
	cam.near = r * 0.01
	cam.far = r * 20
	var dir := Vector3(1.2, 0.3, 0.35) if front else Vector3(1, 0.7, 1.2)
	cam.look_at_from_position(c + dir.normalized() * r * 2.9, c)
