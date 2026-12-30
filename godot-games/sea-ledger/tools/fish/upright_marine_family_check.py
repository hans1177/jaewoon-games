import json,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from upright_marine_family_generator import PROFILES,mask
def read_glb(path):
 b=Path(path).read_bytes();n=struct.unpack_from("<I",b,12)[0];d=json.loads(b[20:20+n]);buf=b[28+n:]
 def read(i):
  a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]];dt={5126:"<f4",5123:"<u2",5121:"u1"}[a["componentType"]];k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
  return np.frombuffer(buf,dt,count=a["count"]*k,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
 return d,read
def check(path,source):
 d,read=read_glb(path);pr=next(p for p in PROFILES.values() if p["key"]==d["nodes"][0]["name"]);raw=np.asarray(Image.open(source).convert("RGB"))
 ms=[mask(raw,pr[k]) for k in ("side_crop","front_crop","rear_crop")]
 ps=d["meshes"][0]["primitives"];parts=[(read(p["attributes"]["POSITION"]).astype(float),read(p["indices"]).reshape(-1,3)) for p in ps]
 scale=pr["height_m"]/(pr["side_y"][1]-pr["side_y"][0]);fs=(pr["front_y"][1]-pr["front_y"][0])/(pr["side_y"][1]-pr["side_y"][0]);rs=(pr["rear_y"][1]-pr["rear_y"][0])/(pr["side_y"][1]-pr["side_y"][0])
 ious=[]
 for view,m in enumerate(ms):
  im=Image.new("1",(m.shape[1],m.shape[0]));dr=ImageDraw.Draw(im)
  for P,T in parts:
   yy=640-P[:,1]/scale;zz=420-P[:,2]/scale;xx=P[:,0]/scale
   if view==0:xy=np.c_[zz,yy]
   elif view==1:xy=np.c_[pr["front_axis"]+xx*fs,pr["front_y"][0]+(yy-pr["side_y"][0])*fs]
   else:xy=np.c_[pr["rear_axis"]-xx*rs,pr["rear_y"][0]+(yy-pr["side_y"][0])*rs]
   for tr in T:dr.polygon([tuple(xy[i]) for i in tr],fill=1)
  pred=np.asarray(im);ious.append(float(np.logical_and(pred,m).sum()/np.logical_or(pred,m).sum()))
 # Actual rest fin root containment: raycast through closed source body.
 P,T=parts[0];tr=P[T];ax,ay,az=tr[:,0,:].T;by,bz=(tr[:,1,:]-tr[:,0,:])[:,1:].T;cy,cz=(tr[:,2,:]-tr[:,0,:])[:,1:].T;det=by*cz-bz*cy;valid=abs(det)>1e-14;D=np.where(valid,det,1)
 def inside(p):
  y=p[1]-ay+1e-9;z=p[2]-az+2e-9;a=(y*cz-z*cy)/D;b=(by*z-bz*y)/D;x=ax+a*(tr[:,1,0]-ax)+b*(tr[:,2,0]-ax)
  return np.count_nonzero(valid&(a>=0)&(b>=0)&(a+b<=1)&(x>p[0]+1e-10))%2==1
 F=parts[1][0];fin_source_z=420-F[:,2]/scale;isroot=fin_source_z<=530;isin=[inside(p) for p in F[isroot]];tip=[not inside(p) for p in F[~isroot]]
 # Exact chart seam skin attributes preserve weights; no hidden self intersections asserted.
 at=ps[0]["attributes"];J=read(at["JOINTS_0"]);W=read(at["WEIGHTS_0"]);_,inv=np.unique(np.round(P,7),axis=0,return_inverse=True);mismatch=0
 for k in np.flatnonzero(np.bincount(inv)>1):
  ids=np.flatnonzero(inv==k)
  if np.any(J[ids]!=J[ids[0]]) or np.any(abs(W[ids]-W[ids[0]])>1e-6):mismatch+=1
 # Actual posed skinning, not just bone motion. Duplicate chart seams share
 # weights, and every face edge is measured at 13 frames per clip.
 def rot(q):
  x,y,z,w=q
  return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
 jointnodes=d["skins"][0]["joints"];idx={n:i for i,n in enumerate(jointnodes)};parents=[None]*len(jointnodes)
 for i,n in enumerate(jointnodes):
  for child in d["nodes"][n].get("children",[]):
   if child in idx:parents[idx[child]]=i
 pos=np.asarray([d["nodes"][n]["translation"] for n in jointnodes]);rest=[]
 for i,p in enumerate(parents):rest.append(pos[i] if p is None else rest[p]+pos[i])
 rest=np.asarray(rest);all_range=[];seam_gap=0.;samples=0
 data=[]
 for p,(Pp,Tp) in zip(ps,parts):
  j=read(p["attributes"]["JOINTS_0"]);w=read(p["attributes"]["WEIGHTS_0"]);ed=np.unique(np.sort(np.concatenate([Tp[:,[0,1]],Tp[:,[1,2]],Tp[:,[2,0]]]),axis=1),axis=0)
  leng=np.linalg.norm(Pp[ed[:,0]]-Pp[ed[:,1]],axis=1);good=leng>1e-6
  data.append((Pp,j,w,ed[good],leng[good]))
 for an in d["animations"]:
  qs=[read(an["samplers"][channel["sampler"]]["output"]) for channel in an["channels"]]
  for k in np.unique(np.linspace(0,len(qs[0])-1,13,dtype=int)):
   R=[];C=[]
   for i,parent in enumerate(parents):
    a=rot(qs[i][k]);R.append(a if parent is None else R[parent]@a);C.append(pos[i] if parent is None else C[parent]+R[parent]@pos[i])
   R=np.asarray(R);C=np.asarray(C)
   for p,j,w,ed,leng in data:
    v=np.einsum("nkij,nkj->nki",R[j],p[:,None,:]-rest[j])+C[j];posed=np.einsum("nk,nki->ni",w,v)
    rate=np.linalg.norm(posed[ed[:,0]]-posed[ed[:,1]],axis=1)/leng
    all_range.append([float(rate.min()),float(rate.max()),float(np.quantile(rate,.01)),float(np.quantile(rate,.99))])
   samples+=1
 r=np.asarray(all_range)
 byname={a["name"]:a for a in d["animations"]}
 def frame(name,k):
  a=byname[name];return {(x["target"]["node"],x["target"]["path"]):read(a["samplers"][x["sampler"]]["output"])[k] for x in a["channels"]}
 l,rj=frame("Tail_Curl",-1),frame("Tail_Release",0);join=max(float(abs(l[k]-rj[k]).max()) for k in l)
 return {"sampled_pose_frames":samples,"edge_stretch_min":float(r[:,0].min()),"edge_stretch_max":float(r[:,1].max()),"edge_stretch_p01_min":float(r[:,2].min()),"edge_stretch_p99_max":float(r[:,3].max()),"tail_curl_release_channel_join_max_delta":join,"source_silhouette_IoU_side_front_rear":ious,"fin_root_vertices_inside":int(sum(isin)),"fin_root_vertices_total":len(isin),"fin_distal_vertices_outside":int(sum(tip)),"fin_distal_vertices_total":len(tip),"chart_duplicate_skin_mismatch":mismatch,"weights_max_sum_error":float(abs(W.sum(axis=1)-1).max()),"note":"actual GLB rest projection and root containment; approximate creative view registration and no continuous posed collision/visual approval"}
if __name__=="__main__":print(json.dumps(check(sys.argv[1],sys.argv[2])))
