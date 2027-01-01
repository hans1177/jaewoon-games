"""Review-only actual raster gate. Source/manual ROIs are specific to shield and fixed camera.
Do not use this as visual approval. It only rejects vanished blue iris pixels."""
import argparse,hashlib,json
from pathlib import Path
import numpy as np
from PIL import Image
SRC_SHA='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
SROI=[[275,272,350,310],[415,272,490,310]]
RROI=[[200,290,270,341],[290,290,358,341]]
def counts(path,rois,shape):
 a=np.array(Image.open(path).convert('RGB')).astype(int)
 if a.shape!=shape: raise ValueError('unexpected image size or unverified camera')
 result=[]
 for x,y,x1,y1 in rois:
  q=a[y:y1,x:x1];result.append(int(np.sum((q[:,:,2]>q[:,:,0]+12)&(q[:,:,2]>q[:,:,1]+8))))
 return result
def gate(source,baseline,candidate):
 if hashlib.sha256(source.read_bytes()).hexdigest()!=SRC_SHA:raise ValueError('wrong exact source')
 s=counts(source,SROI,(724,2172,3));b=counts(baseline,RROI,(560,560,3));c=counts(candidate,RROI,(560,560,3))
 if min(s)<20 or min(b)<20:raise ValueError('baseline/source iris unsupported')
 ratios=[u/v for u,v in zip(c,b)]
 return {'gate':'PASS_VISIBILITY_ONLY' if min(ratios)>=.8 else 'REJECT_IRIS_OCCLUSION',
 'source_blue_px':s,'baseline_blue_px':b,'candidate_blue_px':c,'ratios':ratios,
 'source_sha256':SRC_SHA,'baseline_sha256':hashlib.sha256(baseline.read_bytes()).hexdigest(),
 'candidate_sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),'visual_approval':False,'game_registration':False}
if __name__=='__main__':
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('source',type=Path);p.add_argument('baseline',type=Path);p.add_argument('candidate',type=Path);p.add_argument('receipt',type=Path);a=p.parse_args()
 if a.receipt.exists():raise ValueError('refuse overwrite')
 r=gate(a.source,a.baseline,a.candidate);a.receipt.write_text(json.dumps(r,indent=2));print(json.dumps(r));raise SystemExit(0 if r['gate']=='PASS_VISIBILITY_ONLY' else 2)

