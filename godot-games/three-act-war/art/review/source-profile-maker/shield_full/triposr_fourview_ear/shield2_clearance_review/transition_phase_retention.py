"""Actual virtual shield shape/body BVH search of source-authored guard poses.
No output asset until collision gate, exact source last action and reference clips only.
"""
import sys,json,struct,pathlib,hashlib,numpy as np,math
from mathutils import Quaternion,Vector
from mathutils.bvhtree import BVHTree
p=pathlib.Path('shield2_clearance_candidate.glb');assert hashlib.sha256(p.read_bytes()).hexdigest()=='126e69676f3581a1263f8a7aa187518ee1bff7d248ecf9c752ddef5b40477d5c';b=p.read_bytes();ln=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+ln]);buf=b[28+ln:];look={a['name']:a for a in j['animations']};nodes=j['nodes'];parents={c:i for i,n in enumerate(nodes) for c in n.get('children',[])};names={n['name']:i for i,n in enumerate(nodes)}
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


new_action=read(look['mare_shield2_clearance_review']);new_cont=read(look['mare_walk_run_shield2_clearance_continuous_review']);fixed=sample(new_action,0);T2=2.666662295659382;TA=2.9666622956593818
smooth=lambda u:u*u*u*(u*(6*u-15)+10)

counts=[]
for t in np.linspace(0,TA,179):
 p=sample(new_cont,float(t));factor=(.10+.20*(1-smooth(np.clip((t-.85)/.25,0,1))))*(1-smooth(np.clip((t-T2)/(TA-T2),0,1)));p=combine(p,fixed,float(factor));n,_=measure(p);counts.append(n)
print('phase retention',len(counts),max(counts),flush=True);pathlib.Path('transition-phase-retention.json').write_text(json.dumps({'samples':len(counts),'peak':max(counts),'counts':counts,'walk_retention':.3,'run_retention':.1,'blend_start':.85,'blend_end':1.10},indent=2))
