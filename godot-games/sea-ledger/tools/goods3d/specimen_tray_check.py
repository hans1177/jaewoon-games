"""Visual prop only: actual open cavity, supported separate angular ornaments."""
import json,sys
from pathlib import Path
import numpy as np
from feather_profile import geometry
from feather_depth_check import intervals
def check(path,box,res=260):
 P,T,j=geometry(Path(path).read_bytes());counts=[sum(j["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"]) for m in j["meshes"]]
 if len(counts)!=8:raise ValueError("one display tray and seven ornaments")
 ext=(P[:,1:].min(0),P[:,1:].max(0));rays=[];parts=[];base=0
 for n in counts:
  tt=T[np.all((T>=base)&(T<base+n),1)]-base;pp=P[base:base+n];parts.append((pp,tt));rays.append(intervals(pp,tt,ext,res));base+=n
 pairs=[]
 for i,(a0,a1) in enumerate(rays[1:]):
  for k in range(i+1,7):
   b0,b1=rays[k+1];both=np.isfinite(a0)&np.isfinite(b0);gaps=np.maximum(a0[both]-b1[both],b0[both]-a1[both])
   pairs.append({"ornaments":[i+1,k+1],"samples":int(both.sum()),"overlap_count_gt_1mm":int((gaps<-.001).sum()),"min_sampled_gap_m":float(gaps.min()) if len(gaps) else None})
 tray,tri=parts[0];Q=tray[tri];a,b,c=Q[:,0],Q[:,1],Q[:,2];v=b-a;w=c-a
 # Vertical ray from unobstructed opening: first tray intersection must be
 # actual inner floor, not a closed cap across source opening.
 D=v[:,0]*w[:,2]-v[:,2]*w[:,0];valid=abs(D)>1e-14;D=np.where(valid,D,1)
 cx,cz=box["center_xz"];dx,dz=box["inner_floor_half_extent_xz"];floor=box["floor_y"];ys=[]
 for x in np.linspace(cx-dx*.8,cx+dx*.8,9):
  for z in np.linspace(cz-dz*.8,cz+dz*.8,15):
   X=x-a[:,0]+1e-9;Z=z-a[:,2]+2e-9;u=(X*w[:,2]-Z*w[:,0])/D;t=(v[:,0]*Z-v[:,2]*X)/D;mask=valid&(u>=0)&(t>=0)&(u+t<=1)
   if not np.any(mask):raise ValueError("missing floor under open cavity")
   ys.append(float((a[:,1]+u*v[:,1]+t*w[:,1])[mask].max()))
 # Actual ornament vertices above the intended contact floor may not lie
 # inside the closed tray wall solid. Floor contact is checked separately.
 D2=v[:,1]*w[:,2]-v[:,2]*w[:,1];valid2=abs(D2)>1e-14;D2=np.where(valid2,D2,1)
 def inside(p):
  Y=p[1]-a[:,1]+1e-6;Z=p[2]-a[:,2]+2e-6;u=(Y*w[:,2]-Z*w[:,1])/D2;t=(v[:,1]*Z-v[:,2]*Y)/D2;X=a[:,0]+u*v[:,0]+t*w[:,0];hits=X[valid2&(u>=0)&(t>=0)&(u+t<=1)&(X>p[0]+1e-7)];return len(np.unique(np.round(hits,7)))%2==1
 contacts=[]
 for i,(pp,tt) in enumerate(parts[1:]):
  unique=np.unique(np.round(pp,8),axis=0);test=unique[(unique[:,1]>floor+.00015)&(unique[:,1]<box["rim_y"]-.00015)]
  base=unique[abs(unique[:,1]-floor)<.00015];contacts.append({"ornament":i+1,"floor_contact_vertices":len(base),"floor_height_error_m":float(abs(pp[:,1].min()-floor)),"floor_footprint_within_inner_extent":bool(np.all(abs(base[:,0]-cx)<=dx+.0001) and np.all(abs(base[:,2]-cz)<=dz+.0001)),"vertices_inside_tray_walls":int(sum(inside(p) for p in test))})
 return {"sample_grid":res,"ornament_pairs":pairs,"ornament_overlap_count_gt_1mm":sum(q["overlap_count_gt_1mm"] for q in pairs),"open_cavity_ray_count":len(ys),"max_inner_floor_height_error_m":float(max(abs(y-floor) for y in ys)),"contacts":contacts,"note":"Actual geometry only: tray-alone vertical rays, supported ornament foot vertices and sampled inter-ornament depth intervals. No physical scan, continuous collision or print proof."}
if __name__=="__main__":
 manifest=json.load(open(sys.argv[2]));row=next(r for r in manifest["rows"] if r["lod"]==sys.argv[3]);print(json.dumps(check(sys.argv[1],row["open_tray"])))
