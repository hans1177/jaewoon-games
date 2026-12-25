// 지도 안개: 아는 곳(reveal 점 주변)만 맑고 나머지는 양피지색 안개. 가장자리는 붓으로 번진 듯 부드럽게.
shader_type canvas_item;
uniform vec3 reveal[96];   // x, y(0~1 화면 비율), 반지름(화면 가로 비율)
uniform float aspect = 0.5625;
uniform vec4 fog_color : source_color = vec4(0.66, 0.58, 0.45, 1.0);

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

void fragment() {
	vec2 uv = UV;
	float clear = 0.0;
	for (int i = 0; i < 96; i++) {
		vec3 r = reveal[i];
		if (r.z <= 0.0) { continue; }
		vec2 d = (uv - r.xy) * vec2(1.0, aspect);
		float dist = length(d);
		clear = max(clear, smoothstep(r.z, r.z * 0.55, dist));
	}
	float grain = hash(floor(uv * 260.0)) * 0.08;
	COLOR = vec4(fog_color.rgb - grain, (1.0 - clear) * 0.86);
}
