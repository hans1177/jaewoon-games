"""Review-only virtual left shield attachment onto exact bilateral source-hand base.
All 139 original body/motion objects/binary bytes untouched. Added gear tracks only on 3 review copies.
"""
import sys,copy,json,hashlib,struct,pathlib,numpy as np
from scipy.spatial.transform import Rotation
BASE='3c1c2b11f6bdc1aecc3e5cb3c58b79abea02fedb02c2b9376af12098d148371b';base,out=map(pathlib.Path,sys.argv[1:3]);sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(base)==BASE and not out.exists()
def load(p):
 d=p.read_bytes();n=struct.unpack_from('<I',d,12)[0];return json.loads(d[20:20+n]),d[28+n:]
tj,tb=load(base);j=copy.deepcopy(tj);buf=bytearray(tb)
def accessor(i):
 a=tj['accessors'][i];v=tj['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];assert v.get('byteStride',n*np.dtype(dt).itemsize)==n*np.dtype(dt).itemsize;return np.frombuffer(tb,dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n).copy()
def read_clip(a):
 data={};t=None;ti=None
 for c in a['channels']:
  if c['target']['node'] not in js:continue
  s=a['samplers'][c['sampler']];v=accessor(s['input']);k=(c['target']['node'],c['target']['path']);data[k]=accessor(s['output']);
  if t is None:t=v;ti=s['input']
  else:assert np.array_equal(t,v)
 return t,ti,data
def unit(x):return x/np.linalg.norm(x)
def align(a,b):
 a,b=unit(a),unit(b);c=np.cross(a,b);d=np.clip(np.dot(a,b),-1,1);return Rotation.from_rotvec(unit(c)*np.arccos(d)) if np.linalg.norm(c)>1e-10 else Rotation.identity()
js=tj['skins'][0]['joints'];assert len(js)==17 and len(tj['skins'][1]['joints'])==49 and len(tj['animations'])==143;assert all(tj['nodes'][i]['name'] in ['root','hips','spine','neck','head','upper_arm.L','forearm.L','hand.L','upper_arm.R','forearm.R','hand.R','thigh.L','shin.L','foot.L','thigh.R','shin.R','foot.R'] for i in js);names={tj['nodes'][i]['name']:i for i in js};parent={c:i for i,n in enumerate(tj['nodes']) for c in n.get('children',[])}
def glob(poses=None):
 poses=poses or {};rs={};ps={}
 for i in js:
  n=tj['nodes'][i];p=parent.get(i);r=Rotation.from_quat(poses.get((i,'rotation'),n.get('rotation',[0,0,0,1])));t=np.asarray(poses.get((i,'translation'),n.get('translation',[0,0,0])),float)
  if p in rs:rs[i]=rs[p]*r;ps[i]=ps[p]+rs[p].apply(t)
  else:assert p not in js;rs[i]=r;ps[i]=t
 return rs,ps
tr,to=glob();f=names['forearm.L'];h=names['hand.L'];root=names['root'];spine=names['spine'];seat=np.array([.57074823,.81789092,.02702287]);g=unit(np.array([.89776143,.30835301,.3145518]));bk=unit(np.array([.29397064,.11237887,-.94918505]));n0=-bk;assert abs(np.dot(g,n0))<1e-6;gl=tr[h].inv().apply(g);sl=tr[h].inv().apply(seat-to[h]);nl=tr[h].inv().apply(n0)
# Exact authored rigid plate and grip. No mesh geometry changes.
plate=accessor(tj['meshes'][9]['primitives'][0]['attributes']['POSITION']);grip=accessor(tj['meshes'][20]['primitives'][0]['attributes']['POSITION']);pc=plate.mean(0);gc=grip.mean(0);ev,evec=np.linalg.eigh(np.cov(plate.T));oldn=evec[:,0];oldn*=np.sign(np.dot(oldn,[0,0,1.]));oldu=unit((plate[0]+plate[11])*.5-plate[6]);oldu=unit(oldu-oldn*np.dot(oldu,oldn));oldr=unit(np.cross(oldu,oldn));oldB=np.column_stack([oldr,oldu,oldn]);assert np.linalg.det(oldB)>.999
_,evec=np.linalg.eigh(np.cov(grip.T));oldg=evec[:,-1];oldg*=np.sign(np.dot(oldg,[.36966738,.92916417,0.]));rg=align(oldg,g);global_grip_r=rg*tr[f];global_grip_t=rg.apply(to[f]-gc)+seat;grip_local_r=tr[h].inv()*global_grip_r;grip_local_t=tr[h].inv().apply(global_grip_t-to[h])
def pack(data,component,typ,target=None):
 a=np.ascontiguousarray(data);buf.extend(b'\0'*((-len(buf))%4));vi=len(j['bufferViews']);view={'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes};
 if target:view['target']=target
 j['bufferViews'].append(view);buf.extend(a.tobytes());i=len(j['accessors']);j['accessors'].append({'bufferView':vi,'componentType':component,'count':len(a),'type':typ});return i
angles=np.arange(72)*2*np.pi/72;co=np.cos(angles);si=np.sin(angles);world_up=np.array([0.,1.,0.])
def candidates(br,bp):
 gg=br[h].apply(gl);bb=br[h].apply(nl);bb=unit(bb-gg*np.dot(bb,gg));cc=unit(np.cross(gg,bb));norm=bb[None,:]*co[:,None]+cc[None,:]*si[:,None];ups=world_up[None,:]-norm*norm[:,1,None];ny=np.linalg.norm(ups,axis=1);ups/=np.maximum(ny[:,None],1e-12);rights=np.cross(ups,norm);C=bp[h]+br[h].apply(sl);rad=C-bp[spine];rad[1]=0;rad=unit(rad);front=br[root].apply(tr[root].inv().apply([0,0,1.]));front[1]=0;front=unit(front);oo=unit(.60*front+.40*rad);od=norm@oo;fd=norm@front;allowed=(ny>=.60)&(od>=.015)&(fd>=-.08);cost=2.5*(1-od)+.7*(1-ny)+.2*(1-fd);cost[~allowed]=1e12;return norm,ups,rights,C,od,fd,ny,cost,gg,oo
def solve(seq):
 cs=[candidates(br,bp) for br,bp in seq];paths=[];d=cs[0][7].copy();assert np.min(d)<1e11
 for k in range(1,len(cs)):
  a=cs[k-1];z=cs[k];traces=a[0]@z[0].T+a[1]@z[1].T+a[2]@z[2].T;ang=np.arccos(np.clip((traces-1)*.5,-1,1));pen=4.*ang**2;pen[ang>np.radians(48)]=1e12;v=d[:,None]+pen;prev=np.argmin(v,axis=0);d=v[prev,np.arange(len(angles))]+z[7];paths.append(prev)
 if np.min(d)>=1e11:return None
 idx=[int(np.argmin(d))]
 for p in reversed(paths):idx.append(int(p[idx[-1]]))
 return cs,idx[::-1]
def local_plate(br,bp,ca,k):
 n,u,r,C=ca[0][k],ca[1][k],ca[2][k],ca[3];B=np.column_stack([r,u,n]);rp=Rotation.from_matrix(B@oldB.T);t=C+rp.apply(to[f]-gc);rr=rp*tr[f];return (br[h].inv()*rr).as_quat(),br[h].inv().apply(t-bp[h]),rp,t
ca=candidates(tr,to);k=int(np.argmin(ca[7]));assert ca[7][k]<1e11;pq,pt,_,_=local_plate(tr,to,ca,k)
pnode=len(j['nodes']);gnode=pnode+1;j['nodes'].extend([{'name':'ReviewShieldPlateAttach','translation':pt.tolist(),'rotation':pq.tolist()},{'name':'ReviewShieldGripAttach','translation':grip_local_t.tolist(),'rotation':grip_local_r.as_quat().tolist()}]);j['nodes'][h].setdefault('children',[]).extend([pnode,gnode]);skin=j['skins'][0];oldmat=accessor(skin['inverseBindMatrices']);assert oldmat.shape==(17,16);skin['joints'] += [pnode,gnode];skin['inverseBindMatrices']=pack(np.concatenate([oldmat,oldmat[6:7],oldmat[6:7]]).astype('<f4'),5126,'MAT4')
for mesh,node,z in [(9,26,17),(20,37,18)]:
 pr=j['meshes'][mesh]['primitives'][0];assert j['nodes'][node]['skin']==0;raw=accessor(pr['attributes']['JOINTS_0']);w=accessor(pr['attributes']['WEIGHTS_0']);assert np.unique(raw[w>0]).tolist()==[6];jj=raw.copy();jj[w>0]=z;pr['attributes']['JOINTS_0']=pack(jj.astype('u1'),5121,'VEC4',34962)
clips=['mare_walk_shield_both_grip_review','mare_run_shield_both_grip_review','mare_shield_2_both_grip_review'];look={a['name']:i for i,a in enumerate(tj['animations'])};reports=[]
for name in clips:
 idx=look[name];tt,ti,td=read_clip(tj['animations'][idx]);seq=[glob({k:v[i] for k,v in td.items()}) for i in range(len(tt))];ans=solve(seq);assert ans is not None,name;cs,ks=ans;qs=[];ts=[];up=[];outward=[];front=[];gerr=[];jumps=[];prev=None;gds=[]
 for (br,bp),ca,k in zip(seq,cs,ks):
  q,t,rp,wt=local_plate(br,bp,ca,k);qs.append(q);ts.append(t);up.append(float(ca[6][k]));outward.append(float(ca[4][k]));front.append(float(ca[5][k]));gerr.append(abs(float(ca[0][k]@ca[8])));
  if prev is not None:jumps.append(float(np.degrees((prev.inv()*rp).magnitude())))
  prev=rp;world_r=br[h]*grip_local_r;world_t=bp[h]+br[h].apply(grip_local_t);world_center=world_r.apply(tr[f].inv().apply(gc-to[f]))+world_t;gds.append(float(np.linalg.norm(world_center-ca[3])))
 assert min(up)>=.60-1e-9 and min(outward)>=.015-1e-9 and max(gerr)<1e-6 and max(gds)<1e-7 and max(jumps)<48.0001
 qs=np.asarray(qs,np.float32)
 for k in range(1,len(qs)):
  if qs[k]@qs[k-1]<0:qs[k]*=-1
 dst=j['animations'][idx]
 for path,values,typ in [('rotation',qs,'VEC4'),('translation',np.asarray(ts,np.float32),'VEC3')]:
  ai=pack(values,5126,typ);i=len(dst['samplers']);dst['samplers'].append({'input':ti,'output':ai,'interpolation':'LINEAR'});dst['channels'].append({'sampler':i,'target':{'node':pnode,'path':path}})
 reports.append({'name':name,'frames':len(tt),'up_dot_world_y_min':min(up),'outward_dot_min':min(outward),'front_dot_min':min(front),'grip_tangent_abs_max':max(gerr),'hand_seat_error_max_m':max(gds),'plate_frame_rotation_max_deg':max(jumps)});print(reports[-1],flush=True)
assert bytes(buf[:len(tb)])==tb and j['skins'][1]==tj['skins'][1] and j['skins'][0]['joints'][:17]==tj['skins'][0]['joints'];assert j['animations'][:139]==tj['animations'][:139];assert all(j['animations'][i]['channels'][:len(a['channels'])]==a['channels'] and j['animations'][i]['samplers'][:len(a['samplers'])]==a['samplers'] for i,a in enumerate(tj['animations']));assert all(j['meshes'][k]==tj['meshes'][k] for k in range(len(j['meshes'])) if k not in [9,20]);assert all(j['meshes'][k]['primitives'][0]['attributes'][a]==v for k in [9,20] for a,v in tj['meshes'][k]['primitives'][0]['attributes'].items() if a!='JOINTS_0')
j['buffers'][0]['byteLength']=len(buf);z=json.dumps(j,separators=(',',':')).encode();z+=b' '*((-len(z))%4);out.write_bytes(struct.pack('<4sII',b'glTF',2,12+8+len(z)+8+len(buf))+struct.pack('<II',len(z),0x4E4F534A)+z+struct.pack('<II',len(buf),0x004E4942)+buf)
receipt={'status':'HOLD_VISUAL_INTEGRATED_BOTH_GRIP_AND_LEFT_SHIELD_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'original_139_animations_exact':True,'all_original_body_digit_curves_and_BIN_exact':True,'added_auxiliary_joints':[pnode,gnode],'existing_body_digit_bones_exact':True,'shield_geometry_position_normal_uv_index_arrays_exact':True,'gear_only_skin_joint_remaps':[9,20],'changed_review_clips':clips,'reports':reports,'source_palm_seat_rest':seat.tolist(),'source_palm_grip_axis_rest':g.tolist(),'source_author_stance_commit':'d9af4546','source_forearm_orientation_conflict':'exact source normal near parallel to palm axis; visual upright, grip seating and character outward prioritized; source-normal equivalence not claimed','visual_approval':False,'game_registration':False};out.with_suffix('.json').write_text(json.dumps(receipt,indent=2));print(sha(out),flush=True)
