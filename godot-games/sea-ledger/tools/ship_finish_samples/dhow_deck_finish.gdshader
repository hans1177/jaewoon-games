// Isolated Dhow deck surface review: source-position projection only.
// No vertex displacement, no UV writes, no texture generation.
shader_type spatial;
render_mode cull_disabled;
uniform vec4 source_tint : source_color = vec4(1.0);
uniform float source_roughness = 0.88;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
// Explicit review parameter only. Zero reproduces V1.
uniform float wear_amount : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D wood_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D wood_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 local_pos;
// Deterministic non-periodic value noise in source units, not TIME-based dirt.
float wear_hash(vec2 cell) {
    return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}
float wear_noise(vec2 q) {
    vec2 i = floor(q), f = fract(q);
    f = f * f * (3.0 - 2.0 * f);
    return mix(mix(wear_hash(i), wear_hash(i + vec2(1,0)), f.x),
        mix(wear_hash(i + vec2(0,1)), wear_hash(i + vec2(1,1)), f.x), f.y);
}
float scuff_mask(vec2 p, vec2 center) {
    // Restrained abrasion halo around a measured rope/deck overlap,
    // not a claim of physically simulated wear.
    return 1.0 - smoothstep(0.28, 1.0, length((p - center) / vec2(0.58, 0.29)));
}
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
    float weather = 0.0;
    float abrasion = 0.0;
    ROUGHNESS = source_roughness;
    if (wear_amount > 0.0) {
        vec2 q = local_pos.xz;
        // Broad sun/weather variation and narrower longitudinal grain.
        weather = smoothstep(0.28, 0.78, wear_noise(q * vec2(0.32, 0.65)) * 0.72
            + wear_noise(q * vec2(1.1, 2.3) + vec2(9.0, 17.0)) * 0.28);
        if (top && local_pos.y > 7.7) {
            // Exact source deck AABB x=[-18.8,-6.8], z=[-3.9375,3.9375].
            float edge_dist = min(min(q.x + 18.8, -6.8 - q.x),
                min(q.y + 3.9375, 3.9375 - q.y));
            float edge = 1.0 - smoothstep(0.045, 0.24, edge_dist);
            // Four contact centers measured from rope triangles crossing
            // the source deck top y=7.84375; approximate visual wear only.
            float rope = max(max(scuff_mask(q, vec2(-11.53, -3.315)),
                    scuff_mask(q, vec2(-11.53, 3.315))),
                max(scuff_mask(q, vec2(-13.04, 0.0)), scuff_mask(q, vec2(-8.03, 0.0))));
            abrasion = clamp(edge * 0.58 + rope, 0.0, 1.0)
                * mix(0.70, 1.0, wear_noise(q * vec2(4.1, 11.5)));
        }
        vec3 base = ALBEDO;
        float luminance = dot(base, vec3(0.2126, 0.7152, 0.0722));
        // Weathered fibers fade toward a little grey; grazed edges polish
        // locally. Keep overall tone, no arbitrary black dirt multiplier.
        vec3 weathered = mix(base, vec3(luminance), 0.18) * 1.11;
        ALBEDO = mix(base * (1.0 - 0.055 * wear_amount), weathered, weather * wear_amount * 0.90);
        vec3 burnished = mix(ALBEDO, vec3(luminance), 0.12) * 1.16;
        ALBEDO = mix(ALBEDO, burnished, abrasion * wear_amount * 0.74);
        ROUGHNESS = clamp(source_roughness + wear_amount * (0.055 * weather - 0.065 * abrasion), 0.0, 1.0);
    }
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
        float strength = (top ? 0.40 : 0.25) * (1.0 + wear_amount * (0.38 * weather - 0.52 * abrasion));
        NORMAL = normalize(n + t * grain_n.x * strength + b * grain_n.y * strength);
    } else {
        NORMAL = n;
    }
}
