"""Read only stock decorative hull wood against candidate using actual native source geometry; no functional parts."""
import bpy,json,pathlib,numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
P=pathlib.Path(__file__).resolve().parent
def load(f):
 old=set(bpy.data.objects);bpy.ops.import_scene.gltf(filepath=str(P/f));new=set(bpy.data.objects)-old;return [ob for ob in new if ob.type=='MESH']
bpy.ops.object.select_all(action='SELECT');bpy.ops.object.delete(use_global=False)
stock=load('fixture/assets/caravel.glb')
hull=[o for o in stock if o.name.startswith('caravel_hull_')]
def geo(obs):
 verts=[];faces=[]
 for o in obs:
  o.data.calc_loop_triangles();off=len(verts);verts += [o.matrix_world @v.co for v in o.data.vertices];faces += [tuple(off+i for i in t.vertices) for t in o.data.loop_triangles]
 return verts,faces
vs,fs=geo(hull);tree=BVHTree.FromPolygons(vs,fs,all_triangles=True)
for fn in ['lion_polyhaven_v1_historical_hold.glb','lion_polyhaven_decorative_candidate_v2.glb']:
 obs=load(fn);p,f=geo(obs);other=BVHTree.FromPolygons(p,f,all_triangles=True)
 hits=tree.overlap(other);ids=sorted(set(j for i,j in hits));coords=np.array([tuple(sum([p[k] for k in f[j]],Vector())/3) for j in ids])
 whole=np.array([tuple(q) for q in p]);nearest=np.array([tree.find_nearest(q)[3] for q in p])
 print(fn,'AABB',whole.min(0),whole.max(0),'triangle overlaps',len(ids),'of',len(f),'closest',nearest.min())
 if len(coords):print('intersected_triangle_centers min/max',coords.min(0),coords.max(0))
