import numpy as np,json,struct,sys
from pathlib import Path
from benthic_soft_family_generator import PROFILES
def check(model,lod):
 b=Path(model).read_bytes();n=struct.unpack_from("<I",b,12)[0];d=json.loads(b[20:20+n]);buf=b[28+n:]
 def read(i):
  a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]];dt={5126:"<f4",5123:"<u2",5121:"u1"}[a["componentType"]];k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
  return np.frombuffer(buf,dt,count=a["count"]*k,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
 ps=d["meshes"][0]["primitives"];P=read(ps[0]["attributes"]["POSITION"]).astype(float);T=read(ps[0]["indices"]).reshape(-1,3);tr=P[T]
 ax,ay,az=tr[:,0,:].T;by,bz=(tr[:,1,:]-tr[:,0,:])[:,1:].T;cy,cz=(tr[:,2,:]-tr[:,0,:])[:,1:].T
 det=by*cz-bz*cy;valid=abs(det)>1e-14;D=np.where(valid,det,1)
 def inside(p):
  y=p[1]-ay+1e-9;z=p[2]-az+2e-9
  a=(y*cz-z*cy)/D;b=(by*z-bz*y)/D
  x=ax+a*(tr[:,1,0]-ax)+b*(tr[:,2,0]-ax)
  hits=valid&(a>=0)&(b>=0)&(a+b<=1)&(x>p[0]+1e-10)
  return np.count_nonzero(hits)%2==1
 pr=next(p for p in PROFILES.values() if p["key"]==d["nodes"][0]["name"]);_,_,ns,nl,_,_=pr[lod];chunk=nl*(ns+1)+2
 report={}
 for name,primitive in zip(("tube_feet","oral_tentacles"),ps[1:]):
  pts=read(primitive["attributes"]["POSITION"]).astype(float);assert len(pts)%chunk==0
  roots=[];tips=[]
  for g in pts.reshape(-1,chunk,3):
   roots.append(sum(inside(p) for p in np.r_[g[:ns+1],g[-2:-1]]))
   tips.append(sum(not inside(p) for p in np.r_[g[(nl-1)*(ns+1):nl*(ns+1)],g[-1:]]))
  report[name]={"parts":len(roots),"root_vertices_inside_body_min":int(min(roots)),"tip_vertices_outside_body_min":int(min(tips)),"unattached_count":int(sum(x<3 for x in roots)),"nonprotruding_count":int(sum(x<3 for x in tips)),"roots":list(map(int,roots)),"tips":list(map(int,tips))}
 byname={a["name"]:a for a in d["animations"]}
 def frames(name,k):
  a=byname[name];return {(x["target"]["node"],x["target"]["path"]):read(a["samplers"][x["sampler"]]["output"])[k] for x in a["channels"]}
 joins={}
 for left,right in (("Crawl_Start","Crawl_Slow"),("Crawl_Slow","Crawl_Stop"),("Contract","Extend")):
  l,r=frames(left,-1),frames(right,0)
  if l.keys()!=r.keys():raise ValueError("transition channels differ")
  joins[left+"->"+right]=max(float(abs(l[k]-r[k]).max()) for k in l)
 report["transition_max_abs_channel_delta"]=joins
 report["note"]="rest actual mesh ray-cast root containment and tip protrusion plus exact GLB endpoint channel joins; intentional attachment overlaps, not manifold full solid or continuous posed contact proof"
 return report
if __name__=="__main__":print(json.dumps(check(sys.argv[1],sys.argv[2])))
