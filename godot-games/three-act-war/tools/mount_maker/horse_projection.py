"""Deterministic semantic source projection for the approved horse sheets.
Manual anatomical region annotations in source pixels; nearest valid source
pixels fill backdrop and occluded holes. Exact original art only.
"""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
# Front, side, rear; front/rear split according to hemisphere for limbs.
# Coordinates are exact approved orthographic PNG annotations.
BOX={
 'mane':[(92,110,224,366),(764,100,1095,331),(1318,111,1447,324)],
 'tail':[(65,341,250,558),(323,344,455,774),(1338,350,1439,803)],
 'skull':[(96,127,223,322),(1056,137,1205,296),(1334,126,1431,277)],
 'jaw':[(105,193,215,325),(1062,191,1200,300),(1337,192,1438,293)],
 'neck_bone':[(108,300,213,408),(920,176,1079,405),(1331,224,1432,382)],
 'ribs':[(50,339,274,544),(578,341,883,546),(1266,329,1486,546)],
 'pelvis':[(57,361,270,493),(451,303,607,455),(1280,329,1471,466)],
 'shoulder':[(75,332,244,466),(826,320,970,453),(1290,365,1475,498)],
 'upper_leg':[(76,436,245,670),(441,421,541,662),(1289,447,1473,670)],
 'lower_leg':[(85,672,237,813),(858,685,909,815),(1298,680,1470,819)],
 'joint':[(87,653,244,699),(850,650,908,703),(1287,649,1475,705)],
 'hoof':[(71,845,244,887),(862,845,947,887),(1284,847,1477,888)],
}
VIEW=[(16,291),(305,1225),(1238,1514)]
BONE={'skull','jaw','neck_bone','ribs','pelvis','shoulder','upper_leg','lower_leg'}
class HorseProjector:
 def __init__(self,atlas):
  self.a=atlas;self.tiles={};self.counts={};self.stats={}
  # lower strip is unused by full source panels (end y=1870), 64px cells
  for n,(region,boxes) in enumerate(BOX.items()):
   for view,box in enumerate(boxes):
    x0,y0,x1,y1=box;src=atlas.source;v=src[y0:y1,x0:x1].copy();a=v.astype(float)
    l,r=VIEW[view];full=src[y0:y1,l:r].astype(float)
    bg=np.median(np.concatenate((full[:,:6],full[:,-6:]),axis=1),axis=1)
    rgb=a.transpose(2,0,1);R,G,B=rgb;dist=np.linalg.norm(a-bg[:,None,:],axis=2)
    valid=dist>15
    if region in BONE and atlas.role=='knight':
     valid&=(R>B+4)&(R>95)&(G>82)
    if region=='hoof':valid&=(a.mean(2)<125)&(R>=B-2)
    if region in ('mane','tail'):valid&=(R>B+4)&(a.mean(2)>122)
    if region=='joint':valid&=(a.mean(2)<160)
    if valid.sum()<max(12,.015*valid.size):valid=dist>15
    if not valid.any():raise ValueError('empty semantic source '+region)
    inds=distance_transform_edt(~valid,return_distances=False,return_indices=True);v=v[inds[0],inds[1]]
    m=n*3+view;X=(m%31)*64+4;Y=1876+(m//31)*64
    atlas.img.paste(Image.fromarray(v).resize((56,56),Image.Resampling.LANCZOS),(X,Y));self.tiles[region,view]=(X,Y)
    self.stats[region+'_'+str(view)]={'source_box':box,'pixels':int(valid.size),'excluded':int((~valid).sum())}
 def uv(self,region,p,lo,hi,view):
  X,Y=self.tiles[region,view];axis=2 if view==1 else 0
  u=np.clip((p[axis]-lo[axis])/max(hi[axis]-lo[axis],1e-7),0,1);v=np.clip((hi[1]-p[1])/max(hi[1]-lo[1],1e-7),0,1)
  if view==2:u=1-u
  return ((X+3+50*u)/2048,(Y+3+50*v)/2048)
 def apply(self,m,start,region):
  faces=m.f[start:];ids=np.unique(np.asarray(faces).ravel());P=np.array([m.p[i] for i in ids]);lo=P.min(0);hi=P.max(0);cache={}
  for k,tri in enumerate(faces,start):
   n=np.array([m.n[i] for i in tri]).mean(0);view=1 if abs(n[0])>abs(n[2])*1.1 else 0 if n[2]>=0 else 2
   row=[]
   for i in tri:
    key=i,view
    if key not in cache:cache[key]=m.vert(m.p[i],m.n[i],self.uv(region,m.p[i],lo,hi,view),(m.j[i],m.w[i]))
    row.append(cache[key])
   m.f[k]=tuple(row);self.counts.setdefault(region,[0,0,0])[view]+=1
  return len(faces)
def source_profile(src):
 # Source front lower leg/hoof width via foreground masks in fixed limb strips.
 # Use two near rows per region to avoid choosing tiny isolated edge hairs.
 def width(y,x0,x1):
  a=src[y-3:y+4,x0:x1].astype(float);bg=np.median(src[y-3:y+4,25:38],axis=(0,1));valid=np.linalg.norm(a-bg,axis=2)>22
  return float(np.median(valid.sum(1)))
 w1=width(759,75,144);w2=width(869,75,145)
 return {'front_ankle_width_px':w1,'front_hoof_width_px':w2,'ankle_hoof_ratio':w1/max(w2,1)}
