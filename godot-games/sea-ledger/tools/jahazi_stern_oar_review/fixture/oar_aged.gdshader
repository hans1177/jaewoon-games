shader_type spatial;
#include "res://wood_luminance.gdshaderinc"
render_mode cull_disabled,diffuse_burley,specular_schlick_ggx;
uniform vec4 stem_base : source_color=vec4(.41,.27,.13,1.0);
uniform sampler2D wood_diff : source_color,filter_linear_mipmap,repeat_enable;
uniform sampler2D wood_rough : filter_linear_mipmap,repeat_enable;
uniform sampler2D wood_disp : filter_linear_mipmap,repeat_enable;
varying vec3 local_p;
void vertex(){local_p=VERTEX;}
void fragment(){
 // Grain follows exact tapered high prow centerline, sample one wood board interior.
 vec3 axis=normalize(vec3(0.,.57,1.17));
 float along=dot(local_p-vec3(0.,3.38,-.22),axis);
 float v=.30+.60*clamp(along/1.32,0.,1.);
 vec3 across=normalize(cross(axis,vec3(1.,0.,0.)));float transverse=dot(local_p-vec3(0.,3.38,-.22),across);float u=(2.+.10+.80*clamp((transverse+.14)/.28,0.,1.))/5.;
 vec2 uv=vec2(u,v);vec3 photo=texture(wood_diff,uv).rgb;
 float grain=.23*wood_normalized_luminance(photo,OUTPUT_IS_SRGB,.06101564645,.03946137238,.090528272995);
 float h=texture(wood_disp,uv).r;float rough=texture(wood_rough,uv).r;
 float wear=smoothstep(.76,1.1,along);
 vec3 base=stem_base.rgb*(.90+grain+(h-.49)*.20);base=mix(base,base*vec3(1.12,1.10,1.04),wear*.4);
 ALBEDO=clamp(base,vec3(0.),vec3(1.));ROUGHNESS=clamp(.86+.11*rough,.80,.99);METALLIC=0.;SPECULAR=.23;
}
