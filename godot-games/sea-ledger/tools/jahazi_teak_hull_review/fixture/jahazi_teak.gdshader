shader_type spatial;
#include "res://wood_luminance.gdshaderinc"
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Exact Jahazi outer hull source local Y fore-aft, Z height. No geometry deformation.
uniform vec4 teak_base : source_color = vec4(.49,.31,.14,1.0);
uniform sampler2D wood_diff : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_disp : filter_linear_mipmap, repeat_enable;
varying vec3 source_pos;
const float bottom[27]=float[27](.639999986,.419337332,.229506671,.068008602,-.067611076,-.179761425,-.270806342,-.343064547,-.398809552,-.440269828,-.469628513,-.489023715,-.500548303,-.506250024,-.507512331,-.503197610,-.491503805,-.470583886,-.438545555,-.393451422,-.333318859,-.256120116,-.159782216,-.042187117,.098828472,.265472978,.460000008);
float hash2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n2(vec2 p){vec2 i=floor(p),f=fract(p);vec2 w=f*f*(3.-2.*f);return mix(mix(hash2(i),hash2(i+vec2(1,0)),w.x),mix(hash2(i+vec2(0,1)),hash2(i+vec2(1,1)),w.x),w.y);}
void vertex(){source_pos=VERTEX;}
void fragment(){
 vec3 p=source_pos;
 float station=clamp((p.y+3.9)/7.45*26.,0.,25.999999);
 int j=int(floor(station));float z0=mix(bottom[j],bottom[j+1],fract(station));
 float level=clamp((p.z-z0)/(.2466666667),0.,5.999999);
 float row=floor(level),u=fract(level);float side=step(0.,p.x);
 // Actual 5-board grey wood photo: grain vertical, sampled only within board interior.
 // Nail row near v=.15 excluded; original source geometry has its own joints/wales.
 float board=mod(row+side*2.,5.);
 float phase=hash2(vec2(row,side+2.));
 float along=fract((p.y+3.9)/1.85+phase);
 float folded=1.-abs(2.*along-1.);
 vec2 uv=vec2((board+.065+.87*u)/5.,.29+.62*folded);
 vec3 photo=texture(wood_diff,uv).rgb;
 float norm_grain=wood_normalized_luminance(photo,OUTPUT_IS_SRGB,.06101564645,.03946137238,.090528272995);
 float relief=texture(wood_disp,uv).r;
 float rough=texture(wood_rough,uv).r;
 // Teak tone preserved; old photo intensity controls grain rather than copying grey board paint.
 float grain=.26*norm_grain;
 float macro=n2(vec2(p.y*.73,level*.84)+vec2(side*10.,2.6));
 float row_tone=mix(.88,1.09,hash2(vec2(row,side+11.)));
 float damp=(1.-smoothstep(.25,2.15,level))*(.55+.45*n2(vec2(p.y*1.2,side+5.)));
 float dry=smoothstep(3.4,5.95,level)*(.38+.62*macro);
 // Relative lower/upper exposure bands, not claimed exact game waterline.
 vec3 base=mix(teak_base.rgb,vec3(dot(teak_base.rgb,vec3(.2126,.7152,.0722))),.13);
 base*=row_tone*(.94+grain+(relief-.49)*.20)*(.92+.15*macro);
 base*=1.-.17*damp;
 base=mix(base,base*vec3(1.18,1.18,1.06)+vec3(.012,.009,.004),dry*.55);
 float edge=min(u,1.-u);float aa=max(fwidth(edge),.003);
 float seam=1.-smoothstep(.012,.043+aa,edge);
 float edge_wear=(1.-smoothstep(.025,.08+aa,abs(edge-.066)))*smoothstep(.56,.81,n2(vec2(p.y*3.8,row+side*9.)));
 base*=1.-seam*(.11+.10*damp);
 base+=vec3(.025,.018,.009)*edge_wear;
 // Subtle localized rubbed finish at source upper rim, no random black stains or invented nail rows.
 float rim=smoothstep(5.65,5.98,level)*smoothstep(.45,.75,n2(vec2(p.y*2.0,side+19.)));
 base=mix(base,base*1.12,rim*.38);
 ALBEDO=clamp(base,vec3(0.),vec3(1.));METALLIC=0.;ROUGHNESS=clamp(.84+.14*rough-.16*damp+.04*dry,.68,.99);SPECULAR=.23;
}
