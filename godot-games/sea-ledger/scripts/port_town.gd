extends RefCounted
## 필지에 서는 시설(관청·은행·육군·해군·병원·배움터 …)을 발전도 다섯 단계로 세운다. 몸통은 그 고장 집(port_arch), 알아볼 물건은 여기서 붙인다.
## 자리: data/port_plots.json 의 -2-번호, 이름: data/catalog/시설_단계.txt, 믿음 꼴: data/faith.json. 보이기만 하고 돈·저장·의뢰는 건드리지 않는다.
const Arch = preload("res://scripts/port_arch.gd")
const Land = preload("res://scripts/port_land.gd")
const Stall = preload("res://scripts/stall_row.gd")
const ASIA := ["korea", "japan", "china", "lingnan", "minnan", "annam"]
const FLAT := ["levant", "maghreb", "gulf", "swahili", "haveli", "yemen"]
const HOLY_NEAR := {"정교회": "orthodox", "유대 회당": "levant", "아르메니아 교회": "orthodox", "콥트 교회": "orthodox", "성 토마스 교회": "iberia", "조로아스터 불의 집": "gulf", "이슬람 모스크": "levant", "힌두 사원": "kerala", "가톨릭 예배당": "iberia", "자이나 사원": "haveli", "카리브 정령 믿음": "taino"}
static var _faith := {}


static func faith(pid: String) -> Dictionary:   # {name, shape, steps, …}
	if _faith.is_empty(): _faith = JSON.parse_string(FileAccess.get_file_as_string("res://data/faith.json"))
	return _faith.kinds[int(_faith.ports[pid])] if _faith.ports.has(pid) else {}


static func near_faith(pid: String) -> Array:
	faith(pid)
	return _faith.near.get(pid, [])


## 믿음마다 다른 예배 건물. 앞은 +z, 바닥 y=0
static func holy(shape: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	match shape:
		"orthodox":   # 둥근 북 위의 파란·금빛 돔과 종루
			var w := Arch.M("e9e0cc", 10)
			Arch.box(s, Vector3(-8, -12, -10), Vector3(8, 0.7, 11), Arch.M("8f8674", 5))
			Arch.box(s, Vector3(-7, 0.7, -9), Vector3(7, 10, 9), w)
			for x: float in [-4.6, 0.0, 4.6]: Arch.arch(s, x, 0.7, 2.4, 5.4 if x == 0.0 else 4.2, 9.05, Arch.M("4a3020", 8), Arch.M("cbb892", 5))
			Arch.box(s, Vector3(-7.4, 10, -9.4), Vector3(7.4, 10.6, 9.4), Arch.M("cbb892", 5))
			for q in [[0.0, 0.0, 3.1, 5.0], [-4.4, -5.4, 1.5, 3.0], [4.4, -5.4, 1.5, 3.0], [-4.4, 5.4, 1.5, 3.0], [4.4, 5.4, 1.5, 3.0]]:
				Arch.cyl(s, Vector3(q[0], 10.6, q[1]), q[2], q[2], q[3], w, 14)
				Arch.dome(s, Vector3(q[0], 10.6 + q[3], q[1]), q[2] * 1.12, q[2] * 1.5, Arch.M("3f6f8f" if q[2] < 3.0 else "d2a440", 4), 0.35)
				Arch.cyl(s, Vector3(q[0], 10.6 + q[3] + q[2] * 1.5, q[1]), 0.09, 0.06, 1.8, Arch.M("d2a440", 4), 5)
			Arch.box(s, Vector3(7.6, -10, 4.5), Vector3(12, 17, 9), w)
			for y: float in [7.0, 12.5]: Arch.arch(s, 9.8, y, 1.7, 3.2, 9.05, Arch.M("2a241e", 4), Arch.M("cbb892", 5))
			Arch.dome(s, Vector3(9.8, 17, 6.75), 2.2, 3.0, Arch.M("d2a440", 4), 0.2)
		"temple":   # 계단 신전: 단이 줄어드는 돌 산과 앞 계단, 꼭대기 집
			for i in 6:
				var r := 15.0 - i * 2.1
				Arch.box(s, Vector3(-r, -12.0 if i == 0 else i * 2.6, -r), Vector3(r, (i + 1) * 2.6, r), Arch.M("b8a98a" if i % 2 else "aa9a7a", 5))
			for i in 20: Arch.box(s, Vector3(-3.4, i * 0.78, 4.0), Vector3(3.4, (i + 1) * 0.78, 17.0 - i * 0.62), Arch.M("c4b596", 5))
			for x: float in [-4.2, 3.4]: Arch.box(s, Vector3(x, 0, 4.2), Vector3(x + 0.8, 15.8, 5.4), Arch.M("a3502f", 10))
			Arch.box(s, Vector3(-3.6, 15.6, -3.4), Vector3(3.6, 20.4, 2.6), Arch.M("a8452c", 10))
			Arch.box(s, Vector3(-1.0, 15.6, 2.6), Vector3(1.0, 18.8, 2.7), Arch.M("2a201a", 4))
			Arch.box(s, Vector3(-3.9, 20.4, -3.7), Vector3(3.9, 22.6, 2.9), Arch.M("d8c48c", 10))
		"longhouse":   # 둥근 지붕 긴 공동집과 새김 기둥
			for i in 9:
				var a := PI * i / 9.0
				var b := PI * (i + 1) / 9.0
				Arch.quad(s, Vector3(cos(b) * 5.2, 2.2 + sin(b) * 5.0, 9), Vector3(cos(b) * 5.2, 2.2 + sin(b) * 5.0, -13), Vector3(cos(a) * 5.2, 2.2 + sin(a) * 5.0, -13), Vector3(cos(a) * 5.2, 2.2 + sin(a) * 5.0, 9), Arch.M("7a6144", 6))
				Arch.tri(s, Vector3(0, 2.2, 9), Vector3(cos(b) * 5.2, 2.2 + sin(b) * 5.0, 9), Vector3(cos(a) * 5.2, 2.2 + sin(a) * 5.0, 9), Arch.M("8a6c4a", 8))
			for sd: float in [-1.0, 1.0]: Arch.box(s, Vector3(minf(sd * 4.9, sd * 5.2), -6, -13), Vector3(maxf(sd * 4.9, sd * 5.2), 2.3, 9), Arch.M("8a6c4a", 8))
			Arch.box(s, Vector3(-1.2, 0, 9), Vector3(1.2, 3.6, 9.12), Arch.M("2a201a", 4))
			for q in [[-7.4, 11.0], [7.4, 9.5]]:
				for k in 5: Arch.cyl(s, Vector3(q[0], k * 2.2 - (3.0 if k == 0 else 0.0), 11.5), 0.95 - k * 0.05, 0.85 - k * 0.05, 2.1 + (3.0 if k == 0 else 0.0), Arch.M(["8f3a24", "3f6a62", "c9a25a", "2f2a26", "8f3a24"][k], 4), 9)
				Arch.box(s, Vector3(q[0] - 2.2, 8.2, 11.2), Vector3(q[0] + 2.2, 8.9, 11.8), Arch.M("c9a25a", 4))
		"marae":   # 돌 깐 마당·층진 제단·새김 모임집
			Arch.box(s, Vector3(-12, -10, -4), Vector3(12, 0.6, 15), Arch.M("6f6a60", 5))
			for i in 3: Arch.box(s, Vector3(-9 + i * 2, 0.6 + i * 1.3, -14 + i * 1.2), Vector3(9 - i * 2, 1.9 + i * 1.3, -5 - i * 1.2), Arch.M("55524b", 5))
			Arch.box(s, Vector3(-9, -8, -14), Vector3(9, 0.6, -4), Arch.M("55524b", 5))
			for i in 7: Arch.box(s, Vector3(-9.6 + i * 3.1, 0.6, 12.6), Vector3(-8.8 + i * 3.1, 2.6 + (i % 3) * 0.7, 13.1), Arch.M("6b665c", 5))
			Arch.box(s, Vector3(-4, 0.6, -2), Vector3(4, 3.6, 7), Arch.M("7a4a30", 8))
			Arch.gable(s, 4.0, 4.6, 3.6, 4.6, 1.2, Arch.M("8a7444", 6), Arch.M("8f3a24", 8), false)
		"songline":   # 둥글게 놓은 돌 자리와 이야기 바위
			for i in 22:
				var a := TAU * i / 22.0
				Arch.cyl(s, Vector3(cos(a) * 11.0, -4.0, sin(a) * 9.0), 1.0, 0.55, 5.0 + (i % 3) * 0.5, Arch.M("9a5a3a", 5), 7)
			for q in [[-3.0, -4.0, 3.6, 6.5], [1.8, -5.0, 3.0, 4.8], [5.0, -3.4, 2.0, 3.0]]: Arch.dome(s, Vector3(q[0], -1.0, q[1]), q[2], q[3] + 1.0, Arch.M("a8623c", 5))
			Arch.cyl(s, Vector3(0, 0.0, 3), 1.3, 1.1, 0.35, Arch.M("3a2e26", 5), 10)
			for i in 6: Arch.beam(s, Vector3(cos(i) * 1.0, 0.1, 3 + sin(i) * 1.0), Vector3(0, 1.4, 3), 0.18, 0.18, Arch.M("6a4a30", 4))
		"shinto":     # 붉은 문·돌등·작은 신사
			Arch.box(s, Vector3(-7, -10, -8), Vector3(7, 0.7, 8), Arch.M("8b8778", 5))
			for x: float in [-3.6, 3.6]: Arch.cyl(s, Vector3(x, 0.7, 6.4), 0.42, 0.36, 7.6, Arch.M("b8402c", 4), 10)
			Arch.box(s, Vector3(-5.2, 8.1, 6.0), Vector3(5.2, 8.9, 6.8), Arch.M("b8402c", 4))
			Arch.box(s, Vector3(-5.8, 8.9, 5.8), Vector3(5.8, 9.4, 7.0), Arch.M("2d2a28", 4))
			Arch.box(s, Vector3(-4.4, 6.4, 6.2), Vector3(4.4, 6.95, 6.6), Arch.M("b8402c", 4))
			for x: float in [-5.8, 5.8]:
				Arch.cyl(s, Vector3(x, 0.7, 2.6), 0.4, 0.3, 1.7, Arch.M("8b8778", 5), 8)
				Arch.box(s, Vector3(x - 0.6, 2.4, 2.0), Vector3(x + 0.6, 3.2, 3.2), Arch.M("a8a290", 5))
				Arch.cyl(s, Vector3(x, 3.2, 2.6), 1.0, 0.15, 0.7, Arch.M("8b8778", 5), 6)
			Arch.box(s, Vector3(-3.4, 0.7, -6), Vector3(3.4, 5.0, -1), Arch.M("7a5236", 8))
			Arch.asia_roof(s, 3.4, 2.5, 5.0, 3.0, 1.4, 0.5, 1.2, 0.0, Arch.M("4c4f52", 7), Arch.M("33383a", 4), 0.4)
		_:
			return Arch.icon(shape)
	return s.commit()


## 선장이 세운 큰 건물 다섯(academy.gd BIG). 몸통은 고장 벽·지붕을 따르고, 알아볼 것은 저마다 다르다. 앞은 +z
static func great(id: String, arch: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asia := arch in ASIA
	var flat := arch in FLAT
	var wl: Array = Arch.WALLS.get(arch, ["d8c294", 10, "c2a071"])
	var wall := Arch.M(wl[0], wl[1])
	var tile := Arch.M(wl[2], 7 if asia else 1)
	var st := Arch.M("b3aa96", 5)
	var pale := Arch.M("ddd2ba", 5)
	var dark := Arch.M("4a3424", 4)
	var gold := Arch.M("c9983c", 4)
	var glass := Color(0.12, 0.17, 0.2, 0.4)
	var hall := func(x: float, z: float, h: float, at := Vector3.ZERO) -> void:   # 몸통과 그 고장 지붕
		Arch.box(s, at + Vector3(-x, 0.8, -z), at + Vector3(x, 0.8 + h, z), wall)
		var y := at.y + 0.8 + h
		if asia:
			Arch.cyl(s, at + Vector3(0, 0.8 + h, 0), 1.0, 1.0, 0.01, tile, 4)
			if at == Vector3.ZERO: Arch.asia_roof(s, x, z, y, z * 0.62, 1.5, 0.7, 1.4, 0.4, tile, Arch.M("33383a", 4), 0.4)
		elif flat:
			Arch.box(s, at + Vector3(-x - 0.3, 0.8 + h, -z - 0.3), at + Vector3(x + 0.3, 1.3 + h, z + 0.3), wall.darkened(0.1))
			for i in int(x * 2.0 / 1.6): Arch.box(s, at + Vector3(-x + i * 1.6, 1.3 + h, z - 0.3), at + Vector3(-x + 0.8 + i * 1.6, 2.1 + h, z + 0.3), wall)
		elif at == Vector3.ZERO: Arch.hipped(s, x, z, y, z * 0.55, 0.8, tile)
	Arch.box(s, Vector3(-12.5, -16, -9.5), Vector3(12.5, 0.8, 11.0), st)
	for i in 4: Arch.box(s, Vector3(-3.4, -1.0, 11.0), Vector3(3.4, 0.8 - i * 0.2, 11.5 + i * 0.5), st)
	var wins := func(n: int, x: float, y: float, w: float, h: float, z: float) -> void:
		for i in n: Arch.win(s, lerpf(-x, x, i / maxf(1.0, n - 1.0)), y, w, h, z, pale if not asia else dark, glass)
	match id:
		"museum":   # 기둥 늘어선 앞채와 가운데 돔(동아시아는 두 층 누각)
			hall.call(11.0, 7.0, 7.0)
			wins.call(6, 9.4, 3.0, 1.3, 2.6, 7.02)
			for x: float in [-4.6, -2.75, -0.92, 0.92, 2.75, 4.6]: Arch.cyl(s, Vector3(x, 0.8, 9.4), 0.44, 0.36, 6.6, pale if not asia else Arch.M("8a3428", 4), 12)
			Arch.box(s, Vector3(-5.4, 7.4, 7.0), Vector3(5.4, 8.2, 10.0), pale if not asia else dark)
			if not asia and not flat: Arch.gable(s, 5.4, 1.7, 8.2, 2.0, 0.3, tile, pale, false)
			if asia:
				Arch.box(s, Vector3(-5.0, 9.6, -3.4), Vector3(5.0, 14.0, 3.4), wall)
				Arch.asia_roof(s, 5.0, 3.4, 14.0, 2.6, 1.3, 0.7, 1.2, 0.4, tile, Arch.M("33383a", 4), 0.4)
			else:
				Arch.cyl(s, Vector3(0, 8.4, -0.5), 3.7, 3.7, 4.4, pale, 20)
				Arch.dome(s, Vector3(0, 12.8, -0.5), 3.9, 3.6, Arch.M("6f8f80", 4))
				Arch.cyl(s, Vector3(0, 16.3, -0.5), 0.5, 0.4, 1.2, pale, 8)
			Arch.arch(s, 0, 0.8, 2.2, 4.6, 7.05, dark, pale)
			for x: float in [-9.0, 9.0]:   # 받침 위 지구본
				Arch.box(s, Vector3(x - 0.8, 0.8, 8.6), Vector3(x + 0.8, 2.2, 10.2), st)
				Arch.cyl(s, Vector3(x, 2.2, 9.4), 0.4, 0.9, 0.8, gold, 10)
				Arch.dome(s, Vector3(x, 3.0, 9.4), 1.0, 1.0, Arch.M("4f7f9a", 4))
		"observatory":   # 갈라진 돔과 긴 관측통, 지붕 위 혼천의
			hall.call(10.0, 5.6, 5.0)
			wins.call(5, 8.4, 2.4, 1.1, 2.2, 5.62)
			Arch.cyl(s, Vector3(0, 0.8, 0), 4.9, 4.5, 13.0, wall, 22)
			Arch.cyl(s, Vector3(0, 13.8, 0), 5.1, 5.1, 0.7, pale, 22)
			for sd: float in [0.0, PI]:   # 두 쪽 난 돔
				for k in 8:
					for j in 9:
						var a0 := sd + PI * 0.06 + PI * 0.88 * j / 9.0 - PI * 0.5
						var a1 := sd + PI * 0.06 + PI * 0.88 * (j + 1) / 9.0 - PI * 0.5
						var e0 := PI * 0.5 * k / 8.0
						var e1 := PI * 0.5 * (k + 1) / 8.0
						var pt := func(a: float, e: float) -> Vector3: return Vector3(cos(a) * cos(e) * 4.8, 14.5 + sin(e) * 4.6, sin(a) * cos(e) * 4.8)
						Arch.quad(s, pt.call(a1, e1), pt.call(a0, e1), pt.call(a0, e0), pt.call(a1, e0), Arch.M("5f8478", 4))
						Arch.quad(s, pt.call(a0, e1), pt.call(a1, e1), pt.call(a1, e0), pt.call(a0, e0), Arch.M("3a4a44", 4))
			Arch.beam(s, Vector3(0, 14.6, -1.0), Vector3(0, 20.6, 4.2), 0.7, 0.7, Arch.M("b08a3c", 4))
			for q in [Vector3(-8.0, 0.8, 8.4), Vector3(8.0, 0.8, 8.4)]:
				Arch.cyl(s, q, 0.8, 0.5, 1.3, st, 10)
				for k in 3:
					var r := Basis(Vector3(0.5, 1, 0.2).normalized(), k * PI / 3.0)
					for i in 14: Arch.beam(s, q + Vector3(0, 2.9, 0) + r * Vector3(cos(TAU * i / 14.0), sin(TAU * i / 14.0), 0) * 1.5, q + Vector3(0, 2.9, 0) + r * Vector3(cos(TAU * (i + 1) / 14.0), sin(TAU * (i + 1) / 14.0), 0) * 1.5, 0.13, 0.13, gold)
			Arch.arch(s, 0, 0.8, 1.9, 4.0, 5.0, dark, pale)
		"laboratory":   # 굴뚝 셋, 큰 유리창, 구리 증류기
			hall.call(10.5, 6.4, 6.2)
			wins.call(4, 8.0, 2.4, 2.6, 3.4, 6.42)
			for i in 3:
				var x := -7.0 + i * 7.0
				Arch.box(s, Vector3(x - 0.9, 5, -5.0), Vector3(x + 0.9, 13.5 + (i % 2) * 1.6, -3.2), Arch.M("8f4a34", 9))
				Arch.box(s, Vector3(x - 1.1, 13.5 + (i % 2) * 1.6, -5.2), Vector3(x + 1.1, 14.1 + (i % 2) * 1.6, -3.0), Arch.M("6f3a2a", 9))
			for x: float in [-9.4, 6.6]:
				Arch.box(s, Vector3(x, 0.8, 8.0), Vector3(x + 2.8, 1.7, 10.4), Arch.M("8f4a34", 9))
				Arch.cyl(s, Vector3(x + 1.4, 1.7, 9.2), 1.0, 1.05, 1.1, Arch.M("b8683c", 4), 14)
				Arch.dome(s, Vector3(x + 1.4, 2.8, 9.2), 1.05, 1.1, Arch.M("b8683c", 4), 0.2)
				Arch.beam(s, Vector3(x + 1.4, 3.8, 9.2), Vector3(x + 3.4, 2.4, 9.6), 0.24, 0.24, Arch.M("b8683c", 4))
				Arch.cyl(s, Vector3(x + 3.5, 0.8, 9.6), 0.4, 0.45, 1.4, Arch.M("7a5636", 8), 10)
			Arch.arch(s, 0, 0.8, 2.0, 4.0, 6.45, dark, pale)
		"gallery":   # 아케이드 회랑과 하늘창, 조각상
			hall.call(11.0, 6.0, 6.6)
			for i in 7:
				var x := -9.0 + i * 3.0
				Arch.arch(s, x, 0.8, 2.1, 4.6, 6.05, dark if i != 3 else Arch.M("6a4a30", 8), pale, arch in ["levant", "maghreb", "gulf", "swahili", "haveli"])
				Arch.cyl(s, Vector3(x + 1.5, 0.8, 6.9), 0.26, 0.22, 4.6, pale, 10)
			Arch.box(s, Vector3(-11.0, 5.5, 6.0), Vector3(11.0, 6.1, 7.5), pale)
			if not asia:
				Arch.box(s, Vector3(-6.0, 8.6, -1.9), Vector3(6.0, 11.4, 1.9), pale)
				wins.call(6, 5.0, 9.2, 1.2, 1.6, 1.92)
				Arch.gable(s, 6.0, 1.9, 11.4, 1.2, 0.3, tile, pale)
			for i in 4:
				var x := -9.0 + i * 6.0
				Arch.box(s, Vector3(x - 0.7, 0.8, 9.0), Vector3(x + 0.7, 2.3, 10.4), st)
				Arch.cyl(s, Vector3(x, 2.3, 9.7), 0.55, 0.30, 2.2, Arch.M("e4dfd2", 5), 10)
				Arch.dome(s, Vector3(x, 4.5, 9.7), 0.34, 0.62, Arch.M("e4dfd2", 5))
				Arch.beam(s, Vector3(x, 3.9, 9.7), Vector3(x + 0.9 * (1 if i % 2 else -1), 4.7, 9.9), 0.2, 0.2, Arch.M("e4dfd2", 5))
		"hall":   # 두 날개와 높은 종탑
			hall.call(11.6, 6.0, 8.6)
			for y: float in [2.4, 6.0]: wins.call(7, 10.2, y, 1.1, 1.9, 6.02)
			for x: float in [-11.0, 11.0]:
				Arch.box(s, Vector3(x - 2.2, 0.8, -4.0), Vector3(x + 2.2, 11.4, 8.6), wall)
				for y: float in [2.4, 6.0, 9.0]: Arch.win(s, x, y, 1.4, 1.7, 8.62, pale if not asia else dark, glass)
				if asia: Arch.cyl(s, Vector3(x, 11.4, 2.3), 6.6, 0.3, 3.0, tile, 4)
				else: Arch.box(s, Vector3(x - 2.6, 11.4, -4.4), Vector3(x + 2.6, 12.0, 9.0), pale)
			_tower(s, Vector3(0, 0, 4.6), 20.0, 2.6, wall, tile, asia)
			if not asia:
				for a in 28:   # 시계판
					Arch.beam(s, Vector3(cos(TAU * a / 28.0) * 1.3, 14.4 + sin(TAU * a / 28.0) * 1.3, 7.26), Vector3(cos(TAU * (a + 1) / 28.0) * 1.3, 14.4 + sin(TAU * (a + 1) / 28.0) * 1.3, 7.26), 0.2, 0.2, gold)
				Arch.beam(s, Vector3(0, 14.4, 7.3), Vector3(0, 15.4, 7.3), 0.14, 0.14, dark)
				Arch.beam(s, Vector3(0, 14.4, 7.3), Vector3(0.7, 14.1, 7.3), 0.14, 0.14, dark)
			Arch.arch(s, 0, 0.8, 2.4, 5.0, 7.25, dark, pale)
			for x: float in [-7.0, 7.0]: _flag(s, Vector3(x, 0.8, 9.6), 9.0, "2f5a86" if x < 0 else "b03a2c", 2.6)
	return s.commit()


## 큰 건물이 서는 자리(부두 가운데 기준 x, 뒤로 깊이)
const GREAT := {"museum": Vector2(-46, 30), "gallery": Vector2(46, 30), "observatory": Vector2(-84, 58), "laboratory": Vector2(84, 52), "hall": Vector2(4, 60)}


static func _flag(s: SurfaceTool, at: Vector3, h: float, col: String, w := 3.4) -> void:
	Arch.cyl(s, at, 0.16, 0.10, h, Arch.M("6a4a30", 4), 6)
	var c := Arch.M(col, 3)
	for i in 4:   # 바람에 휘는 천
		var x0 := at.x + w * i / 4.0
		var x1 := at.x + w * (i + 1) / 4.0
		var z0 := at.z + sin(i * 1.4) * 0.28
		var z1 := at.z + sin((i + 1) * 1.4) * 0.28
		var y0 := at.y + h - 0.2 - i * 0.10
		var a := Vector3(x0, y0, z0)
		var b := Vector3(x1, y0 - 0.10, z1)
		var d := Vector3(0, -1.9, 0)
		Arch.quad(s, a, b, b + d, a + d, c)
		Arch.quad(s, b, a, a + d, b + d, c.darkened(0.1))


static func _tent(s: SurfaceTool, at: Vector3, col: String, k := 1.0) -> void:
	var c := Arch.M(col, 3)
	var a := at + Vector3(0, 2.9, 1.9) * k
	var b := at + Vector3(0, 2.9, -1.9) * k
	for sd: float in [-1.0, 1.0]:
		var p := at + Vector3(sd * 2.0, 0, 2.2) * k
		var q := at + Vector3(sd * 2.0, 0, -2.2) * k
		Arch.quad(s, a, b, q, p, c)
		Arch.quad(s, b, a, p, q, c.darkened(0.2))
	Arch.tri(s, b, at + Vector3(-2.0, 0, -2.2) * k, at + Vector3(2.0, 0, -2.2) * k, c.darkened(0.1))
	Arch.tri(s, b, at + Vector3(2.0, 0, -2.2) * k, at + Vector3(-2.0, 0, -2.2) * k, c.darkened(0.1))


static func _tower(s: SurfaceTool, at: Vector3, h: float, w: float, wall: Color, tile: Color, asia: bool) -> void:
	if asia:   # 기둥 위 누각: 낮고 넓은 지붕
		h *= 0.66
		Arch.box(s, at + Vector3(-w, -8, -w), at + Vector3(w, h * 0.62, w), Arch.M("8b8676", 5))
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]: Arch.cyl(s, at + Vector3(x * w * 0.85, h * 0.62, z * w * 0.85), 0.24, 0.24, h * 0.38, Arch.M("7a3a2a", 4), 7)
		Arch.box(s, at + Vector3(-w * 1.15, h * 0.62, -w * 1.15), at + Vector3(w * 1.15, h * 0.62 + 0.25, w * 1.15), Arch.M("6b4a30", 8))
		Arch.cyl(s, at + Vector3(0, h, 0), w * 2.3, w * 0.9, w * 0.55, tile, 4)
		Arch.cyl(s, at + Vector3(0, h + w * 0.55, 0), w * 0.9, 0.12, w * 0.6, tile, 4)
		return
	Arch.box(s, at + Vector3(-w, -8, -w), at + Vector3(w, h, w), wall)
	for y: float in [h * 0.55, h * 0.82]: Arch.box(s, at + Vector3(-w * 0.35, y, w), at + Vector3(w * 0.35, y + h * 0.10, w + 0.08), Arch.M("231e1a", 4))
	Arch.box(s, at + Vector3(-w - 0.3, h, -w - 0.3), at + Vector3(w + 0.3, h + 0.5, w + 0.3), wall.darkened(0.12))
	Arch.cyl(s, at + Vector3(0, h + 0.5, 0), w * 1.55, 0.12, w * (1.5 if asia else 2.4), tile, 4 if not asia else 6)


## 시설을 알아보게 하는 물건들. 집 정면(z≈6.5) 앞마당과 지붕 옆에 놓인다. 단계가 오를수록 많아지고 커진다
static func mark(f: String, lv: int, arch: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var asia := arch in ASIA
	var wl: Array = Arch.WALLS.get(arch, ["d8c294", 10, "c2a071"])
	var wall := Arch.M(wl[0], wl[1])
	var tile := Arch.M(wl[2], 7 if asia else 1)
	var st := Arch.M("a89f8c", 5)
	var wood := Arch.M("7a5636", 8)
	var dark := Arch.M("4a3424", 4)
	var iron := Arch.M("34363a", 4)
	var gold := Arch.M("c9983c", 4)
	var post := func(x: float, z: float, h: float, r := 0.16) -> void: Arch.cyl(s, Vector3(x, 0, z), r, r * 0.8, h, dark, 6)
	match f:
		"나라 관청":
			for i in 2 + lv / 2: Arch.box(s, Vector3(-4.0 + i * 0.5, -3, 6.0), Vector3(4.0 - i * 0.5, 0.35 * (i + 1), 9.6 - i * 0.7), st)
			for i in 1 + lv / 2: _flag(s, Vector3(-6.0 + i * 5.6, 0, 8.8), 9.5 + lv, ["b03a2c", "2f5a86", "c9983c"][i % 3])
			Arch.box(s, Vector3(4.4, 1.2, 8.6), Vector3(7.2, 3.2, 8.8), wood)   # 공고판
			post.call(4.6, 8.7, 3.6); post.call(7.0, 8.7, 3.6)
			Arch.box(s, Vector3(4.8, 1.5, 8.8), Vector3(5.8, 2.9, 8.86), Arch.M("efe4c6", 3))
			if lv >= 3:
				for x: float in [-4.2, -1.5, 1.5, 4.2]: Arch.cyl(s, Vector3(x, 0.7, 7.4), 0.42, 0.34, 6.0, Arch.M("d8cdb4", 5) if not asia else Arch.M("a0402c", 4), 10)
				Arch.box(s, Vector3(-5.0, 6.6, 6.0), Vector3(5.0, 7.4, 8.1), Arch.M("cdbf9f", 5) if not asia else wood)
			if lv >= 4: _tower(s, Vector3(0, 0, -1), 16.0 + lv, 2.3, wall, tile, asia)
		"돈과 은행":
			var n := 1 if lv < 4 else 2
			for i in n:   # 저울 간판
				var x := -3.4 + i * 6.8
				Arch.cyl(s, Vector3(x, 0, 9.0), 0.2, 0.15, 5.2, iron, 6)
				Arch.box(s, Vector3(x - 1.9, 4.9, 8.9), Vector3(x + 1.9, 5.1, 9.1), gold)
				for sd: float in [-1.7, 1.7]:
					Arch.beam(s, Vector3(x + sd, 4.9, 9), Vector3(x + sd, 3.5, 9), 0.05, 0.05, gold)
					Arch.cyl(s, Vector3(x + sd, 3.3, 9), 0.35, 0.75, 0.25, gold, 10)
			for i in lv: Arch.box(s, Vector3(3.2 + (i % 2) * 1.3, (i / 2) * 0.75, 7.6), Vector3(4.3 + (i % 2) * 1.3, 0.7 + (i / 2) * 0.75, 8.5), Arch.M("6b4428", 8))   # 쇠테 궤짝
			if lv >= 3:
				for x: float in [-4.6, -2.3, 2.3, 4.6]: Arch.cyl(s, Vector3(x, 0, 7.2), 0.45, 0.38, 6.6, Arch.M("ddd2ba", 5), 12)
				Arch.box(s, Vector3(-5.4, 6.6, 6.0), Vector3(5.4, 7.3, 8.0), Arch.M("ddd2ba", 5))
			if lv >= 4: Arch.tri(s, Vector3(0, 10.0, 8.0), Vector3(5.4, 7.3, 8.0), Vector3(-5.4, 7.3, 8.0), Arch.M("cfc3a8", 5))
		"세관과 항만청":
			for x: float in [-5.0, 1.0]: Arch.beam(s, Vector3(x, 0, 9.4), Vector3(-2.0, 5.4, 9.4), 0.28, 0.28, dark)   # 큰 저울
			Arch.beam(s, Vector3(-4.8, 5.2, 9.4), Vector3(0.8, 5.2, 9.4), 0.24, 0.24, iron)
			for x: float in [-4.6, 0.6]:
				Arch.beam(s, Vector3(x, 5.1, 9.4), Vector3(x, 2.0, 9.4), 0.06, 0.06, iron)
				Arch.box(s, Vector3(x - 1.0, 1.7, 8.5), Vector3(x + 1.0, 1.95, 10.3), wood)
			for i in 2 + lv: Arch.box(s, Vector3(3.0 + (i % 3) * 1.25, (i / 3) * 1.1, 8.4), Vector3(4.15 + (i % 3) * 1.25, 1.05 + (i / 3) * 1.1, 9.5), Arch.M("a07a4c", 8))
			if lv >= 3:   # 신호대
				Arch.cyl(s, Vector3(7.4, 0, 2), 0.3, 0.16, 15.0 + lv, dark, 7)
				Arch.box(s, Vector3(5.0, 12.5, 1.9), Vector3(9.8, 12.75, 2.1), dark)
				_flag(s, Vector3(7.4, 9.5, 2.2), 6.5 + lv, "2f5a86")
		"법과 치안":
			for x: float in [-1.6, 1.6]: Arch.box(s, Vector3(x - 0.2 - 4.4, 0, 8.4), Vector3(x + 0.2 - 4.4, 5.6, 8.8), dark)   # 종
			Arch.box(s, Vector3(-6.6, 5.6, 8.3), Vector3(-2.2, 6.0, 8.9), dark)
			Arch.cyl(s, Vector3(-4.4, 3.6, 8.6), 1.0, 0.45, 1.6, gold, 12)
			for i in 3 + lv: Arch.cyl(s, Vector3(1.0 + (i % 4) * 0.95, (i / 4) * 0.8, 8.2), 0.28, 0.38, 0.75, Arch.M("8a6238", 8), 9)   # 물통
			for x: float in [5.4, 6.3]: Arch.beam(s, Vector3(x, 0, 8.4), Vector3(x, 8.2, 6.6), 0.13, 0.13, dark)   # 사다리
			for i in 9: Arch.box(s, Vector3(5.4, 0.7 + i * 0.85, 8.2 - i * 0.18), Vector3(6.3, 0.8 + i * 0.85, 8.3 - i * 0.18), dark)
			if lv >= 3: _tower(s, Vector3(5.6, 0, -2), 13.0 + lv, 1.6, wall, tile, asia)
		"지키는 곳":   # 나무 망루(높은 단계는 돌 보루가 따로 선다)
			for x: float in [-2.2, 2.2]:
				for z: float in [-2.2, 2.2]: Arch.beam(s, Vector3(x * 1.35, -4, z * 1.35), Vector3(x, 9.5, z), 0.34, 0.34, dark)
			for y: float in [2.6, 6.0]:
				for z: float in [-2.6, 2.6]: Arch.beam(s, Vector3(-2.6, y - 1.2, z), Vector3(2.6, y + 1.6, z), 0.18, 0.18, dark)
			Arch.box(s, Vector3(-2.9, 9.2, -2.9), Vector3(2.9, 9.6, 2.9), wood)
			for z: float in [-2.9, 2.7]: Arch.box(s, Vector3(-2.9, 9.6, z), Vector3(2.9, 10.7, z + 0.2), wood)
			for x: float in [-2.9, 2.7]: Arch.box(s, Vector3(x, 9.6, -2.9), Vector3(x + 0.2, 10.7, 2.9), wood)
			for x: float in [-2.6, 2.6]: Arch.cyl(s, Vector3(x, 9.6, 2.6), 0.13, 0.13, 3.2, dark, 5); Arch.cyl(s, Vector3(x, 9.6, -2.6), 0.13, 0.13, 3.2, dark, 5)
			Arch.cyl(s, Vector3(0, 12.8, 0), 4.4, 0.1, 2.4, tile, 4)
			_flag(s, Vector3(0, 14.8, 0), 4.2, "b03a2c", 2.8)
		"육군":
			Arch.box(s, Vector3(-6.4, 1.9, 8.2), Vector3(-1.6, 2.1, 8.5), dark)   # 창 꽂이
			post.call(-6.4, 8.4, 2.3); post.call(-1.6, 8.4, 2.3)
			for i in 5 + lv: Arch.beam(s, Vector3(-6.1 + i * 0.45, 0, 8.9), Vector3(-6.1 + i * 0.45, 5.6, 8.0), 0.09, 0.09, Arch.M("9a7448", 4))
			for i in 1 + lv / 2: _tent(s, Vector3(1.4 + i * 4.4 - (lv / 2) * 1.6, 0, 10.6), ["d8cba8", "b8a27a", "cbb992"][i % 3])
			for i in 2: Arch.cyl(s, Vector3(-4.6 + i * 2.2, 1.0, 11.6), 0.9, 0.9, 0.22, Arch.M("d2b678", 6), 12); post.call(-4.6 + i * 2.2, 11.5, 1.9)
			_flag(s, Vector3(6.4, 0, 8.0), 9.0 + lv * 1.2, "a5301f", 3.8)
			if lv >= 4:   # 대포 두 문
				for x: float in [-1.8, 1.0]:
					Arch.beam(s, Vector3(x, 1.0, 12.4), Vector3(x, 1.5, 15.2), 0.55, 0.55, iron)
					for sd: float in [-0.6, 0.6]: Arch.cyl(s, Vector3(x + sd - 0.07, 0.6, 13.0), 0.6, 0.6, 0.14, dark, 10)
		"해군":
			Arch.cyl(s, Vector3(-5.2, 0, 8.6), 0.42, 0.2, 15.0 + lv, dark, 8)   # 돛대와 걷은 돛
			for y: float in [8.0, 12.0]:
				Arch.box(s, Vector3(-9.0, y, 8.45), Vector3(-1.4, y + 0.25, 8.75), dark)
				Arch.box(s, Vector3(-8.6, y - 0.75, 8.35), Vector3(-1.8, y, 8.95), Arch.M("e6dcc2", 3))
			_flag(s, Vector3(-5.2, 13.0, 8.7), 4.5 + lv, "2c5080", 3.6)
			Arch.beam(s, Vector3(1.0, 0.2, 9.4), Vector3(1.0, 4.4, 9.0), 0.3, 0.3, iron)   # 닻
			Arch.beam(s, Vector3(-0.2, 3.9, 9.05), Vector3(2.2, 3.9, 9.05), 0.24, 0.24, dark)
			for sd: float in [-1.0, 1.0]: Arch.beam(s, Vector3(1.0, 0.3, 9.4), Vector3(1.0 + sd * 1.6, 1.5, 9.3), 0.3, 0.26, iron)
			for i in 4 + lv: Arch.beam(s, Vector3(4.0 + i * 0.34, 0, 8.9), Vector3(4.0 + i * 0.34, 6.4, 7.2), 0.14, 0.08, Arch.M("b08a5a", 4))   # 노
			if lv >= 3:
				for i in 10: Arch.dome(s, Vector3(3.4 + (i % 4) * 0.6 + (0.3 if i > 5 else 0.0), 0.45 if i > 5 else 0.0, 10.4), 0.3, 0.5, iron)
		"병원과 돌봄":
			for i in 1 + lv / 2:   # 약초 이랑
				Arch.box(s, Vector3(-6.0, 0, 8.0 + i * 1.7), Vector3(-0.6, 0.35, 9.1 + i * 1.7), Arch.M("5a4028", 5))
				for k in 6: Arch.dome(s, Vector3(-5.5 + k * 0.9, 0.3, 8.55 + i * 1.7), 0.42, 0.75, Arch.M(["6f9a4a", "8aa85a", "7c6fa0"][(i + k) % 3], 6))
			post.call(1.4, 9.0, 3.4); post.call(6.4, 9.0, 3.4)   # 하얀 천 말림
			Arch.box(s, Vector3(1.4, 3.2, 8.97), Vector3(6.4, 3.26, 9.03), dark)
			for i in 3: Arch.box(s, Vector3(1.7 + i * 1.6, 1.3, 8.98), Vector3(3.0 + i * 1.6, 3.2, 9.02), Arch.M("f0ead8", 3))
			if lv >= 3:
				for x: float in [-5.2, -2.6, 0.0, 2.6, 5.2]: Arch.cyl(s, Vector3(x, 0, 7.3), 0.24, 0.2, 3.6, Arch.M("d8cdb4", 5), 8)
				Arch.box(s, Vector3(-5.8, 3.6, 6.0), Vector3(5.8, 3.95, 7.8), tile)
			if lv >= 4: Arch.box(s, Vector3(6.4, -6, -5.5), Vector3(12.0, 6.6, 4.5), wall); Arch.box(s, Vector3(6.1, 6.6, -5.9), Vector3(12.3, 7.4, 4.9), tile)
		"배움터":
			for i in 2:   # 마당 긴 걸상
				Arch.box(s, Vector3(-5.0, 0.7, 8.6 + i * 1.5), Vector3(-0.6, 0.85, 9.2 + i * 1.5), wood)
				for x: float in [-4.7, -1.1]: Arch.box(s, Vector3(x, 0, 8.7 + i * 1.5), Vector3(x + 0.2, 0.7, 9.1 + i * 1.5), dark)
			post.call(3.2, 8.8, 4.4)   # 책 간판
			for sd: float in [-1.0, 1.0]: Arch.quad(s, Vector3(3.2, 4.3, 9.0), Vector3(3.2 + sd * 1.5, 4.6, 8.7), Vector3(3.2 + sd * 1.5, 2.9, 8.7), Vector3(3.2, 2.6, 9.0), Arch.M("efe4c6", 3)); Arch.quad(s, Vector3(3.2 + sd * 1.5, 4.6, 8.7), Vector3(3.2, 4.3, 9.0), Vector3(3.2, 2.6, 9.0), Vector3(3.2 + sd * 1.5, 2.9, 8.7), Arch.M("efe4c6", 3))
			if lv >= 3:   # 별 보는 고리
				Arch.cyl(s, Vector3(6.2, 0, 9.4), 0.7, 0.45, 1.6, st, 10)
				for k in 3:
					for i in 14:
						var a := TAU * i / 14.0
						var b := TAU * (i + 1) / 14.0
						var r := Basis(Vector3(0.4, 1, 0.2).normalized(), k * PI / 3.0)
						Arch.beam(s, Vector3(6.2, 3.2, 9.4) + r * Vector3(cos(a), sin(a), 0) * 1.5, Vector3(6.2, 3.2, 9.4) + r * Vector3(cos(b), sin(b), 0) * 1.5, 0.12, 0.12, gold)
			if lv >= 4:
				_tower(s, Vector3(-4.6, 0, -2), 15.0, 2.0, wall, tile, asia)
				if lv >= 5: Arch.dome(s, Vector3(4.0, 11.0, -1), 3.0, 3.0, Arch.M("7d8f86", 4)); Arch.cyl(s, Vector3(4.0, 0, -1), 3.1, 3.0, 11.0, wall, 14)
		"우편과 소식":
			post.call(-4.0, 8.8, 4.6)
			Arch.box(s, Vector3(-4.0, 3.4, 8.7), Vector3(-1.4, 4.6, 8.85), Arch.M("c9a23c", 4))
			for q in [[1.0, 2.6], [4.4, 2.6]]: Arch.box(s, Vector3(q[0], 1.0, 8.6), Vector3(q[0] + 3.2, 1.15, 8.75), dark); post.call(q[0], 8.7, 1.5)   # 말 매는 난간
			Arch.cyl(s, Vector3(6.6, 0, 9.6), 0.2, 0.2, 5.0, dark, 6)   # 비둘기 집
			Arch.box(s, Vector3(5.5, 5.0, 8.5), Vector3(7.7, 6.8, 10.7), Arch.M("e6dcc2", 8)); Arch.cyl(s, Vector3(6.6, 6.8, 9.6), 1.9, 0.1, 1.3, tile, 4)
			for x: float in [5.9, 6.9]: Arch.box(s, Vector3(x, 5.7, 10.7), Vector3(x + 0.45, 6.2, 10.75), Arch.M("231e1a", 4))
		"공연과 놀이마당":
			Arch.box(s, Vector3(-5.4, 0, 8.0), Vector3(5.4, 1.3, 12.0), wood)
			for x: float in [-5.0, 5.0]: Arch.cyl(s, Vector3(x, 1.3, 11.6), 0.16, 0.14, 4.6, dark, 6); Arch.cyl(s, Vector3(x, 1.3, 8.3), 0.16, 0.14, 5.4, dark, 6)
			for i in 8:   # 줄무늬 천막
				var x0 := -5.6 + i * 1.4
				var c := Arch.M("b03a2c" if i % 2 else "ecdcb4", 3)
				Arch.quad(s, Vector3(x0, 6.8, 8.0), Vector3(x0 + 1.4, 6.8, 8.0), Vector3(x0 + 1.4, 5.8, 12.4), Vector3(x0, 5.8, 12.4), c)
				Arch.quad(s, Vector3(x0, 5.8, 12.4), Vector3(x0 + 1.4, 5.8, 12.4), Vector3(x0 + 1.4, 6.8, 8.0), Vector3(x0, 6.8, 8.0), c.darkened(0.2))
				Arch.quad(s, Vector3(x0, 5.8, 12.4), Vector3(x0 + 1.4, 5.8, 12.4), Vector3(x0 + 1.4, 5.1, 12.45), Vector3(x0, 5.1, 12.45), c)
			for i in lv: Arch.box(s, Vector3(-4.4, 0.5, 13.6 + i * 1.3), Vector3(4.4, 0.65, 14.1 + i * 1.3), wood)
			if lv >= 4: for x: float in [-6.6, 6.6]: _flag(s, Vector3(x, 0, 8.0), 10.0, "7a4a9a" if x < 0 else "c9983c", 2.6)
		"그림과 조각":
			for i in 1 + lv / 2:   # 받침 위 석상
				var x := -5.2 + i * 2.8
				Arch.box(s, Vector3(x - 0.7, 0, 8.2), Vector3(x + 0.7, 1.4, 9.6), st)
				Arch.cyl(s, Vector3(x, 1.4, 8.9), 0.5, 0.3, 2.3, Arch.M("ddd8cc", 5), 9); Arch.dome(s, Vector3(x, 3.7, 8.9), 0.32, 0.6, Arch.M("ddd8cc", 5))
			for i in 2:   # 이젤
				var x := 2.6 + i * 2.6
				for q: float in [-0.7, 0.7]: Arch.beam(s, Vector3(x + q, 0, 9.4), Vector3(x, 3.4, 8.8), 0.1, 0.1, dark)
				Arch.box(s, Vector3(x - 0.95, 1.2, 9.2), Vector3(x + 0.95, 2.8, 9.3), Arch.M("efe4c6", 3)); Arch.box(s, Vector3(x - 0.7, 1.4, 9.3), Vector3(x + 0.7, 2.3, 9.33), Arch.M(["4f7f9a", "b0603a"][i], 3))
		"박물과 책":
			for x: float in [-4.4, 4.4]:
				Arch.box(s, Vector3(x - 0.9, 0, 8.0), Vector3(x + 0.9, 1.5, 9.8), st)
				Arch.dome(s, Vector3(x, 2.3, 8.9), 0.95, 0.95, Arch.M("4f7f9a" if x < 0 else "b08a5a", 4)); Arch.cyl(s, Vector3(x, 1.5, 8.9), 0.4, 0.95, 0.8, gold, 10)
			for i in 2 + lv / 2: Arch.box(s, Vector3(-3.0 + i * 0.3, -2, 6.2), Vector3(3.0 - i * 0.3, 0.3 * (i + 1), 9.0 - i * 0.6), st)
			if lv >= 3:
				for x: float in [-3.4, -1.2, 1.2, 3.4]: Arch.cyl(s, Vector3(x, 0.6, 7.3), 0.36, 0.3, 6.4, Arch.M("ddd2ba", 5), 10)
				Arch.box(s, Vector3(-4.2, 7.0, 6.0), Vector3(4.2, 7.7, 8.0), Arch.M("ddd2ba", 5))
			if lv >= 5: Arch.cyl(s, Vector3(0, 8, -1), 3.0, 3.0, 3.4, wall, 14); Arch.dome(s, Vector3(0, 11.4, -1), 3.2, 3.0, Arch.M("6f8f80", 4))
		"공방":
			Arch.box(s, Vector3(5.0, -4, -3.0), Vector3(7.0, 11.5 + lv, -1.0), Arch.M("8f4a34", 9))   # 큰 굴뚝
			Arch.box(s, Vector3(4.8, 11.5 + lv, -3.2), Vector3(7.2, 12.1 + lv, -0.8), Arch.M("6f3a2a", 9))
			for x: float in [-5.4, 3.0]: post.call(x, 10.2, 3.4)
			Arch.quad(s, Vector3(-5.8, 4.6, 6.2), Vector3(3.4, 4.6, 6.2), Vector3(3.4, 3.4, 10.6), Vector3(-5.8, 3.4, 10.6), Arch.M("b08a5a", 3))
			Arch.quad(s, Vector3(-5.8, 3.4, 10.6), Vector3(3.4, 3.4, 10.6), Vector3(3.4, 4.6, 6.2), Vector3(-5.8, 4.6, 6.2), Arch.M("8a6a44", 3))
			Arch.box(s, Vector3(-4.6, 0, 8.0), Vector3(-1.0, 1.2, 9.4), wood)
			for i in 6: Arch.cyl(s, Vector3(1.2 + (i % 3) * 0.75 + (0.37 if i > 2 else 0.0), 0, 8.8), 0.34, 0.34, 1.1 if i > 2 else 0.8, Arch.M("8a6238", 4), 7)
		"먹고 자는 곳":
			for i in 1 + lv / 2:
				var x := -4.6 + i * 3.2
				Arch.cyl(s, Vector3(x, 0, 9.4), 0.14, 0.14, 1.1, dark, 6); Arch.cyl(s, Vector3(x, 1.1, 9.4), 1.05, 1.05, 0.14, wood, 14)
				for a in 4: Arch.cyl(s, Vector3(x + cos(a * PI / 2) * 1.5, 0, 9.4 + sin(a * PI / 2) * 1.5), 0.32, 0.32, 0.62, wood, 9)
			post.call(5.8, 8.6, 5.0)
			Arch.box(s, Vector3(4.0, 4.7, 8.5), Vector3(5.8, 4.85, 8.7), dark)
			Arch.box(s, Vector3(4.1, 2.9, 8.52), Vector3(5.5, 4.5, 8.68), Arch.M("a8452c", 8)); Arch.cyl(s, Vector3(4.8, 3.2, 8.75), 0.36, 0.36, 0.9, gold, 9)
		"창고와 곳간":
			for i in 4 + lv: Arch.cyl(s, Vector3(-6.6 + (i % 5) * 1.05, (i / 5) * 1.15, 10.0), 0.42, 0.42, 1.1, Arch.M("96703f", 8), 9)
			for i in 3: Arch.box(s, Vector3(3.6 + i * 1.3, 0, 9.4), Vector3(4.8 + i * 1.3, 1.1, 10.6), Arch.M("a5824f", 8))
	return s.commit()


## 집 없이 트인 터: 공원·광장·잔치터와 골목 우물
static func open_lot(f: String, lv: int, arch: String) -> ArrayMesh:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st := Arch.M("a89f8c", 5)
	var dark := Arch.M("4a3424", 4)
	var wood := Arch.M("7a5636", 8)
	var pave := Arch.M(["8a7550", "9a8a6c", "a09684", "aca290", "bdb29c"][lv - 1], 5)
	match f:
		"뜰과 나무(조경)":
			Arch.box(s, Vector3(-6.6, -5, -6.6), Vector3(6.6, 0.12, 6.6), Arch.M("6f8a48", 6))
			for q in [[-6.6, -0.9, 6.6, 0.9], [-0.9, -6.6, 0.9, 6.6]]: Arch.box(s, Vector3(q[0], 0, q[1]), Vector3(q[2], 0.2, q[3]), pave)
			var hedge := Arch.M("4a6a34", 6)
			for sx: float in [-1.0, 1.0]:
				for sz: float in [-1.0, 1.0]:
					var a := Vector3(sx * 1.4, 0, sz * 1.4)
					var b := Vector3(sx * 6.4, 0, sz * 6.4)
					Arch.box(s, Vector3(minf(a.x, b.x), 0, b.z - 0.35), Vector3(maxf(a.x, b.x), 0.75, b.z + 0.35), hedge)
					Arch.box(s, Vector3(b.x - 0.35, 0, minf(a.z, b.z)), Vector3(b.x + 0.35, 0.75, maxf(a.z, b.z)), hedge)
					for k in 5: Arch.dome(s, Vector3(sx * (2.2 + (k % 3) * 1.1), 0.1, sz * (2.2 + (k / 3) * 1.3)), 0.4, 0.55, Arch.M(["d2605a", "e8c04a", "e6dfe8", "9a6fc0", "e88fb0"][k], 6))
			if lv >= 4: Arch.cyl(s, Vector3(0, 0, 0), 2.4, 2.4, 0.8, st, 18); Arch.cyl(s, Vector3(0, 0.8, 0), 2.1, 2.1, 0.03, Color(0.22, 0.42, 0.47, 0.4), 18); Arch.cyl(s, Vector3(0, 0.6, 0), 0.4, 0.28, 2.0, st, 9); Arch.cyl(s, Vector3(0, 2.6, 0), 0.4, 1.1, 0.4, st, 14)
			else: Arch.box(s, Vector3(-3.4, 0.5, -1.7), Vector3(-1.2, 0.66, -1.1), wood)
		"광장과 기념물":
			Arch.box(s, Vector3(-7, -5, -7), Vector3(7, 0.16, 7), pave)
			for i in 3: Arch.box(s, Vector3(-2.4 + i * 0.5, 0, -2.4 + i * 0.5), Vector3(2.4 - i * 0.5, 0.35 * (i + 1), 2.4 - i * 0.5), st)
			Arch.cyl(s, Vector3(0, 1.0, 0), 0.75, 0.55, 5.5 + lv, Arch.M("cfc6b2", 5), 14)   # 돌기둥비
			Arch.box(s, Vector3(-1.0, 6.5 + lv, -1.0), Vector3(1.0, 7.1 + lv, 1.0), st); Arch.dome(s, Vector3(0, 7.1 + lv, 0), 0.8, 1.2, Arch.M("c9983c", 4))
			for sx: float in [-5.2, 5.2]: Arch.box(s, Vector3(sx - 0.4, 0.5, -1.6), Vector3(sx + 0.4, 0.7, 1.6), st)
		"잔치터":
			Arch.cyl(s, Vector3(0, -5, 0), 7.0, 7.0, 5.1, Arch.M("a08a5e", 5), 20)
			for i in 8:
				var a := TAU * i / 8.0
				var b := TAU * (i + 1) / 8.0
				var p := Vector3(cos(a) * 6.4, 0, sin(a) * 6.4)
				var q := Vector3(cos(b) * 6.4, 0, sin(b) * 6.4)
				Arch.cyl(s, p, 0.14, 0.12, 5.0, dark, 6)
				for k in 5:   # 줄에 매단 깃발과 등
					var u := (k + 0.5) / 5.0
					var m := p.lerp(q, u) + Vector3(0, 4.8 - sin(u * PI) * 0.9, 0)
					Arch.tri(s, m, m + (q - p) * 0.12, m + (q - p) * 0.06 + Vector3(0, -0.9, 0), Arch.M(["b03a2c", "c9983c", "2f5a86", "4f8a4a", "ecdcb4"][k], 3)); Arch.tri(s, m + (q - p) * 0.12, m, m + (q - p) * 0.06 + Vector3(0, -0.9, 0), Arch.M(["b03a2c", "c9983c", "2f5a86", "4f8a4a", "ecdcb4"][k], 3))
			for i in 7: Arch.beam(s, Vector3(cos(i * 0.9) * 1.2, 0.1, sin(i * 0.9) * 1.2), Vector3(0, 1.9, 0), 0.2, 0.2, Arch.M("6a4a30", 4))
		"물":
			Arch.cyl(s, Vector3(0, -3, 0), 1.25, 1.25, 4.0, st, 14); Arch.cyl(s, Vector3(0, 1.0, 0), 0.95, 0.95, 0.02, Color(0.10, 0.20, 0.22, 0.4), 14)
			if lv <= 3:
				for x: float in [-1.1, 1.1]: Arch.cyl(s, Vector3(x, 0.9, 0), 0.11, 0.11, 2.3, dark, 6)
				Arch.beam(s, Vector3(-1.2, 2.5, 0), Vector3(1.2, 2.5, 0), 0.22, 0.22, wood)
				if lv >= 2: Arch.cyl(s, Vector3(0, 3.1, 0), 1.9, 0.1, 1.2, Arch.M("8a6a44", 8), 4)
			else: Arch.cyl(s, Vector3(0, 0.8, 0), 0.4, 0.28, 2.0, st, 9); Arch.cyl(s, Vector3(0, 2.8, 0), 0.35, 1.0, 0.35, st, 12)
	return s.commit()


## lots: PortCity.plots() · fac: 시설 이름 목록. 집 몸통은 _houses 가 그리고 여기서는 물건·큰 몸통·트인 터를 세운다
static func build(city: Node3D, hf: Callable, arch: String, pid: String, lv: int, lots: Array, fac: Array, wells: Array, rng: RandomNumberGenerator, low: bool, mat: Material, leaves: Material) -> void:
	var by := {}
	for q: Array in lots:
		if int(q[5]) < -1: by.get_or_add(str(fac[-2 - int(q[5])]), []).append(q)
	var trees: Array = []
	for f: String in by:
		var xf: Array = []
		var body: Array = []
		var tint: Array = []
		var open := f in ["뜰과 나무(조경)", "광장과 기념물", "잔치터"]
		for q: Array in by[f]:
			var y: float = hf.call(float(q[0]), float(q[1]) + (5.0 if not open else 0.0))
			if y < 1.4: continue
			var b := Basis(Vector3.UP, deg_to_rad(-float(q[6])))
			var p := Vector3(float(q[0]), y + 0.2, -float(q[1]) - (5.0 if not open else 0.0))
			if open: y = maxf(y, float(hf.call(p.x, -p.z + 4.0))); p.y = y + 0.25
			xf.append(Transform3D(b * Basis.from_scale(Vector3.ONE * clampf(float(q[2]) / 14.0, 0.7, 1.15)), p))
			body.append(Transform3D(b * Basis.from_scale(Vector3.ONE * clampf(float(q[2]) / (24.0 if f == "지키는 곳" else 19.0), 0.42, 0.9)), p))
			tint.append(Color(1, 1, 1).darkened(rng.randf() * 0.12))
			if f == "뜰과 나무(조경)":
				for c in [Vector3(-4.3, 0, -4.3), Vector3(4.3, 0, -4.3), Vector3(-4.3, 0, 4.3), Vector3(4.3, 0, 4.3)].slice(0, 1 + lv / 2 + 1): trees.append(p + b * (c as Vector3) * 0.9)
		if f == "믿음의 집":   # 이웃 믿음도 같은 거리에 산다
			var kinds: Array = [str(faith(pid).get("shape", arch))]
			for n in near_faith(pid): kinds.append(str(HOLY_NEAR.get(n, kinds[0])))
			if kinds[0] == "japan": kinds[0] = "shinto"
			for i in xf.size():
				var t: Transform3D = xf[i]
				t.basis = t.basis * (0.24 + 0.035 * lv)
				Land.multi(city, holy(kinds[(i + 1) % kinds.size()]), [t], [tint[i]], mat)
			continue
		if open: Land.multi(city, open_lot(f, lv, arch), xf, tint, mat); continue
		if has_body(f, lv): Land.multi(city, Arch.facility("fort" if f == "지키는 곳" else "warehouse", arch), body, tint, mat)
		if f == "지키는 곳" and lv >= 3: continue
		if f == "공방": _signs(city, xf, _shops(pid))
		elif PLAQUE.has(f): _signs(city, xf, [PLAQUE[f]])
		Land.multi(city, mark(f, lv, arch), xf, tint, mat, true, f in ["공방", "창고와 곳간", "먹고 자는 곳"] and low)
	var wx: Array = []
	var wt: Array = []
	for w: Array in wells:
		if int(w[2]) > lv: continue
		var y: float = hf.call(float(w[0]), float(w[1]))
		if y < 1.6: continue
		wx.append(Transform3D(Basis(), Vector3(w[0], y + 0.1, -float(w[1])))); wt.append(Color(1, 1, 1))
	Land.multi(city, open_lot("물", lv, arch), wx, wt, mat, false)
	var tx: Array = trees.map(func(p: Vector3): return Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(Vector3.ONE * rng.randf_range(0.42, 0.6)), p))
	Land.multi(city, Land.tree("round" if not asian_palm(arch) else "palm", rng), tx, tx.map(func(_t): return Color(0.92, 1.0, 0.86)), leaves)


## 공방 간판(지피티 원화 12장): 그 항구가 실제로 하는 일부터 건다
const SIGN := {"industry_38": "smith", "industry_39": "smith", "industry_40": "glass", "c_28": "glass", "industry_41": "pottery", "industry_45": "printing", "cloth_22": "dye_workshop", "cloth_23": "weaving", "cloth_24": "weaving", "cloth_25": "weaving", "cloth_26": "weaving", "cloth_27": "weaving", "food_07": "wine_cellar", "food_08": "brewery", "food_10": "bakery", "c_15": "apothecary", "c_25": "spices", "c_30": "wine_cellar"}
const PLAQUE := {"나라 관청": "government", "돈과 은행": "bank", "세관과 항만청": "customs", "법과 치안": "fire_service", "육군": "army", "해군": "navy", "병원과 돌봄": "hospital", "배움터": "school", "우편과 소식": "post", "공연과 놀이마당": "theater"}
static func _shops(pid: String) -> Array:
	var l: Array = []
	var g: Dictionary = load("res://scripts/port_city.gd").growth(pid).get("b", {})
	for z in g:
		for b in g[z]:
			var k := str(SIGN.get(str(b[1]), ""))
			if k != "" and not l.has(k): l.append(k)
	for k in ["smith", "bakery", "weaving", "pottery", "apothecary", "spices", "jewelry"]:
		if not l.has(k): l.append(k)
	return l


static func _signs(city: Node3D, xf: Array, l: Array) -> void:
	for i in mini(xf.size(), 12):
		var n := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(2.7, 2.3)
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/city/sign/%s.webp" % l[i % l.size()])
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.85
		q.material = m
		n.mesh = q
		n.transform = (xf[i] as Transform3D) * Transform3D(Basis(), Vector3(4.6, 5.4, 7.6))
		n.visibility_range_end = 170.0
		city.add_child(n)


static func asian_palm(arch: String) -> bool: return arch in ["malay", "kerala", "swahili", "siam", "hut", "colonial", "taino"]
static func has_body(f: String, lv: int) -> bool: return f == "창고와 곳간" or f == "지키는 곳" and lv >= 3 or f in ["세관과 항만청", "육군", "해군"] and lv >= 3
static func no_house(f: String, lv: int) -> bool: return f in ["뜰과 나무(조경)", "광장과 기념물", "잔치터", "믿음의 집", "지키는 곳"] or has_body(f, lv)
