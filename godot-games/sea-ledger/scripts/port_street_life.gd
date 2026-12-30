extends Node3D
## 기존 승인 네발짐승을 부두 생활에 재사용한다. 장면 장식일 뿐 교역·저장·전투 수치는 바꾸지 않는다.
## 지역군은 시대 분위기용 보수적 분류이며 특정 1517년 항구의 사육/교통 실증 자료라는 뜻은 아니다.
const Beast = preload("res://scripts/beast.gd")
const Folk = preload("res://scripts/port_folk.gd")
const LANES := [
	[Vector2(-12,-6), Vector2(-8,-7), Vector2(-8,-10), Vector2(-13,-10)],
	[Vector2(12,-6), Vector2(16,-6), Vector2(17,-9), Vector2(13,-10)],
	[Vector2(27,-33), Vector2(33,-33), Vector2(33,-39), Vector2(27,-39)],
	[Vector2(-68,-21), Vector2(-46,-21), Vector2(-41,-24), Vector2(-46,-28), Vector2(-68,-28), Vector2(-73,-24)],
	[Vector2(38,-36), Vector2(43,-36), Vector2(43,-41), Vector2(38,-41)],
	[Vector2(47,-26), Vector2(70,-26), Vector2(74,-30), Vector2(70,-34), Vector2(47,-34), Vector2(43,-30)]]
const WALK := {"dog": 0.85, "cat": 0.42, "goat": 0.84, "sheep": 0.88, "cow": 1.15, "pig": 0.78, "ox": 1.35, "buffalo": 1.2, "horse": 1.55}
const RADIUS := {"dog": 0.43, "cat": 0.29, "goat": 0.54, "sheep": 0.54, "cow": 0.9, "pig": 0.66, "ox": 1.12, "buffalo": 1.12, "horse": 1.18}
var folk: Node3D
var controller: Node
var low := false
var specs: Array = []
var actors: Array = []
var wait := 0.0
var rng := RandomNumberGenerator.new()

static func plan(p: String, country: String, region: String, lv: int, small: bool, tier := 0, road := "") -> Array:
	# 신대륙에는 1517년 전후 도입 여부가 불확실한 유럽 고양이·가축·말·수레를 일괄 배치하지 않는다.
	if country in ["australia", "tasmania", "new_zealand", "hawaii", "fiji", "new_guinea"]: return []
	var old_world := region != "americas" and country != "new_spain" and country != "yucatan"
	var water_city := p == "venice"
	var out: Array = [{"id": "dog", "kind": "pet", "lane": 0}]
	if old_world: out.append({"id": "cat", "kind": "pet", "lane": 1})
	if not old_world or water_city: return out
	var stock := "goat"
	match region:
		"north_sea", "atlantic_europe": stock = "sheep"
		"east_asia": stock = "cow" if country in ["japan", "korea"] else "pig"
		"south_asia": stock = "cow"
		"southeast_asia": stock = "buffalo"
	var transport := ""
	if country in ["china", "korea", "malabar"] or region in ["atlantic_europe", "north_sea", "south_asia"]:
		transport = "ox"
	elif country in ["japan", "ottoman"] or region == "mediterranean":
		transport = "horse"
	# 기존 내륙 주교통 수단을 대체하지 않는다. 강배·낙타가 기록된 곳에는 임의의 소/말을 추가하지 않는다.
	if road == "강배" or "낙타" in road: transport = ""
	if "수레" in road and region in ["east_asia","south_asia"]: transport = "ox"
	if lv >= 1: out.append({"id": stock, "kind": "stock", "lane": 2})
	if lv >= 2 and transport != "": out.append({"id": transport, "kind": "cart" if transport == "ox" else "pack", "lane": 3})
	if lv >= 3 and not small and tier < 3: out.append({"id": stock, "kind": "stock", "lane": 4})
	if lv >= 5 and not small and tier < 3 and transport != "": out.append({"id": transport, "kind": "cart" if transport == "ox" else "pack", "lane": 5})
	# 모바일/자동 저사양에서는 여섯 마리 배치 대신 최대 네 마리, 동물 한 마리씩 로드한다.
	return out.slice(0, 4 if small or tier >= 3 else 6)

func setup(p: String, country: String, region: String, lv: int, small: bool, tier: int, people: Node3D, main: Node, road := "") -> void:
	folk = people
	controller = main
	low = small or tier >= 3
	rng.seed = hash(p + ":street_life")
	specs = plan(p, country, region, clampi(lv, 1, 5), low, tier, road).filter(func(q): return Beast.has(str(q.id)))
	process_priority = 25

static func lane_point(q: Dictionary, i: int) -> Vector3:
	var points: Array = LANES[int(q.lane)]
	var p: Vector2 = points[i % points.size()]
	return Vector3(p.x, 0.0, p.y)

func _mesh(st: SurfaceTool, parent: Node3D, mat: Material) -> MeshInstance3D:
	st.generate_normals()
	st.generate_tangents()
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	m.material_override = mat
	parent.add_child(m)
	return m

## 기존 부두 수레 조형/질감을 재사용, 차체와 좌우 바퀴를 분리해 실제 이동 거리에 따라 굴린다.
func _cart(b: Node3D) -> Dictionary:
	var cart := Node3D.new()
	b.add_child(cart)
	cart.position.z = -3.05
	var material := Folk._stuff_mat("cart")
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		Folk._slab(s, Vector3(-0.58 + i * 0.24,0.67,-1.06), Vector3(-0.36 + i * 0.24,0.73,1.04), Color("94704a").darkened(0.07 * (i % 3)))
	for x: float in [-0.64,0.60]:
		Folk._slab(s,Vector3(x,0.71,-1.06),Vector3(x+0.04,1.00,1.04),Color("806043"))
		for z: float in [-1.02,0.0,1.0]:
			Folk._slab(s,Vector3(x-0.02,0.60,z-0.04),Vector3(x+0.09,1.08,z+0.03),Color("60472e"))
		# 긴 채는 짐승의 양 옆에 놓인다.
		Folk._slab(s,Vector3(x,0.63,0.82),Vector3(x+0.07,0.70,2.7),Color("7f5c3a"))
		Folk._tube(s,[Vector3(x,0.69,2.65),Vector3(x*0.76,0.91,3.10),Vector3(x*0.48,1.10,3.50)],0.025,Color("68513a"))
	Folk._tube(s,[Vector3(-0.83,0.60,0),Vector3(0.83,0.60,0)],0.05,Color("503e2f"))
	Folk._crate(s,Vector3(0,0.73,-0.53),Vector3(0.82,0.54,0.68))
	_mesh(s,cart,material)
	var sacks := SurfaceTool.new()
	sacks.begin(Mesh.PRIMITIVE_TRIANGLES)
	for z: float in [-0.05,0.50]:
		Folk._bag(sacks,Vector3(0,0.73,z),rng,0.74)
	_mesh(sacks,cart,Folk._stuff_mat("sack"))
	var wheels: Array = []
	for x: float in [-0.78,0.78]:
		var w := SurfaceTool.new()
		w.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rr in [[0.55,0.047,"795b40"],[0.59,0.021,"39302a"]]:
			var ring: Array = []
			for i in 25:
				var a := TAU * i / 24.0
				ring.append(Vector3(0,cos(a)*float(rr[0]),sin(a)*float(rr[0])))
			Folk._tube(w,ring,float(rr[1]),Color(rr[2]))
		for i in 10:
			var a := TAU * i / 10.0
			Folk._tube(w,[Vector3.ZERO,Vector3(0,cos(a)*0.54,sin(a)*0.54)],0.026,Color("8b6b48"))
		Folk._tube(w,[Vector3(-0.13,0,0),Vector3(0.13,0,0)],0.09,Color("604630"),12)
		var wheel := _mesh(w,cart,material)
		wheel.position = Vector3(x,0.60,0)
		wheels.append(wheel)
	return {"node": cart, "wheels": wheels}

## 실제 말의 몸 옆으로 포대와 등짐끈, 보이는 짐이다. 새 탑승자/마차 교통망을 만든다는 뜻은 아니다.
func _pack(b: Node3D) -> void:
	var s := SurfaceTool.new()
	s.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.48,0.48]:
		Folk._bag(s, Vector3(x,0.92,-0.24),rng,0.72)
	Folk._tube(s,[Vector3(-0.5,1.08,-0.23),Vector3(-0.28,1.43,-0.23),Vector3(0,1.49,-0.23),Vector3(0.28,1.43,-0.23),Vector3(0.5,1.08,-0.23)],0.025,Color("74603e"))
	_mesh(s,b,Folk._stuff_mat("sack"))

func _spawn(q: Dictionary) -> void:
	var b := Beast.new()
	add_child(b)
	b.build(str(q.id),1 if low else 3)
	b.plain = low
	b.position = lane_point(q,0)
	var forward: Vector3 = lane_point(q,1)-b.position
	b.rotation.y = atan2(forward.x,forward.z)
	b.play("idle")
	var f := {"m":b,"id":str(q.id),"kind":str(q.kind),"lane":int(q.lane),"at":1,"wait":rng.randf_range(1.0,3.0),"speed":0.0,"wheel":[],"rest_started":false}
	if q.kind == "cart":
		var c := _cart(b)
		f.cart = c.node
		f.wheel = c.wheels
	elif q.kind == "pack": _pack(b)
	actors.append(f)

func _hero() -> Node3D:
	if not is_instance_valid(controller): return null
	var m = controller.get("market")
	if not is_instance_valid(m): return null
	var w = m.get("walk")
	if not is_instance_valid(w): return null
	var h = w.get("hero")
	return h if is_instance_valid(h) else null

func _obstructed(f: Dictionary, next: Vector3, radius: float, hero: Node3D) -> bool:
	if is_instance_valid(hero):
		var h := to_local(hero.global_position)
		if Vector2(h.x-next.x,h.z-next.z).length() < radius + 0.6: return true
	if is_instance_valid(folk):
		for other in folk.folk:
			if not is_instance_valid(other.m): continue
			var h := to_local(other.m.global_position)
			if Vector2(h.x-next.x,h.z-next.z).length() < radius + 0.65: return true
	for other in actors:
		if other == f: continue
		var h: Vector3 = other.m.position
		if Vector2(h.x-next.x,h.z-next.z).length() < radius + float(RADIUS[other.id]): return true
	return false

## 18/30/60 FPS에서도 마지막 길점을 넘지 않고, 회전 중 걷기를 낮추고, 멈춰 있는 동안 바퀴도 멈춘다.
func _advance(f: Dictionary, dt: float, hero: Node3D) -> void:
	var b = f.m
	if float(f.wait) > 0:
		f.wait = maxf(0.0,float(f.wait)-dt)
		if not f.rest_started:
			f.rest_started = true
			b.play("sniff" if f.kind in ["pet","stock"] else "idle")
		return
	var goal := lane_point(f,int(f.at))
	var to: Vector3 = goal-b.position
	var dist := to.length()
	if dist < 0.13:
		f.at = (int(f.at)+1) % (LANES[int(f.lane)] as Array).size()
		f.speed = 0.0
		b.play("idle")
		f.wait = rng.randf_range(1.5,3.8) if f.kind in ["pet","stock"] else 0.45
		f.rest_started = false
		return
	var yaw := atan2(to.x,to.z)
	b.rotation.y = lerp_angle(b.rotation.y,yaw,1.0-exp(-dt*3.2))
	var face := maxf(0.0,cos(angle_difference(b.rotation.y,yaw)))
	var target := minf(float(WALK[f.id]),dist*1.7+0.25)*face
	var direction := Vector3(sin(b.rotation.y),0,cos(b.rotation.y))
	var front: Vector3 = b.position + direction * maxf(0.5,target*0.7)
	var blocked := _obstructed(f,front,float(RADIUS[f.id]),hero)
	if f.has("cart") and not blocked:
		blocked = _obstructed(f,front-direction*3.05,1.4,hero)
	if blocked:
		f.speed = 0.0
		b.play("idle")
		return
	f.speed = move_toward(float(f.speed),target,dt*2.0)
	if face < 0.40:
		b.play("idle")
		return
	var step := minf(float(f.speed)*dt,dist)
	b.position += direction*step
	b.move(step/maxf(dt,0.0001))
	for wheel in f.wheel: wheel.rotation.x += step/0.60

func blockers() -> Array:
	var out: Array = []
	for f in actors:
		if not f.m.visible: continue
		var p: Vector3 = f.m.position
		out.append([p.x,p.z,float(RADIUS[f.id])])
		if f.has("cart"):
			var c := to_local(f.cart.global_position)
			out.append([c.x,c.z,1.4])
	return out

func _process(d: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null: return
	var dt := minf(d,0.08)
	var h := _hero()
	wait -= dt
	if not specs.is_empty() and wait <= 0.0:
		for i in specs.size():
			var q: Dictionary = specs[i]
			if cam.global_position.distance_to(to_global(lane_point(q,0))) > (42.0 if low else 68.0): continue
			_spawn(q)
			specs.remove_at(i)
			wait = 0.70
			break
	for f in actors:
		var near := cam.global_position.distance_to(f.m.global_position) < ((38.0 if f.m.visible else 34.0) if low else (68.0 if f.m.visible else 64.0))
		if f.m.visible != near:
			f.m.visible = near
			f.m.process_mode = Node.PROCESS_MODE_INHERIT if near else Node.PROCESS_MODE_DISABLED
		if near: _advance(f,dt,h)
