"""Correct composite-only death ground placement, keeping exact approved source horse tracks."""
from knight_maker import *
P=ROOT/'output';path=P/'knight.glb';j,b=read_glb(path.read_bytes());w=Writer(j,b);N=j['nodes'];names={n['name']:i for i,n in enumerate(N)};a=next(x for x in w.j['animations'] if x['name']=='death');tr=raw_tracks(j,b,a);end=max(t[-1] for t,_,_ in tr.values());ts=np.linspace(0,end,116,dtype=np.float32)
def prep(i):
 p=j['meshes'][N[i]['mesh']]['primitives'][0];at=p['attributes'];v=access(j,b,at['POSITION']);q=access(j,b,at['JOINTS_0']).astype(int);wt=access(j,b,at['WEIGHTS_0']);sk=j['skins'][N[i]['skin']];ib=access(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);return np.c_[v,np.ones(len(v))],q,wt,sk['joints'],ib
def skin(d,G):
 v,q,wt,k,ib=d;M=np.stack([G[z] for z in k])@ib;return np.einsum('nv,nvi->ni',wt,np.einsum('nvij,nj->nvi',M[q],v))[:,:3]
hip=names['rider_anchor'];seat=names['saddle'];ri=prep(names['knight_rider_mesh']);hi=[prep(i) for i,n in enumerate(N) if n.get('skin')==0 and 'mesh'in n];wrap=len(N);w.j['nodes'].append({'name':'composite_death_ground_correction','children':[0]});w.j['scenes'][0]['nodes']=[wrap]
def add(node,path,vals):
 i=w.arr(ts,'SCALAR',limits=True);o=w.arr(np.asarray(vals,np.float32),'VEC3');a['samplers'].append({'input':i,'output':o,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':node,'path':path}})
root=[];delta=[];reins={-1:[],1:[]};lengths={-1:[],1:[]};rots={-1:[],1:[]}
for t in ts:
 G=global_pose(N,tr,float(t));y=min(skin(d,G)[:,1].min() for d in hi);ry=skin(ri,G)[:,1].min();lift=max(0,-float(y)+.003);radd=max(0,-float(ry)-lift+.003);local=G[seat][:3,:3].T@np.array([0,radd,0]);root.append([0,lift,0]);delta.append(np.array(N[hip]['translation'])+local)
 for sg,side in [(-1,'r'),(1,'l')]:
  rn=G[names['rider_rein_extension_'+side]];start=rn[:3,3];e=(rn@np.array([0,1,0,1.]))[:3];v=e+np.array([0,radd,0])-start;lengths[sg].append([.28,np.linalg.norm(v),.28]);rots[sg].append(qalign(np.array([0.,1,0]),v).as_quat())
add(wrap,'translation',root);add(hip,'translation',delta)
for sg,side in [(-1,'r'),(1,'l')]:
 nn=names['rider_rein_extension_'+side];a['channels']=[c for c in a['channels'] if not(c['target']['node']==nn and c['target']['path'] in ['rotation','scale'])]
 add(nn,'scale',lengths[sg]);i=w.arr(ts,'SCALAR',limits=True);o=w.arr(np.asarray(rots[sg],np.float32),'VEC4');a['samplers'].append({'input':i,'output':o,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':nn,'path':'rotation'}})
w.save(path);d=path.read_bytes();rec=json.loads((P/'knight_receipt.json').read_text());rec['sha256']=hashlib.sha256(d).hexdigest();rec['git_blob']=sha_git(d);rec['death_composite_ground_offset']={'horse_max_lift_m':float(np.array(root)[:,1].max()),'additional_rider_lift_m':float(max(np.linalg.norm(x-np.array(N[hip]['translation'])) for x in delta)),'samples':len(ts),'source_horse_local_tracks_exact':True,'rider_detaches_from_seat_during_fall':True,'reason':'Approved horse die penetrates ground in composite; separate parent and rider-anchor correction required. New death pose must remain visual HOLD unless reviewed.'};(P/'knight_receipt.json').write_text(json.dumps(rec,indent=2));print(rec['death_composite_ground_offset'])
