extends Node3D
## Source-only canonical exploration interior generator. No rewards, site placements, or gameplay coupling.
## The exact existing site identifier is required; no name-based guesses or arbitrary new ports.
const PROFILES := {
	"lisbon_navigators": {"kind":"archive", "port":"lisbon", "width":8.8, "depth":13.0, "height":4.0, "culture":"iberia", "material":"plaster", "wood":Color("815936"), "wall":Color("cbbb98"), "stone":Color("847d6a"), "trim":Color("2d5067")},
	"antwerp_cabinet": {"kind":"cabinet", "port":"antwerp", "width":8.4, "depth":11.4, "height":3.8, "culture":"north", "material":"plaster", "wood":Color("6c4b32"), "wall":Color("bcb5a0"), "stone":Color("777467"), "trim":Color("536341")},
	"falun_mine": {"kind":"mine", "port":"stockholm", "width":5.6, "depth":20.0, "height":3.8, "culture":"north", "material":"stone", "wood":Color("5e4733"), "wall":Color("655b50"), "stone":Color("6d6357"), "trim":Color("635748")}
}
var receipt: Dictionary = {}
var profile: Dictionary
var low := false
var illustrated := false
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
var supports: Dictionary = {}
var placed: Array[Dictionary] = []
var semantics: Dictionary = {}
var expected_collisions: int = 0
var actual_triangle_count:=0
var geometry_fingerprint:=""
var texture_cpu_payload_bytes:=0
var unique_texture_maps:=0
var shared_texture_map_reuses:=0
var normal_cache:Dictionary={}
var rough_cache:Dictionary={}
var mesh_cpu_payload_bytes:=0
var vertex_count:=0
var material_build_ms:=0
var atlas_prepare_ms:=0
var atlas_source_image_bytes:=0
var atlas_used:=false
var material_recipes: Dictionary={}
var atlas_color: Image
var atlas_normal: Image
var material_layers: Dictionary = {}
const ATLAS_COLOR_SHA := "72d59b5aa4ce352e8b6b1ba1a5ad145a8e3615a00d957ebeb8a13babed04c95c"
const ATLAS_NORMAL_SHA := "d518546ebbd22abfd3824d7a8f2f339991da0283dbeae298103c5485a5c6160a"

func configure_art_style(style: String) -> bool:
	if not receipt.is_empty() or get_child_count()!=0 or style not in ["realistic", "cartoon"]: return false
	illustrated = style == "cartoon"
	return true

func configure_existing_atlas(color_path: String,normal_path: String) -> bool:
	var start:=Time.get_ticks_msec()
	# Optional authorized existing Sea Ledger CC0-baked atlas only, exact bytes. No downloads.
	if not receipt.is_empty() or get_child_count()!=0:return false
	if not FileAccess.file_exists(color_path) or not FileAccess.file_exists(normal_path):return false
	if FileAccess.get_sha256(color_path)!=ATLAS_COLOR_SHA or FileAccess.get_sha256(normal_path)!=ATLAS_NORMAL_SHA:return false
	var a:=Image.load_from_file(color_path)
	var b:=Image.load_from_file(normal_path)
	if a==null or b==null or a.get_size()!=Vector2i(2048,2048) or b.get_size()!=Vector2i(2048,2048):return false
	atlas_color=a;atlas_normal=b
	atlas_used=true
	atlas_source_image_bytes=a.get_data().size()+b.get_data().size()
	atlas_prepare_ms=Time.get_ticks_msec()-start
	return true

func _layer_for(key:String,kind:String) -> int:
	if atlas_color==null:return -1
	if key=="wood_dark":return 15
	if kind=="wood":return 2
	if kind=="plaster":return 0
	if kind=="cloth":return 14
	if key=="stone_dark" and profile.kind=="mine":return 10
	if kind=="stone" and key not in ["ceramic"]:return 9 if profile.kind=="mine" else 6
	return -1



func build(site: Dictionary, is_low: bool) -> bool:
	var build_start:=Time.get_ticks_msec()
	if not receipt.is_empty() or get_child_count() != 0: return false
	site_id = str(site.get("id", ""))
	if not PROFILES.has(site_id) or str(site.get("port", "")) != str(PROFILES[site_id].port):
		receipt = {"status":"HOLD_UNKNOWN_CANONICAL_SITE", "site":site_id, "approved":false}
		return false
	profile = PROFILES[site_id].duplicate(true)
	low = is_low
	rng.seed = hash("exploration-interior-v1:" + site_id)
	_make_materials()
	var geometry_start:=Time.get_ticks_msec()
	if profile.kind == "mine": _mine()
	else: _archive()
	var geometry_ms:=Time.get_ticks_msec()-geometry_start
	var mesh_start:=Time.get_ticks_msec()
	_finish_meshes()
	var mesh_ms:=Time.get_ticks_msec()-mesh_start
	var collider_start:=Time.get_ticks_msec()
	_add_colliders()
	var collision_ms:=Time.get_ticks_msec()-collider_start
	# Baked per-material textures own their image data; source atlas need not remain resident.
	atlas_color=null;atlas_normal=null
	var checks := _check_route()
	var placement_check := _check_placement()
	var used_layers:Dictionary={}
	for key in batches:used_layers[key]=material_layers.get(key,"procedural:emission")
	receipt = {"status":"NATIVE_REVIEW_REQUIRED", "approved":false, "site":site_id, "port":profile.port, "profile":profile.kind, "culture":profile.culture, "lod":"mobile" if low else "pc", "art_style":"cartoon" if illustrated else "realistic", "triangles":triangle_count, "native_triangle_count":actual_triangle_count,"geometry_sha256":geometry_fingerprint,"material_batches":draw_batches, "collision_boxes":blockers.size(), "portal_count":portals.size(), "route":checks, "placement":placement_check, "semantic_roles":semantics, "texture_px":256 if low else 512, "material_source":"exact existing licensed game photo atlas + own procedural materials" if atlas_used else "own deterministic procedural materials", "material_layers":used_layers, "material_source_hashes":[ATLAS_COLOR_SHA,ATLAS_NORMAL_SHA] if atlas_used else [],"timings_ms":{"atlas_prepare":atlas_prepare_ms,"geometry_authoring":geometry_ms,"material_bake":material_build_ms,"mesh_commit_including_materials":mesh_ms,"collision_setup":collision_ms,"total_build":Time.get_ticks_msec()-build_start},"density":{"floor_area_m2":float(profile.width)*float(profile.depth),"triangles_per_m2":float(actual_triangle_count)/(float(profile.width)*float(profile.depth)),"vertices":vertex_count},"payload_bytes":{"texture_cpu_image_data":texture_cpu_payload_bytes,"unique_texture_maps":unique_texture_maps,"shared_texture_map_reuses":shared_texture_map_reuses,"mesh_cpu_arrays":mesh_cpu_payload_bytes,"source_atlas_cpu_image_data_before_release":atlas_source_image_bytes,"gpu_or_device_peak":"NOT MEASURED"}, "historical_status":"period-informed generic room, not an exact reconstruction", "gameplay_coupling":false}
	return checks.clear and placement_check.valid and actual_triangle_count==triangle_count

func _make_materials() -> void:
	var w: Color = profile.wood
	var s: Color = profile.stone
	_register("wood", w, "wood", .83)
	_register("floor_wood", w.darkened(.04), "wood", .86)
	_register("wood_dark", w.darkened(.32), "wood", .87)
	_register("stone", s, "stone", .91)
	_register("stone_dark", s.darkened(.35), "stone", .94)
	_register("wall", profile.wall, str(profile.material), .9)
	_register("mortar", s.darkened(.53), "stone", .96)
	_register("iron", Color("4a4840"), "metal", .62, .55)
	_register("paper", Color("d5c496"), "paper", .88)
	_register("cloth", Color("795144"), "cloth", .94)
	_register("book_red", Color("794039"), "cloth", .87)
	_register("book_blue", Color("465d66"), "cloth", .87)
	_register("book_green", Color("555e3b"), "cloth", .87)
	_register("ore", Color("80835a"), "stone", .79, .12)
	_register("trim", profile.trim, "wood", .72)
	_register("brass", Color("95804d"), "metal", .52, .55)
	_register("candle", Color("d3bd88"), "paper", .8)
	_register("ceramic", Color("b7a17c"), "stone", .58)
	_register("copper", Color("967655"), "metal", .64,.35)
	var pane:=StandardMaterial3D.new()
	pane.albedo_color=Color(.62,.70,.71)
	pane.emission_enabled=true
	pane.emission=Color(.43,.55,.63)
	pane.emission_energy_multiplier=.35
	pane.roughness=.64
	materials["daylight"]=pane
	var lit := StandardMaterial3D.new()
	lit.albedo_color = Color(1.0,.63,.21)
	lit.emission_enabled = true
	lit.emission = Color(1.0,.38,.09)
	lit.emission_energy_multiplier = 1.4
	materials["flame"] = lit

func _register(key:String,tint:Color,kind:String,rough:float,metal:=0.0) -> void:
	if illustrated:
		# Broad warm ochre / teal planes; mine stays visibly rock, not plaster.
		var palette := {"wood":Color("ae7044"),"floor_wood":Color("926340"),"wood_dark":Color("65442f"),"stone":Color("968d82"),"stone_dark":Color("555761"),"wall":Color("e3cf9d"),"mortar":Color("66636a"),"iron":Color("51606c"),"paper":Color("f5dfaf"),"cloth":Color("b96d54"),"book_red":Color("bf5147"),"book_blue":Color("407b98"),"book_green":Color("718a4b"),"ore":Color("a3a86f"),"trim":Color("387b82"),"brass":Color("c69d50"),"candle":Color("f6dca6"),"ceramic":Color("d5ac77"),"copper":Color("bd7554")}
		tint = palette.get(key,tint)
		if profile.kind=="mine":
			if key=="wall": tint=Color("777582")
			elif key=="stone": tint=Color("87818a")
			elif key=="stone_dark": tint=Color("555660")
			elif key=="ore": tint=Color("c6a96b")
	material_recipes[key]={"tint":tint,"kind":kind,"rough":rough,"metal":metal}
	var layer:=_layer_for(key,kind)
	material_layers[key]="existing_CC0_atlas_layer_%d" % layer if layer>=0 else "procedural:"+kind

func _material(key: String, tint: Color, kind: String, rough: float, metal := 0.0) -> void:
	var material_start:=Time.get_ticks_msec()
	var size := 256 if low else 512
	var layer:=_layer_for(key,kind)
	if layer>=0:
		_photo_material(key,tint,rough,metal,layer,size)
		material_build_ms+=Time.get_ticks_msec()-material_start
		return
	material_layers[key]="procedural:"+kind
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
			elif kind == "plaster": v*=.67; detail*=.28
			var h := v*.65 + detail*.35
			height[y*size+x] = h
			var gain := clampf(1.0 + v*.23 + detail*.105,.65,1.30)
			if illustrated:
				gain = lerpf(1.0, gain, .44)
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
	mat.normal_scale = .18 if illustrated else (.34 if kind == "plaster" else .72)
	mat.roughness = rough
	mat.roughness_texture = ImageTexture.create_from_image(rough_img)
	mat.metallic = metal
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_style_material(mat)
	materials[key] = mat
	texture_cpu_payload_bytes+=tex.get_data().size()+normal.get_data().size()+rough_img.get_data().size()
	unique_texture_maps+=3
	material_build_ms+=Time.get_ticks_msec()-material_start

func _photo_material(key:String,tint:Color,rough:float,metal:float,layer:int,size:int) -> void:
	var x:=posmod(layer,4)*512;var y:=int(layer/4)*512
	var rect:=Rect2i(x,y,512,512)
	var source:=atlas_color.get_region(rect)
	var ns:=atlas_normal.get_region(rect)
	source.resize(size,size,Image.INTERPOLATE_LANCZOS);ns.resize(size,size,Image.INTERPOLATE_LANCZOS)
	var tex:=Image.create(size,size,false,Image.FORMAT_RGB8)
	var nkey:="%d:%d" % [layer,size]
	var rkey:="%d:%d:%.5f" % [layer,size,rough]
	var need_n:=not normal_cache.has(nkey)
	var need_r:=not rough_cache.has(rkey)
	var normal:=Image.create(size,size,false,Image.FORMAT_RGB8) if need_n else null
	var rough_img:=Image.create(size,size,false,Image.FORMAT_RGB8) if need_r else null
	for yy in size:
		for xx in size:
			var c:=source.get_pixel(xx,yy)
			var lum:=c.r*.30+c.g*.59+c.b*.11
			var gain:=clampf(lum/.67,.25,1.45)
			if illustrated: gain=lerpf(1.0,gain,.38)
			if layer==0:
				# Smooth historic plaster carries broad age variation, not flat gray or procedural speckle.
				var u:=float(xx)/size;var v:=float(yy)/size
				gain*=.96+.035*sin(u*TAU*2.0+sin(v*TAU))+.025*cos(v*TAU*3.0+u*TAU)
			tex.set_pixel(xx,yy,Color(clampf(tint.r*gain,0,1),clampf(tint.g*gain,0,1),clampf(tint.b*gain,0,1)))
			var n:=ns.get_pixel(xx,yy)
			var nx:float=(n.r*2.-1.)*.78;var ny:float=(n.g*2.-1.)*.78
			var vec:=Vector3(nx,ny,sqrt(maxf(.04,1.-nx*nx-ny*ny))).normalized()
			if need_n:normal.set_pixel(xx,yy,Color(vec.x*.5+.5,vec.y*.5+.5,vec.z*.5+.5))
			var rr:=clampf(lerpf(rough,n.b,.65),.25,.99)
			if need_r:rough_img.set_pixel(xx,yy,Color(rr,rr,rr))
	tex.generate_mipmaps()
	texture_cpu_payload_bytes+=tex.get_data().size();unique_texture_maps+=1
	if need_n:
		normal.generate_mipmaps();normal_cache[nkey]=ImageTexture.create_from_image(normal)
		texture_cpu_payload_bytes+=normal.get_data().size();unique_texture_maps+=1
	else:shared_texture_map_reuses+=1
	if need_r:
		rough_img.generate_mipmaps();rough_cache[rkey]=ImageTexture.create_from_image(rough_img)
		texture_cpu_payload_bytes+=rough_img.get_data().size();unique_texture_maps+=1
	else:shared_texture_map_reuses+=1
	var mat:=StandardMaterial3D.new()
	mat.albedo_texture=ImageTexture.create_from_image(tex)
	mat.normal_enabled=true;mat.normal_texture=normal_cache[nkey];mat.normal_scale=.22 if illustrated else .72
	mat.roughness=rough;mat.roughness_texture=rough_cache[rkey];mat.metallic=metal
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;mat.texture_repeat=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	_style_material(mat)
	materials[key]=mat;material_layers[key]="existing_CC0_atlas_layer_%d" % layer

func _style_material(mat: StandardMaterial3D) -> void:
	if not illustrated: return
	mat.diffuse_mode=BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode=BaseMaterial3D.SPECULAR_TOON if mat.metallic>=.25 else BaseMaterial3D.SPECULAR_DISABLED
	mat.roughness=lerpf(mat.roughness,.66,.5)

func _batch(key: String) -> SurfaceTool:
	if not batches.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		batches[key] = st
	return batches[key]

func _face(key: String,a:Vector3,b:Vector3,c:Vector3,d:Vector3,n:Vector3, scale_uv:=1.0, shade:=Color.WHITE) -> void:
	var st := _batch(key)
	var us:=scale_uv
	if atlas_color!=null and material_layers.get(key,"").begins_with("existing_CC0_atlas_layer_"):
		us=.34 if key in ["wood","wood_dark","floor_wood","trim"] else (.23 if key in ["stone","stone_dark","mortar","ore"] else (.17 if key=="wall" else .80))
	var w := a.distance_to(b)*us
	var h := a.distance_to(d)*us
	var pts := [a,b,c,a,c,d]
	var uv := [Vector2(0,0),Vector2(w,0),Vector2(w,h),Vector2(0,0),Vector2(w,h),Vector2(0,h)]
	for i in 6:
		st.set_normal(n)
		st.set_uv(Vector2(uv[i].y,uv[i].x) if atlas_color!=null and key=="wood_dark" and w>h*2.0 else uv[i])
		st.set_color(shade)
		st.add_vertex(pts[i])
	triangle_count += 2

func _rock_face(key:String,a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> void:
	var st:=_batch(key)
	for p in [a,b,c,a,c,d]:
		var n:=Vector3(-p.x,-maxf(0.,p.y-2.15)*1.72,.10*sin(p.z*1.3)).normalized()
		var angle:=atan2(maxf(0.,p.y-2.55),p.x)
		var uv_y:float=2.55+angle*1.35
		if p.y<=2.55:uv_y=p.y if p.x>=0 else 2.55+PI*1.35+(2.55-p.y)
		st.set_normal(n)
		var us:=.55 if atlas_color!=null else 1.28
		st.set_uv(Vector2(p.z*us,uv_y*us))
		var tone:=.92+.075*sin(p.z*.48+p.y*1.7)*cos(p.x*.65)
		st.set_color(Color(tone,tone,tone))
		st.add_vertex(p)
	triangle_count+=2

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
	_support("floor",Vector2(0,-d*.5),Vector2(w,d),0.0)
	semantics["floor"] = key

func _support(id: String,c:Vector2,sz:Vector2,y:float) -> void:
	supports[id]={"rect":Rect2(c-sz*.5,sz),"y":y}

func _anchored(role:String,key:String,sid:String,c:Vector2,sz:Vector3,yaw:=0.0,block:=false) -> void:
	var sy:float=supports[sid].y
	var ext:=Vector2(absf(cos(yaw))*sz.x+absf(sin(yaw))*sz.z,absf(sin(yaw))*sz.x+absf(cos(yaw))*sz.z)
	placed.append({"role":role,"support":sid,"footprint":Rect2(c-ext*.5,ext),"bottom":sy,"block":block})
	_box(key,Vector3(c.x,sy+sz.y*.5,c.y),sz,block,yaw)

func _record_floor(role:String,c:Vector2,sz:Vector2) -> void:
	placed.append({"role":role,"support":"floor","footprint":Rect2(c-sz*.5,sz),"bottom":0.0,"block":true})

func _check_placement() -> Dictionary:
	var invalid:=0
	var overlap:=0
	for i in placed.size():
		var a:Dictionary=placed[i]
		if not supports.has(a.support): invalid+=1;continue
		var b:Dictionary=supports[a.support]
		if not (b.rect as Rect2).grow(.003).encloses(a.footprint) or absf(float(a.bottom)-float(b.y))>.003:invalid+=1
		for j in range(i):
			var q:Dictionary=placed[j]
			if q.support==a.support and (q.footprint as Rect2).grow(-.002).intersects((a.footprint as Rect2).grow(-.002)): overlap+=1
	return {"valid":invalid==0 and overlap==0,"supported_count":placed.size(),"support_surfaces":supports.size(),"unsupported_or_outside":invalid,"overlap_pairs":overlap}


func _light(at:Vector3, warm:bool, energy:float, reach:float) -> void:
	var l := OmniLight3D.new()
	l.position = at
	l.light_color = Color(1,.73,.39) if warm else Color(.66,.80,1.0)
	if illustrated:
		l.light_color=Color(1,.82,.55) if warm else Color(.58,.80,1.)
	l.light_energy=energy*(1.26 if illustrated else 1.0)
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
	_floor(w,d,"floor_wood" if atlas_color!=null else "wood_dark")
	var rows := 0 if atlas_color!=null else (14 if low else 25)
	for i in rows:
		var plank := w/rows
		_box("wood",Vector3(-w*.5+plank*(i+.5),.012,-d*.5),Vector3(plank-.014,.026,d-.04),false,0,Color.WHITE)
	# Structural shell has actual entry aperture, window opening, and solid ceiling.
	var door_w:=1.65; var door_h:=2.45
	semantics.merge({"wall":"plaster/wood trim", "ceiling":"wood joists and closed structural deck", "door":"wood jamb with clear actual portal", "window":"framed wall opening with daylight plane", "furniture":"floor/shelf/table anchored"},true)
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
	# Distant translucent-looking daylight insert outside the real frame; never an exit.
	_box("daylight",Vector3(w*.5+.23,(win_low+win_top)*.5,win_z),Vector3(.025,win_top-win_low,win_w),true)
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
		if profile.kind=="cabinet": _curio_cabinet(Vector3(-w*.5+.56,0,z0),2.35,2.75)
		else: _shelf(Vector3(-w*.5+.56,0,z0),2.35,2.75)
	# Plan table and side reader's bench, not a market/quest UI or reward.
	var side_z:=-d+4.4
	var sid:=_table(Vector3(w*.5-1.35,0,side_z),Vector2(1.45,2.20))
	var main_id:=_table(Vector3(0,0,-d+1.9),Vector2(2.5,.95))
	_anchored("open_ledger","paper",main_id,Vector2(-.48,-d+1.82),Vector3(.82,.04,.46),.04)
	_box("wood_dark",Vector3(-.48,.948,-d+1.82),Vector3(.022,.012,.43))
	for k in (4 if low else 8):
		var zz:=-d+1.64+.046*k
		for side in [-1.,1.]:_box("wood_dark",Vector3(-.48+side*.20,.95,zz),Vector3(.32,.005,.008))
	_anchored("folded_chart","paper",main_id,Vector2(.50,-d+1.75),Vector3(.60,.025,.33),-.10)
	_anchored("candle_base","brass",main_id,Vector2(1.0,-d+1.8),Vector3(.14,.036,.14))
	_candle(Vector3(1.0,.905,-d+1.8))
	_anchored("ink_box","wood_dark",sid,Vector2(w*.5-1.58,side_z-.42),Vector3(.29,.17,.25))
	_anchored("folded_record","paper",sid,Vector2(w*.5-1.20,side_z+.12),Vector3(.48,.027,.35))
	_anchored("candle_base","brass",sid,Vector2(w*.5-1.15,side_z-.62),Vector3(.15,.036,.15))
	_candle(Vector3(w*.5-1.15,.905,side_z-.62))
	# A closed storage chest and stool occupy side clearances, never the middle aisle.
	var chest:=Vector3(w*.5-1.05,0,-d+1.5)
	_record_floor("storage_chest",Vector2(chest.x,chest.z),Vector2(1.05,.68))
	_box("wood_dark",chest+Vector3(0,.50,0),Vector3(1.05,1.0,.68),true)
	_box("wood",chest+Vector3(0,.98,0),Vector3(1.13,.11,.74))
	for xx in [-.32,.32]: _box("iron",chest+Vector3(xx,.51,.35),Vector3(.07,.83,.02))
	var stool:=Vector3(-1.78,0,-d+2.25)
	_record_floor("reader_stool",Vector2(stool.x,stool.z),Vector2(.52,.52))
	_box("wood",stool+Vector3(0,.47,0),Vector3(.52,.09,.52),true)
	for xx in [-.17,.17]:
		for zz in [-.17,.17]: _box("wood_dark",stool+Vector3(xx,.22,zz),Vector3(.09,.45,.09))
	_light(Vector3(w*.5-.3,2.55,win_z),false,2.1,6.6)
	# Tiny carved archival trim and dark corner wood grain: no modern fixtures.
	for zz in [-1.0,-5.0,-9.0]:
		for s in [-1.0,1.0]: _box("wood_dark",Vector3(s*(w*.5-.13),h*.5,zz),Vector3(.15,h,.19))
	_light(Vector3(0,3.2,-2.4),true,.82,6.1)
	# Wall-hung study sheets in timber frames, simple chart lines are intentionally fictional.
	for i in 3:
		var xx:=-2.3+i*2.25
		_box("wood_dark",Vector3(xx,2.15,-d+.15),Vector3(1.30,1.04,.095))
		_box("paper",Vector3(xx,2.15,-d+.21),Vector3(1.19,.92,.017))
		if not low:
			for k in range(6):
				var yy:=1.79+k*.12
				_box("wood_dark",Vector3(xx+.03,yy,-d+.225),Vector3(.88-.07*(k%3),.012,.008))
	# Structural braces add a tapered wood silhouette above, not collision in passage.
	for s in [-1.,1.]:
		for zz in [-1.3,-5.0,-9.0]:
			_box("wood_dark",Vector3(s*(w*.5-.32),h-.48,zz),Vector3(.16,.58,.20),false,0.0)

func _shelf(at:Vector3,height:float,width:float) -> void:
	var depth:=.68
	_record_floor("bookcase",Vector2(at.x,at.z),Vector2(depth,width))
	_box("wood_dark",at+Vector3(-.25,height*.5,0),Vector3(.14,height,width),true)
	for z in [-width*.5,width*.5]: _box("wood_dark",at+Vector3(0,height*.5,z),Vector3(depth,height,.10),true)
	for i in 5:
		var y:=.16+float(i)*(height-.30)/4.0
		_box("wood",at+Vector3(0,y,0),Vector3(depth,.075,width))
		if i==4:continue
		var sid:="shelf_%d" % supports.size()
		_support(sid,Vector2(at.x,at.z),Vector2(depth,width),y+.0375)
		var nz := 10 if low else 20
		for k in nz:
			var z:=-width*.5+.13+float(k)*(width-.26)/nz
			var bh:=rng.randf_range(.25,.46)
			var spine:=width/float(nz)*.75
			var col:String=["book_red","book_blue","book_green","paper","wood_dark"][rng.randi()%5]
			_book(col,sid,Vector2(at.x+.17,at.z+z),bh,spine)
			
	# Whole shelf volume blocks movement even where book gaps exist.
	_block(at+Vector3(0,height*.5,0),Vector3(depth,height,width))

func _book(col:String,sid:String,c:Vector2,bh:float,spine:float) -> void:
	var sy:float=supports[sid].y
	placed.append({"role":"bound_book","support":sid,"footprint":Rect2(c-Vector2(.12,spine*.5),Vector2(.24,spine)),"bottom":sy,"block":false})
	if low:
		_box(col,Vector3(c.x,sy+bh*.5,c.y),Vector3(.24,bh,spine))
		_box("paper",Vector3(c.x-.09,sy+bh*.5,c.y),Vector3(.025,bh*.92,spine*.74))
		return
	_box("paper",Vector3(c.x-.017,sy+bh*.5,c.y),Vector3(.202,bh*.92,spine*.78))
	# Covers, page block and rounded leather band on each actual book.
	for s in [-1.,1.]:_box(col,Vector3(c.x,sy+bh*.5,c.y+s*(spine*.5-.007)),Vector3(.24,bh,.014))
	_box(col,Vector3(c.x+.104,sy+bh*.5,c.y),Vector3(.032,bh,spine))
	for q in [.18,.74]:_box("wood_dark",Vector3(c.x+.123,sy+bh*q,c.y),Vector3(.007,.014,spine*.83))
	if rng.randi()%4==0:_box("brass",Vector3(c.x+.124,sy+bh*.56,c.y),Vector3(.006,.018,spine*.5))

func _table(at:Vector3,sz:Vector2) -> String:
	_record_floor("work_table",Vector2(at.x,at.z),sz)
	_box("wood",at+Vector3(0,.86,0),Vector3(sz.x,.09,sz.y),true)
	for x in [-sz.x*.5+.1,sz.x*.5-.1]:
		for z in [-sz.y*.5+.10,sz.y*.5-.10]: _box("wood_dark",at+Vector3(x,.42,z),Vector3(.13,.84,.13))
	_box("wood_dark",at+Vector3(0,.42,0),Vector3(sz.x-.18,.10,.10))
	_block(at+Vector3(0,.45,0),Vector3(sz.x,.9,sz.y))
	var sid:="table_%d" % supports.size()
	_support(sid,Vector2(at.x,at.z),sz,.905)
	return sid

func _curio_cabinet(at:Vector3,height:float,width:float) -> void:
	var dep:=.72
	_record_floor("collection_cabinet",Vector2(at.x,at.z),Vector2(dep,width))
	_box("wood_dark",at+Vector3(-.25,height*.5,0),Vector3(.14,height,width),true)
	for z in [-width*.5,width*.5]: _box("wood_dark",at+Vector3(0,height*.5,z),Vector3(dep,height,.10),true)
	for i in 4:
		var y:=.20+i*(height-.3)/3.0
		_box("wood",at+Vector3(0,y,0),Vector3(dep,.085,width))
		if i==3:continue
		var sid:="cabinet_%d" % supports.size()
		_support(sid,Vector2(at.x,at.z),Vector2(dep,width),y+.0425)
		for k in 4:
			var z:=-width*.5+.35+k*(width-.70)/3.0
			var c:=Vector2(at.x+.04,at.z+z)
			if k%2==0:
				_anchored("ceramic_plinth","wood_dark",sid,c,Vector3(.34,.055,.34))
				var ps:="vessel_%d" % supports.size()
				_support(ps,c,Vector2(.34,.34),y+.0975)
				placed.append({"role":"collection_vessel","support":ps,"footprint":Rect2(c-Vector2(.17,.17),Vector2(.34,.34)),"bottom":y+.0975,"block":false})
				_lathe("ceramic",Vector3(c.x,y+.0975,c.y),[.11,.17,.14,.065,.09],[0.,.07,.20,.28,.31],10 if low else 18)
			else:
				_anchored("collection_box","wood",sid,c,Vector3(.30,.21,.34))
				_box("brass",Vector3(c.x+.153,y+.135,c.y),Vector3(.018,.075,.08))
	_block(at+Vector3(0,height*.5,0),Vector3(dep,height,width))

func _lathe(key:String,at:Vector3,r:Array,y:Array,segments:int) -> void:
	for i in range(r.size()-1):
		for k in segments:
			var a:=TAU*k/segments;var b:=TAU*(k+1)/segments
			var p0:=at+Vector3(cos(a)*float(r[i]),float(y[i]),sin(a)*float(r[i]))
			var p1:=at+Vector3(cos(b)*float(r[i]),float(y[i]),sin(b)*float(r[i]))
			var p2:=at+Vector3(cos(b)*float(r[i+1]),float(y[i+1]),sin(b)*float(r[i+1]))
			var p3:=at+Vector3(cos(a)*float(r[i+1]),float(y[i+1]),sin(a)*float(r[i+1]))
			var n:=Vector3(cos((a+b)*.5),.15,sin((a+b)*.5)).normalized()
			_face(key,p0,p1,p2,p3,n,2.8)

func _mine() -> void:
	var w:float=profile.width;var d:float=profile.depth;var h:float=profile.height
	_floor(w+.60,d,"stone_dark")
	semantics.merge({"wall":"rough stone tunnel surface", "ceiling":"continuous polygonal stone vault", "door":"existing tunnel mouth", "lighting":"warm shoring lamps", "furniture":"anchored inspection bench"},true)
	# Continuous adjacent rock sections use shared sampled vertices (no panel seams/flat wall slabs).
	var n:=20 if low else 38
	var seg:=d/float(n)
	var pts:Array=[]
	var half:=w*.5
	var arch_n:=8 if low else 16
	for i in range(n+1):
		var z:=-seg*i
		var ring:Array[Vector3]=[]
		for j in range(4):
			var y:=float(j)*2.55/3.0
			var x:=half+.15*sin(i*.89+j*1.7)+.07*cos(i*1.65+j*.8)
			ring.append(Vector3(x,y,z))
		for j in range(1,arch_n):
			var a:=PI*float(j)/arch_n
			var x:=cos(a)*(half+.13*sin(i*.7+j*.85))
			var y:=2.55+sin(a)*(h-2.55+.12*cos(i*.75+j*.83))
			ring.append(Vector3(x,y,z))
		for j in range(3,-1,-1):
			var y:=float(j)*2.55/3.0
			var x:=-half-.12*cos(i*.83+j*1.63)-.07*sin(i*1.4+j*.7)
			ring.append(Vector3(x,y,z))
		pts.append(ring)
	for i in n:
		for j in range(pts[i].size()-1):
			var a:Vector3=pts[i][j];var b:Vector3=pts[i+1][j];var c:Vector3=pts[i+1][j+1];var q:Vector3=pts[i][j+1]
			var inward:Vector3=(b-a).cross(q-a).normalized()
			if inward.dot(Vector3(-a.x,-maxf(0.,a.y-1.2),0))<0:inward=-inward
			_rock_face("stone",a,b,c,q)
		# collision stays on conservative inner envelope, safe despite ornamental irregularity
		for side in [-1.,1.]:_block(Vector3(side*(half-.02),1.4,-seg*(i+.5)),Vector3(.42,2.8,seg+.03))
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
		_rock(Vector3(x,.05,rng.randf_range(-d+.5,-.5)),rng.randf_range(.10,.22),"stone")
	# Modest copper-bearing mineral outcrops and wooden evidence bench on side, no reward state.
	for i in (8 if low else 22):
		var z:=-d+1.2+rng.randf_range(0,2.0)
		_rock(Vector3(w*.5-.20,rng.randf_range(.40,1.65),z),rng.randf_range(.09,.19),"ore")
	_record_floor("inspection_bench",Vector2(-1.64,-d+1.4),Vector2(.70,1.32))
	_box("wood",Vector3(-1.64,.43,-d+1.4),Vector3(.70,.86,1.32),true)
	_support("bench",Vector2(-1.64,-d+1.4),Vector2(.70,1.32),.86)
	_anchored("ore_sample","ore","bench",Vector2(-1.62,-d+1.3),Vector3(.35,.16,.29))

func _rock(at:Vector3,r:float,key:String) -> void:
	var n:=5 if low else 8
	var ring:Array[Vector3]=[]
	for i in n:
		var a:=TAU*i/n
		var rr:=r*rng.randf_range(.65,1.25)
		ring.append(at+Vector3(cos(a)*rr,-r*.20,sin(a)*rr))
	var top:=at+Vector3(r*.08,r*.54,-r*.12)
	var bottom:=at-Vector3.UP*r*.25
	var st:=_batch(key)
	for i in n:
		for tri in [[ring[i],ring[(i+1)%n],top],[ring[(i+1)%n],ring[i],bottom]]:
			var norm:Vector3=(tri[1]-tri[0]).cross(tri[2]-tri[0]).normalized()
			for v in tri:
				st.set_normal(norm);st.set_uv(Vector2(v.x,v.z)*2.0+Vector2(v.y,v.y));st.set_color(Color.WHITE);st.add_vertex(v)
			triangle_count+=1

func _finish_meshes() -> void:
	var digest:=HashingContext.new()
	digest.start(HashingContext.HASH_SHA256)
	for key: String in batches:
		var st: SurfaceTool = batches[key]
		st.generate_tangents()
		var mi := MeshInstance3D.new()
		mi.name = "Material_"+key
		mi.mesh=st.commit()
		var arrays:=mi.mesh.surface_get_arrays(0)
		var verts:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		actual_triangle_count+=int((indices.size() if not indices.is_empty() else verts.size())/3)
		vertex_count+=verts.size()
		mesh_cpu_payload_bytes+=verts.size()*12+indices.size()*4
		var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL];mesh_cpu_payload_bytes+=normals.size()*12
		var tangents:PackedFloat32Array=arrays[Mesh.ARRAY_TANGENT];mesh_cpu_payload_bytes+=tangents.size()*4
		var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR];mesh_cpu_payload_bytes+=colors.size()*16
		digest.update(key.to_utf8_buffer());digest.update(verts.to_byte_array())
		var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV];digest.update(uv.to_byte_array());mesh_cpu_payload_bytes+=uv.size()*8
		if not materials.has(key):
			var recipe:Dictionary=material_recipes[key]
			_material(key,recipe.tint,recipe.kind,recipe.rough,recipe.metal)
		var mat: StandardMaterial3D = materials[key]
		mat.vertex_color_use_as_albedo=true
		mi.material_override=mat
		add_child(mi)
		draw_batches+=1
	geometry_fingerprint=digest.finish().hex_encode()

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
