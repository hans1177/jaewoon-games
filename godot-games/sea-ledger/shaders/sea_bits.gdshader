shader_type spatial;
// 바다 괴물의 눈·이빨: 색은 꼭짓점에, 아랫니는 턱을 따라 돈다
uniform vec3 hinge = vec3(0.0);
uniform float open = 0.0;                         // 턱 벌림(라디안)
vec3 jawed(vec3 p, float k) { vec3 q = p - hinge; float a = -open * k; return hinge + vec3(q.x, q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a)); }
uniform float glow = 0.0;
void vertex() { VERTEX = jawed(VERTEX, UV2.y); }
void fragment() {
	vec3 c = COLOR.rgb; ALBEDO = c; ROUGHNESS = 0.22; SPECULAR = 0.6;
	EMISSION = c * step(0.30, max(c.r, c.g) - c.b) * (0.35 + glow);
}
