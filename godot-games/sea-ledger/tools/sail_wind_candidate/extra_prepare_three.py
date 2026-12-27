"""Private visual test only. Exact source hash guard + welded boundary masks."""
import hashlib,struct,json,sys
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
def git_blob(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def prepare(name):
 profile=json.loads(Path('profiles_next.json').read_text())['vessels'][name]
 src=Path(name+'.glb').read_bytes()
 assert git_blob(src)==profile['git_blob']
 n=struct.unpack_from('<I',src,12)[0]; d=json.loads(src[20:20+n]); raw=bytearray(src[n+28:])
 def arr(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bytes(raw),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 report=[]; phase_id=0
 # Proven named sail seams/rigging/masts retained unchanged. Freeze sail vertices
 # in proximity to original rope/yard/seam source positions as extra restraint.
 anchors=[]; rigtri=[]
 for x in d['nodes']:
  nm=x.get('name','')
  if any(k in nm for k in ['_rigging_','_masts_']):
   for p in d['meshes'][x['mesh']]['primitives']:
    ap=arr(p['attributes']['POSITION']);anchors.extend(ap);rigtri.append(ap[arr(p['indices']).reshape(-1,3)])
 all_tree=cKDTree(np.asarray(anchors)); rtri=np.concatenate(rigtri).astype(float)
 # Exact point-to-triangle distance, including actual batten/yard edges and faces.
 def rig_distance(q):
  a,b,c=rtri[:,0],rtri[:,1],rtri[:,2];u=b-a;v=c-a;uu=(u*u).sum(1);vv=(v*v).sum(1);uv=(u*v).sum(1);den=uu*vv-uv*uv;out=[]
  for p in q:
   w=p-a;wu=(w*u).sum(1);wv=(w*v).sum(1);s0=(wu*vv-wv*uv)/np.maximum(den,1e-18);t0=(wv*uu-wu*uv)/np.maximum(den,1e-18);valid=(den>1e-18)&(s0>=0)&(t0>=0)&(s0+t0<=1);ds=np.full(len(a),np.inf);ds[valid]=np.linalg.norm(w[valid]-u[valid]*s0[valid,None]-v[valid]*t0[valid,None],axis=1)
   for aa,bb in [(a,b),(b,c),(c,a)]:
    dv=bb-aa;pt=p-aa;t=np.clip((pt*dv).sum(1)/np.maximum((dv*dv).sum(1),1e-18),0,1);ds=np.minimum(ds,np.linalg.norm(pt-dv*t[:,None],axis=1))
   out.append(ds.min())
  return np.array(out)
 for spec in profile['surfaces']:
  assert spec['status']=='EXACT_MASK_CANDIDATE'
  x=next(x for x in d['nodes'] if x.get('name')==spec['node']);assert x['mesh']==spec['mesh'] and not any(k in x for k in ['translation','rotation','scale','matrix'])
  p=d['meshes'][x['mesh']]['primitives'][spec['primitive']]
  assert d['materials'][p['material']]['name']==spec['material']
  xyz=arr(p['attributes']['POSITION']);idx=arr(p['indices']).reshape(-1,3)
  u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);uv=inv[idx];e=np.sort(np.concatenate((uv[:,[0,1]],uv[:,[1,2]],uv[:,[2,0]])),axis=1);un,ct=np.unique(e,axis=0,return_counts=True)
  nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
  mask=np.zeros((len(u),4),np.float32)
  for j in range(nc):
   indices=np.where(labels==j)[0];q=u[indices];bd=np.unique(un[ct==1]);bd=bd[labels[bd]==j];assert len(bd)>0
   dist=cKDTree(u[bd]).query(q)[0]; edge_radius=max(np.ptp(q,axis=0))*0.15
   t=np.clip(dist/max(edge_radius,.001),0,1);t=t*t*(3-2*t)
   rigdist=rig_distance(q);r=np.clip((rigdist-.16)/.65,0,1);t*=r*r*(3-2*r)
   # Horizontal plane width principal component: derive broadside normal
   a=q[:,[0,2]];_,_,vh=np.linalg.svd(a-a.mean(0),full_matrices=False);norm=vh[-1]; norm*=1 if norm[np.argmax(abs(norm))]>=0 else -1
   # Source components in verified prior carrack audit: 299 grid=square, 210=lateen; caravel triangular 210.
   kind='square' if len(q)==299 else 'lateen' if len(q)==210 else 'battened' if len(q)==209 and name=='treasure_ship' else 'HOLD'
   assert kind!='HOLD'
   mask[indices,0]=t;mask[indices,1:3]=norm*.5+.5;mask[indices,3]=(phase_id*.61803398875)%1
   phase_id+=1
   assert np.max(mask[bd,0])==0;assert not np.any(t[rigdist<=.16]);assert np.any(t>0)
   report.append(dict(node=spec['node'],component=j,style=kind,vertices=len(q),boundary=len(bd),movable=int(np.count_nonzero(t)),max_weight=float(t.max()),rig_surface_near=int(np.sum(rigdist<=.16)),rig_surface_min=float(rigdist.min()),rig_surface_max=float(rigdist.max()),n=norm.tolist()))
  c=mask[inv].astype('<f4')
  # No index/position edit, only supplementary per-vertex shader metadata.
  while len(raw)%4:raw.append(0)
  v=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=c.nbytes,target=34962));raw.extend(c.tobytes())
  ai=len(d['accessors']);d['accessors'].append(dict(bufferView=v,componentType=5126,count=len(c),type='VEC4',min=c.min(0).tolist(),max=c.max(0).tolist()));p['attributes']['COLOR_0']=ai
 d['buffers'][0]['byteLength']=len(raw);j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);raw+=b'\0'*((-len(raw))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(raw))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(raw),0x004e4942)+raw
 Path(name+'_wind_mask.glb').write_bytes(out);print(name,json.dumps(report));return report
if __name__=='__main__':
 print(json.dumps({name:prepare(name) for name in ['pattamar','chola_warship','treasure_ship']},indent=2))
