shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform float mode = 0.0;   // 0 땅 갈라짐, 1 오르는 빛
uniform vec3 tint : source_color = vec3(1.0);
uniform float k = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5); }
float n2(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
void vertex() {
	if (mode > 1.5) {   // 늘 화면을 본다
		vec3 o = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		vec3 w = o + INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.z;
		MODELVIEW_MATRIX = VIEW_MATRIX;
		VERTEX = w;
	}
}
void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float a;
	if (mode < 0.5) {
		float r = length(p);
		float an = atan(p.y, p.x) / 6.2832 * 11.0;
		float cell = floor(an + 0.5);
		float bend = (n2(vec2(r * 7.0, cell * 3.1)) - 0.5) * 0.7;
		float d = abs(an - cell + bend * r) * r;
		float len = 0.45 + 0.5 * h(vec2(cell, 7.0));
		float open = smoothstep(0.0, 0.10, k);
		float crack = smoothstep(0.075, 0.0, d) * smoothstep(len * open, len * open * 0.6, r);
		float core = smoothstep(0.024, 0.0, d) * smoothstep(len * open, len * open * 0.5, r);
		a = (crack * 0.45 + core * 1.5 + exp(-r * r * 9.0) * 0.8 * (1.0 - k)) * pow(1.0 - k, 1.3);
	} else if (mode > 1.5) {   // 기절: 반짝이는 별빛 한 알
		float r = length(p);
		vec2 q = abs(p);
		a = (exp(-r * r * 22.0) * 1.4 + smoothstep(0.10, 0.0, q.x * q.y * 9.0 + r * 0.055) * smoothstep(1.0, 0.1, r)) * smoothstep(0.0, 0.05, k) * smoothstep(1.0, 0.92, k);
	} else {
		float up = 1.0 - UV.y;
		float s = n2(vec2(p.x * 7.0 + sin(up * 6.0 + TIME * 5.0) * 0.8, up * 5.0 - TIME * 7.0));
		float t = n2(vec2(p.x * 22.0, up * 9.0 - TIME * 11.0));
		a = smoothstep(1.0, 0.2, abs(p.x)) * smoothstep(0.45, 0.95, s * 0.7 + t * 0.5) * (1.0 - up) * smoothstep(0.0, 0.15, k) * smoothstep(1.0, 0.8, k) * 1.4;
	}
	ALBEDO = mix(tint, vec3(1.0), clamp(a - 0.7, 0.0, 0.6)) * a;
	ALPHA = clamp(a, 0.0, 1.0);
}
