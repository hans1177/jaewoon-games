# SPDX-License-Identifier: GPL-2.0-or-later
import json,pathlib
from mathutils.bvhtree import BVHTree
P=pathlib.Path(__file__).parent;R={}
for name in ['fit','fit_v4']:
 D=json.loads((P/(name+'.json')).read_text());R[name]={}
 for s,d in D.items():
  V=d['local_vertices'];F=[(f[0],f[k],f[k+1]) for f in d['faces'] for k in range(1,len(f)-1)];T=BVHTree.FromPolygons(V,F,all_triangles=True);pairs=[(a,b) for a,b in T.overlap(T) if a<b and not(set(F[a])&set(F[b]))];R[name][s]={'nonadjacent_overlap_pairs':len(pairs),'faces':len({x for p in pairs for x in p}),'pairs':pairs}
for s in 'LR':
 a=set(tuple(p) for p in R['fit'][s]['pairs']);b=set(tuple(p) for p in R['fit_v4'][s]['pairs']);R[s]={'new_pairs':len(b-a),'removed_pairs':len(a-b)}
(P/'web_bvh_receipt.json').write_text(json.dumps(R,indent=2));print({k:{s:{z:v for z,v in d.items() if z!='pairs'} for s,d in R[k].items()} for k in ['fit','fit_v4']},R['L'],R['R'])
