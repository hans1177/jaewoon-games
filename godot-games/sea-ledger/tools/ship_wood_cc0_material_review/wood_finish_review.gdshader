shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_gl_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
// Source map transformed offline to U-aligned horizontal grain. Rotate only with matching tangent frame.
uniform bool quarter_turn = false;
uniform bool continuous_tile = true;
uniform vec2 uv_repeat = vec2(1.0);
uniform float normal_strength : hint_range(0.0,1.0) = 0.65;
// Explicit part-local waterline only; never derive from generic hull UV/anchor weights.
uniform bool local_waterline_enabled = false;
uniform float wet_below = -0.32;
uniform float dry_above = -0.13;
// Dry from actual source, conservative damp multiplier, no generated dirt/paint.
uniform float damp_amount : hint_range(0.0,1.0) = 0.65;
varying float finish_y;
void vertex(){
 finish_y=VERTEX.y;
}
void fragment(){
 vec2 q=UV*uv_repeat;
 if (quarter_turn){q=vec2(q.y,1.0-q.x);}
 if (!continuous_tile){q=clamp(q,vec2(0.001),vec2(0.999));}
 vec3 base=texture(albedo_tex,q).rgb;
 vec3 nm=texture(normal_gl_tex,q).xyz*2.0-1.0;
 if (quarter_turn){nm.xy=vec2(-nm.y,nm.x);}
 float wet=0.0;
 if (local_waterline_enabled && dry_above>wet_below){
  wet=(1.0-smoothstep(wet_below,dry_above,finish_y))*damp_amount;
 }
 ALBEDO=base*mix(vec3(1.0),vec3(0.79,0.77,0.74),wet);
 METALLIC=0.0;
 ROUGHNESS=clamp(texture(roughness_tex,q).r*mix(1.0,0.78,wet),0.28,0.98);
 NORMAL_MAP=normalize(nm)*0.5+0.5;
 NORMAL_MAP_DEPTH=normal_strength;
}
