// 실물 스캔 나무(CC0)를 여덟 방향에서 찍은 판. 보는 방향에 맞는 두 칸을 섞어 보여 주고, 찍어 둔 법선으로 게임 빛을 그대로 받는다.
shader_type spatial;
render_mode cull_disabled, world_vertex_coords, shadows_disabled;   // 판 자신의 그림자가 판에 직선으로 지는 것을 막는다(땅에는 그림자가 진다)
#include "res://shaders/mare_world_style.gdshaderinc"
#include "res://shaders/wind.gdshaderinc"
uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D nrm : filter_linear_mipmap;
uniform float size = 5.0;
varying flat float yaw; varying flat float frame; varying vec3 wp; varying vec3 tint;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float k = length(MODEL_MATRIX[1].xyz); float wd = length(MODEL_MATRIX[0].xyz);   // 가로만 줄이면 사이프러스처럼 홀쭉하게
	vec2 v = CAMERA_POSITION_WORLD.xz - o.xz; v /= max(length(v), 0.001);
	yaw = atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	frame = mod((atan(v.x, v.y) - yaw) / TAU * 8.0 + 16.0, 8.0);
	float g = vn(o.xz * 0.075 - vec2(0.82, 0.57) * TIME * 0.62);
	float lean = UV.y < 0.5 ? (0.004 + 0.022 * smoothstep(0.4, 0.86, g)) * (1.0 + 0.4 * sin(TIME * 1.9 + o.x)) : 0.0;
	VERTEX = o + vec3(v.y, 0.0, -v.x) * (UV.x - 0.5) * size * wd + vec3(0.82 * lean, 1.0, 0.57 * lean) * (1.0 - UV.y) * size * k;
	VERTEX.y -= 0.02 * size * k;
	NORMAL = vec3(v.x, 0.0, v.y); wp = VERTEX; tint = COLOR.rgb;
}
vec2 cell(float f, vec2 uv, vec2 pad) { f = mod(f, 8.0); return (vec2(mod(f, 4.0), floor(f / 4.0)) + clamp(uv, pad, 1.0 - pad)) / vec2(4.0, 2.0); }
void fragment() {
	float gentle = mix(0.62, 1.0, alive) * mare_visual_toon;
	vec2 uv = UV + vec2(sin(TIME * 2.3 + wp.x * 1.7 + UV.y * 24.0), cos(TIME * 1.9 + wp.z * 1.5 + UV.x * 22.0)) * 0.0011 * (1.0 - UV.y);   // 잎이 잘게 떤다
	float f0 = floor(frame); float m = smoothstep(0.3, 0.7, frame - f0);
	// One mip level shared by the two actual source views and their normals.
	vec2 tile_size = vec2(textureSize(tex, 0)) / vec2(4.0, 2.0);
	vec2 footprint = max(abs(dFdx(UV) * tile_size), abs(dFdy(UV) * tile_size));
	float lod = clamp(log2(max(max(footprint.x, footprint.y), 1.0)), 0.0, 7.0);
	vec2 pad = clamp((exp2(ceil(lod)) * 0.5 + 1.0) / tile_size, vec2(0.004), vec2(0.48));
	vec2 at0 = cell(f0, uv, pad), at1 = cell(f0 + 1.0, uv, pad);
	vec4 a = textureLod(tex, at0, lod); vec4 b = textureLod(tex, at1, lod); vec4 t = mix(a, b, m);
	if (t.a < 0.30) discard;
	vec3 n = mix(textureLod(nrm, at0, lod).xyz, textureLod(nrm, at1, lod).xyz, m) * 2.0 - 1.0;
	n = normalize(vec3(n.x, n.z, -n.y) + vec3(0.0, 0.25, 0.0));
	float c = cos(yaw), s = sin(yaw); n = vec3(n.x * c + n.z * s, n.y, -n.x * s + n.z * c);
	if (dot(n, normalize(CAMERA_POSITION_WORLD - wp)) < 0.0) n = -n * vec3(1.0, 0.2, 1.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 al = (a.rgb * a.a * (1.0 - m) + b.rgb * b.a * m) / max(t.a, 0.01);
	float lum = dot(al, vec3(0.3, 0.6, 0.1));
	float leaf_value = smoothstep(0.02, 0.34, lum);
	al = mix(vec3(lum), al, 1.02) * mix(vec3(0.80, 0.94, 0.82), vec3(0.93, 1.0, 0.94), gentle) * mix(mix(0.34, 0.74, leaf_value), mix(0.60, 0.88, leaf_value), gentle);
	vec3 c0 = al * tint * mix(cloud_shade(wp.xz, TIME), 1.0, 0.52 * gentle) * mix(mix(0.62, 0.78, gentle), 1.0, smoothstep(1.0, 0.55, UV.y));
	ALBEDO = alive > 0.5 ? mare_outdoor_color(c0, 0.92, 0.32) : mare_outdoor_color(c0, 0.96, 0.30);
	ROUGHNESS = 0.9; SPECULAR = 0.15; BACKLIGHT = vec3(0.03, 0.05, 0.01);
}
