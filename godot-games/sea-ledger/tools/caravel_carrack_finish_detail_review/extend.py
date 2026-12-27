from pathlib import Path
import hashlib
for name,src,bound,edge,plank in [
 ('caravel','weathered_v3.gdshader','boundary','optical_edge_mode','surface_role == 1'),
 ('carrack','weathered_final.gdshader','cloth_boundary','sail_edge_mode != 0','surface_role == 1 || surface_role == 9')]:
 p=Path(name)/src; old=p.read_text(); assert old.count('void vertex()')==1 and old.count('void fragment()')==1
 assert old.count('uniform float worn = 0.0;')==1
 s=old.replace('uniform float worn = 0.0;', 'uniform float finish_detail = 0.0; // Optional 0..1, default preserves previous review.\nuniform float worn = 0.0;',1)
 # Branch inserted after previous edge tint. All previous formulas untouched.
 block=f'''\t// Supplemental weathering only on source-pinned timber and cloth roles.
\t// Existing licensed photo maps supply physical grain; no new raster or artificial dirt overlay.
\tfloat finish_amount = clamp(finish_detail,0.0,1.0);
\tfloat timber_finish = 0.0;
\tfloat linen_finish = 0.0;
\tif (finish_amount > 0.0) {{
\t\tif ({plank}) {{
\t\t\ttimber_finish=finish_amount*clamp(W,0.0,1.0);
\t\t\t// Long grain from existing photo strip, contrast bounded in daylight.
\t\t\tfloat grain_detail=clamp(dot(texture(wood,wuv+vec2(.071,.0012)).rgb,vec3(.30,.59,.11))*2.0-0.62,-.30,.30);
\t\t\tfloat grain_visibility=1.0-smoothstep(.12,.65,length(fwidth(wuv)));
\t\t\twd*=1.0+timber_finish*grain_detail*grain_visibility*.24;
\t\t\t// Soft sun-bleached abrasion on rubbed plank edge; breaks coherently along grain.
\t\t\tfloat scuffed=smoothstep(.48,.82,n1(vec2(q.x*.73,row*.43)+vec2(19.0,11.0)));
\t\t\tfloat rub=edge_wear*scuffed*(1.0-wet*.65);
\t\t\twd=mix(wd,wd*vec3(1.15,1.12,1.07),timber_finish*rub*.50);
\t\t\t// Sparse light salt streaks only where lower boat is damp, no black stripe.
\t\t\tfloat salt=smoothstep(.60,.86,n1(vec2(lp.x*1.8,lp.y*.18)));
\t\t\tfloat residue=wet*(1.0-wet*.58)*salt;
\t\t\twd=mix(wd,wd*vec3(1.16,1.14,1.08),timber_finish*residue*.35);
\t\t}}
\t\tif (surface_role == 2 && ({edge})) {{
\t\t\tlinen_finish=finish_amount*clamp(age,0.0,1.0);
\t\t\tfloat yarn_visibility=1.0-smoothstep(.2,1.5,length(fwidth(sq*12.0)));
\t\t\tfloat warp=sin(sq.x*75.3982237);
\t\t\tfloat weft=sin(sq.y*81.681409);
\t\t\tfloat weave=warp*weft*yarn_visibility;
\t\t\tsc*=1.0+linen_finish*weave*.035; // optical yarn only, no opacity/geometry changes.
\t\t\tfloat worn_edge=clamp({bound},0.0,1.0);
\t\t\tfloat edge_irregular=smoothstep(.22,.81,n1(sq*2.5+vec2(7.0,3.0)));
\t\t\tsc=mix(sc,sc*vec3(1.09,1.075,1.045),linen_finish*worn_edge*edge_irregular*.38);
\t\t\tsc=mix(sc,sc*vec3(.91,.90,.875),linen_finish*worn_edge*(1.0-edge_irregular)*.32);
\t\t\t// Gentle panel fading differs between square and lateen using exact earlier source projection.
\t\t\tsc=mix(sc,sc*vec3(1.11,1.08,1.045),linen_finish*fade*.44);
\t\t}}
\t}}
'''
 anchor='\t// Distinct coarse hemp, tarred timber, and small fittings.'
 assert s.count(anchor)==1
 s=s.replace(anchor,block+anchor,1)
 rough='\tSPECULAR = mix(0.35, 0.15, fabric);'
 assert s.count(rough)==1
 extra='''\tif (finish_amount > 0.0) {
\t\t// Preserve role-specific gloss; only the source-pinned wood/linen is roughened.
\t\tROUGHNESS=clamp(ROUGHNESS+timber_finish*(.045+.018*scuffed_roughness_placeholder),0.0,1.0);
\t\tROUGHNESS=clamp(ROUGHNESS+linen_finish*.025,0.0,1.0);
\t}
'''.replace('scuffed_roughness_placeholder','edge_wear*(1.0-wet)')
 s=s.replace(rough,extra+rough,1)
 assert s.replace('uniform float finish_detail = 0.0; // Optional 0..1, default preserves previous review.\n','',1).replace(block,'',1).replace(extra,'',1)==old
 assert s[s.index('void vertex()'):s.index('float cloth_')]==old[old.index('void vertex()'):old.index('float cloth_')]
 out=Path(name)/'finish_candidate.gdshader';out.write_text(s)
 print(name,hashlib.sha256(old.encode()).hexdigest(),hashlib.sha256(s.encode()).hexdigest())
