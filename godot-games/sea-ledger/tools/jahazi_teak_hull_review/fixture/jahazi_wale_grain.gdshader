shader_type spatial;
#include "res://wood_luminance.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Directional source component grain; vertex-ID lookup has no geometry deformation.
uniform vec4 timber_base : source_color=vec4(.33,.19,.08,1.0);
uniform sampler2D grain_profile : filter_nearest, repeat_disable;
uniform sampler2D wood_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_disp : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_rough : filter_linear_mipmap, repeat_enable;
varying vec4 fiber;
varying vec3 local_pos;
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);vec2 w=f*f*(3.-2.*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),w.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),w.x),w.y);}
void vertex(){fiber=texelFetch(grain_profile,ivec2(VERTEX_ID%1024,VERTEX_ID/1024),0);local_pos=VERTEX;}
void fragment(){
 float folded=1.-abs(2.*fract(fiber.y)-1.);
 vec2 uv=vec2(fiber.x,.30+.60*folded);
 vec3 tex=texture(wood_diff,uv).rgb;
 float norm_grain=wood_normalized_luminance(tex,OUTPUT_IS_SRGB,.06101564645,.03946137238,.090528272995);
 float relief=texture(wood_disp,uv).r;
 float r=texture(wood_rough,uv).r;
 float detail=.26*norm_grain+(relief-.49)*.20;
 float weather=n2(vec2(local_pos.y*1.5,local_pos.z*2.0)+vec2(step(0.,local_pos.x)*7.,fiber.w*5.));
 float dry=smoothstep(.7,1.8,local_pos.z)*(.35+.65*weather);
 float wet=(1.-smoothstep(-.15,.55,local_pos.z))*(.55+.45*weather);
 float lum=dot(timber_base.rgb,vec3(.2126,.7152,.0722));
 vec3 base=mix(timber_base.rgb,vec3(lum),.24);
 base*= (.91+detail)*(.91+.16*weather)*(1.-.20*wet);
 base=mix(base,base*vec3(1.16,1.14,1.06)+vec3(.014,.010,.005),dry*.43);
 // Local worn polish where exposed, no arbitrary black/grime or fake nails.
 ALBEDO=clamp(base,vec3(0.),vec3(1.));METALLIC=0.;ROUGHNESS=clamp(.83+.13*r-.12*wet+.035*dry,.68,.99);SPECULAR=.23;
}
