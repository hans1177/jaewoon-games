import sys,hashlib,json,pathlib
import numpy as np
SRC="8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
source,targets,out=map(pathlib.Path,sys.argv[1:4]);assert hashlib.sha256(source.read_bytes()).hexdigest()==SRC
v=[];faces=[];group=None
for l in source.read_text().splitlines():
 t=l.split()
 if not t:continue
 if t[0]=='v':v.append(list(map(float,t[1:4])))
 if t[0]=='g':group=t[1]
 if t[0]=='f' and group:faces.append((group,[int(x.split('/')[0])-1 for x in t[1:]]))
v=np.asarray(v)
# Exactly the official V10 source-bundle fit_anatomy_v4.py and prepare_v10_inputs.py head formula, no new deformation.
def fit(p):
 x,y,z=p;py=float(np.interp(y,[5.6,5.89,6.19,6.6,6.88475,7.28415,7.6,8.0,8.4913],[121,110,101,88,75,58,46,32,18]))
 hair=max(0,min(1,(y-7.48)/.8));py-=hair*7
 return [float(x*(43+8*hair)/333),float(-(z-.60)*(32+7*hair)/333),float((610-py)/333)]
def transform(arr):
 vv=np.array([fit(p) for p in arr]);y=610-vv[:,2]*333
 vv[:,0]*=np.interp(y,[8,20,30,40,50,60,70,80,90,100,110,125],[.78,.84,1,1.08,1.14,1,1.11,1.25,1.30,1.10,1,1]);vv[:,0]-=np.interp(y,[5,20,35,50,110],[.008,.006,0,0,0])
 return vv
heads=[f for g,f in faces if (g=='body' and all(v[i,1]>5.6 for i in f)) or g in ('helper-l-eye','helper-r-eye')]
ids=sorted(set(i for f in heads for i in f));lookup={x:i for i,x in enumerate(ids)};base=transform(v[ids]);deltas={};stats={}
for p in sorted(targets.glob('*.target')):
 d=np.zeros_like(v);seen=set()
 for l in p.read_text().splitlines():
  t=l.split()
  if not t or t[0].startswith('#'):continue
  k=int(t[0]);assert 0<=k<len(v) and k not in seen;seen.add(k);d[k]=[float(x) for x in t[1:4]]
 result=transform(v[ids]+d[ids])-base
 deltas[p.stem]=result.tolist();stats[p.stem]={"source_vertices":len(seen),"selected_head_ids":len(set(ids)&seen),"source_delta_nonzero":int(np.count_nonzero(np.linalg.norm(result,axis=1)>0)),"sha256":hashlib.sha256(p.read_bytes()).hexdigest()}
print(json.dumps(stats,indent=2))
out.write_text(json.dumps({"source_ids":ids,"vertices":base.tolist(),"faces":[[lookup[i] for i in f] for f in heads],"deltas":deltas,"target_stats":stats}))
