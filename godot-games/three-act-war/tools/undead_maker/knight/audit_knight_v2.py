"""Technical V2 before/after audit: exact locomotion, source tack and actual evaluated geometry."""
from knight_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';j,b=read_glb((P/'knight.glb').read_bytes());old,ob=read_glb((P/'knight_v1.glb').read_bytes());nodes=j['nodes'];names={n['name']:i for i,n in enumerate(nodes)};on={n['name']:i for i,n in enumerate(old['nodes'])}
def skin_prep(J,B,i):
 n=J['nodes'][i];p=J['meshes'][n['mesh']]['primitives'][0];a=p['attributes'];v=access(J,B,a['POSITION']);q=access(J,B,a['JOINTS_0']).astype(int);wt=access(J,B,a['WEIGHTS_0']);sk=J['skins'][n['skin']];ib=access(J,B,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);ix=np.unique(access(J,B,p['indices']).ravel());return np.c_[v[ix],np.ones(len(ix))],q[ix],wt[ix],sk['joints'],ib
def skin(d,G):
 v,q,wt,k,ib=d;M=np.stack([G[z] for z in k])@ib;return np.einsum('nv,nvi->ni',wt,np.einsum('nvij,nj->nvi',M[q],v))[:,:3]
def rig(j,b,i):
 k=j['skins'][i];ib=access(j,b,k['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);return k,ib
H=rig(j,b,0);R=rig(j,b,1)
def m(G,h,i):return G[i]@h[1][h[0]['joints'].index(i)]
hp=[skin_prep(j,b,i) for i,n in enumerate(nodes) if n.get('skin')==0 and 'mesh'in n];rp=skin_prep(j,b,names['knight_rider_mesh']);rd=rp[0][:,:3];pr=j['meshes'][nodes[names['knight_rider_mesh']]['mesh']]['primitives'][0];rf=access(j,b,pr['indices']).reshape(-1,3)
# The exact source fantasy prop is the last 168 triangles; compare geometry and
# hold clearance honestly as nearest vertex distance, not a signed penetration proof.
lance_idx=np.unique(rf[-168:].ravel());receipt=json.loads((P/'knight_receipt.json').read_text());grip=np.array(receipt['rider_grip_local']['l']);rbits=[nodes[z]['name'] for z in R[0]['joints']]
sole={s:(rp[1][:,0]==rbits.index('rider_foot_'+s))&(rd[:,1]<.035) for s in ['r','l']}
proof={}
for clip in ['walk','run']:
 a=next(a for a in old['animations'] if a['name']==clip);z=next(a for a in j['animations'] if a['name']==clip);at=raw_tracks(old,ob,a);zt=raw_tracks(j,b,z);exact=[]
 for (i,p),v in at.items():
  n=old['nodes'][i]['name'];k=(names[n],p)
  if n.startswith('rider_') and 'rein' not in n and p=='rotation' and k in zt:
   assert v[0].tobytes()==zt[k][0].tobytes() and v[1].tobytes()==zt[k][1].tobytes(),(clip,n);exact.append(n)
 proof[clip+'_exact_original_rider_rotation_channels']=exact
# Verify all six actual game clips and sampled geometry.
rows={}
for a in j['animations']:
 tr=raw_tracks(j,b,a);end=max(x[0][-1] for x in tr.values());res=[]
 for t in np.linspace(0,end,25):
  G=global_pose(nodes,tr,float(t));rv=skin(rp,G);hv=np.concatenate([skin(x,G) for x in hp]);tree=cKDTree(hv);ds=tree.query(rv[lance_idx],k=1)[0];leg={};reins={}
  seat=G[names['saddle']]
  for sg,s in [(-1,'r'),(1,'l')]:
   a0=G[names['rider_rein_bit_segment_'+s]];a1=G[names['rider_rein_extension_'+s]]
   bit=(m(G,H,names['head'])@np.r_[sg*.0912,1.985,1.410,1])[:3];g=(m(G,R,names['rider_hand_l'])@np.r_[grip+np.array([sg*.018,0,0]),1])[:3]
   reins[s]={'mouth_to_start_mm':float(np.linalg.norm(a0[:3,3]-bit)*1000),'segment_gap_mm':float(np.linalg.norm((a0@np.r_[0,1,0,1])[:3]-a1[:3,3])*1000),'hand_to_end_mm':float(np.linalg.norm((a1@np.r_[0,1,0,1])[:3]-g)*1000)}
   st=(m(G,H,names['spine2'])@np.r_[sg*.37,1.041,.135,1])[:3];leg[s]=float(np.linalg.norm(rv[sole[s]]-st,axis=1).min()*1000)
  res.append({'t':float(t),'horse_min_y_mm':float(hv[:,1].min()*1000),'rider_min_y_mm':float(rv[:,1].min()*1000),'lance_nearest_horse_vertex_mm':float(ds.min()*1000),'rider_nearest_horse_vertex_mm':float(tree.query(rv,k=1)[0].min()*1000),'rider_horse_aabb_gap_xyz_mm':(np.maximum(np.maximum(rv.min(0)-hv.max(0),hv.min(0)-rv.max(0)),0)*1000).tolist(),'sole_nearest_stirrup_mm':leg,'reins':reins})
 rows[a['name']]=res
proof['samples']=rows;proof['final_death']=rows['death'][-1];proof['limitations']='Nearest-vertex distance is not collision-volume proof; native visual views accompany these samples. Death rein hand disengagement intentional.'
(P/'knight_contact.json').write_text(json.dumps(proof,indent=2))
for k,z in rows.items():print(k,'floor mm horse/rider',min(x['horse_min_y_mm'] for x in z),min(x['rider_min_y_mm'] for x in z),'lance min',min(x['lance_nearest_horse_vertex_mm'] for x in z),'mouth+segment max',max(max(x['reins'][s]['mouth_to_start_mm'],x['reins'][s]['segment_gap_mm']) for x in z for s in ('l','r')),'end hand max',max(x['reins'][s]['hand_to_end_mm'] for x in z for s in ('l','r')))
print('death final',proof['final_death'])
