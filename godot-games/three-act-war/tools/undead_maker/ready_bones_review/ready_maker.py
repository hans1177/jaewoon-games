"""Append-only ready loops for exact two approved undead assets. No shared maker/runtime changes."""
import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent
GIT={'bones':'187d83e7d67b6a1a1d0b7cacc1cd496cae10cfbc','bone_shield':'5b661df4259adc2485115c3563815b5feea41589'}
def git(p): b=p.read_bytes();return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def read(p):
 raw=p.read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],n),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*np.dtype(dt).itemsize),np.dtype(dt).itemsize))
def mix(a,b,t):return Slerp([0,1],Rotation.from_quat([a,b]))([float(np.clip(t,0,1))]).as_quat()[0]
class Model:
 def __init__(self,name):
  self.name=name;self.path=R/(name+'_main.glb');assert git(self.path)==GIT[name];self.j,self.b=read(self.path);j,b=self.j,self.b;self.nd=j['nodes'];self.sk=j['skins'][0];self.names=[self.nd[i]['name']for i in self.sk['joints']];assert len(self.names)==69
  self.B={n['name']:i for i,n in enumerate(self.nd)};self.parents={c:i for i,n in enumerate(self.nd)for c in n.get('children',[])}
  p=j['meshes'][0]['primitives'][0];a=p['attributes'];self.v=ac(j,b,a['POSITION']);self.Q=ac(j,b,a['JOINTS_0']).astype(int);self.W=ac(j,b,a['WEIGHTS_0']);self.V=np.c_[self.v,np.ones(len(self.v))];self.ib=ac(j,b,self.sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
  self.used=np.unique(ac(j,b,p['indices']).ravel());self.dom=self.Q[np.arange(len(self.Q)),self.W.argmax(1)];self.dnames=np.array(self.names)[self.dom];self.feet=self.used[np.array([('foot' in n or 'ball' in n)for n in self.dnames[self.used]])];self.soles=self.feet[self.v[self.feet,1]<np.quantile(self.v[self.feet,1],.17)+.002];self.jidx={n:i for i,n in enumerate(self.names)};self.torso=self.used[np.isin(self.dnames[self.used],['pelvis','spine_01','spine_02','spine_03','neck_01','head'])]
  self.props={}
  for i,n in enumerate(self.nd):
   if i>=71 and n.get('mesh') is not None:
    p=j['meshes'][n['mesh']]['primitives'][0];self.props[n['name']]=ac(j,b,p['attributes']['POSITION'])
 def tracks(self,name):
  a=next(x for x in self.j['animations']if x['name']==name);out={}
  for c in a['channels']:
   s=a['samplers'][c['sampler']];x=ac(self.j,self.b,s['input']).ravel();y=ac(self.j,self.b,s['output']);k=(self.nd[c['target']['node']]['name'],c['target']['path']);out[k]=(x,y,Slerp(x,Rotation.from_quat(y))if k[1]=='rotation' and len(x)>1 else None)
  return out,max(float(x[0][-1])for x in out.values())
 def get(self,tr,key,when):
  n,p=key;default=self.nd[self.B[n]].get(p,[0,0,0,1]if p=='rotation'else [1,1,1]if p=='scale'else [0,0,0]); 
  if key not in tr:return np.asarray(default,float)
  x,y,s=tr[key];when=np.clip(when,x[0],x[-1]);return s([when]).as_quat()[0] if s else np.array([np.interp(when,x,y[:,k])for k in range(y.shape[1])])
 def fk(self,pose):
  cache={}
  def g(i):
   if i not in cache:
    n=self.nd[i];name=n['name'];M=np.eye(4);M[:3,:3]=Rotation.from_quat(pose.get((name,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix()*pose.get((name,'scale'),n.get('scale',[1,1,1]));M[:3,3]=pose.get((name,'translation'),n.get('translation',[0,0,0]));cache[i]=(g(self.parents[i]) if i in self.parents else np.eye(4))@M
   return cache[i]
  return np.array([g(i)for i in self.sk['joints']])
 def skin(self,pose):
  G=self.fk(pose);return np.einsum('nv,nvi->ni',self.W,np.einsum('nvij,nj->nvi',(G@self.ib)[self.Q],self.V))[:,:3],G
 def prop(self,pose,n):
  return self.props[n]@Rotation.from_quat(pose[n,'rotation']).as_matrix().T if False else (self.props[n]*pose[n,'scale'])@Rotation.from_quat(pose[n,'rotation']).as_matrix().T+pose[n,'translation']
 def base(self,tr,t):return {k:self.get(tr,k,t)for k in tr}
 def source_rank(self):
  # Shield readies from actual block pose with a raised shield, source equipment attachment tracks.
  # Score physical plate centroid above waist, nearest torso vertices; not a collision proof.
  if self.name=='bones':return 'idle',2.0,None
  tr,d=self.tracks('block');rank=[]
  for t in np.linspace(.10,.70,41):
   q=self.base(tr,t);P,G=self.skin(q);plate=self.prop(q,'shield_plate');cen=plate.mean(0);hand=G[self.jidx['hand_l'],:3,3]
   gap=cKDTree(P[self.torso]).query(plate[::3])[0];floor=plate[:,1].min();score=abs(cen[1]-1.18)*2+max(0,.035-gap.min())*10+max(0,.14-floor)*6+abs(np.linalg.norm(cen-hand)-.30)*.8
   rank.append((float(score),float(t),cen.tolist(),float(gap.min()),float(floor),float(np.linalg.norm(cen-hand))))
  rank.sort();return 'block',rank[0][1],rank[:5]
 def build(self):
  name,center,rank=self.source_rank();tr,d=self.tracks(name);idle,idur=self.tracks('idle');base=self.base(tr,center);bonekeys=[k for k in tr if k[0]in self.names];allkeys=list(tr);D=2.5;times=np.linspace(0,D,76);seq={k:[] for k in allkeys}
  # freeze true pelvis/lower joints, root. For upper movement use actual same-role source neighbourhood.
  # Sword uses idle blade stance and small local upper-body action source clash guarded offset (8%).
  clash=None
  if self.name=='bones':clash,clashd=self.tracks('clash')
  amp=.28 if self.name=='bones'else .018
  def frozen(k):
   n,p=k;return n=='pelvis' or any(s in n for s in ['thigh','calf','foot','ball','knee_h','ankle_h','hip_h','Root'])
  # actual feet lock: fixed base pose; translate pelvis once to actual sole surface contact.
  bp,BG=self.skin(base);floor=float(bp[self.used,1].min());dy=.004-floor;base['pelvis','translation']=base['pelvis','translation']+np.array([0,dy,0]);P0,G0=self.skin(base)
  for t in times:
   phase=center+amp*np.sin(2*np.pi*t/D);src=self.base(tr,phase);_,SG=self.skin(src);q={}
   for k in bonekeys:
    if frozen(k):q[k]=base[k].copy()
    elif self.name=='bones' and k[1]=='rotation' and k[0]in ['spine_01','spine_02','spine_03','clavicle_r','upperarm_r','lowerarm_r','hand_r','neck_01','head']:
     # Gentle alert guard accent: small local blend towards existing source clash pose; exact
     # source finger/weapon skin attachment retained. Periodic eased amplitude.
     w=.08*(.5-.5*np.cos(2*np.pi*t/D));q[k]=mix(src[k],self.get(clash,k,.25),w)
    else:q[k]=src[k].copy()
   # Shield plate & straps are root-relative rigid nodes. Rebase actual source world transforms
   # by exact left-hand FK delta after frozen pelvis/legs; keeps all three attachments registered.
   if self.props:
    NG=self.fk(q);h=self.jidx['hand_l'];M=NG[h]@np.linalg.inv(SG[h])
    for n in self.props:
     q[n,'translation']=(M@np.r_[src[n,'translation'],1])[:3]
     q[n,'rotation']=(Rotation.from_matrix(M[:3,:3])*Rotation.from_quat(src[n,'rotation'])).as_quat()
     q[n,'scale']=src[n,'scale'].copy()
   for k in allkeys:seq[k].append(q[k])
  seq={k:np.array(v)for k,v in seq.items()}
  for k,x in seq.items():
   if k[1]=='rotation':
    for i in range(1,len(x)):
     if x[i]@x[i-1]<0:x[i]*=-1
   x[-1]=x[0]
  # independently sample true floor/sole stability and equipment registration after interpolation.
  ip={k:Slerp(times,Rotation.from_quat(x))if k[1]=='rotation'else None for k,x in seq.items()}
  def sample(t):return {k:(s([t]).as_quat()[0]if s else np.array([np.interp(t,times,seq[k][:,i])for i in range(3)]))for k,s in ip.items()}
  P_ref,_=self.skin(sample(0));rows=[]
  for t in np.linspace(0,D,301):
   q=sample(t);P,G=self.skin(q);row={'t':float(t),'mesh_floor_mm':float(P[self.used,1].min()*1000),'sole_max_displacement_mm':float(np.max(np.linalg.norm(P[self.soles]-P_ref[self.soles],axis=1))*1000)}
   if self.props:
    plate=self.prop(q,'shield_plate');cen=plate.mean(0);hand=G[self.jidx['hand_l'],:3,3];row.update({'plate_min_floor_mm':float(plate[:,1].min()*1000),'plate_to_torso_vertex_gap_mm':float(cKDTree(P[self.torso]).query(plate[::3])[0].min()*1000),'plate_center_to_left_hand_mm':float(np.linalg.norm(cen-hand)*1000)})
   rows.append(row)
  ang={f'{n}:{p}':float(np.max((Rotation.from_quat(x[:-1]).inv()*Rotation.from_quat(x[1:])).magnitude()*180/np.pi/np.diff(times)))for (n,p),x in seq.items()if p=='rotation'};assert max(ang.values())<=200.0
  j,b=self.j,self.b;J=copy.deepcopy(j);BIN=bytearray(b)
  def arr(x,typ):
   x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
   if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
   J['accessors'].append(d);return i
  assert not any(a['name']=='ready'for a in J['animations']);A={'name':'ready','channels':[],'samplers':[]};it=arr(times,'SCALAR')
  for (n,p),x in seq.items():
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':self.B[n],'path':p}});A['samplers'].append({'input':it,'output':arr(x,'VEC4'if p=='rotation'else 'VEC3'),'interpolation':'LINEAR'})
  J['animations'].append(A);J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out=R/(self.name+'_ready.glb');out.write_bytes(raw);J2,BB=read(out);assert BB[:len(b)]==b;assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:-1]==j['animations'] and J2['accessors'][:len(j['accessors'])]==j['accessors'] and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
  receipt={'source_git':git(self.path),'source_sha256':hashlib.sha256(self.path.read_bytes()).hexdigest(),'candidate_git':git(out),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'reference_smooth_motion_git':'6a016474bde0255cc283c4121e75dd7abaf04b4d','existing_objects_original_binary_prefix_exact':True,'source_clip':name,'source_center_s':center,'source_phase_amp_s':amp,'source_block_rank':rank,'duration':D,'original_clip_count':len(j['animations']),'new_track_count':len(A['channels']),'max_rotation_deg_s':max(ang.values()),'loop_endpoint_arrays_exact':all(np.array_equal(x[0],x[-1])for x in seq.values()),'sole_displacement_max_mm':max(r['sole_max_displacement_mm']for r in rows),'mesh_floor_min_mm':min(r['mesh_floor_mm']for r in rows),'source_base_ground_offset_mm':dy*1000,'source_method':'role-specific existing main idle with 8% alert clash accent' if self.name=='bones' else 'actual main block frame selected by plate/contact metrics, same source small phase and rigid hand delta rebase of plate/straps, not proof of volumetric collision','rows_120hz':rows,'angular_speed_by_track':ang}
  (R/(self.name+'_ready_receipt.json')).write_text(json.dumps(receipt,indent=2));print({k:v for k,v in receipt.items()if k not in ['rows_120hz','angular_speed_by_track']},flush=True)
if __name__=='__main__':
 for n in GIT:Model(n).build()
