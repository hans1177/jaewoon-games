// 바위·해안 둘레에 밀려와 부서지는 흰 파도: 안쪽에서 밖으로 번졌다 사라지기를 되풀이
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform float inner = 0.7;
float h(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y); }
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p) + (h(wp.xz * 0.09) - 0.5) * 0.16;
	float lace = h(wp.xz * 0.55 + TIME * 0.12) * 0.55 + h(wp.xz * 1.6 - TIME * 0.2) * 0.45;
	float w = 0.5 + 0.5 * sin(TIME * 0.9 - r * 26.0 + h(wp.xz * 0.05) * 6.0);
	float band = smoothstep(inner - 0.10, inner + 0.02, r) * smoothstep(1.0, inner + 0.04, r);
	ALBEDO = vec3(0.94, 0.97, 0.98); ALPHA = clamp(band * smoothstep(0.42, 0.72, lace * (0.55 + 0.75 * w)) * 0.9, 0.0, 0.85);
}
