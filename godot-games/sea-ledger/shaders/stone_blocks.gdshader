// 부두: 위는 자갈 돌길, 옆은 이끼 낀 석축(사진 재질). 물 닿는 아래쪽은 젖어 어둡고 번들거린다.
shader_type spatial;
uniform sampler2DArray tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray nrm : filter_linear_mipmap, repeat_enable;
uniform vec4 stone : source_color = vec4(0.62, 0.56, 0.47, 1.0);
varying vec3 wp;
varying vec3 wn;
vec3 T(vec2 p, float l) { return pow(texture(tex, vec3(p, l)).rgb, vec3(2.2)) * 2.0; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz); }
void fragment() {
	bool flat_top = abs(wn.y) > 0.6;
	vec2 q = flat_top ? wp.xz * 0.30 : vec2(abs(wn.z) > 0.6 ? wp.x : wp.z, -wp.y) * 0.17;
	float l = flat_top ? 7.0 : 11.0;
	float big = T(q * (flat_top ? 0.07 : 0.13), 8.0).g;
	vec3 c = stone.rgb * T(q, l) * mix(0.72, 1.15, smoothstep(0.5, 1.5, big));
	if (flat_top) { c = mix(c, stone.rgb * 0.62, 0.38); c = mix(c, c * vec3(0.72, 0.66, 0.58), smoothstep(0.9, 1.4, T(q * 0.17, 10.0).g)); c *= mix(0.78, 1.06, smoothstep(0.5, 1.4, T(q * 0.031, 6.0).g)); }   // 흙 묻은 자리
	float wet = flat_top ? 0.0 : 1.0 - smoothstep(0.2, 1.6, wp.y);
	c = mix(c, c * vec3(0.32, 0.40, 0.24), wet);
	vec3 n = texture(nrm, vec3(q, l)).rgb;
	vec3 t = flat_top ? vec3(n.r - 0.5, 0.0, n.g - 0.5) : (abs(wn.z) > 0.6 ? vec3(n.r - 0.5, n.g - 0.5, 0.0) : vec3(0.0, n.g - 0.5, n.r - 0.5));
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(t * 2.0, 0.0)).xyz);
	ALBEDO = c; ROUGHNESS = mix(n.b, 0.25, wet); SPECULAR = 0.35;
}
