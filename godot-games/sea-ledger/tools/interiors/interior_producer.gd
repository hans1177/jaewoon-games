extends Node3D
## Source-only canonical exploration interior generator. No rewards, site placements, or gameplay coupling.
## The exact existing site identifier is required; no name-based guesses or arbitrary new ports.
const PROFILES := {
	"lisbon_navigators": {"kind":"archive", "port":"lisbon", "width":8.8, "depth":13.0, "height":4.0, "culture":"iberia", "material":"plaster", "wood":Color("815936"), "wall":Color("cbbb98"), "stone":Color("847d6a"), "trim":Color("2d5067")},
	"antwerp_cabinet": {"kind":"archive", "port":"antwerp", "width":8.4, "depth":11.4, "height":3.8, "culture":"north", "material":"plaster", "wood":Color("6c4b32"), "wall":Color("bcb5a0"), "stone":Color("777467"), "trim":Color("536341")},
	"falun_mine": {"kind":"mine", "port":"stockholm", "width":5.6, "depth":20.0, "height":3.8, "culture":"north", "material":"stone", "wood":Color("5e4733"), "wall":Color("655b50"), "stone":Color("6d6357"), "trim":Color("635748")}
}
var receipt: Dictionary = {}
var profile: Dictionary
var low := false
var rng := RandomNumberGenerator.new()
var batches: Dictionary = {}
var materials: Dictionary = {}
var solids: Array[Rect2] = []
var blockers: Array[Dictionary] = []
var portals: Array[Dictionary] = []
var triangle_count := 0
var draw_batches := 0
var floor_y := 0.0
var site_id := ""

func build(site: Dictionary, is_low: bool) -> bool:
	if not receipt.is_empty() or get_child_count() != 0: return false
	site_id = str(site.get("id", ""))
	if not PROFILES.has(site_id) or str(site.get("port", "")) != str(PROFILES[site_id].port):
		receipt = {"status":"HOLD_UNKNOWN_CANONICAL_SITE", "site":site_id, "approved":false}
		return false
	profile = PROFILES[site_id].duplicate(true)
	low = is_low
	rng.seed = hash("exploration-interior-v1:" + site_id)
	_make_materials()
	if profile.kind == "mine": _mine()
	else: _archive()
	_finish_meshes()
	_add_colliders()
	var checks := _check_route()
	receipt = {"status":"NATIVE_REVIEW_REQUIRED", "approved":false, "site":site_id, "port":profile.port, "profile":profile.kind, "culture":profile.culture, "lod":"mobile" if low else "pc", "triangles":triangle_count, "material_batches":draw_batches, "collision_boxes":blockers.size(), "portal_count":portals.size(), "route":checks, "texture_px":256 if low else 512, "historical_status":"period-informed generic room, not an exact reconstruction", "gameplay_coupling":false}
	return checks.clear

func _make_materials() -> void:
	var w: Color = profile.wood
	var s: Color = profile.stone
	_material("wood", w, "wood", .83)
	_material("wood_dark", w.darkened(.32), "wood", .87)
	_material("stone", s, "stone", .91)
	_material("stone_dark", s.darkened(.35), "stone", .94)
	_material("wall", profile.wall, str(profile.material), .9)
	_material("mortar", s.darkened(.53), "stone", .96)
	_material("iron", Color("4a4840"), "metal", .62, .55)
	_material("paper", Color("d5c496"), "paper", .88)
	_material("cloth", Color("795144"), "cloth", .94)
	_material("book_red", Color("794039"), "cloth", .87)
	_material("book_blue", Color("465d66"), "cloth", .87)
	_material("book_green", Color("555e3b"), "cloth", .87)
	_material("ore", Color("80835a"), "stone", .79, .12)
	_material("trim", profile.trim, "wood", .72)
	_material("brass", Color("95804d"), "metal", .52, .55)
	_material("candle", Color("d3bd88"), "paper", .8)
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(1.0,.63,.21)
	lit.emission_enabled = true
	lit.emission = Color(1.0,.38,.09)
	lit.emission_energy_multiplier = 1.4
	materials["flame"] = lit

func _material(key: String, tint: Color, kind: String, rough: float, metal := 0.0) -> void:
	var size := 256 if low else 512
	var tex := Image.create(size,size,false,Image.FORMAT_RGB8)
	var normal := Image.create(size,size,false,Image.FORMAT_RGB8)
	var rough_img := Image.create(size,size,false,Image.FORMAT_RGB8)
	var noise := FastNoiseLite.new()
	noise.seed = hash(site_id + key)
	noise.frequency = .017
	noise.fractal_octaves = 3
	var fine := FastNoiseLite.new()
	fine.seed = noise.seed + 193
	fine.frequency = .14
	fine.fractal_octaves = 2
	var height := PackedFloat32Array()
	height.resize(size*size)
	for y in size:
		for x in size:
			var xx := float(x)
			var yy := float(y)
			var v := noise.get_noise_2d(xx, yy)
			var detail := fine.get_noise_2d(xx, yy)
			if kind == "wood":
				v = noise.get_noise_2d(xx*3.6,yy*.21)*.70 + sin(xx*.085 + noise.get_noise_2d(xx*.58,yy*.25)*3.0)*.20
				detail = fine.get_noise_2d(xx*1.8,yy*.18)
			elif kind == "cloth": detail *= .45; v = v*.33 + sin(xx*1.8)*sin(yy*1.8)*.10
			elif kind == "paper": v *= .24; detail *= .22
			elif kind == "metal": v *= .40
			var h := v*.65 + detail*.35
			height[y*size+x] = h
			var gain := clampf(1.0 + v*.23 + detail*.105,.65,1.30)
			tex.set_pixel(x,y,Color(clampf(tint.r*gain,0,1),clampf(tint.g*gain,0,1),clampf(tint.b*gain,0,1)))
			var r := clampf(rough + detail*.10,.12,.99)
			rough_img.set_pixel(x,y,Color(r,r,r))
	for y in size:
		for x in size:
			var a := height[y*size+posmod(x-1,size)]-height[y*size+posmod(x+1,size)]
			var b := height[posmod(y-1,size)*size+x]-height[posmod(y+1,size)*size+x]
			var n := Vector3(a*1.40,b*1.40,1.0).normalized()
			normal.set_pixel(x,y,Color(n.x*.5+.5,n.y*.5+.5,n.z*.5+.5))
	tex.generate_mipmaps(); normal.generate_mipmaps(); rough_img.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(tex)
	mat.normal_enabled = true
	mat.normal_texture = ImageTexture.create_from_image(normal)
	mat.normal_scale = .62 if kind == "plaster" else .86
	mat.roughness = rough
	mat.roughness_texture = ImageTexture.create_from_image(rough_img)
	mat.metallic = metal
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	materials[key] = mat

func _batch(key: String) -> SurfaceTool:
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	return batches[key]

func _face(key: String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3, scale_uv:=1.0, shade:=Color.WHITE) -> void:
	var st := _batch(key)
	var w := a.distance_to(b)*scale_uv
	var h := a.distance_to(d)*scale_uv
	var pts := [a,b,c,a,c,d]
	var uv := [Vector2(0,0),Vector2(w,0),Vector2(w,h),Vector2(0,0),Vector2(w,h),Vector2(0,h)]
	for i in 6:
		st.set_normal(n)
		st.set_uv(uv[i])
		st.set_color(shade)
		st.add_vertex(pts[i])
	triangle_count += 2

func _box(key: String, center: Vector3, sz: Vector3, block:=false, yaw:=0.0, shade:=Color.WHITE) -> void:
	if sz.x <= .001 or sz.y <= .001 or sz.z <= .001:return
	var h := sz*.5
	var p: Array[Vector3] = []
	for v in [Vector3(-h.x,-h.y,-h.z),Vector3(h.x,-h.y,-h.z),Vector3(h.x,h.y,-h.z),Vector3(-h.x,h.y,-h.z),Vector3(-h.x,-h.y,h.z),Vector3(h.x,-h.y,h.z),Vector3(h.x,h.y,h.z),Vector3(-h.x,h.y,h.z)]:
		p.append(center + v.rotated(Vector3.UP,yaw))
	var faces := [[0,1,2,3,Vector3.FORWARD],[5,4,7,6,Vector3.BACK],[4,0,3,7,Vector3.LEFT],[1,5,6,2,Vector3.RIGHT],[3,2,6,7,Vector3.UP],[4,5,1,0,Vector3.DOWN]]
	for f in faces:
		_face(key,p[f[0]],p[f[1]],p[f[2]],p[f[3]],(f[4] as Vector3).rotated(Vector3.UP,yaw),1.65,shade)
	if block: _block(center,sz,yaw)

func _block(center: Vector3, sz: Vector3, yaw:=0.0) -> void:
	blockers.append({"center":center,"size":sz,"yaw":yaw})
	if center.y-sz.y*.5 < 1.72 and center.y+sz.y*.5 > .08:
		var c := absf(cos(yaw)); var s := absf(sin(yaw))
		var extent := Vector2(sz.x*c+sz.z*s,sz.x*s+sz.z*c)
		solids.append(Rect2(Vector2(center.x,center.z)-extent*.5,extent))

func _floor(w:float,d:float,key:String) -> void:
	_box(key,Vector3(0,-.14,-d*.5),Vector3(w,.28,d),true)

func _light(at:Vector3, warm:bool, energy:float, reach:float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1,.73,.39) if warm else Color(.66,.80,1.0)
	l.light_energy=energy
	l.omni_range=reach
	l.omni_attenuation=1.2
	l.shadow_enabled=false # local lights pooled, main fixture supplies optional desktop shadow
	add_child(l)

func _candle(at:Vector3) -> void:
	_box("brass",at+Vector3(0,.018,0),Vector3(.13,.036,.13))
	_box("candle",at+Vector3(0,.11,0),Vector3(.044,.16,.044))
	_box("flame",at+Vector3(0,.21,0),Vector3(.019,.045,.018))
	_light(at+Vector3(0,.25,0),true,1.40 if low else 1.65,4.2)

func _archive() -> void:
	var w:float=profile.width; var d:float=profile.depth; var h:float=profile.height
	_floor(w,d,"wood_dark")
	var rows := 14 if low else 25
	for i in rows:
		var plank := w/rows
		_box("wood",Vector3(-w*.5+plank*(i+.5),.012,-d*.5),Vector3(plank-.014,.026,d-.04),false,0,Color.WHITE)
	# Structural shell has actual entry aperture, window opening, and solid ceiling.
	var door_w:=1.65; var door_h:=2.45
	_box("wall",Vector3(-w*.25-door_w*.25,h*.5,0),Vector3(w*.5-door_w*.5,h,.28),true)
	_box("wall",Vector3(w*.25+door_w*.25,h*.5,0),Vector3(w*.5-door_w*.5,h,.28),true)
	_box("wall",Vector3(0,(door_h+h)*.5,0),Vector3(door_w,h-door_h,.28),true)
	portals.append({"id":"entry","center":Vector3(0,0,0),"width":door_w,"height":door_h})
	for s in [-1.0,1.0]:
		_box("wood_dark",Vector3(s*(door_w*.5+.09),door_h*.5,-.18),Vector3(.18,door_h,.18))
	_box("wood_dark",Vector3(0,door_h+.11,-.18),Vector3(door_w+.35,.22,.18))
	_box("wall",Vector3(0,h*.5,-d),Vector3(w,h,.28),true)
	_box("wall",Vector3(-w*.5,h*.5,-d*.5),Vector3(.26,h,d),true)
	var win_z := -4.15; var win_w:=1.45; var win_low:=1.20; var win_top:=3.15
	_box("wall",Vector3(w*.5,h*.5,(win_z+win_w*.5)*.5),Vector3(.26,h,absf(win_z+win_w*.5)),true)
	_box("wall",Vector3(w*.5,h*.5,(-d+win_z-win_w*.5)*.5),Vector3(.26,h,d+win_z-win_w*.5),true)
	_box("wall",Vector3(w*.5,win_low*.5,win_z),Vector3(.26,win_low,win_w),true)
	_box("wall",Vector3(w*.5,(h+win_top)*.5,win_z),Vector3(.26,h-win_top,win_w),true)
	# Window is real shell opening, with bars and a stone sill; no modern glazing fixture.
	for z in [win_z-win_w*.5,win_z+win_w*.5]: _box("wood_dark",Vector3(w*.5-.12,(win_low+win_top)*.5,z),Vector3(.12,win_top-win_low,.12))
	for y in [win_low,win_top,2.18]: _box("wood_dark",Vector3(w*.5-.12,y,win_z),Vector3(.12,.11,win_w))
	_box("wood_dark",Vector3(w*.5-.12,(win_low+win_top)*.5,win_z),Vector3(.12,win_top-win_low,.09))
	_box("stone",Vector3(w*.5-.10,win_low-.08,win_z),Vector3(.44,.17,win_w+.25))
	_box("wood_dark",Vector3(0,h+.13,-d*.5),Vector3(w,.26,d),true)
	for i in (6 if low else 9):
		var zz := -1.0-float(i)*(d-1.2)/float(5 if low else 8)
		_box("wood_dark",Vector3(0,h-.22,zz),Vector3(w,.36,.22))
	for s in [-1.0,1.0]:
		_box("trim",Vector3(s*(w*.5-.15),.48,-d*.5),Vector3(.12,.90,d-.5))
	_box("trim",Vector3(0,.48,-d+.16),Vector3(w-.4,.9,.12))
	# Archive shelving runs down one wall; keep a clear walk aisle in center.
	for i in 3:
		var z0 := -2.2-float(i)*3.20
		_shelf(Vector3(-w*.5+.56,0,z0),2.35,2.75)
	# Plan table and side reader's bench, not a market/quest UI or reward.
	_table(Vector3(w*.5-1.35,0,-8.4),Vector2(1.45,2.20))
	_table(Vector3(0,0,-d+1.9),Vector2(2.5,.95))
	_box("paper",Vector3(-.40,.91,-d+1.8),Vector3(.95,.018,.46),false,.10)
	_box("paper",Vector3(.52,.93,-d+1.73),Vector3(.66,.016,.32),false,-.18)
	for i in (6 if low else 12):
		var q:=float(i)*.06
		_box("wood_dark",Vector3(-.68+q,.924,-d+1.8),Vector3(.022,.006,.24),false,.10)
	_candle(Vector3(1.0,.90,-d+1.8))
	_candle(Vector3(w*.5-1.3,.9,-8.65))
	_light(Vector3(w*.5-.3,2.55,win_z),false,2.1,6.6)
	# Tiny carved archival trim and dark corner wood grain: no modern fixtures.
	for zz in [-1.0,-5.0,-9.0]:
		for s in [-1.0,1.0]: _box("wood_dark",Vector3(s*(w*.5-.13),h*.5,zz),Vector3(.15,h,.19))
	_light(Vector3(0,3.2,-2.4),true,.82,6.1)

func _shelf(at:Vector3,height:float,width:float) -> void:
	var depth:=.68
	_box("wood_dark",at+Vector3(-.25,height*.5,0),Vector3(.14,height,width),true)
	for z in [-width*.5,width*.5]: _box("wood_dark",at+Vector3(0,height*.5,z),Vector3(depth,height,.10),true)
	for i in 5:
		var y:=.16+float(i)*(height-.30)/4.0
		_box("wood",at+Vector3(0,y,0),Vector3(depth,.075,width))
		if i==4:continue
		var nz := 10 if low else 20
		for k in nz:
			var z:=-width*.5+.13+float(k)*(width-.26)/nz
			var bh:=rng.randf_range(.25,.46)
			var spine:=width/float(nz)*.75
			var col:String=["book_red","book_blue","book_green","paper","wood_dark"][rng.randi()%5]
			_box(col,at+Vector3(.17,y+.045+bh*.5,z),Vector3(.24,bh,spine))
			if not low and k%3==0:
				_box("brass",at+Vector3(.294,y+.11,z),Vector3(.009,.018,spine*.70))
	# Whole shelf volume blocks movement even where book gaps exist.
	_block(at+Vector3(0,height*.5,0),Vector3(depth,height,width))

func _table(at:Vector3,sz:Vector2) -> void:
	_box("wood",at+Vector3(0,.86,0),Vector3(sz.x,.09,sz.y),true)
	for x in [-sz.x*.5+.1,sz.x*.5-.1]:
		for z in [-sz.y*.5+.10,sz.y*.5-.10]: _box("wood_dark",at+Vector3(x,.42,z),Vector3(.13,.84,.13))
	_box("wood_dark",at+Vector3(0,.42,0),Vector3(sz.x-.18,.10,.10))
	_box("paper",at+Vector3(.13,.92,.1),Vector3(.45,.015,.32),false,.15)
	_block(at+Vector3(0,.45,0),Vector3(sz.x,.9,sz.y))

func _mine() -> void:
	var w:float=profile.width;var d:float=profile.depth;var h:float=profile.height
	_floor(w,d,"stone_dark")
	# Continuous traversable tunnel: closed side rock walls and irregular vault, open mouth.
	var n := 20 if low else 38
	var seg:=d/float(n)
	for i in n:
		var z:=-seg*(i+.5)
		for s in [-1.0,1.0]:
			var inset:=rng.randf_range(.0,.16)
			_box("stone",Vector3(s*(w*.5-.02+inset),1.45,z),Vector3(.54,2.90,seg+.018),true)
			if not low and i%2==0:
				_box("stone_dark",Vector3(s*(w*.5-.29),.30+rng.randf()*.80,z),Vector3(.19,.38,seg*.64),false)
		# Segmented rock crown: geometry spans actual ceiling, not a black background plane.
		var arcs:=6 if low else 12
		for a in arcs:
			var a0:=PI*float(a)/arcs;var a1:=PI*float(a+1)/arcs
			var p0:=Vector3(cos(a0)*w*.5,2.60+sin(a0)*(h-2.6),z-seg*.5)
			var p1:=Vector3(cos(a1)*w*.5,2.60+sin(a1)*(h-2.6),z-seg*.5)
			var p2:=p1+Vector3(0,0,seg+.02);var p3:=p0+Vector3(0,0,seg+.02)
			var inward:=Vector3(-cos((a0+a1)*.5),-sin((a0+a1)*.5),0)
			_face("stone_dark",p0,p1,p2,p3,inward,2.0)
	_box("stone_dark",Vector3(0,h*.5,-d),Vector3(w,h,.4),true)
	_block(Vector3(0,h+.2,-d*.5),Vector3(w,.40,d))
	portals.append({"id":"entry","center":Vector3(0,0,0),"width":w-.7,"height":2.65})
	# Historic timber shoring, no modern mining machinery or real weapon design.
	for i in 6:
		var zz:=-1.1-float(i)*(d-2.0)/5.0
		for s in [-1.0,1.0]:
			_box("wood_dark",Vector3(s*(w*.5-.48),1.38,zz),Vector3(.25,2.76,.32),true)
		_box("wood",Vector3(0,2.72,zz),Vector3(w-.68,.30,.36),true)
		if i in [0,2,4] or not low:
			_light(Vector3(-w*.5+.70,2.25,zz+.30),true,1.5,6.3)
			_box("iron",Vector3(-w*.5+.61,1.98,zz+.3),Vector3(.17,.22,.17))
			_box("flame",Vector3(-w*.5+.61,2.12,zz+.3),Vector3(.07,.13,.07))
	# Weathered floor stones along margins; never obstruct clear center route.
	for i in (22 if low else 60):
		var side := -1.0 if i%2==0 else 1.0
		var x := side*rng.randf_range(1.8,w*.5-.42)
		_box("stone",Vector3(x,.055,rng.randf_range(-d+.5,-.5)),Vector3(rng.randf_range(.12,.35),rng.randf_range(.08,.16),rng.randf_range(.14,.34)),false,rng.randf_range(-.4,.4))
	# Modest copper-bearing mineral outcrops and wooden evidence bench on side, no reward state.
	for i in (8 if low else 22):
		var z:=-d+1.2+rng.randf_range(0,2.0)
		_box("ore",Vector3(w*.5-.36,rng.randf_range(.40,1.65),z),Vector3(.12,rng.randf_range(.11,.24),rng.randf_range(.12,.35)),false,rng.randf_range(-.22,.22))
	_box("wood",Vector3(-1.64,.43,-d+1.4),Vector3(.70,.86,1.32),true)
	_box("ore",Vector3(-1.62,.91,-d+1.3),Vector3(.35,.16,.29))

func _finish_meshes() -> void:
	for key: String in batches:
		var st: SurfaceTool = batches[key]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.name = "Material_"+key
		mi.mesh=st.commit()
		var mat: StandardMaterial3D = materials[key]
		mat.vertex_color_use_as_albedo=true
		mi.material_override=mat
		add_child(mi)
		draw_batches+=1

func _add_colliders() -> void:
	for i in blockers.size():
		var b:Dictionary=blockers[i]
		var body:=StaticBody3D.new()
		body.name="StructuralCollision_%d" % i
		body.position=b.center
		body.rotation.y=b.yaw
		var sh:=CollisionShape3D.new()
		var box:=BoxShape3D.new()
		box.size=b.size
		sh.shape=box
		body.add_child(sh)
		add_child(body)

func _check_route() -> Dictionary:
	var d:float=profile.depth
	var n:=0
	var first:Vector2=Vector2(0,-.35)
	var last:Vector2=Vector2(0,-d+1.5 if profile.kind=="mine" else -d+3.0)
	var path:Array[Vector2]=[]
	for i in 100:
		var p:=first.lerp(last,float(i)/99.0)
		path.append(p)
		for rect in solids:
			if rect.grow(.28).has_point(p): n+=1; break
	return {"clear":n==0,"sample_count":path.size(),"obstructed_samples":n,"spawn":Vector3(first.x,0,first.y),"investigation":Vector3(last.x,0,last.y),"exit":Vector3(0,0,.15),"radius":.28}
