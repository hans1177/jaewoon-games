extends RefCounted
## Developer-only existing environment material staging. No runtime caller.
## Source node, mesh, transforms, MultiMesh data, collision, weather and placement untouched.
## Ocean and sky deliberately excluded: ocean CPU water height is time-coupled;
## sky is a deliberately static photo. This recipe never advances gameplay simulation.
const ALLOWED := [
	"res://shaders/photo_tree.gdshader", "res://shaders/photo_leaf.gdshader",
	"res://shaders/foliage.gdshader", "res://shaders/stream.gdshader",
	"res://shaders/river.gdshader", "res://shaders/surf.gdshader"
]
const TREE := "res://shaders/photo_tree.gdshader"
const LEAF := "res://shaders/photo_leaf.gdshader"
static func _finite_unit(x:Variant)->bool:
	return (x is float or x is int) and is_finite(float(x)) and float(x)>=0.0 and float(x)<=1.0

static func stage_material(source:ShaderMaterial, phase:float=0.0, crown_strength:float=1.0)->Dictionary:
	if source==null or source.shader==null or source.shader.resource_path not in ALLOWED:return {"decision":"HOLD_NOT_ACTIVE_ENVIRONMENT_SHADER"}
	if not is_finite(phase) or phase < 0.0 or not _finite_unit(crown_strength):return {"decision":"HOLD_INVALID_PHASE_OR_STRENGTH"}
	var expected:Shader=load(source.shader.resource_path)
	if expected==null or source.shader.code!=expected.code:return {"decision":"HOLD_NATIVE_SHADER_CHANGED"}
	# Keep every existing texture and shading operation. The ambient phase
	# is explicit rather than implicit TIME; wind_bend still receives live push.
	var code:=expected.code
	if not code.contains("TIME") or code.count("shader_type spatial;")!=1:return {"decision":"HOLD_NATIVE_SHADER_ANCHOR_CHANGED"}
	code=code.replace("TIME","vibe_phase")
	code=code.replace("shader_type spatial;","shader_type spatial;\nuniform float vibe_phase = 0.0;")
	var is_tree:=source.shader.resource_path==TREE
	if is_tree:
		var old_lean:="float lean = UV.y < 0.5 ? (0.004 + 0.022 * smoothstep(0.4, 0.86, g)) * (1.0 + 0.4 * sin(vibe_phase * 1.9 + o.x)) : 0.0;"
		var old_vertex:="vec3(0.82 * lean, 1.0, 0.57 * lean)"
		var old_uv:="vec2 uv = UV + vec2(sin(vibe_phase * 2.3 + wp.x * 1.7 + UV.y * 24.0), cos(vibe_phase * 1.9 + wp.z * 1.5 + UV.x * 22.0)) * 0.0011 * (1.0 - UV.y);"
		if code.count(old_lean)!=1 or code.count(old_vertex)!=1 or code.count(old_uv)!=1 or code.count("varying flat float yaw;")!=1:return {"decision":"HOLD_NATIVE_TREE_ANCHOR_CHANGED"}
		# A current native tree is a four-vertex photo billboard. The old
		# entire-height shear bends its trunk as well as crown. Keep its
		# root/quad fixed and warp only upper photo UVs within a measured
		# bounded margin. Camera projection makes sway directional.
		code=code.replace("varying flat float yaw;","uniform float vibe_crown_strength = 1.0;\nvarying flat float vibe_crown_shift;\nvarying flat float yaw;")
		code=code.replace(old_lean,"float lean = (0.004 + 0.012 * smoothstep(0.4, 0.86, g)) * sin(vibe_phase * 1.9 + o.x * 0.36 + o.z * 0.21); vibe_crown_shift = clamp(lean * dot(vec2(v.y, -v.x), vec2(0.82, 0.57)) * k / max(wd, 0.1), -0.012, 0.012) * vibe_crown_strength;")
		code=code.replace(old_vertex,"vec3(0.0, 1.0, 0.0)")
		code=code.replace(old_uv,"float crown = smoothstep(0.32, 0.82, 1.0 - UV.y); float edge_hold = smoothstep(0.004, 0.045, UV.x) * (1.0 - smoothstep(0.955, 0.996, UV.x)); vec2 uv = UV + (vec2(-vibe_crown_shift, 0.0) + vec2(sin(vibe_phase * 2.3 + wp.x * 1.7 + UV.y * 24.0), cos(vibe_phase * 1.9 + wp.z * 1.5 + UV.x * 22.0)) * 0.0011 * vibe_crown_strength) * crown * edge_hold;")
	var sh:=Shader.new()
	sh.code=code
	var staged:ShaderMaterial=source.duplicate()
	staged.shader=sh
	var uniforms:Dictionary={}
	for p in expected.get_shader_uniform_list():
		var value:Variant=source.get_shader_parameter(p.name)
		if value!=null:
			staged.set_shader_parameter(p.name,value)
			uniforms[p.name]=value
	staged.set_shader_parameter("vibe_phase",phase)
	if is_tree:staged.set_shader_parameter("vibe_crown_strength",crown_strength)
	return {"decision":"STAGED_ENVIRONMENT_MATERIAL_ONLY","source":source,"candidate":staged,"shaderPath":expected.resource_path,"sourceUniforms":uniforms,"phase":phase,"crownStrength":crown_strength,"newDraws":0,"newTriangles":0,"newTextureFetches":0,"noActivation":true}

static func stage_nodes(nodes:Array, phase:float=0.0, crown_strength:float=1.0)->Dictionary:
	# Caller must supply the current native environment nodes. Only existing
	# actual overrides from the allow-list are eligible, never arbitrary slots.
	var materials:Dictionary={}
	var rows:Array=[]
	for n in nodes:
		if not n is GeometryInstance3D or not n.material_override is ShaderMaterial:continue
		var source:ShaderMaterial=n.material_override
		if source.shader==null or source.shader.resource_path not in ALLOWED:continue
		var key:=source.get_instance_id()
		if not materials.has(key):
			var r:=stage_material(source,phase,crown_strength)
			if r.decision!="STAGED_ENVIRONMENT_MATERIAL_ONLY":return r
			materials[key]=r
		rows.append({"node":n,"source":source,"candidate":materials[key].candidate})
	if rows.is_empty():return {"decision":"HOLD_NO_CURRENT_ENVIRONMENT_SLOT"}
	return {"decision":"STAGED_ENVIRONMENT_NODES_ONLY","rows":rows,"materials":materials.values(),"nodeCount":rows.size(),"materialCount":materials.size(),"newDraws":0,"newTriangles":0,"newTextureFetches":0,"sourceUnchanged":true,"noActivation":true}

static func set_phase(stage:Dictionary,phase:float,reduced:bool=false,frozen_phase:float=0.0)->bool:
	if stage.get("decision")!="STAGED_ENVIRONMENT_NODES_ONLY" or not is_finite(phase) or phase<0.0 or not is_finite(frozen_phase) or frozen_phase<0.0:return false
	for row in stage.materials:
		var m:ShaderMaterial=row.candidate
		m.set_shader_parameter("vibe_phase", frozen_phase if reduced else phase)
		# Preserve source grass contact push, even when ambient time freezes.
		if row.shaderPath in [TREE, LEAF, "res://shaders/foliage.gdshader"]:
			var push:Variant=row.source.get_shader_parameter("push")
			if push!=null:m.set_shader_parameter("push",push)
		if row.shaderPath==TREE:
			m.set_shader_parameter("vibe_crown_strength",0.0 if reduced else row.crownStrength)
	return true
