shader_type spatial;
#include "octo.gdshaderinc"
// 문어 눈(물체 공간 -z 앞): 젖은 각막 아래 깊이 들어간 금빛 홍채, 가로로 굽은 동공, 살로 된 위아래 눈꺼풀
uniform float lid = 0.0;
uniform float angry = 0.0;
uniform float wide = 0.0;      // 놀라거나 노릴 때 동공이 커진다
uniform vec3 aura : source_color = vec3(0.0);
varying vec3 p; varying float shut_v; varying vec3 vdir;
float g2(float x) { return exp(-x * x); }
float lidline(vec2 q, float up) { return up > 0.0 ? mix(0.42, -0.10, lid) - 0.30 * q.x * q.x - angry * 0.26 : -(mix(0.56, 0.10, lid) - 0.26 * q.x * q.x); }
void vertex() {
	p = normalize(VERTEX); vdir = VERTEX - (inverse(MODELVIEW_MATRIX) * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float u = smoothstep(-0.05, 0.05, p.y - lidline(p.xy, 1.0)); float l = smoothstep(-0.05, 0.05, lidline(p.xy, -1.0) - p.y); shut_v = max(u, l) * step(p.z, 0.2);
	float edge = g2((p.y - lidline(p.xy, 1.0) - 0.05) / 0.09) + g2((lidline(p.xy, -1.0) - 0.05 - p.y) / 0.09);
	VERTEX += NORMAL * (shut_v * 0.13 + edge * 0.09);          // 눈꺼풀은 눈알 위로 도톰하게
}
void fragment() {
	vec3 vd = normalize(vdir);
	vec2 q = p.xy + vd.xy * 0.13 * (1.0 - dot(p.xy, p.xy));     // 각막 굴절: 홍채가 안쪽에 있는 깊이
	float r = length(q); float a = atan(q.y, q.x); float f = step(p.z, 0.0);
	float bow = q.y - 0.10 * cos(q.x * 5.2) + 0.06;            // 완만한 물결 모양 가로 동공
	float ph = mix(0.105, 0.21, wide); float pw = mix(0.45, 0.50, wide);
	float pu = 1.0 - smoothstep(0.0, 0.035, length(max(abs(vec2(q.x, bow)) - vec2(pw - ph, 0.0), 0.0)) - ph);
	float fib = on(vec3(cos(a) * 9.0, sin(a) * 9.0, r * 3.0)) * 0.6 + on(vec3(cos(a) * 24.0, sin(a) * 24.0, r * 5.0)) * 0.4;
	vec3 iris = mix(vec3(0.78, 0.52, 0.13), vec3(0.42, 0.17, 0.035), smoothstep(0.18, 0.66, r + (fib - 0.5) * 0.18));
	iris *= 0.45 + 1.05 * fib; iris = mix(iris, vec3(0.92, 0.78, 0.42), smoothstep(0.70, 0.85, on(vec3(q * 15.0, 2.0))) * 0.6);   // 금가루
	iris *= mix(0.55, 1.1, smoothstep(0.35, -0.35, q.y));      // 윗눈꺼풀 그늘
	iris = mix(iris, vec3(0.95, 0.62, 0.20), g2((length(vec2(q.x * 0.55, bow)) - 0.27) / 0.05) * 0.35);
	vec3 c = mix(iris, vec3(0.018, 0.010, 0.010), smoothstep(0.62, 0.74, r)) ;
	c = mix(c, vec3(0.10, 0.055, 0.05) * (0.6 + 0.6 * on(p * 6.0)), smoothstep(0.80, 0.92, r));   // 흰자 대신 어두운 붉은 살
	c = mix(c, vec3(0.002), pu * f);
	float line = min(abs(p.y - lidline(p.xy, 1.0)), abs(p.y - lidline(p.xy, -1.0))); float sh = smoothstep(0.35, 0.65, shut_v);
	c *= mix(0.35, 1.0, smoothstep(0.0, 0.16, line));
	vec4 k = octo(p * 1.6 + 30.0, 1.0);
	vec3 skin = k.rgb * mix(0.55, 1.0, smoothstep(0.02, 0.22, line)) * (1.45 + 0.6 * sin(line * 46.0) * exp(-line * 5.0));
	ALBEDO = mix(c, skin, sh); ROUGHNESS = mix(0.03, 0.5, sh); SPECULAR = mix(0.8, 0.6, sh);
	vec3 hl = normalize(vec3(-0.35, 0.40, -0.85)); float s1 = smoothstep(0.985, 0.994, dot(p, hl)) + 0.35 * smoothstep(0.994, 0.998, dot(p, normalize(vec3(0.30, -0.22, -0.93))));
	EMISSION = mix(iris * 0.16 * (1.0 - pu) * (1.0 - smoothstep(0.62, 0.74, r)) * (1.0 + angry * 1.5) + vec3(0.65, 0.75, 0.85) * s1, vec3(0.0), sh) * f + aura * 0.15;
}
