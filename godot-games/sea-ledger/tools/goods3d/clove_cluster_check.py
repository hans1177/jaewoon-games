"""Actual source cluster depth separation across five independent clove meshes."""
import json,sys
from pathlib import Path
import numpy as np
from feather_profile import geometry
from feather_depth_check import intervals
def check(path,res=360):
 P,T,j=geometry(Path(path).read_bytes());counts=[sum(j["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"]) for m in j["meshes"]]
 if len(counts)!=5:raise ValueError("five authored clove buds required")
 ext=(P[:,1:].min(0),P[:,1:].max(0));rays=[];base=0
 for n in counts:
  tris=T[np.all((T>=base)&(T<base+n),1)]-base;rays.append(intervals(P[base:base+n],tris,ext,res));base+=n
 pairs=[]
 for i,(a0,a1) in enumerate(rays):
  for k in range(i+1,5):
   b0,b1=rays[k];both=np.isfinite(a0)&np.isfinite(b0);gap=np.maximum(a0[both]-b1[both],b0[both]-a1[both])
   pairs.append({"buds":[i+1,k+1],"samples":int(both.sum()),"overlap_count":int((gap<0).sum()),"min_sampled_gap_m":float(gap.min()) if len(gap) else None})
 return {"sample_grid":res,"pairs":pairs,"total_broad_overlap_samples":sum(p["samples"] for p in pairs),"sampled_interval_overlap_count":sum(p["overlap_count"] for p in pairs),"note":"Conservative actual sampled depth intervals across distinct bud/stalk meshes; no continuous collision or printability proof."}
if __name__=="__main__":print(json.dumps(check(sys.argv[1])))
