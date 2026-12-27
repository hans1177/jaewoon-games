shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Exact Jahazi source cloth triangle, local yz coordinates in metres. No vertex deformation.
uniform vec4 linen_base : source_color = vec4(.92,.83,.63,1.0);
uniform sampler2D linen_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D linen_rough : filter_linear_mipmap, repeat_enable;
varying vec3 source_pos;
const vec2 A=vec2(-3.55,8.20);
const vec2 B=vec2(3.17,9.00);
const vec2 C=vec2(1.62,1.34);
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);vec2 w=f*f*(3.0-2.0*f);return mix(mix(h(i),h(i+vec2(1,0)),w.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),w.x),w.y);}
float line_dist(vec2 p,vec2 a,vec2 b){vec2 d=normalize(b-a);vec2 q=p-a;return abs(d.x*q.y-d.y*q.x);}
float stitch(float d,float along,float period,float width){float aa=max(fwidth(d),0.001);float line=1.-smoothstep(width,width+aa,abs(d));float ph=fract(along/period);float pulse=smoothstep(.08,.19,ph)*(1.-smoothstep(.65,.82,ph));return line*pulse;}
void vertex(){source_pos=VERTEX;}
void fragment(){
 vec2 p=source_pos.yz;
 vec2 e=normalize(B-A),n=vec2(e.y,-e.x),q=p-A;
 vec2 st=vec2(dot(q,e),dot(q,n));
 // Genuine woven textile maps; coarse weathering is low frequency, not painted dirt.
 vec2 texuv=st*2.7;
 float ao1=texture(linen_ao,texuv).r;
 float ao2=texture(linen_ao,st*.82+vec2(.37,.16)).r;
 float rough=texture(linen_rough,texuv).r;
 float fade=noise2(st*.43+vec2(4.0,7.0))*.62+noise2(st*.91+vec2(2.1,1.2))*.38;
 float upper=1.-smoothstep(.0,3.8,st.y);
 // Source linen tone retained, softened toward weathered natural fibre.
 vec3 base=mix(vec3(dot(linen_base.rgb,vec3(.2126,.7152,.0722))),linen_base.rgb,.70);
 base*=.91+.10*fade+.055*upper;
 base*=.93+.10*ao1+.065*(ao2-.75);
 float sm=(st.x+.20)/.76;
 float panel=floor(sm);
 float panel_tone=mix(.96,1.025,h(vec2(panel,7.0)));
 base*=panel_tone;
 // Narrow longitudinal fabric panel seams, aligned to measured sail-yard axis.
 float ds=(fract(sm)-.5)*.76;
 float aax=max(fwidth(ds),.0015);
 float seam=1.-smoothstep(.008,.020+aax,abs(ds));
 float seam_hi=1.-smoothstep(.003,.010+aax,abs(ds-.019));
 float seam_stitch=stitch(ds+.024,st.y,.061,.006);
 base*=1.-.095*seam-.045*seam_stitch;
 base+=vec3(.023,.019,.012)*seam_hi;
 // Hem follows actual three source triangle boundaries. No alpha or altered geometry.
 float da=line_dist(p,A,B),db=line_dist(p,B,C),dc=line_dist(p,C,A);
 float edge=min(da,min(db,dc));
 float hema=1.-smoothstep(.028,.068+fwidth(edge),edge);
 float edge_along=da<db&&da<dc?dot(p-A,normalize(B-A)):(db<dc?dot(p-B,normalize(C-B)):dot(p-C,normalize(A-C)));
 float hem_stitch=stitch(edge-.039,edge_along,.055,.004);
 float rub=noise2(vec2(edge_along*12.0,edge*65.0));
 float fray=hema*(1.-smoothstep(.002,.016,edge))*smoothstep(.42,.78,rub);
 base*=1.-hema*.10-hem_stitch*.055;
 base+=vec3(.035,.029,.018)*fray;
 // Small colour-matched cloth repair, not a new object or unsupported decoration.
 vec2 patch=st-vec2(4.21,3.12);
 float ang=.12;patch=mat2(vec2(cos(ang),sin(ang)),vec2(-sin(ang),cos(ang)))*patch;
 vec2 pq=abs(patch)-vec2(.17,.125);
 float sdf=length(max(pq,vec2(0.0)))+min(max(pq.x,pq.y),0.0);
 float pa=1.-smoothstep(-.006,.006+fwidth(sdf),sdf);
 float ps=1.-smoothstep(.004,.011+fwidth(sdf),abs(sdf+.018));
 float pitch=fract((patch.x+patch.y)*24.0);
 base=mix(base,base*vec3(1.06,1.045,1.02),pa*.70);
 base*=1.-ps*.09*step(.22,pitch)*step(pitch,.75);
 // Sub-millimetre optical fibre relief using cotangent gradient, no UV/tangent attribute writes.
 float height=(ao1-.78)*.0009+(ao2-.78)*.0015+seam_hi*.0009;
 vec3 nd=normalize(NORMAL),dx=dFdx(VERTEX),dy=dFdy(VERTEX);
 vec3 r1=cross(dy,nd),r2=cross(nd,dx);float det=dot(dx,r1);
 if(abs(det)>1e-8){vec3 grad=(r1*dFdx(height)+r2*dFdy(height))/det;NORMAL=normalize(nd-grad);}
 ALBEDO=clamp(base,vec3(0.0),vec3(1.0));
 METALLIC=0.0;
 ROUGHNESS=clamp(.89+.10*rough,.87,.99);
 SPECULAR=.26;
}
