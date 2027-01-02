shader_type spatial;
render_mode cull_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.6, 0.3);
uniform vec3 base : source_color = vec3(0.4, 0.3, 0.2);
uniform float k = 0.0;
uniform sampler2D tex : source_color, hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec2 uvs = vec2(1.0);
varying vec3 wp;
float h(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 77.7))) * 45758.5); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h(i), h(i + vec3(1,0,0)), f.x), mix(h(i + vec3(0,1,0)), h(i + vec3(1,1,0)), f.x), f.y), mix(mix(h(i + vec3(0,0,1)), h(i + vec3(1,0,1)), f.x), mix(h(i + vec3(0,1,1)), h(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float v = n3(wp * 14.0) * 0.65 + n3(wp * 41.0) * 0.35;
	float e = v - k * 1.15;
	if (e < 0.0) discard;
	ALBEDO = base * texture(tex, UV * uvs).rgb;
	EMISSION = tint * smoothstep(0.035, 0.0, e) * 1.6 * step(0.001, k);
	ROUGHNESS = 0.8;
}
