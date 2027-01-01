"""Exact source review-only phase-aware locomotion/action transition; append one clip.
Preserves all original146 animation objects, mesh/skin/node data and BIN prefix.
"""
import sys,json,struct,pathlib,hashlib,copy,numpy as np
from scipy.spatial.transform import Rotation,Slerp
BASE='8de05a784482e9431363fe371324c727fc1a079d8686d6584855504e3827cef2';base,out=map(pathlib.Path,sys.argv[1:3]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(base)==BASE and not out.exists()
d=base.read_bytes();n=struct.unpack_from('<I',d,12)[0];tj=json.loads(d[20:20+n]);tb=d[28+n:];j=copy.deepcopy(tj);buf=bytearray(tb);assert len(j['animations'])==146

def acc(i):
 a=tj['accessors'][i];v=tj['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];assert v.get('byteStride',c*np.dtype(dt).itemsize)==c*np.dtype(dt).itemsize;return np.frombuffer(tb,dt,count=a['count']*c,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c).copy()
look={a['name']:a for a in tj['animations']};names=['mare_walk_shield_both_grip_left_grounded_review','mare_run_shield_both_grip_left_grounded_review','mare_shield_2_both_grip_grounded_review'];sources=[look[x] for x in names]
def read(a):
 tracks={}
 for c in a['channels']:
  k=(c['target']['node'],c['target']['path']);s=a['samplers'][c['sampler']];t=acc(s['input']).ravel().astype(float);v=acc(s['output']).astype(float);assert s.get('interpolation','LINEAR')=='LINEAR' and len(t)==len(v) and np.all(np.diff(t)>0);tracks[k]=(t,v,Slerp(t,Rotation.from_quat(v)) if k[1]=='rotation' else None)
 return tracks,max(t[-1] for t,v,r in tracks.values())
clips=[read(a) for a in sources];keys=list(clips[0][0]);assert len(keys)==49 and all(set(k)==set(keys) for k,t in clips);dur=np.array([p[1] for p in clips]);print('DURATIONS',dur,flush=True)
def sample(i,t,loop=True):
 tracks,ln=clips[i];t=float(t%ln if loop else np.clip(t,0,ln));o={}
 for k,(ts,v,r) in tracks.items():
  x=np.clip(t,ts[0],ts[-1]);o[k]=(r([x]).as_quat()[0] if r is not None else np.array([np.interp(x,ts,v[:,c]) for c in range(v.shape[1])]))
 return o
# Actual source skeleton + actual boot positions for ground/contact. Skin0 has original body17 + two prop joints.
js=tj['skins'][0]['joints'];node_names={n['name']:i for i,n in enumerate(tj['nodes'])};parents={c:i for i,n in enumerate(tj['nodes']) for c in n.get('children',[])};hips=node_names['hips'];feet=[node_names['foot.L'],node_names['foot.R']];plate=node_names['ReviewShieldPlateAttach'];grip=node_names['ReviewShieldGripAttach'];ib=acc(tj['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
boot=[]
for i in [0,1]:
 p=tj['meshes'][i]['primitives'][0];a=p['attributes'];v=acc(a['POSITION']);g=acc(a['JOINTS_0']);w=acc(a['WEIGHTS_0']);boot.append((np.column_stack([v,np.ones(len(v))]),g,w))
def global_pose(pose):
 cache={}
 def rec(i):
  if i in cache:return cache[i]
  n=tj['nodes'][i];assert 'matrix' not in n;M=np.eye(4);M[:3,:3]=Rotation.from_quat(pose.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).as_matrix()@np.diag(n.get('scale',[1,1,1]));M[:3,3]=pose.get((i,'translation'),n.get('translation',[0,0,0]));cache[i]=rec(parents[i])@M if i in parents else M;return cache[i]
 return rec

def metric(pose):
 rec=global_pose(pose);mat=np.stack([rec(i) for i in js])@ib;mins=[]
 for V,G,W in boot:
  p=np.zeros((len(V),3))
  for k in range(4):p+=W[:,k,None]*np.einsum('ijk,ik->ij',mat[G[:,k]],V)[:,:3]
  mins.append(float(p[:,1].min()))
 return np.stack([rec(i)[:3,3] for i in feet]),np.array(mins),rec(plate)[:3,:3]
def angle(x,y):return float(np.degrees((Rotation.from_quat(x).inv()*Rotation.from_quat(y)).magnitude()))
bodyrot=[k for k in keys if k[1]=='rotation' and k[0] in js[:17]]
# Phase search directly on actual source foot positions, velocities, contact roles and body pose.
phase=[]
for i in [0,1]:
 ts=np.arange(0,dur[i],1/60.);data=[]
 for t in ts:
  q=sample(i,t);f,m,_=metric(q);f0,_,_=metric(sample(i,t-1/120));f1,_,_=metric(sample(i,t+1/120));vel=(f1-f0)*60;data.append((q,f,m,vel))
 phase.append((ts,data))
def p_cost(a,b):
 q,f,m,v=a;u,g,n,w=b;foot=float(np.sqrt(np.mean((f-g)**2)));vel=float(np.sqrt(np.mean((v-w)**2)));contact=int(np.sum((m<.012)!=(n<.012)));rot=float(np.mean([angle(q[k],u[k]) for k in bodyrot]));gear=angle(q[(plate,'rotation')],u[(plate,'rotation')]);return foot/.10+vel/1.5+contact*.50+rot/60+gear/120,dict(foot_joint_rms_m=foot,foot_velocity_rms_mps=vel,contact_role_mismatch=contact,body_mean_rotation_jump_deg=rot,plate_rotation_jump_deg=gear)
rank=[]
for i,a in enumerate(phase[0][1]):
 for k,b in enumerate(phase[1][1]):
  c,m=p_cost(a,b);rank.append((c,i,k,m))
best=min(rank,key=lambda x:x[0]);_,wi,ri,matched=best;wphase=float(phase[0][0][wi]);rphase=float(phase[1][0][ri]);hard=p_cost(phase[0][1][0],phase[1][1][0])[1];print('WALK_RUN_PHASES',wphase,rphase,'matched',matched,'canonical',hard,flush=True)
# Local source action first key preserved in entirety. Select run exit phase near natural planted stance close to its start pose.
qattack=sample(2,0,False);fa,ma,_=metric(qattack);runafter=[]
for length in np.arange(1.0,1.61,1/60.):
 t=rphase+.25+length;q=sample(1,t);f,m,_=metric(q);cost=float(np.sqrt(np.mean((f-fa)**2))/.10+np.mean([angle(q[k],qattack[k]) for k in bodyrot])/60+np.sum((m<.012)!=(ma<.012))*.4);runafter.append((cost,length,t%dur[1]))
_,runlength,exitphase=min(runafter,key=lambda x:x[0]);T1=dur[0]+wphase;B1=.25;T2=T1+B1+runlength;B2=.30;TA=T2+B2;END=TA+dur[2];print('TIMELINE',T1,B1,T2,B2,TA,END,'run exit phase',exitphase,flush=True)
# Source keyframe times preserved within action by adding exact offset times to the sampled 60Hz grid.
ts=list(np.arange(0,END,1/60.));ts += [T1,T1+B1,T2,TA,END];ts += [TA+float(x) for tt,v,r in clips[2][0].values() for x in tt];ts=np.array(sorted(ts));ts=ts[np.r_[True,np.diff(ts)>1e-6]];assert ts[0]==0 and abs(ts[-1]-END)<1e-5

def blend(a,b,u):
 p={}
 for k in keys:
  if k[1]=='rotation':
   qa=a[k].copy();qb=b[k].copy();
   if qa@qb<0:qb=-qb
   r=Rotation.from_quat(np.stack([qa,qb]));p[k]=Slerp([0,1],r)([u]).as_quat()[0]
  else:p[k]=a[k]*(1-u)+b[k]*u
 return p
smooth=lambda x:x*x*x*(x*(6*x-15)+10)
poses=[];labels=[];ground_before=[];ground_after=[];corrections=[]
for t in ts:
 if t<T1:pose=sample(0,t);tag='walk';floor=0.
 elif t<T1+B1:
  u=(t-T1)/B1;a=sample(0,t);b=sample(1,rphase+t-T1);pose=blend(a,b,smooth(u));tag='walk_run';floor=1.
 elif t<T2:pose=sample(1,rphase+t-T1);tag='run';floor=0.
 elif t<TA:
  u=(t-T2)/B2;a=sample(1,rphase+t-T1);b=qattack;pose=blend(a,b,smooth(u));tag='run_action';floor=1.
 else:pose=sample(2,t-TA,False);tag='action';floor=0.
 _,m,_=metric(pose);ground_before.append(float(m.min()));delta=0.
 if floor:
  # Clamp only newly blended source pose to existing floor convention. Preserve airborne run segments.
  _,ma0,_=metric(a);_,mb0,_=metric(b);target_floor=min(0.,float((1-smooth(u))*ma0.min()+smooth(u)*mb0.min()));
  if m.min()<-0.004:delta=-.004-float(m.min())
  elif m.min()>.015 and ma0.min()<.012 and mb0.min()<.012:delta=.012-float(m.min())
  assert abs(delta)<.045,'blend ground correction too large'
  pose[(hips,'translation')]=pose[(hips,'translation')].copy();pose[(hips,'translation')][1]+=delta
 _,m2,_=metric(pose);ground_after.append(float(m2.min()));corrections.append(delta);poses.append(pose);labels.append(tag)
# Verify exact authored action keys on appended clip, excluding floating-point interpolation roundoff.
max_action_error=0.
for k,(tt,v,r) in clips[2][0].items():
 for t,x in zip(tt,v):
  z=int(np.argmin(abs(ts-(TA+t))));assert abs(ts[z]-(TA+t))<1.1e-6;value=poses[z][k];err=min(np.max(np.abs(value-x)),np.max(np.abs(value+x))) if k[1]=='rotation' else np.max(np.abs(value-x));max_action_error=max(max_action_error,float(err))
assert max_action_error<1e-4, max_action_error
# Compare actual hard-cut source pose to largest new adjacent key movement for both transition windows.
def jump(a,b,dt=1/60):
 f,m,_=metric(a);g,n,_=metric(b);return {'foot_joint_max_delta_m':float(np.max(np.linalg.norm(f-g,axis=1))),'body_joint_rot_max_deg':max(angle(a[k],b[k]) for k in bodyrot),'plate_rot_deg':angle(a[(plate,'rotation')],b[(plate,'rotation')])}
old1=jump(sample(0,T1),sample(1,0));old2=jump(sample(1,rphase+T2-T1),qattack);trans=[]
for tag,ta,tb1,old in [('walk_run',T1,T1+B1,old1),('run_action',T2,TA,old2)]:
 ii=np.where((ts[:-1]>=ta-1/60)&(ts[1:]<=tb1+1/60))[0];jsq=[jump(poses[k],poses[k+1]) for k in ii];new={k:max(v[k] for v in jsq) for k in old};m=np.array(ground_after)[(ts>=ta)&(ts<=tb1)]
 trans.append({'transition':tag,'hard_cut_pose_jump':old,'continuous_max_adjacent_key_jump':new,'duration_s':tb1-ta,'actual_min_boot_y':float(m.min()),'actual_max_boot_y':float(m.max())})
print('TRANSITION_METRICS',trans,'floor max correction',max(abs(np.array(corrections))), 'action key max error',max_action_error,flush=True)
# No blanket speed or motion retiming. Keep all exact source curves in original146 animations.
def pack(a,typ):
 a=np.ascontiguousarray(a,dtype='<f4');buf.extend(b'\0'*((-len(buf))%4));vi=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes});buf.extend(a.tobytes());i=len(j['accessors']);z={'bufferView':vi,'componentType':5126,'count':len(a),'type':typ};
 if typ=='SCALAR':z.update({'min':[float(a.min())],'max':[float(a.max())]})
 j['accessors'].append(z);return i
clip={'name':'mare_walk_run_shield2_continuous_review','channels':[],'samplers':[]};ti=pack(ts.reshape(-1,1),'SCALAR')
for k in keys:
 vals=np.array([p[k] for p in poses],np.float32)
 if k[1]=='rotation':
  for i in range(1,len(vals)):
   if vals[i]@vals[i-1]<0:vals[i]*=-1
 ai=pack(vals,'VEC4' if k[1]=='rotation' else 'VEC3');si=len(clip['samplers']);clip['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'});clip['channels'].append({'sampler':si,'target':{'node':k[0],'path':k[1]}})
j['animations'].append(clip);assert j['animations'][:146]==tj['animations'] and j['nodes']==tj['nodes'] and j['meshes']==tj['meshes'] and j['skins']==tj['skins'] and bytes(buf[:len(tb)])==tb;j['buffers'][0]['byteLength']=len(buf);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf)
receipt={'status':'HOLD_CONTINUOUS_VIRTUAL_MOTION_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'source_clips':names,'output_clip':clip['name'],'source146_animations_exact':True,'original_bin_prefix_exact':True,'geometry_skin_nodes_exact':True,'channels':len(keys),'keys':len(ts),'duration_seconds':float(END),'timeline':{'walk_run_start':float(T1),'walk_run_blend':B1,'run_action_start':float(T2),'run_action_blend':B2,'action_exact_start':float(TA),'end':float(END),'walk_phase_at_switch':wphase,'run_phase_at_switch':rphase,'run_phase_at_action_transition':float(exitphase)},'phase_matching':{'canonical':hard,'chosen':matched},'transitions':trans,'actual_boot_floor_before_min':float(min(ground_before)),'actual_boot_floor_after_min':float(min(ground_after)),'max_new_floor_correction_m':float(max(abs(np.array(corrections)))),'exact_source_action_key_value_error_max':max_action_error,'shield2_previous_grip_hold_preserved':True,'visual_approval':False,'game_registration':False};out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));print(sha(out),flush=True)
