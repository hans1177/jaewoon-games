shader_type spatial;
render_mode unshaded,cull_disabled;
// Sample exact photo texels in the actual compatibility spatial renderer.
uniform sampler2D wood_color : source_color, filter_nearest, repeat_disable;
uniform sampler2D wood_data : filter_nearest, repeat_disable;
uniform vec2 sample_xy[8];
uniform vec3 encoded_ref[8];
uniform vec3 linear_ref[8];
uniform float median_linear=.061246;
uniform float p10_linear=.03955;
uniform float p90_linear=.09084;
vec3 decode_srgb(vec3 s){return mix(s/12.92,pow((s+.055)/1.055,vec3(2.4)),step(vec3(.04045),s));}
void fragment(){
 int col=int(clamp(floor(UV.x*8.0),0.0,7.0));
 int row=int(clamp(floor(UV.y*8.0),0.0,7.0));
 ivec2 xy=ivec2(sample_xy[col]);
 vec3 cs=texelFetch(wood_color,xy,0).rgb;
 vec3 ds=texelFetch(wood_data,xy,0).rgb;
 vec3 lin=decode_srgb(ds);
 vec3 a=vec3(0.0);
 if(row==0)a=encoded_ref[col];
 else if(row==1)a=linear_ref[col];
 else if(row==2)a=cs;
 else if(row==3)a=ds;
 else if(row==4)a=lin;
 else if(row==5)a=vec3(OUTPUT_IS_SRGB?1.0:0.0);
 else if(row==6){float old=clamp((dot(cs,vec3(.2126,.7152,.0722))-.061)*10.5,-.39,.52);a=vec3((old+.39)/.91);}
 else {float y=dot(lin,vec3(.2126,.7152,.0722));float f=clamp((y-median_linear)/max(p90_linear-p10_linear,.0001),-1.0,1.0);a=vec3(.5+.5*f);}
 ALBEDO=a;
}
