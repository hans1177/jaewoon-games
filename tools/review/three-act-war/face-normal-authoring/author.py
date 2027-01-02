# SPDX-License-Identifier: GPL-2.0-or-later
# Offline Blender 4.3 normal authoring; no runtime addon.
import bpy, numpy as np, json, struct, sys, pathlib, hashlib, copy, math
from mathutils import Vector
from collections import defaultdict
sha=lambda b:hashlib.sha256(b).hexdigest()
PIN='970f7f5dc68b4f14985d452fbf9d50706a3aa05f04b564ebbfe922038bad440f'
SRC='a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6'
inp,src,out=map(pathlib.Path,sys.argv[sys.argv.index('--')+1:]);raw=inp.read_bytes();assert sha(raw)==PIN and sha(src.read_bytes())==SRC and not out.exists()
l=struct.unpack_from('<I',raw,12)[0];j=json.loads(raw[20:20+l]);B=raw[28+l:];orig=copy.deepcopy(j);p=j['meshes'][6]['primitives'][0];assert j['meshes'][6]['name']=='CC0 fitted head'
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];c={'VEC3':3,'SCALAR':1}[a['type']];assert 'byteStride' not in v;return np.frombuffer(B,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
P=acc(p['attributes']['POSITION']);N=acc(p['attributes']['NORMAL']);F=acc(p['indices']).reshape(-1,3);assert len(P)==5781 and len(F)==9056
# Exact source front calibration documented by the source maker. Conservative polygons traced from visible skin pixels. No hair, eyebrows, eyelids, nose, mouth, ears, scar, jaw edge.
regions={'front_forehead':[(311,43),(320,44),(325,47),(334,43),(340,45),(340,49),(331,50),(325,52),(320,50),(311,49)],'left_inner_cheek':[(304,68),(310,69),(314,71),(310,76),(305,79),(301,76),(301,72)],'right_lower_cheek':[(337,76),(342,79),(344,84),(341,87),(335,85),(334,81)]}
# Point-in-polygon and distance to edge, conservative 1.5 px feather. FRONT only.
def weight(x,y,poly):
 v=np.array(poly);u=np.roll(v,-1,axis=0);inside=np.zeros(len(x),bool);d=np.full(len(x),np.inf);xy=np.column_stack((x,y))
 for a,b in zip(v,u):
  den=b[1]-a[1];inside^=((a[1]>y)!=(b[1]>y)) & (x<(b[0]-a[0])*(y-a[1])/(den if den else 1e-9)+a[0]);ab=b-a;t=np.clip(((xy-a)@ab)/(ab@ab),0,1);d=np.minimum(d,np.linalg.norm(xy-a-t[:,None]*ab,axis=1))
 return np.where(inside,np.clip(d/1.5,0,1),0.)
x=P[:,0]*333+325;y=610-P[:,1]*333;z=P[:,2]*333
ws={k:weight(x,y,v)*np.clip((N[:,2]-.55)/.2,0,1)*(z>0) for k,v in regions.items()};w=np.max(list(ws.values()),axis=0)
# Weld ONLY identical-position + original-normal vertices; never join a sharp seam or duplicate disconnected shell with incompatible normals.
_,I=np.unique(np.round(np.c_[P,N],5),axis=0,return_inverse=True);members=defaultdict(list);adj=defaultdict(set)
for i,g in enumerate(I):members[int(g)].append(i)
for t in I[F]:
 for a,b in zip(t,np.roll(t,-1)):
  if a!=b:adj[int(a)].add(int(b));adj[int(b)].add(int(a))
G=np.array([N[members[g][0]] for g in range(len(members))]);W=np.array([min(w[members[g]]) for g in range(len(members))]);Q=G.copy();clamp=math.radians(7.)
for g in np.flatnonzero(W>0):
 ns=[h for h in adj[g] if W[h]>0 and np.dot(G[h],G[g])>math.cos(math.radians(45))]
 if not ns:continue
 v=G[ns].mean(0);v/=np.linalg.norm(v);t=G[g]+.65*W[g]*(v-G[g]);t/=np.linalg.norm(t);theta=math.acos(np.clip(np.dot(G[g],t),-1,1))
 if theta>clamp:t=(math.sin(theta-clamp)*G[g]+math.sin(clamp)*t)/math.sin(theta);t/=np.linalg.norm(t)
 Q[g]=t
candidate=Q[I].astype('<f4');selected=np.linalg.norm(candidate-N,axis=1)>1e-5;assert selected.sum()>0 and not np.any(selected&(w<=0))
# Official Blender API proof on exact GLTF mesh corners, per-corner custom normals.
mesh=bpy.data.meshes.new('exact_head_surface');mesh.from_pydata(P.tolist(),[],F.tolist());mesh.update();mesh.polygons.foreach_set('use_smooth',[True]*len(F));mesh.normals_split_custom_set(candidate[F.reshape(-1)].tolist());mesh.update()
C=np.array([n.vector[:] for n in mesh.corner_normals]);loop=F.reshape(-1);err=np.linalg.norm(C-candidate[loop],axis=1)
# Blender stores angular custom normals in compressed encoding; preserve original outside mask exactly and write authored intended values in glTF (not Blender round trip quantization).
assert mesh.has_custom_normals and np.percentile(err,99)<.03
result=N.copy();result[selected]=candidate[selected];assert np.array_equal(result[~selected],N[~selected]);ang=np.degrees(np.arccos(np.clip(np.sum(result[selected].astype(float)*N[selected],axis=1),-1,1)))
assert ang.max()<7.1 and np.max(np.abs(np.linalg.norm(result,axis=1)-1))<.01
pairs=[(a,b) for a in adj for b in adj[a] if a<b and W[a]>0 and W[b]>0];A=np.array(pairs);meas=lambda V:float(np.degrees(np.arccos(np.clip(np.sum(V[A[:,0]].astype(float)*V[A[:,1]],axis=1),-1,1))).mean());assert len(A)>0
buf=bytearray(B);buf.extend(b'\0'*(-len(buf)%4));v=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':result.nbytes,'target':34962});buf.extend(result.tobytes());a=copy.deepcopy(j['accessors'][p['attributes']['NORMAL']]);a['bufferView']=v;a.pop('byteOffset',None);a.pop('min',None);a.pop('max',None);p['attributes']['NORMAL']=len(j['accessors']);j['accessors'].append(a);j['buffers'][0]['byteLength']=len(buf)
check=copy.deepcopy(j);check['meshes'][6]['primitives'][0]['attributes']['NORMAL']=orig['meshes'][6]['primitives'][0]['attributes']['NORMAL'];check['accessors']=check['accessors'][:-1];check['bufferViews']=check['bufferViews'][:-1];check['buffers']=orig['buffers'];assert check==orig and bytes(buf[:len(B)])==B
js=json.dumps(j,separators=(',',':')).encode();js+=b' '*(-len(js)%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,28+len(js)+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
r={'status':'HOLD_VISUAL_REVIEW','source_sha':SRC,'input_sha':PIN,'output_sha':sha(out.read_bytes()),'blender_version':bpy.app.version_string,'mask_vertices':{k:int(np.sum((v>0)&selected)) for k,v in ws.items()},'regions_source_pixels':regions,'head_vertices':len(P),'edited_vertices':int(selected.sum()),'outside_exact':True,'body_and_all_geometry_uv_skin_clips_materials_exact':True,'max_change_deg':float(ang.max()),'mean_change_deg':float(ang.mean()),'neighbor_pairs':len(A),'mean_neighbor_angle_before':meas(G),'mean_neighbor_angle_after':meas(Q),'blender_corner_normals_p99_vector_error':float(np.percentile(err,99)),'blender_corner_normals_max_error':float(err.max()),'visual_approval':False,'game_registration':False}
(out.parent/'receipt.json').write_text(json.dumps(r,indent=2));print(r)
