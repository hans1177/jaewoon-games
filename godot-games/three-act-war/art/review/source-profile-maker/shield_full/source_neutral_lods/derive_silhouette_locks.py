import json,hashlib,pathlib,math
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_erosion
sha=lambda b:hashlib.sha256(b).hexdigest()
src=pathlib.Path('source-head.json');prev=pathlib.Path('protected-lineage.json')
assert sha(src.read_bytes())=='e2f83dcf0760890842497789271068cee59c4206f826560dcac747f0535a67fc'
assert sha(prev.read_bytes())=='22d964709d0ddcc7f6ffa7487f408e08a65acf2131e5e69dd1613d7630b84b89'
D=json.loads(src.read_text());P=json.loads(prev.read_text());V=np.array(D['vertices'],float);F=np.array(P['full_source_triangles'])
# Projection in source pixel units; fixed raster bounds symmetric azimuth, 3x source pixels.
SCALE=999.;SIZE=768;angles=list(range(0,360,45))
def project(V,deg):
 a=math.radians(deg);return np.column_stack([(V[:,0]*math.cos(a)+V[:,1]*math.sin(a))*SCALE+SIZE/2,(1.66-V[:,2])*SCALE+SIZE/2])
def mask(points,F):
 im=Image.new('1',(SIZE,SIZE));dr=ImageDraw.Draw(im)
 for t in F:dr.polygon([tuple(p) for p in points[t]],fill=1)
 return np.asarray(im,dtype=bool)
def contour_vertices(points,F,m):
 bd=m & ~binary_erosion(m);locked=set()
 for t in F:
  tri=points[t];lo=np.maximum(np.floor(tri.min(0)).astype(int),0);hi=np.minimum(np.ceil(tri.max(0)).astype(int)+1,SIZE)
  if np.any(hi<=lo) or not bd[lo[1]:hi[1],lo[0]:hi[0]].any():continue
  im=Image.new('1',(hi[0]-lo[0],hi[1]-lo[1]));ImageDraw.Draw(im).polygon([tuple(p-lo) for p in tri],fill=1)
  if np.any(np.asarray(im,dtype=bool)&bd[lo[1]:hi[1],lo[0]:hi[0]]):locked.update(map(int,t))
 return locked
sil=set();detail={}
for a in angles:
 pts=project(V,a);m=mask(pts,F);assert m.any() and not m[[0,-1],:].any() and not m[:,[0,-1]].any()
 q=contour_vertices(pts,F,m);sil.update(q);detail[str(a)]={'source_contour_vertices':len(q),'source_mask_pixels':int(m.sum())}
# Explicit crown/hair region from original source portrait y<=48. Retain all source
# verts in this zone, plus one ring around silhouette; preserve previous face support.
crown=set(np.flatnonzero(610-V[:,2]*333<=48).tolist());adj=[set() for _ in V]
for t in F:
 for a,b in zip(t,np.roll(t,-1)):adj[a].add(b);adj[b].add(a)
silring=set(sil)
for i in sil:silring.update(adj[i])
old=set(P['protected_source_local_ids']);lock=old|silring|crown;allowed=len(V)-len(lock)
# Far is bounded by a deliberate nonfeature retention floor, not an arbitrary global .4
# that collapsed all remaining hair. Ratio is estimated from vertex budget; verify actual output.
ratio=max(.55,(len(lock)+.36*allowed)/len(V))
r={'source_head_sha256':sha(src.read_bytes()),'source_feature_lineage_sha256':sha(prev.read_bytes()),'source_vertices':len(V),'source_triangles':len(F),'prior_expression_feature_locks':len(old),'silhouette_vertices':len(sil),'silhouette_plus_ring_vertices':len(silring),'crown_source_vertices':len(crown),'combined_locked_vertices':len(lock),'allowed_vertices':allowed,'far_target_ratio':ratio,'nonfeature_retention_floor':.30,'locked_local_indices':sorted(map(int,lock)),'silhouette_local_indices':sorted(map(int,sil)),'crown_local_indices':sorted(map(int,crown)),'views':detail,'projection_scale':SCALE,'projection_size':SIZE}
pathlib.Path('silhouette-locks.json').write_text(json.dumps(r,indent=2));print({k:v for k,v in r.items() if not k.endswith('indices') and k!='views'})

