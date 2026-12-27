// Isolated Dhow deck surface review: source-position projection only.
// No vertex displacement, no UV writes, no texture generation.
shader_type spatial;
render_mode cull_disabled;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform float source_roughness = 0.88;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
uniform sampler2D wood_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local_pos;
void vertex() {
    local_pos = VERTEX;
}
void fragment() {
    // The source is a thin box with shared corners. A single flat UV
    // projection collapses its sides. Choose long-grain axes per face
    // using actual source position derivatives, not color or height.
    vec3 geo = abs(cross(dFdx(local_pos), dFdy(local_pos)));
    bool top = geo.y >= max(geo.x, geo.z);
    bool long_side = geo.z >= geo.x;
    vec3 u_axis = (top || long_side) ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 0.0, 1.0);
    vec3 v_axis = top ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
    vec2 uv = vec2(dot(local_pos, u_axis) / 5.6, dot(local_pos, v_axis) / 2.8);
    // Existing grayscale CC0 plank tile mean: measured sRGB .719, linear .490.
    // Keep source material tone, avoid repeated blanket darkening.
    vec3 w = texture(wood_map, uv).rgb;
    float mean_luma = OUTPUT_IS_SRGB ? 0.719 : 0.490;
    float grain = clamp(dot(w, vec3(0.333333)) / mean_luma, 0.55, 1.40);
    ALBEDO = source_tint.rgb * mix(1.0, grain, top ? 0.72 : 0.45);
    ROUGHNESS = source_roughness;
    METALLIC = source_metallic;
    SPECULAR = source_specular;
    // Convert the same source-space planar axes into view-space tangents.
    // Original geometry lacks UVs/tangents; avoid inventing constant UVs.
    vec3 n = normalize(NORMAL);
    n = FRONT_FACING ? n : -n;
    vec3 u = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(u_axis, 0.0)).xyz);
    vec3 v = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(v_axis, 0.0)).xyz);
    vec3 t = u - n * dot(u, n);
    if (length(t) > 0.0001) {
        t = normalize(t);
        vec3 b = normalize(cross(n, t));
        b *= dot(b, v) < 0.0 ? -1.0 : 1.0;
        vec2 grain_n = texture(wood_normal, uv).xy * 2.0 - 1.0;
        float strength = top ? 0.40 : 0.25;
        NORMAL = normalize(n + t * grain_n.x * strength + b * grain_n.y * strength);
    } else {
        NORMAL = n;
    }
}
