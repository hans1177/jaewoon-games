class_name ContinuousVfx
extends Node3D
## Reusable semantic continuous environment effect renderer. Pure visuals.

const CATALOG := "res://data/continuous_fx_presets.json"
const FX_SHADER = preload("res://shaders/continuous_fx.gdshader")
var active_key := ""
var _catalog: Dictionary = {}
var _layers: Array[MultiMeshInstance3D] = []
var particle_total := 0
var _frustum := Vector2.ZERO

func _ready() -> void:
	var f := FileAccess.open(CATALOG, FileAccess.READ)
	if f:
		var data = JSON.parse_string(f.get_as_text())
		if data is Dictionary and int(data.get("schema", 0)) == 1:
			_catalog = data.get("presets", {})

func configure(event: String, mobile: bool, gfx: String, reduced: bool) -> void:
	var tier := "minimum" if gfx == "minimum" else ("mobile" if mobile else "desktop")
	var key := "%s:%s:%s" % [event,tier,reduced]
	if key == active_key: return
	active_key = key
	for child in _layers:
		remove_child(child)
		child.queue_free()
	_layers.clear()
	particle_total = 0
	_frustum = Vector2.ZERO
	var preset: Dictionary = _catalog.get(event, {})
	for l in preset.get("layers", []):
		var count := int(l.reduced_count if reduced else l.count[tier])
		if count <= 0: continue
		var material := ShaderMaterial.new()
		material.shader = FX_SHADER
		for name in ["opacity", "lifetime", "speed"]:
			material.set_shader_parameter(name, float(l[name]))
		for pair in [["dims","size"],["depth_range","depth"],["direction","direction"],["fade","fade"]]:
			var a: Array = l[pair[1]]
			material.set_shader_parameter(pair[0], Vector2(float(a[0]),float(a[1])))
		material.set_shader_parameter("tint", Color(l.color))
		material.set_shader_parameter("veil", l.shape == "veil")
		material.set_shader_parameter("mist", l.texture == "mist_noise")
		material.set_shader_parameter("drifting", l.motion == "drift")
		material.set_shader_parameter("reduced", reduced)
		var mesh := QuadMesh.new()
		mesh.size = Vector2.ONE
		mesh.material = material
		var multi := MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.use_custom_data = true
		multi.mesh = mesh
		multi.instance_count = count
		var rng := RandomNumberGenerator.new()
		rng.seed = 417 + hash(event + str(_layers.size()))
		for i in count:
			multi.set_instance_transform(i,Transform3D.IDENTITY)
			multi.set_instance_custom_data(i,Color(rng.randf(),rng.randf(),rng.randf(),rng.randf()))
		var layer := MultiMeshInstance3D.new()
		layer.multimesh = multi
		layer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		layer.custom_aabb = AABB(Vector3(-100,-100,-85),Vector3(200,200,85))
		add_child(layer)
		_layers.append(layer)
		particle_total += count

func camera_frustum(camera: Camera3D) -> void:
	var rect := camera.get_viewport().get_visible_rect().size
	if rect.y <= 0: return
	var aspect := rect.x / rect.y
	var tan_fov := tan(deg_to_rad(camera.fov)*.5)
	var frustum := Vector2(tan_fov*aspect,tan_fov) if camera.keep_aspect == Camera3D.KEEP_HEIGHT else Vector2(tan_fov,tan_fov/aspect)
	if frustum.is_equal_approx(_frustum): return
	_frustum = frustum
	for layer in _layers:
		var mat: ShaderMaterial = layer.multimesh.mesh.material
		mat.set_shader_parameter("frustum",frustum)

## Never invent a forecast: only explicit authored cinema states or existing local/departure weather.
static func route(local: String, cinematic: String, helm: bool, departure: String) -> String:
	if cinematic in ["storm","battle_storm"]:return "storm"
	if cinematic == "battle_rain": return "rain"
	if cinematic == "battle_fog": return "fog"
	if helm: return departure if departure in ["rain","storm","head","tail"] else ""
	if cinematic in ["", "walk", "port"]:
		return local if local in ["rain","storm"] else ""
	return ""
