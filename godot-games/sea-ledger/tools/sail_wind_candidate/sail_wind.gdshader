shader_type spatial;
render_mode cull_disabled;
uniform vec4 cloth_color : source_color = vec4(0.79,0.72,0.55,1.0);
uniform float condition : hint_range(0.0,1.0) = 0.0;
uniform float wind_strength : hint_range(0.0,1.0) = 0.0;
uniform vec2 wind_direction = vec2(0.8,0.6);
uniform float phase_time = 0.0;
uniform bool reduced_motion = false;
uniform float surface_finish : hint_range(0.0,1.0) = 0.0;
// Optional optical finish only. No edge distance channel in the reviewed COLOR_0 contract.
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
 // Remain byte-for-byte on the prior shader equations when disabled.
 if(surface_finish>0.0){
  float finish=clamp(surface_finish,0.0,1.0);
  float aged=finish*clamp(condition,0.0,1.0);
  // Stable rest-space cloth coordinates: irregular exposure, not a temporal color pulse.
  float broad=noise21(uv*vec2(0.21,0.46)+vec2(panel_seed*19.0,7.0));
  float mottled=noise21(uv*vec2(1.15,0.78)+vec2(11.0,panel_seed*23.0));
  float exposure=smoothstep(0.25,0.82,broad*0.72+mottled*0.28);
  vec3 sun_bleached=mix(ALBEDO,vec3(0.82,0.78,0.67),0.32);
  ALBEDO=mix(ALBEDO,sun_bleached,aged*(0.20+0.42*exposure));
  // Warp/weft yarn contrast attenuated by screen-space footprint. Avoid moire at distance.
  vec2 yarn_uv=uv*vec2(39.0,42.0);
  vec2 footprint=fwidth(yarn_uv);
  float yarn_lod=1.0-smoothstep(0.20,0.75,max(footprint.x,footprint.y));
  float yarn=sin(yarn_uv.x*6.2831853)*sin(yarn_uv.y*6.2831853);
  float fibres=noise21(uv*vec2(8.0,12.0)+vec2(6.0,panel_seed*13.0))-0.5;
  ALBEDO*=1.0+finish*(0.027*yarn*yarn_lod+0.032*fibres);
  ROUGHNESS=clamp(ROUGHNESS+finish*(0.014+0.018*exposure+0.013*abs(fibres)),0.0,1.0);
  // Optical worn seam stitching, NOT hull/rig anchors and NOT actual torn edges.
  float stitch_phase=abs(fract(uv.y*7.5)-0.5);
  float stitch_window=1.0-smoothstep(0.20,0.42,stitch_phase);
  float seam_distance=abs(fract(uv.x*0.4)-0.5);
  float sew_pair=1.0-smoothstep(0.007,0.023,abs(seam_distance-0.07));
  float abrasion=smoothstep(0.38,0.77,noise21(uv*vec2(2.0,3.2)+vec2(9.0,5.0)));
  ALBEDO*=1.0+finish*sew_pair*stitch_window*0.044+aged*seam*abrasion*0.045;
 }
}
