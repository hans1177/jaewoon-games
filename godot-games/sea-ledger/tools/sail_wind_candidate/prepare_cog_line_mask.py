"""Exact source-only sail flutter mask candidate for two named vessel models. No original attribute replaced."""
from pathlib import Path
import hashlib,struct,json,copy
import numpy as np
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree
def git_blob(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def prepare(name):
 profile=json.loads(Path('cog_line_profiles.json').read_text())['vessels'][name]
 src=Path(name+'.glb').read_bytes()
 assert git_blob(src)==profile['git_blob'] and hashlib.sha256(src).hexdigest()==profile['source_sha256']
 n=struct.unpack_from('<I',src,12)[0];d=json.loads(src[20:20+n]);orig=copy.deepcopy(d);raw=bytearray(src[n+28:]);original_raw=bytes(raw)
 def arr(i):
  a=d['accessors'][i];v=d['bufferViews'][a['bufferView']];return np.frombuffer(bytes(raw),dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*({'VEC3':3,'SCALAR':1,'VEC4':4}[a['type']]),offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(a['count'],-1)
 assert len(d['nodes'][0].get('children',[]))==len(d['nodes'])-1 and not any(k in d['nodes'][0] for k in ['translation','rotation','scale','matrix'])
 anchor_positions=[];anchor_names=[]
 for x in d['nodes']:
  nm=x.get('name','')
  if any(k in nm for k in ['_rigging_','_masts_']):
   assert not any(k in x for k in ['translation','rotation','scale','matrix'])
   for p in d['meshes'][x['mesh']]['primitives']:anchor_positions.extend(arr(p['attributes']['POSITION']))
   anchor_names.append(nm)
 assert anchor_positions
 tree=cKDTree(np.asarray(anchor_positions));report=[];phase_id=0;changed=[];cpu_peak=0.;cpu_anchor_max=0.;cpu_calm_max=0.;cpu_reversal=0.;all_triangles=sum(len(arr(p['indices']))//3 for m in d['meshes'] for p in m['primitives'])
 for spec in profile['surfaces']:
  x=next(x for x in d['nodes'] if x.get('name')==spec['node']);assert x['mesh']==spec['mesh'] and not any(k in x for k in ['translation','rotation','scale','matrix'])
  p=d['meshes'][x['mesh']]['primitives'][spec['primitive']]
  assert d['materials'][p['material']]['name']==spec['material']
  assert 'COLOR_0' not in p['attributes']
  xyz=arr(p['attributes']['POSITION']);idx=arr(p['indices']).reshape(-1,3)
  u,inv=np.unique(np.round(xyz,4),axis=0,return_inverse=True);uv=inv[idx]
  e=np.sort(np.concatenate((uv[:,[0,1]],uv[:,[1,2]],uv[:,[2,0]])),axis=1);un,ct=np.unique(e,axis=0,return_counts=True)
  assert np.max(ct)<=2
  nc,labels=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(u),len(u))),directed=False)
  assert sorted(np.bincount(labels))==sorted(spec['topology'])
  mask=np.zeros((len(u),4),np.float32)
  for j in range(nc):
   indices=np.where(labels==j)[0];q=u[indices];bd=np.unique(un[ct==1]);bd=bd[labels[bd]==j];assert len(bd)>0
   dist=cKDTree(u[bd]).query(q)[0];edge_radius=max(np.ptp(q,axis=0))*.15
   t=np.clip(dist/max(edge_radius,.001),0,1);t=t*t*(3-2*t)
   rigdist=tree.query(q)[0];r=np.clip((rigdist-.16)/.65,0,1);t*=r*r*(3-2*r)
   a=q[:,[0,2]];_,_,vh=np.linalg.svd(a-a.mean(0),full_matrices=False);norm=vh[-1];norm*=1 if norm[np.argmax(abs(norm))]>=0 else -1
   kind='square_grid' if len(q)==299 else 'fore_aft_triangle' if len(q)==210 else 'HOLD';assert kind!='HOLD'
   mask[indices,0]=t;mask[indices,1:3]=norm*.5+.5;mask[indices,3]=(phase_id*.61803398875)%1
   phase_id+=1
   assert np.max(mask[bd,0])==0;assert np.count_nonzero(t)>0
   report.append(dict(node=spec['node'],component=j,topology=kind,vertices=len(q),boundary=len(bd),zero_mask=int(np.count_nonzero(t==0)),movable=int(np.count_nonzero(t)),max_weight=float(t.max()),normal=norm.tolist(),source_bounds=[q.min(0).tolist(),q.max(0).tolist()]))
  c=mask[inv].astype('<f4')
  axis=c[:,1:3].astype(float)*2.-1.;axis/=np.linalg.norm(axis,axis=1)[:,None];phase=c[:,3]*2*np.pi
  def delta(t,strength,wind,reduced=False):
   w=np.asarray(wind,dtype=float)+np.array([1e-5,0]);w=w/np.linalg.norm(w);alignment=axis@w
   gust=.68+.22*np.sin(t*.87+phase)+.1*np.sin(t*1.63+phase*1.7)
   ripple=.72*np.sin(t*2.2+phase+xyz[:,1]*.6)+.28*np.sin(t*3.85+phase+np.sum(xyz[:,[0,2]]*axis,axis=1)*.8)
   amount=(0. if reduced else strength)*c[:,0]*alignment*gust*(.52+.48*ripple)*.92
   return axis*amount[:,None]
  for t in np.linspace(0,12,49):
   d1=delta(t,1,[.8,.6]);d2=delta(t,1,[-.8,-.6])
   cpu_peak=max(cpu_peak,float(np.linalg.norm(d1,axis=1).max()))
   cpu_anchor_max=max(cpu_anchor_max,float(np.abs(d1[c[:,0]==0]).max()))
   cpu_calm_max=max(cpu_calm_max,float(np.abs(delta(t,0,[.8,.6])).max()),float(np.abs(delta(t,1,[.8,.6],True)).max()))
   cpu_reversal=max(cpu_reversal,float(np.abs(d1+d2).max()))
  while len(raw)%4:raw.append(0)
  v=len(d['bufferViews']);d['bufferViews'].append(dict(buffer=0,byteOffset=len(raw),byteLength=c.nbytes,target=34962));raw.extend(c.tobytes())
  ai=len(d['accessors']);d['accessors'].append(dict(bufferView=v,componentType=5126,count=len(c),type='VEC4',min=c.min(0).tolist(),max=c.max(0).tolist()));p['attributes']['COLOR_0']=ai;changed.append((spec['mesh'],spec['primitive'],ai))
 # Compare exact original decoded metadata and raw byte preservation after removing only appended COLOR attribute.
 revert=copy.deepcopy(d)
 for mi,pi,ai in changed:assert revert['meshes'][mi]['primitives'][pi]['attributes'].pop('COLOR_0')==ai
 revert['bufferViews']=revert['bufferViews'][:len(orig['bufferViews'])];revert['accessors']=revert['accessors'][:len(orig['accessors'])]
 assert revert==orig and bytes(raw[:len(original_raw)])==original_raw
 assert cpu_anchor_max==cpu_calm_max==0. and cpu_reversal<.0001
 d['buffers'][0]['byteLength']=len(raw);j=json.dumps(d,separators=(',',':')).encode();j+=b' '*((-len(j))%4);raw+=b'\0'*((-len(raw))%4)
 out=struct.pack('<4sII',b'glTF',2,12+8+len(j)+8+len(raw))+struct.pack('<II',len(j),0x4e4f534a)+j+struct.pack('<II',len(raw),0x004e4942)+raw
 Path(name+'_wind_mask.glb').write_bytes(out)
 return {'source_git_blob':git_blob(src),'source_sha256':hashlib.sha256(src).hexdigest(),'candidate_sha256':hashlib.sha256(out).hexdigest(),'source_meshes':len(orig['meshes']),'source_triangles':all_triangles,'only_COLOR_0_added_to_exact_cloth':len(changed),'original_json_equal_after_remove_added_attributes':True,'original_binary_prefix_exact':True,'anchor_nodes':anchor_names,'anchor_positions':len(anchor_positions),'components':report,'cpu_phase_checks':49,'cpu_peak_displacement':cpu_peak,'cpu_anchor_max_displacement':cpu_anchor_max,'cpu_calm_and_reduced_max_displacement':cpu_calm_max,'cpu_reversal_residual':cpu_reversal}
if __name__=='__main__':
 result={name:prepare(name) for name in ['cog','ship_of_line']};Path('raw_cog_line_receipt.json').write_text(json.dumps(result,indent=2))
 for k,v in result.items():print(k,'meshes',v['source_meshes'],'triangles',v['source_triangles'],'sails',len(v['components']),'anchor',sum(c['zero_mask'] for c in v['components']),'vertices',sum(c['vertices'] for c in v['components']),'peak',v['cpu_peak_displacement'],'reversal',v['cpu_reversal_residual'])
