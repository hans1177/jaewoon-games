extends RefCounted
## Separate candidate dependent on environment_motion_composer.gd.
## Exact same crown edge fade, algebraic symmetry; other shader code unchanged.
const Base=preload("res://tools/environment_motion_composer.gd")
const EDGE_OLD:="smoothstep(0.004, 0.045, UV.x) * (1.0 - smoothstep(0.955, 0.996, UV.x))"
const EDGE_FAST:="smoothstep(0.004, 0.045, min(UV.x, 1.0 - UV.x))"
static func stage_nodes(nodes:Array,phase:float=0.0,crown_strength:float=1.0)->Dictionary:
	var stage:=Base.stage_nodes(nodes,phase,crown_strength)
	if stage.decision!="STAGED_ENVIRONMENT_NODES_ONLY":return stage
	var trees:=0
	for row in stage.materials:
		if row.shaderPath!=Base.TREE:continue
		var mat:ShaderMaterial=row.candidate
		var sh:Shader=mat.shader
		if sh.code.count(EDGE_OLD)!=1:return {"decision":"HOLD_NATIVE_CROWN_MASK_CHANGED"}
		var values:Dictionary={}
		for p in sh.get_shader_uniform_list():
			var v:Variant=mat.get_shader_parameter(p.name)
			if v!=null:values[p.name]=v
		# The left and right ramps never overlap: either factor is exactly
		# one, except the relevant edge. Smoothstep of nearest edge is
		# analytically equivalent for all UV.x (floating round-off possible).
		sh.code=sh.code.replace(EDGE_OLD,EDGE_FAST)
		for k in values:mat.set_shader_parameter(k,values[k])
		trees+=1
	stage["optimizedTreeMaterials"]=trees
	stage["edgeMaskReducedSmoothsteps"]=1
	return stage
static func set_phase(stage:Dictionary,phase:float,reduced:bool=false,frozen_phase:float=0.0)->bool:
	return Base.set_phase(stage,phase,reduced,frozen_phase)
