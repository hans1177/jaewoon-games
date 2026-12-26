shader_type spatial;
render_mode cull_back;
// 짐승 털: 같은 몸을 조금씩 부풀려 여러 겹 그린다. 털 한 올의 자리는 쉬는 자세의 위치(UV·UV2.x)로 정해 움직여도 미끄러지지 않는다.
// UV2.y = 털 길이(m), TANGENT = 결 방향, COLOR = 털색
uniform float shell = 0.0;      // 0 살갗 … 1 털끝
uniform float len_k = 1.0;
uniform float cell = 250.0;     // 1m 안의 털 다발 수
uniform vec3 sway = vec3(0.0);
uniform float wet = 0.0;
uniform float gone = 0.0;       // 흩어짐 0…1
uniform vec3 aura : source_color = vec3(0.0);   // 정예·보스 고유 빛, 상태 이상 빛
uniform vec3 tint : source_color = vec3(1.0);
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic, hint_default_white;   // 참고 시트의 옆모습 털 무늬
uniform vec4 skin_uv = vec4(0.0);      // x0, x배율, y0, y배율 (쉬는 자세의 앞뒤·높이 → 그림 자리)
uniform float skin_k = 0.0;
varying float len;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	len = UV2.y * len_k;
	vec3 rest = vec3(UV, UV2.x);
	float clump = n3(rest * 34.0) - 0.5;
	vec3 dir = normalize(NORMAL * (1.0 - 0.55 * shell) + TANGENT * (0.35 + 1.15 * shell) + vec3(0.0, -0.28 * shell, 0.0) + sway * shell * 3.0 + TANGENT.yzx * clump * 0.55 * shell);
	VERTEX += dir * len * shell * 0.86;
	NORMAL = normalize(NORMAL + TANGENT * clump * 0.5 * smoothstep(0.004, 0.03, len));
}
void fragment() {
	vec3 rest = vec3(UV, UV2.x);
	vec3 q = rest * cell * mix(1.55, 1.0, smoothstep(0.006, 0.03, len));
	vec3 id = floor(q);
	if (gone > 0.0 && n3(rest * 22.0) * 0.7 + n3(rest * 70.0) * 0.3 < gone * 1.1) discard;
	float r = h3(id + 7.0);
	float clump = n3(rest * 60.0);
	float d = length(fract(q) - 0.5);
	if (shell > 0.0) {
		float top = 0.30 + 0.70 * r * (0.65 + 0.6 * clump);
		if (top < shell * 0.96 || d > mix(0.80, 0.24, shell / top)) discard;
	}
	vec3 c = COLOR.rgb;
	if (skin_k > 0.0) {   // 옆면은 그림 그대로, 정면·등·배는 번진 색(늘어난 줄이 안 보이게)
		vec2 su = vec2(skin_uv.x - rest.z * skin_uv.y, skin_uv.z - rest.y * skin_uv.w);
		vec2 fx = dFdx(su) * vec2(1024.0, 512.0); vec2 fy = dFdy(su) * vec2(1024.0, 512.0);
		float lod = max(0.0, 0.5 * log2(max(dot(fx, fx), dot(fy, fy)) + 0.000001));
		vec3 gx = dFdx(rest); vec3 gy = dFdy(rest); float side = abs(normalize(cross(gx, gy) + vec3(0.000000001)).x);
		su += (vec2(h3(id + 1.0), h3(id + 2.0)) - 0.5) * vec2(0.004, 0.008);
		vec3 s = textureLod(skin, su, max(lod, (1.0 - smoothstep(0.12, 0.60, side)) * 5.5)).rgb;
		c = mix(c, s * s * 0.25 + s * 0.52, skin_k);
	}
	c *= tint;
	float deep = mix(mix(0.52, 0.72, skin_k), 1.10, pow(shell, 0.8)) * mix(1.0, 0.62 + 0.38, step(len, 0.006));
	if (len < 0.006) deep = mix(0.85, 1.05, shell);
	c *= deep * (0.88 + 0.24 * r) * (0.80 + 0.40 * clump);
	ALBEDO = mix(c, c * 0.5, wet);
	ROUGHNESS = mix(0.78, 0.35, wet);
	SPECULAR = 0.22;
	RIM = 0.25 * shell;
	RIM_TINT = 0.7;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0) * (0.4 + shell);
	BACKLIGHT = c * 0.25 * shell;
}
