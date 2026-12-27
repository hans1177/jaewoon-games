// 해도 땅: 양피지. 해안 안쪽은 살짝 그을리고 결이 확대해도 뭉개지지 않는다.
shader_type canvas_item;
render_mode skip_vertex_transform;
uniform sampler2D field : filter_linear, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap, repeat_enable;   // 산그늘(r)·높이(g)
uniform vec2 center = vec2(0.5, 0.4);
uniform float k = 1280.0;
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec2 yr = vec2(0.112, 0.71);
varying vec2 at;
float h2(vec2 p) { p = fract(p * vec2(123.34, 345.45)); p += dot(p, p + 34.345); return fract(p.x * p.y); }
float vn(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h2(i), h2(i + vec2(1, 0)), f.x), mix(h2(i + vec2(0, 1)), h2(i + vec2(1, 1)), f.x), f.y); }
void vertex() { VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy; at = VERTEX; }
void fragment() {
	vec2 f = center + (at - px * 0.5) / k;
	float inland = texture(field, vec2(f.x, (f.y - yr.x) / (yr.y - yr.x))).g; inland = inland * inland * 64.0 * k / 4096.0;
	float lv = log2(k) - 6.0; float a = floor(lv); float w = lv - a;
	float n = mix(vn(f * exp2(a) * 6.0) * 0.55 + vn(f * exp2(a) * 21.0) * 0.45, vn(f * exp2(a + 1.0) * 6.0) * 0.55 + vn(f * exp2(a + 1.0) * 21.0) * 0.45, w);
	vec3 c = mix(vec3(0.915, 0.795, 0.585), vec3(0.965, 0.870, 0.685), n);
	c = mix(c, vec3(0.780, 0.600, 0.370), (1.0 - smoothstep(0.0, 15.0, inland)) * 0.48);
	vec3 q = texture(relief, vec2(f.x, (f.y - yr.x) / (yr.y - yr.x))).rgb;               // 실제 산맥: 붓으로 문지른 갈색 그늘
	c = mix(c, vec3(0.800, 0.655, 0.440), smoothstep(0.18, 0.75, q.g) * 0.55);
	float sh = (q.r - 0.5) * 2.0;
	c = mix(c, vec3(0.330, 0.200, 0.105), clamp(-sh, 0.0, 1.0) * 0.62);
	c = mix(c, vec3(1.0, 0.955, 0.830), clamp(sh, 0.0, 1.0) * 0.50);
	c += (vn(at * 0.6) - 0.5) * 0.03;
	COLOR = vec4(c, 1.0);
}
