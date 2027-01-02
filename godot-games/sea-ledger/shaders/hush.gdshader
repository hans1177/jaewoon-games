shader_type canvas_item;
// 숨죽이는 순간: 둘레가 어두워진다
uniform float k = 0.0;
void fragment() {
	float d = length((UV - vec2(0.5, 0.48)) * vec2(1.3, 1.0));
	COLOR = vec4(0.02, 0.01, 0.03, smoothstep(0.18, 0.62, d) * 0.86 * k);
}
