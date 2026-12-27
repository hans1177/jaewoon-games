shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Private source-pinned visual review approximation. No movement, anchor, gameplay or hull physics.
uniform int role = 0;
uniform bool use_atlas = true;
uniform vec4 source_factor : source_color = vec4(1.0);
uniform float source_roughness = 1.0;
uniform float source_metallic = 1.0;
uniform vec3 source_offset = vec3(0.0);
uniform sampler2D source_atlas : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D source_mr : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_diffuse : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_disp : filter_linear_mipmap, repeat_enable;
uniform sampler2D wood_rough : filter_linear_mipmap, repeat_enable;
uniform sampler2D linen_ao : filter_linear_mipmap, repeat_enable;
uniform sampler2D linen_rough : filter_linear_mipmap, repeat_enable;
varying vec3 ref_pos;
void vertex() {
    // Local scene position + hash-pinned source translation (all verified source node bases identity).
    // Converts glTF/Godot Y-up to Blender review coordinates; independent of scene-root movement.
    vec3 q = VERTEX + source_offset;
    ref_pos = vec3(q.x, -q.z, q.y);
}
float lum(vec3 c) { return dot(c,vec3(0.2126,0.7152,0.0722)); }
float ramp(float x,float a,float b,float lo,float hi) { return mix(lo,hi,clamp((x-a)/max(b-a,0.000001),0.0,1.0)); }
float ping(float x,float w) { return w-abs(mod(x,2.0*w)-w); }
float h3(vec3 p) { return fract(sin(dot(p,vec3(127.1,311.7,74.7)))*43758.5453); }
float vn(vec3 p) {
    vec3 i=floor(p);vec3 f=fract(p);f=f*f*(3.0-2.0*f);
    return mix(mix(mix(h3(i),h3(i+vec3(1,0,0)),f.x),mix(h3(i+vec3(0,1,0)),h3(i+vec3(1,1,0)),f.x),f.y),mix(mix(h3(i+vec3(0,0,1)),h3(i+vec3(1,0,1)),f.x),mix(h3(i+vec3(0,1,1)),h3(i+vec3(1,1,1)),f.x),f.y),f.z);
}
float noise2(vec3 p) { return .7*vn(p)+.3*vn(p*2.07+vec3(11.2)); }
vec3 hsv(vec3 c) {
    float mx=max(c.r,max(c.g,c.b)); float mn=min(c.r,min(c.g,c.b)); float d=mx-mn;float h=0.0;
    if(d>0.00001) { if(mx==c.r) {h=mod((c.g-c.b)/d,6.0);} else if(mx==c.g){h=(c.b-c.r)/d+2.0;}else{h=(c.r-c.g)/d+4.0;} }
    return vec3(h/6.0,mx>0.00001?d/mx:0.0,mx);
}
vec3 rgb(vec3 c) {
    vec3 p=abs(fract(c.xxx+vec3(0.0,0.6666667,0.3333333))*6.0-3.0);
    return c.z*mix(vec3(1.0),clamp(p-1.0,0.0,1.0),c.y);
}
float exact_sail_edge(vec3 p,int sail_role) { float result=0.0;
if(sail_role==1) {
float d0 = min(min(min(min(min(dot(p.xz,vec2(0.99546531,0.09512522))+4.29868719,dot(p.xz,vec2(0.99539961,0.09581028))+4.28819717),dot(p.xz,vec2(-0.00000000,1.00000000))+-10.30600000),dot(p.xz,vec2(-0.99539961,0.09581028))+4.28819717),dot(p.xz,vec2(-0.99546531,0.09512522))+4.29868719),dot(p.xz,vec2(-0.00000000,-1.00000000))+15.50600000);
float m0=ramp(p.y,0.93357476,0.96657476,0.0,1.0)*ramp(p.y,2.34311056,2.37611056,1.0,0.0)*ramp(p.z,10.28050480,10.30450480,0.0,1.0)*ramp(p.z,15.50728281,15.53128281,1.0,0.0);
result=max(result,m0*ramp(d0,0.0,.13,1.0,0.0));
float d1 = min(min(min(min(min(min(min(min(min(dot(p.xz,vec2(-0.00000000,1.00000000))+-16.50600000,dot(p.xz,vec2(-0.99291624,-0.11881643))+6.82647354),dot(p.xz,vec2(-0.99287026,-0.11920003))+6.83313608),dot(p.xz,vec2(-0.99282410,-0.11958386))+6.84091405),dot(p.xz,vec2(-0.00029053,-0.99999996))+21.50724837),dot(p.xz,vec2(-0.00000000,-1.00000000))+21.50700000),dot(p.xz,vec2(0.00058207,-0.99999983))+21.50849927),dot(p.xz,vec2(0.99282410,-0.11958386))+6.84091405),dot(p.xz,vec2(0.99287026,-0.11920003))+6.83313608),dot(p.xz,vec2(0.99291624,-0.11881643))+6.82647354);
float m1=ramp(p.y,1.11691245,1.14991245,0.0,1.0)*ramp(p.y,2.34311053,2.37611053,1.0,0.0)*ramp(p.z,16.48083649,16.50483649,0.0,1.0)*ramp(p.z,21.50779970,21.53179970,1.0,0.0);
result=max(result,m1*ramp(d1,0.0,.13,1.0,0.0));
float d2 = min(min(min(min(min(min(min(min(min(dot(p.xz,vec2(-0.00000000,1.00000000))+-15.20100000,dot(p.xz,vec2(-0.99530181,-0.09682097))+5.55251301),dot(p.xz,vec2(-0.99523897,-0.09746478))+5.56349843),dot(p.xz,vec2(-0.99514738,-0.09839555))+5.58005859),dot(p.xz,vec2(-0.00069686,-0.99999976))+20.30350378),dot(p.xz,vec2(-0.00000000,-1.00000000))+20.30200000),dot(p.xz,vec2(0.00131233,-0.99999914))+20.30570692),dot(p.xz,vec2(0.99507122,-0.09916281))+5.59536054),dot(p.xz,vec2(0.99519194,-0.09794387))+5.57282829),dot(p.xz,vec2(0.99535421,-0.09628086))+5.54451755);
float m2=ramp(p.y,-5.25416342,-5.22116342,0.0,1.0)*ramp(p.y,-4.15688977,-4.12388977,1.0,0.0)*ramp(p.z,15.17608509,15.20008509,0.0,1.0)*ramp(p.z,20.30315263,20.32715263,1.0,0.0);
result=max(result,m2*ramp(d2,0.0,.13,1.0,0.0));
float d3 = min(min(min(min(min(min(min(dot(p.xz,vec2(0.99529731,0.09686730))+3.59118733,dot(p.xz,vec2(0.99525760,0.09727443))+3.58588849),dot(p.xz,vec2(-0.00000000,1.00000000))+-10.20100000),dot(p.xz,vec2(-0.99525760,0.09727443))+3.58588849),dot(p.xz,vec2(-0.99529731,0.09686730))+3.59118733),dot(p.xz,vec2(-0.00049950,-0.99999988))+14.30349572),dot(p.xz,vec2(-0.00000000,-1.00000000))+14.30200000),dot(p.xz,vec2(0.00050075,-0.99999987))+14.30350196);
float m3=ramp(p.y,-5.36406485,-5.33106485,0.0,1.0)*ramp(p.y,-4.15688977,-4.12388977,1.0,0.0)*ramp(p.z,10.17638550,10.20038550,0.0,1.0)*ramp(p.z,14.30263956,14.32663956,1.0,0.0);
result=max(result,m3*ramp(d3,0.0,.13,1.0,0.0));
float d4 = min(min(min(min(min(min(min(dot(p.xz,vec2(0.99641489,0.08460126))+2.23789143,dot(p.xz,vec2(0.99634909,0.08537265))+2.22742075),dot(p.xz,vec2(0.99624424,0.08658763))+2.21213893),dot(p.xz,vec2(-0.00000000,1.00000000))+-11.27000000),dot(p.xz,vec2(-0.99629139,0.08604335))+2.21842393),dot(p.xz,vec2(-0.99629772,0.08597008))+2.21938356),dot(p.xz,vec2(-0.99649310,0.08367499))+2.25184620),dot(p.xz,vec2(-0.00000000,-1.00000000))+14.77000000);
float m4=ramp(p.y,9.53372129,9.56672129,0.0,1.0)*ramp(p.y,10.44311013,10.47611013,1.0,0.0)*ramp(p.z,11.24497375,11.26897375,0.0,1.0)*ramp(p.z,14.77120073,14.79520073,1.0,0.0);
result=max(result,m4*ramp(d4,0.0,.13,1.0,0.0));
float d5 = min(min(min(min(min(min(min(dot(p.xz,vec2(-0.00000000,1.00000000))+-15.57000000,dot(p.xz,vec2(-0.99457826,-0.10399076))+4.50341305),dot(p.xz,vec2(-0.99449268,-0.10480602))+4.51678082),dot(p.xz,vec2(-0.99440521,-0.10563279))+4.53212011),dot(p.xz,vec2(-0.00000000,-1.00000000))+19.37000000),dot(p.xz,vec2(0.99444116,-0.10529377))+4.52564323),dot(p.xz,vec2(0.99453552,-0.10439876))+4.51000429),dot(p.xz,vec2(0.99455843,-0.10418030))+4.50630668);
float m5=ramp(p.y,9.63244184,9.66544184,0.0,1.0)*ramp(p.y,10.44311013,10.47611013,1.0,0.0)*ramp(p.z,15.54498634,15.56898634,0.0,1.0)*ramp(p.z,19.37119920,19.39519920,1.0,0.0);
result=max(result,m5*ramp(d5,0.0,.13,1.0,0.0));
float d6 = min(min(min(min(min(min(min(min(dot(p.xz,vec2(-0.00000000,1.00000000))+-22.20600000,dot(p.xz,vec2(-0.97840715,-0.20668683))+8.11195356),dot(p.xz,vec2(-0.97835369,-0.20693973))+8.11776221),dot(p.xz,vec2(-0.97781854,-0.20945380))+8.17800248),dot(p.xz,vec2(-0.00000000,-1.00000000))+25.50600000),dot(p.xz,vec2(0.97795571,-0.20881243))+8.16204143),dot(p.xz,vec2(0.97807859,-0.20823609))+8.14825917),dot(p.xz,vec2(0.97822103,-0.20756594))+8.13255814),dot(p.xz,vec2(0.97858143,-0.20586012))+8.09422291);
float m6=ramp(p.y,1.46399918,1.49699918,0.0,1.0)*ramp(p.y,2.34311048,2.37611048,1.0,0.0)*ramp(p.z,22.18107948,22.20507948,0.0,1.0)*ramp(p.z,25.50729616,25.53129616,1.0,0.0);
result=max(result,m6*ramp(d6,0.0,.13,1.0,0.0));
}
if(sail_role==2) {
float d0 = min(min(min(min(min(min(min(min(min(dot(p.yz,vec2(-0.35451423,0.93505062))+-10.36296168,dot(p.yz,vec2(-0.35456094,0.93503291))+-10.36376947),dot(p.yz,vec2(-0.35465423,0.93499753))+-10.36493120),dot(p.yz,vec2(-0.35496528,0.93487948))+-10.36622440),dot(p.yz,vec2(-0.40681642,-0.91350993))+5.98409907),dot(p.yz,vec2(-0.40613847,-0.91381155))+5.99084698),dot(p.yz,vec2(-0.40579924,-0.91396224))+5.99742023),dot(p.yz,vec2(0.86530151,-0.50125173))+19.06314438),dot(p.yz,vec2(0.86542629,-0.50103627))+19.06260814),dot(p.yz,vec2(0.86567562,-0.50060535))+19.06563119);
float m0=ramp(p.x,-0.03500000,-0.00200000,0.0,1.0)*ramp(p.x,1.15199998,1.18499998,1.0,0.0)*ramp(p.z,3.47500000,3.49900000,0.0,1.0)*ramp(p.z,13.00100000,13.02500000,1.0,0.0);
result=max(result,m0*ramp(d0,0.0,.13,1.0,0.0));
}
return result; }
void fragment() {
    vec3 p=ref_pos;
    vec3 base=source_factor.rgb;
    float rough=source_roughness;
    float metal=source_metallic;
    if(use_atlas) {
        base*=texture(source_atlas,UV).rgb;
        vec3 mr=texture(source_mr,UV).rgb; rough*=mr.g;metal*=mr.b;
    }
    float height=0.0; float bump_scale=0.0;vec3 emission=vec3(0.0);
    if(role==6) {
        base=mix(vec3(.11,.085,.045),vec3(.31,.24,.13),noise2(p*8.0));rough=.32;metal=0.0;emission=vec3(.30,.18,.07)*.12;
    } else if(role==1 || role==2) {
        vec3 hc=hsv(base);hc.y*=.88;hc.z*=.87;base=rgb(hc);
        vec2 t=vec2(role==1?p.x:p.y,p.z)*3.33;
        float weave=texture(linen_ao,t).r;float shade=ramp(weave,.15,.9,.66,1.13);
        base=mix(base,base*shade,.65);
        float fine=noise2(p*40.0);base=mix(base,base*ramp(fine,.15,.85,.70,1.12),.15);
        rough=mix(rough,ramp(texture(linen_rough,t).r,0.0,1.0,.76,.98),.65);
        height=weave;
        float stitch=0.0;
        if(role==1) {
            float seam=ramp(ping(p.x+.35,.88),0.0,.021,1.0,0.0);
            float panel=ramp(noise2(p*vec3(.8,.18,.12)*2.0),.23,.75,.85,1.11);
            base=mix(base,base*panel,.60);
            float broad=ramp(noise2(p*vec3(.32,.22,.45)*2.0),.34,.72,.70,1.08);base=mix(base,base*broad,.48);
            float patch=ramp(p.x,1.03,1.07,0.0,1.0)*ramp(p.x,1.71,1.75,1.0,0.0)*ramp(p.z,11.94,11.98,0.0,1.0)*ramp(p.z,12.63,12.67,1.0,0.0)*ramp(p.y,.85,1.0,0.0,1.0)*ramp(p.y,2.35,2.45,1.0,0.0);
            float inner=ramp(p.x,1.08,1.12,0.0,1.0)*ramp(p.x,1.66,1.70,1.0,0.0)*ramp(p.z,11.99,12.03,0.0,1.0)*ramp(p.z,12.58,12.62,1.0,0.0);
            float edge_patch=max(patch-inner,0.0);
            base=mix(base,base*vec3(.48,.42,.32),patch*.36);base=mix(base,base*vec3(.30,.25,.18),edge_patch*.33);
            base=mix(base,base*vec3(.48,.43,.35),seam*.38);height+=patch*.15+seam*.28;
            stitch=ramp(ping(p.x+.35,.88),0.0,.025,1.0,0.0)*ramp(ping(p.z,.047),.015,.029,1.0,0.0);
        }
        float fade=noise2(p*.29);base=mix(base,base*ramp(fade,.24,.78,.74,1.11),.44);
        base=mix(base,vec3(.81,.76,.66),ramp(fade,.50,.82,0.0,.20)*ramp(p.z,8.0,25.0,.45,1.0));
        float fray=exact_sail_edge(p,role)*ramp(noise2(p*53.0),.36,.74,.12,1.0);
        base=mix(base,vec3(.78,.69,.53),fray*.30);
        base=mix(base,base*vec3(.45,.37,.25),stitch*.26);
        height+=fray*.15+stitch*.03;bump_scale=.008*.30+.003*.35;metal=0.0;
    } else {
        vec3 hc=hsv(base);
        if(role==0 || role==7 || role==8) {
            float cy=ramp(hc.x,.26,.37,0.0,1.0)*ramp(hc.x,.62,.70,1.0,0.0);
            float rd=max(ramp(hc.x,.013,.040,1.0,0.0),ramp(hc.x,.91,.96,0.0,1.0));
            hc.y*=.85-max(cy*.49,rd*.30);hc.z*=.86; 
        } else {hc.y*=.88;hc.z*=.80;}
        base=rgb(hc);
        vec2 t=vec2(role==4?p.x:p.z,p.y)*vec2(1.45,.20);
        float wm=(role==0||role==7||role==8)?ramp(p.z,8.2,10.3,.76,0.0):.75;
        float grain=texture(wood_disp,t).r;
        float shade=ramp(lum(texture(wood_diffuse,t).rgb),.015,.25,.49,1.18);
        if(role==5){grain=noise2(p*vec3(14.0,14.0,.5)*4.0);shade=ramp(grain,.25,.75,.5,1.15);}
        base=mix(base,base*shade,wm);
        if(role==0 || role==7 || role==8) {
            float st=ramp(noise2(p*vec3(1.75,1.3,.22)*2.8),.48,.84,0.0,.52)*wm;
            base=mix(base,base*vec3(.28,.24,.20),st*.75);
            float sc=ramp(noise2(p*vec3(2.6,.8,3.3)*3.2),.53,.76,0.0,.28)*wm;
            base=mix(base,vec3(.58,.47,.34),sc*.65);
            float wet=ramp(p.z,2.30,3.65,.40,0.0);
            base=mix(base,base*vec3(.40,.38,.31),wet);
            float salt=ramp(p.z,2.7,3.25,0.0,1.0)*ramp(p.z,3.25,3.85,1.0,0.0)*ramp(noise2(p*vec3(1,1,5)*2.0),.40,.72,0.0,.17);
            base=mix(base,vec3(.40,.38,.32),salt);
            rough=mix(rough,ramp(texture(wood_rough,t).r,0.0,1.0,.62,.97),wm);rough=mix(rough,.49,wet);
            height=(grain+.35*noise2(p*vec3(13.0,1.1,13.0)*5.0))*wm;
            bump_scale=.045*.62*1.14*1.08*.55;
        } else {
            float wear=ramp(noise2(p*vec3(3,.7,3)*2.0),.48,.81,0.0,.25);
            base=mix(base,vec3(.52,.42,.30),wear);rough=mix(rough,.77,.65);height=grain;
            bump_scale=.035*.55*1.14*1.08*.55;
            if(role==3) {
                float join=ramp(ping(p.y+p.z*.81+abs(p.x)*.13,1.45),0.0,.023,1.0,0.0);
                base=mix(base,base*vec3(.26,.18,.11),join*.30);height-=join*.15;
            }
        }
    }
    ALBEDO=clamp(base,vec3(0.0),vec3(1.0));ROUGHNESS=clamp(rough,.05,1.0);METALLIC=clamp(metal,0.0,1.0);EMISSION=emission;SPECULAR=.5;
    // Derivative height perturbation in view-space. No vertex displacement.
    vec3 dp1=dFdx(VERTEX),dp2=dFdy(VERTEX);
    vec3 nn=normalize(NORMAL);
    // Three original glTF mizzen meshes lack authored NORMAL; on the two selected material roles,
    // derive a finite surface normal from screen-space geometric derivatives instead of inventing geometry.
    if((role==2 || role==5) && !use_atlas) {
        vec3 geo=cross(dp1,dp2); if(length(geo)>0.0000001) { nn=normalize(geo); if(dot(nn,VIEW)<0.0) nn=-nn; }
    }
    vec3 r1=cross(dp2,nn),r2=cross(nn,dp1); NORMAL=nn;
    float det=dot(dp1,r1);
    if(abs(det)>0.0000001) {
        vec3 grad=sign(det)*(dFdx(height)*r1+dFdy(height)*r2);
        NORMAL=normalize(abs(det)*nn-bump_scale*grad);
    }
}
