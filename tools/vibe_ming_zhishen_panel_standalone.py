"""Private sewn-panel-inspired Ming zhishen robe candidate, source-specific rig donor.
Historical design references: Palace Museum textile study https://www.dpm.org.cn/Uploads/File/2020/04/22/u5e9fff2deb2d4.pdf#page=5 (later imperial form; not commoner replica); Wenzhou Museum https://www.wzmuseum.cn/Art/Art_18/Art_18_12292.aspx (ordinary men's cross collar/side slit zhiduo, no side swings). 1517 merchant/plain zhishen interpretation, no insignia. No full-body fit or game approval.
Connected armhole shell, real overlapping collar panel and external side swings; deterministic source weight donor."""
import argparse, pathlib, json, struct, hashlib, math, collections
import numpy as np
DT={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1',5120:'i1',5122:'<i2'}
DIM={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def sha(b):return hashlib.sha256(b).hexdigest()
def load(b):
 if len(b)<20 or struct.unpack_from('<4sII',b)!=(b'glTF',2,len(b)):raise SystemExit('bad glb header')
 n,t=struct.unpack_from('<I4s',b,12)
 if t!=b'JSON':raise SystemExit('bad JSON')
 j=json.loads(b[20:20+n]); z,typ=struct.unpack_from('<I4s',b,20+n)
 if typ!=b'BIN\0' or 28+n+z!=len(b) or len(j['buffers'])!=1:raise SystemExit('unsupported buffer')
 return j,b[28+n:]
def arr(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt=np.dtype(DT[a['componentType']]);w=DIM[a['type']]
 return np.ndarray((a['count'],w),dt,b,v.get('byteOffset',0)+a.get('byteOffset',0),(v.get('byteStride',dt.itemsize*w),dt.itemsize)).copy()
def closest(p,tri):
 a,b,c=tri[:,0],tri[:,1],tri[:,2];u=b-a;v=c-a;w=p-a
 uu=np.sum(u*u,1);vv=np.sum(v*v,1);uv=np.sum(u*v,1);wu=np.sum(w*u,1);wv=np.sum(w*v,1);den=np.maximum(uu*vv-uv*uv,1e-20)
 x=(vv*wu-uv*wv)/den;y=(uu*wv-uv*wu)/den
 bar=np.stack([1-x-y,x,y],1);q=a+x[:,None]*u+y[:,None]*v
 d=np.sum((q-p)**2,1);d[np.min(bar,1)<-1e-8]=np.inf
 for i,k in [(0,1),(1,2),(2,0)]:
  aa=tri[:,i];e=tri[:,k]-aa;t=np.clip(np.sum((p-aa)*e,1)/np.maximum(np.sum(e*e,1),1e-20),0,1);qq=aa+t[:,None]*e;dd=np.sum((qq-p)**2,1);better=dd<d
  q[better]=qq[better];d[better]=dd[better];new=np.zeros_like(bar);new[:,i]=1-t;new[:,k]=t;bar[better]=new[better]
 i=int(np.argmin(d));return i,q[i],bar[i],float(np.sqrt(d[i]))
SOURCE='58bfba4d1539e165955255021e21a485a5da28395d41db83cefca113928f288e'
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)
D=64; angles=np.arange(D)*2*np.pi/D
ys=[-.085,-.04,.015,.09,.17,.25,.34,.43,.52,.61,.70,.78,.86,.94,1.02,1.09]
ts=[.14,.28,.42,.56,.70,.84,1.]
top=len(ys)+len(ts)
# shape values corresponding to source garment size, not body measurements.
YKEY=np.array([-.085,.3,.65,.86,1.09,1.24,1.40]);XKEY=np.array([.385,.350,.292,.254,.283,.296,.285]);ZKEY=np.array([.237,.224,.205,.188,.194,.190,.166])
class Panel:
 def __init__(self,name,mat):
  self.name=name;self.mat=mat;self.p=[];self.f=[];self.faceuv=[];self.labels=[]
 def point(self,p,label):self.p.append(np.array(p,dtype=np.float64));self.labels.append(label);return len(self.p)-1
 def tri(self,inds,uv,orient=None):
  xyz=np.array([self.p[i] for i in inds]);n=np.cross(xyz[1]-xyz[0],xyz[2]-xyz[0])
  if orient is not None and np.dot(n,orient)<0:inds=(inds[0],inds[2],inds[1]);uv=(uv[0],uv[2],uv[1])
  self.f.append(tuple(inds));self.faceuv.append(tuple(uv))
 def quad(self,inds,uv,orient=None):
  self.tri((inds[0],inds[1],inds[2]),(uv[0],uv[1],uv[2]),orient);self.tri((inds[0],inds[2],inds[3]),(uv[0],uv[2],uv[3]),orient)
def body_point(theta,row):
 if row<len(ys):
  y=ys[row];rx=float(np.interp(y,YKEY,XKEY));rz=float(np.interp(y,YKEY,ZKEY))
  low=(1-smooth(.55,.85,y));hem=(1-smooth(-.085,.12,y))
  # asymmetric soft folds, broad drape; not uniform corrugation or badges
  d=low*(.010*np.cos(9*theta+.5*np.sin(y*4))+.006*np.sin(5*theta-1.1*y))+.004*np.sin(7*theta+3*y)*np.exp(-((y-.93)/.19)**2)
  y+=.0035*np.sin(8*theta+.4)*hem
  return ((rx+d)*np.sin(theta),(y),(rz+d)*np.cos(theta))
 t=ts[row-len(ys)];front=max(0.,np.cos(theta))**5
 necky=1.456-.205*front
 y=ys[-1]+t*(necky-ys[-1]);rx=.283+.025*np.sin(np.pi*t)-.163*(t**4);rz=.194-.102*(t**3)
 # V-neck front depth retains chest coverage; inner fabric insert visible only at open collar.
 rz+=.025*front*(t**2)
 d=.003*np.sin(5*theta+4*y)*np.sin(np.pi*t)
 return ((rx+d)*np.sin(theta),y,(rz+d)*np.cos(theta))
def bodyuv(i,row,wrap=0):
 return (i/D+wrap,1-(row/(top-1)))
def gridpanel(name,mat,points,label,uvfun,orientfun=None):
 m=Panel(name,mat)
 grid=[[m.point(p,label if isinstance(label,str) else label(i,k)) for k,p in enumerate(q)] for i,q in enumerate(points)]
 for i in range(len(grid)-1):
  for k in range(len(grid[i])-1):
   ind=(grid[i][k],grid[i][k+1],grid[i+1][k+1],grid[i+1][k])
   uv=(uvfun(i,k),uvfun(i,k+1),uvfun(i+1,k+1),uvfun(i+1,k))
   orient=orientfun(i,k) if orientfun else None;m.quad(ind,uv,orient)
 return m
def create_panels():
 shell=Panel('connected_torso_armhole_shell','body');grid=[]
 for row in range(top):
  grid.append([shell.point(body_point(theta,row),'body' if row>=11 else 'hem') for theta in angles])
 # actual shared indices at two armholes, no welded-by-guess proximity.
 j0=len(ys);j1=len(ys)+4 # t .14→.70 creates open shoulder/underarm perimeter
 holes=[(11,21,1),(43,53,-1)]
 for row in range(top-1):
  for i in range(D):
   k=(i+1)%D
   if any(j0<=row<j1 and a<=i<b for a,b,s in holes):continue
   # genuine side slits, terminate below hip; external front/back swing panels added separately.
   if row<9 and (i in (15,16,47,48)):continue
   uv=(bodyuv(i,row),bodyuv(i+1,row),bodyuv(i+1,row+1),bodyuv(i,row+1))
   shell.quad((grid[row][i],grid[row][k],grid[row+1][k],grid[row+1][i]),uv)
 seam_report=[]
 for a,b,side in holes:
  loop=[grid[j0][i] for i in range(a,b)]+[grid[j][b] for j in range(j0,j1)]+[grid[j1][i] for i in range(b,a,-1)]+[grid[j][a] for j in range(j1,j0,-1)]
  if len(set(loop))!=len(loop):raise RuntimeError('armhole duplicates')
  n=len(loop);hole=np.array([shell.p[i] for i in loop]);origin=hole.mean(0)
  # exact connected first ring. Arc phase tracks projected boundary orientation around sleeve axis.
  axis=np.array([side*1.,0.,0.]);front=np.array([0.,0.,1.]);cross=np.cross(front,axis);cross/=np.linalg.norm(cross)
  ph=np.arctan2((hole-origin)@cross,(hole-origin)@front)
  un=np.unwrap(ph);orient=1 if np.mean(np.diff(un))>0 else -1
  phases=un[0]+orient*2*np.pi*np.arange(n)/n
  for i in loop:shell.labels[i]='joint_left' if side>0 else 'joint_right'
  sleevegrid=[loop]
  # draped tapered sleeve centreline/length to preserve donor source approximate wrist and shoulder envelope.
  T=np.linspace(.065,1,20)
  for t in T:
   p0=origin; p1=origin+np.array([side*.19,-.025,0.]);p3=np.array([side*.535,.664,-.012]);p2=p3+np.array([-side*.065,.20,0.])
   center=(1-t)**3*p0+3*(1-t)**2*t*p1+3*(1-t)*t*t*p2+t**3*p3
   ax=3*(1-t)**2*(p1-p0)+6*(1-t)*t*(p2-p1)+3*t*t*(p3-p2);ax/=np.linalg.norm(ax);cross_t=np.cross(front,ax);cross_t/=np.linalg.norm(cross_t)
   # moderate sleeve with soft folds, not exaggerated balloon; taper to folded cuff.
   rv=.098+.038*np.sin(np.pi*t*.94)-.008*t
   rz=.111+.026*np.sin(np.pi*t*.95)-.008*t
   coords=[]
   for k,theta in enumerate((1-smooth(.0,.33,t))*un+smooth(.0,.33,t)*phases):
    wrinkle=.008*np.sin(theta*4+2.3*t)*np.exp(-((t-.52)/.34)**2)+.007*np.sin(2*np.pi*t*4+.65*np.sin(theta))*np.exp(-((t-.52)/.19)**2)
    rr=center+(rz+wrinkle)*np.cos(theta)*front+(rv+wrinkle)*np.sin(theta)*cross_t
    # smooth initial boundary blend, exact ring0 remains shared
    blend=float(smooth(.0,.30,t));rr=(1-blend)*(hole[k]+(center-origin))+blend*rr
    hx,hy,hz=hole[k];base_arm=float(smooth(.225,.415,abs(hx)))*float(smooth(.45,.58,hy))*max(float(smooth(.92,1.12,hy)),float(smooth(.34,.47,abs(hx))))
    coords.append(shell.point(rr,('sleeve_left' if side>0 else 'sleeve_right')+'|'+str(float(t))+'|'+str(base_arm)))
   sleevegrid.append(coords)
  for jj in range(len(sleevegrid)-1):
   for k in range(n):
    kk=(k+1)%n;ii=(sleevegrid[jj][k],sleevegrid[jj][kk],sleevegrid[jj+1][kk],sleevegrid[jj+1][k])
    uv=((k/n,jj/(len(sleevegrid)-1)),((k+1)/n,jj/(len(sleevegrid)-1)),((k+1)/n,(jj+1)/(len(sleevegrid)-1)),(k/n,(jj+1)/(len(sleevegrid)-1)))
    mid=(np.array([shell.p[x] for x in ii]).mean(0));center=(np.array([shell.p[x] for x in sleevegrid[jj]]).mean(0)+np.array([shell.p[x] for x in sleevegrid[jj+1]]).mean(0))*.5
    shell.quad(ii,uv,mid-center)
  seam_report.append({'side':side,'armhole_vertices':n,'same_topological_vertex_ids':True})
  # actual turnback cuff as integral end-facing rim, modest 7 mm cloth return, no thick decorative tube
  # use a separate thin material panel copied from sleeve end coordinates, internal turned facing.
  # handled below as mesh panel.
  if side>0:
   left_last=[shell.p[i] for i in sleevegrid[-1]];left_prev=[shell.p[i] for i in sleevegrid[-2]]
   left_prev_labels=[shell.labels[i] for i in sleevegrid[-2]];left_last_labels=[shell.labels[i] for i in sleevegrid[-1]]
  else:
   right_last=[shell.p[i] for i in sleevegrid[-1]];right_prev=[shell.p[i] for i in sleevegrid[-2]]
   right_prev_labels=[shell.labels[i] for i in sleevegrid[-2]];right_last_labels=[shell.labels[i] for i in sleevegrid[-1]]
 # localized Jacobi smoothing of the connected armpit patch, retain armhole boundary topology and neckline.
 adj=collections.defaultdict(set)
 for face in shell.f:
  for i,k in zip(face,(*face[1:],face[0])):adj[i].add(k);adj[k].add(i)
 for _ in range(4):
  new=[]
  for i,p in enumerate(shell.p):
   x,y,z=p;mask=float(smooth(.18,.25,abs(x)))*(1-float(smooth(.44,.58,abs(x))))*float(smooth(1.04,1.12,y))*(1-float(smooth(1.36,1.44,y)))
   if not adj[i] or mask<1e-6:new.append(p.copy());continue
   delta=(np.mean([shell.p[k] for k in adj[i]],axis=0)-p)*.40*mask;rr=np.linalg.norm(delta)
   if rr>.010:delta*=.010/rr
   new.append(p+delta)
  shell.p=new
 panels=[shell]
 # inward turned cuffs and 3.3cm binding at ends, skin transferred from same sleeve donor
 for side,name,coords,previous,prevlabel,lastlabel in [(1,'left',left_last,left_prev,left_prev_labels,left_last_labels),(-1,'right',right_last,right_prev,right_prev_labels,right_last_labels)]:
  ps=np.array(coords);prev=np.array(previous);c=ps.mean(0);pc=prev.mean(0);axis=np.array([side*.42,-.78,0]);axis/=np.linalg.norm(axis)
  # exact preceding sleeve outer ring expanded outward, NOT translated backwards from a narrower endpoint.
  pvec=prev-pc;pvec/=np.maximum(np.linalg.norm(pvec,axis=1,keepdims=True),1e-8)
  vvec=ps-c;vvec/=np.maximum(np.linalg.norm(vvec,axis=1,keepdims=True),1e-8)
  rings=[prev+pvec*.004,ps+vvec*.0025,ps-(ps-c)*.035-axis*.005,ps-(ps-c)*.035-axis*.035]
  rings=[list(q)+[q[0]] for q in rings]
  labels=[prevlabel,lastlabel,lastlabel,lastlabel]
  cuff=gridpanel(name+'_folded_cuff_facing','cuff',rings,lambda i,k:labels[i][k%len(ps)],lambda i,k:(k/(len(ps)),i/3))
  panels.append(cuff)
 # Four overlapping outside swing panels on each side pair. These are cloth patches, not a skirt cylinder.
 for side,theta0 in [(1,np.pi/2),(-1,1.5*np.pi)]:
  for frontward in (-1,1):
   rows=[]
   for y in np.linspace(.54,-.086,15):
    q=[]
    for k in range(10):
     t=k/9;theta=theta0+frontward*(.025+.30*t)
     near=1-smooth(.39,.54,y); rx=float(np.interp(y,YKEY,XKEY))+.002+near*(.009+.012*np.sin(np.pi*t)+.004*np.sin(3*np.pi*t))
     rz=float(np.interp(y,YKEY,ZKEY))+.002+near*(.009+.010*np.sin(np.pi*t))
     q.append((rx*np.sin(theta),y+.0015*np.sin(2*np.pi*t),rz*np.cos(theta)))
    if frontward<0:q=q[::-1]
    rows.append(q)
   # rows top→bottom: winding helper orient outward
   swing=gridpanel('side_swing_'+str(side)+'_'+str(frontward),'hem',rows,'hem',lambda i,k:(k/9,i/14),lambda i,k:np.array([side,0,0]))
   panels.append(swing)
 # front-facing torso surface sampled from shell low rings and upper ring estimates.
 # smooth interpolation across y yields an overlay hugging actual torso surface; no body model used.
 def frontz(x,y):
  values=[]
  for row in range(top):
   pts=np.array([body_point(theta,row) for theta in angles[:D//4+1]])
   ptsneg=np.array([body_point(theta,row) for theta in angles[-D//4:]][::-1])
   pts=pts if x>=0 else ptsneg
   # find approx front shell z at requested x from angular segment, with interpolated current y
   a=np.abs(pts[:,0]);ix=np.argsort(a);z=float(np.interp(abs(x),a[ix],pts[:,2][ix]));yy=float(np.interp(abs(x),a[ix],pts[:,1][ix]))
   values.append((yy,z))
  values=sorted(values)
  return float(np.interp(y,[q[0] for q in values],[q[1] for q in values]))
 # actual crossed underlayer neck coverage (cloth panel, not human anatomy).
 rows=[]
 for t in np.linspace(0,1,14):
  y=1.448*(1-t)+1.15*t;width=.095*(1-t)+.012*t
  q=[]
  for x in np.linspace(-width,width,9):q.append((x,y,frontz(x,y)-.007))
  rows.append(q)
 under=gridpanel('inner_neck_underlap','bind',rows,'body',lambda i,k:(k/8,i/13),lambda i,k:np.array([0,0,1]));panels.append(under)
 # right-over-left orientation: wearer's left positive x crosses down toward wearer right negative x.
 # two physical layered front strips, fine collar binding, overlapping placket. Under strip stops at chest.
 for outer in [False,True]:
  rows=[]
  for i,t in enumerate(np.linspace(0,1,22 if outer else 14)):
   if outer:
    cy=1.435-.43*t;cx=.108-.338*t;wide=.055+.008*t
   else:
    cy=1.432-.25*t;cx=-.108+.125*t;wide=.020
   q=[]
   for k,w in enumerate(np.linspace(-wide/2,wide/2,5)):
    x=cx+w;y=cy+(w*.6 if outer else -w*.45);z=frontz(x,y)+(.012 if outer else .006)
    # actual edge thickness via narrow return crease, avoids fat cylindrical trim
    z+=.0018*np.sin(np.pi*k/4)
    q.append((x,y,z))
   rows.append(q)
  collar=gridpanel('right_overlap_outer_collar' if outer else 'inner_cross_collar','cuff' if outer else 'bind',rows,'body',lambda i,k:(k/4,i/(len(rows)-1)),lambda i,k:np.array([0,0,1]));panels.append(collar)
 # long overlap seam from crossed chest side to lower opening; narrow folded edge not a thick pipe.
 rows=[]
 for i,y in enumerate(np.linspace(1.01,-.08,26)):
  x=-.215*(1-smooth(.25,.68,y))-.228*smooth(.25,.68,y)
  q=[]
  for k,w in enumerate(np.linspace(-.009,.009,4)):
   xx=x+w; # analytic frontz gives actual shell z at selected x
   q.append((xx,y,frontz(xx,y)+.007))
  rows.append(q)
 placket=gridpanel('plain_folded_overlap_edge','body',rows,lambda i,k:'body' if i<6 else 'hem',lambda i,k:(k/3,i/25),lambda i,k:np.array([0,0,1]));panels.append(placket)
 # simple tied sash, understated; not a rigid belt ring. Narrow wrapping panel with ends at wearer's right.
 rows=[]
 for y in [.814,.847,.880]:
  row=[]
  for theta in np.r_[angles,angles[:1]]:
   rx=float(np.interp(y,YKEY,XKEY))+.008;rz=float(np.interp(y,YKEY,ZKEY))+.008
   row.append((rx*np.sin(theta),y+.003*np.sin(theta*2),rz*np.cos(theta)))
  rows.append(row)
 sash=gridpanel('plain_woven_sash','belt',rows,'body',lambda i,k:(k/D,i/2));panels.append(sash)
 # short hanging fabric tie on wearer right; no arbitrary ornament or rank badge.
 for k0 in (0,1):
  rows=[]
  for i,t in enumerate(np.linspace(0,1,12)):
   y=.842-.205*t;x=-.215-.035*k0+(.022 if k0 else -.013)*t
   row=[(x+w,y,frontz(x+w,y)+.014+.004*np.sin(np.pi*t)) for w in np.linspace(-.010,.010,3)]
   rows.append(row)
  panels.append(gridpanel('cloth_tie_end_'+str(k0),'belt',rows,'body',lambda i,k:(k/2,i/11),lambda i,k:np.array([0,0,1])))
 return panels,seam_report
def orient_connected_shell(panel):
 # deterministic orientation propagation on true welded pre-export mesh. Keep original lower-front seed.
 edges=collections.defaultdict(list)
 for fi,t in enumerate(panel.f):
  for u,v in zip(t,(*t[1:],t[0])):edges[tuple(sorted((u,v)))].append((fi, u<v))
 adj=collections.defaultdict(list)
 for e,v in edges.items():
  if len(v)>2:raise RuntimeError('nonmanifold pre-export shell')
  if len(v)==2:
   (i,a),(k,b)=v;adj[i].append((k,a==b));adj[k].append((i,a==b))
 flip={0:False};q=[0]
 for i in q:
  for k,same in adj[i]:
   want=bool(flip[i])^bool(same)
   if k in flip and flip[k]!=want:raise RuntimeError('nonorientable shell')
   if k not in flip:flip[k]=want;q.append(k)
 if len(flip)!=len(panel.f):raise RuntimeError('disconnected shell triangle')
 for i,v in flip.items():
  if v:
   t=panel.f[i];uv=panel.faceuv[i];panel.f[i]=(t[0],t[2],t[1]);panel.faceuv[i]=(uv[0],uv[2],uv[1])
 return sum(flip.values())
def merge_weights(points,labels,donors,joint_index):
 # Measured exact-source skeleton roles. Continuous source-derived garment prescription rather than incompatible point-copy.
 # Hip/knee ranges separated, adapting the verified continuous-hip-knee-side recipe to prevent 5-way truncation.
 # Upper sleeve transition blends torso and arm two-segment weights, common analytic formula across welded armhole.
 allj=[];allw=[];dist=[];fallback=0;maxdiscard=0.
 for p,full_label in zip(points,labels):
  parts=full_label.split('|');label=parts[0]
  names={'body':['body','hem'],'hem':['hem'],'joint_left':['body','sleeve_left'],'joint_right':['body','sleeve_right'],'sleeve_left':['sleeve_left','body'],'sleeve_right':['sleeve_right','body']}[label]
  pool=donors[tuple(names)];_,_,_,distance=closest(p,pool[0]);dist.append(distance)
  x,y,z=p
  if y<.82 and label not in ('sleeve_left','sleeve_right','joint_left','joint_right'):
   side=float(smooth(-.40,.40,x));hip=float(smooth(.43,.80,y));knee=float(smooth(0,.43,y))
   w={'LowerTorso':hip,'LeftUpperLeg':(1-hip)*side*knee,'RightUpperLeg':(1-hip)*(1-side)*knee,'LeftLowerLeg':(1-hip)*side*(1-knee),'RightLowerLeg':(1-hip)*(1-side)*(1-knee)}
  else:
   upper=float(smooth(.79,1.16,y));arm=float(smooth(.225,.415,abs(x)))*float(smooth(.45,.58,y))*max(float(smooth(.92,1.12,y)),float(smooth(.34,.47,abs(x))))
   if label=='hem':arm=0.
   if label in ('sleeve_left','sleeve_right'):
    t=float(parts[1]) if len(parts)>1 else 1.;base=float(parts[2]) if len(parts)>2 else 1.
    arm=base+(1-base)*float(smooth(0.,.32,t))
    lower_arm=float(smooth(.40,.80,t))
   else:lower_arm=1-float(smooth(.87,1.13,y))
   hand='Left' if x>=0 else 'Right'
   w={'LowerTorso':(1-arm)*(1-upper),'UpperTorso':(1-arm)*upper,hand+'UpperArm':arm*(1-lower_arm),hand+'LowerArm':arm*lower_arm}
  rank=sorted([(joint_index[k],v) for k,v in w.items() if v>1e-9],key=lambda q:(-q[1],q[0]))
  if len(rank)>4:raise RuntimeError('analytic weight overflow')
  jj=np.zeros(4,dtype='<u2');ww=np.zeros(4,dtype='<f4');total=sum(v for _,v in rank)
  for i,(k,v) in enumerate(rank):jj[i]=k;ww[i]=v/total
  allj.append(jj);allw.append(ww)
 return np.asarray(allj,dtype='<u2'),np.asarray(allw,dtype='<f4'),{'max_nearest_donor_surface_m':max(dist),'p95_nearest_donor_surface_m':float(np.percentile(dist,95)),'weight_model':'continuous prior measured source hip/leg roles + source torso/arm roles; no direct nearest-weight discontinuity, never >4'}
def main():
 p=argparse.ArgumentParser();p.add_argument('--input',type=pathlib.Path,required=True);p.add_argument('--output-dir',type=pathlib.Path,required=True);a=p.parse_args();b=a.input.read_bytes()
 if sha(b)!=SOURCE:raise SystemExit('SOURCE_HASH_MISMATCH')
 if a.output_dir.exists():raise SystemExit('PRIVATE_OUTPUT_MUST_BE_NEW')
 j,raw=load(b);pre,preraw=load(b);buf=bytearray(raw);vv=j['bufferViews'];acc=j['accessors']
 def put(a,comp,typ,target):
  buf.extend(bytes((-len(buf))%4));vv.append({'buffer':0,'byteOffset':len(buf),'byteLength':a.nbytes,'target':target});buf.extend(a.tobytes());d={'bufferView':len(vv)-1,'componentType':comp,'count':len(a),'type':typ}
  if comp==5126 and typ in ('VEC2','VEC3'):d['min']=a.min(axis=0).astype(float).tolist();d['max']=a.max(axis=0).astype(float).tolist()
  acc.append(d);return len(acc)-1
 donors0={}
 matids={}
 for m in pre['meshes']:
  n=m['name'];q=m['primitives'][0];at=q['attributes'];r='body'
  if n.startswith('Long robe'):r='hem'
  elif n.startswith('cut sleeve'):r='sleeve_left' if ' 1.' in n else 'sleeve_right'
  elif n.startswith('Narrow woven'):matids['belt']=q['material'];continue
  elif n.startswith('Round-collar'):matids['bind']=q['material'];continue
  elif n.startswith('sleeve facing'):matids['cuff']=q['material'];continue
  elif n.startswith('Discreet'):continue
  matids[r if r in ('body','hem') else 'sleeve']=q['material']
  dp=arr(pre,preraw,at['POSITION']);dj=arr(pre,preraw,at['JOINTS_0']);dw=arr(pre,preraw,at['WEIGHTS_0']);ix=arr(pre,preraw,q['indices']).reshape(-1,3);donors0[r]=(dp[ix],dj[ix],dw[ix])
 combos=[('body','hem'),('hem',),('body','sleeve_left'),('body','sleeve_right'),('sleeve_left','body'),('sleeve_right','body')]
 donors={}
 for c in combos:
  dp=np.concatenate([donors0[k][0] for k in c]);dj=np.concatenate([donors0[k][1] for k in c]);dw=np.concatenate([donors0[k][2] for k in c]);donors[c]=(dp,dj,dw)
 # Main body neutral dyed blue; underlap/bind source cream. External panels source same blue plain weave/hem. No rank motifs.
 panels,seams=create_panels();flipped=orient_connected_shell(panels[0]);joint_index={pre['nodes'][i]['name']:k for k,i in enumerate(pre['skins'][0]['joints'])};newmesh=[];report=[]
 for panel in panels:
  pts=np.array(panel.p,dtype='<f4');fi=np.asarray(panel.f,dtype=np.int32);tris=pts[fi];cr=np.cross(tris[:,1]-tris[:,0],tris[:,2]-tris[:,0]);area=np.linalg.norm(cr,axis=1)
  good=area>1e-9
  if not np.all(good):raise SystemExit('degenerate '+panel.name+' '+str(np.count_nonzero(~good)))
  norm=np.zeros_like(pts)
  for k in range(3):np.add.at(norm,fi[:,k],cr)
  norms=np.linalg.norm(norm,axis=1);valid=norms>1e-9;norm[valid]/=norms[valid,None];norm[~valid]=[0,1,0]
  # create exact weld-equivalent index copies only at UV chart boundaries
  skinj,skinw,stats=merge_weights(pts,panel.labels,donors,joint_index);lookup={};order=[];uv=[];outidx=[]
  for tri,uvtri in zip(fi,panel.faceuv):
   for i,uv0 in zip(tri,uvtri):
    key=(int(i),round(float(uv0[0]),7),round(float(uv0[1]),7));k=lookup.get(key)
    if k is None:k=len(order);lookup[key]=k;order.append(i);uv.append(uv0)
    outidx.append(k)
  order=np.array(order);uv=np.array(uv,dtype='<f4')
  at={'POSITION':put(pts[order],5126,'VEC3',34962),'NORMAL':put(norm[order],5126,'VEC3',34962),'TEXCOORD_0':put(uv,5126,'VEC2',34962),'JOINTS_0':put(skinj[order],5123,'VEC4',34962),'WEIGHTS_0':put(skinw[order],5126,'VEC4',34962)}
  prim={'attributes':at,'indices':put(np.array(outidx,dtype='<u2').reshape(-1,1),5123,'SCALAR',34963),'material':matids[panel.mat],'mode':4}
  newmesh.append({'name':panel.name,'primitives':[prim]})
  report.append({'panel':panel.name,'triangles':len(fi),'weld_vertices':len(pts),'export_vertices':len(order),'min_area':float(area.min()),**stats})
 # reuse exact source rig and inverse bind accessor. Replace only old garment nodes (source file untouched).
 oldnodes=[i for i,n in enumerate(j['nodes']) if 'mesh'in n]
 for i in oldnodes:j['nodes'][i].pop('mesh',None);j['nodes'][i].pop('skin',None)
 root=j['scenes'][j.get('scene',0)]['nodes'][0]
 for k,m in enumerate(newmesh):
  n={'name':m['name'],'mesh':k,'skin':0};j['nodes'].append(n);j['nodes'][root].setdefault('children',[]).append(len(j['nodes'])-1)
 j['meshes']=newmesh
 if j['skins']!=pre['skins'] or any(j['nodes'][i]!=pre['nodes'][i] for i in pre['skins'][0]['joints']) or bytes(buf[:len(raw)])!=raw:raise SystemExit('source rig mutated')
 buf.extend(bytes((-len(buf))%4));j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4)
 res=struct.pack('<4sII',b'glTF',2,12+8+len(js)+8+len(buf))+struct.pack('<I4s',len(js),b'JSON')+js+struct.pack('<I4s',len(buf),b'BIN\0')+buf
 a.output_dir.mkdir(parents=True);(a.output_dir/'candidate.glb').write_bytes(res)
 proof={'source_sha256':sha(b),'candidate_sha256':sha(res),'recipe_sha256':sha(pathlib.Path(__file__).read_bytes()),'source_skin_and_bones_exact':True,'actual_shared_armhole_topology':seams,'consistent_shell_orientation_faces_flipped':flipped,'panels':report,'scope':'Private new sewn-panel topology prototype, historically informed plain robe not exact 1517 garment; full-body, collision, walk, mobile or commercial NOT approved.'}
 (a.output_dir/'evidence.json').write_text(json.dumps(proof,indent=2));print(json.dumps(proof))
if __name__=='__main__':main()
