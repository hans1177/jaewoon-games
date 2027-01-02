"""V8 continuous side contour correction on V7 cavalry mesh; exact hoof/rig preserved."""
from pathlib import Path
import argparse,hashlib,json,numpy as np
from scipy.interpolate import CubicSpline
from mount_maker import Writer,read_glb,access,sha_git,get_global
from neck_sagittal import source_profile
ROOT=Path(__file__).resolve().parent
def cross(P,F,a,c,t):
 axis=(c-a)/np.linalg.norm(c-a);side=np.array([0,-axis[2],axis[1]]);o=a+(c-a)*t;T=P[F];d=(T-o)@axis;Q=[]
 for k in range(3):
  A,B=T[:,k],T[:,(k+1)%3];u,v=d[:,k],d[:,(k+1)%3];m=(u*v<=0)&(abs(u-v)>1e-8);q=A[m]+(B[m]-A[m])*(u[m]/(u[m]-v[m]))[:,None];Q.extend(q[(np.linalg.norm(q-o,axis=1)<.65)&(q[:,2]<1.25)])
 q=np.array(Q);r=(q-o)@side;return [float(r.min()),float(r.max()),float(np.ptp(q[:,0]))]
def metrics(rows,ts):
 q=np.array(rows);h=ts[1]-ts[0];d=np.diff(q[:,1])/h;d2=np.diff(q[:,1],n=2)/h**2;crest2=np.diff(q[:,0],n=2)/h**2;return {'throat_slope_positive_count':int((d>0).sum()),'throat_curvature_rms_m_per_t2':float(np.sqrt(np.mean(d2*d2))),'throat_curvature_max_m_per_t2':float(abs(d2).max()),'crest_curvature_rms_m_per_t2':float(np.sqrt(np.mean(crest2*crest2))),'integrated_profile_m':float(np.trapezoid(q[:,1]-q[:,0],ts))}
def make(inp,out,rep):
 raw=inp.read_bytes();j,b=read_glb(raw);w=Writer(raw);g=get_global(j);nm={n['name']:i for i,n in enumerate(j['nodes'])};q=j['meshes'][0]['primitives'][0];P=access(j,b,q['attributes']['POSITION']);F=access(j,b,q['indices']).reshape(-1,3);a=g[nm['neck1']];c=g[nm['neck2']];axis=(c-a)/np.linalg.norm(c-a);side=np.array([0,-axis[2],axis[1]]);length=np.linalg.norm(c-a)
 ts=np.arange(-.7,.901,.05);old=np.array([cross(P,F,a,c,t)for t in ts])
 # Target body throat flows continuously from shoulder into throatlatch. Previous
 # V7 throat had a hollow at -0.3 then an isolated hump at +0.2. Use a C2 spline
 # through anatomical endpoints and source-derived decreasing depths; maintain chest
 # and poll, avoid replacing the old contour with a cylinder.
 knots=np.array([-.9,-.7,-.45,-.2,0,.2,.4,.6,.8,.95,1.12])
 throat=np.array([cross(P,F,a,c,knots[0])[1],.265,.260,.255,.251,.243,.228,.207,.188,.175,cross(P,F,a,c,1.12)[1]])
 # Upper end has head/muzzle entering the cut beyond .95, so do not infer throat
 # from that region. Displacement vanishes at .98, before head enters.
 knots=np.array([-.88,-.7,-.45,-.2,0,.2,.4,.6,.8,.90,.98])
 oldk=np.array([cross(P,F,a,c,t)for t in knots])
 throat=np.array([oldk[0,1],.267,.259,.253,.249,.239,.225,.205,.185,.178,oldk[-1,1]])
 crest=np.array([oldk[0,0],-.418,-.395,-.371,-.337,-.293,-.260,-.229,-.200,-.176,oldk[-1,0]])
 # Use continuous smooth correction with stationary endpoints, not a new localized
 # balloon. Dense measurements drive differences; derive target on same coordinates.
 dense=np.arange(-.88,.981,.02);dense=np.r_[dense[dense<.98],.98];r0=np.array([cross(P,F,a,c,t)for t in dense])
 ct=CubicSpline(knots,crest,bc_type='natural');pt=CubicSpline(knots,throat,bc_type='natural')
 diff=np.c_[ct(dense)-r0[:,0],pt(dense)-r0[:,1]]
 # Smooth corrective displacement across mesh station irregularities. Use a
 # modest Gaussian filter; sign changes blend continuously. Endpoint anchors exact.
 from scipy.ndimage import gaussian_filter1d
 diff=gaussian_filter1d(diff,1.25,axis=0,mode='nearest');diff[0]=0;diff[-1]=0
 # Head begins crossing line near .95; suppress change along final 0.12 station.
 s0=CubicSpline(dense,diff[:,0],bc_type=((1,0),(1,0)));s1=CubicSpline(dense,diff[:,1],bc_type=((1,0),(1,0)));radius=CubicSpline(dense,r0[:,:2],axis=0,bc_type='natural')
 def smooth(v):
  v=np.clip(v,0,1);return v*v*(3-2*v)
 def warp(p,tack=False):
  p=np.asarray(p,float);d=p-a;t=d@axis/length;r=d@side;T=np.clip(t,dense[0],dense[-1]);R=radius(T);D=np.where(r<0,s0(T),s1(T));lim=np.where(r<0,abs(R[:,0]),R[:,1]);fraction=np.clip(abs(r)/np.maximum(.08,lim),0,1)
  # Same adjacent skin offset for mane and bridle; head and chest remain anchored.
  mask=smooth((p[:,1]-1.48)/.12)*smooth((2.18-p[:,1])/.08)*smooth((p[:,2]-.22)/.15)*smooth((1.34-p[:,2])/.06)
  return p+(D*fraction*mask)[:,None]*side
 changes={};new=None
 for m0,m in zip(j['meshes'],w.j['meshes']):
  if m['name'] not in ['body','source_tack']:continue
  q=m0['primitives'][0];A=m['primitives'][0]['attributes'];X=access(j,b,q['attributes']['POSITION']);N=access(j,b,q['attributes']['NORMAL']);Y=warp(X,m['name']=='source_tack');D=np.linalg.norm(Y-X,axis=1);I=np.where(D>1e-8)[0];Y[D<=1e-8]=X[D<=1e-8];NN=N.copy()
  fn=lambda p:warp(p,m['name']=='source_tack');J=np.stack([(fn(X[I]+v)-fn(X[I]-v))/(2e-4)for v in np.eye(3)*1e-4],axis=2);det=np.linalg.det(J);assert det.min()>.2,det.min()
  n=np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N[I]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-10);NN[I]=n
  A['POSITION']=w.arr(Y,'VEC3',limits=True);A['NORMAL']=w.arr(NN,'VEC3');changes[m['name']]={'moved':len(I),'max_displacement_m':float(D.max()),'min_jacobian':float(det.min())}
  if m['name']=='body':new=Y
 w.save(out);R=np.array([cross(new,F,a,c,t)for t in ts]);b0=metrics(old,ts);b1=metrics(R,ts);px=387/(g[nm['shl_l']][2]-g[nm['hip_l']][2]);source=source_profile(px)
 r={'input_git_blob':sha_git(raw),'output_git_blob':sha_git(out.read_bytes()),'output_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'source_profile':source,'station_t':ts.tolist(),'v7_profile':old.tolist(),'v8_profile':R.tolist(),'profile_columns':['crest_m','throat_m','transverse_width_m'],'v7_metrics':b0,'v8_metrics':b1,'integrated_side_volume_ratio':b1['integrated_profile_m']/b0['integrated_profile_m'],'max_transverse_delta_m':float(abs(R[:,2]-old[:,2]).max()),'mesh_changes':changes,'note':'Actual rest sagittal cross-sections sampled at .05t. Corrective spline is C2 with stationary endpoints; curvature finite-difference estimate includes mesh sampling. Source pose mismatch and upper crest mane overlap unchanged. Head and entire lower body anchored.'};rep.write_text(json.dumps(r,indent=2)+'\n');print(json.dumps({k:v for k,v in r.items() if k not in ['source_profile','v7_profile','v8_profile','station_t']},indent=2))
if __name__=='__main__':
 p=argparse.ArgumentParser();p.add_argument('--input',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output/cavalry_mount.glb');p.add_argument('--report',type=Path,default=ROOT/'output/neck_smooth.json');a=p.parse_args();make(a.input,a.output,a.report)
