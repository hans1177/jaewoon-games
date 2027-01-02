shader_type spatial;
render_mode cull_disabled, depth_prepass_alpha;
#include "res://shaders/mare_character_style.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.2, 0.12, 0.07);
uniform sampler2D strand : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float cut : hint_range(0, 1) = 0.45;
uniform vec3 sway = vec3(0.0);
uniform float root_y = 0.0;
void vertex() {   // 목 아래로 내려온 긴 머리만 흔들린다
	float k = clamp((root_y + 0.02 - VERTEX.y) * 2.4, 0.0, 1.0);
	VERTEX += sway * k * k * 1.2 + vec3(sin(TIME * 2.3 + VERTEX.y * 9.0), 0.0, 0.0) * 0.004 * k;
}
uniform float own = 0.0;   // 1 = 그림에 그려진 털결을 그대로 쓴다(수염)
uniform float lid = 99.0;   // 모자 밑단보다 위(dm)는 숨긴다
void fragment() {
	if (UV2.x > lid) discard;
	vec4 t = texture(tex, UV);
	float s1 = texture(strand, vec2(UV.x * 96.0, UV.y * 1.3)).r;
	float s2 = texture(strand, vec2(UV.x * 31.0 + 0.3, UV.y * 0.8)).r;
	float s3 = texture(strand, vec2(UV.x * 9.0 + 0.7, UV.y * 0.6)).r;   // 머리 뭉치
	float g = clamp(t.r * 0.50 + (s1 - 0.5) * 1.1 + (s2 - 0.5) * 0.85 + (s3 - 0.5) * 0.5 + 0.20, 0.0, 1.0);
	g = mix(g, clamp((t.r - 0.50) * 2.4 + 0.42 + (s2 - 0.5) * 0.25, 0.0, 1.0), own);
	// In the illustrated mode, broad locks keep their shape while fine strand contrast is reduced.
	float broad = clamp(t.r * 0.48 + (s2 - 0.5) * 0.32 + (s3 - 0.5) * 0.70 + 0.30, 0.0, 1.0);
	float beard = clamp((t.r - 0.5) * 1.2 + 0.53 + (s3 - 0.5) * 0.18, 0.0, 1.0);
	g = mix(g, mix(broad, beard, own), mare_visual_toon * 0.76);
	float gap = smoothstep(0.16, 0.46, g);   // 가닥 사이 그늘
	ALBEDO = mare_toon_color(tint * mix(mix(0.22, 1.55, g), mix(0.45, 1.30, g), mare_visual_toon) * mix(mix(0.55, 1.0, gap), mix(0.76, 1.0, gap), mare_visual_toon), mix(1.10, 1.02, mare_visual_toon), abs(dot(NORMAL, VIEW)));
	float al = t.a + (s1 - 0.5) * 0.55 * (1.0 - smoothstep(0.75, 1.0, t.a));   // 끝이 가닥으로 흩어진다
	al = mix(al, t.a * (1.0 - smoothstep(0.86, 0.97, t.r)), own);   // 그림 가장자리의 흰 부스러기는 버린다
	ALPHA = clamp((al - cut) / max(fwidth(al), 0.0001) * 0.7 + 0.5, 0.0, 1.0);
	NORMAL = normalize(NORMAL + TANGENT * mix((s1 - 0.5) * 1.5 + (s2 - 0.5) * 1.1, (g - 0.5) * 1.3, own) * mix(1.0, 0.38, mare_visual_toon));
	ROUGHNESS = mix(0.7, 0.77, mare_visual_toon);
	SPECULAR = mix(0.22, 0.18, mare_visual_toon) * gap;
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	DIFFUSE_LIGHT += mare_toon_light(clamp(nl * 0.75 + 0.25, 0.0, 1.0)) * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float th = NORMAL.y * 0.0 + abs(dot(normalize(cross(NORMAL, vec3(1.0, 0.0, 0.0)) + vec3(0.0001)), h));
	SPECULAR_LIGHT += pow(sqrt(max(0.0, 1.0 - th * th)), 40.0) * 0.016 * max(nl, 0.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
