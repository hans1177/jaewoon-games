"""Bounded source-guided thumb-index web and existing open-wrist curve correction. No new topology or grip seating."""
import json,pathlib,hashlib,collections,copy,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes
P=pathlib.Path(__file__).parent;D=json.loads((P/'fit.json').read_text());S=P/'shield_hands_neutral_reference.png';sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest();assert sha(S)=='73d20b5a4e5526074e775e3e5ff4e2c5ac423a791ef1367a10ddc1aa4557b527';I=np.array(Image.open(S).convert('RGB'));V3=copy.deepcopy(D)
smooth=lambda x:(lambda t:t*t*(3-2*t))(np.clip(x,0,1));report={}
def runs(xs):return [] if not len(xs) else [np.array([a[0],a[-1]]) for a in np.split(xs,np.flatnonzero(np.diff(xs)>1)+1)]
for s,d in D.items():
 V=np.array(d['local_vertices']);F=np.array([(f[0],f[k],f[k+1]) for f in d['faces'] for k in range(1,len(f)-1)]);A=np.array(d['basis']);wp=np.array(d['origin']);masks={}
 for k,o in d['view_parameters'].items():
  x0,x1,y0,y1=o['bounds'];rgb=I[y0:y1,x0:x1].astype(float);mask=(rgb[:,:,0]-rgb[:,:,1]>14)&(rgb[:,:,1]-rgb[:,:,2]>10);lab,n=label(mask);counts=np.bincount(lab.ravel());counts[0]=0;m=np.zeros(I.shape[:2],bool);m[y0:y1,x0:x1]=binary_fill_holes(lab==counts.argmax());masks[k]=(o,m)
 def toq(px,o):
  sc=d['length']/(o['anchor'][1]-o['tip'][1]);return np.stack([d['lo']+(o['anchor'][1]-px[...,1])*sc,(px[...,0]-o['anchor'][0])*o['sign']*sc],-1)
 def pix(q,o):
  sc=d['length']/(o['anchor'][1]-o['tip'][1]);return np.stack([o['anchor'][0]+q[...,1]/sc*o['sign'],o['anchor'][1]-(q[...,0]-d['lo'])/sc],-1)
 def row_runs(x,o,m):
  y=int(round(pix(np.array([x,0]),o)[1]));return sorted([np.sort(toq(np.array([[r[0],y],[r[1],y]]),o)[:,1]) for r in runs(np.flatnonzero(m[y]))],key=lambda a:a[0])
 # Source paired view gap is present only when last source component is the thumb (inner/outer centers positive). Exact visible gap profile.
 grid=np.linspace(.038,.084,185);ix=[];th=[];apex=[]
 for x in grid:
  ir=[];tr=[]
  for k,(o,m) in masks.items():
   r=row_runs(x,o,m)
   if len(r)>=2 and r[-1].mean()>.028 and (r[-1][0]-r[-2][1])>.00045:
    ir.append(r[-2][1]);tr.append(r[-1][0])
   elif r and r[-1].mean()<.027 and x>.06:ir.append(r[-1][1])
  if len(ir)==2:ix.append([x,np.mean(ir)])
  if len(tr)==2:th.append([x,np.mean(tr)]);apex.append(x)
 ix=np.array(ix);th=np.array(th);assert len(ix)>40 and len(th)>40;root=min(apex);x=V[:,0];y=V[:,1];z=V[:,2];dlt=np.zeros_like(V)
 index_limit=np.interp(x,ix[:,0],ix[:,1]);thumb_limit=np.interp(x,th[:,0],th[:,1]);tw=np.array([sum(v for k,v in w.items() if k.startswith('thumb.')) for w in d['weights']]);iw=np.array([sum(v for k,v in w.items() if k.startswith('index.')) for w in d['weights']]);pw=np.array([sum(v for k,v in w.items() if k.startswith('finger_palm.')) for w in d['weights']]);
 index_gate=smooth((x-ix[0,0])/.003)*smooth((.083-x)/.009)*smooth((y-.018)/.006)*smooth((iw+pw-.35)/.45)*(1-smooth((tw-.25)/.35));thumb_gate=smooth((x-th[0,0])/.003)*smooth((th[-1,0]+.002-x)/.004)*smooth((tw-.35)/.45)
 dlt[:,1]=-np.clip(y-index_limit,0,.008)*index_gate+np.clip(thumb_limit-y,0,.007)*thumb_gate
 # Existing connective web vertices (palm weights, first web depth) lowered toward source-visible web valley; no cut, no invented surface.
 mid=(index_limit+thumb_limit)*.5;web_gate=smooth((x-root)/.007)*smooth((root+.023-x)/.010)*smooth((.012-abs(y-mid))/.007)*smooth((pw-.40)/.4)*smooth((z-.001)/.006)
 dlt[:,0]=-np.minimum(np.maximum(x-root,0),.009)*web_gate
 # Exact original 22-vertex open wrist boundary only, align its visible 2D rim to paired source cut. Preserve existing depth and boundary count; no cap or cuff.
 E=collections.Counter(tuple(sorted([a,b])) for f in d['faces'] for a,b in zip(f,f[1:]+f[:1]));bd=sorted({v for e,n in E.items() if n==1 for v in e});assert len(bd)==22 and not any(n>2 for n in E.values());adj=[set() for v in V]
 for a,b in E:adj[a].add(b);adj[b].add(a)
 wrist_targets=[]
 for i in bd:
  vals=[]
  for k,(o,m) in masks.items():
   X=round(pix(np.array([d['lo'],V[i,1]]),o)[0]);cols=np.flatnonzero(m[int(o['anchor'][1])-40:int(o['anchor'][1])+18,max(0,min(1535,X))]);
   if len(cols)==0:
    # Source wrist cut visible width narrower: nearest source-supported column at same original lower band.
    band=m[int(o['anchor'][1])-25:int(o['anchor'][1])+18];available=np.flatnonzero(band.any(0));X=int(available[np.argmin(abs(available-X))]);cols=np.flatnonzero(m[int(o['anchor'][1])-40:int(o['anchor'][1])+18,X]);
   Y=int(o['anchor'][1])-40+int(cols[-1]);vals.append(toq(np.array([X,Y]),o))
  tgt=np.mean(vals,0);wrist_targets.append(tgt);dlt[i,:2]=np.clip(tgt-V[i,:2],-.008,.008)
 # Transfer existing boundary deformation onto adjacent original wrist ring with taper. No unrelated body/rig edits.
 ring=sorted({v for i in bd for v in adj[i] if v not in bd});
 for i in ring:
  near=[a for a in adj[i] if a in bd]
  if near:dlt[i,:2]=np.mean(dlt[near,:2],0)*.33
 # One bounded local smooth field iteration for web only, preserving wrist ring explicit source curve.
 U=dlt.copy();wr=set(bd)|set(ring)
 for i in range(len(V)):
  if i in wr or not adj[i]:continue
  if np.linalg.norm(dlt[i])>1e-8 or any(np.linalg.norm(dlt[n])>1e-8 for n in adj[i]):U[i]=.8*dlt[i]+.2*np.mean(dlt[list(adj[i])],0)
 # Project actual 3D triangles into paired source. Only accept numerically improved full silhouettes AND web ROI, with no severe normal inversion or degeneracy.
 def metric(q):
  res={}
  for k,(o,m) in masks.items():
   im=Image.new('1',(1536,1024));dr=ImageDraw.Draw(im);u=pix(q[:,:2],o)
   for f in F:dr.polygon([tuple(w) for w in u[f]],fill=1)
   p=np.asarray(im);X,Y=np.meshgrid(np.arange(1536),np.arange(1024));coord=toq(np.stack([X,Y],-1),o);roi=(coord[:,:,0]>.04)&(coord[:,:,0]<.074)&(coord[:,:,1]>.016)&(coord[:,:,1]<.043);res[k]={'iou':float((p&m).sum()/(p|m).sum()),'web_false_positive_pixels':int((p&~m&roi).sum()),'web_false_negative_pixels':int((~p&m&roi).sum())}
  return res
 def geo(q):
  a=np.cross(V[F[:,1]]-V[F[:,0]],V[F[:,2]]-V[F[:,0]]);b=np.cross(q[F[:,1]]-q[F[:,0]],q[F[:,2]]-q[F[:,0]]);ratio=np.linalg.norm(b,axis=1)/np.maximum(np.linalg.norm(a,axis=1),1e-12);cos=np.sum(a*b,axis=1)/(np.maximum(np.linalg.norm(a,axis=1)*np.linalg.norm(b,axis=1),1e-12));return {'min_area_ratio':float(ratio.min()),'max_area_ratio':float(ratio.max()),'normal_dot_min':float(cos.min()),'normal_flips':int(sum(cos<0))}
 before=metric(V);trials=[];chosen=None
 for strength in [1.,.75,.5,.25]:
  W=V+U*strength;me=metric(W);g=geo(W);trials.append({'strength':strength,'metrics':me,'geometry':g});
  if all(me[k]['iou']>=before[k]['iou'] and me[k]['web_false_positive_pixels']<before[k]['web_false_positive_pixels'] for k in me) and g['normal_flips']==0 and g['min_area_ratio']>.22:
   chosen=(strength,W,me,g);break
 if chosen is None:raise RuntimeError('No source-supported correction satisfies silhouette and geometry invariants: '+str(trials))
 strength,W,after,g=chosen;d['local_vertices']=W.tolist();d['vertices']=(wp+W@A.T).tolist();assert d['bones']==V3[s]['bones'] and d['faces']==V3[s]['faces'] and d['weights']==V3[s]['weights'];delta=np.linalg.norm(W-V,axis=1)
 report[s]={'source_gap_root_mm':root*1000,'accepted_strength':strength,'max_displacement_mm':float(delta.max()*1000),'changed_vertices':int(sum(delta>1e-8)),'before':before,'after':after,'geometry':g,'trials':trials,'open_wrist_edges':len(bd),'wrist_longitudinal_range_mm_before':float(np.ptp(V[bd,0])*1000),'wrist_longitudinal_range_mm_after':float(np.ptp(W[bd,0])*1000),'source_wrist_targets_mm':(np.array(wrist_targets)*1000).tolist(),'body_and_digit_rest_and_weights_exact':True,'wrist_cap_added':False}
(P/'fit_v4.json').write_text(json.dumps(D));(P/'web_wrist_receipt.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
