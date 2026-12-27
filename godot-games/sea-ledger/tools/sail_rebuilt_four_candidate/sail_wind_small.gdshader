shader_type spatial;
render_mode cull_disabled;
uniform vec4 cloth_color : source_color = vec4(0.79,0.72,0.55,1.0);
uniform float condition : hint_range(0.0,1.0) = 0.0;
uniform float wind_strength : hint_range(0.0,1.0) = 0.0;
uniform vec2 wind_direction = vec2(0.8,0.6);
uniform float phase_time = 0.0;
uniform float amplitude_scale = 0.2;
uniform float textile_scale = 3.0;
uniform bool reduced_motion = false;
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
 VERTEX.xz += n*amount*0.92*amplitude_scale;
}
void fragment(){
 vec2 uv=vec2(dot(source_pos.xz,cloth_axis),source_pos.y)*textile_scale;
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
}

