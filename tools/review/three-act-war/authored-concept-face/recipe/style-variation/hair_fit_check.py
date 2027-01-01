import json
from pathlib import Path
from mathutils import Vector
from mathutils.bvhtree import BVHTree
P=Path(__file__).parent;d=json.loads((P.parent/'fitted_jaw_only.json').read_text());h=json.loads((P/'hair_geometry.json').read_text())['Hair_SimpleParted']
def tree(x):return BVHTree.FromPolygons([Vector(q) for q in x['vertices']],x['triangles'],all_triangles=True)
A=tree(h);out={}
for n in ['SuperHero_Male','Eyes','Eyebrows']:
 x=d[n];hits=A.overlap(tree(x));xs=[h['vertices'][k] for i,j in hits for k in h['triangles'][i]];out[n]={'pairs':len(hits),'hair_faces':len(set(i for i,j in hits)),'bounds':None if not xs else [[min(q[k] for q in xs) for k in range(3)],[max(q[k] for q in xs) for k in range(3)]]};print(n,out[n])
(P/'hair_fit_receipt.json').write_text(json.dumps({'status':'STATIC_REVIEW_ONLY','source_attachment':out,'limits':'Hair scalp seating can have intersections; eyes/brows separate. Raster and scalp coverage pending.'},indent=2)+'\n')
