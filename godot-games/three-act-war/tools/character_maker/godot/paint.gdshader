shader_type spatial;
render_mode cull_disabled;
// 원화 느낌: 금속·천·살을 그림 색으로, 빛은 부드럽게
uniform sampler2D cap : source_color, filter_linear;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float two = 0.0;
uniform float grain = 1.0;
uniform float capk = 1.0;
uniform float gain = 1.0;
uniform float back = 0.0;
varying vec3 vc;
void vertex() { vc = COLOR.rgb / 0.77; }
void fragment() {
	vec3 n = NORMAL;
	vec2 m = vec2(n.x, -n.y) * 0.485 + 0.5;
	vec3 base;
	float ao = vc.g;
	if (two > 0.5) { base = mix(texture(tex, UV2).rgb, texture(tex, UV).rgb, smoothstep(0.1, 0.9, vc.r)); ao = 1.0; }
	else base = texture(tex, UV).rgb;
	float b = (texture(brush, UV * 0.55).r - 0.5) * grain;
	ALBEDO = base * tint * mix(vec3(1.0), texture(cap, m).rgb, capk) * mix(ao * ao, ao, 0.4) * (1.0 + b * 0.9) * gain;
	if (!FRONT_FACING) ALBEDO = mix(vec3(0.022, 0.018, 0.030), ALBEDO * 0.55, back);
	ROUGHNESS = 1.0; SPECULAR = 0.0;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	w = smoothstep(0.12, 0.92, w);
	DIFFUSE_LIGHT += w * mix(0.45, 1.0, ATTENUATION) * LIGHT_COLOR / PI;
}
