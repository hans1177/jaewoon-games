"""Static material boundary atlas; no GLB writes. Exact source SHA256 pinned."""
import struct,json,hashlib
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image
SRC=Path('carrack.glb');b=SRC.read_bytes();assert hashlib.sha256(b).hexdigest()=='54334e879450822c7b329638ecc855db2534810dc4e10e3aa782797d0761985d'
n=struct.unpack_from('<I',b,12)[0];d=json.loads(b[20:20+n]);raw=b[n+28:]
def arr(i):
 a=d['accessors'][i];v=d['bufferViews'][a['bufferView']]
 return np.frombuffer(raw,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
R=256;atlas=np.zeros((R*2,R*3),np.uint8);profiles=[]
for name in ['carrack_sails_sail','carrack_sails_sailbright']:
 nd=next(x for x in d['nodes'] if x.get('name')==name);p=d['meshes'][nd['mesh']]['primitives'][0]
 xyz=arr(p['attributes']['POSITION']);idx=arr(p['indices']).reshape(-1,3)
 u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);tri=inv[idx]
 e=np.sort(np.concatenate((tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]])),axis=1);unique,counts=np.unique(e,axis=0,return_counts=True)
 nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
 assert nc==(5 if name=='carrack_sails_sail' else 1)
 for j in range(nc):
  points=u[labels==j];boundary=unique[(counts==1)&(labels[unique[:,0]]==j)]
  assert len(boundary)>0;tile=len(profiles);square=name=='carrack_sails_sail' and j<4
  assert not square or points[:,0].max()<1.24
  assert square or points[:,0].min()>1.24
  plane=[2,1] if square else [0,1];projected=points[:,plane]
  lo=projected.min(0)-.16;hi=projected.max(0)+.16
  # Pixel-center sampling consistent with texture UV mapping.
  xs=lo[0]+(np.arange(R)+.5)/R*(hi[0]-lo[0]);ys=lo[1]+(np.arange(R)+.5)/R*(hi[1]-lo[1])
  X,Y=np.meshgrid(xs,ys);dist=np.full((R,R),1e9)
  for ia,ib in boundary:
   a,c=u[ia,plane],u[ib,plane];v=c-a;den=float(v@v)
   t=np.clip(((X-a[0])*v[0]+(Y-a[1])*v[1])/max(den,1e-12),0,1)
   dst=(X-a[0]-t*v[0])**2+(Y-a[1]-t*v[1])**2
   dist=np.minimum(dist,dst)
  weight=np.exp(-dist/(.105**2))
  row,col=divmod(tile,3);atlas[row*R:(row+1)*R,col*R:(col+1)*R]=np.rint(weight*255).astype(np.uint8)
  profiles.append({'tile':tile,'node':name,'component':j,'square':square,'projected_bounds':[*lo.tolist(),*hi.tolist()],'source_min':points.min(0).tolist(),'source_max':points.max(0).tolist(),'boundary_edges':len(boundary)})
assert len(profiles)==6
Image.fromarray(atlas).save('edge_atlas.png');Path('edge_atlas_profile.json').write_text(json.dumps(profiles,indent=2)+'\n')
print(json.dumps(profiles))
