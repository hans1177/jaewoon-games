from PIL import Image,ImageFilter
import numpy as np,json
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from pathlib import Path
p=Path(__file__).parent
im=Image.open(p.parent/'bones.png').convert('RGB')
boxes={'iron':(261,278,292,313),'bone':(260,124,267,134),'teal':(297,455,322,511),'leather':(250,400,273,418),'rim':(190,246,197,253),'blade':(380,919,458,936)}
pal={}
for k,box in boxes.items():
 a=np.array(im.crop(box)).astype(float); med=np.median(a.reshape(-1,3),0); pal[k]={'source_crop':box,'srgb_median':med.tolist(),'linear':[float(v/12.92 if v<=.04045 else ((v+.055)/1.055)**2.4) for v in med/255]}
 if k in ['iron','teal','leather','blade']:
  # source-only subtle wear: remove baked directional shading from the crop, keep
  # low-amplitude texture detail centered on measured material color.
  crop=im.crop(box).resize((128,128),Image.Resampling.BICUBIC);raw=np.asarray(crop).astype(float)
  blur=np.asarray(crop.filter(ImageFilter.GaussianBlur(4))).astype(float)
  detail=np.clip((raw-blur).mean(2),-12,12);detail*=.45
  tile=np.clip(med[None,None,:]+detail[:,:,None],0,255).astype('uint8')
  Image.fromarray(tile).save(p/(k+'_detail.png'))
(p/'materials.json').write_text(json.dumps(pal,indent=2))
# Exact connected anatomical components from the verified official CC0 original.
d=json.load(open(p.parent/'source_profile/anatomy_exact_base.json'))['skull']
v=np.array(d['verts']);v=(v-v.min(0))/(v.max(0)-v.min(0))*[.4,.318,.398]+[-.2,-.188,1.987]
edges=[]
for f in d['faces']:
 for i,a in enumerate(f):
  b=f[(i+1)%len(f)];edges.extend([(a,b),(b,a)])
a,b=np.array(edges).T;n,labels=connected_components(coo_matrix((np.ones(len(edges)),(a,b)),shape=(len(v),len(v))).tocsr())
assert n==32
w=v.copy();x,y,z=v.T
# Source landmark placements in front view pixel coordinates, measured at image x302/height817, 317px/m:
# cheek extrema (250,132)/(355,132), angular brows (259,96)->(294,110), (310,110)->(347,96);
# visible mouth (274,142)..(333,176), jaw silhouette broad (263,160)..(343,187).
def ga(a,c,r):return np.exp(-((a-c)/r)**2)
mask=labels==0
front=np.clip((-y-.045)/.115,0,1)
cheek=ga(z,2.164,.052)*ga(abs(x),.122,.085)*front
# broaden and advance the zygomatic arch at source-defined cheek row
w[mask,0]=x[mask]*(1+.22*cheek[mask]);w[mask,1]=y[mask]-.022*cheek[mask]
# true cranial topology, localized orbital brow displacement (inner slope down, outer up)
brow=ga(z,2.235,.028)*ga(abs(x),.087,.065)*front
slope=np.clip((abs(x)-.086)/.055,-1,1)
w[mask,2]+=brow[mask]*(.022*slope[mask]-.008)
w[mask,1]-=.025*brow[mask]
# enlarge upper alveolar region along source mouth width while preserving anatomical roots
mouth=ga(z,2.091,.043)*front
w[mask,0]*=1+.34*mouth[mask]
w[mask,1]-=.012*mouth[mask]
# real mandible broadened specifically toward chin and front teeth, rear jaw articulation stays intact.
mask=labels==1
front_j=np.clip((-y-.038)/.125,0,1)
jaw=ga(z,2.052,.074)*front_j
w[mask,0]*=1+.39*jaw[mask]
w[mask,1]-=.020*jaw[mask]
w[mask,2]-=.009*ga(z[mask],2.015,.028)*front_j[mask]
# Each individual actual tooth mesh remains intact. Source blocky visible crowns are enlarged locally;
# rear molars remain near anatomical geometry. No primitive substitute or opaque source projection.
teeth=[]
for i in range(2,n):
 q=v[labels==i]
 if len(q)<4:continue
 c=q.mean(0);local=q-c
 frontal=float(np.clip((-c[1]-.11)/.060,0,1))
 maxabs=np.maximum(np.max(abs(local),0),1e-8)
 u=local/maxabs
 shaped=np.sign(u)*np.abs(u)**(1-.20*frontal)*maxabs
 target=c.copy();target[0]*=(1+.58*frontal);target[1]-=.012*frontal;target[2]+=(.012 if i<17 else -.004)*frontal
 w[labels==i]=target+shaped*[1+.42*frontal,1+.15*frontal,1+.24*frontal]
 teeth.append({'component':i,'vertices':len(q),'front_influence':frontal})
json.dump({'verts':w.tolist(),'faces':d['faces'],'source_connected_components':n,'component_labels':labels.tolist(),'teeth':teeth,'source_landmarks':{'cheek':[[250,132],[355,132]],'brow':[[259,96],[294,110],[310,110],[347,96]],'mouth':[[274,142],[333,176]],'jaw':[[263,160],[343,187]]}},open(p/'skull_feature_warp.json','w'))
print('SOURCE_SCULPT',n,'components',len(teeth),'tooth meshes',len(v),'vertices')
