"""Measure actual before/after skinned root contact across seven unchanged original clips."""
from pathlib import Path
import sys,json,hashlib,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R.parent/'references'))
from assemble_geometry import assemble
from undead_maker import read_glb,access
a,ab=read_glb((R.parent/'head_size_review/royal_head.glb').read_bytes());b,bb=read_glb((R/'royal_side.glb').read_bytes());assert a['nodes']==b['nodes'] and a['skins']==b['skins'] and a['animations']==b['animations'] and bb[:len(ab)]==ab
qa=a['meshes'][0]['primitives'][0];qb=b['meshes'][0]['primitives'][0];p,n,u,J,W,F,tags=assemble();P0=access(a,ab,qa['attributes']['POSITION']);P1=access(b,bb,qb['attributes']['POSITION']);J0=access(a,ab,qa['attributes']['JOINTS_0']);J1=access(b,bb,qb['attributes']['JOINTS_0']);W0=access(a,ab,qa['attributes']['WEIGHTS_0']);W1=access(b,bb,qb['attributes']['WEIGHTS_0']);F1=access(b,bb,qb['indices']).reshape(-1,3);assert np.array_equal(F1[:len(F)],F)
allowed=np.unique(F[np.isin(tags,['tassets','tabard_long'])]);other=np.setdiff1d(np.arange(len(P0)),allowed);assert np.array_equal(P0[other],P1[other]);assert np.array_equal(J0[other],J1[other]);assert np.array_equal(W0[other],W1[other])
for k in ['NORMAL','TEXCOORD_0']:
 x=access(a,ab,qa['attributes'][k]);y=access(b,bb,qb['attributes'][k]);assert np.array_equal(x[other],y[other])
base=np.unique(F[tags=='base_body']);base=base[(P0[base,1]>.70)&(P0[base,1]<1.36)];roots={k:np.unique(F[tags==k])for k in ['tassets','tabard_long']}
for k,v in roots.items():roots[k]=v[(P0[v,1]>1.16)&(P0[v,2]<0)]
boot=np.unique(F[tags=='boots']);sole=boot[P0[boot,1]<.03];IB=access(a,ab,a['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);par={c:i for i,x in enumerate(a['nodes'])for c in x.get('children',[])};h0=np.c_[P0,np.ones(len(P0))];h1=np.c_[P1,np.ones(len(P1))];report={}
for anim in a['animations']:
 tracks=[]
 for c in anim['channels']:
  s=anim['samplers'][c['sampler']];ts=access(a,ab,s['input']).ravel();v=access(a,ab,s['output']);pa=c['target']['path'];tracks.append((c['target']['node'],pa,ts,v,Slerp(ts,Rotation.from_quat(v))if pa=='rotation' and len(ts)>1 else None))
 rows=[];T=max(float(t[-1])for nd,k,t,x,s in tracks)
 for t in np.linspace(0,T,13):
  tr={}
  for nd,k,ts,v,s in tracks:
   tr[nd,k]=(s(np.clip(t,ts[0],ts[-1])).as_matrix() if s else Rotation.from_quat(v[0]).as_matrix())if k=='rotation' else np.array([np.interp(t,ts,v[:,q])for q in range(3)])
  G={}
  def go(i):
   if i not in G:
    node=a['nodes'][i];M=np.eye(4);M[:3,:3]=tr.get((i,'rotation'),Rotation.from_quat(node.get('rotation',[0,0,0,1])).as_matrix())*tr.get((i,'scale'),node.get('scale',[1,1,1]));M[:3,3]=tr.get((i,'translation'),node.get('translation',[0,0,0]));G[i]=go(par[i])@M if i in par else M
   return G[i]
  M=np.stack([go(i)for i in a['skins'][0]['joints']])@IB;old=np.einsum('nk,nkij,nj->ni',W0,M[J0],h0)[:,:3];new=np.einsum('nk,nkij,nj->ni',W1,M[J1],h1)[:,:3];assert np.array_equal(old[sole],new[sole])
  dt=cKDTree(old[base]);row={'t':float(t),'sole_floor_mm':float(old[sole,1].min()*1000),'old_floor_mm':float(old[:,1].min()*1000),'new_floor_mm':float(new[:,1].min()*1000)}
  for k,v in roots.items():
   d0=dt.query(old[v])[0];d1=dt.query(new[v])[0];row[k+'_before_median_mm']=float(np.median(d0)*1000);row[k+'_after_median_mm']=float(np.median(d1)*1000);row[k+'_before_max_mm']=float(d0.max()*1000);row[k+'_after_max_mm']=float(d1.max()*1000)
  dt2=cKDTree(new[allowed]);row['connector_nearest_old_clothing_mm']=float(dt2.query(new[len(P0):])[0].min()*1000);rows.append(row)
 report[anim['name']]={'samples':rows,'median_tasset_root_gap_before_mm':float(np.median([x['tassets_before_median_mm']for x in rows])),'median_tasset_root_gap_after_mm':float(np.median([x['tassets_after_median_mm']for x in rows])),'median_tabard_root_gap_before_mm':float(np.median([x['tabard_long_before_median_mm']for x in rows])),'median_tabard_root_gap_after_mm':float(np.median([x['tabard_long_after_median_mm']for x in rows])),'sole_min_mm':min(x['sole_floor_mm']for x in rows),'max_floor_delta_mm':max(abs(x['old_floor_mm']-x['new_floor_mm'])for x in rows)}
r={'original_rig_motions_and_unaffected_arrays_exact':True,'all_sampled_sole_vertices_exact':True,'candidate_sha256':hashlib.sha256((R/'royal_side.glb').read_bytes()).hexdigest(),'metrics':report,'limits':'nearest vertex distance proxy, not signed mesh intersection; representative source motion frames and true native renders required'}
(R/'royal_side_pose_audit.json').write_text(json.dumps(r,indent=2));print({k:{x:y for x,y in v.items()if x!='samples'}for k,v in report.items()})
