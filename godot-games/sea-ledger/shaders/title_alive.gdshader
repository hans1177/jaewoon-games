// 살아 있는 시작 그림: 파도가 일고 배가 출렁이고 돛이 부풀고 깃발이 나부낀다. 해는 물에 반짝이고 구름은 흐른다. 실제 시각에 따라 빛이 바뀐다.
shader_type canvas_item;
uniform sampler2D mask : filter_linear;
uniform float hour = 18.0;        // 0~24 실제 시각
uniform float cartoon : hint_range(0.0, 1.0) = 0.0;
uniform float calm = 1.0;         // 0 이면 멈춤(움직임 줄이기)
const float HZ = 0.782;           // 수평선
float h(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
float n(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
vec2 sample_uv(vec2 u) { return clamp(u, vec2(0.002), vec2(0.998)); }
void fragment() {
	float t = TIME * calm;
	vec2 u = UV;
	float bob = sin(t * 0.62) * 0.0045 + sin(t * 0.37 + 1.0) * 0.0025;      // 배의 출렁임
	float roll = sin(t * 0.5 + 0.6) * 0.0065;
	vec2 c = vec2(0.78, 0.80);
	vec2 d = u - c;
	vec2 su = c + vec2(d.x - d.y * 0.5625 * roll, d.y + d.x * 1.7778 * roll * 0.35) + vec2(0.0, bob);
	vec4 m = texture(mask, su);
	// 바다: 멀수록 잔잔하고 가까울수록 크게 일렁인다
	float sea = smoothstep(HZ, HZ + 0.02, u.y);
	float near = clamp((u.y - HZ) / (1.0 - HZ), 0.0, 1.0);
	vec2 wv = vec2(sin(u.y * 190.0 / (0.35 + near) + t * 1.5 + n(u * 9.0) * 5.0) * 0.0016, sin(u.x * 34.0 + t * 1.1 + near * 9.0) * 0.0042 + sin(u.x * 71.0 - t * 1.7) * 0.0017) * (0.25 + near) * sea;
	// 하늘: 두 겹을 엇갈려 흘려보내 끊김 없이 흐른다
	float sky = 1.0 - smoothstep(HZ - 0.10, HZ - 0.03, u.y);
	vec2 fl = vec2(0.016 + 0.010 * n(u * 3.0), 0.0) * sky;
	float a = fract(t * 0.035), b = fract(t * 0.035 + 0.5);
	vec3 bg = mix(texture(TEXTURE, sample_uv(u + wv - fl * (a - 0.5))).rgb, texture(TEXTURE, sample_uv(u + wv - fl * (b - 0.5))).rgb, abs(a * 2.0 - 1.0));
	// 배: 통째로 기울고, 돛은 바람에 부풀고, 깃발은 물결친다
	vec2 pu = su;
	float puff = sin(t * 0.9 + su.x * 9.0) * 0.5 + 0.5 * n(vec2(t * 0.5, su.x * 4.0));
	pu += vec2(0.0024, 0.0010) * puff * m.g;
	pu.y += sin(su.x * 120.0 - t * 6.5) * 0.0062 * m.b * smoothstep(0.0, 0.05, m.b);
	pu.x += sin(su.x * 70.0 - t * 5.0) * 0.0020 * m.b;
	float k = max(m.r * (1.0 - smoothstep(0.80, 0.86, u.y)), smoothstep(0.1, 0.6, m.b));
	vec3 col = mix(bg, texture(TEXTURE, sample_uv(pu)).rgb, clamp(k, 0.0, 1.0));
	// 물비늘: 해 아래 길을 따라 반짝
	float road = exp(-pow((u.x - 0.217) / (0.035 + near * 0.16), 2.0)) * sea;
	float gl = pow(n(vec2(u.x * 210.0, u.y * 520.0 - t * 2.2) ) * n(vec2(u.x * 90.0 + t * 0.9, u.y * 260.0)), 3.0);
	col += vec3(1.0, 0.62, 0.26) * gl * (road * 3.2 + sea * 0.16) * (1.0 - m.r);
	float sun = exp(-dot((u - vec2(0.217, 0.716)) * vec2(1.78, 1.0), (u - vec2(0.217, 0.716)) * vec2(1.78, 1.0)) * 90.0);
	col += vec3(1.0, 0.50, 0.18) * sun * (0.10 + 0.05 * sin(t * 0.8));
	// 뱃머리 물보라
	float sp = n(vec2(u.x * 60.0 - t * 2.5, u.y * 60.0 + t * 1.2)) * exp(-pow((u.x - 0.60) / 0.05, 2.0) - pow((u.y - 0.815) / 0.018, 2.0));
	col += vec3(0.85, 0.88, 0.86) * smoothstep(0.42, 0.8, sp) * 0.6;
	// 시각: 새벽 푸름 · 낮 맑음 · 노을 그대로 · 밤 달빛(등불만 따뜻하게)
	float nightk = 1.0 - smoothstep(4.5, 6.5, hour) * (1.0 - smoothstep(19.3, 21.0, hour));
	float dayk = smoothstep(7.0, 9.5, hour) * (1.0 - smoothstep(15.5, 17.5, hour));
	float g = dot(col, vec3(0.30, 0.59, 0.11));
	col = mix(col, mix(vec3(g), col, 0.62) * vec3(0.98, 1.06, 1.16) + vec3(0.015, 0.03, 0.05), dayk * 0.62);
	vec3 nc = mix(vec3(g), col, 0.34) * vec3(0.28, 0.40, 0.66);
	float lamp = exp(-dot((su - vec2(0.9365, 0.556)) * vec2(1.78, 1.0), (su - vec2(0.9365, 0.556)) * vec2(1.78, 1.0)) * 900.0) + exp(-dot((su - vec2(0.9755, 0.563)) * vec2(1.78, 1.0), (su - vec2(0.9755, 0.563)) * vec2(1.78, 1.0)) * 900.0);
	float win = exp(-pow((su.x - 0.945) / 0.022, 2.0) - pow((su.y - 0.665) / 0.025, 2.0)) * smoothstep(0.35, 0.6, g);
	float fk = 0.82 + 0.18 * n(vec2(t * 6.0, 3.0));
	nc += vec3(1.0, 0.56, 0.20) * (lamp * 1.15 + win * 0.9) * fk;
	float star = step(0.9965, h(floor(u * vec2(640.0, 360.0)))) * (1.0 - smoothstep(0.35, 0.68, u.y)) * (1.0 - k) * (0.5 + 0.5 * sin(t * 2.0 + u.x * 400.0));
	nc += vec3(0.8, 0.86, 1.0) * star * 0.7;
	col = mix(col, nc, nightk);
	// Stylized painted values: larger colour masses, ochre lights and
	// sea-blue shadows. Preserve the exact ship/mask and animated texture.
	// No additional texture samples or render pass; realistic is unchanged.
	float value = dot(col, vec3(0.30, 0.59, 0.11));
	float step_value = (floor(value * 6.0) + smoothstep(0.14, 0.86, fract(value * 6.0))) / 6.0;
	vec3 painted = mix(vec3(value), col, 1.20) + (step_value - value) * 0.60;
	painted = mix(painted, painted * vec3(0.82, 1.03, 1.15), (1.0 - smoothstep(0.12, 0.64, value)) * 0.56);
	painted += vec3(0.065, 0.035, -0.018) * smoothstep(0.44, 0.94, value) * (1.0 - nightk);
	col = mix(col, clamp(painted, 0.0, 1.0), cartoon);
	COLOR = vec4(col, 1.0);
}
