// 배 표면: 원래 색(정점 색·그림)은 그대로 두고 재질을 입힌다. 갈색=널빤지(결·이음매·못), 밝은 무채색=돛천(천 결·솔기·얼룩·비치는 빛·펄럭임), 물에 닿는 곳=젖은 색과 물이끼
shader_type spatial;
render_mode cull_disabled;
uniform vec4 tint : source_color = vec4(1.0);
uniform sampler2D skin : source_color, hint_default_white, filter_linear_mipmap;
uniform bool vcol = false;
uniform bool srgb_v = true;
uniform sampler2D wood : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform sampler2D cloth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform mat4 to_ship;
uniform float worn = 0.0;      // 해적선처럼 낡은 정도
uniform float mat_sail = 0.0;   // 정크·판옥선 돛: 돗자리와 대나무 활대
uniform vec2 high = vec2(4.0, 20.0);   // 갑판 높이, 돛대 높이(배 기준)
uniform sampler2D hull_grain : hint_default_white, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D hull_grain_n : hint_normal, repeat_enable, filter_linear_mipmap;
uniform int own_hull_wood = 0; // 1 verified board shell, 2 physical caulking, 3 verified hull timber; 0 legacy
uniform bool own_cloth = false; // verified topology weight channel, opt-in only
uniform int cloth_panel_count = 0; // 0 retains earlier exact caravel path
uniform vec3 cloth_axis_0 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_1 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_2 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_3 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_4 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_5 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_6 = vec3(0.0, 0.0, 1.0);
uniform vec3 cloth_axis_7 = vec3(0.0, 0.0, 1.0);
uniform float cloth_flutter = 1.0; // reduced-motion/mobile intensity, not simulation wind
uniform vec3 sail_dye : source_color = vec3(1.0);   // 돛 물들이기(해적: 검붉음)
varying vec3 lp; varying vec3 ln; varying vec3 vc;
float n1(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 k = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(k.x, k.y, f.x), mix(k.z, k.w, f.x), f.y); }
float is_sail(vec3 c, float y) { float hi = max(c.r, max(c.g, c.b)), lo = min(c.r, min(c.g, c.b)); return smoothstep(0.40, 0.55, hi) * smoothstep(0.52, 0.34, (hi - lo) / max(hi, 0.01)) * smoothstep(1.5, 3.0, y); }
void vertex() {
	lp = (to_ship * vec4(VERTEX, 1.0)).xyz; ln = normalize((to_ship * vec4(NORMAL, 0.0)).xyz);
	vc = vcol ? (srgb_v ? pow(COLOR.rgb, vec3(2.2)) : COLOR.rgb) : vec3(1.0);
	float s = vcol ? is_sail(vc * tint.rgb, lp.y) : 0.0;
	if (own_cloth) {
		// Original caravel cloth lies in local XY. A coherent Z-axis displacement
		// avoids cracks; geodesic attachment vertices have exactly zero weight.
		float w = clamp(UV2.x, 0.0, 1.0);
		if (cloth_panel_count > 0) {
			// True panel orientation: square sails and oblique lateens use different local axes.
			int k = int(round(UV2.y * float(max(cloth_panel_count - 1, 1))));
			vec3 axis = cloth_axis_0;
			if (k == 1) axis = cloth_axis_1;
			else if (k == 2) axis = cloth_axis_2;
			else if (k == 3) axis = cloth_axis_3;
			else if (k == 4) axis = cloth_axis_4;
			else if (k == 5) axis = cloth_axis_5;
			else if (k == 6) axis = cloth_axis_6;
			else if (k == 7) axis = cloth_axis_7;
			vec3 across = normalize(cross(vec3(0.0, 1.0, 0.0), axis));
			float u = dot(VERTEX, across);
			float wave = sin(TIME * 2.45 + u * 0.72 + VERTEX.y * 0.16 + UV2.y * 2.4) * 0.14;
			float ripple = sin(TIME * 4.1 + VERTEX.y * 0.52 - u * 0.29) * 0.035;
			VERTEX += axis * w * cloth_flutter * (wave + ripple);
		} else {
			float wave = sin(TIME * 2.45 + VERTEX.x * 0.72 + VERTEX.y * 0.16 + UV2.y * 2.4) * 0.14;
			float ripple = sin(TIME * 4.1 + VERTEX.y * 0.52 - VERTEX.x * 0.29) * 0.035;
			VERTEX.z += w * cloth_flutter * (wave + ripple);
		}
	} else {
		VERTEX += NORMAL * s * sin(TIME * 2.6 + lp.z * 0.7 + lp.y * 0.5) * 0.004 * length(VERTEX) * 0.4;
	}
}
void fragment() {
	vec3 c = texture(skin, UV).rgb * tint.rgb * vc;
	vec3 a = abs(ln);
	float mat = mat_sail * smoothstep(high.x, high.x * 1.15, lp.y) * step(a.y, 0.6);
	float sail = own_hull_wood > 0 ? 0.0 : (own_cloth ? 1.0 : max(is_sail(c, lp.y), mat));
	// 희게 칠해진 나무는 햇볕에 바랜 참나무 빛으로 낮춘다
	float hl = max(c.r, max(c.g, c.b)); vec3 cw = hl > 0.30 ? mix(c * (0.30 + (hl - 0.30) * 0.25) / hl, vec3(0.36, 0.26, 0.165) * (0.8 + 0.5 * hl), 0.55 * smoothstep(0.30, 0.75, hl)) : c;
	// 널빤지: 옆면은 위아래로 쌓고, 갑판은 앞뒤로 깐다
	bool deck = a.y > 0.62;
	vec2 q = deck ? vec2(lp.z, lp.x) : (a.x > a.z ? vec2(lp.z, lp.y) : vec2(lp.x, lp.y));
	float w = deck ? 0.17 : 0.21; float row = floor(q.y / w); float off = fract(sin(row * 12.9) * 43758.5) * 5.0; float col = floor((q.x + off) / 4.2);
	float id = fract(sin(row * 78.2 + col * 37.7) * 43758.5);
	vec2 e = vec2(abs(fract((q.x + off) / 4.2) - 0.5) * 2.0, abs(fract(q.y / w) - 0.5) * 2.0);
	float fw = fwidth(q.y / w) * 2.0 + 0.001;
	float gap = max(smoothstep(0.90 - fw, 0.98, e.y), smoothstep(0.988, 0.997, e.x)) * clamp(1.0 - fw * 1.2, 0.0, 1.0);
	vec2 wuv = vec2(q.x * 0.33 + id * 3.0, q.y * 0.9 + id * 7.0);
	// Structural shell already has geometric seams: sample interiors of the existing
	// grain photo, not its printed macro plank borders plus a second procedural grid.
	vec3 wt = texture(wood, wuv).rgb;
	vec3 sampled_wood_n = texture(wood_n, wuv).xyz;
	if (own_hull_wood == 1) {
		// Existing photo already contains roughly 17 board rows per tile.
		// 0.28 tile/m corresponds to ~0.21m boards, instead of the old ~0.065m grid.
		vec2 shell_uv = vec2(q.x * 0.23 + 0.07, q.y * 0.28 + 0.10);
		wt = texture(wood, shell_uv).rgb;
		sampled_wood_n = texture(wood_n, shell_uv).xyz;
		gap = 0.0;
	} else if (own_hull_wood > 0) {
		vec2 grain_a = vec2(q.x * 0.24 + 0.13, 0.164 + 0.012 * sin(q.y * 1.72));
		vec2 grain_b = vec2(q.x * 0.19 + 0.53, 0.502 + 0.010 * sin(q.y * 2.31 + 1.3));
		float blend_grain = smoothstep(0.15, 0.85, n1(q * vec2(0.18, 0.37)));
		wt = mix(texture(wood, grain_a).rgb, texture(wood, grain_b).rgb, blend_grain);
		sampled_wood_n = mix(texture(wood_n, grain_a).xyz, texture(wood_n, grain_b).xyz, blend_grain);
		gap = 0.0;
	}
	float wl = dot(wt, vec3(0.33)) * 2.3;
	vec3 wd = cw * mix(0.42, 1.02, clamp(wl, 0.0, 1.0)) * mix(0.80, 1.10, id) * mix(1.0, 0.34, gap);
	float nail = smoothstep(0.035, 0.02, length(vec2((e.x - 0.95) * 2.1, (abs(fract(q.y / w) - 0.5) - 0.22) * w))) * clamp(1.0 - fw * 3.0, 0.0, 1.0);
	wd *= 1.0 - 0.6 * nail;
	if (own_hull_wood > 0) {
		// Real source grain remains at physical scale; broad abrasion follows long fibers.
		float grain_aa = clamp(1.0 - fwidth(q.y * 8.0) * 0.65, 0.0, 1.0);
		float fibre = n1(q * vec2(0.23, 8.0));
		float stain_mid = n1(q * vec2(0.27, 1.8) + 17.0);
		wd = cw * mix(0.56, 1.06, clamp(wl, 0.0, 1.0)) * mix(0.86, 1.09, stain_mid);
		wd *= mix(1.0, mix(0.86, 1.12, fibre), grain_aa);
		wd = mix(wd, wd * vec3(1.13, 1.09, 1.02) + vec3(0.009, 0.006, 0.002), smoothstep(0.64, 0.92, stain_mid) * 0.30);
		vec2 detail_uv = vec2(q.x * 0.14, q.y * 0.45);
		float real_grain = texture(hull_grain, detail_uv).r;
		vec3 grain_n = texture(hull_grain_n, detail_uv).xyz;
		wd *= mix(own_hull_wood == 2 ? 0.88 : 0.62, own_hull_wood == 2 ? 1.12 : 1.38, real_grain);
		sampled_wood_n = mix(sampled_wood_n, grain_n, own_hull_wood == 2 ? 0.22 : 0.58);
		if (own_hull_wood == 2) wd *= vec3(0.76, 0.71, 0.66);
	}
	wd = mix(wd, wd * vec3(0.55, 0.50, 0.46), worn * smoothstep(0.35, 0.75, n1(vec2(q.x * 1.8, lp.y * 0.35))));
	// 뱃전의 세월: 널마다 다른 빛, 이음매에서 번진 역청, 못에서 흐른 녹물, 볕에 바랜 윗난간
	float hull = (1.0 - step(0.62, a.y)) * (1.0 - smoothstep(high.x, high.x * 1.3, lp.y));
	wd = mix(wd, wd * vec3(0.45, 0.40, 0.36), hull * (own_hull_wood > 0 ? 0.0 : 0.55) * smoothstep(0.62, 0.95, e.y) * n1(vec2(q.x * 1.3, row)));
	float drip = smoothstep(0.62, 0.86, n1(vec2(q.x * 3.1, q.y * 0.22 + 9.0))) * hull; wd = mix(wd, vec3(0.15, 0.075, 0.035), drip * (own_hull_wood > 0 ? 0.28 : 0.42));
	float bleach = smoothstep(0.55, 1.0, lp.y / max(high.x, 0.1)) * n1(vec2(q.x * 0.8, q.y * 2.0) + 3.0); wd = mix(wd, vec3(dot(wd, vec3(0.4))) * vec3(1.22, 1.12, 0.98) + 0.02, bleach * 0.45);
	wd *= mix(0.86, 1.06, n1(q * vec2(5.0, 22.0)));
	// 젖은 띠와 물이끼
	float tide = lp.y + (n1(vec2(lp.z * 0.8, 1.0)) - 0.5) * 0.7;
	float wet = smoothstep(0.95, 0.25, tide);
	vec3 wet_tone = own_hull_wood > 0 ? vec3(0.67, 0.66, 0.61) : vec3(0.55, 0.56, 0.55);
	wd = mix(wd, wd * wet_tone, wet);
	float algae = smoothstep(0.45, -0.25, tide) * (0.45 + 0.35 * n1(lp.zy * 3.0));
	if (own_hull_wood > 0) algae *= mix(0.35, 0.93, smoothstep(0.15, 0.75, n1(vec2(lp.z * 1.1, lp.y * 3.5) + 7.0)));
	wd = mix(wd, vec3(0.085, 0.105, 0.055), algae);
	float salt = smoothstep(0.55, 0.95, tide) * smoothstep(1.9, 1.1, tide) * smoothstep(0.35, 0.75, n1(vec2(q.x * 2.2, q.y * 5.0))); wd = mix(wd, vec3(0.52, 0.51, 0.47), salt * 0.40);   // 마른 소금
	// 돛천
	vec2 sq = vec2(a.z > a.x ? lp.x : lp.z, lp.y);
	float aa = clamp(1.0 - fwidth(sq.x) * 3.0, 0.0, 1.0);
	float seam = smoothstep(0.955, 0.985, abs(fract(sq.x / 0.62) - 0.5) * 2.0) * aa;   // 좁은 천을 이은 솔기
	float reef = smoothstep(0.975, 0.995, abs(fract(sq.y / 2.6) - 0.5) * 2.0);
	float tie = step(0.86, fract(sq.x / 0.31)) * smoothstep(0.30, 0.0, abs(fract(sq.y / 2.6) - 0.42) * 2.6) * aa;   // 돛 줄이는 끈
	float stain = n1(sq * 0.45) * 0.6 + n1(sq * 1.7 + 4.0) * 0.4;
	float run = n1(vec2(sq.x * 1.9, sq.y * 0.18)) * 0.6 + n1(vec2(sq.x * 5.2, sq.y * 0.3)) * 0.4;   // 빗물 자국
	float cl = max(c.r, max(c.g, c.b)); vec3 cs = c / max(cl, 0.01) * min(cl, 0.62);
	vec3 aged = mix(cs, vec3(0.50, 0.435, 0.325), 0.45 * step(dot(abs(sail_dye - 1.0), vec3(1.0)), 0.2) * (1.0 - smoothstep(0.35, 0.6, (max(cs.r, max(cs.g, cs.b)) - min(cs.r, min(cs.g, cs.b))) / max(cl, 0.01))));
	float weave = dot(texture(cloth, sq * 0.8).rgb, vec3(0.33)) * 1.6;
	vec3 sc = aged * mix(0.72, 1.02, weave) * mix(vec3(0.85, 0.79, 0.68), vec3(1.02), smoothstep(0.10, 0.62, stain)) * mix(0.88, 1.04, smoothstep(0.25, 0.65, run)) * (1.0 - 0.34 * seam - 0.22 * reef - 0.30 * tie);
	sc *= mix(0.72, 1.0, smoothstep(high.x * 0.7, high.x * 1.6, lp.y + run));   // 물보라에 젖던 아랫단
	vec2 pc = floor(sq / vec2(1.9, 1.5)), pf = fract(sq / vec2(1.9, 1.5)); float pr = fract(sin(dot(pc, vec2(41.3, 289.1))) * 43758.5);   // 기운 자국
	vec2 pd = abs(pf - 0.5) - vec2(0.13 + 0.10 * fract(pr * 7.0), 0.13 + 0.09 * fract(pr * 13.0)); float pin = step(max(pd.x, pd.y), 0.0) * step((own_cloth ? 0.92 : 0.80) - worn * 0.25, pr);
	sc = mix(sc, sc * mix(vec3(0.78, 0.70, 0.58), vec3(1.14, 1.10, 1.0), fract(pr * 31.0)), pin); sc *= 1.0 - 0.45 * pin * step(-0.018, max(pd.x, pd.y)) * step(0.4, fract((sq.x + sq.y) * 9.0));
	if (own_cloth) {
		// Edge wear follows the real three-panel perimeter, including diagonal yards.
		// No silhouette holes or fake loose ropes; attachment geometry stays still.
		float edge = 1.0 - smoothstep(0.035, 0.30, UV2.x);
		float fibre = n1(sq * vec2(7.0, 19.0) + UV2.y * 13.0);
		float worn_edge = edge * smoothstep(0.25, 0.73, fibre);
		float seam_stitch = seam * smoothstep(0.35, 0.75, fract(sq.y / 0.11)) * aa;
		sc = mix(sc, sc * vec3(0.74, 0.69, 0.58), worn_edge * 0.62);
		sc = mix(sc, sc * vec3(1.10, 1.07, 0.99), edge * (1.0 - fibre) * 0.32);
		sc *= 1.0 - seam_stitch * 0.18;
		// Neutralize the pristine golden sheen of undyed canvas, preserving dyed fabric.
		float undyed = 1.0 - smoothstep(0.05, 0.34, dot(abs(sail_dye - vec3(1.0)), vec3(1.0)));
		sc = mix(sc, vec3(dot(sc, vec3(0.2126, 0.7152, 0.0722))) * vec3(1.04, 1.015, 0.96), undyed * 0.28);
	}
	vec3 mc = vec3(0.36, 0.265, 0.15) * mix(0.75, 1.1, n1(vec2(sq.x * 26.0, sq.y * 2.0))) * mix(0.82, 1.08, step(0.5, fract(sq.x * 3.0 + floor(sq.y * 6.0) * 0.5))) * mix(vec3(0.72, 0.64, 0.52), vec3(1.05), smoothstep(0.2, 0.6, stain));
	mc *= 1.0 - 0.5 * smoothstep(0.86, 0.95, abs(fract(sq.y / 1.35) - 0.5) * 2.0);   // 대나무 활대
	sc = mix(sc, mc * mix(vec3(1.0), clamp(c / max(cl, 0.01) * 1.1, 0.0, 1.3), 0.14), mat);
	sc = mix(sc, sc * vec3(0.62, 0.55, 0.48), worn * smoothstep(0.45, 0.7, stain)) * sail_dye;
	ALBEDO = mix(wd, sc, sail);
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	vec3 nt = mix(sampled_wood_n, texture(cloth_n, sq * 0.8).xyz, sail) * 2.0 - 1.0;
	vec3 up = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4((inverse(to_ship) * vec4(deck ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0), 0.0)).xyz, 0.0)).xyz);
	vec3 si = normalize(cross(up, NORMAL) + vec3(0.0001));
	float grain_relief = own_cloth ? 0.28 : 0.55;
	NORMAL = normalize(NORMAL + si * nt.x * grain_relief + up * (nt.y * grain_relief - sign(fract(q.y / w) - 0.5) * gap * 0.5 * (1.0 - sail)));
	float wood_rough = own_hull_wood > 0 ? mix(0.91, 0.49, wet) : mix(0.82, 0.24, wet);
	if (own_hull_wood == 2) wood_rough = 0.96;
	ROUGHNESS = mix(wood_rough, 0.96, sail);
	SPECULAR = mix(own_hull_wood > 0 ? 0.23 : 0.35, 0.15, sail);
	BACKLIGHT = (own_cloth ? vec3(0.30, 0.27, 0.22) : vec3(0.42, 0.36, 0.26)) * sail;
}
