"""Original decorative carved lion review. Source motif from project original, mesh sculpted from original anatomy forms.
Purely cosmetic, no runtime or ship geometry modification. +X forward, Blender Z up, source frame anchor offset.
"""
import bpy, math, pathlib, random, bmesh
from mathutils import Vector
P=pathlib.Path(__file__).resolve().parent
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
random.seed(1517)
# All positions in source-compatible raw x/y/z; Blender Z becomes glTF Y.
O=Vector((17.3,0,1.58))
def material(name,texture=None,col=(.2,.1,.04,1),rough=.75,metal=0.0):
 m=bpy.data.materials.new(name);m.use_nodes=True;b=m.node_tree.nodes.get('Principled BSDF')
 b.inputs['Roughness'].default_value=rough;b.inputs['Metallic'].default_value=metal;b.inputs['Base Color'].default_value=col
 if texture:
  t=m.node_tree.nodes.new('ShaderNodeTexImage');t.image=bpy.data.images.load(str(P/texture),check_existing=True);t.image.pack()
  m.node_tree.links.new(t.outputs['Color'],b.inputs['Base Color'])
 return m
wood=material('aged fine-grain carved timber','carved_aged.png',rough=.77)
gold=material('restrained worn gilding','worn_gold.png',rough=.66,metal=.10)
dark=material('dark timber mount','mount_dark.png',rough=.85)
groove=material('recess shadow in aged wood',col=(.052,.029,.014,1),rough=.9)
objects=[]
def ell(name,c,s,mat,rot=(0,0,0),seg=24,rings=16):
 bpy.ops.mesh.primitive_uv_sphere_add(segments=seg,ring_count=rings,location=O+Vector(c))
 o=bpy.context.object;o.name=name;o.scale=s;o.rotation_euler=rot
 bpy.ops.object.transform_apply(location=False,rotation=True,scale=True)
 if mat:o.data.materials.append(mat)
 return o
def tube(name,pts,rads,mat,sides=9):
 # continuous swept carved taper with both ends capped; actual facets, not overlapping balls.
 vs=[];fs=[]
 for i,(p,r) in enumerate(zip(pts,rads)):
  q=Vector(p); tangent=Vector(pts[min(i+1,len(pts)-1)])-Vector(pts[max(i-1,0)]);tangent.normalize()
  a=tangent.cross(Vector((0,1,0)))
  if a.length<1e-5:a=tangent.cross(Vector((0,0,1)))
  a.normalize(); b=tangent.cross(a).normalized()
  for k in range(sides):
   phi=math.tau*k/sides;vs.append(O+q+r*(math.cos(phi)*a+math.sin(phi)*b))
 for i in range(len(pts)-1):
  for k in range(sides):fs.append((i*sides+k,i*sides+(k+1)%sides,(i+1)*sides+(k+1)%sides,(i+1)*sides+k))
 fs.append(tuple(range(sides-1,-1,-1)));fs.append(tuple(range((len(pts)-1)*sides,len(pts)*sides)))
 mesh=bpy.data.meshes.new(name);mesh.from_pydata(vs,[],fs);mesh.update()
 ob=bpy.data.objects.new(name,mesh);bpy.context.collection.objects.link(ob)
 if mat: ob.data.materials.append(mat)
 return ob
def join(obs,name):
 bpy.ops.object.select_all(action='DESELECT')
 for o in obs:o.select_set(True)
 bpy.context.view_layer.objects.active=obs[0];bpy.ops.object.join();o=bpy.context.object;o.name=name;return o
def finish(o,ratio=None):
 bpy.context.view_layer.objects.active=o
 if ratio is not None:
  m=o.modifiers.new('review mesh reduction','DECIMATE');m.ratio=ratio;bpy.ops.object.modifier_apply(modifier=m.name)
 # actual UV each surface longitudinal projection with world-verified source grain, enough curvature
 mesh=o.data
 if not mesh.uv_layers:mesh.uv_layers.new(name='Wood grain')
 uv=mesh.uv_layers.active.data
 for poly in mesh.polygons:
  poly.use_smooth=True
  for li in poly.loop_indices:
   co=o.matrix_world @ mesh.vertices[mesh.loops[li].vertex_index].co - O
   uv[li].uv=(co.x*.35+co.z*.16,co.z*.5+co.y*.19)
 return o
# Skull, muscular jaw, cheek pads, snout merged using low-res voxel sculpt: closed form with true volume.
s=[ell('skull',(2.78,0,3.13),(.94,.72,.88),None),
ell('forehead',(3.22,0,3.58),(.72,.64,.55),None,rot=(0,-.22,0)),
ell('snout bridge',(3.59,0,3.17),(.83,.43,.40),None,rot=(0,.12,0)),
ell('lower jaw',(3.45,0,2.70),(.83,.48,.34),None),
ell('chin',(3.84,0,2.70),(.47,.44,.30),None)]
for sign in [-1,1]:
 s.extend([ell('zygomatic cheek',(3.18,sign*.49,3.04),(.60,.33,.48),None),ell('muzzle pad',(3.91,sign*.24,2.99),(.47,.34,.28),None),ell('ear',(2.56,sign*.59,3.83),(.30,.18,.32),None,rot=(sign*.37,0,0),seg=20,rings=14)])
body=join(s,'lion sculpted skull and muzzle');bpy.context.view_layer.objects.active=body
body.data.remesh_voxel_size=.055;bpy.ops.object.voxel_remesh()
m=body.modifiers.new('subtle carved smoothing','SMOOTH');m.factor=.45;m.iterations=4;bpy.ops.object.modifier_apply(modifier=m.name)
body.data.materials.clear();body.data.materials.append(wood);finish(body,.32)
# Dark carved eyes with no round white/sphere look. Narrow lens, inset at natural upper cheek, lid ridges.
facials=[]
for sign in [-1,1]:
 facials.append(ell('dark recessed narrow eye',(3.43,sign*.638,3.39),(.20,.027,.072),groove,rot=(0,-.15,sign*-.18),seg=16,rings=8))
 facials.append(tube('raised brow carving',[(3.21,sign*.57,3.47),(3.43,sign*.654,3.49),(3.64,sign*.53,3.43)],[.055,.072,.025],gold,8))
 facials.append(tube('mouth incised shadow',[(3.32,sign*.42,2.75),(3.60,sign*.465,2.77),(3.88,sign*.385,2.80),(4.16,sign*.23,2.88)],[.023,.033,.027,.012],groove,7))
 facials.append(tube('muzzle fold',[(3.56,sign*.53,3.05),(3.75,sign*.53,3.01),(3.92,sign*.45,2.92)],[.037,.028,.012],gold,7))
 # Ear hollow relief
 facials.append(ell('ear recess',(2.63,sign*.737,3.88),(.16,.021,.19),groove,seg=14,rings=8))
# broad angular nose, not black plastic; dark old timber
facials.append(ell('broad leonine carved nose',(4.22,0,3.12),(.20,.31,.14),groove,seg=20,rings=8))
for o in facials:finish(o)
# Mane base and overlapping pointed sculpted locks, sweep backward; layered carved wave structure.
mane=ell('mane timber volume',(2.08,0,3.13),(.91,.92,1.17),wood,seg=32,rings=20);finish(mane)
locks=[]
for ring in range(2):
 for i in range(14):
  ang=math.tau*(i+.5*ring)/14
  yy=math.cos(ang);zz=math.sin(ang)
  start=(2.55-ring*.40,yy*(.66+ring*.14),3.11+zz*(.72+ring*.15))
  mid=(2.10-ring*.42,yy*(.96+ring*.10),3.11+zz*(1.02+ring*.13))
  end=(1.20-ring*.23,yy*(.49+ring*.21),3.11+zz*(.60+ring*.17)-.22)
  bend=((mid[0]+end[0])*.5,mid[1]*.93+.04*math.sin(ang*3),mid[2]*.98+.05)
  locks.append(tube('overlapping tapered mane lock',[start,mid,bend,end],[.09,.205 if ring==0 else .18,.14,.012],gold if i%4==0 and ring==0 else wood,sides=9))
for o in locks:finish(o)
# actual dark support contoured from upper stem toward ornament; tapered, not free-standing beam.
support= tube('dark carved stem saddle',[(.00,0,.18),(.30,0,.82),(.64,0,1.44),(1.10,0,1.96),(1.74,0,2.28),(2.16,0,2.60)],[.30,.36,.42,.39,.32,.28],dark,14)
finish(support)
for sign in [-1,1]:
 relief=tube('saddle edge carved relief',[(.22,sign*.20,.75),(.68,sign*.34,1.42),(1.14,sign*.33,1.98),(1.82,sign*.23,2.33)],[.045,.065,.055,.018],gold,9);finish(relief)
# Combine by exact material for 4 draw calls; preserve sculpt geometry and UV.
for ob in list(bpy.context.scene.objects):
 if ob.type=="MESH":
  bm=bmesh.new();bm.from_mesh(ob.data);bmesh.ops.recalc_face_normals(bm,faces=list(bm.faces));bm.to_mesh(ob.data);bm.free()
for mat in [wood,gold,dark,groove]:
 parts=[o for o in bpy.context.scene.objects if o.type=="MESH" and o.data.materials and o.data.materials[0]==mat]
 if parts:join(parts,mat.name)
# Pack source photo maps; save reproducible blend + GLB, no rig/collider.
bpy.ops.wm.save_as_mainfile(filepath=str(P/'lion_carved_candidate.blend'))
bpy.ops.export_scene.gltf(filepath=str(P/'lion_carved_candidate.glb'),export_format='GLB',export_apply=True)
