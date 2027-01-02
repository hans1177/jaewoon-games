"""Bounded death-only source-preserving dismount placement. No horse geometry or local motion changes."""
from cavalry_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';p=P/'cavalry.glb';j,b=read_glb(p.read_bytes());w=Writer(j,b);nodes=j['nodes'];names={n['name']:i for i,n in enumerate(nodes)}
def prep(i):
 q=j['meshes'][nodes[i]['mesh']]['primitives'][0];a=q['attributes'];v=access(j,b,a['POSITION']);k=access(j,b,a['JOINTS_0']).astype(int);wt=access(j,b,a['WEIGHTS_0']);sk=j['skins'][nodes[i]['skin']];ib=access(j,b,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);return np.c_[v,np.ones(len(v))],k,wt,sk['joints'],ib
def skin(d,G):
 v,k,wt,ids,ib=d;M=np.stack([G[z] for z in ids])@ib;return np.einsum('nv,nvi->ni',wt,np.einsum('nvij,nj->nvi',M[k],v))[:,:3]
seat=names['saddle'];anchor=names['rider_anchor'];pelvis=names['rider_pelvis'];hand=names['rider_hand_r'];hp=next(i for i,n in enumerate(nodes) if hand in n.get('children',[]))
rider=prep(names['cavalry_rider_mesh']);horse=[prep(i) for i,n in enumerate(nodes) if n.get('skin')==0 and 'mesh'in n];hs=j['skins'][0];hb=access(j,b,hs['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);sp=names['spine2'];spi=hs['joints'].index(sp)
base,br=read_glb((ROOT/'input/human_m.glb').read_bytes());gp=global_pos(base);bn={n['name']:i for i,n in enumerate(base['nodes'])};base_pelvis=gp[bn['pelvis']];lance_up=-unit(gp[bn['pinky_01_r']]-gp[bn['index_01_r']]);base_anchor=np.array(nodes[anchor]['translation'])
wrap=len(w.j['nodes']);w.j['nodes'].append({'name':'cavalry_death_ground_wrapper','children':[0]});w.j['scenes'][0]['nodes']=[wrap]
a=next(x for x in w.j['animations']if x['name']=='death');old=next(x for x in j['animations']if x['name']=='death');tr=raw_tracks(j,b,old);end=float(max(t[-1]for t,_,_ in tr.values()));ts=np.linspace(0,end,int(end*60)+2,dtype=np.float32);data={};rows=[]
def key(i,k,val):data.setdefault((i,k),[]).append(np.asarray(val))
def override(tr,i,k,v):tr[(i,k)]=(np.array([0.,1.]),np.array([v,v]),'LINEAR')
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
# Source horse rolls toward positive X, dismount to opposite side based actual final source mesh side distribution.
last=global_pose(nodes,tr,end);hf=np.concatenate([skin(d,last) for d in horse]);side=-1 if np.median(hf[:,0])>=0 else 1;print('mount death median x',np.median(hf[:,0]),'rider dismount side',side)
for t in ts:
 G=global_pose(nodes,tr,float(t));H=np.concatenate([skin(d,G)for d in horse]);lift=max(0.,.003-H[:,1].min());frac=float(t/end);rel=smooth((frac-.20)/.48);rel2=smooth((frac-.24)/.40)
 S=G[seat];R0=G[anchor][:3,:3]/SCALE;Rt=Rotation.from_euler('y',-side*9,degrees=True).as_matrix()@Rotation.from_euler('x',-90,degrees=True).as_matrix()
 R=Slerp([0,1],Rotation.from_matrix(np.stack([R0,Rt])))([rel])[0].as_matrix();pos0=G[pelvis][:3,3];target=np.array([side*1.46,.16-lift,.03]);pos=pos0*(1-rel)+target*rel;A=pos-R@(SCALE*base_pelvis);local=(np.linalg.inv(S)@np.r_[A,1])[:3];localq=Rotation.from_matrix(np.linalg.inv(S[:3,:3])@R).as_quat();temp=dict(tr);override(temp,anchor,'translation',local);override(temp,anchor,'rotation',localq)
 for s in ['l','r']:
  for joint in ['thigh','calf','foot']:
   i=names['rider_'+joint+'_'+s];oldq=eval_track(*tr[i,'rotation'][:2],'rotation',float(t));qq=Slerp([0,1],Rotation.from_quat(np.stack([oldq,[0,0,0,1]])))([rel2]).as_quat()[0];override(temp,i,'rotation',qq);key(i,'rotation',qq)
 G=global_pose(nodes,temp,float(t));pr=G[hp][:3,:3]/SCALE;hr=G[hand][:3,:3]/SCALE;desired=np.array([side*.22,0,.98]);rr=qalign(hr@lance_up,desired).as_matrix()@hr;baseq=Rotation.from_matrix(pr.T@hr).as_quat();targetq=Rotation.from_matrix(pr.T@rr).as_quat();qq=Slerp([0,1],Rotation.from_quat(np.stack([baseq,targetq])))([rel2]).as_quat()[0];override(temp,hand,'rotation',qq);key(hand,'rotation',qq)
 G=global_pose(nodes,temp,float(t));rv=skin(rider,G);need=max(0.,.006-(rv[:,1].min()+lift));local=local+np.linalg.inv(S[:3,:3])@np.array([0,need,0]);override(temp,anchor,'translation',local);G=global_pose(nodes,temp,float(t));rv=skin(rider,G)
 key(wrap,'translation',[0,lift,0]);key(anchor,'translation',local);key(anchor,'rotation',localq)
 # Retain actual approved horse reins from bit to saddle. As rider dismounts, added hand extensions retract to their original terminal.
 for s,sign in [('l',1),('r',-1)]:
  i=names['rider_rein_extension_'+s];M=G[sp]@hb[spi];start=(M@np.r_[sign*.16,1.86,.4,1])[:3];orig=global_pose(nodes,tr,float(t))[i]@np.array([0.,1.,0.,1.]);endp=orig[:3]*(1-rel)+start*rel;dv=endp-start;length=max(.001,float(np.linalg.norm(dv)));q=qalign(np.array([0.,1,0]),unit(dv)if np.linalg.norm(dv)>1e-7 else np.array([0.,1,0])).as_quat();key(i,'translation',start);key(i,'rotation',q);key(i,'scale',[.28*(1-rel)+.001*rel,length,.28*(1-rel)+.001*rel])
 rows.append({'t':float(t),'release_fraction':float(rel),'rider_min_y_mm':float((rv[:,1].min()+lift)*1000),'horse_min_y_mm':float((H[:,1].min()+lift)*1000),'nearest_rider_horse_vertex_mm':float(cKDTree(H).query(rv)[0].min()*1000),'rider_pelvis_world':(G[pelvis][:3,3]+[0,lift,0]).tolist(),'wrapper_lift_m':float(lift)})
for (i,k),vals in data.items():
 a['channels']=[c for c in a['channels']if not(c['target']['node']==i and c['target']['path']==k)];ti=w.arr(ts,'SCALAR',limits=True);oi=w.arr(np.asarray(vals,np.float32),'VEC4'if k=='rotation'else 'VEC3');a['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});a['channels'].append({'sampler':len(a['samplers'])-1,'target':{'node':i,'path':k}})
w.save(p);raw=p.read_bytes();r=json.loads((P/'cavalry_receipt.json').read_text());r['previous_composite_sha']=r['sha256'];r['git_blob']=sha_git(raw);r['sha256']=hashlib.sha256(raw).hexdigest();r['death_dismount']={'source_horse_local_curve_unchanged':True,'horse_geometry_unchanged':True,'rider_separate_side':int(side),'samples':rows,'final':rows[-1],'limitations':'Ground placement wrapper and source-derived rider dismount only; nearest vertex proxy not full signed collision.'};(P/'cavalry_receipt.json').write_text(json.dumps(r,indent=2));print('DEATH FIX',r['git_blob'],rows[-1],flush=True)
