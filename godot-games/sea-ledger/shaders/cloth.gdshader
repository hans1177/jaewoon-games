shader_type spatial;
render_mode cull_disabled;
// 몸에 붙는 옷감(윗옷·바지·띠·모자·장화). 자락은 cloth_sway
#include "res://shaders/cloth_wear.gdshaderinc"
#include "res://shaders/mare_character_style.gdshaderinc"
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D own : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rou : hint_default_white, repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.3);
uniform float gain = 1.25;
uniform vec4 bake_uv = vec4(0.0); // exact active garment UV atlas origin and inverse span; unset retains tiled cloth
uniform float uvs = 5.0;
uniform float rough = 1.0;
uniform float rim = 0.0;
uniform float fold_k = 0.0;
uniform float brocade_k = 0.0;
uniform vec3 thread_tint : source_color = vec3(0.60, 0.41, 0.17);
uniform vec2 fold_tension = vec2(0.0);
uniform float own_k = 0.0;    // 1 = 그 옷만의 주름 노멀맵을 쓴다
void vertex() { lift = VERTEX.y; }
void fragment() {
	vec2 u = (bake_uv.z > 0.0) ? (UV - bake_uv.xy) * bake_uv.zw : UV * uvs;
	vec3 rmap = texture(rou, u).rgb;
	vec3 ground_tint = mix(tint, thread_tint, brocade_k * rmap.g * 0.72);
	vec4 w = worn(texture(tex, u).rgb * ground_tint * gain, rmap.r * rough, UV);
	float compression = fold_k * max(rmap.g * fold_tension.x, rmap.b * fold_tension.y);
	ALBEDO = mare_toon_color(w.rgb * (1.0 - 0.035 * compression), 1.22, abs(dot(NORMAL, VIEW)));
	ROUGHNESS = clamp(w.a + 0.035 * compression + mare_visual_toon * 0.04, 0.0, 1.0);
	vec3 n = texture(nor, u).rgb;
	if (own_k > 0.5) { vec3 o = texture(own, UV).rgb; n = vec3(o.xy + (n.xy - 0.5) * 0.45, o.z); }
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = mix(1.1, 0.88, mare_visual_toon) * (1.0 + 0.30 * compression);
	SPECULAR = mix(0.3, 0.24, mare_visual_toon);
	RIM = rim;
	RIM_TINT = 0.8;
}
