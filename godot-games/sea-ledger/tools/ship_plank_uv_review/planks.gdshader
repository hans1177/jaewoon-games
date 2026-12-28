shader_type spatial;
render_mode cull_disabled;
uniform vec4 tone : source_color = vec4(1.);
uniform sampler2D grain : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D relief : hint_normal, repeat_enable, filter_linear_mipmap;
varying float local_height;
void vertex(){local_height=VERTEX.y;}
void fragment(){
 float f=texture(grain,UV).r;
 float width=abs(fract(UV.y+.5)-.5);
 float edge=1.-smoothstep(.015,.13,width);
 float wet=1.-smoothstep(-2.2,.6,local_height);
 vec3 c=mix(tone.rgb,vec3(dot(tone.rgb,vec3(.333))),.18)*mix(.36,.78,f);
 c*=mix(1.,.79,edge)*mix(1.,.65,wet);
 ALBEDO=c;
 ROUGHNESS=clamp(.89-.1*wet+.07*(.5-f),.69,.98);
 NORMAL_MAP=texture(relief,UV).rgb;
 NORMAL_MAP_DEPTH=.22;
}
