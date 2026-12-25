// 바다 v2 (2026-12-25 오너 "배 움직임·바다 표면·부딪힘·파도 부자연스러워"):
// 게르스트너 6겹(큰 너울 → 잔물결) + 흐르는 잔물결 법선 2장 + 물마루 거품 + 배 둘레 거품·뱃머리 물보라·항적(배 궤적 24점).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.03, 0.14, 0.24, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.08, 0.36, 0.44, 1.0);
uniform vec4 sss_color : source_color = vec4(0.10, 0.55, 0.50, 1.0);
uniform vec4 foam_color : source_color = vec4(0.93, 0.95, 0.95, 1.0);
uniform float ripple_depth = 0.55;
uniform float water_roughness = 0.05;
uniform sampler2D ripple_a : hint_normal;
uniform sampler2D ripple_b : hint_normal;
uniform vec4 waves[6];          // dir.xy, steepness, wavelength (GDScript와 같은 값)
uniform vec3 ship_pos = vec3(0.0, 0.0, 0.0);
uniform vec2 ship_fwd = vec2(0.0, -1.0);
uniform float ship_speed = 0.0;
uniform float ship_len = 30.0;
uniform float ship_beam = 8.0;
uniform vec4 trail[24];         // x, z, 나이(초), 그때 속도

varying float crest;
varying vec3 wpos;

vec3 gerstner(vec4 w, vec3 p, inout vec3 t, inout vec3 b) {
	float k = 6.28318 / w.w;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(w.xy);
	float f = k * (dot(d, p.xz) - c * TIME);
	float a = w.z / k;
	t += vec3(-d.x * d.x * (w.z * sin(f)), d.x * (w.z * cos(f)), -d.x * d.y * (w.z * sin(f)));
	b += vec3(-d.x * d.y * (w.z * sin(f)), d.y * (w.z * cos(f)), -d.y * d.y * (w.z * sin(f)));
	return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 off = vec3(0.0);
	for (int i = 0; i < 6; i++) { off += gerstner(waves[i], p, t, b); }
	VERTEX += off;
	NORMAL = normalize(cross(b, t));
	crest = clamp(off.y * 0.38 + 0.25, 0.0, 1.0);
	wpos = p + off;
}

// 배 기준 좌표: x=옆, y=앞(+뱃머리)
vec2 ship_local(vec2 q) {
	vec2 d = q - ship_pos.xz;
	vec2 right = vec2(-ship_fwd.y, ship_fwd.x);
	return vec2(dot(d, right), dot(d, ship_fwd));
}

float hull_foam(vec2 q) {
	vec2 l = ship_local(q);
	vec2 e = l / vec2(ship_beam * 0.5, ship_len * 0.5);
	float r = length(e);
	float ring = smoothstep(1.35, 1.0, r) * smoothstep(0.85, 1.0, r);
	float bow = smoothstep(ship_len * 0.62, ship_len * 0.42, abs(l.y - ship_len * 0.5)) * step(0.0, l.y) * smoothstep(ship_beam * 1.2, 0.0, abs(l.x));
	float sp = clamp(ship_speed / 8.0, 0.0, 1.0);
	return clamp(ring * (0.35 + 0.65 * sp) + bow * sp * 0.9, 0.0, 1.0);
}

float wake_foam(vec2 q) {
	float f = 0.0;
	for (int i = 0; i < 23; i++) {
		vec4 a = trail[i];
		vec4 c = trail[i + 1];
		if (a.z < 0.0 || c.z < 0.0) { continue; }
		vec2 ab = c.xy - a.xy;
		float len2 = max(dot(ab, ab), 0.01);
		float hr = dot(q - a.xy, ab) / len2;
		float h = clamp(hr, 0.0, 1.0);
		float inside = step(0.0, hr) * step(hr, 1.0);   // 구간 끝의 둥근 고리(가짜 원형 물결) 방지
		float age = mix(a.z, c.z, h);
		float spd = mix(a.w, c.w, h);
		float dist = length(q - (a.xy + ab * h));
		// 켈빈 항적: 갈라지는 두 선이 약 19.5°로 벌어진다(폭 = 나이 × 속도 × tan19.5°).
		float width = ship_beam * 0.45 + age * spd * 0.35;
		float core = smoothstep(ship_beam * 0.55 + age * 0.6, 0.0, dist) * inside;
		float edge = smoothstep(1.2 + age * 0.25, 0.0, abs(dist - width)) * inside;
		float fade = exp(-age * 0.28) * clamp(spd / 6.0, 0.0, 1.0);
		f = max(f, (core * 0.6 + edge * 0.55) * fade);
	}
	return f;
}

void fragment() {
	vec2 uv1 = wpos.xz * 0.045 + vec2(TIME * 0.020, TIME * 0.012);
	vec2 uv2 = wpos.xz * 0.11 - vec2(TIME * 0.015, -TIME * 0.022);
	vec3 n1 = texture(ripple_a, uv1).xyz * 2.0 - 1.0;
	vec3 n2 = texture(ripple_b, uv2).xyz * 2.0 - 1.0;
	NORMAL_MAP = normalize(vec3(n1.xy + n2.xy * 0.7, 1.0)) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = ripple_depth;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, crest * 0.8);
	col += sss_color.rgb * pow(crest, 3.0) * 0.35;  // 물마루를 빛이 통과하는 느낌
	float crest_foam = smoothstep(0.80, 1.0, crest) * (0.55 + 0.45 * n1.x);
	float foam = clamp(max(crest_foam * 0.7, max(hull_foam(wpos.xz), wake_foam(wpos.xz))), 0.0, 1.0);
	foam *= smoothstep(0.0, 0.25, foam + n2.y * 0.15);
	ALBEDO = mix(col, foam_color.rgb, foam);
	ROUGHNESS = mix(water_roughness, 0.6, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.55, 0.2, foam);
	EMISSION = col * fres * 0.18;
}
