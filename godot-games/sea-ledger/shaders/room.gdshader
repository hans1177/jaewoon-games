// 방 안 낡음: 옅은 손때·그을음·긁힌 나무·술잔 자국·바랜 천(폐허처럼 보이지 않게: 오너 2026-12-27 17:41). kind 0 바닥 1 벽 2 나무 가구 3 천
shader_type spatial;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D nrm : repeat_enable, filter_linear_mipmap;
uniform vec4 tint : source_color = vec4(1.0);
uniform float scl = 0.5;
uniform float wear = 0.5;
uniform float rough = 0.85;
uniform int kind = 2;
varying vec3 wp;
varying vec3 wn;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fb(vec2 p) { return n(p) * 0.55 + n(p * 2.3 + 7.0) * 0.30 + n(p * 5.1 + 3.0) * 0.15; }
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); }
void fragment() {
	vec3 a = abs(wn); vec2 uv; vec3 tu, tv;
	if (a.y > a.x && a.y > a.z) { uv = wp.xz; tu = vec3(1, 0, 0); tv = vec3(0, 0, 1); }
	else if (a.x > a.z) { uv = vec2(wp.z, -wp.y); tu = vec3(0, 0, 1); tv = vec3(0, -1, 0); }
	else { uv = vec2(wp.x, -wp.y); tu = vec3(1, 0, 0); tv = vec3(0, -1, 0); }
	vec3 c = texture(tex, uv * scl).rgb * tint.rgb; vec3 m = texture(nrm, uv * scl).xyz * 2.0 - 1.0; float r = rough;
	float big = fb(uv * 1.1 + 3.7), fine = fb(uv * 6.0); vec3 dirt = vec3(0.085, 0.058, 0.036);
	float soft_wear = wear * mix(1.0, 0.62, mare_visual_toon);
	fine = mix(fine, big, 0.55 * mare_visual_toon);
	if (kind == 0) {
		c *= mix(1.0, 0.45 + 0.85 * big, soft_wear);
		float spill = smoothstep(0.60, 0.70, fb(uv * 0.9 + 11.0)); c = mix(c, c * 0.42, spill * soft_wear * 0.8); r = mix(r, 0.45, spill * soft_wear * 0.6);
		c = mix(c, vec3(dot(c, vec3(0.33))) * 1.25, smoothstep(0.55, 0.8, fine) * soft_wear * 0.35);
		c = mix(c, dirt, smoothstep(0.62, 0.9, fine) * soft_wear * 0.45);
	} else if (kind == 1) {
		float g = smoothstep(0.95, 0.0, wp.y + (big - 0.5) * 0.9) * 0.55 + smoothstep(1.9, 3.1, wp.y + (big - 0.5) * 0.8) * 0.45;
		c *= mix(1.0, 0.62 + 0.55 * big, soft_wear); c = mix(c, dirt * 1.6, clamp(g * soft_wear, 0.0, 0.8));
	} else if (kind == 2) {
		c = mix(c, vec3(dot(c, vec3(0.33))) * vec3(1.12, 1.05, 0.95), smoothstep(0.35, 0.8, big) * soft_wear * 0.55);
		c *= mix(1.0, 0.55 + 0.7 * fine, soft_wear);
		float sc = smoothstep(0.80, 0.93, n(uv * vec2(4.0, 70.0))) + smoothstep(0.84, 0.95, n(uv * vec2(70.0, 4.0) + 9.0)); c = mix(c, c * 1.8 + 0.02, clamp(sc, 0.0, 1.0) * soft_wear * 0.35);
		if (wn.y > 0.8) {   // 상 위의 잔 자국
			vec2 k = wp.xz * 3.6; vec2 id = floor(k); vec2 o = fract(k) - 0.5 - (vec2(h(id), h(id + 5.0)) - 0.5) * 0.4; float ring = smoothstep(0.035, 0.012, abs(length(o) - 0.19)); c *= 1.0 - ring * step(0.55, h(id + 2.0)) * 0.5 * soft_wear;
		}
		c = mix(c, dirt, smoothstep(0.35, 0.0, wp.y) * 0.45 * soft_wear);
	} else {
		c = mix(c, vec3(dot(c, vec3(0.33))), 0.35 * soft_wear); c *= mix(1.0, 0.6 + 0.65 * big, soft_wear);
		vec2 id = floor(uv * 2.6); vec2 f = abs(fract(uv * 2.6) - 0.5); float p = step(0.86, h(id + 3.0)) * step(max(f.x, f.y), 0.34); c = mix(c, c.brg * 0.8 + 0.05, p * soft_wear * 0.8);   // 기운 자리
		c *= 1.0 - p * soft_wear * 0.5 * step(0.30, max(f.x, f.y)); r = 0.95;
	}
	ALBEDO = mare_outdoor_color(c, 1.06, 0.65); ROUGHNESS = mix(r, min(r + 0.08, 1.0), mare_visual_toon); SPECULAR = mix(0.35, 0.20, mare_visual_toon);
	vec3 nw = normalize(wn + tu * m.x * mix(0.7, 0.24, mare_visual_toon) + tv * m.y * mix(0.7, 0.24, mare_visual_toon)); NORMAL = normalize((VIEW_MATRIX * vec4(nw, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
}
