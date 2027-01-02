"""Reusable tri-view source atlas projection by named, measured semantic regions.

No image generation. Exact approved front/profile/rear source pixels are packed once.
Projection maps local region bounds to provided measured source boxes. Caller supplies
character-family region boxes; this skeleton's landmarks are not a universal detector.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
# source atlas view boxes: full orthographic views from unchanged bones.png
VIEW_BOX={'front':(12,2,580,826),'side':(595,2,935,826),'rear':(960,2,1536,826)}
# Each row supplies front left/right, side, rear left/right absolute artwork coordinates.
REGION_BOX={
 'helmet':((216,6,384,95),(216,6,384,95),(688,8,873,115),(1145,5,1317,142),(1145,5,1317,142)),
 'brim':((219,57,381,110),(219,57,381,110),(683,57,875,161),(1150,116,1316,163),(1150,116,1316,163)),
 'crest':((286,4,316,91),(286,4,316,91),(694,7,871,65),(1212,7,1241,111),(1212,7,1241,111)),
 'cheek':((218,100,253,180),(351,100,386,181),(770,93,820,185),(1149,105,1190,163),(1271,105,1317,164)),
 'chest':((215,249,399,385),(215,249,399,385),(809,256,849,335),(1153,251,1310,355),(1153,251,1310,355)),
 'scarf':((236,197,370,276),(236,197,370,276),(674,215,846,281),(1174,201,1310,276),(1174,201,1310,276)),
 'belt':((232,376,379,428),(232,376,379,428),(728,371,852,446),(1155,379,1311,440),(1155,379,1311,440)),
 'buckle':((279,404,350,465),(279,404,350,465),(827,399,852,439),(1208,397,1250,429),(1208,397,1250,429)),
 'shoulder':((125,178,247,306),(364,176,478,306),(668,179,844,308),(1057,175,1177,308),(1290,175,1412,308)),
 'bracer':((60,344,160,483),(439,344,551,483),(691,348,806,470),(983,350,1089,480),(1387,348,1499,477)),
 'tasset':((176,411,260,571),(350,410,430,574),(800,443,839,540),(1115,412,1202,580),(1290,413,1361,580)),
 'cloth':((267,449,356,678),(267,449,356,678),(653,490,715,620),(1175,429,1297,673),(1175,429,1297,673)),
 'knee':((176,596,268,668),(345,596,433,668),(703,597,833,675),(1104,599,1194,658),(1275,599,1355,658)),
 'shin':((188,652,255,733),(356,652,425,733),(705,652,810,734),(1119,651,1189,726),(1291,651,1355,726)),
 'ankle':((162,711,258,771),(347,711,444,771),(695,708,807,766),(1105,710,1190,767),(1283,709,1369,768)),
 'boot':((150,750,253,817),(353,750,475,817),(696,745,871,817),(1073,751,1177,817),(1290,751,1411,817)),
}
def remove_backdrop(view):
 # Background is neutral warm-gray, slowly varying by scanline. Only pixels sufficiently
 # near row-edge background are replaced with nearest original subject pixels.
 a=np.asarray(view.convert('RGB')).astype(float);h,w=a.shape[:2]
 bg=np.median(np.concatenate([a[:,:5,:],a[:,-5:,:]],axis=1),axis=1)
 d=np.linalg.norm(a-bg[:,None,:],axis=2);valid=d>19
 if not np.any(valid):return view
 _,ix=distance_transform_edt(~valid,return_indices=True)
 out=np.asarray(view.convert('RGB')).copy();out[~valid]=out[ix[0][~valid],ix[1][~valid]]
 return Image.fromarray(out)
class SurfaceProjector:
 def __init__(self,atlas,boxes=REGION_BOX):
  self.atlas=atlas;self.boxes=boxes;self.counts={};self.crop_stats={}
  self.pack_regions()
 def pack_regions(self):
  # Full reference views remain available in atlas; per-region projection avoids occluded
  # limbs painted over shared armor locations. Pixels are copied from exact original only.
  for i,(region,boxes) in enumerate(self.boxes.items()):
   for k,box in enumerate(boxes):
    x0,y0,x1,y1=box;v=np.asarray(self.atlas.art[y0:y1,x0:x1],dtype=np.uint8).copy();a=v.astype(float)
    view='front' if k<2 else 'side' if k==2 else 'rear';q=VIEW_BOX[view]
    full=self.atlas.art[y0:y1,q[0]:q[2]].astype(float)
    bg=np.median(np.concatenate([full[:,:5],full[:,-5:]],axis=1),axis=1)
    d=np.linalg.norm(a-bg[:,None,:],axis=2);r,g,b=a.transpose(2,0,1)
    skin=(r>125)&(g>94)&((r-b)>32)&((r-g)>9)&((g-b)>12)
    teal=(g>r+5)&(b>r+3)
    if region in ('cloth','scarf'):
     valid=(d>18)&(teal|((r<70)&(g<88)&(b<90)))&~skin
    elif region=='belt':
     valid=(d>18)&~skin&~teal
    else:
     valid=(d>18)&~skin&~teal
    if valid.sum()<max(12,valid.size*.025):
     valid=(d>18)&~skin
    if not np.any(valid):raise ValueError('No usable approved source pixels in '+region+str(k))
    _,ix=distance_transform_edt(~valid,return_indices=True);v[~valid]=v[ix[0][~valid],ix[1][~valid]]
    n=i*5+k;X=1040+(n%11)*90;Y=1320+(n//11)*90
    if Y+84>2048:raise ValueError('source patch atlas overflow')
    key='semantic_'+region+'_'+str(k);self.atlas.img.paste(Image.fromarray(v).resize((84,84),Image.Resampling.LANCZOS),(X,Y));self.atlas.patches[key]=(X,Y,84,84)
    self.crop_stats[key]={'source_box':list(box),'original_pixel_count':int(valid.size),'excluded_or_occluded':int((~valid).sum()),'replacement':'nearest valid original pixel'}

 def uv(self,region,p,lo,hi,view,side):
  key=0 if view=='front' and side<0 else 1 if view=='front' else 2 if view=='side' else 3 if side<0 else 4
  x0,y0,x1,y1=self.boxes[region][key]
  # rear artwork is opposite-facing; its image x axis is reversed relative to front.
  ax=2 if view=='side' else 0
  u=float(np.clip((p[ax]-lo[ax])/max(hi[ax]-lo[ax],1e-7),0,1));v=float(np.clip((hi[1]-p[1])/max(hi[1]-lo[1],1e-7),0,1))
  if view=='rear':u=1-u
  # A tiny inset avoids atlas sampling across neighboring view crop boundaries.
  xx=x0+(x1-x0)*(.018+.964*u);yy=y0+(y1-y0)*(.018+.964*v)
  return self.atlas.uv('semantic_'+region+'_'+str(key),.018+.964*u,.018+.964*v)
 def apply(self,m,start,region):
  if region not in self.boxes:raise KeyError(region)
  end=len(m.f);faces=m.f[start:end]
  if not faces:return
  ids=np.unique(np.asarray(faces).ravel());p=np.asarray([m.p[i] for i in ids]);lo=p.min(0);hi=p.max(0);side=1 if p[:,0].mean()>=0 else -1
  cache={}
  for k,tri in enumerate(faces,start):
   n=np.asarray([m.n[i] for i in tri]).mean(0)
   view='side' if abs(n[0])>abs(n[2])*1.12 else ('front' if n[2]>=0 else 'rear')
   out=[]
   for i in tri:
    ck=(i,view)
    if ck not in cache:
     cache[ck]=m.vert(m.p[i],m.n[i],(m.j[i],m.w[i]),uv=self.uv(region,m.p[i],lo,hi,view,side))
    out.append(cache[ck])
   m.f[k]=tuple(out);self.counts.setdefault(region,{'front':0,'side':0,'rear':0})[view]+=1

