shader_type spatial;
#include "res://shaders/mare_character_style.gdshaderinc"
render_mode cull_disabled;
// 바다 괴물의 갈기·지느러미·턱수염: 그림을 오려 낸 얇은 판
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec3 aura : source_color = vec3(0.0);
uniform float sea_y = 0.0;
uniform vec3 hinge = vec3(0.0);
uniform float open = 0.0;                         // 턱 벌림(라디안)
varying float jaw;
vec3 jawed(vec3 p, float k) { vec3 q = p - hinge; float a = -open * k; return hinge + vec3(q.x, q.y * cos(a) - q.z * sin(a), q.y * sin(a) + q.z * cos(a)); }
varying vec3 rest; varying float side; varying float wy;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() { jaw = UV2.y; rest = VERTEX; VERTEX = jawed(VERTEX, UV2.y); side = UV2.x; wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec4 t = texture(skin, UV);
	if (t.a < 0.45) discard;
	vec3 c = t.rgb * tint * (0.80 + 0.40 * n3(rest * 1.6));
	float wet = 1.0 - smoothstep(0.0, 2.6, wy - sea_y);
	ALBEDO = mare_toon_color((c * c * 0.25 + c * 0.45) * mix(1.0, 0.62, wet), 1.10, abs(dot(NORMAL, VIEW)));
	if (!FRONT_FACING) NORMAL = -NORMAL;
	NORMAL = normalize(NORMAL + VIEW * 0.35);
	ROUGHNESS = mix(0.55, 0.72, mare_visual_toon); SPECULAR = mix(0.35, 0.22, mare_visual_toon); BACKLIGHT = c * 0.25;
	EMISSION = aura * 0.3;
}
