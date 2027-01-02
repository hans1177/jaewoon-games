"""V9 source-constrained hindleg motion correction, no geometry/skin/rest changes."""
from pathlib import Path
import argparse,json,hashlib,numpy as np
from scipy.optimize import least_squares
from scipy.sparse import lil_matrix
from scipy.spatial.transform import Rotation as R,Slerp
from mount_maker import Writer,read_glb,access,sha_git
from foreleg_refine import frame_world,tracks_for,deform,angles
ROOT=Path(__file__).resolve().parent
CHAIN=['hip','knee','hock','hpaw']
LO=np.array([-82,-16,-74,-34,-18,-18],float);HI=np.array([60,58,12,38,18,18],float)
def solve(j,b,a,side,P,J,W,ib,ids,nm):
 old=tracks_for(j,b,a);cnt=len(old[(nm['pelvis'],'translation')]);G=frame_world(j,old,cnt);sign=1 if side=='l' else -1
 chain=[nm[x+'_'+side]for x in CHAIN];toe=nm['htoe_'+side];seq=chain+[toe];bid={i:k for k,i in enumerate(ids)};I=np.where((P[:,0]*sign>0)&(P[:,2]<-.4)&(P[:,1]<.16))[0];Q=deform(P[I],J[I],W[I],G,ib,ids)
 oldmin=Q[:,:,1].min(1);oldcenter=Q.mean(1);want=G[chain[3]][:,:3,3];wanttoe=G[toe][:,:3,3];parent=G[nm['pelvis']]
 e0=np.stack([R.from_quat(old[(i,'rotation')]).as_euler('xyz',degrees=True)for i in chain],axis=1);e=e0.copy()
 for k,lim in [(1,10),(2,7),(3,5)]:e[:,k,1:]=np.clip(e[:,k,1:],-lim,lim)
 # Preserve exact weighted hoof shape during solve. Existing skin contains
 # hock/pastern/knee blends, so optimizing only toe position is insufficient.
 local=[]
 for node in chain:
  bidx=bid[node];w=(W[I]*(J[I]==bidx)).sum(1);v=(ib[bidx]@np.c_[P[I],np.ones(len(I))].T).T;local.append((v,w))
 trans=[np.array(j['nodes'][i]['translation'])for i in seq];st=oldmin<=.025
 def fk(X,K):
  K=np.asarray(K);N=len(K);ee=e[K].copy();ee[:,:,0]=X[:,:4];ee[:,0,1:]=X[:,4:];rot=R.from_euler('xyz',ee.reshape(-1,3),degrees=True);mats=rot.as_matrix().reshape(N,4,3,3);g=parent[K].copy();D=np.zeros((N,len(I),3))
  for k,t in enumerate(trans[:4]):
   M=np.tile(np.eye(4),(N,1,1));M[:,:3,:3]=mats[:,k];M[:,:3,3]=t;g=g@M;v,w=local[k];D+=np.einsum('nij,kj->nki',g[:,:3,:],v)*w[None,:,None]
  tp=(g@np.r_[trans[-1],1])[:,:3];return g[:,:3,3],tp,D,rot.as_quat().reshape(N,4,4)
 X0=np.c_[e0[:,:,0],e0[:,0,1:]];X0=np.clip(X0,LO,HI);sol=[]
 def residual(X,K,reference):
  hp,tp,D,_=fk(X,K);y=D[:,:,1].min(1);cc=D.mean(1);stance=st[K]
  return np.c_[(hp-want[K])*3.0,(tp-wanttoe[K])*np.where(stance,.7,.20)[:,None],(cc-oldcenter[K])*np.where(stance,3.5,1.8)[:,None],(y-oldmin[K])*np.where(stance,38.,6.),(X-reference)*.004]
 for k in range(cnt):
  K=np.array([k]);ref=X0[K];guess=ref[0] if k==0 else np.clip(.4*sol[-1]+.6*ref[0],LO,HI)
  opt=least_squares(lambda v:residual(v[None],K,ref).ravel(),guess,bounds=(LO,HI),max_nfev=60,ftol=2e-6,xtol=2e-6,gtol=2e-6);sol.append(opt.x)
 X=np.array(sol[:-1]);N=len(X);K=np.arange(N);budget=np.array([16,16,20,12,6,6],float) if a['name']=='walk' else np.array([25,26,30,20,9,9],float)
 mid=a['name']=='run'
 if mid:
  key=access(j,b,a['samplers'][0]['input']).ravel();mt=(key[:-1]+key[1:])/2
  trmid={k:Slerp(key,R.from_quat(v))(mt).as_quat() if k[1]=='rotation' else np.stack([np.interp(mt,key,v[:,i])for i in range(v.shape[1])],axis=1) for k,v in old.items()}
  Gmid=frame_world(j,trmid,N);pm=Gmid[nm['pelvis']];oldmid=deform(P[I],J[I],W[I],Gmid,ib,ids)[:,:,1].min(1);midtarget=np.where(oldmid<=.025,np.maximum(oldmid,-.005),oldmid)
  def middle(q):
   qnext=np.roll(q,-1,axis=0);qnext=np.where((q*qnext).sum(2)[:,:,None]<0,-qnext,qnext);qq=q+qnext;qq/=np.linalg.norm(qq,axis=2,keepdims=True);mats=R.from_quat(qq.reshape(-1,4)).as_matrix().reshape(N,4,3,3);g=pm.copy();D=np.zeros((N,len(I),3))
   for k,t in enumerate(trans[:4]):
    M=np.tile(np.eye(4),(N,1,1));M[:,:3,:3]=mats[:,k];M[:,:3,3]=t;g=g@M;v,w=local[k];D+=np.einsum('nij,kj->nki',g[:,:3,:],v)*w[None,:,None]
   return D[:,:,1].min(1)
 def fun(v):
  z=v.reshape(N,6);base=residual(z,K,X);vel=np.roll(z,-1,axis=0)-z;acc=np.roll(vel,1,axis=0)-vel;q=fk(z,K)[3]
  parts=[base.ravel(),np.c_[vel*.008,acc*.035,np.maximum(abs(vel)-budget,0)*.050].ravel()]
  if mid:parts.append((middle(q)-midtarget)*np.where(oldmid<=.025,60.,4.))
  return np.concatenate(parts)
 S=lil_matrix((N*(16+18+(1 if mid else 0)),N*6),dtype=np.int8)
 for k in range(N):
  S[k*16:(k+1)*16,k*6:(k+1)*6]=1
  for u in [(k-1)%N,k,(k+1)%N]:S[N*16+k*18:N*16+(k+1)*18,u*6:(u+1)*6]=1
  if mid:
   for u in [k,(k+1)%N]:S[N*34+k,u*6:(u+1)*6]=1
 fit=least_squares(fun,X.ravel(),bounds=(np.tile(LO,N),np.tile(HI,N)),jac_sparsity=S.tocsr(),max_nfev=130,ftol=3e-6,xtol=3e-6,gtol=3e-6)
 hp,tp,D,qo=fk(fit.x.reshape(N,6),K);qo=np.concatenate([qo,qo[:1]],axis=0)
 for i in range(4):
  for k in range(1,len(qo)):
   if np.dot(qo[k-1,i],qo[k,i])<0:qo[k,i]*=-1
 new=dict(old)
 for i,q in zip(chain,qo.transpose(1,0,2)):new[(i,'rotation')]=q
 G1=frame_world(j,new,cnt);D1=deform(P[I],J[I],W[I],G1,ib,ids);newmin=D1[:,:,1].min(1);err=abs(newmin-oldmin);k=round(.35*(cnt-1))
 return new,{ 'old_angles':angles(G,seq),'new_angles':angles(G1,seq),'old_local_hpaw_at_identified_sample_deg':float(e0[k,3,0]),'new_local_hpaw_at_identified_sample_deg':float(R.from_quat(qo[k,3]).as_euler('xyz',degrees=True)[0]),'old_hind_min_y':oldmin.tolist(),'new_hind_min_y':newmin.tolist(),'contact_count':int(st.sum()),'contact_error_max_m':float(err[st].max(initial=0)),'foot_center_max_change_m':float(np.linalg.norm(D1.mean(1)-oldcenter,axis=1).max()),'paw_joint_max_change_m':float(np.linalg.norm(G1[chain[3]][:,:3,3]-want,axis=1).max())}
def make(inp,out,rep):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);nm={n['name']:i for i,n in enumerate(j['nodes'])};ids=j['skins'][0]['joints'];q=j['meshes'][0]['primitives'][0]['attributes'];P=access(j,b,q['POSITION']);J=access(j,b,q['JOINTS_0']);W=access(j,b,q['WEIGHTS_0']);ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);report={};changed=[];allfeet=np.where((P[:,1]<.16)&(abs(P[:,2])>.4))[0]
 for a,z in zip(j['animations'],w.j['animations']):
  if a['name'] not in ['walk','run']:continue
  old=tracks_for(j,b,a);new=dict(old);v={}
  for side in ['l','r']:
   r,m=solve(j,b,a,side,P,J,W,ib,ids,nm);v[side]=m
   for x in CHAIN:new[(nm[x+'_'+side],'rotation')]=r[(nm[x+'_'+side],'rotation')];changed.append(a['name']+'/'+x+'_'+side)
   print(a['name'],side,m['contact_error_max_m'],m['foot_center_max_change_m'],m['new_angles']['joint_sagittal_turn_deg_range'],flush=True)
  cnt=len(old[(nm['pelvis'],'translation')]);G=frame_world(j,old,cnt);G1=frame_world(j,new,cnt);oldmin=deform(P[allfeet],J[allfeet],W[allfeet],G,ib,ids)[:,:,1].min(1);newmin=deform(P[allfeet],J[allfeet],W[allfeet],G1,ib,ids)[:,:,1].min(1)
  # Prefer exact pelvis & saddle: existing support already optimized. Report actual
  # floor-error instead of silently shifting the whole horse and its front legs.
  v['global_lowest_key_delta_max_m']=float(abs(newmin-oldmin).max());v['global_grounded_key_delta_max_m']=float(abs(newmin-oldmin)[oldmin<=.015].max(initial=0))
  for c in z['channels']:
   t=c['target'];key=(t['node'],t['path'])
   if t['path']=='rotation' and j['nodes'][t['node']]['name'] in [f'{x}_{s}'for s in ['l','r'] for x in CHAIN]:z['samplers'][c['sampler']]['output']=w.arr(new[key],'VEC4',target=None)
  report[a['name']]=v
 w.save(out);r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'newly_changed_rotation_tracks':changed,'prior_foreleg_rotation_tracks_exact':True,'exact_geometry_skin_pelvis_saddle':True,'bounds_deg':dict(zip(CHAIN+['hip_yaw','hip_roll'],zip(LO.tolist(),HI.tolist()))),'clips':report,'note':'Original hind foot skin preserved. Constrained weighted rendered hoof center and ground support, periodic cyclic angles; source trajectory is intentionally changed where excessive joint fold incompatible.'};rep.write_text(json.dumps(r,indent=2)+'\n');print(r['output_git_blob'],flush=True)
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/hindleg_refine.json');a=p.parse_args();make(a.input,a.output,a.report)
