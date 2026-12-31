shader_type spatial;
#include "res://shaders/mare_character_style.gdshaderinc"
// 살갗: 밝은 결·어두운 결 섞기 + 피부색 + 볼·입술 혈색 + 빛이 번지는 느낌
uniform sampler2D light_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D dark_tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D old_tex : source_color, filter_linear_mipmap_anisotropic;
uniform float dark : hint_range(0, 1) = 0.0;
uniform float old : hint_range(0, 1) = 0.0;
uniform vec3 tone : source_color = vec3(1.0);
uniform sampler2D grain : hint_default_white, repeat_enable, filter_linear_mipmap;
void fragment() {
	vec3 a = mix(texture(light_tex, UV).rgb, texture(old_tex, UV).rgb, old);
	vec3 c = mix(a, texture(dark_tex, UV).rgb, dark) * tone * mix(1.55, 1.32, mare_visual_toon);
	float g = texture(grain, UV * 38.0).r;
	float l = dot(c, vec3(0.3, 0.59, 0.11));
	c *= 0.90 * mix(0.94 + 0.12 * g, 0.98 + 0.04 * g, mare_visual_toon);
	c = mix(c, vec3(0.62) + (c - vec3(0.62)) * 0.45, step(vec3(0.62), c));   // 밝은 피부가 하얗게 뭉치지 않게 눌러 준다
	ALBEDO = mare_toon_color(clamp(c, 0.0, 1.0), mix(1.075, 0.92, mare_visual_toon), abs(dot(NORMAL, VIEW)));
	ROUGHNESS = mix(0.50, 0.66, g) - 0.05 * dark + mare_visual_toon * 0.13;
	SPECULAR = mix(0.36, 0.19, mare_visual_toon);
	NORMAL_MAP = vec3(0.5 + (g - texture(grain, UV * 38.0 + vec2(0.004, 0.0)).r) * 0.55, 0.5 + (g - texture(grain, UV * 38.0 + vec2(0.0, 0.004)).r) * 0.55, 1.0);
	NORMAL_MAP_DEPTH = mix(0.5, 0.19, mare_visual_toon);
}
void light() {
	float nl = dot(NORMAL, LIGHT);
	vec3 wrap = vec3(clamp((nl + 0.34) / 1.34, 0.0, 1.0), clamp((nl + 0.13) / 1.13, 0.0, 1.0), clamp((nl + 0.07) / 1.07, 0.0, 1.0));
	// Preserve warm skin transmission but avoid the exaggerated orange highlight.
	float neutral_wrap = clamp((nl + 0.17) / 1.17, 0.0, 1.0);
	wrap = mix(wrap, vec3(neutral_wrap), mare_visual_toon * 0.72);
	vec3 shaded = vec3(mare_toon_light(wrap.r), mare_toon_light(wrap.g), mare_toon_light(wrap.b));
	DIFFUSE_LIGHT += shaded * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float p = mix(60.0, 14.0, ROUGHNESS);
	SPECULAR_LIGHT += pow(nh, p) * mix(1.0, 0.46, mare_visual_toon) * (0.10 + 0.5 * pow(1.0 - max(dot(VIEW, h), 0.0), 5.0)) * max(nl, 0.0) * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
