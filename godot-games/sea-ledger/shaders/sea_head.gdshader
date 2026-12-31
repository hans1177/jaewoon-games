shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_character_style.gdshaderinc"
// 바다 괴물 머리: 옆모습 그림을 좌우에 입힌다. 옆을 안 보는 면(정수리·코끝)은 번진 색 + 잔무늬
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
	if (open > 0.03 && jaw > 0.06 && jaw < 0.94 && rest.z < hinge.z) discard;   // 입술 사이의 이어진 막을 튼다
	float b = 1.0 - smoothstep(0.05, 0.45, side);
	vec2 fx = dFdx(UV) * 1024.0; vec2 fy = dFdy(UV) * 1024.0; float lod = max(0.0, 0.5 * log2(max(dot(fx, fx), dot(fy, fy)) + 0.000001));
	vec3 c = textureLod(skin, UV, max(lod, b * 3.2)).rgb * tint;
	float n1 = n3(rest * 1.6); float n2 = n3(rest * 7.0);
	c *= (0.78 + 0.42 * n1) * (0.86 + 0.28 * n2);
	float hx = dot(textureLod(skin, UV + vec2(1.5 / 1024.0, 0.0), max(lod, 0.5)).rgb - textureLod(skin, UV - vec2(1.5 / 1024.0, 0.0), max(lod, 0.5)).rgb, vec3(0.33));
	float hy = dot(textureLod(skin, UV + vec2(0.0, 1.5 / 1024.0), max(lod, 0.5)).rgb - textureLod(skin, UV - vec2(0.0, 1.5 / 1024.0), max(lod, 0.5)).rgb, vec3(0.33));
	float wet = 1.0 - smoothstep(0.0, 2.6, wy - sea_y);
	ALBEDO = mare_toon_color((c * c * 0.25 + c * 0.45) * mix(1.0, 0.62, wet), 1.10, abs(dot(NORMAL, VIEW)));
	vec3 vx = normalize(cross(VIEW, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	NORMAL = normalize(NORMAL + (vx * hx + vec3(0.0, 1.0, 0.0) * hy) * 1.8 * (1.0 - b) + (vec3(n1, n2, n1) - 0.5) * 0.10);
	ROUGHNESS = mix(mix(0.38 + 0.2 * n2, 0.16, wet), 0.62, mare_visual_toon * 0.65); SPECULAR = mix(0.5, 0.24, mare_visual_toon); RIM = 0.25; RIM_TINT = 0.4;
	if (!FRONT_FACING) {   // 입 안
		ALBEDO = mix(vec3(0.10, 0.012, 0.010), vec3(0.26, 0.05, 0.045), n2) * (0.45 + 0.55 * smoothstep(0.0, 5.0, hinge.z - rest.z)); ROUGHNESS = 0.22; NORMAL = -NORMAL;
	}
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
}
