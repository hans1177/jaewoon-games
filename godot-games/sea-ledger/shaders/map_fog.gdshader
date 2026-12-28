// 지도 안개: 아는 곳(reveal 점 주변)만 맑고 나머지는 양피지색 안개. 가장자리는 붓으로 번진 듯 부드럽게.
shader_type canvas_item;
uniform vec3 reveal[96];   // x, y(0~1 화면 비율), 반지름(화면 가로 비율)
uniform float aspect = 0.5625;
uniform sampler2D zone : filter_nearest, repeat_enable;
uniform float state[28];   // 해역 조각마다 0 모름 ~ 1 들러 봄
uniform vec2 center = vec2(0.5, 0.4);
uniform float k = 1280.0;
uniform vec2 px = vec2(1280.0, 720.0);
uniform vec2 yr = vec2(0.1122594, 0.7096004);
uniform vec4 fog_color : source_color = vec4(0.73, 0.65, 0.52, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

float noise(vec2 p) { vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y); }

void fragment() {
	vec2 uv = UV;
	float clear = 0.0;
	for (int i = 0; i < 96; i++) {
		vec3 r = reveal[i];
		if (r.z <= 0.0) { continue; }
		vec2 d = (uv - r.xy) * vec2(1.0, aspect);
		float dist = length(d);
		clear = max(clear, 1.0 - smoothstep(r.z * 0.55, r.z, dist));
	}
	// 해역 조각이 밝혀진 만큼 안개가 걷힌다. 네 칸을 섞고 물결지게 해 경계가 구름처럼 번진다
	vec2 f = center + (uv - 0.5) * px / k;
	float cl = noise(f * 90.0) * 0.6 + noise(f * 230.0) * 0.4;
	vec2 t = vec2(f.x, (f.y - yr.x) / (yr.y - yr.x)) + (vec2(noise(f * 60.0 + 3.0), noise(f * 60.0 + 9.0)) - 0.5) * 0.02;
	vec2 zs = vec2(textureSize(zone, 0)); vec2 zt = t * zs - 0.5; vec2 zi = floor(zt); vec2 zf = zt - zi; float m = 0.0;
	for (int j = 0; j < 4; j++) {
		vec2 o = vec2(float(j & 1), float(j >> 1));
		int id = int(floor(texture(zone, (zi + o + 0.5) / zs).r * 255.0 / 8.0 + 0.5)) - 1;
		m += (o.x > 0.5 ? zf.x : 1.0 - zf.x) * (o.y > 0.5 ? zf.y : 1.0 - zf.y) * (id >= 0 && id < 28 ? state[id] : 0.15);
	}
	clear = max(clear, m);
	float grain = (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.018;
	vec3 fc = fog_color.rgb * (0.90 + 0.20 * cl) + grain;
	COLOR = vec4(fc, (1.0 - clear) * (0.66 + 0.22 * cl));
}
