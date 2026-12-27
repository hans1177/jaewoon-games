"""Material-only component metadata: exact source + private normals GLB. No original file writes."""
import struct,json,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image
ORIG='0be21269c18d81b7de740acc4fc95d3e541dfaa7d596732a75a369a3cdf8506e'
NORMAL='bc4c8d3ec7c84a25f34096efe2fb847d25c5d8556892891645fb7a649d52dfa4'
def decode(path,sha):
 b=Path(path).read_bytes();assert hashlib.sha256(b).hexdigest()==sha
 n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),bytearray(b[n+28:])
source,raw=decode('caravel.glb',ORIG);d,rb=decode('caravel_normals_private.glb',NORMAL)
def arr(doc,raw,i):
 a=doc['accessors'][i];v=doc['bufferViews'][a['bufferView']]
 return np.frombuffer(bytes(raw),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
def primitive(doc):
 x=next(x for x in doc['nodes'] if x.get('name')=='caravel_sails_sail');return doc['meshes'][x['mesh']]['primitives'][0]
p=primitive(source);q=primitive(d);assert 'COLOR_0' not in q['attributes'] and 'COLOR_0' not in p['attributes']
xyz=arr(source,raw,p['attributes']['POSITION']);idx=arr(source,raw,p['indices']).reshape(-1,3)
u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);tri=inv[idx]
e=np.sort(np.concatenate((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]])),axis=1);unique,counts=np.unique(e,axis=0,return_counts=True)
nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
assert nc==3 and [int(np.count_nonzero(labels==j)) for j in range(nc)]==[210,210,210]
# Unique original welded coordinates imply unambiguous component ID despite 2D projection overlap.
mapping={tuple(k):int(v) for k,v in zip(u,labels)}
candidate_xyz=arr(d,rb,q['attributes']['POSITION']);candidate_idx=arr(d,rb,q['indices']).reshape(-1,3)
ids=np.array([mapping[tuple(k)] for k in np.round(candidate_xyz,4)])
assert np.all(ids[candidate_idx]==ids[candidate_idx][:,0,None]), 'cross-component triangle HOLD'
colors=np.zeros((len(candidate_xyz),4),dtype='<f4');colors[:,0]=ids/2;colors[:,3]=1
# Add only COLOR_0 accessor to exact private candidate; P/N/UV/index/material untouched.
while len(rb)%4:rb.append(0)
v=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(rb),byteLength=colors.nbytes,target=34962));rb.extend(colors.tobytes())
i=len(d['accessors']);d['accessors'].append(dict(bufferView=v,componentType=5126,count=len(colors),type='VEC4',min=colors.min(0).tolist(),max=colors.max(0).tolist()));q['attributes']['COLOR_0']=i
d['buffers'][0]['byteLength']=len(rb);j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);rb+=b'\0'*((-len(rb))%4)
out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(rb))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(rb),0x004e4942)+rb
Path('caravel_optical_private.glb').write_bytes(out)
R=256;atlas=np.zeros((R,R*3),np.uint8);profiles=[]
for tile in range(3):
 pts=u[labels==tile];boundary=unique[(counts==1)&(labels[unique[:,0]]==tile)]
 assert len(boundary)==57
 lo=pts[:,[0,1]].min(0)-.16;hi=pts[:,[0,1]].max(0)+.16
 xs=lo[0]+(np.arange(R)+.5)/R*(hi[0]-lo[0]);ys=lo[1]+(np.arange(R)+.5)/R*(hi[1]-lo[1]);X,Y=np.meshgrid(xs,ys);dist=np.full((R,R),1e9)
 for ia,ib in boundary:
  a,c=u[ia,:2],u[ib,:2];v=c-a;den=float(v@v)
  t=np.clip(((X-a[0])*v[0]+(Y-a[1])*v[1])/max(den,1e-12),0,1)
  dst=(X-a[0]-t*v[0])**2+(Y-a[1]-t*v[1])**2;dist=np.minimum(dist,dst)
 atlas[:,tile*R:(tile+1)*R]=np.rint(np.exp(-dist/(.105**2))*255).astype(np.uint8)
 profiles.append(dict(tile=tile,projected_bounds=[*lo.tolist(),*hi.tolist()],source_vertices=len(pts),candidate_vertices=int(np.count_nonzero(ids==tile)),boundary_edges=len(boundary)))
Image.fromarray(atlas).save('edge_atlas.png')
report=dict(source_sha256=ORIG,normals_sha256=NORMAL,optical_sha256=hashlib.sha256(out).hexdigest(),atlas_sha256=hashlib.sha256(Path('edge_atlas.png').read_bytes()).hexdigest(),component_profiles=profiles)
Path('optical_profile.json').write_text(json.dumps(report,indent=2)+'\n');print(report)
assert report['optical_sha256']=='7c55e220a51a29323736a24a9a87869144bbcb10eabb0fa8d7da9dc7b8950492', 'HOLD: exact optical metadata output changed'
assert report['atlas_sha256']=='5b1841d39090b8650d6a777a78fa82df22f7abc8a1f5a844c7d8ecaf837b1426', 'HOLD: exact atlas output changed'
