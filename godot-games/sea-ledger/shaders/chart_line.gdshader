// 굵기를 화면 픽셀로 정하는 선(해안·강·해역 경계). 확대해도 같은 굵기.
shader_type canvas_item;
render_mode skip_vertex_transform;
uniform vec4 col : source_color = vec4(0.25, 0.15, 0.07, 1.0);
uniform float width = 1.6;
uniform vec2 shift = vec2(0.0);
varying float side;
void vertex() { vec2 u = UV; side = VERTEX_ID % 2 == 0 ? 1.0 : -1.0; VERTEX = (MODEL_MATRIX * vec4(VERTEX, 0.0, 1.0)).xy + u * (width * 0.5 + 0.7) + shift; }
void fragment() { float e = (1.0 - abs(side)) * (width * 0.5 + 0.7); COLOR = vec4(col.rgb, col.a * smoothstep(0.0, 1.4, e)); }
