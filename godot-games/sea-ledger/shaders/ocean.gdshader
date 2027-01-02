// 바다 v2 (2026-12-25 오너 "배 움직임·바다 표면·부딪힘·파도 부자연스러워"):
// 게르스트너 6겹(큰 너울 → 잔물결) + 흐르는 잔물결 법선 2장 + 물마루 거품 + 배 둘레 거품·뱃머리 물보라·항적(배 궤적 24점).
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
#include "res://shaders/mare_world_style.gdshaderinc"

uniform vec4 deep_color : source_color = vec4(0.045, 0.13, 0.19, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.29, 0.33, 1.0);
uniform vec4 sss_color : source_color = vec4(0.12, 0.42, 0.40, 1.0);
uniform vec4 foam_color : source_color = vec4(0.93, 0.95, 0.95, 1.0);
uniform float ripple_depth = 0.55;
uniform float water_roughness = 0.05;
uniform sampler2D ripple_a : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D ripple_b : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D foam_tex : repeat_enable, filter_linear_mipmap_anisotropic;
uniform float sea_state = 1.0;       // 날씨별 파도 크기(배 흔들림과 같은 값)
uniform vec3 port_pos = vec3(0.0, 0.0, -260.0);
uniform vec3 sun_dir = vec3(0.0, 0.5, 0.0);   // 해가 있는 쪽
uniform vec4 waves[6];          // dir.xy, steepness, wavelength (GDScript와 같은 값)
uniform vec3 ship_pos = vec3(0.0, 0.0, 0.0);
uniform vec2 ship_fwd = vec2(0.0, -1.0);
uniform float ship_speed = 0.0;
uniform float manual_wake = 0.0; // visual only, enabled in manual sailing
uniform float ship_len = 30.0;
uniform float ship_beam = 8.0;
uniform vec4 whirl = vec4(0.0);     // 카리브디스 소용돌이: x, z, 반지름, 세기
uniform vec4 trail[24];         // x, z, 나이(초), 그때 속도

varying float crest;
varying vec3 wpos;
varying float steep;

// 항구 안은 잔잔하고 먼바다로 갈수록 거칠다(main.gd _sea_scale 과 같은 식)
float sea_scale(vec2 p) { return sea_state * mix(0.52, 1.0, smoothstep(60.0, 330.0, distance(p, port_pos.xz))); }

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
	float sc = sea_scale(p.xz); float dc = distance(p, CAMERA_POSITION_WORLD);
	for (int i = 0; i < 6; i++) {
		vec4 w = waves[i]; w.z *= sc * (1.0 - smoothstep(w.w * 9.0, w.w * 26.0, dc));   // 먼 곳의 짧은 파도는 무늬로 넘긴다
		off += gerstner(w, p, t, b);
	}
	VERTEX += off;
	NORMAL = normalize(cross(b, t));
	if (whirl.w > 0.0) {
		vec2 k = p.xz - whirl.xy; float r = length(k) / whirl.z;
		if (r < 1.0) {
			VERTEX.y += whirl.w * (0.9 * smoothstep(1.0, 0.82, r) - 10.0 * pow(1.0 - r, 2.0)) - off.y * (1.0 - r);
			vec2 o = k / max(length(k), 0.01);
			NORMAL = normalize(NORMAL - vec3(o.x, 0.0, o.y) * whirl.w * 20.0 * (1.0 - r) / whirl.z);
		}
	}
	crest = clamp(off.y * 0.30 / max(sc, 0.45) + 0.25, 0.0, 1.0);
	steep = clamp(1.0 - (t.x * b.z - t.z * b.x), 0.0, 1.0);   // 물이 모이는 곳(부서지는 마루)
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
	float lift = 1.0 + manual_wake * 0.08 * smoothstep(6.0, 14.0, ship_speed);
	return clamp((ring * (0.55 + 0.45 * sp) + bow * sp * 0.9) * lift, 0.0, 1.0);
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
		float fast = manual_wake * smoothstep(6.0, 14.0, spd);
		float edge = smoothstep(1.2 + age * 0.25 + 0.12 * fast, 0.0, abs(dist - width)) * inside;
		float fade = exp(-age * 0.28) * clamp(spd / 6.0, 0.0, 1.0);
		f = max(f, (core * 0.6 + edge * 0.55) * fade * (1.0 + 0.10 * fast));
	}
	return f;
}

void fragment() {
	vec2 q = wpos.xz; float dist = length(VERTEX); float far = smoothstep(90.0, 620.0, dist);
	// 잔물결 네 겹: 서로 다른 방향·크기로 흘러 반복 무늬가 안 보인다
	vec3 n1 = texture(ripple_a, q * 0.045 + vec2(TIME * 0.020, TIME * 0.012)).xyz * 2.0 - 1.0;
	vec3 n2 = texture(ripple_b, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 0.11 - vec2(TIME * 0.015, -TIME * 0.022)).xyz * 2.0 - 1.0;
	vec3 n3 = texture(ripple_b, mat2(vec2(0.3, -0.95), vec2(0.95, 0.3)) * q * 0.31 + vec2(TIME * 0.045, -TIME * 0.030)).xyz * 2.0 - 1.0;
	vec3 n4 = texture(ripple_a, q * 0.0085 + vec2(-TIME * 0.004, TIME * 0.006)).xyz * 2.0 - 1.0;
	float gust = smoothstep(-0.35, 0.45, n4.x + n4.y * 0.6);                    // 바람 스친 자리는 더 거칠고 어둡다
	vec3 n = vec3(n1.xy * mix(1.0, 0.88, mare_visual_toon) + n2.xy * mix(0.60, 0.22, mare_visual_toon) * (1.0 - far * 0.7) + n3.xy * mix(0.28, 0.04, mare_visual_toon) * (1.0 - smoothstep(20.0, 160.0, dist)) + n4.xy * mix(0.70, 0.94, mare_visual_toon), 1.0);
	NORMAL_MAP = normalize(n) * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = ripple_depth * mix(0.75, 1.25, gust) * mix(1.0, 0.7, far) * mix(1.05, 0.27, mare_visual_toon);
	// 물빛: 얕은 물 → 깊은 물, 마루는 빛이 비쳐 옅다
	float shore_z = port_pos.z + 16.0;
	float shoal = smoothstep(95.0, 2.0, q.y - shore_z + n4.x * 26.0) * smoothstep(620.0, 330.0, abs(q.x - port_pos.x));
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(shoal * 0.85 + crest * 0.22, 0.0, 1.0)) * mix(1.06, 0.80, gust);
	float paint_mix = clamp(shoal * 0.90 + smoothstep(0.18, 0.92, crest) * 0.27, 0.0, 1.0);
	vec3 painted = mix(deep_color.rgb, shallow_color.rgb, paint_mix) * mix(1.04, 0.94, gust);
	col = mix(col, painted, mare_visual_toon);
	vec3 V = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float thru = pow(clamp(dot(-V, normalize(vec3(sun_dir.x, 0.12, sun_dir.z))) * 0.5 + 0.5, 0.0, 1.0), 2.0);
	col += sss_color.rgb * smoothstep(mix(0.35, 0.23, mare_visual_toon), 1.0, crest) * (0.10 + 0.42 * thru) * (1.0 - far);
	// 거품: 마루·뱃전·항적·부두 물가를 레이스 무늬로
	vec2 f1 = texture(foam_tex, q * 0.085 + n1.xy * 0.03 + TIME * 0.006).rg; vec2 f2 = texture(foam_tex, q * 0.031 - TIME * 0.004).rg;
	float lace = f1.r * 0.7 + f2.r * 0.5;
	float sc = sea_scale(q);
	float cap = smoothstep(0.16, 0.42, steep) * smoothstep(0.55, 0.95, crest) * smoothstep(0.55, 1.1, sc) * smoothstep(0.35, 0.6, f2.g);
	float lap = sin(TIME * 0.8 + q.x * 0.06) * 1.6 + n1.x * 3.0;
	float quay = smoothstep(7.0, 0.5, abs(q.y - shore_z - 1.0 + lap * 0.4)) * smoothstep(128.0, 118.0, abs(q.x - port_pos.x));
	float ship_amount = max(hull_foam(q), wake_foam(q));
	float amount = clamp(max(max(cap, quay * 0.75), ship_amount), 0.0, 1.0);
	float foam = smoothstep(1.0 - amount * 1.05, 1.0 - amount * 0.55 + 0.12, lace + amount * 0.45) * step(0.02, amount);
	foam = mix(foam, smoothstep(0.035, 0.85, amount) * (0.38 + 0.62 * f2.r), mare_visual_toon);
	// Whitewater is aerated but not a solid white sheet; preserve the water under manual wake.
	foam *= 1.0 - 0.26 * manual_wake * smoothstep(0.25, 0.78, ship_amount);
	if (whirl.w > 0.0) {   // 소용돌이 팔: 안으로 감겨 도는 거품 결
		vec2 k = q - whirl.xy; float r = length(k) / whirl.z;
		if (r < 1.0) {
			float sw = atan(k.y, k.x) + 5.5 * pow(1.0 - r, 1.3) + TIME * (0.5 + 1.9 * (1.0 - r)); vec2 w2 = vec2(cos(sw), sin(sw));
			float l2 = texture(foam_tex, w2 * (0.35 + r * 0.25) + r * 0.9).r * 0.65 + texture(foam_tex, w2 * 0.9 + r * 2.3).r * 0.45;
			float arm = pow(0.5 + 0.5 * sin(sw * 4.0), 2.0) * 0.55 + 0.35;
			float in_ = smoothstep(1.0, 0.85, r);
			col = mix(col, mix(vec3(0.003, 0.014, 0.018), col, smoothstep(0.0, 0.75, r)), in_ * whirl.w);
			foam = max(foam * (1.0 - in_ * 0.6), smoothstep(1.0 - arm, 1.15 - arm * 0.5, l2) * in_ * whirl.w * smoothstep(0.03, 0.3, r));
		}
	}
	col = mix(col, col * 1.9 + 0.03, amount * 0.5);                                // 거품 아래 뿌연 물
	ALBEDO = mix(mare_outdoor_color(col, 1.06, 0.12), foam_color.rgb, foam);
	ROUGHNESS = mix(mix(mix(water_roughness + gust * 0.05, 0.22, far), mix(0.20 + gust * 0.04, 0.30, far), mare_visual_toon), 0.75, foam);
	METALLIC = 0.0;
	SPECULAR = mix(mix(0.5, 0.31, mare_visual_toon), 0.15, foam);
}

