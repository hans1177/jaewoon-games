// 바다 위에 그리는 내 포의 사거리: 양옆 부채꼴. 장전된 쪽은 밝고, 장전 중이면 안쪽부터 차오른다.
shader_type spatial;
render_mode unshaded, depth_test_disabled, cull_disabled, shadows_disabled;
uniform float half_arc = 0.72;
uniform vec2 load = vec2(1.0);   // 왼쪽, 오른쪽 장전(0~1)
uniform float show = 1.0;
void fragment() {
	vec2 p = UV * 2.0 - 1.0; float r = length(p); float a = abs(atan(p.y, abs(p.x)));
	float l = p.x < 0.0 ? load.x : load.y;
	float inside = smoothstep(half_arc, half_arc - 0.02, a) * step(r, 1.0) * step(0.16, r);
	float rim = smoothstep(0.018, 0.004, abs(r - 0.985)) * step(0.35, fract(a * 22.0));
	float edge = smoothstep(0.012, 0.003, abs(a - half_arc + 0.01) * r) * smoothstep(1.0, 0.2, r) * 0.7;
	float sweep = smoothstep(0.02, 0.0, abs(r - mix(0.16, 0.985, l))) * step(l, 0.995) * 0.8;
	vec3 c = l > 0.995 ? vec3(0.55, 1.0, 0.62) : vec3(1.0, 0.76, 0.36);
	ALBEDO = c; ALPHA = inside * clamp(rim * 0.85 + edge * 0.5 + sweep + 0.035, 0.0, 1.0) * show;
}
