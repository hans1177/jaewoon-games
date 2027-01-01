// 작물 잎: 잎맥 · 바람 · 뒤에서 비치는 빛
shader_type spatial;
render_mode cull_disabled;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform float sway = 1.0;
uniform vec3 mul : source_color = vec3(1.0);
varying float up;
void vertex() {
	vec3 w = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	up = VERTEX.y;
	float k = VERTEX.y * VERTEX.y * 0.05 * sway;
	VERTEX.x += (sin(TIME * 1.7 + w.x * 1.3 + w.z) + 0.5 * sin(TIME * 4.1 + VERTEX.y * 5.0 + w.x * 3.0)) * k;
	VERTEX.z += cos(TIME * 1.3 + w.z * 1.7) * k * 0.6;
}
void fragment() {
	float leaf = step(UV.x, 1.0);
	float vein = smoothstep(0.10, 0.0, abs(UV.x - 0.5)) * 0.35 + 0.10 * sin(UV.x * 44.0);
	vec3 c = pow(COLOR.rgb, vec3(2.2)) * mul;
	c *= mix(1.0, 1.0 + vein, leaf) * mix(0.55, 1.08, smoothstep(0.0, 0.35, up));   // 밑동은 그늘
	ALBEDO = mare_world_color(c, 1.16, 0.38);
	ROUGHNESS = mix(0.62, 0.78, mare_visual_toon); SPECULAR = mix(0.25, 0.14, mare_visual_toon);
	BACKLIGHT = leaf * c * 0.7;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
}
