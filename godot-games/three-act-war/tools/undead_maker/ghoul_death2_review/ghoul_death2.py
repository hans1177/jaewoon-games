"""Append only ghoul death2; source-derived unclothed action with eased hunch and final settle. No runtime edits."""
import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.interpolate import PchipInterpolator
R=Path(__file__).resolve().parent;MAIN=R/'ghoul_main.glb';SOURCE=R.parent/'soul-work/input/human_m.glb'
def git(p): b=p.read_bytes();return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def read(p):
 raw=p.read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],n),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',n*np.dtype(dt).itemsize),np.dtype(dt).itemsize))
assert git(MAIN)=='fd77a71f4f833b743ec15116be685f86ab836b99';assert git(SOURCE)=='8c4c5315a13498b591b8ce2ca5f348bae2566304'
j,b=read(MAIN);h,hb=read(SOURCE);nd=j['nodes'];hn=h['nodes'];sk=j['skins'][0];names=[nd[i]['name']for i in sk['joints']];assert len(names)==69;B={n['name']:i for i,n in enumerate(nd)};H={n['name']:i for i,n in enumerate(hn)};par={c:i for i,n in enumerate(nd)for c in n.get('children',[])}
pr=j['meshes'][0]['primitives'][0];a=pr['attributes'];v=ac(j,b,a['POSITION']);Q=ac(j,b,a['JOINTS_0']).astype(int);W=ac(j,b,a['WEIGHTS_0']);V=np.c_[v,np.ones(len(v))];ib=ac(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);dom=Q[np.arange(len(Q)),W.argmax(1)];namesa=np.array(names);used=np.unique(ac(j,b,pr['indices']).ravel());main_shape=namesa[dom]
groups={'torso':used[np.isin(main_shape[used],['pelvis','spine_01','spine_02','spine_03'])],'head':used[np.isin(main_shape[used],['head','neck_01'])],'hands':used[np.array([any(t in n for t in ['hand','index','thumb','middle','ring','pinky'])for n in main_shape[used]])],'feet':used[np.array([('foot' in n or 'ball' in n)for n in main_shape[used]])],'knees':used[np.array(['calf' in n or 'thigh' in n for n in main_shape[used]])]}
scale=nd[B['pelvis']]['translation'][1]/hn[H['pelvis']]['translation'][1]
def tr(d,b,A):
 out={}
 for c in A['channels']:
  s=A['samplers'][c['sampler']];x=ac(d,b,s['input']).ravel();y=ac(d,b,s['output']);name=d['nodes'][c['target']['node']]['name'];p=c['target']['path']
  if p in ['rotation','translation'] and name in B:out[name,p]=(x,y,Slerp(x,Rotation.from_quat(y))if p=='rotation' and len(x)>1 else None)
 return out,max(s[0][-1]for s in out.values())
def at(t,k,when,default):
 if k not in t:return np.asarray(default,float)
 x,y,s=t[k];when=np.clip(when,x[0],x[-1]);return s([when]).as_quat()[0] if s else np.array([np.interp(when,x,y[:,k])for k in range(y.shape[1])])
def mix(a,b,t):return Slerp([0,1],Rotation.from_quat([a,b]))([float(np.clip(t,0,1))]).as_quat()[0]
def sm(t):t=float(np.clip(t,0,1));return t*t*(3-2*t)
src,sd=tr(h,hb,next(x for x in h['animations']if x['name']=='die_front'));idle,idur=tr(j,b,next(x for x in j['animations']if x['name']=='idle'));N=[n for n in names if (n,'rotation')in src or (n,'rotation')in idle]
p0=np.asarray(nd[B['pelvis']]['translation']);hp0=np.asarray(hn[H['pelvis']]['translation']);idle_p=at(idle,('pelvis','translation'),0,p0)
def rest_rot(n):return nd[B[n]].get('rotation',[0,0,0,1])
def source_q(n,t):
 a=Rotation.from_quat(hn[H[n]].get('rotation',[0,0,0,1]));dst=Rotation.from_quat(rest_rot(n));rot=Rotation.from_quat(at(src,(n,'rotation'),t,a.as_quat()));return (dst*a.inv()*rot).as_quat()
def source_p(t):return p0+(at(src,('pelvis','translation'),t,hp0)-hp0)*scale
def fk(q,p):
 cache={}
 def g(i):
  if i not in cache:
   n=nd[i];name=n['name'];M=np.eye(4);M[:3,:3]=Rotation.from_quat(q.get(name,n.get('rotation',[0,0,0,1]))).as_matrix()*n.get('scale',[1,1,1]);M[:3,3]=p if name=='pelvis'else n.get('translation',[0,0,0]);cache[i]=(g(par[i]) if i in par else np.eye(4))@M
  return cache[i]
 return np.array([g(i)for i in sk['joints']])
def deform(q,p):G=fk(q,p);return np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',(G@ib)[Q],V))[:,:3]
D=2.30;T=np.linspace(0,D,70);motion_end=D-.15
# Role-specific hunch first from ghoul idle. Source die_front phase mapping chosen after start blend;
# independent sampled forward torso curl (positive local X) peaks during preparation.
timecurve=PchipInterpolator([.34,.70,1.22,1.78,motion_end],[.05,.22,.72,1.63,float(sd)])
Qseq={n:[] for n in N};Pseq=[];times=[]
for t in T:
 s=float(timecurve(np.clip(t,.34,motion_end)));times.append(s)
 startblend=sm(t/.34);curl=sm(t/.31)*(1-sm((t-.33)/.43));q={}
 for n in N:
  old=at(idle,(n,'rotation'),0,rest_rot(n));target=source_q(n,s)
  if n in ['spine_01','spine_02','spine_03','neck_01','head']:
   d={'spine_01':11,'spine_02':10,'spine_03':6,'neck_01':10,'head':7}[n]
   target=(Rotation.from_quat(target)*Rotation.from_euler('x',d*curl,degrees=True)).as_quat()
  q[n]=mix(old,target,startblend)
 p=(1-startblend)*idle_p+startblend*source_p(s)
 # Limit horizontal displacement to source-derived contact stage rather than long flight.
 d=p[[0,2]]-idle_p[[0,2]];p[[0,2]]=idle_p[[0,2]]+d*min(1,.75/max(np.linalg.norm(d),1e-9))
 for n in N:Qseq[n].append(q[n])
 Pseq.append(p)
Qseq={n:np.array(q)for n,q in Qseq.items()};Pseq=np.array(Pseq)
# Phase retiming already smooth; safeguard actual 30fps delta cap, then final .15s slow hold.
# Shape-preserving exact last orientation from original source only if cap allows. No old channels touched.
cap=12.8;caps=0
for n,q in Qseq.items():
 for i in range(1,len(q)):
  d=(Rotation.from_quat(q[i-1]).inv()*Rotation.from_quat(q[i])).magnitude()*180/np.pi
  if d>cap:q[i]=mix(q[i-1],q[i],cap/d);caps+=1
 for i in range(1,len(q)):
  if q[i]@q[i-1]<0:q[i]*=-1
# Single bounded late contact correction from actual original mesh terminal pose search. No model change.
settle=json.loads((R/'settle_probe.json').read_text());post_caps=0
for e in settle['edits']:
 n=e['joint'];axis=np.array(e['parent_local_axis']);d=e['degrees']
 for i,t in enumerate(T):
  alpha=sm((float(t)-.92)/(motion_end-.92));Qseq[n][i]=(Rotation.from_rotvec(axis*np.deg2rad(d)*alpha)*Rotation.from_quat(Qseq[n][i])).as_quat()
for n,q in Qseq.items():
 for i in range(1,len(q)):
  d=(Rotation.from_quat(q[i-1]).inv()*Rotation.from_quat(q[i])).magnitude()*180/np.pi
  if d>cap:q[i]=mix(q[i-1],q[i],cap/d);post_caps+=1
  if q[i]@q[i-1]<0:q[i]*=-1
# Continuous 60Hz true skin floor correction using unchanged mesh and all vertices. No morph activated:
# old death underbody channels preserved exactly but are not valid automatically for new forward pose.
ip={n:Slerp(T,Rotation.from_quat(q))for n,q in Qseq.items()};T2=np.linspace(0,D,139);PP=[];rows=[]
for t in T2:
 q={n:ip[n]([t]).as_quat()[0]for n in N};p=np.array([np.interp(t,T,Pseq[:,k])for k in range(3)]);P=deform(q,p);dy=.004-P[used,1].min();PP.append([0,dy,0]);P[:,1]+=dy
 row={'t':float(t),'floor_mm':float(P[used,1].min()*1000),'root_y_mm':float(dy*1000)};row.update({k+'_floor_mm':float(P[x,1].min()*1000)for k,x in groups.items()});rows.append(row)
# append only
J=copy.deepcopy(j);BIN=bytearray(b)
def arr(x,typ):
 x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(d);return i
assert not any(x['name']=='death2'for x in J['animations']);A={'name':'death2','channels':[],'samplers':[]};it=arr(T,'SCALAR')
def add(node,path,tt,v,typ):A['channels'].append({'sampler':len(A['samplers']),'target':{'node':node,'path':path}});A['samplers'].append({'input':tt,'output':arr(v,typ),'interpolation':'LINEAR'})
for n,q in Qseq.items():add(B[n],'rotation',it,q,'VEC4')
add(B['pelvis'],'translation',it,Pseq,'VEC3');add(71,'translation',arr(T2,'SCALAR'),PP,'VEC3')
# zero existing morph targets in new clip so running prior attack/death cannot leak into death2; old target arrays preserved
add(70,'weights',it,np.zeros((len(T)*len(j['meshes'][0]['weights']),1)),'SCALAR')
J['animations'].append(A);J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out=R/'ghoul_death2_candidate.glb';out.write_bytes(raw)
J2,BB=read(out);assert BB[:len(b)]==b;assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:len(j['animations'])]==j['animations'] and J2['accessors'][:len(j['accessors'])]==j['accessors'] and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
angles={n:float(np.max((Rotation.from_quat(q[:-1]).inv()*Rotation.from_quat(q[1:])).magnitude()*180/np.pi))for n,q in Qseq.items()};assert max(angles.values())<=13.;rec={'source_git':git(MAIN),'source_sha256':hashlib.sha256(MAIN.read_bytes()).hexdigest(),'human_source_git':git(SOURCE),'reference_death_clips_git':'33675b235d3c49abb1cdd0839b9778703ee06de8','reference_note':'Reviewed exact current director PCHIP front() helper, no soften() present. New role-specific source die_front temporal easing with preparatory ghoul idle hunch, not generic helper rewrite.','candidate_git':git(out),'candidate_sha256':hashlib.sha256(raw).hexdigest(),'existing_json_objects_original_binary_prefix_exact':True,'duration':D,'tracks':len(A['channels']),'max_deg_30fps':max(angles.values()),'max_deg_per_s':max(angles.values())*30,'cap_limited_keys':caps,'post_contact_cap_limited_keys':post_caps,'settle_probe':settle,'phase_curve_source_s':times,'morph_reset':'Only new death2 zeros all existing morph weights; no model edits.','end_pose':rows[-1],'floor_samples':rows,'angles':angles}
(R/'ghoul_death2_receipt.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k not in ['floor_samples','angles','phase_curve_source_s']})
