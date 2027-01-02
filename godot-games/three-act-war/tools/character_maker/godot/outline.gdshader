shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
uniform float width = 0.0045;
uniform vec3 ink : source_color = vec3(0.05, 0.03, 0.05);
void vertex() { vec4 v = MODELVIEW_MATRIX * vec4(VERTEX, 1.0); float d = clamp(-v.z / 4.0, 0.35, 3.0); VERTEX += NORMAL * width * d; }
void fragment() { ALBEDO = ink; }
