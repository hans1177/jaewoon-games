import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
EXACT={
'fluyt':('eff415eef59c9220b3a9d7046f4555dbff1456db',{9:('fluyt cloth','fluyt cloth',[54,54,37]),10:('fluyt stripe','fluyt stripe',[54])}),
'junk':('61866f605b149247dd427d56f7ee54526a2a6fc9',{8:('junk red','junk red',[8,64]),10:('junk linen','junk linen',[64])}),
'galley':('f0d0ca2721ec4c1e5f5ad906dd2d8cb88bacf5f8',{6:('galley linen','galley linen',[37,37])}),
'xebec':('0cd4b18e774652ee082ab4a352b8fbddb1771306',{8:('xebec cloth','xebec cloth',[37,37]),10:('xebec stripe','xebec stripe',[37])}),
}
OUTPUT={'fluyt':'be4be5b64ed04f1af8081445cfa6becc8f2d31c762d0a7490ac0746e4e31338f','junk':'08c55c56c046fddb20f396a60a5397d1ba36854dc6a25a41ffa341e02caa10ff','galley':'8676b22fc4df705a7bb29b42cefadcb38f5e6b32c0821a5c17f09aa5914af903','xebec':'45211036d5825735fbcb785577a286dd48b1904070104350003f09a6b5c76e54'}
def gitblob(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def prepare(name):
 expected,specs=EXACT[name];src=Path(name+'.glb').read_bytes();assert gitblob(src)==expected
 n=struct.unpack_from('<I',src,12)[0];d=json.loads(src[20:20+n]);raw=bytearray(src[n+28:]);active=set(d['scenes'][d.get('scene',0)]['nodes']);assert set(specs)<=active
 def arr(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bytes(raw),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 def append(a,kind,component,target):
  while len(raw)%4:raw.append(0)
  v=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=a.nbytes,target=target));raw.extend(a.tobytes())
  acc=len(d['accessors']);d['accessors'].append(dict(bufferView=v,componentType=component,count=len(a),type=kind));return acc
 anchor=[]
 for i in active-set(specs):
  x=d['nodes'][i]
  for p in d['meshes'][x['mesh']]['primitives']:
   q=arr(p['attributes']['POSITION']).copy()
   if 'scale' in x:q*=np.array(x['scale'])
   if 'translation' in x:q+=np.array(x['translation'])
   assert not any(k in x for k in ('matrix','rotation'))
   anchor.extend(q)
 tree=cKDTree(np.array(anchor));results=[];phase_id=0
 for i,(node,material,expected_sizes) in specs.items():
  x=d['nodes'][i];assert x['name']==node and x['mesh']==i and not any(k in x for k in ('scale','rotation','translation','matrix'))
  m=d['meshes'][i];p=m['primitives'][0];assert d['materials'][p['material']]['name']==material
  assert set(p['attributes'])=={'POSITION','NORMAL'}
  xyz=arr(p['attributes']['POSITION']);idx=arr(p['indices']).reshape(-1,3)
  u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);uv=inv[idx]
  e=np.sort(np.concatenate((uv[:,[0,1]],uv[:,[1,2]],uv[:,[2,0]])),axis=1);un,ct=np.unique(e,axis=0,return_counts=True)
  nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
  assert [int(np.count_nonzero(labels==j)) for j in range(nc)]==expected_sizes
  mask=np.zeros((len(u),4),np.float32);cloth_components=[];held_components=[]
  for j in range(nc):
   q=u[labels==j];loc=np.where(labels==j)[0];bd=np.unique(un[(ct!=2)|(un[:,0]==un[:,1])]);bd=bd[labels[bd]==j]
   if name=='junk' and i==8 and j==0:
    assert len(q)==8 and len(bd)==0;held_components.append(j);continue
   assert len(bd)>0
   dist=cKDTree(u[bd]).query(q)[0];t=np.clip(dist/(max(np.ptp(q,axis=0))*.17),0,1);t=t*t*(3-2*t)
   prox=tree.query(q)[0];r=np.clip((prox-.035)/.24,0,1);t*=r*r*(3-2*r)
   a=q[:,[0,2]];_,_,vh=np.linalg.svd(a-a.mean(0),full_matrices=False);norm=vh[-1];norm*=1 if norm[np.argmax(abs(norm))]>=0 else -1
   mask[loc,0]=t;mask[loc,1:3]=norm*.5+.5;mask[loc,3]=(phase_id*.61803398875)%1;phase_id+=1
   assert np.max(mask[bd,0])==0 and np.count_nonzero(t)>0
   cloth_components.append(j);results.append(dict(node=node,component=j,welded_vertices=len(q),fixed=int(np.count_nonzero(t==0)),movable=int(np.count_nonzero(t)),boundary_nonmanifold=len(bd),normal=norm.tolist()))
  color=mask[inv].astype('<f4')
  acol=append(color,'VEC4',5126,34962)
  new=copy.deepcopy(p);new['attributes']['COLOR_0']=acol
  if held_components:
   tri_labels=labels[uv[:,0]];assert np.all(labels[uv]==tri_labels[:,None])
   yes=np.isin(tri_labels,cloth_components);no=np.isin(tri_labels,held_components);assert np.all(yes^no)
   new['indices']=append(idx[yes].reshape(-1).astype('<u4'),'SCALAR',5125,34963)
   preserved=copy.deepcopy(p);preserved['indices']=append(idx[no].reshape(-1).astype('<u4'),'SCALAR',5125,34963)
   m['primitives']=[new,preserved]
  else:m['primitives']=[new]
 d['buffers'][0]['byteLength']=len(raw);j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);raw+=b'\0'*((-len(raw))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(raw))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(raw),0x004e4942)+raw
 assert hashlib.sha256(out).hexdigest()==OUTPUT[name]
 Path(name+'_wind_mask.glb').write_bytes(out)
 print(name,'SHA256',hashlib.sha256(out).hexdigest(),json.dumps(results))
 return dict(source_sha256=hashlib.sha256(src).hexdigest(),masked_sha256=hashlib.sha256(out).hexdigest(),git_blob=expected,active_nodes=sorted(active),cloth=results)
if __name__=='__main__':
 reports={n:prepare(n) for n in EXACT};Path('unknown_mask_report.json').write_text(json.dumps(reports,indent=2))
