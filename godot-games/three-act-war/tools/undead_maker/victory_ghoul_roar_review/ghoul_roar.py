"""Append-only ready loops on exact current main character GLBs; no geometry or existing key edits."""
import json,struct,hashlib,copy,sys
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation as R,Slerp
def git(b): return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def read(p):
 raw=Path(p).read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];bv=j['bufferViews'][a['bufferView']];dt=np.dtype({5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]);k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],k),dtype=dt,buffer=b,offset=bv.get('byteOffset',0)+a.get('byteOffset',0),strides=(bv.get('byteStride',dt.itemsize*k),dt.itemsize)).copy()
def run(c):
 GIT={'zombie':'2ff24868783c7b73d7564653ac98fbf14aaed0fb','ghoul':'fd77a71f4f833b743ec15116be685f86ab836b99'}[c];src=Path(c+'.glb');assert git(src.read_bytes())==GIT
 j,b=read(src);assert not any(a['name']=='ready' for a in j['animations'])
 N=j['nodes'];nm={n['name']:i for i,n in enumerate(N)};sk=j['skins'][0];jn=sk['joints'];names=[N[i]['name']for i in jn];assert len(names)==69
 pmap={ch:i for i,n in enumerate(N)for ch in n.get('children',[])}
 pr=j['meshes'][0]['primitives'][0];att=pr['attributes'];v=ac(j,b,att['POSITION']).astype(float);Q=ac(j,b,att['JOINTS_0']).astype(int);W=ac(j,b,att['WEIGHTS_0']).astype(float);dom=Q[np.arange(len(Q)),W.argmax(1)];ib=ac(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float)
 feet={s:np.flatnonzero(np.isin(dom,[names.index('foot_'+s),names.index('ball_'+s)])) for s in ['l','r']}
 rootname=c+'_ground_correction'
 idle={};a=next(a for a in j['animations'] if a['name']=='idle')
 for ch in a['channels']:
  s=a['samplers'][ch['sampler']];t=ac(j,b,s['input']).ravel();y=ac(j,b,s['output']);name=N[ch['target']['node']]['name'];k=ch['target']['path']
  if k=='weights':y=y.reshape(len(t),-1)
  idle[name,k]=(t,y,Slerp(t,R.from_quat(y)) if k=='rotation' and len(t)>1 else None)
 def at(key,t,d):
  if key not in idle:return np.asarray(d,float)
  x,y,s=idle[key];t=np.clip(t,x[0],x[-1]);return s([t]).as_quat()[0] if s else np.array([np.interp(t,x,y[:,k]) for k in range(y.shape[1])])
 nr=[n for n in names if (n,'rotation')in idle];morph=np.array([ac(j,b,t['POSITION']) for t in pr.get('targets',[])])
 def pose(t):return {n:at((n,'rotation'),t,N[nm[n]].get('rotation',[0,0,0,1])) for n in nr},at(('pelvis','translation'),t,N[nm['pelvis']]['translation']),at((rootname,'translation'),t,[0,0,0]),at((c+'_mesh','weights'),t,np.zeros(len(morph)))
 def fk(q,p,r):
  cache={}
  def go(i):
   if i not in cache:
    n=N[i];name=n['name'];m=np.eye(4);m[:3,:3]=R.from_quat(q.get(name,n.get('rotation',[0,0,0,1]))).as_matrix()*np.asarray(n.get('scale',[1,1,1]));m[:3,3]=p if name=='pelvis' else r if name==rootname else n.get('translation',[0,0,0]);cache[i]=(go(pmap[i])if i in pmap else np.eye(4))@m
   return cache[i]
  return np.stack([go(i)for i in jn])
 def skin(q,p,r,m):
  V=np.c_[v+np.einsum('i,ijk->jk',m,morph) if len(morph) else v,np.ones(len(v))];return np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',(fk(q,p,r)@ib)[Q],V))[:,:3]
 def measure(P):return {s:float(P[idx,1].min()*1000)for s,idx in feet.items()}
 # Select a genuine idle pose with two nearest-equal soles. All leg/pelvis/rest root
 # channels are frozen there; new breath/alert movement is only above pelvis.
 ts=np.linspace(0,max(float(x[0][-1])for x in idle.values()),61);sc=[]
 for t in ts:
  q,p,r,m=pose(t);P=skin(q,p,r,m);f=measure(P);sc.append(abs(f['l']-f['r'])+max(0,min(f.values())-P[:,1].min()*1000)*2)
 t=float(ts[np.argmin(sc)]);q0,p0,r0,m0=pose(t);P0=skin(q0,p0,r0,m0);r0[1]+=.003-float(P0[:,1].min());P0=skin(q0,p0,r0,m0)
 # World-space pitch/roll/yaw perturbation relative to fixed idle orientation.
 # Different amplitudes: zombie slow hunched lift, ghoul lower predatory alert.
 # Periodic sin/cos fundamental, endpoint and velocity continuous.
 # New role-specific gesture based on exact idle pose and its world axes:
 # compressed anticipatory hunch -> neck/head recoil as fixed-jaw creature
 # raises its face -> brief hold -> settle. Not claimed to be source taunt.
 dur=2.4;T=np.linspace(0,dur,145,dtype=np.float32);qs=[]
 G0=fk(q0,p0,r0)
 sides={z:float(np.sign(G0[names.index('upperarm_'+z),0,3]-G0[names.index('pelvis'),0,3])) for z in ['l','r']}
 specs={'spine_01':(-6,0,0),'spine_02':(-8,0,0),'spine_03':(-8,0,0),'neck_01':(-18,0,0),'head':(-22,0,0)}
 for z,sign in sides.items():
  specs['clavicle_'+z]=(0,5*sign,0);specs['upperarm_'+z]=(8,24*sign,-5*sign);specs['lowerarm_'+z]=(-5,12*sign,0);specs['hand_'+z]=(4,8*sign,0)
 def smooth(u):
  u=np.clip(u,0,1);return u*u*(3-2*u)
 for tt in T:
  t1=float(tt)
  # Recoil peaks from .95–1.45 s; anticipation is gentle 0–.35 s.
  if t1<.35:amp=-.12*smooth(t1/.35)
  elif t1<.95:amp=-.12+1.12*smooth((t1-.35)/.60)
  elif t1<=1.45:amp=1
  else:amp=1-smooth((t1-1.45)/.95)
  q={k:a.copy()for k,a in q0.items()}
  for n,angles in specs.items():
   G=fk(q,p0,r0);P=G[jn.index(pmap[nm[n]]),:3,:3];q[n]=R.from_matrix(P.T@R.from_euler('xyz',np.asarray(angles)*amp,degrees=True).as_matrix()@P@R.from_quat(q[n]).as_matrix()).as_quat()
  qs.append(np.stack([q[n] for n in nr]))
 qs=np.array(qs,np.float32);qs[-1]=qs[0];pp=np.tile(p0,(len(T),1)).astype(np.float32);rr=np.tile(r0,(len(T),1)).astype(np.float32);mm=np.tile(m0,(len(T),1)).astype(np.float32)
 J=copy.deepcopy(j);BIN=bytearray(b)
 def arr(x,typ):
  x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
  if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
  J['accessors'].append(d);return i
 A={'name':'victory','channels':[],'samplers':[]};it=arr(T,'SCALAR')
 def channel(name,k,values,typ):
  A['channels'].append({'sampler':len(A['samplers']),'target':{'node':nm[name],'path':k}});A['samplers'].append({'input':it,'output':arr(values,typ),'interpolation':'LINEAR'})
 for i,n in enumerate(nr):channel(n,'rotation',qs[:,i],'VEC4')
 channel('pelvis','translation',pp,'VEC3');channel(rootname,'translation',rr,'VEC3')
 if len(morph):channel(c+'_mesh','weights',mm.ravel(),'SCALAR')
 J['animations'].append(A);BIN.extend(bytes(-len(BIN)%4));J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out=Path(c+'_roar_victory.glb');out.write_bytes(raw)
 J2,BB=read(out);assert BB[:len(b)]==b and all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:-1]==j['animations'] and J2['accessors'][:len(j['accessors'])]==j['accessors'] and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
 slerps=[Slerp(T,R.from_quat(qs[:,i]))for i in range(len(nr))]
 def audit(rate,geometry=False):
  tt=np.linspace(0,float(T[-1]),round(dur*rate)+1);qa=np.stack([s(tt).as_quat()for s in slerps],axis=1);maxrate=0;maxdelta=0
  for i in range(len(nr)):
   d=np.degrees((R.from_quat(qa[:-1,i]).inv()*R.from_quat(qa[1:,i])).magnitude());maxrate=max(maxrate,float((d/np.diff(tt)).max()));maxdelta=max(maxdelta,float(d.max()))
  a={'max_deg_s':maxrate,'max_delta_deg':maxdelta,'endpoint_quaternion_absdot_min':float(np.min(np.abs(np.sum(qa[0]*qa[-1],axis=1))))}
  if geometry:
   rows=[];Pfirst=None
   for k,ti in enumerate(tt):
    P=skin(dict(zip(nr,qa[k])),pp[0],rr[0],mm[0]);Pfirst=P if Pfirst is None else Pfirst
    rows.append({'t':float(ti),'min_y_mm':float(P[:,1].min()*1000),'feet':measure(P),'foot_max_displacement_mm':float(max(np.linalg.norm(P[idx]-Pfirst[idx],axis=1).max()*1000 for idx in feet.values()))})
   a.update(mesh_min_y_mm=min(r['min_y_mm']for r in rows),foot_max_displacement_mm=max(r['foot_max_displacement_mm']for r in rows),feet_min_max_mm={s:[min(r['feet'][s]for r in rows),max(r['feet'][s]for r in rows)] for s in feet},samples=rows)
  return a
 x30=audit(30);x120=audit(120,True);assert x30['max_deg_s']<=200 and x120['max_deg_s']<=200
 receipt={'unit':c,'source_git':GIT,'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'candidate_git':git(raw),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'original_mesh_rig_skin_material_clips_bin_prefix_exact':True,'duration_s':dur,'source_idle_seconds':t,'gesture':'new source-idle based recoil/roar, fixed jaw, no audio','world_axis_offsets_deg':specs,'fixed_lower_body':True,'source_baseline_feet_mm':measure(P0),'endpoint_exact_float32':bool(np.array_equal(qs[0],qs[-1])),'audit30':x30,'audit120':x120}
 Path(c+'_roar_victory_receipt.json').write_text(json.dumps(receipt,indent=2));print(c,{k:v for k,v in receipt.items() if k!='audit120'}, {k:v for k,v in x120.items() if k!='samples'},flush=True)
for c in sys.argv[1:] or ['ghoul']:run(c)
