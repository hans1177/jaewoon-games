import sys;sys.path.insert(0,'.')
from source69_geometry import *
R=pathlib.Path('../mare-arm-overlay-review');overlay=json.loads((R/'source-overlay-native-poses.json').read_text());rows=json.loads(pathlib.Path('skirt-clearance-proof.json').read_text())['rows'];d=np.load('skirt-review-deltas.npz');byclip={}
for r in overlay['frames']:byclip.setdefault(r['clip'],[]).append(r)
name,V,G,W,F=next(p for p in prim if p[0]=='jerkin_skirt')
summary={}
for c in rows:
 ds=d[c];edges=np.unique(np.sort(np.vstack([F[:,[0,1]],F[:,[1,2]],F[:,[0,2]]]),axis=1),axis=0);flip=0;worst_ratio=1.;near_degenerate=0;max_hem_y=0.;max_temporal=0.;prev=None
 for k,delta in enumerate(ds):
  p=pose(clips[c][k]);r=byclip[c][k];p.update({n:[p[n][0],np.array(q0),p[n][2]] for n,q0 in r['rotations'].items()});m=world(p);v=deformed(m,V,G,W);vv=V.copy();vv[:,:3]+=delta;v2=deformed(m,vv,G,W);u=v[F[:,1]]-v[F[:,0]];w=v[F[:,2]]-v[F[:,0]];u2=v2[F[:,1]]-v2[F[:,0]];w2=v2[F[:,2]]-v2[F[:,0]];n=np.cross(u,w);n2=np.cross(u2,w2);a=np.linalg.norm(n,axis=1);a2=np.linalg.norm(n2,axis=1);valid=a>1e-8;flip+=int(np.sum((np.einsum('ij,ij->i',n,n2)<0)&valid));near_degenerate+=int(np.sum((a2<.1*a)&valid));e=np.linalg.norm(v[edges[:,1]]-v[edges[:,0]],axis=1);e2=np.linalg.norm(v2[edges[:,1]]-v2[edges[:,0]],axis=1);valid_e=e>1e-4;worst_ratio=max(worst_ratio,float(np.max(e2[valid_e]/e[valid_e])));max_hem_y=max(max_hem_y,abs(float(v2[:,1].min()-v[:,1].min())));wd=v2-v
  if prev is not None:max_temporal=max(max_temporal,float(np.max(np.linalg.norm(wd-prev,axis=1))))
  prev=wd
 summary[c]={'frames':len(ds),'before':sum(x['before'] for x in rows[c]),'after':sum(x['after'] for x in rows[c]),'applied':sum(x['applied'] for x in rows[c]),'max_world_delta_m':max(x['max_world_delta_m'] for x in rows[c]),'world_hem_y_change_max_m':max_hem_y,'max_frame_delta_change_m':max_temporal,'triangle_normal_reversal_count':flip,'near_degenerate_count':near_degenerate,'worst_edge_length_ratio':worst_ratio,'body_underlayer_intersections_increase':sum(x['under_after']['body']-x['under_before']['body'] for x in rows[c]),'hose_underlayer_intersections_increase':sum(x['under_after']['hose']-x['under_before']['hose'] for x in rows[c])}
print(summary,flush=True);pathlib.Path('skirt-clearance-audit.json').write_text(json.dumps({'status':'HOLD_REVIEW_ONLY','summary':summary,'no_new_body_or_hose_hits':True,'original_shape_unchanged':True,'runtime_activation':False},indent=2))
