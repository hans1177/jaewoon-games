// 사진 하늘(CC0) + 날씨 색. 수평선은 안개색으로 풀어 바다와 이어지게 한다. 움직이지 않아 폰에서도 가볍다.
shader_type sky;
#include "res://shaders/mare_world_style.gdshaderinc"
uniform vec4 top : source_color = vec4(0.16, 0.38, 0.72, 1.0);
uniform vec4 horizon : source_color = vec4(0.86, 0.86, 0.84, 1.0);
uniform vec4 ground : source_color = vec4(0.10, 0.22, 0.32, 1.0);
uniform float cover = 0.45;
uniform float dark = 0.0;
uniform float turn = 0.0;
uniform bool outdoor_soft = false;
uniform sampler2D fair : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D rain : source_color, repeat_enable, filter_linear_mipmap;
void sky() {
	vec3 sky_color;
	float h = EYEDIR.y;
	if (h < 0.0) { sky_color = mix(horizon.rgb, ground.rgb, clamp(-h * 5.0, 0.0, 1.0)); }
	else {
		vec2 uv = vec2(atan(EYEDIR.x, -EYEDIR.z) / TAU + turn, 1.0 - asin(clamp(h, 0.0, 1.0)) / (PI * 0.5) * 0.9615 - 0.0385);
		float soft = outdoor_soft ? mare_visual_toon : 0.0;
		float lod = 1.25 * soft;
		vec3 c = mix(textureLod(fair, uv, lod).rgb, textureLod(rain, uv, lod).rgb * mix(1.0, 0.66, dark), smoothstep(0.5, 0.75, cover));
		c = mix(c, c * top.rgb * 2.4, 0.18);
		sky_color = mix(horizon.rgb, c, smoothstep(0.0, 0.10, h) * 0.85 + 0.15);
		// Continuous horizon-to-zenith gradient supports the real cloud image.
		vec3 gradient = mix(horizon.rgb, top.rgb, smoothstep(0.0, 0.80, h));
		sky_color = mix(sky_color, mix(gradient, c, 0.62), soft);
	}
	COLOR = outdoor_soft ? mare_outdoor_color(sky_color, 0.93, 0.12) : mare_world_color(sky_color, 1.10, 0.0);
}
