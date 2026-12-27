import numpy as np, json,struct,hashlib
from pathlib import Path
from collections import defaultdict
profiles={
 "jahazi":{"node":9,"mesh":7,"axis":2,"x":-.16741732,"top":9.315,"bottom":9.05,"base_y":-.09052052,"ref":9.348451,"slope":.46/8.75,"length":.46,"wave":.035,"mast_comp":0},
 "kotia":{"node":10,"mesh":8,"axis":2,"x":-.1772653955,"top":9.57,"bottom":9.37,"base_y":-.62877,"ref":9.59867,"slope":.38/8.92,"length":.38,"wave":.025,"mast_comp":0},
 "kadirga":{"node":3,"mesh":3,"axis":1,"x":-.1379,"top":9.06,"bottom":8.69,"base_y":1.90523,"ref":9.09827,"slope":-.30/7.78,"length":.62,"wave":.045,"mast_comp":359}}
def seg_tri(p,q,tri):
    a,b,c=tri;d=q-p;e1=b-a;e2=c-a;h=np.cross(d,e2);det=e1@h
    if abs(det)<1e-11:return False
    s=p-a;u=(s@h)/det
    if u<-1e-8 or u>1+1e-8:return False
    r=np.cross(s,e1);v=(d@r)/det
    if v<-1e-8 or u+v>1+1e-8:return False
    t=(e2@r)/det
    return -1e-8<=t<=1+1e-8
def tri_intersect(a,b):
    return any(seg_tri(p,q,b) for p,q in zip(a,np.roll(a,-1,axis=0))) or any(seg_tri(p,q,a) for p,q in zip(b,np.roll(b,-1,axis=0)))
def point_tri(q,tri):
    a,b,c=tri;ab=b-a;ac=c-a;n=np.cross(ab,ac);den=float(n@n)
    def seg(a,b):
        e=b-a;t=np.clip(((q-a)@e)/max(float(e@e),1e-20),0,1);return np.linalg.norm(q-a-t[:,None]*e,axis=1)
    out=np.minimum.reduce([seg(a,b),seg(b,c),seg(c,a)])
    if den<1e-20:return out
    s=((q-a)@n)/den;proj=q-s[:,None]*n-a;d00=ab@ab;d01=ab@ac;d11=ac@ac;d20=proj@ab;d21=proj@ac
    u=(d11*d20-d01*d21)/den;v=(d00*d21-d01*d20)/den;inside=(u>=0)&(v>=0)&(u+v<=1);out[inside]=abs(s[inside])*np.sqrt(den);return out
def read(name):
 b=Path('assets/'+name+'.glb').read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n]);data=b[28+n:]
 def arr(i):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];return np.frombuffer(data,dtype={5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],count=a['count']*{'SCALAR':1,'VEC3':3}[a['type']],offset=v.get('byteOffset',0)+a.get('byteOffset',0))
 return b,j,arr
def components(xyz,idx):
 u,inv=np.unique(np.round(xyz,5),axis=0,return_inverse=True);t=inv[idx];adj=defaultdict(set)
 for tr in t:
  for a,b in zip(tr,np.roll(tr,-1)):adj[a].add(b);adj[b].add(a)
 seen=set();out={}
 for i in range(len(u)):
  if i in seen:continue
  q=[i];c=set()
  while q:
   k=q.pop()
   if k in c:continue
   c.add(k);q.extend(adj[k]-c)
  seen|=c;out[i]=np.isin(t,list(c)).all(1)
 return out
def flag(p,u,v):
 h=p['top']+(p['bottom']-p['top'])*v
 longitudinal=p['base_y']+(h-p['ref'])*p['slope']+p['length']*u
 x=p['x']-p['wave']*u*(.5+.5*np.sin(u*2*np.pi*1.15+v*.6))
 return [x,longitudinal,h] if p['axis']==2 else [x,h,longitudinal]
report={}
for name,p in profiles.items():
 b,j,arr=read(name);p['sha256']=hashlib.sha256(b).hexdigest();p['git_blob']=hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
 p['node_name']=j['nodes'][p['node']]['name']
 tris=[];anchor=[]
 for i,node in enumerate(j['nodes']):
  if 'mesh' not in node or (name!='kadirga' and i<5) or (name=='kadirga' and i<2):continue
  for q in j['meshes'][node['mesh']]['primitives']:
   xyz=arr(q['attributes']['POSITION']).reshape(-1,3);idx=arr(q['indices']).reshape(-1,3);tt=xyz[idx]
   if i==p['node']:
    c=components(xyz,idx)[p['mast_comp']];anchor.extend(tt[c]);tt=tt[~c]
   tris.extend(tt)
 tris=np.array(tris);anchor=np.array(anchor);pts=np.array([flag(p,u/16,v/8) for v in range(9) for u in range(17)])
 ftri=[]
 for v in range(8):
  for u in range(16):
   i=v*17+u;ftri.extend([pts[[i,i+17,i+1]],pts[[i+1,i+17,i+18]]])
 ftri=np.array(ftri);lo=pts.min(0)-.001;hi=pts.max(0)+.001
 near=tris[((tris.max(1)>=lo)&(tris.min(1)<=hi)).all(1)]
 hits=sum(tri_intersect(a,b) for a in ftri for b in near)
 # test free flag vertices against actual attached mast component; hoist distance from exact cylinder face.
 hoist=pts[::17];dist=np.minimum.reduce([point_tri(hoist,t) for t in anchor]);free=pts[np.arange(len(pts))%17!=0]
 fd=np.minimum.reduce([point_tri(free,t) for t in anchor])
 print(name,'other hits',hits,'near tris',len(near),'hoist max distance',dist.max(),'free min mast dist',fd.min(),'mast triangles',len(anchor))
 report[name]={**p,'source_other_triangles_in_extent':len(near),'source_other_intersection_pairs':hits,'hoist_max_distance':float(dist.max()),'free_vertex_min_mast_distance':float(fd.min()),'mast_triangles':len(anchor),'cloth_triangles':len(ftri),'local_bounds':[pts.min(0).tolist(),pts.max(0).tolist()]}
Path('flag_profiles.json').write_text(json.dumps(report,indent=2))
