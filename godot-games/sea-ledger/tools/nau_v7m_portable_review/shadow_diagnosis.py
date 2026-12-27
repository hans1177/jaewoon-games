"""Exact source square-sail topology diagnostic; no geometry/physics changes."""
import struct,json,numpy as np,collections,hashlib
b=open('nau_v7m_review.glb','rb').read();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);raw=b[28+n:]
def acc(i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2'}[a['componentType']];nc={'VEC3':3,'VEC2':2,'SCALAR':1}[a['type']];return np.frombuffer(raw,dtype=dt,count=a['count']*nc,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,nc)
m=j['meshes'][7]['primitives'][0];p=acc(m['attributes']['POSITION']);ix=acc(m['indices']).reshape(-1,3);t=p[ix].astype(float);pr=t[:,:,:2];lo=pr.min(1);hi=pr.max(1)
cross=lambda a,b:a[0]*b[1]-a[1]*b[0];orient=np.array([cross(q[1]-q[0],q[2]-q[0]) for q in pr]);pos=np.where(orient>0)[0];neg=np.where(orient<0)[0]
def clip(poly,tri):
 if cross(tri[1]-tri[0],tri[2]-tri[0])<0:tri=tri[::-1]
 for a,b in zip(tri,np.roll(tri,-1,axis=0)):
  old=poly;poly=[]
  if not old:break
  for x,y in zip(old,old[1:]+old[:1]):
   ex=cross(b-a,x-a);ey=cross(b-a,y-a);xin=ex>=-1e-9;yin=ey>=-1e-9
   if xin:poly.append(x)
   if xin!=yin:poly.append(x+ex/(ex-ey)*(y-x))
 return poly
def area(poly):return abs(sum(cross(a,b) for a,b in zip(poly,poly[1:]+poly[:1])))/2
def depth(q,x):
 aa=q[1,:2]-q[0,:2];bb=q[2,:2]-q[0,:2];cc=x-q[0,:2];d=cross(aa,bb);u=cross(cc,bb)/d;v=cross(aa,cc)/d
 return q[0,2]+u*(q[1,2]-q[0,2])+v*(q[2,2]-q[0,2])
par=list(range(len(p)));seen={}
def f(i):
 while par[i]!=i:par[i]=par[par[i]];i=par[i]
 return i
def u(a,b):par[f(a)]=f(b)
for i,x in enumerate(p):
 k=tuple(np.round(x,4))
 if k in seen:u(i,seen[k])
 else:seen[k]=i
for q in ix:u(q[0],q[1]);u(q[0],q[2])
comp=np.array([f(q[0]) for q in ix]);groups=collections.defaultdict(list)
for i in range(len(ix)):groups[comp[i]].append(i)
hits=[];coverage=collections.defaultdict(float)
for i in pos:
 cand=neg[(comp[neg]==comp[i]) & (hi[neg,0]>lo[i,0]) & (hi[i,0]>lo[neg,0]) & (hi[neg,1]>lo[i,1]) & (hi[i,1]>lo[neg,1])]
 for k in cand:
  poly=clip(list(pr[i]),pr[k]);ar=area(poly) if len(poly)>=3 else 0
  if ar<1e-7:continue
  c=np.mean(poly,axis=0);distance=abs(depth(t[i],c)-depth(t[k],c));hits.append((i,k,ar,distance));coverage[i]+=ar;coverage[k]+=ar
h=np.array(hits);norm=acc(m['attributes']['NORMAL']);w=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]);ln=np.linalg.norm(w,axis=1)
dupes={}
for dec in [7,6,5,4,3,2]:
 k=collections.Counter(tuple(sorted(tuple(x) for x in np.round(q,dec))) for q in t);dupes[str(dec)]=sum(v-1 for v in k.values())
report={'source_sha256':hashlib.sha256(b).hexdigest(),'mesh':'nau_sail_panels','triangles':len(ix),'components':len(groups),'exact_or_rounded_duplicate_extra_by_decimals':dupes,'degenerate_faces':int(sum(ln<1e-8)),'source_double_sided':j['materials'][0]['doubleSided'],'opposite_winding_overlap_pairs':len(h),'overlapping_triangles':len(coverage),'median_projected_coverage':float(np.median([coverage[i]/(abs(orient[i])*.5) for i in coverage])),'opposing_depth_quantiles_m':{str(q):float(v) for q,v in zip([0,1,10,50,90,99,100],np.percentile(h[:,3],[0,1,10,50,90,99,100]))},'pairs_under_10mm':int(sum(h[:,3]<.01)),'pairs_under_50mm':int(sum(h[:,3]<.05)),'hypothesis':'Closely facing layers can produce self-shadow artifacts with shadow maps; causation not established until culling and camera tests. No exact duplicate faces at 1mm tolerance.'}
json.dump(report,open('shadow_topology_receipt.json','w'),indent=2);print(report)
