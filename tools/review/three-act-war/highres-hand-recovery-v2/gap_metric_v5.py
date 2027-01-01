import json,pathlib,numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes
P=pathlib.Path(__file__).parent;D4=json.loads((P/'fit_v4.json').read_text());D5=json.loads((P/'fit_v5.json').read_text());G=json.loads((P/'gap_v5.json').read_text());I=np.array(Image.open(P/'shield_hands_neutral_reference.png').convert('RGB'));R={}
for s,d in D4.items():
 R[s]={}
 for k,o in d['view_parameters'].items():
  x0,x1,y0,y1=o['bounds'];rgb=I[y0:y1,x0:x1].astype(float);mask=(rgb[:,:,0]-rgb[:,:,1]>14)&(rgb[:,:,1]-rgb[:,:,2]>10);lab,n=label(mask);c=np.bincount(lab.ravel());c[0]=0;M=np.zeros(I.shape[:2],bool);M[y0:y1,x0:x1]=binary_fill_holes(lab==c.argmax());sc=d['length']/(o['anchor'][1]-o['tip'][1]);pix=lambda q:np.stack([o['anchor'][0]+q[...,1]/sc*o['sign'],o['anchor'][1]-(q[...,0]-d['lo'])/sc],-1)
  def raster(D):
   im=Image.new('1',(1536,1024));dr=ImageDraw.Draw(im);v=pix(np.array(D[s]['local_vertices'])[:,:2]);
   for f in D[s]['faces']:dr.polygon([tuple(z) for z in v[f]],fill=1)
   return np.asarray(im)
  a=raster(D4);b=raster(D5);pr=Image.new('1',(1536,1024));ImageDraw.Draw(pr).polygon([tuple(z) for z in pix(np.array(G[s]['polygon_local_xy']))],fill=1);gap=np.asarray(pr)&~M;R[s][k]={'before_iou':float((a&M).sum()/(a|M).sum()),'after_iou':float((b&M).sum()/(b|M).sum()),'source_negative_gap_pixels_occupied_before':int((a&gap).sum()),'source_negative_gap_pixels_occupied_after':int((b&gap).sum()),'source_foreground_lost_pixels':int((a&M&~b).sum()),'new_foreground_supported_pixels':int((~a&M&b).sum())};print(s,k,R[s][k])
(P/'gap_projection_receipt_v5.json').write_text(json.dumps(R,indent=2));print(R)
