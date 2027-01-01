"""Actual virtual shield shape/body BVH search of source-authored guard poses.
No output asset until collision gate, exact source last action and reference clips only.
"""
import sys,json,struct,pathlib,hashlib,numpy as np,math
from mathutils import Quaternion,Vector
from mathutils.bvhtree import BVHTree
p=pathlib.Path('full147_continuous_review.glb');assert hashlib.sha256(p.read_bytes()).hexdigest()=='312f3a70da64593e78acb55a65b4c693c11e0a2bc38c16fb53a53ef88de26a95';b=p.read_bytes();ln=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+ln]);buf=b[28+ln:];look={a['name']:a for a in j['animations']};nodes=j['nodes'];parents={c:i for i,n in enumerate(nodes) for c in n.get('children',[])};names={n['name']:i for i,n in enumerate(nodes)}
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.frombuffer(buf,dt,count=a['count']*n,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n).copy()
def q(v):return Quaternion((float(v[3]),float(v[0]),float(v[1]),float(v[2])))
def vq(v):return np.array([v.x,v.y,v.z,v.w])
def read(a):
 o={};length=0
 for c in a['channels']:
  s=a['samplers'][c['sampler']];k=(c['target']['node'],c['target']['path']);t=acc(s['input']).ravel();v=acc(s['output']);length=max(length,float(t[-1]));assert s.get('interpolation','LINEAR')=='LINEAR';o[k]=(t,v)
 return o,length
def sample(a,t):
 tracks,ln=a;o={}
 for k,(ts,v) in tracks.items():
  i=np.clip(np.searchsorted(ts,t,'right')-1,0,len(ts)-2);u=np.clip((t-ts[i])/max(1e-9,ts[i+1]-ts[i]),0,1);o[k]=vq(q(v[i]).slerp(q(v[i+1]),float(u))) if k[1]=='rotation' else v[i]*(1-u)+v[i+1]*u
 return o
keys=[(names[x],'rotation') for x in ['upper_arm.L','forearm.L','hand.L','ReviewShieldPlateAttach']]+[(names['ReviewShieldPlateAttach'],'translation')];attack=read(look['mare_shield_2_both_grip_grounded_review']);refs=[(n,read(look[n])) for n in ['mare_walk_shield_both_grip_left_grounded_review','mare_run_shield_both_grip_left_grounded_review']]
# Actual vertex/index arrays, including all active body geometry, shoes, armor, left arm and right-side props.
prims=[]
for ni,n in enumerate(nodes):
 if 'mesh' not in n or 'skin' not in n or n['mesh'] in [9,20]:continue
 for pr in j['meshes'][n['mesh']]['primitives']:
  a=pr['attributes'];V=acc(a['POSITION']);G=acc(a['JOINTS_0']);W=acc(a['WEIGHTS_0']);F=acc(pr['indices']).reshape(-1,3);prims.append((n['name'],n['skin'],np.column_stack([V,np.ones(len(V))]),G,W,F))
pp=j['meshes'][9]['primitives'][0];a=pp['attributes'];plate=(0,np.column_stack([acc(a['POSITION']),np.ones(len(acc(a['POSITION'])))]),acc(a['JOINTS_0']),acc(a['WEIGHTS_0']),acc(pp['indices']).reshape(-1,3));
inv=[acc(s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1) for s in j['skins']]
def pose_mats(p):
 cache={}
 def rec(i):
  if i in cache:return cache[i]
  n=nodes[i];M=np.eye(4);M[:3,:3]=np.array(q(p.get((i,'rotation'),n.get('rotation',[0,0,0,1]))).to_matrix())@np.diag(n.get('scale',[1,1,1]));M[:3,3]=p.get((i,'translation'),n.get('translation',[0,0,0]));cache[i]=rec(parents[i])@M if i in parents else M;return cache[i]
 return [np.array([rec(i) for i in s['joints']])@ib for s,ib in zip(j['skins'],inv)]
def deform(m,V,G,W):
 o=np.zeros((len(V),3));
 for k in range(4):o+=W[:,k,None]*np.einsum('ijk,ik->ij',m[G[:,k]],V)[:,:3]
 return o

def bvh(V,F):return BVHTree.FromPolygons(V.tolist(),F.tolist(),all_triangles=True)
def measure(p,detail=False):
 mats=pose_mats(p);s,V,G,W,F=plate;pv=deform(mats[s],V,G,W);pt=bvh(pv,F);lo=pv.min(0);hi=pv.max(0);counts={}
 for name,s,V,G,W,F in prims:
  v=deform(mats[s],V,G,W)
  if np.any(v.min(0)>hi) or np.any(v.max(0)<lo):continue
  pairs=len(pt.overlap(bvh(v,F)));counts[name]=counts.get(name,0)+pairs
 # Whole active model intersections except rear grip (intentional mount) and original plate.
 return sum(counts.values()),counts if detail else {}
def combine(original,ref,alpha):
 p=dict(original)
 for k in keys:
  p[k]=vq(q(ref[k]).slerp(q(original[k]),alpha)) if k[1]=='rotation' else ref[k]*(1-alpha)+original[k]*alpha
 return p
samples=[sample(attack,float(t)) for t in np.linspace(0,attack[1],17)];base=[measure(q,True) for q in samples];print('BASE',[(x[0],x[1]) for x in base],flush=True)
# Candidate ref is an actual existing walk or run left-arm pose. Evaluate stable guard first,
# then preserve a bounded proportion of authored left shield2 motion only if zero clearance holds.
weights=[0.,.10,.20,.30];rows=[];quick=[0,8,16];
for name,r in refs:
 for phase in np.linspace(0,.875,8):
  rp=sample(r,phase*r[1]);
  for a in weights:
   cc=[measure(combine(samples[i],rp,a))[0] for i in quick];rows.append({'reference':name,'phase':float(phase),'original_left_fraction':a,'quick':cc,'quick_max':max(cc),'quick_sum':sum(cc)})
rows.sort(key=lambda x:(x['quick_max'],x['quick_sum'],-x['original_left_fraction']));print('BEST QUICK',rows[:12],flush=True)
full=[]
for row in rows[:18]:
 r=next(r for name,r in refs if name==row['reference']);rp=sample(r,row['phase']*r[1]);rr=[measure(combine(p,rp,row['original_left_fraction']),True) for p in samples];row=dict(row,full_counts=[q[0] for q in rr],full_details=[q[1] for q in rr],full_max=max(q[0] for q in rr),full_sum=sum(q[0] for q in rr));full.append(row)
full.sort(key=lambda x:(x['full_max'],x['full_sum'],-x['original_left_fraction']));print('BEST FULL',full[0],flush=True);pathlib.Path('guard-clearance-search.json').write_text(json.dumps({'source_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'base_counts':[x[0] for x in base],'base_details':[x[1] for x in base],'all_candidates':rows,'full':full,'keys':keys,'best':full[0]},indent=2))
