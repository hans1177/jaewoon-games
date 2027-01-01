import json,pathlib,struct,hashlib,numpy as np,math
from mathutils import Quaternion,Vector,Matrix
from mathutils.bvhtree import BVHTree
P=pathlib.Path('../mare-full-source-review');S=P/'human_m.glb';raw=S.read_bytes();sha=lambda x:hashlib.sha256(x).hexdigest();assert sha(raw)=='072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661'
def glb(b):
 n=struct.unpack_from('<I',b,12)[0];return json.loads(b[20:20+n]),b[28+n:]
j,buf=glb(raw);nodes=j['nodes'];ids={n['name']:i for i,n in enumerate(nodes)};parents={c:i for i,n in enumerate(nodes) for c in n.get('children',[])};skin=j['skins'][0];joints=skin['joints'];cap=json.loads(pathlib.Path('../mare-native-review/mare_native_pose_capture.json').read_text());assert cap['source_model_sha256']==sha(raw);names=cap['names'];idx={n:i for i,n in enumerate(names)};stat=json.loads((P/'equipped/native_pose.json').read_text());static={b['name']:b for b in stat['bones']};clips={c['summary']['clip']:c['frames'] for c in cap['clips']}
def acc(g,b,i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];dt={5126:'<f4',5121:'u1',5123:'<u2',5125:'<u4'}[a['componentType']];d={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']];return np.frombuffer(b,dt,count=a['count']*d,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,d).copy()
def q(v):return Quaternion((float(v[3]),float(v[0]),float(v[1]),float(v[2])))
def vq(v):return np.array([v.x,v.y,v.z,v.w])
def grot(M):return Matrix(M[:3,:3].tolist()).to_quaternion()
def mat(p,r,s):
 M=np.eye(4);M[:3,:3]=np.array(q(r).to_matrix())@np.diag(s);M[:3,3]=p;return M
def tf(x):
 M=np.eye(4);M[:3,:3]=np.array(x[:3]).T;M[:3,3]=x[3];return M
mount=tf(stat['props']['shield']['original_local']);prim=[]
for name in ['body','jerkin_skirt','jerkin','jerkin_trim','doublet','buttons','hose','belt','buckle','pouch','boots_tall']:
 n=nodes[ids[name]];pr=j['meshes'][n['mesh']]['primitives'][0];a=pr['attributes'];V=acc(j,buf,a['POSITION']);G=acc(j,buf,a['JOINTS_0']);W=acc(j,buf,a['WEIGHTS_0']);F=acc(j,buf,pr['indices']).reshape(-1,3);assert all(x==0 for x in j['meshes'][n['mesh']].get('weights',[]));prim.append((name,np.column_stack([V,np.ones(len(V))]),G,W,F))
inv=acc(j,buf,skin['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);sh=(P/'arm_shield.glb').read_bytes();assert sha(sh)=='4fda62a9cac44cf61d0ad79b5e48143fd432c9f819b525d6e9ba1976b69b7534';sj,sb=glb(sh);shield=[]
for m in sj['meshes']:
 pr=m['primitives'][0];v=acc(sj,sb,pr['attributes']['POSITION']);f=acc(sj,sb,pr['indices']).reshape(-1,3);shield.append((np.column_stack([v,np.ones(len(v))]),f))
def pose(row):
 p={n:[np.array(v[0]),np.array(v[1]),np.array(v[2])] for n,v in zip(names,row['pose'])}
 for n in names:
  if n.startswith(('index_','middle_','ring_','pinky_','thumb_')):p[n][1]=np.array(static[n]['rotation'])
 return p
def world(p):
 m={}
 for n in names:
  i=ids[n];parent=parents.get(i);M=mat(*p[n]);par=nodes[parent]['name'] if parent is not None else '';m[n]=(m[par]@M if par in m else M)
 return m
def deformed(m,V,G,W):
 mats=np.array([m[nodes[i]['name']] for i in joints])@inv;o=np.zeros((len(V),3))
 for k in range(4):o+=W[:,k,None]*np.einsum('ijk,ik->ij',mats[G[:,k]],V)[:,:3]
 return o
def bvh(V,F):return BVHTree.FromPolygons(V.tolist(),F.tolist(),all_triangles=True)
def measure(p):
 m=world(p);T=m['lowerarm_l']@mount;sv=[((T@v.T).T[:,:3],f) for v,f in shield];st=[bvh(v,f) for v,f in sv];lo=np.min(np.vstack([v for v,f in sv]),0);hi=np.max(np.vstack([v for v,f in sv]),0);pairs={}
 for n,V,G,W,F in prim:
  v=deformed(m,V,G,W)
  if np.any(v.min(0)>hi) or np.any(v.max(0)<lo):pairs[n]=0;continue
  t=bvh(v,F);pairs[n]=sum(len(t.overlap(x)) for x in st)
 return pairs
def unit(v):return v/max(np.linalg.norm(v),1e-10)
def solve(p,offset,pole_degrees):
 m=world(p);A='upperarm_l';E='lowerarm_l';H='hand_l';S,E0,W=[m[k][:3,3] for k in (A,E,H)];d=W+offset-S;D=np.linalg.norm(d);x=unit(d);l1=np.linalg.norm(E0-S);l2=np.linalg.norm(W-E0)
 if D>l1+l2-.002 or D<abs(l1-l2)+.002:return None
 y=unit(E0-S-x*np.dot(E0-S,x));y=np.array(Quaternion(Vector(x),math.radians(pole_degrees))@Vector(y));along=(l1*l1-l2*l2+D*D)/(2*D);height=math.sqrt(max(0,l1*l1-along*along));E1=S+x*along+y*height;W1=W+offset
 ua=Vector(E0-S).rotation_difference(Vector(E1-S));fa=Vector(W-E0).rotation_difference(Vector(W1-E1));U=ua@grot(m[A]);F=fa@grot(m[E]);G=grot(m[H]);out={n:list(v) for n,v in p.items()};out[A][1]=vq(grot(m['clavicle_l']).inverted()@U);out[E][1]=vq(U.inverted()@F);out[H][1]=vq(F.inverted()@G);out['upperarm_tw_l'][1]=vq(grot(m['clavicle_l']).inverted()@ua@grot(m['upperarm_tw_l']));mm=world(out);assert np.linalg.norm(mm[H][:3,3]-W1)<1e-5
 return out
if __name__=='__main__':
 for clip in ['shield_guard','shield_2']:
  f=clips[clip];print('CLIP',clip,len(f),flush=True)
  for i in np.linspace(0,len(f)-1,5,dtype=int):
   p=pose(f[i]);m=world(p);s=measure(p);print(i,sum(s.values()),s,m['upperarm_l'][:3,3],m['lowerarm_l'][:3,3],m['hand_l'][:3,3],flush=True)
