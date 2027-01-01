import json
from pathlib import Path
from collections import Counter,defaultdict
from mathutils import Vector
from mathutils.bvhtree import BVHTree
p=Path(__file__).parent;rib=json.load(open(p/'ribcage_subset.json'));B=BVHTree.FromPolygons([Vector(v) for v in rib['vertices']],rib['triangles'],all_triangles=True)
out={'source_sha256':rib['source_sha256'],'basis':'actual archived neutral material7 rigid pelvis/spine/chest/neck triangles', 'ribcage_vertices':len(rib['vertices']),'ribcage_triangles':len(rib['triangles']),'results':{}}
for lod in ['pc','mobile']:
 g=json.load(open(p/'chest-v1-proof'/(lod+'.geometry.json')));A=BVHTree.FromPolygons([Vector(v) for v in g['vertices']],g['triangles'],all_triangles=True)
 labels=[]
 for part in g['parts']:labels.extend([part['name']]*part['triangles'])
 hits=A.overlap(B);pairs=Counter();uniq=defaultdict(set)
 for i,j in hits:pairs[labels[i]]+=1;uniq[labels[i]].add(i)
 out['results'][lod]={'pairs':len(hits),'unique_part_faces':len({i for i,j in hits}),'per_part_pairs':dict(pairs),'per_part_unique_faces':{k:len(v) for k,v in uniq.items()}}
out['limitations']='Neutral rigid geometry check only; no rigged pose/body integration approval. Adjacent parts or other materials not checked, and source side depth ambiguous.'
print('ACTUAL_NEUTRAL_FIT',json.dumps(out,indent=2));(p/'chest-v1-proof'/'neutral-fit.json').write_text(json.dumps(out,indent=2)+'\n')
