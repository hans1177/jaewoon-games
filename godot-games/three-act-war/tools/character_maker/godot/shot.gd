extends Node3D
var vp: SubViewport
var c: Camera3D
func stage() -> void:
	vp = SubViewport.new(); vp.size = Vector2i(480, 640) * (int(OS.get_environment("BIG")) if OS.has_environment("BIG") else 1); vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; vp.msaa_3d = Viewport.MSAA_4X; vp.own_world_3d = true; add_child(vp)
	var e := WorldEnvironment.new(); e.environment = Environment.new()
	e.environment.background_mode = 1; e.environment.background_color = Color8(158,146,142)
	e.environment.ambient_light_source = 2; e.environment.ambient_light_color = Color(1,0.98,0.98); e.environment.ambient_light_energy = 0.38; e.environment.tonemap_mode = 0
	var sk := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.ground_bottom_color = Color(0.25,0.22,0.2); pm.ground_horizon_color = Color(0.5,0.48,0.45); pm.sky_horizon_color = Color(0.85,0.88,0.92); sk.sky_material = pm; e.environment.sky = sk; e.environment.reflected_light_source = 2 if OS.get_environment("STYLE") == "real" else 1
	vp.add_child(e)
	if OS.has_environment("KEY"): e.environment.ambient_light_energy = 0.92   # 검사 사진은 평평한 빛: 원화에 이미 그려진 그늘을 두 번 세지 않는다
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-42, 35, 0); s.light_energy = 0.36; s.light_color = Color(1,0.96,0.9); s.shadow_enabled = true; vp.add_child(s)
	if OS.has_environment("KEY"): s.light_energy = 0.04; s.shadow_enabled = false
	var r := DirectionalLight3D.new(); r.rotation_degrees = Vector3(-20, -140, 0); r.light_energy = 0.10; r.light_color = Color(0.7,0.8,1); vp.add_child(r)
	var f := MeshInstance3D.new(); var p := PlaneMesh.new(); p.size = Vector2(12,12); f.mesh = p; var m := StandardMaterial3D.new(); m.albedo_color = Color8(140,128,124); m.roughness = 1; f.material_override = m; vp.add_child(f)
	if OS.has_environment("KEY"): e.environment.background_color = Color(0, 1, 0); f.visible = false   # 검사용: 초록 배경
	c = Camera3D.new(); c.fov = 30; vp.add_child(c)
func shot(n: String, yaw: float, at := Vector3(0,0.92,0), dist := 4.3, up := 0.25) -> void:
	c.position = at + Vector3(sin(deg_to_rad(yaw)) * dist, up, cos(deg_to_rad(yaw)) * dist); c.look_at(at)
	await get_tree().process_frame; await get_tree().process_frame
	var I := vp.get_texture().get_image()
	if OS.get_environment("STYLE") == "pixel":   # 도트: 작게 줄이고 색 수를 줄인 뒤 그대로 키운다
		var w := I.get_width(); var h := I.get_height(); I.resize(w / 5, h / 5, Image.INTERPOLATE_LANCZOS)
		for y in I.get_height(): for x in I.get_width(): var k := I.get_pixel(x, y); I.set_pixel(x, y, Color(roundf(k.r * 9) / 9, roundf(k.g * 9) / 9, roundf(k.b * 9) / 9))
		I.resize(w, h, Image.INTERPOLATE_NEAREST)
	I.save_png(OS.get_environment("TAW") + "/out/%s/%s.png" % [OS.get_environment("CHAR"), n])
func _ready() -> void:
	stage()
	var H = load("res://scripts/human.gd").new()
	vp.add_child(H)
	var S = load("res://taw/soldier.gd")
	if OS.has_environment("STYLE"): S.STYLE = OS.get_environment("STYLE")
	if OS.has_environment("CHAR"): S.DIR = "res://taw/%s/" % OS.get_environment("CHAR")
	S.dress(H)
	await get_tree().process_frame
	if OS.has_environment("KEY"):
		for at in H.skel.get_children():
			if at is BoneAttachment3D and at.bone_name in ["hand_r", "lowerarm_l"]: at.visible = false
	H.set_process(false)
	if OS.has_environment("SHOW"):   # 카툰 동작 + 칼 궤적 영상
		vp.size = Vector2i(720, 720); load("res://taw/toon.gd").all(H, JSON.parse_string(FileAccess.get_file_as_string(S.DIR + "info.json")).rc)
		var hand: Node3D; for at in H.skel.get_children(): if at is BoneAttachment3D and at.bone_name == "hand_r": hand = at.get_child(0)
		var rb := MeshInstance3D.new(); var im := ImmediateMesh.new(); rb.mesh = im; vp.add_child(rb); var tm := StandardMaterial3D.new(); tm.shading_mode = 0; tm.transparency = 1; tm.vertex_color_use_as_albedo = true; tm.cull_mode = 2; tm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; rb.material_override = tm
		var his := []; var fr := 0; var tip := float(OS.get_environment("TIP")) if OS.has_environment("TIP") else 0.70
		for seg in OS.get_environment("SHOW").split(","):
			var q := seg.split(":"); H.anim.play("toon/" + q[0], 0.18); var t := 0.0
			while t < float(q[1]):
				for st in 8:
					H.anim.advance(1.0 / 240.0); S.big(H); H.skel.force_update_all_bone_transforms(); var g: Transform3D = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("hand_r")) * hand.transform
					his.append([g * Vector3(0, tip * 0.55, 0), g * Vector3(0, tip, 0)]); if his.size() > 26: his.pop_front()
				t += 1.0 / 30.0; im.clear_surfaces(); var sp: float = (his[-1][1] - his[0][1]).length() / maxf(1, his.size()) * 240.0
				if sp > 4.0 and q[0].begins_with("attack"):
					im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
					for i in his.size(): var a := float(i) / his.size(); var col := Color(0.55, 0.75, 1.0, a * a * a * clampf((sp - 4.0) / 6.0, 0, 0.85)); im.surface_set_color(Color(col.r, col.g, col.b, 0.0)); im.surface_add_vertex(his[i][0]); im.surface_set_color(col); im.surface_add_vertex(his[i][1])
					im.surface_end()
				var y := deg_to_rad(float(q[2])); c.position = Vector3(sin(y) * 5.6, 1.35, cos(y) * 5.6); c.look_at(Vector3(0, 1.0, 0)); await get_tree().process_frame
				vp.get_texture().get_image().save_jpg(OS.get_environment("VOUT") + "/%04d.jpg" % fr, 0.93); fr += 1
		get_tree().quit(); return
	if OS.has_environment("DUO"):   # 왼쪽 원본, 오른쪽 카툰
		vp.size = Vector2i(900, 640); load("res://taw/toon.gd").all(H)
		var H2 = load("res://scripts/human.gd").new(); vp.add_child(H2); S.dress(H2); await get_tree().process_frame; H2.set_process(false); load("res://taw/toon.gd").all(H2)
		H.position.x = -0.85; H2.position.x = 0.85; var fr := 0; var T = load("res://taw/toon.gd").plan({})
		for seg in OS.get_environment("DUO").split(","):
			var q := seg.split(":"); H.anim.play(T[q[0]][0], 0.2); H2.anim.play("toon/" + q[0], 0.2); var t := 0.0
			while t < float(q[1]):
				for h in [H, H2]: h.anim.advance(1.0 / 30.0); S.big(h)
				t += 1.0 / 30.0; c.position = Vector3(1.2, 1.25, 5.2); c.look_at(Vector3(0, 0.95, 0)); await get_tree().process_frame
				vp.get_texture().get_image().save_jpg(OS.get_environment("TAW") + "/vid/%04d.jpg" % fr, 0.93); fr += 1
		get_tree().quit(); return
	if OS.has_environment("VID"):
		vp.size = Vector2i(540, 720)
		var fr := 0; var tot := 0.0
		for seg in OS.get_environment("VID").split(","):
			var q := seg.split(":"); H.anim.play(q[0], 0.22); var t := 0.0
			while t < float(q[1]):
				H.anim.advance(1.0 / 24.0); S.big(H); t += 1.0 / 24.0; tot += 1.0 / 24.0
				var y := deg_to_rad(float(q[2]) + (float(q[3]) - float(q[2])) * t / float(q[1]))
				c.position = Vector3(sin(y) * 4.5, 1.2, cos(y) * 4.5); c.look_at(Vector3(0, 0.98, 0))
				await get_tree().process_frame
				vp.get_texture().get_image().save_jpg(OS.get_environment("TAW") + "/vid/%04d.jpg" % fr, 0.93); fr += 1
		get_tree().quit(); return
	if OS.get_environment("ANIMS").contains("toon-"): load("res://taw/toon.gd").all(H, JSON.parse_string(FileAccess.get_file_as_string(S.DIR + "info.json")).rc)   # 실제로 게임에 나가는 가공 동작으로 본다
	for a in OS.get_environment("ANIMS").split(","):
		var q := a.split(":"); q[0] = q[0].replace("toon-", "toon/")
		H.anim.play(q[0]); H.anim.seek(H.anim.current_animation_length * float(q[1]), true); H.anim.pause()
		if not q[0].begins_with("toon/"): S.leg(H)
		S.big(H)
		await get_tree().process_frame
		if q[2] == "ref":   # 원화와 겹쳐 볼 사진: 기본 자세, 원근 없음
			H.anim.stop(); H.skel.reset_bone_poses(); H.skel.force_update_all_bone_transforms(); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = 0.62
			var hq: Vector3 = H.skel.global_transform * H.skel.get_bone_global_rest(H.skel.find_bone("head")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, hq.y + 0.09, 0), 3.0, 0.0); c.projection = Camera3D.PROJECTION_PERSPECTIVE
		elif q[2] == "art":   # 원화와 같은 크기·같은 자리: 부위 = 높이(원화 줄)와 폭. art:각도:가운데줄:세로줄수
			H.anim.stop(); H.skel.reset_bone_poses(); H.skel.force_update_all_bone_transforms(); var ci: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(S.DIR + "view.json")); SIDE = absf(absf(float(q[3])) - 90.0) < 1.0 and OS.get_environment("SIDEARM") != "open"; artpose(H, ci); c.projection = Camera3D.PROJECTION_ORTHOGONAL; c.size = float(q[5]) / float(ci.sc) * H.scale.y
			var yy: float = ((float(ci.y1) - float(q[4])) / float(ci.sc) + float(ci.yb)) * H.scale.y; await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, yy, 0), 3.0, 0.0); c.projection = Camera3D.PROJECTION_PERSPECTIVE
		elif q[2] == "hand": var hp: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("middle_01_l")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), hp, 0.62, 0.06)
		elif q[2] == "foot": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 0.10, 0.05), 1.15, 0.22)
		elif q[2] == "wpn": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(-0.35, 0.72, 0.25), 1.9, 0.15)
		elif q[2] == "port":   # 원화처럼 멀리서 당겨 찍은 얼굴: 가까이 찍어 코·눈이 커 보이는 왜곡이 없다
			var zq: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("head")).origin; var of: float = c.fov; c.fov = 4.2; c.far = 60.0; var hb: Basis = (H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("head"))).basis * (H.skel.global_transform * H.skel.get_bone_global_rest(H.skel.find_bone("head"))).basis.inverse(); var fw: Vector3 = hb.orthonormalized() * Vector3(0, 0, 1); await shot("s_%s" % a.replace(":", "_"), float(q[3]) + rad_to_deg(atan2(fw.x, fw.z)), zq + Vector3(0, 0.045, 0.0), 5.6, 0.0); c.fov = of
		elif q[2] == "zoom": var zp: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("head")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), zp + Vector3(0, 0.055, 0.03), 0.62, 0.02)
		elif q[2] == "neck": var np: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("neck_01")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), np + Vector3(0, -0.06, 0.0), 1.05, 0.28)
		elif q[2] == "ankle": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 0.16, 0.05), 0.95, 0.10)
		elif q[2] == "knee": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 0.58, 0.05), 1.0, 0.05)
		elif q[2] == "belt": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 1.10, 0.05), 1.25, 0.05)
		elif q[2] == "arml" or q[2] == "armr": var ep: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("lowerarm_" + q[2].right(1))).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), ep, 1.0, 0.05)
		elif q[2] == "earl" or q[2] == "earr": var hp2: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("head")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), hp2 + Vector3(0.09 if q[2] == "earl" else -0.09, 0.02, 0.0), 0.20, 0.0)
		elif q[2] == "handback": var hb: Transform3D = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("middle_01_l")); await shot("s_%s" % a.replace(":", "_"), 200.0, hb.origin, 0.50, 0.12)
		elif q[2] == "eyes": var hp3: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("head")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), hp3 + Vector3(0.0, 0.055, 0.09), 0.26, 0.0)
		elif q[2] == "leg": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 0.38, 0.03), 1.55, 0.18)
		elif q[2] == "cuff": var cp: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("hand_l")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), cp, 0.75, 0.08)
		elif q[2] == "grip": var gp: Vector3 = H.skel.global_transform * H.skel.get_bone_global_pose(H.skel.find_bone("middle_01_r")).origin; await shot("s_%s" % a.replace(":", "_"), float(q[3]), gp, 0.62, 0.05)
		elif q[2] == "face": await shot("s_%s" % a.replace(":", "_"), float(q[3]), Vector3(0, 1.63, 0.03), 1.25, 0.03)
		else: await shot("s_%s" % a.replace(":", "_"), float(q[3]))
	get_tree().quit()

var SIDE := false
var UPA := 0.0
func artpose(H, ci: Dictionary) -> void:   # 원화와 같은 팔·다리 벌림
	if not ci.has("pose"): return
	var k: Skeleton3D = H.skel; var q: Array = ci.pose
	for g in [["l", 1.0], ["r", -1.0]]:
		for w in [["upperarm_", q[0], 0.0], ["lowerarm_", q[1], q[3]], ["thigh_", q[2], 0.0]]:
			var b := k.find_bone(w[0] + g[0]); var r := k.get_bone_global_rest(b); var pr := k.get_bone_global_rest(k.get_bone_parent(b))
			var R := Basis(Vector3(0, 0, 1), float(w[1]) * float(g[1])) * Basis(Vector3(1, 0, 0), float(w[2]))
			var upa: float = 0.0
			if SIDE and w[0] != "thigh_":   # 옆 원화는 팔을 똑바로 내린 자세라 그 자세로 견준다(몸에 묻히지 않게 바깥으로 비켜 세운다)
				var nx := k.get_bone_global_rest(k.find_bone(("lowerarm_" if w[0] == "upperarm_" else "hand_") + g[0])).origin - r.origin; upa = atan2(nx.x * float(g[1]), -nx.y) - 0.05 - (UPA if w[0] == "lowerarm_" else 0.0); R = Basis(Vector3(0, 0, 1), -upa * float(g[1])) * Basis(Vector3(1, 0, 0), float(w[2]))
				if w[0] == "upperarm_": UPA = upa; var cb := k.find_bone("clavicle_" + g[0]); k.set_bone_pose_position(cb, k.get_bone_rest(cb).origin + k.get_bone_global_rest(k.get_bone_parent(cb)).basis.inverse() * Vector3(0.14 * float(g[1]), 0, 0))
			var n := Transform3D(R * r.basis, r.origin); k.set_bone_pose_rotation(b, (pr.affine_inverse() * n).basis.get_rotation_quaternion())
	k.force_update_all_bone_transforms()
