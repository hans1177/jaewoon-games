shader_type spatial;
render_mode cull_back;
// 큰 사람형 괴물: 정면 시트 그림을 뼈마디마다 맞춰 입힌다. 털 있는 종은 겹쳐 그린다(shell). UV 그림 자리, UV2.x 털 길이, UV2.y 앞을 보는 정도, CUSTOM0 쉬는 자세 위치
uniform sampler2D skin : source_color, filter_linear_mipmap_anisotropic;
uniform float shell = 0.0;
uniform vec2 back_uv = vec2(0.5, 0.4);
uniform float gone = 0.0;
uniform vec3 aura : source_color = vec3(0.0);
varying vec3 rest; varying float len; varying float fr;
float h3(vec3 p) { p = fract(p * vec3(0.1031, 0.1030, 0.0973)); p += dot(p, p.yxz + 33.33); return fract((p.x + p.y) * p.z); }
float n3(vec3 p) { vec3 i = floor(p); vec3 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h3(i), h3(i + vec3(1,0,0)), f.x), mix(h3(i + vec3(0,1,0)), h3(i + vec3(1,1,0)), f.x), f.y), mix(mix(h3(i + vec3(0,0,1)), h3(i + vec3(1,0,1)), f.x), mix(h3(i + vec3(0,1,1)), h3(i + vec3(1,1,1)), f.x), f.y), f.z); }
void vertex() {
	rest = CUSTOM0.xyz; len = UV2.x; fr = UV2.y;
	if (shell > 0.0) {
		float cl = n3(rest * 26.0) - 0.5;
		VERTEX += normalize(NORMAL * (1.0 - 0.5 * shell) + TANGENT * (0.3 + 1.1 * shell) + vec3(0.0, -0.3 * shell, 0.0) + TANGENT.yzx * cl * 0.6 * shell) * len * shell;
	}
}
void fragment() {
	if (gone > 0.0 && n3(rest * 14.0) * 0.7 + n3(rest * 45.0) * 0.3 < gone * 1.1) discard;
	vec3 q = rest * 190.0; vec3 id = floor(q); float r = h3(id + 7.0);
	if (shell > 0.0) {
		float top = 0.30 + 0.70 * r * (0.65 + 0.6 * n3(rest * 45.0));
		if (len < 0.004 || top < shell * 0.96 || length(fract(q) - 0.5) > mix(0.80, 0.24, shell / top)) discard;
	}
	vec2 fx = dFdx(UV) * 1024.0; vec2 fy = dFdy(UV) * 1024.0; float lod = max(0.0, 0.5 * log2(max(dot(fx, fx), dot(fy, fy)) + 0.000001));
	float side = smoothstep(0.55, 0.05, abs(fr));                          // 옆을 보는 면은 그림이 늘어지니 번진 색 + 잔무늬
	vec3 c = textureLod(skin, UV, max(lod, side * 3.5)).rgb;
	float n1 = n3(rest * 24.0); float n2 = n3(rest * 90.0); float n4 = n3(rest * 7.0);
	c *= mix(1.0, 0.72 + 0.56 * n1, 0.35 + 0.5 * side) * (0.90 + 0.20 * n2) * (0.86 + 0.28 * n4);
	if (len >= 0.004) c *= mix(0.55, 1.12, pow(shell, 0.8)) * (0.86 + 0.28 * r);
	float lum = dot(c, vec3(0.3, 0.6, 0.1));
	ALBEDO = c * c * 0.25 + c * 0.58;
	// 그림의 명암으로 주름·바느질 요철을 살린다
	float hx = dot(textureLod(skin, UV + vec2(1.5 / 1024.0, 0.0), max(lod, 0.5)).rgb - textureLod(skin, UV - vec2(1.5 / 1024.0, 0.0), max(lod, 0.5)).rgb, vec3(0.33));
	float hy = dot(textureLod(skin, UV + vec2(0.0, 1.5 / 1024.0), max(lod, 0.5)).rgb - textureLod(skin, UV - vec2(0.0, 1.5 / 1024.0), max(lod, 0.5)).rgb, vec3(0.33));
	vec3 vx = normalize(cross(VIEW, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	NORMAL = normalize(NORMAL + (vx * hx - vec3(0.0, 1.0, 0.0) * -hy) * 2.2 * (1.0 - side) + (vec3(n1, n2, n4) - 0.5) * 0.10);
	ROUGHNESS = mix(0.62, 0.86, n1); SPECULAR = 0.28;
	EMISSION = aura * pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
}
