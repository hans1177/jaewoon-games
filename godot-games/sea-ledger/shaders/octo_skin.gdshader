shader_type spatial;
#include "octo.gdshaderinc"
// 크라켄 머리통. UV.x = 눈두덩(어두운 눈가), UV.y = 물갈퀴
uniform vec3 aura : source_color = vec3(0.0);
uniform float sea_y = 0.0;
uniform float breath = 0.0;
varying vec3 rest; varying float wy;
void vertex() {
	rest = VERTEX; float up = smoothstep(3.0, 11.0, VERTEX.y);
	VERTEX += NORMAL * (breath * up * 0.6 + (octo(rest, 1.0).a - 0.45) * 0.42);
	wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}
void fragment() {
	float e = 0.07; vec4 k = octo(rest, 1.0 - UV.y * 0.6); vec3 g = vec3(octo(rest + vec3(e, 0, 0), 1.0).a, octo(rest + vec3(0, e, 0), 1.0).a, octo(rest + vec3(0, 0, e), 1.0).a) - k.a;
	NORMAL = normalize(NORMAL - (VIEW_MATRIX * MODEL_MATRIX * vec4(g, 0.0)).xyz / length(MODEL_MATRIX[0].xyz) * 2.4);
	vec3 c = k.rgb; c = mix(c, vec3(0.055, 0.020, 0.022), UV.x * 0.8);
	c = mix(c, vec3(0.50, 0.34, 0.24), UV.x * (1.0 - UV.x) * 1.5 * smoothstep(0.35, 0.8, on(rest * vec3(3.0, 9.0, 3.0))));   // 눈 둘레 옅은 빗살
	float wet = 1.0 - smoothstep(0.0, 2.6, wy - sea_y);
	ALBEDO = c * mix(1.0, 0.6, wet); ROUGHNESS = mix(mix(0.42, 0.24, on(rest * 2.2)), 0.13, wet); SPECULAR = 0.65; RIM = 0.25; RIM_TINT = 0.5;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
}
