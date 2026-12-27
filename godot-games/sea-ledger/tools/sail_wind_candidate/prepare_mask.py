"""Private visual test only. Exact source hash guard + welded boundary masks."""
import hashlib,struct,json,sys
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
def git_blob(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def prepare(name):
 profile=json.loads(Path('profiles.json').read_text())['vessels'][name]
 src=Path(name+'.glb').read_bytes()
 assert git_blob(src)==profile['git_blob'] and hashlib.sha256(src).hexdigest()==profile['source_sha256']
 n=struct.unpack_from('<I',src,12)[0]; d=json.loads(src[20:20+n]); raw=bytearray(src[n+28:])
 def arr(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bytes(raw),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 report=[]; phase_id=0
 # Proven named sail seams/rigging/masts retained unchanged. Freeze sail vertices
 # in proximity to original rope/yard/seam source positions as extra restraint.
 anchors=[]
 for x in d['nodes']:
  nm=x.get('name','')
  if any(k in nm for k in ['_rigging_','_masts_','mizzen oak mast and lateen yard','mizzen ropes and rigging']):
   for p in d['meshes'][x['mesh']]['primitives']:anchors.extend(arr(p['attributes']['POSITION']))
 all_tree=cKDTree(np.asarray(anchors))
 for spec in profile['surfaces']:
  assert spec['status']=='EXACT_MASK_CANDIDATE'
  x=next(x for x in d['nodes'] if x.get('name')==spec['node']);assert x['mesh']==spec['mesh'] and not any(k in x for k in ['translation','rotation','scale','matrix'])
  p=d['meshes'][x['mesh']]['primitives'][spec['primitive']]
  assert d['materials'][p['material']]['name']==spec['material']
  xyz=arr(p['attributes']['POSITION']);idx=arr(p['indices']).reshape(-1,3)
  u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);uv=inv[idx];e=np.sort(np.concatenate((uv[:,[0,1]],uv[:,[1,2]],uv[:,[2,0]])),axis=1);un,ct=np.unique(e,axis=0,return_counts=True)
  nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
  assert nc==len(spec['components'])
  mask=np.zeros((len(u),4),np.float32)
  for j in range(nc):
   indices=np.where(labels==j)[0];q=u[indices];bd=np.unique(un[ct==1]);bd=bd[labels[bd]==j];assert len(bd)>0
   dist=cKDTree(u[bd]).query(q)[0]; edge_radius=max(np.ptp(q,axis=0))*0.15
   t=np.clip(dist/max(edge_radius,.001),0,1);t=t*t*(3-2*t)
   rigdist=all_tree.query(q)[0];r=np.clip((rigdist-.16)/.65,0,1);t*=r*r*(3-2*r)
   # Horizontal plane width principal component: derive broadside normal
   a=q[:,[0,2]];_,_,vh=np.linalg.svd(a-a.mean(0),full_matrices=False);norm=vh[-1]; norm*=1 if norm[np.argmax(abs(norm))]>=0 else -1
   # Source components in verified prior carrack audit: 299 grid=square, 210=lateen; caravel triangular 210.
   expected=spec['components'][j]
   assert expected['component']==j and expected['vertices']==len(q) and expected['boundary']==len(bd)
   kind=expected['style']
   mask[indices,0]=t;mask[indices,1:3]=norm*.5+.5;mask[indices,3]=(phase_id*.61803398875)%1
   phase_id+=1
   assert np.max(mask[bd,0])==0
   report.append(dict(node=spec['node'],component=j,style=kind,vertices=len(q),boundary=len(bd),movable=int(np.count_nonzero(t)),max_weight=float(t.max()),n=norm.tolist()))
  c=mask[inv].astype('<f4')
  # No index/position edit, only supplementary per-vertex shader metadata.
  while len(raw)%4:raw.append(0)
  v=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=c.nbytes,target=34962));raw.extend(c.tobytes())
  ai=len(d['accessors']);d['accessors'].append(dict(bufferView=v,componentType=5126,count=len(c),type='VEC4',min=c.min(0).tolist(),max=c.max(0).tolist()));p['attributes']['COLOR_0']=ai
 d['buffers'][0]['byteLength']=len(raw);j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);raw+=b'\0'*((-len(raw))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(raw))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(raw),0x004e4942)+raw
 assert hashlib.sha256(out).hexdigest()==profile['masked_sha256'], 'output candidate not byte-identical; keep HOLD'
 Path(name+'_wind_mask.glb').write_bytes(out);print(name,json.dumps(report));return report
if __name__=='__main__':
 names=json.loads(Path('profiles.json').read_text())['verified_native_fixture_ids']
 requested=sys.argv[1:] or names
 assert all(name in names for name in requested), 'HOLD: only exact verified IDs allowed'
 print(json.dumps({name:prepare(name) for name in requested},indent=2))
