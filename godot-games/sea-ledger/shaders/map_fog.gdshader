// 지도 안개: 아는 곳(reveal 점 주변)만 맑고 나머지는 양피지색 안개. 가장자리는 붓으로 번진 듯 부드럽게.
shader_type canvas_item;
uniform vec3 reveal[96];   // x, y(0~1 화면 비율), 반지름(화면 가로 비율)
uniform float aspect = 0.5625;
uniform vec4 fog_color : source_color = vec4(0.73, 0.65, 0.52, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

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
	// 화면 픽셀 단위의 약한 종이 결: 모바일에서도 큰 갈색 사각점이 생기지 않게.
	float grain = (hash(floor(FRAGCOORD.xy)) - 0.5) * 0.018;
	COLOR = vec4(fog_color.rgb + grain, (1.0 - clear) * 0.84);
}
