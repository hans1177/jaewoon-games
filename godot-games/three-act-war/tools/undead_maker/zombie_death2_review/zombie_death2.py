"""Zombie source-derived kneel then forward slump, append-only review clip."""
import json,struct,hashlib,copy,sys
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation,Slerp
R=Path(__file__).resolve().parent
MAIN=R.parent/'zombie-main-fix/zombie_back_weights.glb'
SRC=R.parent/'soul-work/input/human_m.glb'
EXPECTED='78643bb264c62490397a07258016b7e72d544d8d1e178eee71e0035ac0fdf93a'
GIT='2ff24868783c7b73d7564653ac98fbf14aaed0fb'
def git(raw):return hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest()
def read(path):
 raw=path.read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];bv=j['bufferViews'][a['bufferView']];dt=np.dtype({5126:'<f4',5123:'<u2',5121:'u1',5125:'<u4'}[a['componentType']]);k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.ndarray((a['count'],k),dtype=dt,buffer=b,offset=bv.get('byteOffset',0)+a.get('byteOffset',0),strides=(bv.get('byteStride',dt.itemsize*k),dt.itemsize)).copy()
assert hashlib.sha256(MAIN.read_bytes()).hexdigest()==EXPECTED and git(MAIN.read_bytes())==GIT
assert git(SRC.read_bytes())=='8c4c5315a13498b591b8ce2ca5f348bae2566304'
j,b=read(MAIN);h,hb=read(SRC);N=j['nodes'];H=h['nodes'];nm={x['name']:i for i,x in enumerate(N)};hm={x['name']:i for i,x in enumerate(H)}
assert not any(x['name']=='death2' for x in j['animations'])
sk=j['skins'][0];jn=sk['joints'];names=[N[i]['name']for i in jn];assert len(names)==69 and names==[H[i]['name']for i in h['skins'][0]['joints']]
pr=j['meshes'][0]['primitives'][0];att=pr['attributes'];v=ac(j,b,att['POSITION']).astype(float);Q=ac(j,b,att['JOINTS_0']).astype(int);W=ac(j,b,att['WEIGHTS_0']).astype(float);V=np.c_[v,np.ones(len(v))];ib=ac(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1).astype(float);bind=np.linalg.inv(ib);parent={c:i for i,n in enumerate(N)for c in n.get('children',[])};dom=Q[np.arange(len(Q)),W.argmax(1)];joint_id={n:i for i,n in enumerate(names)}
def tracks(J,B,a_name):
 a=next(x for x in J['animations']if x['name']==a_name);out={}
 for c in a['channels']:
  s=a['samplers'][c['sampler']];x=ac(J,B,s['input']).ravel();y=ac(J,B,s['output']);k=c['target']['path'];name=J['nodes'][c['target']['node']]['name'];out[name,k]=(x,y,Slerp(x,Rotation.from_quat(y))if k=='rotation'and len(x)>1 else None)
 return out,max(float(x[0][-1])for x in out.values())
def at(tr,key,t,default):
 if key not in tr:return np.array(default,float)
 x,y,s=tr[key];t=np.clip(t,x[0],x[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,x,y[:,k])for k in range(y.shape[1])])
source,sd=tracks(h,hb,'die_front');idle,idd=tracks(j,b,'idle')
rot_names=sorted([n for n in names if(n,'rotation')in source],key=lambda n:nm[n]);assert len(rot_names)>20
# Exact existing idle start sampled at t=.12s; source die_front contains a measured
# knees-down stage (~.38-.80 source seconds) then forward collapse. No new bones.
idle_t=.12
idle_q=np.array([at(idle,(n,'rotation'),idle_t,N[nm[n]].get('rotation',[0,0,0,1]))for n in rot_names])
idle_p=at(idle,('pelvis','translation'),idle_t,N[nm['pelvis']]['translation'])
idle_root=at(idle,('zombie_ground_correction','translation'),idle_t,[0,0,0]);idle_p=idle_p+idle_root
def sp(t):
 q=np.array([at(source,(n,'rotation'),t,H[hm[n]].get('rotation',[0,0,0,1]))for n in rot_names]);p=at(source,('pelvis','translation'),t,H[hm['pelvis']]['translation']);return q,p
qs0,ps0=sp(0)
# Source-defined initial pose bridge, then explicit kneel/front-collapse role pacing.
# Desired time map is smooth monotonic PCHIP, as in read-only death_clips.py.
# Final phase is deliberately slower than source; 0.15 s exact terminal settle.
st=np.linspace(0,sd,int(round(sd*120))+1);desired=PchipInterpolator([0,.15,.40,.8,1.25,sd],[.32,.50,.90,1.24,1.94,2.22])(st)
bridge=np.linspace(0,.32,40)[:-1]
pathq=[];pathp=[];desired_t=[];src_times=[]
for t in bridge:
 u=t/.32;ease=u*u*(3-2*u);q=np.array([Slerp([0,1],Rotation.from_quat([a,z]))([ease]).as_quat()[0]for a,z in zip(idle_q,qs0)]);p=(1-ease)*idle_p+ease*ps0
 pathq.append(q);pathp.append(p);desired_t.append(t);src_times.append(-1.)
for t,dt in zip(st,desired):
 q,p=sp(t);pathq.append(q);pathp.append(p);desired_t.append(float(dt));src_times.append(float(t))
pathq=np.array(pathq);pathp=np.array(pathp);desired_t=np.asarray(desired_t)
# Rotation geodesic per-step. Preserve every source pose and use speed-limited
# retiming, not clamping or rewriting source rotation values.
qd=np.degrees(2*np.arccos(np.clip(np.abs(np.sum(pathq[1:]*pathq[:-1],axis=2)),-1,1))).max(1);lower=qd/365.;want=np.diff(desired_t)
move=2.22
assert lower.sum()<move,(lower.sum(),move)
lo,hi=0.,2.
while np.maximum(lower,hi*want).sum()<move:hi*=2
for _ in range(80):
 m=(lo+hi)/2
 if np.maximum(lower,m*want).sum()>move:hi=m
 else:lo=m
times=np.r_[0,np.cumsum(np.maximum(lower,lo*want))];times[-1]=move
assert np.all(np.diff(times)>0)
duration=2.4
sample=np.linspace(0,duration,int(round(duration*60))+1);qout=np.array([Slerp(times,Rotation.from_quat(pathq[:,k]))(np.minimum(sample,move)).as_quat()for k in range(len(rot_names))]);pout=np.stack([np.interp(np.minimum(sample,move),times,pathp[:,k])for k in range(3)],axis=1)
# Keep horizontal authored source displacement; 0 initial discontinuity and local
# displacement bounded by existing source front fall. Ground track explicit reset.
def fk(q,p,root):
 gcache={};qmap=dict(zip(rot_names,q))
 def g(i):
  if i not in gcache:
   no=N[i];name=no['name'];m=np.eye(4);m[:3,:3]=Rotation.from_quat(qmap.get(name,no.get('rotation',[0,0,0,1]))).as_matrix()*np.array(no.get('scale',[1,1,1]));m[:3,3]=p if name=='pelvis'else root if name=='zombie_ground_correction'else no.get('translation',[0,0,0]);gcache[i]=(g(parent[i])if i in parent else np.eye(4))@m
  return gcache[i]
 return np.stack([g(i)for i in jn])
morph=np.array([ac(j,b,t['POSITION'])for t in pr.get('targets',[])])
def deform(G,weights=None):
 Vx=V if weights is None else np.c_[v+np.einsum('i,ijk->jk',weights,morph),np.ones(len(v))]
 return np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',(G@ib)[Q],Vx))[:,:3]
# One bounded actual-skin contact correction. Existing three garment shape
# targets only; no new target or mesh data. Measured source phase optimization
# gives small world pitch offsets as posture settles. Mid kneel skirt limitation
# remains review HOLD (some lowest garment vertices have zero existing morph).
adjust=['pelvis','thigh_l','thigh_r','spine_03','neck_01','upperarm_l','upperarm_r']
kneel_ed=np.array([.147,-.065,.174,0,0,0,0,.35,.35,.35])
final_ed=np.array([1.431,2.93,-3.282,3.104,.803,0,5.702,.457,.459,.459])
key_t=np.array([0,.55,1.,1.34,1.60,2.22,2.4])
key_v=np.stack([np.zeros(10),np.zeros(10),kneel_ed,kneel_ed,np.zeros(10),final_ed,final_ed])
def ease_ed(t):
 t=min(float(t),2.22);k=min(max(np.searchsorted(key_t,t,side='right')-1,0),len(key_t)-2);u=(t-key_t[k])/(key_t[k+1]-key_t[k]);u=u*u*(3-2*u);return (1-u)*key_v[k]+u*key_v[k+1]
morph_w=[]
for k,t in enumerate(sample):
 ed=ease_ed(t);q=qout[:,k].copy();p=pout[k]
 for n,a0 in zip(adjust,ed[:7]):
  if abs(a0)<1e-10:continue
  G=fk(q,p,np.zeros(3));P=G[jn.index(parent[nm[n]]),:3,:3];i=rot_names.index(n);q[i]=Rotation.from_matrix(P.T@Rotation.from_euler('x',a0,degrees=True).as_matrix()@P@Rotation.from_quat(q[i]).as_matrix()).as_quat()
 qout[:,k]=q;morph_w.append(ed[-3:])
morph_w=np.asarray(morph_w);assert np.max(morph_w.sum(1))<1.4

def group(names0):
 return np.flatnonzero(np.isin(dom,[joint_id[n] for n in names0 if n in joint_id]))
knee={s:np.flatnonzero(np.isin(dom,[joint_id['thigh_'+s],joint_id['calf_'+s]])&(np.linalg.norm(v-bind[joint_id['calf_'+s],:3,3],axis=1)<.12))for s in ['l','r']}
feet={s:group(['foot_'+s,'ball_'+s])for s in ['l','r']}
hands={s:group([n for n in names if n.endswith('_'+s)and any(t in n for t in ['hand','index','middle','ring','pinky','thumb'])])for s in ['l','r']}
headgroup=group(['head']);torso=group(['spine_01','spine_02','spine_03'])
# Source actual skin contact, root-only vertical correction. At initial frame keep
# true source idle contact correction already included in pelvis, then exact floor.
rootout=[];rows=[]
for k,t in enumerate(sample):
 q=qout[:,k];p=pout[k];G=fk(q,p,np.zeros(3));P=deform(G,morph_w[k]);dy=.004-float(P[:,1].min());root=np.array([0,dy,0]);rootout.append(root);P[:,1]+=dy;G=fk(q,p,root)
 row={'t':float(t),'min_y_mm':float(P[:,1].min()*1000),'pelvis_y_mm':float(G[joint_id['pelvis'],1,3]*1000),'head_joint_y_mm':float(G[joint_id['head'],1,3]*1000),'head_surface_min_mm':float(P[headgroup,1].min()*1000),'torso_surface_min_mm':float(P[torso,1].min()*1000),'knee_surface_mm':{s:float(P[ids,1].min()*1000)for s,ids in knee.items()},'foot_surface_mm':{s:float(P[ids,1].min()*1000)for s,ids in feet.items()},'hand_surface_mm':{s:float(P[ids,1].min()*1000)for s,ids in hands.items()},'root_floor_offset_mm':float(dy*1000),'lowest_vertex':int(np.argmin(P[:,1])),'center':((P.min(0)+P.max(0))/2).tolist()}
 rows.append(row)
rootout=np.asarray(rootout)
# Verify final GLB interpolated quaternion and translation array midpoint at 120 Hz.
# Provide proof based on emitted float32 data, including exact hold and original prefix.
def f32(x):return np.ascontiguousarray(x,np.float32)
T=f32(sample);qout=f32(qout);pout=f32(pout);rootout=f32(rootout);morph_w=f32(morph_w);J=copy.deepcopy(j);BIN=bytearray(b)
def arr(x,typ):
 x=f32(x);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(d);return i
A={'name':'death2','channels':[],'samplers':[]};it=arr(T,'SCALAR')
def channel(name,k,values,typ):
 A['channels'].append({'sampler':len(A['samplers']),'target':{'node':nm[name],'path':k}});A['samplers'].append({'input':it,'output':arr(values,typ),'interpolation':'LINEAR'})
for n,qq in zip(rot_names,qout):channel(n,'rotation',qq,'VEC4')
channel('pelvis','translation',pout,'VEC3');channel('zombie_ground_correction','translation',rootout,'VEC3')
# Existing mesh has 3 death garment morphs. New death2 animates these bounded
# existing target weights; no new target/geometry and zero at initial frame.
num=len(pr.get('targets',[]))
if num:channel('zombie_mesh','weights',morph_w.ravel(),'SCALAR')
J['animations'].append(A);J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));path=R/'zombie_death2.glb';raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;path.write_bytes(raw)
J2,BB=read(path);assert BB[:len(b)]==b;assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:len(j['animations'])]==j['animations']and J2['accessors'][:len(j['accessors'])]==j['accessors']and J2['bufferViews'][:len(j['bufferViews'])]==j['bufferViews']
# Actual final generated glTF values read back and midpoint sample at 120fps.
T2=np.linspace(0,duration,int(round(duration*120))+1);TT=np.clip(T2,float(T[0]),float(T[-1]));ip=[Slerp(T,Rotation.from_quat(x))for x in qout];q30=np.array([x(np.minimum(np.linspace(0,duration,73),float(T[-1]))).as_quat()for x in ip])
velmax=0.;vel30=0.;which=''
for n,qq in zip(rot_names,qout):
 mag=np.degrees((Rotation.from_quat(qq[:-1]).inv()*Rotation.from_quat(qq[1:])).magnitude());vm=float((mag/np.diff(T)).max());
 if vm>velmax:velmax=vm;which=n
for qq in q30:vel30=max(vel30,float(np.degrees((Rotation.from_quat(qq[:-1]).inv()*Rotation.from_quat(qq[1:])).magnitude()).max()))
assert velmax<=400.001 and vel30<=13.0001,(velmax,vel30)
mid=[]
for t in TT:
 q=np.array([x([t]).as_quat()[0]for x in ip]);p=np.array([np.interp(t,T,pout[:,i])for i in range(3)]);root=np.array([np.interp(t,T,rootout[:,i])for i in range(3)]);G=fk(q,p,root);mw=np.array([np.interp(t,T,morph_w[:,i])for i in range(num)]);P=deform(G,mw);mid.append(float(P[:,1].min()*1000))
hold=np.flatnonzero(sample>=2.25);assert len(hold)>3 and np.array_equal(qout[:,hold[0]],qout[:,-1])and np.array_equal(rootout[hold[0]],rootout[-1])and np.array_equal(pout[hold[0]],pout[-1])
rc={'source_main_git':GIT,'source_main_sha256':EXPECTED,'source_motion_git':'8c4c5315a13498b591b8ce2ca5f348bae2566304','source_animation':'die_front','source_start':'main zombie idle .12s','read_only_reference_main_git':'33675b235d3c49abb1cdd0839b9778703ee06de8','read_only_reference_note':'Current main helper contains monotonic PCHIP and source contact technique but no soften(); not run as its entry point alters other animations. This role-specific source retiming and new exact-idle blend explicitly limited to appended death2.','candidate_sha256':hashlib.sha256(raw).hexdigest(),'candidate_git':git(raw),'all_original_mesh_skin_rig_animation_binary_exact':True,'duration_s':duration,'source_duration_s':sd,'rotation_channels':len(rot_names),'angular_max_deg_s_emitted':velmax,'max_delta_deg_per_30fps_emitted':vel30,'max_rate_joint':which,'last_0_15s_hold_exact':True,'existing_morph_weights_only':True,'bounded_contact_edits':{'joint_world_pitch_names':adjust,'kneel_phase_world_pitch_and_morph_weights':kneel_ed.tolist(),'final_world_pitch_and_morph_weights':final_ed.tolist(),'max_morph_weight_sum':float(morph_w.sum(1).max()),'max_combined_local_morph_displacement_mm':float(max(np.linalg.norm(np.einsum('i,ijk->jk',w,morph),axis=1).max()*1000 for w in morph_w))},'minimum_mesh_y_mm_120fps':min(mid),'lowest_mesh_y_mm_60fps':min(x['min_y_mm']for x in rows),'last_pose':rows[-1],'source_phase_timing':{'source_seconds':src_times,'output_seconds':times.tolist()},'samples':rows}
(R/'zombie_death2_receipt.json').write_text(json.dumps(rc,indent=2));print({k:v for k,v in rc.items()if k not in ['samples','source_phase_timing']});print('phase',[rows[i]for i in [0,30,54,72,96,120,144]])
