"""One protected hair-only Loop subdivision level. No face modifications."""
import bpy,json,math,hashlib
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
import numpy as np
from collections import defaultdict,Counter
P=Path(__file__).parent;ROOT=P.parent;src=ROOT/'stylized_variant_review.glb';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
assert sha(src)=='e446a9907ecf106251ebd8fb46513cdcd889dbb3c65393ba81a192aa53f34631'
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(src))
names=['SuperHero_Male','Eyes','Eyebrows'];others=[bpy.data.objects[n] for n in names];old=bpy.data.objects['Hair_SimpleParted']
def arrays(o):
 m=o.data;m.calc_loop_triangles();return np.array([list(o.matrix_world@v.co) for v in m.vertices]),np.array([list(t.vertices) for t in m.loop_triangles])
def uv(o):return [[[[float(q) for q in layer.data[i].uv] for i in t.loops] for t in o.data.loop_triangles] for layer in o.data.uv_layers]
before={o.name:(arrays(o),uv(o)) for o in others};v,f=arrays(old);m=old.data
layers=uv(old);layer_names=[z.name for z in m.uv_layers];mat=m.materials[0]
_,first,inv=np.unique(np.round(v,7),axis=0,return_index=True,return_inverse=True);q=v[first].copy();wf=inv[f]
N=len(q);edges=defaultdict(list);neighbors=[set() for _ in q]
for i,t in enumerate(wf):
 for a,b,c in [(t[0],t[1],t[2]),(t[1],t[2],t[0]),(t[2],t[0],t[1])]:
  edges[tuple(sorted((int(a),int(b))))].append((i,int(c)));neighbors[a].add(b);neighbors[b].add(a)
assert all(len(x)<=2 for x in edges.values())
tri=q[wf];fn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);fn/=np.linalg.norm(fn,axis=1)[:,None]
def tree(vv,ff):return BVHTree.FromPolygons([Vector(x) for x in vv],np.asarray(ff).tolist(),all_triangles=True)
A=tree(q,wf);h,ht=before['SuperHero_Male'][0];head=tree(h,ht)
hits=A.overlap(head);base_parent={i for i,j in hits}
# All source parent faces intersecting scalp are locked; root-line vicinity and all open
# boundary vertices remain exact. No hairline displacement or arbitrary hair inflation.
root=set(int(k) for i in base_parent for k in wf[i])
for i,p in enumerate(q):
 if p[2]<1.750 or head.find_nearest(Vector(p))[3]<.004:root.add(i)
root.update(int(k) for k in wf[776]) # exact single parent from initial subtriangle normal guard failure
sharp=set()
for e,ids in edges.items():
 if len(ids)==1:
  root.update(e);sharp.add(e)
 elif np.dot(fn[ids[0][0]],fn[ids[1][0]])<math.cos(math.radians(65)):sharp.add(e)
fixed=set(root)|{i for e in sharp for i in e}
def cap(delta,maximum):
 n=np.linalg.norm(delta);return delta if n<=maximum else delta*maximum/n
u=q.copy()
for i,ns in enumerate(neighbors):
 n=len(ns)
 if i in fixed or n<3:continue
 beta=3/16 if n==3 else 3/(8*n);u[i]=q[i]+cap(beta*(q[list(ns)].sum(0)-n*q[i]),.0025)
vv=u.tolist();newedge={}
for e,ids in sorted(edges.items()):
 a,b=e;mid=(q[a]+q[b])*.5
 if len(ids)==2 and e not in sharp and a not in root and b not in root and head.find_nearest(Vector(mid))[3]>=.004:
  target=.375*(q[a]+q[b])+.125*(q[ids[0][1]]+q[ids[1][1]])
  mid+=cap(target-mid,.002)
 newedge[e]=len(vv);vv.append(mid.tolist())
vv=np.array(vv);ff=[];parent=[];newuv=[[] for _ in layers]
for i,(a,b,c) in enumerate(wf):
 ab=newedge[tuple(sorted((a,b)))];bc=newedge[tuple(sorted((b,c)))];ca=newedge[tuple(sorted((c,a)))];ff.extend([(a,ab,ca),(ab,b,bc),(ca,bc,c),(ab,bc,ca)]);parent.extend([i]*4)
 for j,layer in enumerate(layers):
  a0,b0,c0=np.asarray(layer[i]);ab0=(a0+b0)*.5;bc0=(b0+c0)*.5;ca0=(c0+a0)*.5
  newuv[j].extend([(a0,ab0,ca0),(ab0,b0,bc0),(ca0,bc0,c0),(ab0,bc0,ca0)])
ff=np.array(ff);parent=np.array(parent);nt=vv[ff];nn=np.cross(nt[:,1]-nt[:,0],nt[:,2]-nt[:,0]);area=np.linalg.norm(nn,axis=1);assert area.min()>1e-12
cos=np.sum(nn*fn[parent],axis=1)/area;assert cos.min()>.5
assert np.array_equal(vv[list(root)],q[list(root)])
B=tree(vv,ff);newhits=B.overlap(head);new_parent={int(parent[i]) for i,j in newhits}
def self_pairs(T,F,Pmap):
 return {tuple(sorted((int(Pmap[i]),int(Pmap[j])))) for i,j in T.overlap(T) if i!=j and Pmap[i]!=Pmap[j] and not set(F[i])&set(F[j]) and not set(wf[Pmap[i]])&set(wf[Pmap[j]])}
base_self=self_pairs(A,wf,np.arange(len(wf)));new_self=self_pairs(B,ff,parent)
audit={'additional_exact_guard_parent':[776],'input_triangles':len(f),'output_triangles':len(ff),'input_welded_vertices':len(q),'output_vertices':len(vv),'root_locked_vertices':len(root),'strong_crease_edges':len(sharp),'fixed_vertices':len(fixed),'old_vertex_moved':int(np.count_nonzero(np.linalg.norm(u-q,axis=1)>1e-10)),'max_old_vertex_displacement_m':float(np.linalg.norm(u-q,axis=1).max()),'min_subface_parent_normal_cos':float(cos.min()),'head_base_intersected_parent_faces':len(base_parent),'head_subdivided_intersected_parent_faces':len(new_parent),'new_intersected_original_parent_ids':sorted(new_parent-base_parent),'head_raw_triangle_overlap_base':len(hits),'head_raw_triangle_overlap_subdivided':len(newhits),'self_original_parent_pair_count':len(base_self),'self_subdivided_parent_pair_count':len(new_self),'new_self_original_parent_pairs':[list(x) for x in sorted(new_self-base_self)],'eye_brow_pairs':{o.name:len(B.overlap(tree(*before[o.name][0]))) for o in others if o.name!='SuperHero_Male'}}
print(audit,flush=True);(P/'hair_subdivision_audit.json').write_text(json.dumps(audit,indent=2)+'\n')
if new_parent-base_parent or new_self-base_self or any(audit['eye_brow_pairs'].values()):raise ValueError('New original-parent intersections; HOLD no GLB')
# New per-corner UVs are exact arithmetic interpolation on original charts. Root/hairline fixed.
mesh=bpy.data.meshes.new('Hair_ProtectedLoopSubdivision');mesh.from_pydata(vv.tolist(),[],ff.tolist());mesh.update();mesh.materials.append(mat)
for j,name in enumerate(layer_names):
 z=mesh.uv_layers.new(name=name)
 for i,poly in enumerate(mesh.polygons):
  for li,uv0 in zip(poly.loop_indices,newuv[j][i]):z.data[li].uv=uv0
for poly in mesh.polygons:poly.use_smooth=True
# Geometry strand creases preserved. Area-weighted smooth normals use actual refined surface.
old_name=old.name;bpy.data.objects.remove(old,do_unlink=True);new=bpy.data.objects.new(old_name,mesh);bpy.context.scene.collection.objects.link(new)
for o in others:
 a,b=arrays(o);x,y=before[o.name][0];assert np.array_equal(a,x) and np.array_equal(b,y) and uv(o)==before[o.name][1]
obs=others+[new];bpy.ops.object.select_all(action='DESELECT')
for o in obs:o.select_set(True)
bpy.context.view_layer.objects.active=others[0];bpy.ops.export_scene.gltf(filepath=str(P/'hair_refined_review.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=False,export_texcoords=True,export_normals=True)
rec={'status':'HAIR_REFINEMENT_REVIEW_HOLD','source_glb_sha256':sha(src),'output_glb_sha256':sha(P/'hair_refined_review.glb'),'audit':audit,'other_face_geometry_uv_exact_before_export':True,'hair_material_exact':True,'limits':'One protected Loop subdivision level on original weld. No hairline/root movement, no new original-parent intersection allowed. Actual visual review and full rig/game remain HOLD.'}
(P/'refinement_receipt.json').write_text(json.dumps(rec,indent=2)+'\n')
