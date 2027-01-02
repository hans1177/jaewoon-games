shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never, fog_disabled;

// Actual camera depth with bounded, deterministic local rain/mist trajectories.
// No full-screen postprocess, no per-particle nodes or CPU transform updates.
uniform vec4 tint : source_color = vec4(1.0);
uniform float opacity = .5;
uniform float lifetime = .8;
uniform float speed = 1.0;
uniform vec2 dims = vec2(.04, .75);
uniform vec2 depth_range = vec2(4.0, 32.0);
uniform vec2 direction = vec2(.18, -1.0);
uniform vec2 fade = vec2(.15, .18);
uniform vec2 frustum = vec2(1.02,.54);
uniform bool veil = false;
uniform bool mist = false;
uniform bool drifting = false;
uniform bool reduced = false;
varying float particle_alpha;
varying float seed_value;
void vertex(){
    vec4 seed = INSTANCE_CUSTOM;
    float age = reduced ? .45 : fract(TIME * speed / lifetime + seed.w);
    float d = mix(depth_range.x,depth_range.y,seed.z);
    vec2 pos = fract(seed.xy + direction * age * (drifting ? .42 : 1.5))*2.0-1.0;
    float edge = smoothstep(0.0,.11,1.0-abs(pos.x))*smoothstep(0.0,.11,1.0-abs(pos.y));
    particle_alpha = smoothstep(0.0,fade.x,age)*(1.0-smoothstep(1.0-fade.y,1.0,age))*edge;
    particle_alpha *= mix(.7,1.0,seed.z);
    if(reduced){particle_alpha *= .50;}
    if(mist && drifting){pos.y = pos.y*.54-.14;}
    seed_value = seed.w;
    vec2 q = VERTEX.xy * dims * mix(.73,1.25,seed.w);
    if(!veil){
        vec2 along=normalize(direction);
        q = vec2(along.y,-along.x)*q.x + along*q.y;
    }
    VERTEX = vec3(pos*frustum*d*1.08 + q,-d);
}
void fragment(){
    float a;
    if(mist){
        vec2 p = UV*2.0-1.0;
        float n = sin(p.x*12.0 + p.y*7.0 + seed_value*29.0)*.12 + sin(p.x*23.0-p.y*11.0+seed_value*34.0)*.08;
        a=(1.0-smoothstep(.2,1.0,abs(p.x)))*(1.0-smoothstep(.1,1.0,abs(p.y+n)));
        a*=.73 + .27*sin(p.x*8.0+seed_value*16.0);
    }else{
        float edge=1.0-abs(UV.x*2.0-1.0);
        a=smoothstep(.02,.68,edge)*smoothstep(0.0,.22,UV.y)*(1.0-smoothstep(.68,1.0,UV.y));
    }
    ALBEDO=tint.rgb; ALPHA=a*particle_alpha*opacity;
}
