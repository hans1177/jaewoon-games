import bpy, math
from mathutils import Vector
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
def mat(n,c,r=.73):
 m=bpy.data.materials.new(n);m.diffuse_color=(*c,1);m.use_nodes=True;p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*c,1);p.inputs['Roughness'].default_value=r;return m
fur=mat('Moonlit russet',(.40,.105,.038)); cream=mat('Warm ivory',(.75,.57,.34)); dark=mat('Charcoal ears and paws',(.065,.032,.028)); eye=mat('Amber irises',(.9,.36,.045),.33); tip=mat('Silvered tail tips',(.73,.70,.61))
def ell(n,p,s,m,seg=14,rings=8):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,location=p)
 o=bpy.context.object;o.name=n;o.scale=s;o.data.materials.append(m)
 for a in o.data.polygons:a.use_smooth=True
 return o
def capsule(n,a,b,rx,ry,m):
 a,b=Vector(a),Vector(b);o=ell(n,(a+b)/2,(rx,ry,(b-a).length/2+min(rx,ry)*.55),m,12,8);o.rotation_euler=(b-a).to_track_quat('Z','Y').to_euler();return o
def taper(n,a,b,r1,r2,m):
 a,b=Vector(a),Vector(b); d=b-a
 bpy.ops.mesh.primitive_cone_add(vertices=10,radius1=r1,radius2=r2,depth=d.length,location=(a+b)/2)
 o=bpy.context.object;o.name=n;o.rotation_euler=d.to_track_quat('Z','Y').to_euler();o.data.materials.append(m);return o
ell('Torso',(0,0,1.05),(.48,.88,.45),fur);ell('Rump',(0,.58,1.05),(.46,.48,.44),fur)
capsule('Neck',(0,-.46,1.10),(0,-.94,1.67),.34,.35,fur)
capsule('Ivory throat',(0,-.60,1.04),(0,-1.10,1.54),.24,.27,cream)
ell('Fox skull',(0,-1.03,1.75),(.33,.46,.29),fur)
ell('Tapered ivory snout',(0,-1.41,1.61),(.19,.32,.13),cream)
ell('Nose',(0,-1.67,1.66),(.093,.081,.067),dark)
for side in (-1,1):
 taper('Tall pointed ear',(side*.22,-1.01,1.90),(side*.35,-.92,2.46),.145,.009,dark)
 taper('Ivory inner ear',(side*.23,-1.087,1.97),(side*.34,-.985,2.38),.091,.005,cream)
 ell('Eye',(side*.286,-1.28,1.78),(.074,.069,.045),eye,10,6)
 ell('Pupil',(side*.325,-1.309,1.785),(.043,.034,.024),dark,10,6)
 for fore in (True,False):
  y=-.54 if fore else .58
  knee=(side*.34,y+(.04 if fore else -.13),.60)
  ankle=(side*.35,y+(.005 if fore else .12),.23)
  capsule('Upper leg',(side*.33,y,.99),knee,.15 if fore else .18,.18,fur)
  capsule('Sable lower leg',knee,ankle,.088,.099,dark)
  ell('Paw',(side*.35,ankle[1]-.06,.16),(.108,.16,.095),dark,10,6)
# Nine independent, continuous tapered curves. Root placement is compact; tips spread into a readable fan.
for i in range(9):
 x=(i-4)*.51; z=1.68+(.95 if i%2==0 else .43)-.13*abs(i-4); y=2.54+.24*(i%3)
 pts=[(x*.12,.91,1.15),(x*.24,1.20,1.36),(x*.62,1.68,1.54+.09*(i%2)),(x*.88,y-.38,z-.20),(x,y,z),(x*1.03,y+.19,z+.15)]
 curve=bpy.data.curves.new(f'Tail {i+1:02d}','CURVE');curve.dimensions='3D';curve.resolution_u=5;curve.bevel_depth=.19;curve.bevel_resolution=1;curve.use_fill_caps=True
 spl=curve.splines.new('BEZIER');spl.bezier_points.add(len(pts)-1)
 for k,(bp,p) in enumerate(zip(spl.bezier_points,pts)):
  bp.co=p;bp.handle_left_type=bp.handle_right_type='AUTO';bp.radius=[.65,1,1.12,1,0.68,.04][k]
 o=bpy.data.objects.new(f'Tail {i+1:02d}',curve);bpy.context.collection.objects.link(o);curve.materials.append(fur if i%2 else tip)
 bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o;bpy.ops.object.convert(target='MESH')
bpy.ops.object.select_all(action='SELECT')
bpy.ops.export_scene.gltf(filepath='/tmp/gumiho.glb',export_format='GLB',use_selection=True)
bpy.ops.wm.save_as_mainfile(filepath='/tmp/gumiho.blend')
