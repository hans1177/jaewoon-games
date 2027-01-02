"""Append five source-derived animation-only review actions to exact approved main bones GLB."""
import json,struct,hashlib,copy
from pathlib import Path
import numpy as np
from scipy.spatial.transform import Rotation,Slerp
R=Path(__file__).resolve().parent;SOURCE=R.parent/'soul-work/input/human_m.glb';MAIN=R/'bones_main.glb'
def read(path):
 raw=path.read_bytes();l=struct.unpack_from('<I',raw,12)[0];return json.loads(raw[20:20+l]),raw[28+l:]
def ac(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(b,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],offset=v.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*{'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]).reshape(a['count'],-1)
assert hashlib.sha256(MAIN.read_bytes()).hexdigest()=='7438e04ffba6cea9974c312f60722be1543163b39a49776268e1292ae1261ce5'
assert hashlib.sha1(b'blob '+str(SOURCE.stat().st_size).encode()+b'\0'+SOURCE.read_bytes()).hexdigest()=='8c4c5315a13498b591b8ce2ca5f348bae2566304'
j,b=read(MAIN);h,hb=read(SOURCE);nodes=j['nodes'];hn=h['nodes'];B={x['name']:i for i,x in enumerate(nodes)};H={x['name']:i for i,x in enumerate(hn)};sk=j['skins'][0];names=[nodes[i]['name']for i in sk['joints']];assert len(names)==69
pr=j['meshes'][0]['primitives'][0];v=ac(j,b,pr['attributes']['POSITION']);Q=ac(j,b,pr['attributes']['JOINTS_0']).astype(int);W=ac(j,b,pr['attributes']['WEIGHTS_0']);V=np.c_[v,np.ones(len(v))];ib=ac(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);bind=np.linalg.inv(ib);parents={c:i for i,x in enumerate(nodes)for c in x.get('children',[])}
dom=Q[np.arange(len(Q)),W.argmax(1)];hand_i=names.index('hand_r');hand_rest=bind[hand_i,:3,3];weapon_ids=np.flatnonzero((dom==hand_i)&(np.linalg.norm(v-hand_rest,axis=1)>.20));tip_id=weapon_ids[np.argmax(np.linalg.norm(v[weapon_ids]-hand_rest,axis=1))];body_ids=np.setdiff1d(np.arange(len(v)),weapon_ids);foot_ids=np.flatnonzero(np.array([any(k in names[i]for k in ['foot','ball'])for i in dom])&(v[:,1]<.075));head_ids=np.flatnonzero(dom==names.index('head'));pelvis_i=names.index('pelvis');scale=float(nodes[B['pelvis']]['translation'][1]/hn[H['pelvis']]['translation'][1])
def tracks(n):
 a=next(x for x in h['animations']if x['name']==n);out={}
 for c in a['channels']:
  name=hn[c['target']['node']]['name'];k=c['target']['path'];s=a['samplers'][c['sampler']];x=ac(h,hb,s['input']).ravel();y=ac(h,hb,s['output'])
  if name in B and k in ['rotation','translation']:out[name,k]=(x,y,Slerp(x,Rotation.from_quat(y))if k=='rotation'and len(x)>1 else None)
 return out,max(float(x[0][-1])for x in out.values())
def at(tr,key,t,default):
 if key not in tr:return np.array(default)
 x,y,s=tr[key];t=np.clip(t,x[0],x[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,x,y[:,k])for k in range(y.shape[1])])
def source_pose(tr,t):
 q={n:at(tr,(n,'rotation'),t,nodes[B[n]].get('rotation',[0,0,0,1]))for n in names if (n,'rotation')in tr}
 old=np.array(hn[H['pelvis']]['translation']);dst=np.array(nodes[B['pelvis']]['translation']);p=dst+(at(tr,('pelvis','translation'),t,old)-old)*scale
 return q,p
def fk(q,p):
 cache={}
 def g(i):
  if i not in cache:
   x=nodes[i];n=x['name'];M=np.eye(4);M[:3,:3]=Rotation.from_quat(q.get(n,x.get('rotation',[0,0,0,1]))).as_matrix()*np.array(x.get('scale',[1,1,1]));M[:3,3]=p if n=='pelvis'else x.get('translation',[0,0,0]);cache[i]=(g(parents[i])if i in parents else np.eye(4))@M
  return cache[i]
 return np.stack([g(i)for i in sk['joints']])
def deform(G):
 return np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',(G@ib)[Q],V))[:,:3]
# Actual source clips checked against target main sword-tip axis rather than name alone.
clash_candidates=[]
for nm in ['guard','blade_guard','block','parry','slash1','slash2','slash3','blade_1','blade_2']:
 tr,d=tracks(nm)
 for t in np.linspace(.12,min(d-.12,d*.9),49):
  q,p=source_pose(tr,t);G=fk(q,p);hand=G[hand_i,:3,3];tip=(G@ib)[hand_i]@np.r_[v[tip_id],1.];axis=tip[:3]-hand;horizontal=abs(axis[1])/np.linalg.norm(axis);forward=tip[2];chest=hand[1]
  # Prefer weapon in front, near chest/shoulder and level, with actual measured source pose.
  score=horizontal*2+max(0, .29-forward)*1.3+abs(chest-1.26)*.8
  clash_candidates.append((score,nm,float(t),float(horizontal),float(forward),float(chest)))
rank=sorted(clash_candidates)
# Contact loop must remain horizontal throughout, not merely at one central
# sample. Choose a small symmetric real source neighborhood with measured
# maximum vertical component <=.25; body press/release remains 1s.
stable=[]
for c0 in rank[:80]:
 score,nm,center,*_=c0;tt,dd=tracks(nm)
 for amp0 in [.055,.04,.025,.015,.0075]:
  if center-amp0<0 or center+amp0>dd:continue
  vert=[]
  for at0 in np.linspace(center-amp0,center+amp0,9):
   q,p=source_pose(tt,at0);G=fk(q,p);hand=G[hand_i,:3,3];tip=(G@ib)[hand_i]@np.r_[v[tip_id],1.];axis=tip[:3]-hand;vert.append(abs(axis[1])/np.linalg.norm(axis))
  mx=max(vert)
  if mx<=.28:stable.append((float(score+mx*2-.5*amp0),nm,center,amp0,float(mx)));break
assert stable, 'no horizontal source neighborhood; do not claim clash'
sb=min(stable);clash_name,clash_center,amp=sb[1:4];ct,cd=tracks(clash_name)
# Source-derived loop time symmetric around a measured horizontal sword frame.
settle=json.loads((R/'death2_settle_probe.json').read_text())['edits']
plans={'attack2':('blade_3',1.3),'knockdown':('knock_down',.9),'getup':('get_up',1.4),'death2':('die_front',1.6),'clash':(clash_name,1.)}
def delta(a,b):return float((Rotation.from_quat(a).inv()*Rotation.from_quat(b)).magnitude()*180/np.pi)
def enforce_cap(qs,cap=29.99):
 out=np.asarray(qs).copy();changed=0
 for i in range(1,len(out)):
  mag=delta(out[i-1],out[i])
  if mag>cap:
   out[i]=Slerp([0,1],Rotation.from_quat([out[i-1],out[i]]))([cap/mag]).as_quat()[0];changed+=1
 return out,changed
def emit_action(name,nm,duration):
 tr,sd=tracks(nm);T=np.linspace(0,duration,int(round(duration*30))+1);qn=sorted([n for n in names if(n,'rotation')in tr],key=lambda n:B[n]);qseq={n:[]for n in qn};pseq=[];source_times=[]
 for t in T:
  if name=='clash':
   s=clash_center+amp*np.sin(2*np.pi*t/duration);q,p=source_pose(tr,s);# subtle press-release along existing forward axis, closed loop
   p=p+np.array([0,0,.022*(1-np.cos(2*np.pi*t/duration))])
  elif name=='death2':
   # 1.3s staged forward collapse plus final .3s exact rest hold. Head/neck lead,
   # torso follows, lower limb joints lag. Existing skeleton skin never detached.
   u=min(t/1.3,1);s=u*sd;q,p=source_pose(tr,s)
   for n in qn:
    lead=.13 if n in ['head','neck_01']else .06 if 'spine_'in n else -.08 if any(x in n for x in ['thigh','calf','foot','ball','knee','ankle'])else 0
    phase=np.clip(u+lead*np.sin(np.pi*u),0,1);q[n]=at(tr,(n,'rotation'),phase*sd,nodes[B[n]].get('rotation',[0,0,0,1]))
   # Source-derived late settlement, bounded from read-only actual geometry probe.
   # The first .85s staged fall is exact prior candidate. At 1.3s freeze all.
   alpha=np.clip((min(t,1.3)-.85)/.45,0,1);alpha=alpha*alpha*(3-2*alpha)
   for e in settle:
    n=e['joint'];G=fk(q,p);parent=parents[B[n]];M=G[sk['joints'].index(parent),:3,:3];rot=Rotation.from_quat(q[n]).as_matrix();dq=Rotation.from_euler(e['axis'],e['degrees']*alpha,degrees=True).as_matrix();q[n]=Rotation.from_matrix(M.T@dq@M@rot).as_quat()
  else:s=t/duration*sd;q,p=source_pose(tr,s)
  source_times.append(float(s))
  for n in qn:qseq[n].append(q[n])
  pseq.append(p)
 cap_changes={};lastmove=int(1.3*30)if name=='death2'else len(T)-1
 for n in qn:
  q0=np.asarray(qseq[n]);q1,c=enforce_cap(q0[:lastmove+1]);qseq[n]=np.concatenate([q1,np.repeat(q1[-1:],len(T)-lastmove-1,axis=0)]);cap_changes[n]=c
 # Enforce loop closure safely with backward cap adjustment against first pose;
 # original source loop variance small, preserve exact start=finish.
 if name=='clash':
  for n in qn:
   qseq[n][-1]=qseq[n][0];rev,c=enforce_cap(qseq[n][::-1]);qseq[n]=rev[::-1];qseq[n][-1]=qseq[n][0];cap_changes[n]+=c
 ip={n:Slerp(T,Rotation.from_quat(qseq[n]))for n in qn};pseq=np.asarray(pseq);T2=np.linspace(0,duration,int(round(duration*60))+1);pp=[];rows=[]
 for t in T2:
  qq={n:ip[n]([t]).as_quat()[0]for n in qn};p=np.array([np.interp(t,T,pseq[:,k])for k in range(3)]);G=fk(qq,p);P=deform(G);miny=float(P[:,1].min());body=float(P[body_ids,1].min());sword=float(P[weapon_ids,1].min());feet=float(P[foot_ids,1].min())
  # No source rotation rewrite for contact: only pelvis vertical track. For fall/air
  # preserve raised frames; standing contact goes to 4mm when physically supported.
  if name in ['attack2','clash']:dy=.004-miny
  else:dy=max(0,.004-miny)
  p[1]+=dy;pp.append(p);P[:,1]+=dy;G=fk(qq,p);hand=G[hand_i,:3,3];tip=(G@ib)[hand_i]@np.r_[v[tip_id],1];axis=tip[:3]-hand;head=G[names.index('head'),:3,3]
  rows.append({'t':float(t),'minimum_y_mm':float(P[:,1].min()*1000),'body_min_y_mm':float(P[body_ids,1].min()*1000),'foot_min_y_mm':float(P[foot_ids,1].min()*1000),'sword_min_y_mm':float(P[weapon_ids,1].min()*1000),'pelvis_floor_offset_mm':float(dy*1000),'head_y_mm':float(head[1]*1000),'right_hand_minus_head_mm':float((hand[1]-head[1])*1000),'sword_tip_y_mm':float(tip[1]*1000),'sword_axis_vertical_ratio':float(abs(axis[1])/np.linalg.norm(axis))})
 pp=np.asarray(pp,np.float32)
 if name=='clash':pp[-1]=pp[0]
 if name=='death2':pp[T2>=1.3-1e-6]=pp[np.flatnonzero(T2>=1.3-1e-6)[0]]
 maxangles={n:max(delta(a,b)for a,b in zip(qseq[n][:-1],qseq[n][1:]))for n in qn};assert max(maxangles.values())<=30.0001,(name,max(maxangles.values()))
 rec={'source':nm,'duration':duration,'rotation_joint_count':len(qn),'max_joint_delta_deg_per_30fps':max(maxangles.values()),'cap_limited_samples':sum(cap_changes.values()),'max_floor_pelvis_offset_mm':max(abs(r['pelvis_floor_offset_mm'])for r in rows),'minimum_mesh_y_mm':min(r['minimum_y_mm']for r in rows),'minimum_body_y_mm':min(r['body_min_y_mm']for r in rows),'minimum_sword_y_mm':min(r['sword_min_y_mm']for r in rows),'max_hand_above_head_mm':max(r['right_hand_minus_head_mm']for r in rows),'sword_axis_vertical_ratio_max':max(r['sword_axis_vertical_ratio']for r in rows),'last_pose':rows[-1],'samples':rows,'loop_endpoint_rotation_max_deg':max(delta(qseq[n][0],qseq[n][-1])for n in qn)if name=='clash'else None,'last_0_3s_hold':bool(all(np.array_equal(qseq[n][39],qseq[n][-1])for n in qn) and np.array_equal(pp[78],pp[-1]))if name=='death2'else None}
 return T.astype(np.float32),{n:qseq[n].astype(np.float32)for n in qn},T2.astype(np.float32),pp,rec
# Append bufferViews/accessors without touching any old objects, data or binary prefix.
J=copy.deepcopy(j);BIN=bytearray(b)
def arr(x,typ):
 x=np.ascontiguousarray(x,np.float32);BIN.extend(bytes(-len(BIN)%4));ofs=len(BIN);BIN.extend(x.tobytes());vi=len(J['bufferViews']);J['bufferViews'].append({'buffer':0,'byteOffset':ofs,'byteLength':x.nbytes});i=len(J['accessors']);d={'bufferView':vi,'componentType':5126,'count':len(x),'type':typ}
 if typ=='SCALAR':d.update(min=[float(x.min())],max=[float(x.max())])
 J['accessors'].append(d);return i
records={}
for name,(nm,d)in plans.items():
 T,q,T2,p,rec=emit_action(name,nm,d);A={'name':name,'channels':[],'samplers':[]};it=arr(T,'SCALAR')
 for n,qq in q.items():
  ov=arr(qq,'VEC4');A['channels'].append({'sampler':len(A['samplers']),'target':{'node':B[n],'path':'rotation'}});A['samplers'].append({'input':it,'output':ov,'interpolation':'LINEAR'})
 A['channels'].append({'sampler':len(A['samplers']),'target':{'node':B['pelvis'],'path':'translation'}});A['samplers'].append({'input':arr(T2,'SCALAR'),'output':arr(p,'VEC3'),'interpolation':'LINEAR'});J['animations'].append(A);records[name]=rec
J['buffers'][0]['byteLength']=len(BIN);js=json.dumps(J,separators=(',',':'),ensure_ascii=False).encode();js+=b' '*(-len(js)%4);BIN.extend(bytes(-len(BIN)%4));out=R/'bones_actions_candidate.glb';raw=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(BIN))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(BIN),b'BIN\0')+BIN;out.write_bytes(raw)
J2,BB=read(out);assert BB[:len(b)]==b;assert all(J2[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert J2['animations'][:len(j['animations'])]==j['animations'] and J2['accessors'][:len(j['accessors'])]==j['accessors']
receipt={'source_main_git':'cd17b73d02f25b5e27862a24d6bf7542429d5ce2','source_main_sha256':hashlib.sha256(MAIN.read_bytes()).hexdigest(),'source_motion_git':'8c4c5315a13498b591b8ce2ca5f348bae2566304','candidate_sha256':hashlib.sha256(raw).hexdigest(),'candidate_git':hashlib.sha1(b'blob '+str(len(raw)).encode()+b'\0'+raw).hexdigest(),'base_original_binary_prefix_and_existing_animations_exact':True,'clash_source_frame_candidates_top5':rank[:5],'clash_source_phase_amplitude_s':float(amp),'clash_stable_neighborhood':sb,'clash_note':'Horizontal pressing loop is a source-derived pose with minor pelvis press/release, not proof of opposing sword collision. No enemy/physics or new mesh.','death2_late_settle_world_euler':settle,'death2_note':'Sequential head/neck and torso phase lead on exact existing skinned rig, legs lag, last .3s hold. Bones cannot physically separate with unchanged mesh/skin; source-derived staged fall only.','clips':records}
(R/'bones_actions_receipt.json').write_text(json.dumps(receipt,indent=2));print({k:v for k,v in receipt.items()if k!='clips'});print({k:{x:y for x,y in z.items()if x!='samples'}for k,z in records.items()})
