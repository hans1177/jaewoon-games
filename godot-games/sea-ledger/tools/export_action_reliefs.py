#!/usr/bin/env python3
"""Only technical crop+uniform scale+transparent padding of exact ImageGen originals.
No redraw, recolor, geometry alteration, artificial matte or alpha threshold erase.
"""
from pathlib import Path
from PIL import Image
import numpy as np, json,hashlib
RAW = {"attack":"33d3efc83ae706183598addceae2a7de93e18ebc","naval_shot":"2359a1e19254ca329fb0a984cad975701f173913","cast_line":"d255f0d93ae2328fa07abf29e5df583d3e8ae5e0","hunting_aim":"fd62c5ca1eba22073dfbc581e5a94a3d4a76e392"}
def git(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def export(raw_dir=Path('raw'),out_dir=Path('assets/ui/frame/icon')):
 out_dir.mkdir(parents=True,exist_ok=True);result={}
 for name,pin in RAW.items():
  src=raw_dir/(name+'.png');b=src.read_bytes();assert git(b)==pin
  im=Image.open(src);assert im.mode=='RGBA'
  a=np.asarray(im)[:,:,3];ys,xs=np.where(a>8);x0,x1=xs.min(),xs.max()+1;y0,y1=ys.min(),ys.max()+1
  # Crop around visible alpha with small preserved boundary padding.
  # Existing glyph pixels and alpha retained in crop, no alpha erasure/matting.
  pad=6;box=(max(0,x0-pad),max(0,y0-pad),min(im.width,x1+pad),min(im.height,y1+pad))
  cut=im.crop(box)
  cx=(x0+x1-1)/2;cy=(y0+y1-1)/2
  r=np.hypot(xs-cx,ys-cy).max()
  scale=min(171.0/r,346/cut.width,346/cut.height)
  wh=(round(cut.width*scale),round(cut.height*scale));scaled=cut.resize(wh,Image.Resampling.LANCZOS)
  canvas=Image.new('RGBA',(384,384))
  canvas.alpha_composite(scaled,((384-wh[0])//2,(384-wh[1])//2))
  dest=out_dir/(name+'.png')
  if dest.exists():raise RuntimeError('Refuse overwrite existing icon '+str(dest))
  canvas.save(dest,optimize=True)
  ca=np.asarray(canvas)[:,:,3];yy,xx=np.where(ca>8);rr=np.hypot(xx-191.5,yy-191.5).max()
  assert rr<174 and np.count_nonzero(ca[:8])==0 and np.count_nonzero(ca[-8:])==0 and np.count_nonzero(ca[:,:8])==0 and np.count_nonzero(ca[:,-8:])==0
  result[name]={'raw_git_blob':pin,'raw_size':list(im.size),'technical_crop':list(map(int,box)),'uniform_scale':float(scale),'scaled_size':list(wh),'final_size':[384,384],'final_visible_radius':float(rr),'final_alpha_zero_px':int((ca==0).sum()),'final_git_blob':git(dest.read_bytes()),'final_sha256':hashlib.sha256(dest.read_bytes()).hexdigest(),'source_method':'built-in ImageGen transparent original, technical crop/scale/padding only'}
 return result
if __name__=='__main__':
 print(json.dumps(export(),indent=2))
