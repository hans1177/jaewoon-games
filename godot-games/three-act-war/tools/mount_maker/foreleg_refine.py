"""Cavalry-only front-leg source-target retarget and rigid hoof weight repair.
Only walk/run foreleg rotation channels; idle/walk/run pelvis translation and
saddle translation may change to preserve floor. Rest, UV and triangles exact.
"""
from pathlib import Path
import argparse,json,hashlib,math
import numpy as np
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation
from mount_maker import Writer,read_glb,access,sha_git
R=Rotation
ROOT=Path(__file__).resolve().parent
LO=np.array([-86.,-40.,-8.,-20.,-18.,-18.])
HI=np.array([62.,75.,135.,25.,18.,18.])
CHAINS=['shl','elb','wri','fpaw']
def frame_world(j,tracks,count):
 ids=j['skins'][0]['joints'];parents={}
 def visit(i,parent):
  parents[i]=parent
  for c in j['nodes'][i].get('children',[]):visit(c,i)
 visit(j['scenes'][0]['nodes'][0],None)
 G={}
 for i in ids:
  nd=j['nodes'][i];q=tracks.get((i,'rotation'),np.tile(nd.get('rotation',[0,0,0,1]),(count,1)));t=tracks.get((i,'translation'),np.tile(nd.get('translation',[0,0,0]),(count,1)))
  M=np.tile(np.eye(4),(count,1,1));M[:,:3,:3]=R.from_quat(q).as_matrix();M[:,:3,3]=t
  G[i]=G[parents[i]]@M if parents[i] in G else M
 return G
def tracks_for(j,b,a):
 D={}
 for c in a['channels']:
  t=c['target'];s=a['samplers'][c['sampler']];D[t['node'],t['path']]=access(j,b,s['output'])
 return D
def deform(P,J,W,G,ib,ids):
 M=np.stack([G[i]@ib[k] for k,i in enumerate(ids)],axis=1);p=np.c_[P,np.ones(len(P))]
 D=np.zeros((len(M),len(P),3))
 for k in range(4):D+=np.einsum('fnij,nj->fni',M[:,J[:,k]],p)[...,:3]*W[:,k][None,:,None]
 return D
def angles(G,ids):
 pos=np.stack([G[i][:,:3,3] for i in ids],axis=1);v=np.diff(pos,axis=1)
 a=np.degrees(np.arctan2(v[:,:,2],-v[:,:,1]));turn=(np.diff(a,axis=1)+180)%360-180;c=np.degrees(np.arctan2(v[:,:,0],-v[:,:,1]));ct=(np.diff(c,axis=1)+180)%360-180
 n=v/np.maximum(np.linalg.norm(v,axis=2,keepdims=True),1.e-9);angle=np.degrees(np.arccos(np.clip((n[:,1:]*n[:,:-1]).sum(2),-1,1)))
 return {'segment_sagittal_deg_range':[[float(x.min()),float(x.max())] for x in a.T],'joint_sagittal_turn_deg_range':[[float(x.min()),float(x.max())] for x in turn.T],'segment_coronal_front_deg_range':[[float(x.min()),float(x.max())] for x in c.T],'joint_coronal_front_turn_deg_range':[[float(x.min()),float(x.max())] for x in ct.T],'joint_3d_bend_deg_range':[[float(x.min()),float(x.max())]for x in angle.T]}
def refine(input_path,output_path,report_path):
 raw=input_path.read_bytes();j0,b=read_glb(raw);w=Writer(raw);j=w.j;ids=j['skins'][0]['joints'];nm={n['name']:i for i,n in enumerate(j['nodes'])};bid={i:k for k,i in enumerate(ids)}
 ib=access(j0,b,j0['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 mesh=j['meshes'][0]['primitives'][0];at=mesh['attributes'];P=access(j0,b,at['POSITION']);J=access(j0,b,at['JOINTS_0']);W=access(j0,b,at['WEIGHTS_0']);NJ=J.copy();NW=W.copy()
 changes=0;rigid=0
 # Actual original mesh skin identifies lower forelimbs. Blend from rigid
 # hoof to pastern above the coronet; never alter hind or other surfaces.
 for s,sign in [('l',1),('r',-1)]:
  m=(P[:,0]*sign>0)&(P[:,2]>.40)&(P[:,1]<.265)
  for i in np.where(m)[0]:
   y=P[i,1];mix=float(np.clip((y-.115)/.13,0,1));mix=mix*mix*(3-2*mix)
   if mix<1e-8:rigid+=1
   # fpaw rigid hoof/pastern plus a smooth blend to wri along lower ankle.
   # Above blend limit, keep source weights.
   t=float(np.clip((y-.205)/.060,0,1));t=t*t*(3-2*t)
   d={bid[nm['fpaw_'+s]]:(1-mix)*(1-t),bid[nm['wri_'+s]]:mix*(1-t)}
   for jj,ww in zip(J[i],W[i]):d[int(jj)]=d.get(int(jj),0)+float(ww)*t
   best=sorted(d.items(),key=lambda q:-q[1])[:4];total=sum(v for _,v in best)
   NJ[i]=[k for k,v in best]+[0]*(4-len(best));NW[i]=[v/total for k,v in best]+[0]*(4-len(best));changes+=1
 at['JOINTS_0']=w.arr(NJ,'VEC4',5123);at['WEIGHTS_0']=w.arr(NW,'VEC4')
 feet={s:np.where((P[:,0]*sign>0)&(P[:,2]>.40)&(P[:,1]<.16))[0] for s,sign in [('l',1),('r',-1)]}
 allfeet=np.where((P[:,1]<.16)&(abs(P[:,2])>.40))[0]
 report={'input_git_blob':sha_git(raw),'joint_names_preserved':len(ids),'modified_foreleg_weight_vertices':changes,'rigid_hoof_vertices':rigid,'rotation_limits_deg':dict(zip(CHAINS,[[-86,62],[-40,75],[-8,135],[-20,25]])),'clips':{},'modified_rotation_tracks':[],'modified_pelvis_tracks':[],'modified_saddle_translation_tracks':[]}
 for anim,a0 in zip(j['animations'],j0['animations']):
  name=anim['name'];old=tracks_for(j0,b,a0);cnt=len(old[(nm['pelvis'],'translation')]);new=dict(old);G0=frame_world(j0,old,cnt);metrics={};changed=[]
  if name in ['idle','walk','run']:
   old_all=deform(P[allfeet],J[allfeet],W[allfeet],G0,ib,ids);old_min=old_all[:,:,1].min(1)
  for s in ['l','r']:
   chain=[nm[x+'_'+s] for x in CHAINS];scap=nm['scap_'+s];toe=nm['ftoe_'+s];seq=[scap]+chain+[toe]
   if name not in ['idle','walk','run']:continue
   I=feet[s];oldfoot=deform(P[I],J[I],W[I],G0,ib,ids);oldf=oldfoot[:,:,1].min(1);center=oldfoot.mean(1)
   # Relative hoof coordinates in original rigid forepaw bone.
   local=(ib[bid[chain[3]]]@np.c_[P[I],np.ones(len(I))].T).T[:,:3];trans=[np.array(j['nodes'][i]['translation']) for i in chain+[toe]]
   if name in ('walk','run'):
    ee=np.stack([R.from_quat(old[(i,'rotation')]).as_euler('xyz',degrees=True) for i in chain],axis=1)
    # +/-180 wrap is backward fold, not forward hyperextension.
    ee[:,2,0]=np.where(ee[:,2,0]<-120,ee[:,2,0]+360,ee[:,2,0])
    # Retain modest off-axis sway, avoid severe sideways knee distortion.
    fixed=ee.copy()
    for k,cap in [(1,10),(2,6),(3,4)]:fixed[:,k,1:]=np.clip(fixed[:,k,1:],-cap,cap)
    qout=np.empty((cnt,4,4));prev=None;errors=[];solutions=[]
    for k in range(cnt):
     parent=G0[scap][k];want=G0[chain[3]][k,:3,3];wanttoe=G0[toe][k,:3,3];stance=oldf[k]<=.025
     init=np.r_[np.clip(ee[k,:,0],LO[:4],HI[:4]),np.clip(ee[k,0,1:],LO[4:],HI[4:])];ref=init.copy()
     def fk(x):
      e=fixed[k].copy();e[:,0]=x[:4];e[0,1:]=x[4:];rot=R.from_euler('xyz',e,degrees=True);g=parent.copy()
      for v,r in zip(trans,rot.as_matrix()):
       M=np.eye(4);M[:3,:3]=r;M[:3,3]=v;g=g@M
      hp=g[:3,3];tp=(g@np.r_[trans[-1],1])[:3];points=local@g[:3,:3].T+hp
      return hp,tp,points,rot.as_quat()
     def residual(x):
      hp,tp,pts,_=fk(x);pmin=pts[:,1].min();c=pts.mean(0);er=[(hp-want)*4.,(tp-wanttoe)*(1.1 if stance else .65),(c-center[k])*2.0, np.array([(pmin-oldf[k])*(14 if stance else 3)]),(x-ref)*.008]
      if prev is not None:er.append((x-prev)*.003)
      return np.concatenate(er)
     opt=least_squares(residual,init,bounds=(LO,HI),max_nfev=60,ftol=2e-6,xtol=2e-6,gtol=2e-6);hp,tp,pts,qo=fk(opt.x);prev=opt.x;solutions.append(opt.x.copy());qout[k]=qo;errors.append(float(np.linalg.norm(hp-want)))
    # Phase-coherent cyclic optimization for the fast gallop. Preserve
    # stance height and source trajectory where compatible, but penalize
    # angular acceleration and excessive per-key swing on the entire loop.
    if name=='run':
     X=np.asarray(solutions[:-1]);N=len(X);parent=G0[scap][:-1];want=G0[chain[3]][:-1,:3,3];wanttoe=G0[toe][:-1,:3,3];st=oldf[:-1]<=.025
     budget=np.array([23.,25.,27.,12.,8.,8.])
     def fkb(X):
      e=fixed[:-1].copy();e[:,:,0]=X[:,:4];e[:,0,1:]=X[:,4:]
      rot=R.from_euler('xyz',e.reshape(-1,3),degrees=True).as_matrix().reshape(N,4,3,3);g=parent.copy()
      for kk,v in enumerate(trans[:4]):
       M=np.tile(np.eye(4),(N,1,1));M[:,:3,:3]=rot[:,kk];M[:,:3,3]=v;g=g@M
      hp=g[:,:3,3];tp=(g@np.r_[trans[-1],1])[:,:3];pts=np.einsum('nij,kj->nki',g[:,:3,:3],local)+hp[:,None,:]
      return hp,tp,pts,R.from_euler('xyz',e.reshape(-1,3),degrees=True).as_quat().reshape(N,4,4)
     def res_all(v):
      x=v.reshape(N,6);hp,tp,pts,_=fkb(x);pmin=pts[:,:,1].min(1);c=pts.mean(1)
      base=np.c_[(hp-want)*3.5,(tp-wanttoe)*np.where(st,1.0,.55)[:,None],(c-center[:-1])*1.8,(pmin-oldf[:-1])*np.where(st,24.,3.),(x-X)*.006]
      vel=np.roll(x,-1,axis=0)-x;acc=np.roll(vel,1,axis=0)-vel
      smooth=np.c_[vel*.006,acc*.024,np.maximum(abs(vel)-budget,0)*.045]
      return np.concatenate([base.reshape(-1),smooth.reshape(-1)])
     # Each residual row depends on one or three adjacent time blocks.
     S=lil_matrix((N*(16+18),N*6),dtype=np.int8)
     for k in range(N):
      S[k*16:(k+1)*16,k*6:(k+1)*6]=1
      for q in [(k-1)%N,k,(k+1)%N]:S[N*16+k*18:N*16+(k+1)*18,q*6:(q+1)*6]=1
     fit=least_squares(res_all,X.reshape(-1),bounds=(np.tile(LO,N),np.tile(HI,N)),jac_sparsity=S.tocsr(),max_nfev=120,ftol=3e-6,xtol=3e-6,gtol=3e-6)
     hp,tp,pts,q=fkb(fit.x.reshape(N,6));qout[:-1]=q;qout[-1]=qout[0];errors=np.linalg.norm(hp-want,axis=1).tolist()
    # Keep periodic source loops periodic.
    if all(np.linalg.norm(old[(i,'rotation')][0]-old[(i,'rotation')][-1])<1e-5 or np.linalg.norm(old[(i,'rotation')][0]+old[(i,'rotation')][-1])<1e-5 for i in chain):qout[-1]=qout[0]
    for ii,node in enumerate(chain):
     q=qout[:,ii]
     for k in range(1,len(q)):
      if np.dot(q[k-1],q[k])<0:q[k]*=-1
     new[(node,'rotation')]=q;changed.append(node);report['modified_rotation_tracks'].append(name+'/'+j['nodes'][node]['name'])
    metrics[s]={'target_paw_position_error_max_m':max(errors),'source_contact_frames':int((oldf<=.025).sum())}
   metrics.setdefault(s,{});metrics[s]['old_foot_min_range_m']=[float(oldf.min()),float(oldf.max())];metrics[s]['old_joint_angles']=angles(G0,seq)
  if name not in ['idle','walk','run']:continue
  G1=frame_world(j,new,cnt);new_all=deform(P[allfeet],NJ[allfeet],NW[allfeet],G1,ib,ids);delta=old_min-new_all[:,:,1].min(1)
  new[(nm['pelvis'],'translation')]=old[(nm['pelvis'],'translation')].astype(float).copy();new[(nm['pelvis'],'translation')][:,1]+=delta
  G1=frame_world(j,new,cnt);new_all=deform(P[allfeet],NJ[allfeet],NW[allfeet],G1,ib,ids)
  # source saddle follows exact translated spine2, orientation unchanged
  marker=nm['saddle'];local_seat=np.array(j['nodes'][marker]['extras']['source_local_offset']);new[(marker,'translation')]=(G1[nm['spine2']]@np.r_[local_seat,1])[:,:3]
  for s in ['l','r']:
   seq=[nm[x+'_'+s] for x in ['scap']+CHAINS+['ftoe']];I=feet[s];u=deform(P[I],J[I],W[I],G0,ib,ids)[:,:,1].min(1);v=deform(P[I],NJ[I],NW[I],G1,ib,ids)[:,:,1].min(1);stance=u<=.025
   m=metrics[s];m['new_joint_angles']=angles(G1,seq);m['new_foot_min_range_m']=[float(v.min()),float(v.max())];m['contact_height_error_max_m']=float(abs(v[stance]-u[stance]).max()) if stance.any() else None;m['contact_height_error_median_m']=float(np.median(abs(v[stance]-u[stance]))) if stance.any() else None;m['pose_samples']=[{'fraction':float(k/(cnt-1)),'old_min_hoof_y':float(u[k]),'new_min_hoof_y':float(v[k])} for k in range(cnt)]
   for k,n in enumerate(CHAINS):
    node=nm[n+'_'+s];r=R.from_quat(new[(node,'rotation')]).as_euler('xyz',degrees=True);o=R.from_quat(old[(node,'rotation')]).as_euler('xyz',degrees=True);m[n+'_local_x_before']=[float(o[:,0].min()),float(o[:,0].max())];m[n+'_local_x_after']=[float(r[:,0].min()),float(r[:,0].max())]
  for c in anim['channels']:
   t=c['target'];key=(t['node'],t['path']);smp=anim['samplers'][c['sampler']]
   if (t['node'] in changed and t['path']=='rotation') or key in [(nm['pelvis'],'translation'),(marker,'translation')]:
    smp['output']=w.arr(new[key],'VEC4' if t['path']=='rotation' else 'VEC3',target=None)
  report['modified_pelvis_tracks'].append(name+'/pelvis');report['modified_saddle_translation_tracks'].append(name+'/saddle');report['clips'][name]={'frames':cnt,'side':metrics,'pelvis_correction_max_m':float(abs(delta).max()),'global_lowest_hoof_error_max_m':float(abs(new_all[:,:,1].min(1)-old_min).max())}
 w.save(output_path);report['output_git_blob']=sha_git(output_path.read_bytes());report['output_sha256']=hashlib.sha256(output_path.read_bytes()).hexdigest();report['unchanged_rotation_tracks']=760-len(report['modified_rotation_tracks']);report_path.write_text(json.dumps(report,indent=2)+'\n')
 print(json.dumps({'output':report['output_git_blob'],'weights':changes,'rigid':rigid,'changed_tracks':len(report['modified_rotation_tracks']),'clips':{n:{'global_error':v['global_lowest_hoof_error_max_m'],'pelvis_correction':v['pelvis_correction_max_m'],'contact_each_side':{s:m['contact_height_error_max_m'] for s,m in v['side'].items()}} for n,v in report['clips'].items()}}))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/foreleg_refine.json');a=p.parse_args();refine(a.input,a.output,a.report)
