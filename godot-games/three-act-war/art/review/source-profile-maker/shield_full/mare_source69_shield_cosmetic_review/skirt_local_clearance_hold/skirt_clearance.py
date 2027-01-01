import sys;sys.path.insert(0,'.')
from source69_geometry import *
from collections import defaultdict
R=pathlib.Path('../mare-arm-overlay-review');overlay=json.loads((R/'source-overlay-native-poses.json').read_text());proof=json.loads((R/'source-overlay-verification.json').read_text());byclip={}
for r in overlay['frames']:byclip.setdefault(r['clip'],[]).append(r)
name,V,G,W,F=next(p for p in prim if p[0]=='jerkin_skirt');assert len(V)==1296;neighbors=[set() for _ in V]
for tri in F:
 for a,b in [(tri[0],tri[1]),(tri[1],tri[2]),(tri[2],tri[0])]:neighbors[a].add(b);neighbors[b].add(a)
# Weld source coincident duplicates for continuity across original UV seams, without changing topology.
groups=defaultdict(list)
for i,v in enumerate(V[:,:3]):groups[tuple(np.round(v,6))].append(i)
for ns in groups.values():
 if len(ns)>1:
  for i in ns:neighbors[i].update(set(ns)-{i})
# Original high waist remains locked, tapered through upper skirt. No Y trimming or vertex deletion.
anchor=np.clip((.995-V[:,1])/.09,0,1);anchor=anchor*anchor*(3-2*anchor);assert np.any(anchor==0)
others={n:(v,g,w,f) for n,v,g,w,f in prim if n in ['body','hose']};cap_m=.035

def p_at(clip,k):
 p=pose(clips[clip][k]);r=byclip[clip][k]
 for n,v in r['rotations'].items():p[n][1]=np.array(v)
 return p

def skin_mats(m):return np.array([m[nodes[i]['name']] for i in joints])@inv

def deform_info(p):
 m=world(p);T=m['lowerarm_l']@mount;sv=[((T@v.T).T[:,:3],f) for v,f in shield];st=[bvh(v,f) for v,f in sv];mats=skin_mats(m);vv=deformed(m,V,G,W);A=np.zeros((len(V),3,3))
 for k in range(4):A+=W[:,k,None,None]*mats[G[:,k],:3,:3]
 ot={n:bvh(deformed(m,v,g,w),f) for n,(v,g,w,f) in others.items()};return m,T,st,vv,A,ot

def contacts(v,st):
 t=bvh(v,F);pairs=[t.overlap(s) for s in st];ids={a for q in pairs for a,b in q};return sum(map(len,pairs)),ids,t

def target(p):
 m,T,st,v,A,ot=deform_info(p);pairs,faces,t=contacts(v,st);d=np.zeros((len(V),3));ids={int(i) for a in faces for i in F[a]}
 if not ids:return d,pairs
 # Local visual tuck behind exact shield plane; only actual contact faces activate.
 invT=np.linalg.inv(T);loc=(invT@np.column_stack([v,np.ones(len(v))]).T).T;weights=np.zeros(len(V))
 for i in ids:weights[i]=1.
 for step in [0.5,.25]:
  nxt=weights.copy()
  for i,ns in enumerate(neighbors):
   if ns:nxt[i]=max(nxt[i],max(weights[list(ns)])*step)
  weights=nxt
 # Signed projected local distance to a small back clearance; capped virtual displacement.
 amount=np.clip(loc[:,2]+.012,0,cap_m)*weights*anchor;world_delta=-amount[:,None]*T[:3,2]
 for i in np.flatnonzero(amount>0):
  try:d[i]=np.linalg.solve(A[i],world_delta[i])
  except np.linalg.LinAlgError:pass
 # Two mild source topology smoothing passes, keeping exact high waist fixed.
 for _ in range(2):
  z=d.copy()
  for i,ns in enumerate(neighbors):
   if ns and weights[i]>0:z[i]=(.75*d[i]+.25*np.mean(d[list(ns)],axis=0))*anchor[i]
  d=z
 for ns in groups.values():
  if len(ns)>1:d[ns]=d[ns].mean(0)
 d[anchor==0]=0;return d,pairs

allrows={};deltas={}
for clip in ['shield_guard','shield_2']:
 raw=[];counts=[]
 for k in range(len(clips[clip])):
  d,pairs=target(p_at(clip,k));raw.append(d);counts.append(pairs);assert pairs==proof[clip][k]['after']['jerkin_skirt'],(clip,k,pairs,proof[clip][k]['after']['jerkin_skirt'])
 raw=np.array(raw);d=np.array([(.25*raw[max(0,k-1)]+.5*raw[k]+.25*raw[min(len(raw)-1,k+1)]) for k in range(len(raw))]);rows=[];accepted=[]
 for k in range(len(d)):
  p=p_at(clip,k);m,T,st,v,A,ot=deform_info(p);base,faces,tree=contacts(v,st);base_under={n:len(tree.overlap(x)) for n,x in ot.items()};vd=v+np.einsum('ijk,ik->ij',A,d[k]);after,af,at=contacts(vd,st);under={n:len(at.overlap(x)) for n,x in ot.items()};disp=np.linalg.norm(vd-v,axis=1)
  # Fail closed per frame: never worsen skin/hose intersections, never accept a worse shield count.
  if after>base or any(under[n]>base_under[n] for n in under):
   delta=np.zeros_like(d[k]);after=base;under=base_under;disp=np.zeros(len(v));ok=False
  else:delta=d[k];ok=True
  accepted.append(delta);rows.append({'frame':k,'before':base,'after':after,'under_before':base_under,'under_after':under,'max_world_delta_m':float(disp.max()),'affected_vertices':int(np.count_nonzero(disp>1e-6)),'applied':ok and bool(np.any(disp>1e-6))})
 allrows[clip]=rows;deltas[clip]=np.array(accepted);print(clip,len(rows),'before',sum(r['before'] for r in rows),'after',sum(r['after'] for r in rows),'applied',sum(r['applied'] for r in rows),'maxdelta',max(r['max_world_delta_m'] for r in rows),'under',sum(r['under_before']['hose'] for r in rows),sum(r['under_after']['hose'] for r in rows),flush=True)
pathlib.Path('skirt-clearance-proof.json').write_text(json.dumps({'status':'HOLD_REVIEW_ONLY_SKIRT_LOCAL_DEFORMATION','rows':allrows,'original_skirt_vertices':len(V),'original_skirt_triangles':len(F),'locked_waist_vertices':int(np.sum(anchor==0)),'cap_m':cap_m,'source_overlay_sha':'aec65042ced525924c5e368941f850161f1b5cb6175a5b79de4e1713b6999e99'},indent=2));np.savez_compressed('skirt-review-deltas.npz',**deltas)
