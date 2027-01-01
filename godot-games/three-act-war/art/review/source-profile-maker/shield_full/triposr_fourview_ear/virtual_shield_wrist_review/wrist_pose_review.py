"""Virtual-game left wrist/forearm + shield placement ONLY on three existing review copies.
All original139 animations, original mesh arrays/joints and root/right/legs/digit tracks untouched.
"""
import sys,copy,json,hashlib,struct,pathlib,numpy as np
from scipy.spatial.transform import Rotation
BASE='290d1325dd3c0ac2d16d8ca19e15d7d436d5de0f3897e8f1ebdf7831dbc37519';base,out=map(pathlib.Path,sys.argv[1:3]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(base)==BASE and not out.exists()
def load(p):
 d=p.read_bytes();n=struct.unpack_from('<I',d,12)[0];return json.loads(d[20:20+n]),d[28+n:]
tj,tb=load(base);j=copy.deepcopy(tj);buf=bytearray(tb)
def accessor(i):
 a=tj['accessors'][i];v=tj['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];assert v.get('byteStride',n*np.dtype(dt).itemsize)==n*np.dtype(dt).itemsize;return np.frombuffer(tb,dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n).copy()
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
js=tj['skins'][0]['joints'][:17];assert len(js)==17 and len(tj['skins'][1]['joints'])==49 and len(tj['animations'])==143;names={tj['nodes'][i]['name']:i for i in js};parents={c:i for i,n in enumerate(tj['nodes']) for c in n.get('children',[])}
def glob(poses=None):
 poses=poses or {};rs={};ps={}
 for i in js:
  n=tj['nodes'][i];p=parents.get(i);r=Rotation.from_quat(poses.get((i,'rotation'),n.get('rotation',[0,0,0,1])));t=np.asarray(poses.get((i,'translation'),n.get('translation',[0,0,0])),float)
  if p in rs:rs[i]=rs[p]*r;ps[i]=ps[p]+rs[p].apply(t)
  else:assert p not in js;rs[i]=r;ps[i]=t
 return rs,ps
def read_clip(a):
 data={};t=None;ti=None
 for c in a['channels']:
  if c['target']['node'] not in js:continue
  s=a['samplers'][c['sampler']];v=accessor(s['input']);k=(c['target']['node'],c['target']['path']);data[k]=accessor(s['output']);
  if t is None:t=v;ti=s['input']
  else:assert np.array_equal(t,v)
 return t,ti,data
tr,to=glob();f=names['forearm.L'];h=names['hand.L'];root=names['root'];spine=names['spine'];pn=next(i for i,n in enumerate(tj['nodes']) if n['name']=='ReviewShieldPlateAttach');gn=next(i for i,n in enumerate(tj['nodes']) if n['name']=='ReviewShieldGripAttach');assert parents[pn]==h and parents[gn]==h
seat=np.array([.57074823,.81789092,.02702287]);g0=unit(np.array([.89776143,.30835301,.3145518]));n0=-unit(np.array([.29397064,.11237887,-.94918505]));gl=tr[h].inv().apply(g0);sl=tr[h].inv().apply(seat-to[h]);nl=tr[h].inv().apply(n0)
plate=accessor(tj['meshes'][9]['primitives'][0]['attributes']['POSITION']);grip=accessor(tj['meshes'][20]['primitives'][0]['attributes']['POSITION']);gc=grip.mean(0);ev,evec=np.linalg.eigh(np.cov(plate.T));oldn=evec[:,0];oldn*=np.sign(np.dot(oldn,[0,0,1.]));oldu=unit((plate[0]+plate[11])*.5-plate[6]);oldu=unit(oldu-oldn*np.dot(oldu,oldn));oldr=unit(np.cross(oldu,oldn));oldB=np.column_stack([oldr,oldu,oldn]);assert np.linalg.det(oldB)>.999
# Conservative virtual animation pose search; at most 65deg forearm roll, 28deg added wrist tilt.
# At every actual source key, the plate remains upright and visibly frontal/outward, with real palm axis tangent.
worldup=np.array([0.,1.,0.]);roll_values=np.arange(-65,66,5.);roll_rad=np.radians(roll_values)
def candidates(br,bp,attack):
 axis=unit(bp[h]-bp[f]);g=br[h].apply(gl);pal=br[h].apply(nl);hand=bp[h];C0=hand+br[h].apply(sl);rad=C0-bp[spine];rad[1]=0;rad=unit(rad);front=br[root].apply(tr[root].inv().apply([0,0,1.]));front[1]=0;front=unit(front);outward=unit(.68*front+.32*rad);yaw=np.radians(np.arange(-40,41,5.) if not attack else np.arange(-55,56,5.));tilt=np.radians([-15,-5,0,5,15] if not attack else [-25,-15,0,15,25]);n_h=Rotation.from_rotvec(yaw[:,None]*worldup).apply(np.broadcast_to(outward,(len(yaw),3)).copy());N=np.repeat(n_h,len(tilt),0)*np.tile(np.cos(tilt),len(yaw))[:,None]+worldup*np.tile(np.sin(tilt),len(yaw))[:,None];N=unit(N);FR=N@front;RD=N@rad;UP=np.sqrt(1-N[:,1]**2)
 R=Rotation.from_rotvec(roll_rad[:,None]*axis);G=R.apply(np.broadcast_to(g,(len(R),3)).copy());P=R.apply(np.broadcast_to(pal,(len(R),3)).copy());D=G@N.T;delta=np.degrees(np.arcsin(np.clip(np.abs(D),0,1)));target=unit(G[:,None,:]-D[:,:,None]*N[None,:,:]);cross=np.cross(G[:,None,:],target);ang=np.arccos(np.clip((G[:,None,:]*target).sum(2),-1,1));rv=unit(cross)*ang[:,:,None];Rw=Rotation.from_rotvec(rv.reshape(-1,3));pal2=Rw.apply(np.broadcast_to(P[:,None,:],target.shape).reshape(-1,3).copy()).reshape(target.shape);PD=(pal2*N[None,:,:]).sum(2)
 ok=(delta<=28.0001)&(FR[None,:]>=(.72 if not attack else .50))&(RD[None,:]>=.02)&(UP[None,:]>=.88)&(PD>=.30)
 cost=(roll_values[:,None]/65.)**2*.85+(delta/28.)**2*1.2+(.85-FR[None,:]).clip(min=0)*2+(1-PD)*.65+(1-UP[None,:])*.8
 ri,ni=np.where(ok);order=np.argsort(cost[ri,ni])[:85];ri,ni=ri[order],ni[order]
 if not len(ri):return None,{'min_delta':float(delta.min()),'max_front':float(FR.max()),'max_palm_normal_dot':float(PD.max()),'num_feasible':0}
 ret=[]
 for r,k in zip(ri,ni):
  rw=Rotation.from_rotvec(rv[r,k]);rf=R[r]*br[f];rh=rw*R[r]*br[h];nn=N[k];uu=unit(worldup-nn*nn[1]);rr=unit(np.cross(uu,nn));rp=Rotation.from_matrix(np.column_stack([rr,uu,nn])@oldB.T);C=hand+rh.apply(sl);wt=C+rp.apply(to[f]-gc);wr=rp*tr[f];pt=rh.inv().apply(wt-hand);pq=(rh.inv()*wr).as_quat();ret.append({'roll':float(roll_values[r]),'delta':float(delta[r,k]),'cost':float(cost[r,k]),'rf':rf,'rh':rh,'normal':nn,'up':uu,'rplate':rp,'plate_t':pt,'plate_q':pq,'grip_tangent':abs(float(nn@rh.apply(gl))),'palm_dot':float(PD[r,k]),'front_dot':float(FR[k]),'radial_dot':float(RD[k]),'up_dot':float(UP[k]),'seat':C})
 return ret,{'num_feasible':len(ri)}
def solve(seq,attack):
 frames=[];diag=[]
 for i,(br,bp) in enumerate(seq):
  c,d=candidates(br,bp,attack);diag.append(d)
  if c is None:return None,{'failed_frame':i,'diagnostic':d}
  frames.append(c)
 # Unchanged source aim/positions preserved; avoid clip-specific snap by DP over feasible states.
 costs=np.array([x['cost'] for x in frames[0]]);paths=[]
 for k in range(1,len(frames)):
  a,z=frames[k-1],frames[k];ar=np.array([v['roll'] for v in a]);zr=np.array([v['roll'] for v in z]);dr=np.abs(ar[:,None]-zr[None,:]);aq=np.array([v['rplate'].as_quat() for v in a]);zq=np.array([v['rplate'].as_quat() for v in z]);dp=np.degrees(2*np.arccos(np.clip(np.abs(aq@zq.T),0,1)));ah=np.array([v['rh'].as_quat() for v in a]);zh=np.array([v['rh'].as_quat() for v in z]);dh=np.degrees(2*np.arccos(np.clip(np.abs(ah@zh.T),0,1)));pen=(dr/12.)**2*.6+(dp/20.)**2*.8+(dh/25.)**2*.5;pen[(dr>20)|(dp>40)|(dh>50)]=1e10;v=costs[:,None]+pen;p=np.argmin(v,axis=0);costs=v[p,np.arange(len(z))]+np.array([x['cost'] for x in z]);paths.append(p)
 if costs.min()>=1e9:return None,{'failed':'no continuous feasible path','min_cost':float(costs.min())}
 idx=[int(np.argmin(costs))]
 for p in reversed(paths):idx.append(int(p[idx[-1]]))
 return [f[i] for f,i in zip(frames,idx[::-1])],{'min_candidates_per_frame':min(x['num_feasible'] for x in diag)}
def pack(data,typ):
 a=np.ascontiguousarray(data,dtype='<f4');buf.extend(b'\0'*((-len(buf))%4));vi=len(j['bufferViews']);j['bufferViews'].append({'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes});buf.extend(a.tobytes());i=len(j['accessors']);j['accessors'].append({'bufferView':vi,'componentType':5126,'count':len(a),'type':typ});return i
def qnorm(q):
 q=np.asarray(q,np.float32)
 for i in range(1,len(q)):
  if q[i]@q[i-1]<0:q[i]*=-1
 return q
clips=['mare_walk_shield_both_grip_review','mare_run_shield_both_grip_review','mare_shield_2_both_grip_review'];look={a['name']:i for i,a in enumerate(tj['animations'])};reports=[];edited=[]
for name in clips:
 idx=look[name];tt,ti,td=read_clip(tj['animations'][idx]);seq=[glob({k:v[i] for k,v in td.items()}) for i in range(len(tt))];path,diag=solve(seq,'shield_2' in name)
 if path is None:reports.append({'name':name,'status':'HOLD_NO_FEASIBLE_LEFT_WRIST_POSE','diagnostic':diag});print(reports[-1],flush=True);continue
 fq=[];hq=[];pq=[];pt=[];wpos=[];foreaxis=[];jumps=[];prev=None
 for i,((br,bp),v) in enumerate(zip(seq,path)):
  rf=v['rf'];rh=v['rh'];fq.append((br[parents[f]].inv()*rf).as_quat());hq.append((rf.inv()*rh).as_quat());pq.append(v['plate_q']);pt.append(v['plate_t']);wold=bp[h];wnew=bp[f]+rf.apply(np.asarray(tj['nodes'][h]['translation']));wpos.append(float(np.linalg.norm(wnew-wold)));foreaxis.append(float(np.linalg.norm(unit(wnew-bp[f])-unit(wold-bp[f]))));
  if prev is not None:jumps.append(float(np.degrees((prev.inv()*v['rplate']).magnitude())))
  prev=v['rplate']
 assert max(wpos)<1e-6 and max(foreaxis)<1e-6 and max(v['grip_tangent'] for v in path)<1e-6
 dst=j['animations'][idx];repl={(f,'rotation'):(qnorm(fq),'VEC4'),(h,'rotation'):(qnorm(hq),'VEC4'),(pn,'rotation'):(qnorm(pq),'VEC4'),(pn,'translation'):(np.asarray(pt,np.float32),'VEC3')};found=[]
 for c in dst['channels']:
  k=(c['target']['node'],c['target']['path'])
  if k in repl:
   s=dst['samplers'][c['sampler']];assert np.array_equal(accessor(s['input']),tt);s['output']=pack(*repl[k]);found.append(k)
 assert set(found)==set(repl) and len(found)==4;edited.append(name);reports.append({'name':name,'status':'REVIEW_POSE_ONLY','frames':len(tt),'forearm_roll_abs_max_deg':max(abs(v['roll']) for v in path),'wrist_delta_max_deg':max(v['delta'] for v in path),'plate_front_dot_min':min(v['front_dot'] for v in path),'plate_outward_radial_dot_min':min(v['radial_dot'] for v in path),'plate_top_y_min':min(v['up_dot'] for v in path),'palm_normal_dot_min':min(v['palm_dot'] for v in path),'plate_frame_rotation_max_deg':max(jumps),'wrist_position_delta_max_m':max(wpos),'forearm_direction_delta_max':max(foreaxis),'grip_tangent_abs_max':max(v['grip_tangent'] for v in path),'diag':diag});print(reports[-1],flush=True)
receipt={'status':'HOLD_VIRTUAL_LEFT_WRIST_AND_SHIELD_VISUAL_REVIEW','base_sha256':sha(base),'edited_review_clips':edited,'reports':reports,'original_139_animations_exact':True,'root_right_legs_digit_curves_exact':True,'edited_track_targets':[f,h,pn],'geometry_and_bind_exact':True,'visual_approval':False,'game_registration':False};out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));assert edited,'no feasible reviewed clips';assert j['animations'][:139]==tj['animations'][:139] and j['nodes']==tj['nodes'] and j['skins']==tj['skins'] and j['meshes']==tj['meshes'] and bytes(buf[:len(tb)])==tb
for i,a in enumerate(tj['animations']):
 for c in a['channels']:
  k=(c['target']['node'],c['target']['path']);assert j['animations'][i]['channels']==a['channels'];
  if a['name'] not in edited or k not in {(f,'rotation'),(h,'rotation'),(pn,'rotation'),(pn,'translation')}:assert j['animations'][i]['samplers'][c['sampler']]==a['samplers'][c['sampler']]
j['buffers'][0]['byteLength']=len(buf);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf);receipt['output_sha256']=sha(out);out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));print(sha(out),flush=True)
