extends Node2D
## Standalone layer animation. Uses 1920x1080 plates; caller owns fixed card/HUD.
## No scene-tree timers, gameplay effects, RNG side effects or external state.
const IDS := ["relic", "mineral", "zoology", "botany", "site", "geography", "military"]
const CARD_CENTER := Vector2(576, 540)
const CANVAS := Vector2(1920, 1080)
const UNVEIL_AT := 1.25
const FINISH_AT := 2.8
const AMBIENT_LOOP_SECONDS := 6.0
const PROFILES = {
	"relic": {"tint": Color(0.81,0.59,0.34), "fog": 0.13, "wind": 1.3, "fall": 360.0, "kind": 0},
	"mineral": {"tint": Color(0.69,0.65,0.52), "fog": 0.10, "wind": 0.6, "fall": 270.0, "kind": 0},
	"zoology": {"tint": Color(0.76,0.89,0.87), "fog": 0.16, "wind": 1.0, "fall": 280.0, "kind": 1},
	"botany": {"tint": Color(0.78,0.86,0.47), "fog": 0.07, "wind": 0.65, "fall": 70.0, "kind": 2},
	"site": {"tint": Color(0.98,0.69,0.40), "fog": 0.16, "wind": 2.2, "fall": 180.0, "kind": 0},
	"geography": {"tint": Color(0.78,0.87,0.94), "fog": 0.12, "wind": 1.8, "fall": 130.0, "kind": 1},
	"military": {"tint": Color(1.0,0.53,0.22), "fog": 0.04, "wind": 0.8, "fall": 430.0, "kind": 3}
}
var category := "relic"
var reduce_motion := false
var background_only := false
var bg: Sprite2D
var bg_material: ShaderMaterial
var fg: Sprite2D
var foreground_pivot: Node2D
var mist: ColorRect
var mist_material: ShaderMaterial
var upper: Node2D
var fg_material: ShaderMaterial
var dots: Array[Vector3] = []
var elapsed := 0.0
var profile: Dictionary = {}

func _ready() -> void:
	# Layer order: background, ambient atmosphere, then fixed-card host layer, then
	# foreground and particles. Caller adds card to this host using add_child().
	bg = Sprite2D.new()
	bg.position = CANVAS * 0.5
	bg_material = ShaderMaterial.new()
	var bs := Shader.new()
	bs.code = """shader_type canvas_item;
render_mode unshaded;
uniform float gain=1.;
uniform vec2 light_pos=vec2(.1,.3);
uniform vec2 light_radius=vec2(.17,.28);
void fragment(){
  vec4 c=texture(TEXTURE,UV);
  vec2 d=(UV-light_pos)/light_radius;
  float local_light=exp(-dot(d,d))* (1.-smoothstep(.18,.36,UV.x));
  COLOR=vec4(c.rgb*(1.+(gain-1.)*local_light),c.a);
}"""
	bg_material.shader = bs
	bg.material = bg_material
	add_child(bg)
	mist = ColorRect.new()
	mist.size = CANVAS
	mist.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mist_material = ShaderMaterial.new()
	var fs := Shader.new()
	fs.code = """shader_type canvas_item;
render_mode unshaded;
uniform float phase = 0.0;
uniform float strength = 0.1;
uniform float wind = 1.0;
uniform vec4 tint : source_color = vec4(1.);
void fragment(){
  vec2 p=UV*vec2(3.8,7.0);
  float arc=phase*1.0471975512;
  p-=vec2(.22*wind*sin(arc),.03*wind*cos(arc));
  // Advected phase waves: profile wind changes drift amplitude, but period stays six seconds.
  float a=sin(p.x*2.3+sin(p.y*1.9-arc)+arc)+sin(p.y*3.3+p.x*.9-arc)+sin(p.x*4.2-p.y*1.2+arc*2.);
  a=smoothstep(-1.2,2.1,a);
  float height=smoothstep(.24,.96,UV.y);
  float quiet=1.-.6*smoothstep(.54,.86,UV.x);
  COLOR=vec4(tint.rgb,strength*a*height*quiet);
}"""
	mist_material.shader = fs
	mist.material = mist_material
	add_child(mist)
	# Host always uses base coordinates; card stays legible when background moves.
	upper = Node2D.new()
	upper.name = "FixedCardHost"
	add_child(upper)
	foreground_pivot = Node2D.new()
	foreground_pivot.position = CARD_CENTER
	add_child(foreground_pivot)
	fg = Sprite2D.new()
	fg.centered = false
	fg.position = -CARD_CENTER
	fg_material = ShaderMaterial.new()
	var vs := Shader.new()
	vs.code = """shader_type canvas_item;
render_mode unshaded;
uniform float phase=0.;
uniform float amp=0.;
uniform float opacity=1.;
void fragment(){
  vec2 p=UV;
  p.x+=amp*pow(1.-UV.y,1.6)*sin(phase*1.7+UV.y*14.+UV.x*6.);
  vec4 c=texture(TEXTURE,clamp(p,vec2(0.),vec2(1.)));
  COLOR=vec4(c.rgb,c.a*opacity);
}"""
	fg_material.shader = vs
	fg.material = fg_material
	foreground_pivot.add_child(fg)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1517
	for i in range(32):
		dots.append(Vector3(rng.randf(),rng.randf(),rng.randf()))
	set_category(category)

func set_category(value: String) -> bool:
	if not value in IDS:
		return false
	category = value
	profile = PROFILES[value]
	var bg_path := "res://assets/reveal/%s_bg.webp" % value
	var fg_path := "res://assets/reveal/%s_fg.webp" % value
	if not ResourceLoader.exists(bg_path) or not ResourceLoader.exists(fg_path):
		return false
	bg.texture = load(bg_path)
	fg.texture = load(fg_path)
	mist_material.set_shader_parameter("tint", profile["tint"])
	mist_material.set_shader_parameter("wind", profile["wind"])
	# Exact plate-specific far-left flame loci, with softly bounded light spill.
	var lamp_pos := Vector2(.10,.30)
	if value=="mineral": lamp_pos=Vector2(.045,.53)
	if value=="military": lamp_pos=Vector2(.158,.72)
	bg_material.set_shader_parameter("light_pos",lamp_pos)
	set_time(0.0)
	return true

func set_reduced_motion(value: bool) -> void:
	reduce_motion = value
	set_time(elapsed)

func set_background_only(value: bool) -> void:
	background_only=value
	upper.visible=not value
	foreground_pivot.visible=not value
	set_time(elapsed)

func timeline(t: float) -> Dictionary:
	var p := clampf((t-UNVEIL_AT)/(FINISH_AT-UNVEIL_AT),0.,1.)
	var q := smoothstep(0.,1.,p)
	var pos := CARD_CENTER
	var rot := 0.
	var sz := 1.
	var bend := 0.
	var zoom := 1.
	var drift := Vector2.ZERO
	var opacity := 1.-q
	var light := 1.
	if not reduce_motion:
		var arc := t*TAU/AMBIENT_LOOP_SECONDS
		zoom = 1.045 + .008*cos(arc)
		drift = Vector2(13.*sin(arc), 7.*cos(arc))
		# Cloaking plates wait until unveil so the verified opaque rectangle remains
		# exact. Rock and dirt are single plates: shake and drop, not fake splitting.
		if category == "relic" or category == "mineral":
			var pulse := sin(p*PI)*exp(-p*1.8)
			pos.x += 21.*pulse*sin(p*34.)
			pos.y += float(profile["fall"])*q
			rot = .055*pulse*sin(p*23.)
		elif category == "zoology":
			bend = .004*(1.-q)
			pos.y += float(profile["fall"])*q
		elif category == "botany":
			bend = .0025*(1.-q)
			sz = 1.+.18*q # single plate opens by expanding; no claim of separate vines
			pos.y += float(profile["fall"])*q
		elif category == "site" or category == "geography":
			pos.y += float(profile["fall"])*q
			pos.x += 45.*q if category == "site" else -55.*q
		elif category == "military":
			rot = .32*q # crossed swords are one plate; no fake independent movement
			pos.y += float(profile["fall"])*q
		if category in ["relic", "mineral", "military"]:
			light = 1.0 + .025*sin(arc*5.)+.012*sin(arc*9.)
	return {"p":p,"q":q,"pos":pos,"rot":rot,"sz":sz,"bend":bend,"zoom":zoom,"drift":drift,"opacity":opacity,"light":light}

func set_time(t: float) -> void:
	elapsed=maxf(t,0.)
	var s := timeline(elapsed)
	bg.scale = Vector2.ONE*float(s["zoom"])
	bg.position = CANVAS*.5+Vector2(s["drift"])
	# Brightness stays stable for the whole plate; only lamp/fire region flickers.
	bg.self_modulate = Color.WHITE
	bg_material.set_shader_parameter("gain",s["light"])
	foreground_pivot.position = s["pos"]
	foreground_pivot.rotation = s["rot"]
	foreground_pivot.scale = Vector2.ONE*float(s["sz"])
	fg_material.set_shader_parameter("phase",elapsed)
	fg_material.set_shader_parameter("amp",s["bend"])
	fg_material.set_shader_parameter("opacity",s["opacity"])
	mist.visible = not reduce_motion
	mist_material.set_shader_parameter("phase",elapsed)
	mist_material.set_shader_parameter("strength", profile["fog"])
	queue_redraw_particles()

# Particles are a single cheap draw layer, not GPUParticles texture allocations.
# _draw on a separate child placed atop FG via signal.
var dust_layer: Node2D
func queue_redraw_particles() -> void:
	if dust_layer == null:
		dust_layer=Node2D.new()
		add_child(dust_layer)
		dust_layer.draw.connect(_draw_particles)
	dust_layer.visible=not reduce_motion
	if dust_layer.visible: dust_layer.queue_redraw()
func _draw_particles() -> void:
	if reduce_motion: return
	var kind: int = profile["kind"]
	var tint: Color = profile["tint"]
	var p := float(timeline(elapsed)["p"])
	var burst := sin(p*PI)
	# 20 ambience sprites and up to 12 release particles, all deterministic.
	for i in range(32):
		var r := dots[i]
		var release := i>=20
		if release and (background_only or burst<=0.): continue
		var x: float
		var y: float
		var opacity: float
		if release:
			var angle := r.x*TAU
			var radial := 25.+p*(90.+r.y*160.)
			x=CARD_CENTER.x+cos(angle)*radial
			y=CARD_CENTER.y+sin(angle)*radial+140.*p*p
			opacity=.40*burst
		else:
			var arc := elapsed*TAU/AMBIENT_LOOP_SECONDS + r.z*TAU
			x=r.x*CANVAS.x+28.*float(profile["wind"])*sin(arc)
			y=r.y*CANVAS.y+18.*cos(arc*2.)
			opacity=.13*(.6+.4*sin(arc))
		var c:=Color(tint.r,tint.g,tint.b,opacity*(.45 if x>CANVAS.x*.56 else 1.0))
		var radius:=1.3+r.z*(4.0 if kind==0 else 2.4)
		dust_layer.draw_circle(Vector2(x,y),radius,c)
		if kind==3:
			dust_layer.draw_circle(Vector2(x,y),radius*2.,Color(c.r,c.g,c.b,c.a*.20))
