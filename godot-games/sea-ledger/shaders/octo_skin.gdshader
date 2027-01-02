shader_type spatial;
#include "res://shaders/mare_character_style.gdshaderinc"
#include "octo.gdshaderinc"
// 크라켄 머리통. UV.x = 눈두덩(어두운 눈가), UV.y = 물갈퀴
uniform vec3 aura : source_color = vec3(0.0);
uniform float sea_y = 0.0;
uniform float breath = 0.0;
uniform float art_on = 0.0;                                   // 1 = 원화를 입힌 머리(UV 그림 자리, UV2.x 그림 세기, UV2.y 물갈퀴)
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic;
varying vec3 rest; varying float wy; varying float web; varying float dark; varying float pic;
void vertex() {
	pic = art_on * UV2.x; web = mix(UV.y, UV2.y, art_on); dark = UV.x * (1.0 - art_on);
	rest = VERTEX; float up = smoothstep(3.0, 11.0, VERTEX.y);
	VERTEX += NORMAL * (breath * up * 0.6 + (octo(rest, 1.0).a - 0.45) * 0.42 * (1.0 - pic));
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float e = 0.07; vec4 k = octo(rest, 1.0 - web * 0.6); vec3 g = vec3(octo(rest + vec3(e, 0, 0), 1.0).a, octo(rest + vec3(0, e, 0), 1.0).a, octo(rest + vec3(0, 0, e), 1.0).a) - k.a; g *= clamp(1.5 - length(fwidth(rest)) * 5.0, 0.10, 1.0) * (1.0 - pic * 0.7);
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz / length(MODEL_MATRIX[0].xyz) * 2.4);
	vec3 c = k.rgb; c = mix(c, vec3(0.055, 0.020, 0.022), dark * 0.8);
	c = mix(c, vec3(0.50, 0.34, 0.24), dark * (1.0 - dark) * 1.5 * smoothstep(0.35, 0.8, on(rest * vec3(3.0, 9.0, 3.0))));   // 눈 둘레 옅은 빗살
	if (pic > 0.001) {
		float w = smoothstep(0.15, 0.75, pic + (on(rest * 1.4) - 0.5) * 0.35);
		vec3 a = texture(art, UV).rgb; vec2 px = vec2(1.4 / 1024.0, 0.0);
		float hx = dot(texture(art, UV + px).rgb - texture(art, UV - px).rgb, vec3(0.33)); float hy = dot(texture(art, UV + px.yx).rgb - texture(art, UV - px.yx).rgb, vec3(0.33));
		float near = clamp(1.6 - length(fwidth(UV)) * 900.0, 0.12, 1.0);   // 멀면 잔 요철을 눌러 자글거리지 않게
		vec3 vx = normalize(cross(VIEW, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
		NORMAL = normalize(NORMAL + (vx * hx + vec3(0.0, 1.0, 0.0) * hy) * 2.2 * w * near);
		c = mix(c, (a * a * 0.55 + a * 0.42) * 1.35, w);
	}
	float wet = 1.0 - smoothstep(0.0, 2.6, wy - sea_y);
	ALBEDO = mare_toon_color(c * mix(1.0, 0.6, wet), 1.10, abs(dot(NORMAL, VIEW))); ROUGHNESS = mix(mix(mix(0.46, 0.30, on(rest * 2.2)), 0.18, wet), 0.64, mare_visual_toon * 0.65); SPECULAR = mix(0.65, 0.25, mare_visual_toon); RIM = 0.25; RIM_TINT = 0.5;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
