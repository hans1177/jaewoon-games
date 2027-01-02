"""Morden victory-only review addition on exact main asset. Preserve all existing BIN and clip data."""
from pathlib import Path
import json,sys,hashlib,copy,math,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import read_glb,access,Writer,sha_git,unit
src=R/'input/morden.glb';raw=src.read_bytes();assert sha_git(raw)=='7e5e09e022a75fc5653cbbd9cde17b90084dc3a9';j,b=read_glb(raw);assert [a['name']for a in j['animations']]==['idle','walk','run','attack','hit','death']
N=j['nodes'];names={x['name']:i for i,x in enumerate(N)};parents={c:i for i,x in enumerate(N)for c in x.get('children',[])};s=j['skins'][0];B={N[i]['name']:k for k,i in enumerate(s['joints'])};IB=access(j,b,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
q=j['meshes'][0]['primitives'][0];at=q['attributes'];P=access(j,b,at['POSITION']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);h=np.c_[P,np.ones(len(P))]
groups=dict(np.load(R/'references/geometry_groups.npz'));assert all(np.max(x)<len(P)for x in groups.values());staff=groups['staff'];foot=groups['boots'];hand=groups['source_hands'];hand=hand[P[hand,0]<0];body=np.setdiff1d(np.arange(len(P)),np.r_[staff,hand]);sole=foot[P[foot,1]<.025];soleL=sole[P[sole,0]>0];soleR=sole[P[sole,0]<0]
grip=json.loads((R/'references/grip.json').read_text());C=np.array(grip['rest_center']);D=unit(grip['axis']);radius=grip['radius_mm']*.001
idle=j['animations'][0];tracks={}
for c in idle['channels']:
 t=idle['samplers'][c['sampler']];key=(c['target']['node'],c['target']['path']);ts=access(j,b,t['input']).ravel();v=access(j,b,t['output']);tracks[key]=(ts,v,Slerp(ts,Rotation.from_quat(v))if key[1]=='rotation' and len(ts)>1 else None)
def at_time(tracks,t):
 tr={}
 for key,(ts,v,sl)in tracks.items():
  tr[key]=sl(np.clip(t,ts[0],ts[-1])).as_quat()if sl else (v[0].copy()if key[1]=='rotation'else np.array([np.interp(t,ts,v[:,k])for k in range(3)]))
 return tr
def world(tr):
 g={}
 def go(i):
  if i not in g:
   n=N[i];m=np.eye(4);m[:3,:3]=Rotation.from_quat(tr.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix()*tr.get((i,'scale'),n.get('scale',[1,1,1]));m[:3,3]=tr.get((i,'translation'),n.get('translation',[0,0,0]));g[i]=go(parents[i])@m if i in parents else m
  return g[i]
 return np.stack([go(i)for i in range(len(N))])
def skin(tr):
 G=world(tr);M=G[s['joints']]@IB;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];return pp,G,M
def metrics(pp,M):
 H=M[B['hand_r']];center=(H@np.r_[C,1])[:3];direction=unit(H[:3,:3]@D);de=pp[hand]-center;ax=de@direction;rad=np.linalg.norm(de-ax[:,None]*direction,axis=1);near=rad[np.abs(ax)<.055]
 return {'left_sole_mm':float(pp[soleL,1].min()*1000),'right_sole_mm':float(pp[soleR,1].min()*1000),'body_floor_mm':float(pp[body,1].min()*1000),'staff_floor_mm':float(pp[staff,1].min()*1000),'staff_vertical_deg':float(np.degrees(np.arccos(np.clip(abs(direction[1]),0,1)))),'grip_axis_surface_nearest_mm':float(np.min(abs(near-radius))*1000),'grip_worst_radial_overlap_mm':float(max(0,radius-near.min())*1000),'staff_body_vertex_gap_mm':float(cKDTree(pp[body]).query(pp[staff])[0].min()*1000),'staff_grip_center':center.tolist()}
# Select a real approved source idle pose close to two-foot floor contact, upright staff, not invented stance.
duration=max(float(ts[-1])for ts,v,sl in tracks.values());anchors=[]
for t in np.linspace(0,duration,121):
 tr=at_time(tracks,float(t));pp,G,M=skin(tr);m=metrics(pp,M);score=abs(m['left_sole_mm']-4)+abs(m['right_sole_mm']-4)+1.5*m['staff_vertical_deg']+max(0,15-m['staff_floor_mm'])*3
 anchors.append((score,float(t),m))
_,anchor_t,anchor_m=min(anchors,key=lambda x:x[0]);base=at_time(tracks,anchor_t);baseP,baseG,baseM=skin(base);staff_world=baseG[names['hand_r']][:3,:3]
# Exact existing Sea Ledger source victory at 1.2s is right-arm rise. Mirror its verified right upper-arm chain to the free left arm;
# do not apply sword-side source victory to the actual staff hand. The right staff world angle/hand/fingers remain anchor-exact.
human_raw=(R/'input/human_m.glb').read_bytes();assert sha_git(human_raw)=='8c4c5315a13498b591b8ce2ca5f348bae2566304';human,hb=read_glb(human_raw);vict=next(a for a in human['animations']if a['name']=='victory')
targets={};source_targets={}
for c in vict['channels']:
 n=human['nodes'][c['target']['node']]['name'];sam=vict['samplers'][c['sampler']];tt=access(human,hb,sam['input']).ravel();vv=access(human,hb,sam['output'])
 if n in ['clavicle_r','upperarm_r','lowerarm_r','hand_r'] and c['target']['path']=='rotation':
  q=Slerp(tt,Rotation.from_quat(vv))(1.2).as_quat();left=n[:-1]+'l';q=q*np.array([1,-1,-1,1]);key=(names[left],'rotation');targets[key]=q;source_targets[left]=[float(x)for x in q]
# Limited source victory chest lift, modest head-up; lowerbody and all staff-chain local pose except world-correction hand exact.
for name,angle in [('spine_02',[-2.0,0,0]),('spine_03',[-2.5,0,0]),('neck_01',[1.0,0,0]),('head',[-2.0,0,0])]:
 key=(names[name],'rotation');targets[key]=(Rotation.from_quat(base[key])*Rotation.from_euler('xyz',angle,degrees=True)).as_quat()
# Cosine ease 1.05 rise, .30 hold,1.05 return; bound source left-arm delta to 100deg if needed.
interp={};strength=1.
maxangle=max(float((Rotation.from_quat(base[k]).inv()*Rotation.from_quat(q)).magnitude()*180/math.pi)for k,q in targets.items());strength=min(1.,100/maxangle)
for k,q in targets.items():interp[k]=Slerp([0,1],Rotation.from_quat([base[k],q]))
T=2.4;times=np.linspace(0,T,73,dtype=np.float32);frames=[]
def generate(t):
 if t<=1.05:u=.5-.5*math.cos(math.pi*t/1.05)
 elif t<=1.35:u=1.
 else:u=.5+.5*math.cos(math.pi*(t-1.35)/1.05)
 tr={k:v.copy()for k,v in base.items()}
 for k,it in interp.items():tr[k]=it(np.clip(u*strength,0,1)).as_quat()
 G=world(tr);handnode=names['hand_r'];pr=G[parents[handnode]][:3,:3];tr[(handnode,'rotation')]=Rotation.from_matrix(np.linalg.inv(pr)@staff_world).as_quat()
 return tr
for t in times:frames.append(generate(float(t)))
# Algebraically exact wrap endpoints, sign-contiguous quaternions.
frames[-1]={k:v.copy()for k,v in frames[0].items()};wr=Writer(j,b);a={'name':'victory','samplers':[],'channels':[]};tt=wr.arr(times,'SCALAR',limits=True);new_tracks={}
for key in tracks:
 vals=np.array([v[key]for v in frames],np.float32)
 if key[1]=='rotation':
  for i in range(1,len(vals)):
   if vals[i]@vals[i-1]<0:vals[i]*=-1
  assert np.allclose(vals[0],vals[-1],atol=1e-7)
  vals[-1]=vals[0]
 i=len(a['samplers']);a['samplers'].append({'input':tt,'output':wr.arr(vals,'VEC4'if key[1]=='rotation'else 'VEC3'),'interpolation':'LINEAR'});a['channels'].append({'sampler':i,'target':{'node':key[0],'path':key[1]}});new_tracks[key]=(times,vals,Slerp(times,Rotation.from_quat(vals))if key[1]=='rotation'else None)
wr.j['animations'].append(a);out=R/'output/morden_victory.glb';wr.save(out)
# Actual skin audit at 120Hz + exact source BIN/old clip JSON prefix.
new,nb=read_glb(out.read_bytes());assert new['animations'][:-1]==j['animations'] and new['nodes']==j['nodes'] and new['skins']==j['skins'] and new['meshes']==j['meshes'] and new['materials']==j['materials'];assert nb[:len(b)]==b
samples=[];ts=np.linspace(0,T,289);local=[];globalq=[];maxfoot=0;maxgripmove=0;fp0=None;pp0=None
for t in ts:
 tr=at_time(new_tracks,float(t));pp,G,M=skin(tr);met=metrics(pp,M)
 if fp0 is None:fp0=pp[sole].copy();pp0=pp.copy();gr0=np.array(met['staff_grip_center'])
 maxfoot=max(maxfoot,float(np.linalg.norm(pp[sole]-fp0,axis=1).max()*1000));maxgripmove=max(maxgripmove,float(np.linalg.norm(np.array(met['staff_grip_center'])-gr0)*1000))
 samples.append({'t':float(t),**met,'foot_displacement_mm':float(np.linalg.norm(pp[sole]-fp0,axis=1).max()*1000)})
 local.append(np.stack([tr.get((i,'rotation'),N[i].get('rotation',[0,0,0,1]))for i in s['joints']]))
 globalq.append(Rotation.from_matrix(G[s['joints'],:3,:3]).as_quat())
def speeds(q):
 q=np.array(q);dot=np.abs(np.sum(q[1:]*q[:-1],axis=-1));return np.degrees(2*np.arccos(np.clip(dot,-1,1)))/np.diff(ts)[:,None]
# Use normalized quaternions to avoid float32 near-zero-angle artifacts.
local=np.array(local);local/=np.linalg.norm(local,axis=-1,keepdims=True);loc=speeds(local);glob=speeds(globalq)
report={'source_git':sha_git(raw),'source_sha256':hashlib.sha256(raw).hexdigest(),'candidate_git':sha_git(out.read_bytes()),'candidate_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'existing_BIN_exact_prefix':True,'existing_six_clips_exact':True,'mesh_rig_skin_material_exact':True,'source_idle_anchor_t':anchor_t,'source_victory_git':sha_git(human_raw),'source_victory_hold_s':1.2,'mirrored_right_to_left_source_quats':source_targets,'gesture_amplitude_strength':strength,'anchor_metrics':anchor_m,'duration_s':T,'authored_fps':30,'authored_keys':len(times),'audit_samples_120Hz':len(ts),'exact_loop_endpoint_all_channels':True,'endpoint_skin_max_mm':float(np.linalg.norm(pp-pp0,axis=1).max()*1000),'max_local_deg_s':float(loc.max()),'max_local_bone':N[s['joints'][np.unravel_index(loc.argmax(),loc.shape)[1]]]['name'],'max_world_deg_s':float(glob.max()),'max_sole_displacement_mm':maxfoot,'min_body_floor_mm':min(x['body_floor_mm']for x in samples),'min_left_sole_mm':min(x['left_sole_mm']for x in samples),'min_right_sole_mm':min(x['right_sole_mm']for x in samples),'min_staff_floor_mm':min(x['staff_floor_mm']for x in samples),'max_staff_vertical_deg':max(x['staff_vertical_deg']for x in samples),'max_staff_grip_center_displacement_mm':maxgripmove,'max_grip_radial_overlap_mm':max(x['grip_worst_radial_overlap_mm']for x in samples),'min_staff_body_vertex_gap_mm':min(x['staff_body_vertex_gap_mm']for x in samples),'contact_limit':'source grip radial/nearest-vertex proxy not signed volume collision; source original geometry untouched; actual native images required','samples':samples}
assert loc.max()<200 and glob.max()<200 and maxfoot<1 and report['endpoint_skin_max_mm']<.001
(R/'output/victory_receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps({k:v for k,v in report.items()if k!='samples'},indent=2))
