"""Recover source-conditioned anatomical silhouette fit; preserve neutral CC0 topology."""
import json,hashlib,pathlib,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion
from scipy.interpolate import RBFInterpolator
P=pathlib.Path(__file__).parent;ROOT=P.parent;S=P/'shield_hands_neutral_reference.png';D=ROOT/'finger-rig-review/neutral_finger_authoring.json';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(S)=='73d20b5a4e5526074e775e3e5ff4e2c5ac423a791ef1367a10ddc1aa4557b527' and sha(D)=='13f8515799a33b281284119edb674d279d8b0ce0828c5b8ec63e585ee9764924';I=np.array(Image.open(S).convert('RGB'));D=json.loads(D.read_text());
# Cross-row same handedness confirmed from palm/dorsum thumb position. Lower row starts y483, not y512; all digits retained.
views={
'L_palm':([315,951],[316,507],1,(120,480,500,985),[[[371,832],[405,773],[438,732],[451,666]],[[366,677],[373,635],[376,591],[376,534]],[[315,665],[316,618],[316,567],[316,507]],[[265,681],[260,636],[260,594],[261,534]],[[234,708],[218,678],[211,643],[208,593]]]),
'L_dorsal':([773,457],[774,13],-1,(580,940,2,478),[[[695,332],[661,268],[637,225],[627,172]],[[715,184],[714,133],[714,88],[713,39]],[[773,178],[773,122],[773,67],[774,13]],[[832,190],[834,139],[835,98],[835,45]],[[870,209],[882,174],[886,147],[886,102]]]),
'R_palm':([317,457],[317,13],-1,(130,470,2,478),[[[260,335],[223,270],[195,230],[183,173]],[[268,184],[258,142],[255,99],[257,42]],[[317,178],[317,119],[317,73],[317,13]],[[369,185],[373,143],[376,101],[376,42]],[[400,208],[414,179],[422,148],[425,99]]]),
'R_dorsal':([774,953],[774,507],1,(590,960,490,985),[[[853,838],[891,774],[913,737],[912,666]],[[827,682],[835,633],[834,578],[833,532]],[[776,675],[775,617],[775,563],[774,506]],[[717,684],[714,638],[710,588],[710,538]],[[672,703],[659,681],[659,640],[656,596]]])}
for k,(a,t,sg,b,land) in list(views.items()):
 x0,x1,y0,y1=b;rgb=I[y0:y1,x0:x1].astype(float);m=(rgb[:,:,0]-rgb[:,:,1]>14)&(rgb[:,:,1]-rgb[:,:,2]>10);lab,n=label(m);counts=np.bincount(lab.ravel());counts[0]=0;M=np.zeros(I.shape[:2],bool);M[y0:y1,x0:x1]=binary_fill_holes(lab==counts.argmax());views[k]=dict(anchor=np.array(a),tip=np.array(t),sign=sg,bounds=b,land=np.array(land,float),mask=M)
NAMES=['thumb','index','middle','ring','little'];out={};report={}
for s,d in D.items():
 g=d['source_grip_frame'];A=np.array([g['cross'],g['axis'],g['front']]).T;wp=np.array(g['center'])-A[:,0]*.070-A[:,2]*.019;V=(np.array(d['vertices'])-wp)@A;F=np.array([(f[0],f[k],f[k+1]) for f in d['faces'] for k in range(1,len(f)-1)]);lo,hi=V[:,0].min(),V[:,0].max();length=hi-lo
 def toq(v,k):
  o=views[k];scale=length/(o['anchor'][1]-o['tip'][1]);return np.stack([lo+(o['anchor'][1]-v[...,1])*scale,(v[...,0]-o['anchor'][0])*o['sign']*scale],axis=-1)
 def pix(v,k):
  o=views[k];scale=length/(o['anchor'][1]-o['tip'][1]);return np.stack([o['anchor'][0]+v[...,1]/scale*o['sign'],o['anchor'][1]-(v[...,0]-lo)/scale],axis=-1)
 def raster(q,W,H):
  im=Image.new('1',(W,H));dr=ImageDraw.Draw(im)
  for f in F:dr.polygon([tuple(z) for z in q[f]],fill=1)
  return np.asarray(im)
 oldpx=lambda q:np.stack([q[...,1]*5000+450,700-q[...,0]*5000],-1);oldmask=raster(oldpx(V),900,900);keys=[s+'_palm',s+'_dorsal'];src=np.mean([toq(views[k]['land'],k) for k in keys],axis=0);orig=[];dest=[];chain=[];add=lambda a,b:(orig.append(a),dest.append(b))
 for fi,n in enumerate(NAMES):
  c=[(np.array(d['bones'][f'{n}.{k:02d}.{s}']['head'])-wp)@A for k in range(1,4)];c.append((np.array(d['bones'][f'{n}.03.{s}']['tail'])-wp)@A);chain.append(c)
  for k in range(4):add(c[k][:2],src[fi,k])
 chain=np.array(chain)
 for qx in [lo+.002,0,.015,.032,.045]:
  xs=np.flatnonzero(oldmask[round(700-qx*5000)]);sides=[]
  for k in keys:
   y=round(pix(np.array([qx,0]),k)[1]);xx=np.flatnonzero(views[k]['mask'][y]);v=toq(np.array([[xx[0],y],[xx[-1],y]]),k)[:,1];sides.append(np.sort(v))
  tgt=np.mean(sides,0);add([qx,(xs[0]-450)/5000],[qx,tgt[0]]);add([qx,(xs[-1]-450)/5000],[qx,tgt[1]])
 def ray(mask,origin,vec,limit,pxfn):
  tt=np.linspace(0,limit,200);p=np.round(pxfn(origin+tt[:,None]*vec)).astype(int);valid=(p[:,0]>=0)&(p[:,0]<mask.shape[1])&(p[:,1]>=0)&(p[:,1]<mask.shape[0]);z=np.zeros(len(tt),bool);z[valid]=mask[p[valid,1],p[valid,0]];bad=np.flatnonzero(~z);return tt[bad[0]-1] if len(bad) and bad[0]>0 else None
 for fi,n in enumerate(NAMES):
  for seg,t in [(1,.30),(2,.35)]:
   a,b=chain[fi,seg:seg+2,:2];c,e=src[fi,seg:seg+2];u=a+(b-a)*t;p=c+(e-c)*t;v=np.array([-(b-a)[1],(b-a)[0]]);v/=np.linalg.norm(v);w=np.array([-(e-c)[1],(e-c)[0]]);w/=np.linalg.norm(w)
   for side in [-1,1]:
    wd=ray(oldmask,u,v*side,.018,oldpx);ws=[ray(views[k]['mask'],p,w*side,.018,lambda q:pix(q,k)) for k in keys]
    if wd and all(z for z in ws) and .002<wd<.018 and .0015<np.mean(ws)<.015:add(u+side*v*wd,p+side*w*np.mean(ws))
 orig=np.array(orig);dest=np.array(dest)
 for sm in [.0001,.0005,.001,.003,.008,.015,.03,.06,.10]:
  f=RBFInterpolator(orig/length,dest/length,kernel='thin_plate_spline',smoothing=sm);warp=lambda q:f(np.asarray(q)/length)*length;eps=1e-5;Jx=(warp(V[:,:2]+[eps,0])-warp(V[:,:2]-[eps,0]))/(2*eps);Jy=(warp(V[:,:2]+[0,eps])-warp(V[:,:2]-[0,eps]))/(2*eps);det=Jx[:,0]*Jy[:,1]-Jx[:,1]*Jy[:,0]
  if det.min()>.035:break
 assert det.min()>.035;W=V.copy();W[:,:2]=warp(V[:,:2]);W[:,2]*=.65
 bones={}
 for n,z in d['bones'].items():
  o={}
  for k in ['head','tail']:
   q=(np.array(z[k])-wp)@A;q[:2]=warp(q[None,:2])[0];q[2]*=.65;o[k]=(wp+q@A.T).tolist()
  o['parent']=z['parent'];bones[n]=o
 iou={}
 for k in keys:
  M=raster(pix(W[:,:2],k),1536,1024);S=views[k]['mask'];iou[k]=float((M&S).sum()/(M|S).sum())
 # Actual handedness: palm view must show thumb-right for L and thumb-left for R; basis orientation determines physical facing sign.
 palm_sign=(-1 if s=='L' else 1)*int(np.sign(np.linalg.det(A)))
 out[s]={'vertices':(wp+W@A.T).tolist(),'faces':d['faces'],'weights':d['weights'],'bones':bones,'local_vertices':W.tolist(),'basis':A.tolist(),'origin':wp.tolist(),'length':length,'lo':lo,'hi':hi,'palm_facing_sign':palm_sign,'view_parameters':{k:{z:(v.tolist() if isinstance(v,np.ndarray) else v) for z,v in views[k].items() if z!='mask'} for k in keys}}
 report[s]={'controls':len(orig),'tps_smoothing':sm,'determinant_min':float(det.min()),'nonpositive_vertices':int(sum(det<=0)),'silhouette_iou':iou,'depth_scale':.65,'palm_facing_sign':palm_sign,'basis_det':float(np.linalg.det(A)),'max_displacement_mm':float(np.linalg.norm(W-V,axis=1).max()*1000),'source_side_identity':'ambiguous, no side map'}
(P/'fit.json').write_text(json.dumps(out));(P/'fit_receipt.json').write_text(json.dumps(report,indent=2));print(report)
