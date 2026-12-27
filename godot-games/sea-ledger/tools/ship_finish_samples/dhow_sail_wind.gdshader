shader_type spatial;
render_mode cull_disabled;
uniform vec4 source_tint : source_color;
uniform float source_roughness = 0.88;
uniform float source_metallic = 0.0;
uniform float source_specular = 0.5;
uniform sampler2D cloth_map : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cloth_normal : hint_normal, repeat_enable, filter_linear_mipmap;
uniform float wear_amount : hint_range(0.0,1.0) = 0.8;
uniform float wind_strength : hint_range(0.0,1.0) = 0.0;
uniform vec2 wind_direction = vec2(0.8,0.6);
uniform float phase_time = 0.0;
uniform bool reduced_motion = false;
varying vec3 rest_pos;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise21(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.0-2.0*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),f.x),f.y);}
float segdist(vec2 p,vec2 a,vec2 b){vec2 d=b-a;return length(p-a-d*clamp(dot(p-a,d)/dot(d,d),0.0,1.0));}
// Motion function reproduced from the reviewed #22302 COLOR_0 contract.
void vertex(){
    rest_pos=VERTEX;
    float anchor_weight=COLOR.r;
    vec2 n=normalize(COLOR.gb*2.0-1.0);
    float p=COLOR.a*6.2831853;
    float alignment=dot(n,normalize(wind_direction+vec2(0.00001,0)));
    float g=0.68+0.22*sin(phase_time*0.87+p)+0.1*sin(phase_time*1.63+p*1.7);
    float ripple=0.72*sin(phase_time*2.2+p+VERTEX.y*0.6)+0.28*sin(phase_time*3.85+p+dot(VERTEX.xz,n)*0.8);
    float amount=(reduced_motion?0.0:wind_strength)*anchor_weight*alignment*g*(0.52+0.48*ripple);
    VERTEX.xz += n*amount*0.92;
}
void fragment(){
    // Exact planar xy outline of each decoded lateen sail, not generic height classification.
    vec2 a,b,c;float seed;
    if(rest_pos.x<0.0){a=vec2(-18.4,16.915);b=vec2(-2.8,5.815);c=vec2(-4.0,22.909);seed=4.0;}
    else{a=vec2(18.8,21.535);b=vec2(3.2,7.135);c=vec2(4.4,29.311);seed=8.0;}
    // Warp parallel to actual yard edge a--c. Weft normal in sail plane.
    vec2 along=normalize(c-a);vec2 crosswise=vec2(-along.y,along.x);
    vec2 p=rest_pos.xy-a;
    vec2 q=vec2(dot(p,along),dot(p,crosswise));
    float dist=min(segdist(rest_pos.xy,a,b),min(segdist(rest_pos.xy,b,c),segdist(rest_pos.xy,c,a)));
    float hem=1.0-smoothstep(0.05,0.16,dist);
    float hemstitch=(1.0-smoothstep(0.018,0.040,abs(dist-0.15)));
    // Sewn panels run along the yard, with fixed physical width. Derivative AA.
    float seamcoord=q.y/1.22;
    float seamdist=abs(fract(seamcoord+0.31)-0.5)*1.22;
    float fw=max(fwidth(q.y),0.001);
    float seam=1.0-smoothstep(0.018,0.052+fw,seamdist);
    float double_stitch=1.0-smoothstep(0.012,0.034+fw,abs(seamdist-0.105));
    seam*=clamp(1.0-fw*1.8,0.0,1.0);
    double_stitch*=clamp(1.0-fw*2.2,0.0,1.0);
    float stitch=(0.35+0.65*smoothstep(0.22,0.48,fract(q.x/0.18)))*double_stitch;
    float panel_id=floor(seamcoord+0.31);
    vec2 tuv=q*0.19+vec2(seed*0.37,seed*0.59);
    vec3 cloth=texture(cloth_map,tuv).rgb;
    float cloth_mean=OUTPUT_IS_SRGB?0.7272:0.4891;
    vec3 tex=clamp(cloth/cloth_mean,vec3(0.60),vec3(1.40));
    float fade=noise21(q*0.17+seed)*0.72+noise21(q*0.59+seed*2.0)*0.28;
    float worn=wear_amount*(0.25+0.75*smoothstep(0.39,0.78,fade));
    float panel=0.94+0.09*hash21(vec2(panel_id,seed));
    float edgewear=wear_amount*hem*(0.45+0.55*noise21(q*2.7));
    // Unbleached flax/canvas finish: retain source warm family but remove
    // toy-like shine and allow actual weave/fiber shading to survive strong light.
    vec3 color=source_tint.rgb*mix(vec3(1.0),tex,0.87)*panel*0.88;
    float neutral=dot(color,vec3(0.2126,0.7152,0.0722));
    color=mix(color,mix(color,vec3(neutral),0.31)*1.045,worn*0.72);
    float use_mark=noise21(q*vec2(0.13,0.77)+seed*3.0);
    color*=1.0-wear_amount*0.11*smoothstep(0.43,0.76,use_mark);
    color*=1.0-0.092*seam-0.046*stitch-0.09*hemstitch-0.18*edgewear;
    ALBEDO=color;
    NORMAL=FRONT_FACING?NORMAL:-NORMAL;
    vec3 nt=texture(cloth_normal,tuv).xyz*2.0-1.0;
    // Reconstruct directions from actual source plane and transformed normal.
    vec3 u=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(along,0.0,0.0)).xyz);
    vec3 t=normalize(u-NORMAL*dot(u,NORMAL));
    vec3 bitan=normalize(cross(NORMAL,t));
    vec3 v=normalize((VIEW_MATRIX*MODEL_MATRIX*vec4(crosswise,0.0,0.0)).xyz);
    bitan*=dot(bitan,v)<0.0?-1.0:1.0;
    NORMAL=normalize(NORMAL+t*nt.x*0.52+bitan*(nt.y*0.52+sign(fract(seamcoord+0.31)-0.5)*seam*0.095));
    ROUGHNESS=clamp(source_roughness+wear_amount*(0.066*fade+0.035*hem),0.0,1.0);
    METALLIC=source_metallic;
    SPECULAR=source_specular*0.48;
    BACKLIGHT=vec3(0.025,0.020,0.013);
}
