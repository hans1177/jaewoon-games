shader_type spatial;
render_mode cull_disabled;
// 화풍: 0 반카툰 · 1 완전 카툰 · 2 애니 · 3 손그림 · 5 저폴리(각진 면)
uniform int style = 0;
uniform sampler2D cap : source_color, filter_linear;
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, hint_default_white;
uniform sampler2D brush : filter_linear_mipmap, repeat_enable;
uniform sampler2D detail : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float two = 0.0;
uniform float grain = 1.0;
uniform float capk = 1.0;
uniform float gain = 1.0;
uniform float back = 0.0;
uniform float metal = 0.0;      // 1 = 강철(홈·긁힘), 0.5 = 금
uniform vec3 shade : source_color = vec3(0.45, 0.40, 0.55);
uniform sampler2D art : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cut = 0.0;     // 1 = 그림의 투명한 곳을 오려낸다(머리카락)
uniform float artcut = 0.0;  // 1 = 원화의 투명한 자리(목둘레 안쪽)를 오려낸다
uniform float arton = 0.0;   // 1 = 원화 그림을 입힌 조각
varying vec3 vc;
varying vec3 op;
void vertex() { vc = COLOR.rgb / 0.77; op = VERTEX; }
void fragment() {
	vec3 n = NORMAL;
	if (style == 5) { n = normalize(cross(dFdx(VERTEX), dFdy(VERTEX))); if (dot(n, VIEW) < 0.0) n = -n; NORMAL = n; }
	vec3 base; float ao = vc.g;
	if (two > 0.5) { base = mix(texture(tex, UV2).rgb, texture(tex, UV).rgb, smoothstep(0.1, 0.9, vc.r)); ao = vc.g; }
	else if (arton > 0.5) base = vec3(1.0);
	else base = texture(tex, UV).rgb;
	float g = grain; float ck = capk; float k = 1.0;
	if (style == 1 || style == 5) { g = 0.0; }
	if (style == 2) { g *= 0.15; }
	if (style == 3) { g = g * 1.9 + 0.5; }
	if (metal > 0.1 && style != 1 && style != 5 && style != 2) {
		// 판 가장자리 안쪽에 새긴 홈 한 줄, 모서리 닳음, 긁힘
		float e = min(UV2.y, 1.0 - UV2.y); float e2 = min(UV2.x, 1.0 - UV2.x) * 2.0; e = min(e, e2 + step(0.999, e2) * 9.0 + step(abs(UV2.x - 0.5), 0.0001));
		float w = fwidth(e) + 0.002; float gr = smoothstep(0.018 + w, 0.0, abs(e - 0.235)); float hi = smoothstep(0.014 + w, 0.0, abs(e - 0.262));
		float has = step(0.9, metal) * step(0.001, UV2.x + UV2.y);
		k *= 1.0 - 0.42 * gr * has; k += 0.24 * hi * has;
		float d = texture(detail, UV * (metal > 0.9 ? 0.55 : 0.8)).r - 0.5; k *= 1.0 + d * (metal > 0.9 ? 1.15 : 0.6);
		k += 0.22 * smoothstep(0.30, 0.0, e) * has * (0.5 + d);
	}
	if (cut > 0.5 && texture(tex, UV).a < 0.5) discard;
	vec3 c = base * tint; vec3 cp = texture(cap, vec2(n.x, -n.y) * 0.485 + 0.5).rgb;
	if (style == 1 || style == 5) { float l = dot(cp, vec3(0.33)); cp = mix(cp, texture(cap, vec2(0.5, l > 0.30 ? 0.18 : 0.55)).rgb, 0.85); }   // 금속도 두 단으로
	c *= mix(vec3(1.0), cp, ck);
	float b = (texture(brush, UV * (style == 3 ? 0.9 : 0.55)).r - 0.5) * g;
	c *= mix(ao * ao, ao, style == 0 || style == 3 ? 0.4 : 1.0) * (1.0 + b * 0.9) * k * gain;
	if (artcut > 0.5 && vc.r > 0.45 && texture(art, UV).a < 0.5) discard;
	if (arton > 0.5) {   // 원화: 앞뒤 그림과 옆 그림을 면 방향으로 섞고, 빛은 살짝만 더한다
		vec3 a = mix(texture(art, UV2).rgb, texture(art, UV).rgb, smoothstep(0.40, 0.60, vc.r));
		c = mix(c, a * 0.95 * mix(vec3(1.0), cp, metal > 0.1 ? 0.22 : 0.12), smoothstep(0.25, 0.75, vc.b));
	}
	if (style == 1) { float l = max(c.r, max(c.g, c.b)); c = mix(vec3(dot(c, vec3(0.33))), c, 1.22); }
	if (style == 3) { float q = 14.0; c = pow(floor(pow(max(c, vec3(0.0)), vec3(0.4545)) * q + 0.5 + b * 2.2) / q, vec3(2.2)); }
	ALBEDO = max(c, vec3(0.0));
	if (!FRONT_FACING) ALBEDO = mix(vec3(0.022, 0.018, 0.030), ALBEDO * (back > 1.5 ? 1.0 : 0.55), min(back, 1.0));
	if (style == 2) { float r = pow(1.0 - max(dot(n, VIEW), 0.0), 3.5); EMISSION = ALBEDO * r * 0.9; }
	ROUGHNESS = 1.0; SPECULAR = 0.0;
}
void light() {
	float w = dot(NORMAL, LIGHT) * 0.5 + 0.5; float at = ATTENUATION;
	if (style == 1) { w = step(0.50, w * mix(0.6, 1.0, step(0.5, at))) * 1.15 + 0.12; DIFFUSE_LIGHT += w * LIGHT_COLOR / PI; }
	else if (style == 2) { w = smoothstep(0.47, 0.53, w * mix(0.7, 1.0, smoothstep(0.4, 0.6, at))); DIFFUSE_LIGHT += mix(shade * 0.75, vec3(1.12), w) * LIGHT_COLOR / PI; }
	else if (style == 5) { DIFFUSE_LIGHT += (w * w * 1.2 + 0.1) * mix(0.5, 1.0, at) * LIGHT_COLOR / PI; }
	else { w = smoothstep(0.12, 0.92, w); DIFFUSE_LIGHT += w * mix(0.45, 1.0, at) * LIGHT_COLOR / PI; }
}
