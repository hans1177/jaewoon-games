"""Audit the emitted composite against exact approved mount, using evaluated skin matrices."""
from cavalry_maker import *
from collections import defaultdict
from scipy.spatial import cKDTree
P=ROOT/'output';j,b=read_glb((P/'cavalry.glb').read_bytes());h,hb=read_glb((ROOT/'input/cavalry_mount.glb').read_bytes())
r=json.loads((P/'cavalry_receipt.json').read_text());nodes=j['nodes'];names={n['name']:i for i,n in enumerate(nodes)}
parents=defaultdict(list)
for i,n in enumerate(nodes):
 for c in n.get('children',[]):parents[c].append(i)
assert all(len(x)==1 for x in parents.values())
def get_mesh(i):
 p=j['meshes'][nodes[i]['mesh']]['primitives'][0];a=p['attributes'];return tuple(access(j,b,a[k]) for k in ['POSITION','JOINTS_0','WEIGHTS_0'])
def skin(i,G):
 p,q,w=get_mesh(i);k=j['skins'][nodes[i]['skin']];ib=access(j,b,k['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);M=np.stack([G[z] for z in k['joints']])@ib
 return np.einsum('nv,nvi->ni',w,np.einsum('nvij,nj->nvi',M[q.astype(int)],np.c_[p,np.ones(len(p))]))[:,:3]
ri=names['cavalry_rider_mesh'];rp,rj,rw=get_mesh(ri);rk=j['skins'][nodes[ri]['skin']];rjb=[nodes[z]['name'] for z in rk['joints']]
hi=[i for i,n in enumerate(nodes) if n.get('skin')==0 and 'mesh'in n];Hbind=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);Rbind=access(j,b,rk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
sp=names['spine2'];spi=j['skins'][0]['joints'].index(sp);sole={}
for sign,side in [(-1,'r'),(1,'l')]:
 k=rjb.index('rider_foot_'+side);sole[side]=(rj[:,0]==k)&(rp[:,1]<.035)
 print(side,'sole vertex count',np.sum(sole[side]))
checks={}
for a in j['animations']:
 tr=raw_tracks(j,b,a);end=max(v[0][-1] for v in tr.values());rows=[]
 for t in np.linspace(0,end,25):
  G=global_pose(nodes,tr,t);R=skin(ri,G);H=np.concatenate([skin(i,G) for i in hi]);M=G[sp]@Hbind[spi]
  seat=G[names['saddle']];hip=G[names['rider_pelvis']][:3,3];sup=(seat@np.r_[HIP_OFFSET,1])[:3];foot={};reins={}
  for sign,side in [(-1,'r'),(1,'l')]:
   st=(M@np.r_[sign*.370,1.041,.135,1])[:3];s=R[sole[side]];local=s@seat[:3,:3];target=st@seat[:3,:3]
   hand=names['rider_hand_l'];handm=G[hand]@Rbind[rjb.index('rider_hand_l')];grip=np.array(r['rider_grip_local']['l']);gripworld=(handm@np.r_[grip,1])[:3]
   rn=G[names['rider_rein_extension_'+side]];rs=(M@np.r_[sign*.16,1.86,.4,1])[:3];re=rn@np.array([0.,1.,0.,1.]);foot[side]={'nearest_sole_vertex_mm':float(np.linalg.norm(s-st,axis=1).min()*1000),'sole_min_relative_support_mm':float((local[:,1].min()-target[1])*1000)};reins[side]={'cap_to_rein_start_mm':float(np.linalg.norm(rn[:3,3]-rs)*1000),'end_to_grip_center_mm':float(np.linalg.norm(re[:3]-gripworld)*1000)}
  rows.append({'t':float(t),'hip_to_saddle_expected_error_mm':float(np.linalg.norm(hip-sup)*1000),'horse_min_y_mm':float(H[:,1].min()*1000),'rider_min_y_mm':float(R[:,1].min()*1000),'foot':foot,'reins':reins})
 checks[a['name']]=rows
report={'source_horse_binary_prefix_exact':b[:len(hb)]==hb,'source_horse_meshes_exact':j['meshes'][:len(h['meshes'])]==h['meshes'],'source_horse_skin_exact':j['skins'][0]==h['skins'][0],'source_horse_materials_exact':j['materials'][0]==h['materials'][0],'duplicate_parents':{str(k):v for k,v in parents.items() if len(v)>1},'samples':checks}
(P/'cavalry_contact.json').write_text(json.dumps(report,indent=2));print({k:v for k,v in report.items() if k!='samples'})
for k,rows in checks.items():
 print(k,'hip err mm',max(x['hip_to_saddle_expected_error_mm'] for x in rows),'min horse/rider Y',min(x['horse_min_y_mm'] for x in rows),min(x['rider_min_y_mm'] for x in rows),'sole nearest mm',max(x['foot'][s]['nearest_sole_vertex_mm'] for x in rows for s in ['l','r']),'min sole support',min(x['foot'][s]['sole_min_relative_support_mm'] for x in rows for s in ['l','r']),'rein cap error',max(x['reins'][s]['cap_to_rein_start_mm'] for x in rows for s in ['l','r']))
