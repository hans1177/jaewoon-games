import pathlib,json,collections,hashlib,argparse
import numpy as np
cli=argparse.ArgumentParser();cli.add_argument('--baseline-lineage',type=pathlib.Path,required=True);cli.add_argument('--base-obj',type=pathlib.Path,required=True);cli.add_argument('--targets',type=pathlib.Path,required=True);cli.add_argument('--out',type=pathlib.Path,required=True);args=cli.parse_args()
assert hashlib.sha256(pathlib.Path('source-head.json').read_bytes()).hexdigest()=='e2f83dcf0760890842497789271068cee59c4206f826560dcac747f0535a67fc'
assert hashlib.sha256(pathlib.Path('protected-lineage.json').read_bytes()).hexdigest()=='22d964709d0ddcc7f6ffa7487f408e08a65acf2131e5e69dd1613d7630b84b89'
assert hashlib.sha256(args.baseline_lineage.read_bytes()).hexdigest()=='530f79acab8ae65b0b19895adc2099e231307ceb1a46e32a7d215765076b4583'
D=json.load(open('source-head.json'));P=json.load(open('protected-lineage.json'));B=json.loads(args.baseline_lineage.read_text())
SRC=args.base_obj;assert hashlib.sha256(SRC.read_bytes()).hexdigest()=="8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
raw=np.array([list(map(float,l.split()[1:4])) for l in SRC.read_text().splitlines() if l.startswith('v ')])
source_ids=np.asarray(D['source_ids']);srcmap={int(v):i for i,v in enumerate(source_ids)};raw=raw[source_ids];fit=np.asarray(D['vertices'],dtype=np.float32);protected=P['protected_source_local_ids'];p=np.asarray(P['vertices'],dtype=np.float32)
# Verify per-vertex source identity and original geometry exactly, not nearest neighbor.
lineage=P['lineage'];source_exact={}
for i,g in enumerate(lineage):
 if len(g)==1 and g[0][1]==1.0:
  source_exact[srcmap[g[0][0]]]=i
assert all(i in source_exact and np.array_equal(p[source_exact[i]],fit[i]) for i in protected)
T=np.array(P['full_source_triangles']);pf=np.array(P['triangles']);bf=np.array(B['triangles'])
protected_set=set(protected)
def canon(t):
 a,b,c=map(int,t);return min((a,b,c),(b,c,a),(c,a,b))
orig_protected=[canon([source_exact[i] for i in t]) for t in T if all(int(i) in protected_set for i in t)]
ct=collections.Counter(map(canon,pf));assert all(ct[k]>=v for k,v in collections.Counter(orig_protected).items())
weights=np.array([sum(x[1] for x in g) for g in lineage]);assert np.max(abs(weights-1))<1e-6
residuals={}
for key in ['source_position']+list(D['deltas']):
 v=np.asarray(D['vertices'] if key=='source_position' else D['deltas'][key]);a=np.asarray(P['attrs'][key]);weighted=np.array([sum(v[srcmap[i]]*w for i,w in g) for g in lineage]);err=float(np.linalg.norm(a-weighted,axis=1).max());residuals[key]=err;assert err<(3e-7 if key=='source_position' else 5e-9)
names=list(D['deltas']);delta_raw={}
for key in names:
 f=args.targets/(key+'.target');assert hashlib.sha256(f.read_bytes()).hexdigest()==D['target_stats'][key]['sha256']
 a=np.zeros_like(raw)
 for l in f.read_text().splitlines():
  s=l.split()
  if not s or s[0].startswith('#'):continue
  i=int(s[0])
  if i in srcmap:a[srcmap[i]]=list(map(float,s[1:4]))
 delta_raw[key]=a
def measure(v,f,d):
 v=np.asarray(v,dtype=float);d=np.asarray(d,dtype=float);a=v[f];n=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);base=np.linalg.norm(n,axis=1)
 assert np.all(base>1e-12)
 def metrics(w):
  a=(v+d*w)[f];q=np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0]);l=np.linalg.norm(q,axis=1);co=np.sum(q*n,axis=1)/np.maximum(l*base,1e-30);ar=l/base
  return {'area_min':float(ar.min()),'area_max':float(ar.max()),'normal_cos_min':float(co.min()),'orientation_reversals':int(sum(co<=0)),'violating_faces':int(sum((ar<.2)|(ar>5)|(co<.2)))}
 rows=[metrics(w) for w in np.linspace(0,1,101)];first=next((i for i,r in enumerate(rows) if r['violating_faces']),None)
 return {'full_weight':rows[-1],'safe_contiguous_weight_sample':1. if first is None else (first-1)/100,'full_range_pass':first is None,'range_samples':101,'worst_range_area_min':min(a['area_min'] for a in rows),'worst_range_area_max':max(a['area_max'] for a in rows),'worst_range_normal_cos':min(a['normal_cos_min'] for a in rows)}
stats={}
for key in names:
 stats[key]={'original_raw_same_triangles':measure(raw,T,delta_raw[key]),'fitted_full':measure(fit,T,D['deltas'][key]),'ordinary_v10_decimated':measure(B['vertices'],bf,B['attrs'][key]),'feature_protected_decimated':measure(p,pf,P['attrs'][key])}
r={'status':'HOLD_TECHNICAL_ONLY','source_base_sha256':hashlib.sha256(SRC.read_bytes()).hexdigest(),'original_source_triangles':len(T),'ordinary_v10_head_triangles':len(bf),'protected_head_triangles':len(pf),'protected_head_vertices':len(p),'target_support_ids':len(P['target_support_ids']),'protected_source_vertices_exact':len(protected),'fully_protected_triangles_exact':len(orig_protected),'protected_boundary_count':len(P['original_boundary_ids']),'lineage_direct_attribute_residual_m':residuals,'max_lineage_weight_sum_error':float(abs(weights-1).max()),'thresholds':{'min_area_ratio':.2,'max_area_ratio':5,'min_rest_normal_cos':.2},'targets':stats,'scope':'same original source, no new texture or geometry artwork, sampled conservative orientation/area checks only; not full collision or visual proof','visual_approval':False,'game_registration':False}
args.out.write_text(json.dumps(r,indent=2))
print('EXACT protected vertices',len(protected),'triangles',len(orig_protected),'total',len(pf))
for k,v in stats.items():print(k,[(z,round(x['safe_contiguous_weight_sample'],2),x['full_weight']['orientation_reversals'],x['full_weight']['violating_faces']) for z,x in v.items()])
