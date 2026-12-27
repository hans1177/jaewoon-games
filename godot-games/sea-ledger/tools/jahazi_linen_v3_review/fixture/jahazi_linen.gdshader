shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Exact Jahazi cloth-only optical material. No vertex displacement or alpha change.
uniform vec4 linen_base : source_color = vec4(.92,.83,.63,1.0);
uniform sampler2D linen_diff : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D linen_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D linen_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D linen_rough : filter_linear_mipmap, repeat_enable;
varying vec3 source_pos;
const vec2 A=vec2(-3.55,8.20);
const vec2 B=vec2(3.17,9.00);
const vec2 C=vec2(1.62,1.34);
const vec3 LUMA=vec3(.2126,.7152,.0722);
vec3 decode_srgb(vec3 s){return mix(s/12.92,pow((s+.055)/1.055,vec3(2.4)),step(vec3(.04045),s));}
vec3 encode_srgb(vec3 s){return mix(s*12.92,1.055*pow(max(s,vec3(0.)),vec3(1./2.4))-.055,step(vec3(.0031308),s));}
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453123);}
float noise2(vec2 p){vec2 i=floor(p),f=fract(p);vec2 w=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),w.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),w.x),w.y);}
float line_dist(vec2 p,vec2 a,vec2 b){vec2 d=normalize(b-a);vec2 q=p-a;return abs(d.x*q.y-d.y*q.x);}
float stitch(float d,float along,float period,float width){float aa=max(fwidth(d),.001);float line=1.-smoothstep(width,width+aa,abs(d));float ph=fract(along/period);float pulse=smoothstep(.08,.19,ph)*(1.-smoothstep(.65,.82,ph));return line*pulse;}
void vertex(){
 source_pos=VERTEX;
 // Stable analytic tangent frame for actual projected linen UVs on POSITION-only cloth.
 // Imported normal is untouched; no derivative-normal speckle and no geometry/UV edit.
 vec2 e=normalize(B-A),f=vec2(e.y,-e.x);
 vec3 n=normalize(NORMAL);
 vec3 t=vec3(0.,e.x,e.y);
 t=normalize(t-n*dot(n,t));
 vec3 b=normalize(cross(n,t));
 if(dot(b,vec3(0.,f.x,f.y))<0.)b=-b;
 TANGENT=t;BINORMAL=b;
}
void fragment(){
 vec2 p=source_pos.yz;
 vec2 e=normalize(B-A),n=vec2(e.y,-e.x),q=p-A;
 vec2 st=vec2(dot(q,e),dot(q,n));
 vec2 texuv=st*2.15;
 // Actual Compatibility color diagnostic: tagged texture yields encoded RGB when OUTPUT_IS_SRGB.
 // Only the diffuse photo uses sRGB conversion. Physical normal/AO/roughness are data.
 vec3 cloth_sample=texture(linen_diff,texuv).rgb;
 vec3 cloth_linear=OUTPUT_IS_SRGB?decode_srgb(cloth_sample):cloth_sample;
 float grain=clamp((dot(cloth_linear,LUMA)-.40321426)/(.46880317-.31915588),-1.,1.);
 // Keep the historic source warm hue, deliberately reduce the overexposed base.
 vec3 original=OUTPUT_IS_SRGB?linen_base.rgb:encode_srgb(linen_base.rgb);
 vec3 base=mix(original*.64,vec3(.60,.535,.435),.32);
 float ao=texture(linen_ao,texuv).r;
 float rough=texture(linen_rough,texuv).r;
 float faded=noise2(st*.45+vec2(4.,7.))*.64+noise2(st*.89+vec2(2.,1.2))*.36;
 float upper=1.-smoothstep(0.,3.8,st.y);
 base*=1.+.22*grain;
 base*=.90+.14*ao;
 base=mix(base,base*vec3(1.12,1.10,1.065),upper*(.15+.47*faded));
 base*=.92+.10*faded;
 // Visible sewn panels, subtle asymmetric seam lap and periodic stitches.
 float sm=(st.x+.20)/.76;float panel=floor(sm);
 base*=mix(.93,1.045,h(vec2(panel,7.)));
 float ds=(fract(sm)-.5)*.76,aax=max(fwidth(ds),.0015);
 float seam=1.-smoothstep(.010,.026+aax,abs(ds));
 float seam_hi=1.-smoothstep(.005,.014+aax,abs(ds-.026));
 float seam_stitch=stitch(ds+.026,st.y,.075,.008);
 base*=1.-.18*seam-.095*seam_stitch;
 base+=vec3(.026,.021,.014)*seam_hi;
 // Actual source triangle perimeter: sewn hem, localized dye loss and optical fibre wear only.
 float da=line_dist(p,A,B),db=line_dist(p,B,C),dc=line_dist(p,C,A);
 float edge=min(da,min(db,dc));
 float ea=da<db&&da<dc?dot(p-A,normalize(B-A)):(db<dc?dot(p-B,normalize(C-B)):dot(p-C,normalize(A-C)));
 float hem=1.-smoothstep(.035,.085+fwidth(edge),edge);
 float hem_stitch=stitch(edge-.048,ea,.068,.006);
 float rub=noise2(vec2(ea*2.8,edge*25.));
 float edgefade=(1.-smoothstep(.035,.19,edge))*smoothstep(.35,.78,rub);
 float fray=(1.-smoothstep(.004,.022+fwidth(edge),edge))*smoothstep(.39,.73,noise2(vec2(ea*20.,edge*85.)));
 base=mix(base,base*vec3(1.18,1.145,1.10),edgefade*.55);
 base*=1.-hem*.12-hem_stitch*.10;
 base+=vec3(.045,.036,.023)*fray;
 // One small hand-mended patch with a slight contrast and stitched edge. No simulated tear.
 vec2 patch=st-vec2(4.21,3.12);
 float ang=.12;patch=mat2(vec2(cos(ang),sin(ang)),vec2(-sin(ang),cos(ang)))*patch;
 vec2 pq=abs(patch)-vec2(.24,.17);
 float sdf=length(max(pq,vec2(0.)))+min(max(pq.x,pq.y),0.);
 float pa=1.-smoothstep(-.006,.009+fwidth(sdf),sdf);
 float ps=1.-smoothstep(.005,.014+fwidth(sdf),abs(sdf+.019));
 float pitch=fract((patch.x+patch.y)*23.);
 base=mix(base,base*vec3(1.095,1.07,1.045),pa*.83);
 base*=1.-ps*.16*step(.20,pitch)*step(pitch,.78);
 vec3 out_srgb=clamp(base,vec3(.0),vec3(.88));
 ALBEDO=OUTPUT_IS_SRGB?out_srgb:decode_srgb(out_srgb);
 METALLIC=0.;
 ROUGHNESS=clamp(.84+.15*rough+.025*edgefade,.84,.99);
 SPECULAR=.19;
 NORMAL_MAP=texture(linen_normal,texuv).rgb;
 NORMAL_MAP_DEPTH=.16;
}
