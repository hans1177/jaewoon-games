import bpy,json,hashlib,math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from pathlib import Path
P=Path(__file__).parent;ROOT=P.parent;sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
base=ROOT/'palette-proof/authored_palette_review.glb';assert sha(base)=='ba397012024e18e9422af23844b7cd66f91361ff8b60c0c3d48c92ca1ae014ac'
hair=P/'hair_simpleparted.glb';assert sha(hair)=='a31340dc686be5988e221029ce70ac069086a3e2fd9d653e09e1158a9b3ed6b1'
hair_rgb=json.loads((P/'hair_palette.json').read_text())['srgb']
bpy.ops.wm.read_factory_settings(use_empty=True);bpy.ops.import_scene.gltf(filepath=str(base))
names=['SuperHero_Male','Eyes','Eyebrows'];obs=[bpy.data.objects[n] for n in names]
def arrays(o):
 m=o.data;m.calc_loop_triangles();return np.array([list(o.matrix_world@v.co) for v in m.vertices]),np.array([list(t.vertices) for t in m.loop_triangles])
def uvs(o):return [[[float(t) for t in z.data[i].uv] for i in range(len(o.data.loops))] for z in o.data.uv_layers]
def write(o,pts):
 for v,q in zip(o.data.vertices,pts):v.co=o.matrix_world.inverted()@Vector(q)
 o.data.update()
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def verify(v,u,f):
 a=v[f];b=u[f];n0=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);n1=np.cross(b[:,1]-b[:,0],b[:,2]-b[:,0]);r0=np.linalg.norm(n0,axis=1);r1=np.linalg.norm(n1,axis=1);ratio=r1/r0;cos=np.sum(n0*n1,axis=1)/(r0*r1)
 if not np.isfinite(ratio).all() or ratio.min()<.45 or ratio.max()>2.5 or cos.min()<.4:raise ValueError('bounded morphology exceeds geometry limits')
 return {'changed_vertices':int(np.count_nonzero(np.linalg.norm(u-v,axis=1)>1e-9)),'max_displacement_m':float(np.linalg.norm(u-v,axis=1).max()),'area_ratio_min':float(ratio.min()),'area_ratio_max':float(ratio.max()),'min_rest_normal_cosine':float(cos.min()),'triangles':len(f)}
before={n:arrays(bpy.data.objects[n]) for n in names};uv_before={n:uvs(bpy.data.objects[n]) for n in names}
v,f=before['SuperHero_Male'];u=v.copy();x,y,z=v.T;S=133/(2*.0337761);row=289-S*(z-1.69857204)
nose=smooth((row-325)/25)*smooth((410-row)/25)*smooth((.03-np.abs(x))/.022)*smooth((-y-.08)/.03)
jaw=smooth((row-480)/35)*smooth((575-row)/35)*smooth((-y-.035)/.05);center=1-smooth(np.abs(x)/.04)
u[:,1]+=.0035*nose+.008*jaw*center;u[:,2]+=.004*jaw*center;u[:,0]+=x*.06*jaw
audit={'skin':verify(v,u,f)};write(obs[0],u)
bv,bf=before['Eyebrows'];q,inv=np.unique(np.round(bv,7),axis=0,return_inverse=True);adj=[set() for _ in q]
for face in inv[bf]:
 for i,j in zip(face,np.roll(face,1)):adj[i].add(j);adj[j].add(i)
labels=np.full(len(q),-1,dtype=int);cnt=[]
for k in range(len(q)):
 if labels[k]>=0:continue
 id=len(cnt);st=[k];labels[k]=id;num=0
 while st:
  i=st.pop();num+=1
  for j in adj[i]:
   if labels[j]<0:labels[j]=id;st.append(j)
 cnt.append(num)
assert len(cnt)==4 and len([n for n in cnt if n>100])==2,cnt
tree0=BVHTree.FromPolygons([Vector(k) for k in v],f.tolist(),all_triangles=True);tree1=BVHTree.FromPolygons([Vector(k) for k in u],f.tolist(),all_triangles=True)
def surface(t,x,z):
 loc,n,idx,dist=t.ray_cast(Vector((x,-1,z)),Vector((0,1,0)),2);return None if loc is None else loc.y
bu=bv.copy();full=labels[inv]
for c,size in enumerate(cnt):
 if size<=100:continue
 ids=np.flatnonzero(full==c);xx=np.abs(bv[ids,0]);t=(xx-xx.min())/(xx.max()-xx.min());zc=np.mean(bv[ids,2])
 for i,p0,w in zip(ids,bv[ids],t):
  zz=zc+.92*(p0[2]-zc)+.0022*(1-2*w);d0=surface(tree0,p0[0],p0[2]);d1=surface(tree1,p0[0],zz)
  if d0 is None or d1 is None:raise ValueError('brow seating ray missing; HOLD')
  bu[i,2]=zz;bu[i,1]=p0[1]+d1-d0
small=np.isin(full,[i for i,k in enumerate(cnt) if k<=100]);assert np.array_equal(bu[small],bv[small])
audit['brows']=verify(bv,bu,bf);audit['brow_welded_component_sizes']=cnt;audit['lash_vertices_exact']=True;write(obs[2],bu)
assert np.array_equal(before['Eyes'][0],arrays(obs[1])[0])
for n in names:assert uv_before[n]==uvs(bpy.data.objects[n]) and np.array_equal(before[n][1],arrays(bpy.data.objects[n])[1])
bpy.ops.import_scene.gltf(filepath=str(hair));ho=bpy.data.objects['Hair_SimpleParted'];hm=ho.data;world=ho.matrix_world.copy();ho.parent=None;ho.matrix_world=world
for mod in list(ho.modifiers):ho.modifiers.remove(mod)
hm.materials.clear();mat=bpy.data.materials.new('Hair_ContinuousBrownSourcePalette');mat.use_nodes=True;bs=mat.node_tree.nodes.get('Principled BSDF')
def lin(x):return (x/255)/12.92 if x/255<=.04045 else ((x/255+.055)/1.055)**2.4
bs.inputs['Base Color'].default_value=tuple(lin(x) for x in hair_rgb)+(1,);bs.inputs['Roughness'].default_value=.7;bs.inputs['Metallic'].default_value=0.;hm.materials.append(mat)
for poly in hm.polygons:poly.use_smooth=True
obs.append(ho)
for o in bpy.context.scene.objects:
 if o.type=='MESH' and o not in obs:o.hide_render=True
def bvh(o):
 v,f=arrays(o);return BVHTree.FromPolygons([Vector(q) for q in v],f.tolist(),all_triangles=True)
h=bvh(ho);audit['hair_pairs']={n:len(h.overlap(bvh(bpy.data.objects[n]))) for n in names};audit['head_eye_pairs']=len(bvh(obs[0]).overlap(bvh(obs[1])));audit['head_brow_pairs']=len(bvh(obs[0]).overlap(bvh(obs[2])));audit['eye_brow_pairs']=len(bvh(obs[1]).overlap(bvh(obs[2])))
assert audit['hair_pairs']['Eyes']==0 and audit['hair_pairs']['Eyebrows']==0
bpy.ops.object.select_all(action='DESELECT')
for o in obs:o.select_set(True)
bpy.context.view_layer.objects.active=obs[0]
bpy.ops.export_scene.gltf(filepath=str(P/'stylized_variant_review.glb'),export_format='GLB',use_selection=True,export_animations=False,export_skins=False,export_texcoords=True,export_normals=True)
rec={'status':'STYLIZED_VARIATION_VISUAL_REVIEW_HOLD','palette_input_glb_sha256':sha(base),'exact_hair_sha256':sha(hair),'output_glb_sha256':sha(P/'stylized_variant_review.glb'),'hair_palette_srgb':hair_rgb,'audit':audit,'all_original_face_uv_layers_and_triangle_indices_exact':True,'eye_positions_exact':True,'limits':'Static review only; modular hair scalp intersections measured; no live activation.'}
(P/'variant_receipt.json').write_text(json.dumps(rec,indent=2)+'\n');print(rec)
