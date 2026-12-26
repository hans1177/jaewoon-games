shader_type spatial;
render_mode cull_disabled;
// 옷자락: 허리에서 멀수록 몸의 움직임을 늦게 따라오고, 옷감이 가벼울수록 물결친다(뼈 없이 폰에서도 가볍게)
uniform sampler2D tex : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D nor : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D rou : repeat_enable, filter_linear_mipmap;
uniform vec3 tint : source_color = vec3(0.3);
uniform float uvs = 0.6;
uniform float flex = 0.5;     // 0 뻣뻣한 가죽 … 1 비단
uniform float reach = 2.0;    // 자락 길이(uv)
uniform vec3 sway = vec3(0.0);
uniform float stir = 0.0;     // 걷는 정도
uniform float rim = 0.0;
void vertex() {
	float k = clamp((1.0 - UV.y) / reach, 0.0, 1.0);
	float a = atan(VERTEX.x, VERTEX.z);
	k = k * k;
	vec3 od = normalize(vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.0001));
	VERTEX += sway * k * mix(0.15, 1.0, smoothstep(-0.5, 0.4, dot(od, normalize(sway + vec3(0.00001)))));   // 다리 쪽으로는 덜 밀린다
	float w = sin(a * 3.0 + TIME * (2.2 + 4.5 * stir) - k * 3.0) * 0.6 + sin(a * 7.0 - TIME * (3.0 + 5.0 * stir) + k * 5.0) * 0.4;
	vec3 out_dir = normalize(vec3(VERTEX.x, 0.0, VERTEX.z) + vec3(0.0001));
	VERTEX += out_dir * k * flex * (0.006 + 0.034 * stir) * (w + 0.55);
	NORMAL = normalize(NORMAL + cross(vec3(0.0, 1.0, 0.0), out_dir) * w * k * flex * (0.10 + 0.35 * stir));
}
void fragment() {
	vec2 u = UV * uvs;
	ALBEDO = texture(tex, u).rgb * tint * 1.25;
	NORMAL_MAP = texture(nor, u).rgb;
	NORMAL_MAP_DEPTH = 1.1;
	ROUGHNESS = texture(rou, u).r;
	SPECULAR = 0.3;
	RIM = rim;
	RIM_TINT = 0.8;
}
