import sys;sys.path.insert(0,'.')
from source69_geometry import *
R=pathlib.Path('../mare-arm-overlay-review');overlay=json.loads((R/'source-overlay-native-poses.json').read_text());before=json.loads(pathlib.Path('skirt-clearance-proof.json').read_text())['rows'];old=np.load('skirt-review-deltas.npz');byclip={}
for r in overlay['frames']:byclip.setdefault(r['clip'],[]).append(r)
name,V,G,W,F=next(p for p in prim if p[0]=='jerkin_skirt');anchor=np.clip((.995-V[:,1])/.09,0,1);others={n:(v,g,w,f) for n,v,g,w,f in prim if n in ['body','hose']};kernel=np.array([1,2,3,4,5,4,3,2,1],float);kernel/=kernel.sum();limit=.0035;summary={};allrows={};out={}
def p_at(c,k):
 p=pose(clips[c][k]);r=byclip[c][k]
 for n,v in r['rotations'].items():p[n][1]=np.array(v)
 return p
def capstep(a,b):
 delta=b-a;norm=np.linalg.norm(delta,axis=1);factor=np.minimum(1.,limit/np.maximum(norm,1e-12));return a+delta*factor[:,None]
def candidate(d):
 # Only smooth the already computed allowed skirt deltas; no new spatial collision search.
 zero=np.zeros_like(d[0]);pad=np.concatenate([np.repeat(zero[None],4,0),d,np.repeat(zero[None],4,0)]);s=np.array([sum(kernel[i]*pad[k+i] for i in range(9)) for k in range(len(d))]);a=np.empty_like(s);b=np.empty_like(s);prev=zero
 for k in range(len(s)):a[k]=capstep(prev,s[k]);prev=a[k]
 prev=zero
 for k in range(len(s)-1,-1,-1):b[k]=capstep(prev,s[k]);prev=b[k]
 # Convex average preserves the local-space speed bound for both passes.
 v=(a+b)*.5;v[:,anchor==0,:]=0;return v
for c in before:
 d=candidate(old[c]);out[c]=d;rows=[];prev=np.zeros((len(V),3));violations=[]
 for k,delta in enumerate(d):
  p=p_at(c,k);m=world(p);T=m['lowerarm_l']@mount;st=[bvh((T@v.T).T[:,:3],f) for v,f in shield];v=deformed(m,V,G,W);V2=V.copy();V2[:,:3]+=delta;v2=deformed(m,V2,G,W);t=bvh(v,F);t2=bvh(v2,F);base=sum(len(t.overlap(s)) for s in st);after=sum(len(t2.overlap(s)) for s in st);assert base==before[c][k]['before'];ot={n:bvh(deformed(m,a,g,w),f) for n,(a,g,w,f) in others.items()};under={n:[len(t.overlap(x)),len(t2.overlap(x))] for n,x in ot.items()};wd=v2-v;speed=float(np.linalg.norm(wd-prev,axis=1).max());prev=wd;reason=[]
  if after>base:reason.append('shield_pairs_worse')
  if any(v[1]>v[0] for v in under.values()):reason.append('new_underlayer_overlap')
  if speed>.005:reason.append('world_change_gt_5mm')
  if reason:violations.append({'frame':k,'reasons':reason})
  rows.append({'frame':k,'before':base,'after':after,'under':under,'world_delta_change_m':speed,'max_world_delta_m':float(np.linalg.norm(wd,axis=1).max()),'reason':reason})
 end=float(np.max(np.linalg.norm(prev,axis=1)));summary[c]={'frames':len(rows),'before':sum(x['before'] for x in rows),'after':sum(x['after'] for x in rows),'max_frame_world_delta_m':max(x['world_delta_change_m'] for x in rows),'end_to_zero_m':end,'violations':len(violations),'violation_details':violations};allrows[c]=rows;print(c,summary[c],flush=True)
passed=all(v['violations']==0 and v['end_to_zero_m']<=.005 and v['after']<v['before'] for v in summary.values());pathlib.Path('temporal-limit-proof.json').write_text(json.dumps({'status':'HOLD_REVIEW_ONLY_PASS' if passed else 'HOLD_TEMPORAL_LIMIT_REJECTED','candidate_pass':passed,'local_speed_limit_m_per_frame':limit,'world_gate_m_per_frame':.005,'no_framewise_fallback':True,'summary':summary,'rows':allrows},indent=2));np.savez_compressed('temporal-limit-review-deltas.npz',**out);print('CANDIDATE_PASS',passed,flush=True)
