import json,hashlib,numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.spatial.transform import Rotation
from scipy.optimize import brentq
from pathlib import Path
P=Path(__file__).parent
assert hashlib.sha256((P/'mh08.obj').read_bytes()).hexdigest()=='8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c'
v=[];faces=[];gs={};g=None
for line in (P/'mh08.obj').read_text().splitlines():
 a=line.split()
 if not a:continue
 if a[0]=='v':v.append(tuple(map(float,a[1:4])))
 if a[0]=='g':g=a[1]
 if a[0]=='f' and g:
  f=[int(x.split('/')[0])-1 for x in a[1:]];faces.append((g,f));gs.setdefault(g,set()).update(f)
v=np.array(v);lm={k:v[list(ids)].mean(0) for k,ids in gs.items() if k.startswith('joint-')}
D=json.loads((P/'fitted_anatomy_v10.json').read_text());N=json.loads((P/'fitted_anatomy_v4.json').read_text())
def norm(a):return a/max(np.linalg.norm(a),1e-9)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def segment(q,p0,p1):
 d=p1-p0;t=np.clip(((q-p0)@d)/max(d@d,1e-12),0,1);return t,p0+t[...,None]*d
def rot(a,b):
 a=norm(a);b=norm(b);axis=np.cross(a,b);angle=np.arctan2(np.linalg.norm(axis),a@b)
 return Rotation.from_rotvec(norm(axis)*angle).as_matrix() if np.linalg.norm(axis)>1e-9 else np.eye(3)
record={}
for s,sign in [('L',1),('R',-1)]:
 pref='joint-'+s.lower()+'-';wr=lm[pref+'hand'];ax=norm(lm[pref+'finger-3-4']-wr);u=norm(np.array([sign,0,0])-np.dot([sign,0,0],ax)*ax);w=norm(np.cross(u,ax));spread=w*sign*-1
 grip=D['grips'][s];a=np.array(grip['cross']);b=np.array(grip['axis']);c=np.array(grip['front']);center=np.array([.070,0,.019]);wp=np.array(grip['center'])-a*center[0]-c*center[2]
 def local(p):q=p-wr;return np.array([q@ax*.059,q@spread*.117,-q@u*.063])
 def world(q):return wp+a*q[0]+b*q[1]+c*q[2]
 selected=[f for g,f in faces if g=='body' and all(v[i,0]*sign>3.55 and (v[i]-wr)@ax>-.23 for i in f)]
 ids=sorted(set(i for f in selected for i in f));idx={k:i for i,k in enumerate(ids)};ff=[[idx[i] for i in f] for f in selected];q=np.array([local(v[i]) for i in ids]);assert len(q)==1655
 src={f:np.array([local(lm[pref+f'finger-{f}-{j}']) for j in range(1,5)]) for f in range(1,6)}
 dist=[];params=[]
 for fi in range(1,6):
  d0=[];t0=[]
  for k in range(3):
   t,p=segment(q,src[fi][k],src[fi][k+1]);d0.append(np.linalg.norm(q-p,axis=1));t0.append(t+k)
  ar=np.argmin(d0,axis=0);dist.append(np.min(d0,axis=0));params.append(np.choose(ar,t0))
 dist=np.array(dist);params=np.array(params);labels=np.argmin(dist,axis=0)+1;rx,ry=(.0155,.0155) if s=='L' else (.0245,.0155)
 tgt={};pad={};ratio={}
 for fi in range(1,6):
  points=src[fi];mask=(labels==fi)&(params[fi-1]>.65)&(params[fi-1]<2.7);radius=float(np.clip(np.percentile(dist[fi-1,mask],90),.0055,.0115));pad[fi]=radius
  if fi==1:dest=np.array([points[0],[.035,.030,.028],[.052,.036,.0435],[.069,.028,.046]])
  else:
   widths=np.linalg.norm(np.diff(points,axis=0),axis=1);R=np.array([rx+radius*.82+.001,ry+radius*.82+.001]);angle=np.arctan2((points[0,2]-center[2])/R[1],(points[0,0]-center[0])/R[0]);dest=[points[0].copy()]
   for k,length in enumerate(widths):
    yy=points[k+1,1]*.82+points[0,1]*.18
    f=lambda t:np.array([center[0]+R[0]*np.cos(t),yy,center[2]+R[1]*np.sin(t)])
    prev=dest[-1];target=length*1.10;tests=np.linspace(angle,angle+1.7,121);vals=np.array([np.linalg.norm(f(t)-prev)-target for t in tests]);roots=np.where(vals[:-1]*vals[1:]<=0)[0]
    angle=brentq(lambda t:np.linalg.norm(f(t)-prev)-target,tests[roots[0]],tests[roots[0]+1]) if len(roots) else tests[np.argmin(abs(vals))];dest.append(f(angle))
   dest=np.asarray(dest)
  tgt[fi]=dest;ratio[fi]=(np.linalg.norm(np.diff(dest,axis=0),axis=1)/np.linalg.norm(np.diff(points,axis=0),axis=1)).tolist()
 posed=q.copy();weights=np.zeros(len(q))
 for fi in range(1,6):
  chosen=np.where(labels==fi)[0];ss=PchipInterpolator(np.arange(4),src[fi],axis=0);tt=PchipInterpolator(np.arange(4),tgt[fi],axis=0);ts=params[fi-1,chosen]
  along=(q[chosen]-src[fi][0])@norm(src[fi][1]-src[fi][0]);blend=smooth((along+.006)/.019)*smooth((.028-dist[fi-1,chosen])/.012)
  for ii,k in enumerate(chosen):
   t=float(ts[ii]);R=rot(ss.derivative()(t),tt.derivative()(t));off=R@(q[k]-ss(t));tan=norm(tt.derivative()(t));goal=tt(t)+off+(off-tan*(off@tan))*.06*smooth(t);posed[k]=q[k]*(1-blend[ii])+goal*blend[ii];weights[k]=blend[ii]
 d=posed-center;rr=np.hypot(d[:,0]/rx,d[:,2]/ry);active=(abs(d[:,1])<.104) if s=='L' else ((d[:,1]>-.099)&(d[:,1]<.084));bad=active&(rr<1.04);old=posed.copy();sc=1.04/np.maximum(rr[bad],1e-9);posed[bad,0]=center[0]+d[bad,0]*sc;posed[bad,2]=center[2]+d[bad,2]*sc;corr=np.linalg.norm(posed-old,axis=1)
 vp=np.array([world(x) for x in posed]);oldv=np.array(D['parts']['hand.'+s]['vertices']);D['parts']['hand.'+s]={'vertices':vp.tolist(),'faces':ff}
 record[s]={'source_vertices':len(vp),'source_faces':len(ff),'joint_segment_length_ratios':ratio,'source_pad_radii_m':pad,'clearance_adjusted_vertices':int(bad.sum()),'max_clearance_mm':float(corr.max()*1000),'rms_clearance_mm':float(np.sqrt(np.mean(corr*corr))*1000),'grip_center':grip['center'],'handle_ellipse_radii_m':[rx,ry],'max_change_from_v10_m':float(np.linalg.norm(vp-oldv,axis=1).max())}
(P/'fitted_hand_v11.json').write_text(json.dumps(D));(P/'fit_receipt.json').write_text(json.dumps(record,indent=2));print(json.dumps(record,indent=2))
