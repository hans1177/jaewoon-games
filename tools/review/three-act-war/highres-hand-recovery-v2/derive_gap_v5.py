"""Derive conservative thumb/index negative-space prism from *both* actual palm and dorsal masks; no side identity assumed."""
import json,hashlib,pathlib,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes
P=pathlib.Path(__file__).parent;S=P/'shield_hands_neutral_reference.png';assert hashlib.sha256(S.read_bytes()).hexdigest()=='73d20b5a4e5526074e775e3e5ff4e2c5ac423a791ef1367a10ddc1aa4557b527';I=np.array(Image.open(S).convert('RGB'));D=json.loads((P/'fit_v4.json').read_text());out={}
def runs(xs):return [] if not len(xs) else [np.array([a[0],a[-1]]) for a in np.split(xs,np.flatnonzero(np.diff(xs)>1)+1)]
for s,d in D.items():
 masks={}
 for k,o in d['view_parameters'].items():
  x0,x1,y0,y1=o['bounds'];rgb=I[y0:y1,x0:x1].astype(float);mask=(rgb[:,:,0]-rgb[:,:,1]>14)&(rgb[:,:,1]-rgb[:,:,2]>10);lab,n=label(mask);counts=np.bincount(lab.ravel());counts[0]=0;m=np.zeros(I.shape[:2],bool);m[y0:y1,x0:x1]=binary_fill_holes(lab==counts.argmax());masks[k]=(o,m)
 def toq(px,o):
  sc=d['length']/(o['anchor'][1]-o['tip'][1]);return np.stack([d['lo']+(o['anchor'][1]-px[...,1])*sc,(px[...,0]-o['anchor'][0])*o['sign']*sc],-1)
 def pix(q,o):
  sc=d['length']/(o['anchor'][1]-o['tip'][1]);return np.stack([o['anchor'][0]+q[...,1]/sc*o['sign'],o['anchor'][1]-(q[...,0]-d['lo'])/sc],-1)
 def row(x,o,m):
  y=int(round(pix(np.array([x,0]),o)[1]));return sorted([np.sort(toq(np.array([[r[0],y],[r[1],y]]),o)[:,1]) for r in runs(np.flatnonzero(m[y]))],key=lambda a:a[0])
 # Source cut only negative visible space intersection, with 0.40mm safety inset (~1.5 source pixels) from both source edges. 0.5mm step.
 grid=np.arange(.041,.08501,.0005);both=[]
 for x in grid:
  a=[];b=[]
  for k,(o,m) in masks.items():
   rr=row(x,o,m)
   if len(rr)>=2 and rr[-1].mean()>.028 and rr[-1][0]>rr[-2][1]:a.append(rr[-2][1]);b.append(rr[-1][0])
   elif len(rr) and rr[-1].mean()<.027 and x>.060:a.append(rr[-1][1]);b.append(.060)
  if len(a)==2 and min(b)-max(a)>.001:both.append([x,max(a)+.0004,min(b)-.0004])
 both=np.array(both);assert len(both)>50 and np.max(np.diff(both[:,0]))<.0011;# reduce x step to measured, preserve visible edge. Close cutter outside thumb and index distal beyond .085.
 poly=np.vstack([both[:,[0,1]],both[::-1][:,[0,2]]]);
 # Close tip of cutter beyond source qx region naturally outside actual current excess—last x .085 where actual outer index within source.
 audit={}
 for k,(o,m) in masks.items():
  im=Image.new('1',(1536,1024));ImageDraw.Draw(im).polygon([tuple(z) for z in pix(poly,o)],fill=1);C=np.asarray(im);audit[k]={'cutter_pixels':int(C.sum()),'source_foreground_overlap_pixels':int((C&m).sum()),'fraction':float((C&m).sum()/C.sum())};assert audit[k]['fraction']<.005
 out[s]={'polygon_local_xy':poly.tolist(),'gap_root_mm':float(both[0,0]*1000),'min_gap_width_mm':float((both[:,2]-both[:,1]).min()*1000),'max_gap_width_mm':float((both[:,2]-both[:,1]).max()*1000),'safety_inset_mm':.4,'source_negative_intersection_checks':audit,'inferred_depth_only':True}
(P/'gap_v5.json').write_text(json.dumps(out,indent=2));print({s:{k:v for k,v in a.items() if k!='polygon_local_xy'} for s,a in out.items()})
