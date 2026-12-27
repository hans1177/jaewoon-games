from PIL import Image, ImageDraw
import numpy as np
from scipy.ndimage import label,find_objects,binary_fill_holes,binary_closing,distance_transform_edt
from pathlib import Path
im=Image.open('cloves.png')
a=np.asarray(im).astype(np.float32)
sat=(a.max(2)-a.min(2))/np.maximum(1,a.max(2))
# Reviewed by subject regions: sack/scoop overlap visually, nine loose clove buds.
# Each region separately tracked. No largest-component filtering of the whole image.
# Strong chromatic foreground seeds; retain small stem pixels within union.
seed=sat>=.30
lab,n=label(seed)
regions=[]
for i,sl in enumerate(find_objects(lab),1):
 if sl is None:continue
 size=int((lab[sl]==i).sum())
 if size>=1000:regions.append((size,i))
assert len(regions)==10,regions
main_id=max(regions)[1]
core=np.isin(lab,[i for _,i in regions])
# Interior holes represent real material shadows/texture inside visible silhouette.
core=binary_fill_holes(binary_closing(core,iterations=1))
# Narrow edge band only; avoid extending dark cast shadows beyond object silhouette.
distance=distance_transform_edt(~core)
alpha=np.where(core,1,np.clip((sat-.20)/.10,0,1)*np.clip(1-distance/3.0,0,1))
# Fine fibers on left rim: separate evidence bounds, no background-connected shadows.
y,x=np.indices(sat.shape)
fray=(x>=147)&(x<200)&(y>=363)&(y<475)&(sat>=.24)
alpha=np.maximum(alpha,np.where(fray,np.clip((sat-.15)/.25,0,1),0))
# Human-traced contact contours on 2x source inspection grids. Clip only the
# main sack/scoop region; preserve separate buds, even when near the sack.
main_core=binary_fill_holes(binary_closing(lab==main_id,iterations=1))
main_d=distance_transform_edt(~main_core)
main_zone=main_d<3
# Sack bottom excluding frayed left edge and hanging rope; rope preserved below.
sx=[138,150,160,170,180,190,210,230,250,270,280,290,300,310,320,330,350,370,390,410,430,450,470,490,510,530,550,570,590,610,630]
sy=[705,715,719,721,720,717,716,714,711,708,708,708,707,704,702,700,695,691,687,683,681,678,675,673,670,669,668,668,668,668,668]
sack_edge=np.interp(x,sx,sy)
sack_allowed=np.clip((sack_edge+0.7-y)/1.4+.5,0,1)
rope=(x>=287)&(x<=309)&(y<=727)&(sat>=.29)
sack_allowed=np.maximum(sack_allowed,rope.astype(float))
# Scoop entire profile left-to-right bottom curve; use only within the
# actual near-edge zone, so no stray foreground is added.
# At this side, source chroma discontinuity matches visible rim in the
# inspection grid. Sampled every 5 pixels, preserving entire wood face.
qx=list(range(560,886,5))
qy=[770,780,786,790,793,796,798,800,803,804,807,808,810,812,813,813,813,813,813,809,806,803,801,798,794,791,787,784,781,777,773,770,766,764,758,754,750,746,742,738,734,729,724,720,714,709,702,694,684,669,646,640,635,631,629,626,625,623,621,619,616,613,609,604,595,585]
scoop_edge=np.interp(x,qx,qy)
# At top-left, scoop boundary is diagonal; otherwise sack contour is used.
left_x=np.interp(y,[595,610,630,650,670,690,710,730,750,770,790,810],[755,700,660,610,589,574,565,559,556,560,573,610])
scoop_region=(x>=left_x-1)&(x>=550)&(y>=595)
scoop_allowed=np.where(scoop_region,np.clip((scoop_edge+.7-y)/1.4+.5,0,1),0)
main_allowed=np.maximum(np.where(x<=630,sack_allowed,0),scoop_allowed)
# Only cut contact areas, top/handle/unaffected regions stay intact.
contact=(y>=665)&(x>=138)&(x<=805)&main_zone
# Fade manual contour into the original chromatic edge at the handle, avoiding a hard notch.
blend=np.clip((810-x)/5,0,1)
alpha=np.where(contact,alpha*(1-blend+blend*main_allowed),alpha)
mask=Image.fromarray(np.rint(alpha*255).astype(np.uint8),'L')
mask.save('cloves.alpha.png')
rgba=im.convert('RGBA');rgba.putalpha(mask);rgba.save('cloves_prepared.png')
for name,col in [('dark',(40,53,65,255)),('light',(204,227,229,255))]:
 bg=Image.new('RGBA',im.size,col);bg.alpha_composite(rgba);bg.convert('RGB').save('composite_'+name+'.png')
print('regions',regions)
print('alpha',int((np.asarray(mask)>0).sum()),int((np.asarray(mask)==255).sum()))
