// 바다: 게르스트너 파도 3겹 + 깊이색 + 프레넬 반사 + 물마루 거품. 회화풍에 맞춰 색을 부드럽게 섞는다.
shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;

uniform vec4 deep_color : source_color = vec4(0.04, 0.17, 0.28, 1.0);
uniform vec4 shallow_color : source_color = vec4(0.10, 0.42, 0.50, 1.0);
uniform vec4 foam_color : source_color = vec4(0.92, 0.95, 0.94, 1.0);
uniform float wave_scale = 1.0;
uniform vec4 wave_a = vec4(1.0, 0.4, 0.16, 46.0);  // dir.xy, steepness, wavelength
uniform vec4 wave_b = vec4(-0.6, 1.0, 0.12, 27.0);
uniform vec4 wave_c = vec4(0.3, -0.9, 0.08, 13.0);

varying float crest;
varying vec3 world_pos;

vec3 gerstner(vec4 w, vec3 p, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.28318 / w.w;
	float c = sqrt(9.8 / k);
	vec2 d = normalize(w.xy);
	float f = k * (dot(d, p.xz) - c * TIME);
	float a = w.z / k;
	tangent += vec3(-d.x * d.x * (w.z * sin(f)), d.x * (w.z * cos(f)), -d.x * d.y * (w.z * sin(f)));
	binormal += vec3(-d.x * d.y * (w.z * sin(f)), d.y * (w.z * cos(f)), -d.y * d.y * (w.z * sin(f)));
	return vec3(d.x * (a * cos(f)), a * sin(f), d.y * (a * cos(f)));
}

void vertex() {
	vec3 p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 t = vec3(1.0, 0.0, 0.0);
	vec3 b = vec3(0.0, 0.0, 1.0);
	vec3 off = gerstner(wave_a, p, t, b) + gerstner(wave_b, p, t, b) + gerstner(wave_c, p, t, b);
	VERTEX += off * wave_scale;
	NORMAL = normalize(cross(b, t));
	crest = clamp(off.y * 0.45 + 0.15, 0.0, 1.0);
	world_pos = p;
}

void fragment() {
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 col = mix(deep_color.rgb, shallow_color.rgb, crest);
	float foam = smoothstep(0.78, 1.0, crest) * (0.6 + 0.4 * sin(world_pos.x * 0.9 + TIME) * sin(world_pos.z * 1.1 - TIME * 0.7));
	ALBEDO = mix(col, foam_color.rgb, clamp(foam, 0.0, 1.0));
	ROUGHNESS = mix(0.06, 0.5, foam);
	METALLIC = 0.0;
	SPECULAR = 0.6;
	EMISSION = col * fres * 0.25;
}
