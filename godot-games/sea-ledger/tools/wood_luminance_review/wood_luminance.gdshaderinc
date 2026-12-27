// Calibrated tagged-photo luminance helper. Actual Godot4.3 Compatibility proof:
// OUTPUT_IS_SRGB true; source_color sample encoded, explicit decode matches CPU linear.
// Other renderers not tested; do not double-decode a linear color-tagged sample.
// For raw authored sRGB photo stored as a data sampler, use decode directly.
// Do NOT apply this transfer function to physical roughness, normal, height maps.
const vec3 WOOD_LUMA_WEIGHTS=vec3(.2126,.7152,.0722);
vec3 wood_decode_srgb(vec3 s){return mix(s/12.92,pow((s+.055)/1.055,vec3(2.4)),step(vec3(.04045),s));}
float wood_normalized_luminance(vec3 tagged_photo,bool output_is_srgb,float median_linear,float p10_linear,float p90_linear){
 vec3 linear_photo=output_is_srgb?wood_decode_srgb(tagged_photo):tagged_photo;
 float value=dot(linear_photo,WOOD_LUMA_WEIGHTS);
 return clamp((value-median_linear)/max(p90_linear-p10_linear,.0001),-1.0,1.0);
}
