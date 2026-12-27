"""Original decorative volute and leaves, visual only, exact prior bow join."""
import hashlib,struct,json,copy,pathlib,numpy as np

R=pathlib.Path(__file__).resolve().parent;F=R/'fixture'; raw=(F/'jahazi_bow_join_review.glb').read_bytes()
PIN='bb12019cb3a4bec6eb427451c2e446bc5f3a40de2dfdc9f7b0f177e27b599e7c'
assert hashlib.sha256(raw).hexdigest()==PIN
n=struct.unpack_from('<I',raw,12)[0]; g=json.loads(raw[20:20+n]);old=copy.deepcopy(g);orig=raw[n+28:];buf=bytearray(orig)
m=g['meshes'][9];assert m['name']=='jahazi woven details and high prow carvings' and len(m['primitives'])==2
assert all(p['material']==11 for p in m['primitives'])
V=[];I=[];parts=[]
def sweep(name,center,width,depth,segments=16):
    # sweep oval aligned across ship X and the side-profile normal, capped.
    center=np.asarray(center); width=np.asarray(width);depth=np.asarray(depth);start=len(V);begin=len(I)
    T=np.gradient(center,axis=0); T/=np.linalg.norm(T,axis=1)[:,None]
    # x axis is constant for volute. Leaves shift in x with a small radius, use orthogonal frame.
    A=np.tile([1.,0.,0.],(len(T),1));A-=T*np.sum(A*T,axis=1)[:,None];A/=np.linalg.norm(A,axis=1)[:,None]
    B=np.cross(T,A)
    for j,c in enumerate(center):
        for k in range(segments):
            a=2*np.pi*k/segments;V.append(c+A[j]*width[j]*np.cos(a)+B[j]*depth[j]*np.sin(a))
    for j in range(len(center)-1):
        for k in range(segments):
            a=start+j*segments+k;b=start+j*segments+(k+1)%segments;I.extend([(a,b,a+segments),(b,b+segments,a+segments)])
    for j,rev in [(0,True),(len(center)-1,False)]:
        q=len(V);V.append(center[j])
        for k in range(segments):
            a=start+j*segments+k;b=start+j*segments+(k+1)%segments;I.append((q,b,a) if rev else (q,a,b))
    parts.append({'part':name,'triangles':len(I)-begin,'vertices':len(V)-start})
# Large rounded volute anchored within upper original join, not a projecting spike.
t=np.linspace(0,1,30);ang=-np.pi/2-2*np.pi*1.03*t; rad=.17-.141*t
center=np.column_stack([np.zeros(len(t)),-3.99+rad*np.cos(ang),2.27+rad*np.sin(ang)])
# Root is fully enclosed in the join cap; grow out of it gradually.
center=np.vstack([[0,-3.93,1.94],[0,-3.965,2.025],center])
w=np.r_[.09,.112,.125*(1-t)+.058*t]; d=np.r_[.055,.055,.060*(1-t)+.019*t]
sweep('rounded crest volute', center,w,d,12)
# Raised lobed leaf forms along both flanks. Root and tip embed in original core;
# outward bulges and interior troughs are genuine geometry, not tinted pixels.
for side in [-1,1]:
    for j,(z,y,bend) in enumerate([(1.29,-3.945,-1),(1.52,-3.93,1),(1.74,-3.945,-1)]):
        t=np.linspace(0,1,10); q=np.sin(np.pi*t)
        center=np.column_stack([side*(.142+.041*q),y+bend*.043*np.sin(np.pi*t),z+.31*t])
        # elongated lentil, with subtly lobed outline. Root/tip not needles.
        width=.009+.044*q**.8; depth=.008+.038*q**.65*(1+.15*np.cos(4*np.pi*t))
        sweep(f'flank {side} sculpted leaf {j+1}',center,width,depth,10)
# Compute smooth true vertex normals for the self-contained ornament surfaces.
V=np.asarray(V,dtype='<f4');I=np.asarray(I,dtype='<u2')
cross=np.cross(V[I[:,1]]-V[I[:,0]],V[I[:,2]]-V[I[:,0]])
assert len(V)<65536 and np.min(np.linalg.norm(cross,axis=1))>1e-8
N=np.zeros_like(V)
for i in range(3):np.add.at(N,I[:,i],cross)
N/=np.linalg.norm(N,axis=1)[:,None]
# each sweep closed topologically (overlapping visual attachment to source intentional).
from collections import Counter
edges=Counter(tuple(sorted((int(a),int(b)))) for tri in I for a,b in zip(tri,np.roll(tri,-1)))
assert set(edges.values())=={2}
def add(x,typ,comp,target):
    x=np.ascontiguousarray(x);off=len(buf);data=x.tobytes();buf.extend(data)
    while len(buf)%4:buf.append(0)
    i=len(g['bufferViews']);g['bufferViews'].append({'buffer':0,'byteOffset':off,'byteLength':len(data),'target':target})
    a={'bufferView':i,'byteOffset':0,'componentType':comp,'count':len(x),'type':typ}
    if typ=='VEC3':a.update(min=x.min(0).astype(float).tolist(),max=x.max(0).astype(float).tolist())
    j=len(g['accessors']);g['accessors'].append(a);return j
m['primitives'].append({'attributes':{'POSITION':add(V,'VEC3',5126,34962),'NORMAL':add(N,'VEC3',5126,34962)},'indices':add(I.reshape(-1,1),'SCALAR',5123,34963),'material':11})
assert buf[:len(orig)]==orig and m['primitives'][:2]==old['meshes'][9]['primitives']
assert g['nodes']==old['nodes'] and g['materials']==old['materials'] and g['images']==old['images']
assert all(x==old['meshes'][i] for i,x in enumerate(g['meshes']) if i!=9)
g['buffers'][0]['byteLength']=len(buf);jb=json.dumps(g,separators=(',',':')).encode();jb+=b' '*((-len(jb))%4)
out=struct.pack('<4sII',b'glTF',2,12+8+len(jb)+8+len(buf))+struct.pack('<I4s',len(jb),b'JSON')+jb+struct.pack('<I4s',len(buf),b'BIN\0')+buf
(F/'jahazi_sculpture_review.glb').write_bytes(out)
r={'source_sha256':PIN,'candidate_sha256':hashlib.sha256(out).hexdigest(),'source_mesh_index':9,'source_material_index':11,'old_2_surfaces_exact':True,'other_17_meshes_original_exact':True,'all_nodes_and_original_binary_exact':True,'add_vertices':len(V),'add_triangles':len(I),'new_parts':parts,'closed_edges_all_two':True,'degenerate_triangles':0,'ornament_bounds':[V.min(0).tolist(),V.max(0).tolist()],'original_join_bytes':len(raw),'candidate_bytes':len(out),'intent':'Original inferred vegetal carving, visual only. Original #22441 joint and source geometry retained. Overlap at roots intentional; not global intersection-free. No historical attribution, weapon, collision, rig, game runtime, physics or material edits.'}
(R/'geometry_receipt.json').write_text(json.dumps(r,indent=2)+'\n');print(json.dumps(r,indent=2))
