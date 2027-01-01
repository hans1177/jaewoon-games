import json,struct,sys
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from elongate_family_generator import contour,PROFILES
def check(path,source):
 b=Path(path).read_bytes();n=struct.unpack_from("<I",b,12)[0];d=json.loads(b[20:20+n]);buf=b[28+n:]
 def read(i):
  a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]];dt={5126:"<f4",5123:"<u2",5121:"u1"}[a["componentType"]];k={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4,"MAT4":16}[a["type"]]
  return np.frombuffer(buf,dt,count=a["count"]*k,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,k)
 prim=d["meshes"][0]["primitives"][0];at=prim["attributes"];P=read(at["POSITION"]).astype(float);T=read(prim["indices"]).reshape(-1,3);J=read(at["JOINTS_0"]);W=read(at["WEIGHTS_0"]);uv=read(at["TEXCOORD_0"])
 edges=np.unique(np.sort(np.concatenate([T[:,[0,1]],T[:,[1,2]],T[:,[2,0]]]),axis=1),axis=0)
 base=np.linalg.norm(P[edges[:,0]]-P[edges[:,1]],axis=1)
 good=base>1e-6
 def rot(q):
  x,y,z,w=q
  return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
 pos=np.array([d["nodes"][i]["translation"] for i in d["skins"][0]["joints"]])
 rest=np.cumsum(pos,axis=0)
 ranges=[];nonlocal_gap=1.;max_seam=0.;samples=0
 for anim in d["animations"]:
  q=[read(anim["samplers"][channel["sampler"]]["output"]) for channel in anim["channels"]]
  frames=np.unique(np.linspace(0,len(q[0])-1,13,dtype=int))
  for frame in frames:
   R=[];C=[]
   for i,qs in enumerate(q):
    A=rot(qs[frame]);R.append(R[-1]@A if i else A);C.append(C[-1]+R[i-1]@pos[i] if i else pos[i])
   R=np.asarray(R);C=np.asarray(C)
   Q=np.einsum("nkij,nkj->nki",R[J],P[:,None,:]-rest[J])+C[J]
   posed=np.einsum("nk,nki->ni",W,Q)
   rat=np.linalg.norm(posed[edges[good,0]]-posed[edges[good,1]],axis=1)/base[good]
   ranges.append([float(rat.min()),float(rat.max()),float(np.quantile(rat,.01)),float(np.quantile(rat,.99))]);samples+=1
   nonlocal_gap=min(nonlocal_gap,min(float(np.linalg.norm(C[i]-C[j])) for i in range(1,len(C)) for j in range(i+4,len(C))))
   lo=np.flatnonzero(uv[:,1]==0);hi=np.flatnonzero(uv[:,1]==1);max_seam=max(max_seam,float(np.linalg.norm(posed[lo]-posed[hi],axis=1).max()))
 # Project actual GLB triangles onto exact source panel axes and raster IoU.
 pr=next(p for p in PROFILES.values() if p["key"]==d["nodes"][0]["name"]);a=np.asarray(Image.open(source).convert("RGB"));s,t=a[:pr["split_y"]],a[pr["split_y"]:]
 sm,sb,sa,sz=contour(s,pr);tm,tb,ta,tz=contour(t,pr)
 l=pr["length_m"];su=(.5-P[:,2]/l);smid=float((sa(.5)+sz(.5))/2);tmid=float((ta(.5)+tz(.5))/2)
 coords=[np.c_[sb[0]+su*(sb[1]-sb[0]),smid-P[:,1]*(sb[1]-sb[0])/l],np.c_[tb[0]+su*(tb[1]-tb[0]),tmid+P[:,0]*(tb[1]-tb[0])/l]]
 ious=[]
 for mask,xy in zip((sm,tm),coords):
  im=Image.new("1",(mask.shape[1],mask.shape[0]));dr=ImageDraw.Draw(im)
  for tr in T:dr.polygon([tuple(xy[i]) for i in tr],fill=1)
  pred=np.asarray(im);ious.append(float(np.logical_and(pred,mask).sum()/np.logical_or(pred,mask).sum()))
 rr=np.asarray(ranges)
 return {"sampled_pose_frames":samples,"edge_stretch_min":float(rr[:,0].min()),"edge_stretch_max":float(rr[:,1].max()),"edge_stretch_p01_min":float(rr[:,2].min()),"edge_stretch_p99_max":float(rr[:,3].max()),"uv_seam_max_gap_m":max_seam,"minimum_nonlocal_joint_pair_distance_m":nonlocal_gap,"source_silhouette_IoU_lateral_dorsal":ious,"weights_max_sum_error":float(abs(W.sum(axis=1)-1).max()),"normals_finite":bool(np.isfinite(read(at["NORMAL"])).all()),"note":"actual GLB sampled skinning; not full continuous self-intersection or physical scan"}
if __name__=="__main__":print(json.dumps(check(sys.argv[1],sys.argv[2])))
