"""Actual sampled depth intervals for six separate source pod meshes and bound rope."""
import json,sys
from pathlib import Path
import numpy as np
from feather_profile import geometry
from feather_depth_check import intervals
def check(path,res=360):
 P,T,j=geometry(Path(path).read_bytes());counts=[sum(j["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"]) for m in j["meshes"]]
 if len(counts)!=7:raise ValueError("six pods and single rope required")
 ext=(P[:,1:].min(0),P[:,1:].max(0));rays=[];base=0
 for n in counts:
  tris=T[np.all((T>=base)&(T<base+n),1)]-base;rays.append(intervals(P[base:base+n],tris,ext,res));base+=n
 pairs=[]
 for i,(a0,a1) in enumerate(rays[:6]):
  for k in range(i+1,6):
   b0,b1=rays[k];both=np.isfinite(a0)&np.isfinite(b0);gaps=np.maximum(a0[both]-b1[both],b0[both]-a1[both])
   pairs.append({"pods":[i+1,k+1],"samples":int(both.sum()),"overlap_count":int((gaps<-.001).sum()),"min_sampled_gap_m":float(gaps.min()) if len(gaps) else None})
 # Exact point-to-triangle distances at actual rope vertices and parity
 # containment. Unlike full ray intervals this does not fill the rope hole.
 def signed_distances(points,tri):
  A=tri[:,0];B=tri[:,1];C=tri[:,2];AB=B-A;AC=C-A;n=np.cross(AB,AC);nn=np.linalg.norm(n,axis=1);n=n/nn[:,None]
  ab=np.einsum("ij,ij->i",AB,AB);ac=np.einsum("ij,ij->i",AC,AC);bc=np.einsum("ij,ij->i",AB,AC);det=ab*ac-bc*bc
  dy,dz=AB[:,1],AB[:,2];ey,ez=AC[:,1],AC[:,2];D=dy*ez-dz*ey;valid=abs(D)>1e-14;D=np.where(valid,D,1)
  out=[]
  for p in points:
   v=p-A;d=np.einsum("ij,ij->i",v,n);proj=v-d[:,None]*n;z1=np.einsum("ij,ij->i",proj,AB);z2=np.einsum("ij,ij->i",proj,AC);u=(ac*z1-bc*z2)/det;w=(ab*z2-bc*z1)/det
   distance=np.where((u>=0)&(w>=0)&(u+w<=1),abs(d),np.inf)
   for U,V in ((A,B),(B,C),(C,A)):
    e=V-U;t=np.clip(np.einsum("ij,ij->i",p-U,e)/np.einsum("ij,ij->i",e,e),0,1);distance=np.minimum(distance,np.linalg.norm(p-(U+e*t[:,None]),axis=1))
   y=p[1]-A[:,1]+1e-9;z=p[2]-A[:,2]+2e-9;u=(y*ez-z*ey)/D;w=(dy*z-dz*y)/D;xx=A[:,0]+u*AB[:,0]+w*AC[:,0];inside=np.count_nonzero(valid&(u>=0)&(w>=0)&(u+w<=1)&(xx>p[0]+1e-10))%2
   out.append(float(distance.min())*(-1 if inside else 1))
  return np.array(out)
 contact=[];base=0;rope=P[sum(counts[:6]):]
 for i,n in enumerate(counts[:6]):
  tris=T[np.all((T>=base)&(T<base+n),1)];dist=signed_distances(rope,P[tris]);base+=n
  contact.append({"pod":i+1,"rope_vertices":len(rope),"near_contact_vertices":int((abs(dist)<.006).sum()),"penetrating_rope_vertices":int((dist<0).sum()),"minimum_signed_vertex_distance_m":float(dist.min())})
 return {"sample_grid":res,"separate_pod_pairs":pairs,"pod_overlap_count_over_1mm":sum(q["overlap_count"] for q in pairs),"rope_contact":contact,"note":"Actual conservative broad-ray pod depth intervals and exact rope-vertex to pod-triangle signed distances. Bound rope intentionally contacts pods; no continuous collision or print claim."}
if __name__=="__main__":print(json.dumps(check(sys.argv[1])))
