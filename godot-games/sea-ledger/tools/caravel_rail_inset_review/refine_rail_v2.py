"""Source-pinned optional visual-only Caravel rail posts; never alter live source."""
import hashlib, json, struct, math, copy, sys
from pathlib import Path
from collections import defaultdict
import numpy as np
src=Path(sys.argv[1] if len(sys.argv)>1 else 'original.glb'); out=Path(sys.argv[2] if len(sys.argv)>2 else 'caravel_rail_visual_inset_candidate.glb')
raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=='0be21269c18d81b7de740acc4fc95d3e541dfaa7d596732a75a369a3cdf8506e'
magic,ver,total=struct.unpack_from('<4sII',raw);assert magic==b'glTF' and ver==2 and total==len(raw)
jl,jtype=struct.unpack_from('<I4s',raw,12);assert jtype==b'JSON'
doc=json.loads(raw[20:20+jl]);old=copy.deepcopy(doc)
bl,btype=struct.unpack_from('<I4s',raw,20+jl);assert btype==b'BIN\0'
orig_bin=raw[28+jl:28+jl+bl];assert len(orig_bin)==bl
buffer=bytearray(orig_bin)
assert len(doc['buffers'])==1 and doc['buffers'][0]['byteLength']<=bl
node=next(n for n in doc['nodes'] if n['name']=='caravel_railings_wood');meshid=node['mesh'];mesh=doc['meshes'][meshid];assert len(mesh['primitives'])==1
prim=copy.deepcopy(mesh['primitives'][0]);assert set(prim['attributes'])=={'POSITION'} and doc['materials'][prim['material']]['name']=='wood'
def read(i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']];k={'VEC3':3,'SCALAR':1}[a['type']];assert not v.get('byteStride')
 return np.frombuffer(orig_bin,dt,count=a['count']*k,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,k).copy()
V=read(prim['attributes']['POSITION']);F=read(prim['indices']).reshape(-1,3)
assert len(V)==1536 and len(F)==2560
# Raw connected topology, no approximate weld; source intentionally contains overlapping independent rails.
adj=defaultdict(set)
for t in F:
 for i in t:adj[int(i)].update(int(x) for x in t)
rem=set(adj);components=[]
while rem:
 seed=min(rem);rem.remove(seed);todo=[seed];c={seed}
 while todo:
  a=todo.pop()
  for z in sorted(adj[a]):
   if z in rem:rem.remove(z);todo.append(z);c.add(z)
 components.append(sorted(c))
assert len(components)==128 and all(len(c)==12 for c in components)
selected=[];newV=[];newN=[];newUV=[];newF=[];retained_mask=np.ones(len(F),dtype=bool);max_bbox_drift=0.;max_center_drift=0.;max_original_point_drift=0.;old_tri=0
for c in components:
 q=V[c];ys=np.unique(q[:,1]);w=np.ptp(q,axis=0)
 # Only exact vertical 6-sided posts with two coplanar endpoint rings. All diagonal/horizontal rail beams retained.
 if len(ys)!=2 or any(np.count_nonzero(q[:,1]==y)!=6 for y in ys) or w[1]<=2.5*max(w[0],w[2]):continue
 mask=np.all(np.isin(F,c),axis=1);assert mask.sum()==20
 assert np.allclose(w,[.352,1.32,.304841],atol=2e-5)
 rings=[];centers=[]
 for y in ys:
  pts=q[q[:,1]==y].copy();center=pts.astype('float64').mean(axis=0);centers.append(center)
  angles=np.arctan2(pts[:,2]-center[2],pts[:,0]-center[0]);order=np.argsort(angles);pts=pts[order]
  rings.append(pts)
 assert np.max(np.abs(centers[0][[0,2]]-centers[1][[0,2]]))<2e-6
 # Inward chamfer: exact six original cap vertices; each body corner replaced by
 # two convex combinations on its adjacent original edges. No outward volume.
 # 6->12->12->6 rings with smooth radial side normals; endpoint caps retained.
 inner=[]
 for k,pts in enumerate(rings):
  rr=[]
  for i in range(6):
   a=pts[i].astype('float64');prev=pts[(i-1)%6].astype('float64');nxt=pts[(i+1)%6].astype('float64')
   for z in [a*.80+prev*.20,a*.80+nxt*.20]:
    z[1]=ys[k]+(.065 if k==0 else -.065)
    rr.append(z.astype('float32'))
  inner.append(np.array(rr))
 base=len(newV)
 # Coordinate bounds and anchor cap points remain exact.
 ring_seq=[rings[0],inner[0],inner[1],rings[1]]
 offsets=[]
 for ring in ring_seq:
  offsets.append(len(newV));normal=ring.astype('float64')-centers[0];normal[:,1]=0;normal/=np.linalg.norm(normal,axis=1)[:,None]
  newV.extend(ring);newN.extend(normal)
  newUV.extend(np.column_stack(((ring[:,0]-centers[0][0])/w[0]+.5,(ring[:,1]-ys[0])/w[1])))
 C,L,H,T=offsets
 # Orient all faces by outward normal; caps added separately below.
 localfaces=[]
 for i in range(6):
  z=(i+1)%6
  localfaces.extend([[C+i,L+2*i,L+2*i+1],[C+i,L+2*i+1,L+2*z],[C+i,L+2*z,C+z]])
  localfaces.extend([[T+i,H+2*i+1,H+2*i],[T+i,H+2*z,H+2*i+1],[T+i,T+z,H+2*z]])
 for i in range(12):
  z=(i+1)%12;localfaces.extend([[L+i,H+i,H+z],[L+i,H+z,L+z]])
 for k,ring in enumerate(rings):
  cap=len(newV);newV.extend(ring);newN.extend([[0,-1 if k==0 else 1,0]]*6)
  newUV.extend(np.column_stack(((ring[:,0]-centers[k][0])/w[0]+.5,(ring[:,2]-centers[k][2])/w[2]+.5)))
  # Exact six original endpoint vertices, preserve flat cap and original perimeter.
  for i in range(1,5):localfaces.append([cap,cap+i,cap+i+1] if k==0 else [cap,cap+i+1,cap+i])
 for face in localfaces:
  vv=np.asarray([newV[z] for z in face]);nn=np.asarray([newN[z] for z in face]).mean(0)
  if np.dot(np.cross(vv[1]-vv[0],vv[2]-vv[0]),nn)<0:face=[face[0],face[2],face[1]]
  newF.append(face)
 max_original_point_drift=max(max_original_point_drift,float(np.max(np.abs(np.asarray(newV[C:C+6])-rings[0]))),float(np.max(np.abs(np.asarray(newV[T:T+6])-rings[1]))))
 max_center_drift=max(max_center_drift,float(np.max(np.abs(np.asarray(inner[0]).astype('float64').mean(axis=0)[[0,2]]-centers[0][[0,2]]))),float(np.max(np.abs(np.asarray(inner[1]).astype('float64').mean(axis=0)[[0,2]]-centers[1][[0,2]]))))
 # Half-plane containment of all actual new horizontal coordinates in source hex.
 for k,ring in enumerate(rings):
  poly=ring[:,[0,2]].astype('float64');query=inner[k][:,[0,2]].astype('float64')
  side=np.roll(poly,-1,axis=0)-poly
  cross=side[:,0,None]*(query[None,:,1]-poly[:,1,None])-side[:,1,None]*(query[None,:,0]-poly[:,0,None])
  assert cross.min()>-2e-6 # float32 rounding tolerance only.
 nv=np.asarray(newV[base:],dtype='float32')
 max_bbox_drift=max(max_bbox_drift,float(np.max(np.abs(nv.min(0)-q.min(0)))),float(np.max(np.abs(nv.max(0)-q.max(0)))))
 retained_mask[mask]=False;old_tri+=int(mask.sum());selected.append({'first_raw_vertex':c[0],'bbox_min':q.min(0).tolist(),'bbox_max':q.max(0).tolist()})
assert len(selected)==44 and old_tri==880 and sum(retained_mask)==1680
NV=np.asarray(newV,dtype='<f4');NN=np.asarray(newN,dtype='<f4');NF=np.asarray(newF,dtype='<u4');NUV=np.asarray(newUV,dtype='<f4')
assert len(NF)==2992 and len(NV)==2112 and np.isfinite(NV).all() and np.isfinite(NN).all() and NUV.shape==(2112,2) and np.isfinite(NUV).all() and NUV.min()>=-1e-6 and NUV.max()<=1.000001
assert max_bbox_drift==0 and max_center_drift<2e-6
# Check nondegenerate actual triangle orientation against assigned normals.
tri=NV[NF];cross=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);area=np.linalg.norm(cross,axis=1)
assert (area>1e-8).all()
assert (np.sum(cross*NN[NF].mean(axis=1),axis=1)>0).all()
def append(arr,type_,ctype,target,with_bounds=False):
 while len(buffer)%4:buffer.append(0)
 offset=len(buffer);payload=np.ascontiguousarray(arr).tobytes();buffer.extend(payload)
 v=len(doc['bufferViews']);doc['bufferViews'].append({'buffer':0,'byteOffset':offset,'byteLength':len(payload),'target':target})
 a=len(doc['accessors']);item={'bufferView':v,'componentType':ctype,'count':len(arr),'type':type_}
 if with_bounds:item.update(min=np.min(arr,axis=0).tolist(),max=np.max(arr,axis=0).tolist())
 doc['accessors'].append(item);return a
retained=F[retained_mask].astype('<u4').reshape(-1)
idx0=append(retained,'SCALAR',5125,34963)
p0=copy.deepcopy(prim);p0['indices']=idx0
p1={'attributes':{'POSITION':append(NV,'VEC3',5126,34962,True),'NORMAL':append(NN,'VEC3',5126,34962),'TEXCOORD_0':append(NUV,'VEC2',5126,34962)},'indices':append(NF.reshape(-1),'SCALAR',5125,34963),'material':prim['material'],'mode':4}
mesh['primitives']=[p0,p1]
doc['buffers'][0]['byteLength']=len(buffer)
assert bytes(buffer[:len(orig_bin)])==orig_bin
assert doc['nodes']==old['nodes'] and doc['scenes']==old['scenes'] and doc['materials']==old['materials']
assert doc['accessors'][:len(old['accessors'])]==old['accessors'] and doc['bufferViews'][:len(old['bufferViews'])]==old['bufferViews']
assert all(doc['meshes'][i]==old['meshes'][i] for i in range(len(old['meshes'])) if i!=meshid)
jbytes=json.dumps(doc,separators=(',',':')).encode();jbytes+=b' '*((-len(jbytes))%4);buffer.extend(b'\0'*((-len(buffer))%4))
blob=struct.pack('<4sII',b'glTF',2,12+8+len(jbytes)+8+len(buffer))+struct.pack('<I4s',len(jbytes),b'JSON')+jbytes+struct.pack('<I4s',len(buffer),b'BIN\0')+buffer
out.write_bytes(blob)
# Exact retained face sequence, all other primitive indices/accessors unchanged.
old_total=sum(doc['accessors'][p['indices']]['count']//3 for m in old['meshes'] for p in m['primitives'])
new_total=old_total-old_tri+len(NF)
report={'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_sha256':hashlib.sha256(blob).hexdigest(),'source_bytes':len(raw),'candidate_bytes':len(blob),'target_node':node['name'],'source_components':len(components),'posts_refined':len(selected),'unmodified_components':len(components)-len(selected),'original_target_tris':len(F),'candidate_target_tris':int(sum(retained_mask))+len(NF),'original_total_tris':old_total,'candidate_total_tris':new_total,'extra_tris':new_total-old_total,'extra_tris_pct':(new_total-old_total)/old_total*100,'extra_draw_surface':1,'original_bin_prefix_exact':True,'untouched_mesh_count':len(old['meshes'])-1,'max_original_ring_vertex_drift':max_original_point_drift,'max_component_bbox_drift':max_bbox_drift,'max_ring_center_drift':max_center_drift,'degenerate_new_faces':int((area<=1e-8).sum()),'min_new_triangle_area2':float(area.min()),'selected_posts':selected}
Path('geometry_receipt_v2.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items() if k!='selected_posts'},indent=2))
