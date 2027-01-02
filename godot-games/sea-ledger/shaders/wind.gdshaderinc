// 바람·헤침·구름 그림자(잎 무더기와 스캔 식물이 같이 쓴다)
uniform float sway = 0.012;      // 끝이 눕는 정도: 나무 0.012 · 풀 0.42
uniform float alive = 0.0;       // 눈높이 야외 장면이면 1: 돌풍 물결·구름 그림자·헤치고 지나간 자국
uniform vec4 push[8];            // 풀을 헤치는 것(사람·짐승·포연): x, z, 반지름, 세기
float vn(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); vec4 h = fract(sin(vec4(dot(i, vec2(127.1, 311.7)), dot(i + vec2(1, 0), vec2(127.1, 311.7)), dot(i + vec2(0, 1), vec2(127.1, 311.7)), dot(i + vec2(1, 1), vec2(127.1, 311.7)))) * 43758.5453); return mix(mix(h.x, h.y, f.x), mix(h.z, h.w, f.x), f.y); }

vec3 wind_bend(vec3 v, mat4 model, vec3 at, float time) {   // 물체 좌표의 새 꼭짓점
	vec3 o = model[3].xyz;
	float w = (o.x + o.z) * 0.2;
	if (alive < 0.5) v.x += sin(time * 1.3 + w + v.y) * 0.010 * v.y;
	else {
		vec2 dir = vec2(0.82, 0.57);
		float g = vn(at.xz * 0.075 - dir * time * 0.62);                       // 들판을 훑고 지나가는 돌풍
		g = 0.22 + 1.5 * smoothstep(0.42, 0.86, g);
		float y = max(v.y, 0.0); float b = sway * (sway > 0.1 ? y * y : y);
		vec2 m = dir * g * b * (1.0 + 0.35 * sin(time * 5.5 + w * 7.0 + y * 2.0));          // 눕고
		m += vec2(sin(time * 2.1 + w * 5.0), cos(time * 1.7 + w * 4.0)) * b * 0.22;           // 잔떨림
		if (sway > 0.1) for (int i = 0; i < 8; i++) {                                          // 헤치면 양옆으로 갈라졌다 일어난다
			vec2 q = o.xz - push[i].xy; float l = length(q);
			float f = smoothstep(push[i].z, 0.0, l) * push[i].w;
			m += normalize(q + vec2(0.001)) * f * y * 1.1; v.y -= f * y * 0.45;
		}
		mat3 mm = mat3(model);
		v += (transpose(mm) * vec3(m.x, -dot(m, m) * 0.35, m.y)) / max(dot(mm[0], mm[0]), 0.0001);
	}
	return v;
}
float cloud_shade(vec2 p, float time) { return mix(1.0, mix(0.62, 1.06, smoothstep(0.36, 0.60, vn(p * 0.028 - vec2(0.82, 0.57) * time * 0.10))), alive); }
