shader_type spatial;
render_mode cull_disabled;
uniform vec4 cloth_color : source_color = vec4(0.79,0.72,0.55,1.0);
uniform float condition : hint_range(0.0,1.0) = 0.0;
uniform float wind_strength : hint_range(0.0,1.0) = 0.0;
uniform vec2 wind_direction = vec2(0.8,0.6);
uniform float phase_time = 0.0;
uniform bool reduced_motion = false;
// Existing Poly Haven CC0 cloth photo and normal; exact Carrack review only.
uniform sampler2D linen_albedo : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D linen_normal : hint_normal, repeat_enable, filter_linear_mipmap_anisotropic;
uniform float textile_detail : hint_range(0.0,1.0) = 0.0;
uniform sampler2D edge_atlas : filter_linear, repeat_disable;
uniform int sail_edge_mode=0;
varying vec3 source_pos;
varying float anchor_weight;
varying vec2 cloth_axis;
varying float panel_seed;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float noise21(vec2 p){
 vec2 i=floor(p);vec2 f=fract(p);vec2 u=f*f*(3.0-2.0*f);
 return mix(mix(hash21(i),hash21(i+vec2(1,0)),u.x),mix(hash21(i+vec2(0,1)),hash21(i+vec2(1,1)),u.x),u.y);
}
void vertex(){
 source_pos=VERTEX;anchor_weight=COLOR.r;
 vec2 n=normalize(COLOR.gb*2.0-1.0);
 float p=COLOR.a*6.2831853;
 cloth_axis=vec2(n.y,-n.x);panel_seed=COLOR.a;
 float alignment=dot(n,normalize(wind_direction+vec2(0.00001,0)));
 float g=0.68+0.22*sin(phase_time*0.87+p)+0.1*sin(phase_time*1.63+p*1.7);
 float ripple=0.72*sin(phase_time*2.2+p+VERTEX.y*0.6)+0.28*sin(phase_time*3.85+p+dot(VERTEX.xz,n)*0.8);
 float amount=(reduced_motion?0.0:wind_strength)*anchor_weight*alignment*g*(0.52+0.48*ripple);
 VERTEX.xz += n*amount*0.92;
}
float cloth_edge(vec3 p, int mode, out float sun_height){
 sun_height=0.0;
 if(mode==0)return 0.0;
 int tile=5;
 if(mode==1){
  if(p.x< -5.0){tile=p.y<15.2?0:1;}
  else if(p.x<1.24){tile=p.y<19.3?2:3;}
  else {tile=4;}
 }
 vec4 bounds=vec4(3.71,4.18,20.8,15.28);
 if(tile==0)bounds=vec4(-7.30,7.953,7.30,14.909);
 if(tile==1)bounds=vec4(-5.9434,15.464,5.9434,21.643);
 if(tile==2)bounds=vec4(-6.586,10.032,6.586,18.836);
 if(tile==3)bounds=vec4(-5.3651,19.776,5.3651,27.572);
 if(tile==4)bounds=vec4(1.13,7.12,18.22,29.539);
 vec2 axis=vec2(tile<4?p.z:p.x,p.y);
 vec2 uv=(axis-bounds.xy)/(bounds.zw-bounds.xy);
 sun_height=clamp(uv.y,0.0,1.0);
 uv=clamp(uv,vec2(.001953125),vec2(.998046875));
 vec2 tile_xy=vec2(float(tile%3),float(tile/3));
 return texture(edge_atlas,(uv+tile_xy)/vec2(3.0,2.0)).r;
}
void fragment(){
 vec2 uv=vec2(dot(source_pos.xz,cloth_axis),source_pos.y);
 float weave=0.5*sin(uv.x*105.0)*sin(uv.y*112.0);
 float seam=1.0-smoothstep(0.035,0.09,abs(fract(uv.x*0.4)-0.5));
 float salt=smoothstep(0.54,0.85,noise21(uv*0.28+vec2(12.0,3.0)));
 float stain=smoothstep(0.55,0.85,noise21(uv*0.45+vec2(4.0,8.0)))*(0.7+0.3*noise21(uv*3.1));
 float damp=(1.0-anchor_weight)*0.35;
 float wear=condition*(0.28*stain+0.12*damp);
 float panel_variation=condition*(hash21(vec2(floor(uv.x*0.4),floor(panel_seed*16.0)))-0.5)*0.085;
 vec3 faded=mix(cloth_color.rgb,vec3(0.80,0.75,0.64),condition*0.22+condition*salt*0.14);
 ALBEDO=mix(faded,cloth_color.rgb*vec3(0.59,0.52,0.40),wear)*(1.0+0.035*weave-0.08*seam+panel_variation);
 ROUGHNESS=0.89+condition*0.08;
 METALLIC=0.0;
 if(textile_detail>0.0){
  float width=1.55;
  float seam_coord=fract(uv.x/width+panel_seed*.23)-0.5;
  float dist=abs(seam_coord)*width;
  float aa=max(fwidth(uv.x),.003);
  float folded=1.0-smoothstep(.017,.037+aa,dist);
  float lap_shadow=1.0-smoothstep(.005,.020+aa,abs(seam_coord*width+.018));
  float lap_light=1.0-smoothstep(.005,.020+aa,abs(seam_coord*width-.018));
  float stitch_line=1.0-smoothstep(.005,.013+aa,abs(dist-.043));
  float stitch_phase=abs(fract(uv.y/.12+panel_seed)-.5);
  float stitch=stitch_line*(1.0-smoothstep(.24,.48,stitch_phase));
  float panel_id=floor(uv.x/width+panel_seed*.23);
  float panel_tone=(hash21(vec2(panel_id,panel_seed*23.0))-.5)*.09;
  // Pre-deformation projected coordinates stay material-fixed during wind.
  vec2 tex_uv=uv*.34+vec2(panel_seed*3.0,panel_seed*.7);
  // Relative to the actual photo mip mean, backend-correct (no hardcoded linear/sRGB assumption).
  float photo_mean=max(.05,dot(textureLod(linen_albedo,vec2(.5),8.0).rgb,vec3(.30,.59,.11)));
  float textile=clamp(dot(texture(linen_albedo,tex_uv).rgb,vec3(.30,.59,.11))/photo_mean,.70,1.30);
  float broad=clamp(dot(texture(linen_albedo,uv*.095+vec2(panel_seed,0)).rgb,vec3(.30,.59,.11))/photo_mean,.80,1.20);
  float height=0.0;
  float edge=cloth_edge(source_pos,sail_edge_mode,height);
  float sun=smoothstep(.28,.94,height)*(.65+.35*noise21(uv*.24+vec2(5.0,17.0)));
  // Preserve measured initial material response; remove the old broad stripe only.
  vec3 base=mix(faded,cloth_color.rgb*vec3(.59,.52,.40),wear);
  base*=.97;
  base=mix(base,base*vec3(1.11,1.08,1.035),condition*sun*.65);
  base*=1.0+panel_tone*mix(.7,1.0,condition);
  base*=mix(1.0,textile,.95)*mix(1.0,broad,.45);
  base*=1.0-.095*lap_shadow+.047*lap_light-.035*folded-.10*stitch;
  // Optical wear at existing low-motion zones only, not geometry fray.
  // Exact 386-edge projected atlas, not the low-motion/rig mask. Optical wear only.
  edge*=condition;
  float fibre=noise21(uv*7.0+vec2(11.0,2.0));
  base=mix(base,base*vec3(1.15,1.11,1.06),edge*fibre*.38);
  base=mix(base,base*vec3(.85,.83,.78),edge*(1.0-fibre)*.34);
  ALBEDO=mix(ALBEDO,base,textile_detail);
  // Derivative frame follows deformed geometry, not absent source UV.
  vec3 dx=dFdx(VERTEX),dy=dFdy(VERTEX);
  vec2 du=dFdx(uv),dv=dFdy(uv);
  float det=du.x*dv.y-du.y*dv.x;
  if(abs(det)>.0000001){
   vec3 n=normalize(NORMAL);
   vec3 t=normalize((dx*dv.y-dy*du.y)*sign(det));
   vec3 b=normalize((dy*du.x-dx*dv.x)*sign(det));
   t=normalize(t-n*dot(n,t)+vec3(.00001));
   b=normalize(b-n*dot(n,b)+vec3(.00001));
   vec3 yarn=texture(linen_normal,tex_uv).xyz*2.0-1.0;
   vec3 perturbed=normalize(n+t*(yarn.x*.85+(lap_light-lap_shadow)*.035)+b*yarn.y*.85);
   NORMAL=normalize(mix(NORMAL,perturbed,textile_detail));
  }
  ROUGHNESS=mix(ROUGHNESS,clamp(.91+condition*.05+.04*folded,0.0,1.0),textile_detail);
  SPECULAR=mix(.5,.18,textile_detail);
 }
}
