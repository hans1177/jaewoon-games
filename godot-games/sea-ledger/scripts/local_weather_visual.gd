class_name LocalWeatherVisual
extends RefCounted
## Rendering-only local weather. Never changes voyage wind, time, RNG, height
## waves or buoyancy. Clear retains the existing scene look.
static func preset(weather_id: String) -> Dictionary:
	var p := {
		"sky_top": Color(.30,.48,.72), "sky_horizon": Color(.93,.80,.62),
		"ground_horizon": Color(.70,.66,.60), "ground_bottom": Color(.12,.20,.26),
		"fog_color": Color(.86,.80,.72), "fog_density": .0009,
		"ambient": .45, "sun_color": Color(1,.92,.80), "sun_energy": 1.7,
		"ripple_depth": .55, "water_roughness": .05
	}
	match weather_id:
		"tail":
			p.merge({"ripple_depth":.65, "water_roughness":.07}, true)
		"head":
			p.merge({"ripple_depth":.70, "water_roughness":.08}, true)
		"calm":
			p.merge({"ripple_depth":.35, "water_roughness":.04}, true)
		"rain":
			p.merge({"sky_top":Color(.38,.46,.54),"sky_horizon":Color(.64,.68,.70),
				"ground_horizon":Color(.53,.58,.60),"ground_bottom":Color(.13,.19,.23),
				"fog_color":Color(.56,.63,.68),"fog_density":.0035,
				"ambient":.55,"sun_color":Color(.82,.87,.93),"sun_energy":.75,
				"ripple_depth":.75,"water_roughness":.10},true)
		"storm":
			p.merge({"sky_top":Color(.18,.24,.32),"sky_horizon":Color(.43,.49,.56),
				"ground_horizon":Color(.37,.42,.47),"ground_bottom":Color(.09,.13,.18),
				"fog_color":Color(.43,.49,.55),"fog_density":.006,
				"ambient":.43,"sun_color":Color(.68,.76,.87),"sun_energy":.40,
				"ripple_depth":.90,"water_roughness":.15},true)
	return p

static func apply(weather_id: String, environment: Environment, sun: DirectionalLight3D, ocean: ShaderMaterial) -> void:
	var p := preset(weather_id)
	if environment != null and environment.sky != null and environment.sky.sky_material is ProceduralSkyMaterial:
		var sky := environment.sky.sky_material as ProceduralSkyMaterial
		sky.sky_top_color = p.sky_top
		sky.sky_horizon_color = p.sky_horizon
		sky.ground_horizon_color = p.ground_horizon
		sky.ground_bottom_color = p.ground_bottom
		environment.fog_light_color = p.fog_color
		environment.fog_density = p.fog_density
		environment.ambient_light_energy = p.ambient
	if sun != null:
		sun.light_color = p.sun_color
		sun.light_energy = p.sun_energy
	if ocean != null:
		ocean.set_shader_parameter("ripple_depth",p.ripple_depth)
		ocean.set_shader_parameter("water_roughness",p.water_roughness)
