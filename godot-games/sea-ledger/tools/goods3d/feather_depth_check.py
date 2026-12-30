"""Actual projected broad overlap and depth separation on deterministic ray grid."""
import json,sys
import numpy as np
from pathlib import Path
from feather_profile import geometry
def intervals(P,T,extent,res=420):
 lo,hi=extent;span=hi-lo;mn=np.full((res,res),np.inf);mx=np.full((res,res),-np.inf)
 Q=(P[:,1:]-lo)/span*(res-1)
 for tri in T:
  a,b,c=Q[tri];i0,j0=np.maximum(0,np.ceil(np.min([a,b,c],axis=0)).astype(int));i1,j1=np.minimum(res-1,np.floor(np.max([a,b,c],axis=0)).astype(int));d=(b-a);e=(c-a);det=d[0]*e[1]-d[1]*e[0]
  if i1<i0 or j1<j0 or abs(det)<1e-12:continue
  U,V=np.meshgrid(np.arange(i0,i1+1),np.arange(j0,j1+1),indexing="ij");u=((U-a[0])*e[1]-(V-a[1])*e[0])/det;v=(d[0]*(V-a[1])-d[1]*(U-a[0]))/det;mask=(u>=-1e-8)&(v>=-1e-8)&(u+v<=1+1e-8);x=P[tri[0],0]+u*(P[tri[1],0]-P[tri[0],0])+v*(P[tri[2],0]-P[tri[0],0]);A=mn[i0:i1+1,j0:j1+1];B=mx[i0:i1+1,j0:j1+1];A[mask]=np.minimum(A[mask],x[mask]);B[mask]=np.maximum(B[mask],x[mask])
 return mn,mx
def check(path,res=420):
 raw=Path(path).read_bytes();P,T,j=geometry(raw);counts=[sum(j["accessors"][p["attributes"]["POSITION"]]["count"] for p in m["primitives"]) for m in j["meshes"]]
 if len(counts)!=4:raise ValueError("four authored parts required")
 split=sum(counts[:2]);A=P[:split];B=P[split:];TA=T[np.all(T<split,axis=1)];TB=T[np.all(T>=split,axis=1)]-split;extent=(P[:,1:].min(0),P[:,1:].max(0));a0,a1=intervals(A,TA,extent,res);b0,b1=intervals(B,TB,extent,res);both=np.isfinite(a0)&np.isfinite(b0)
 gaps=np.maximum(a0[both]-b1[both],b0[both]-a1[both])
 return {"sample_grid":res,"broad_overlap_samples":int(both.sum()),"sampled_interval_overlap_count":int((gaps<=0).sum()),"minimum_sampled_separation_m":float(gaps.min()),"note":"Conservative sampled depth intervals include own shaft/vane union. No continuous collision/print proof."}
if __name__=="__main__":print(json.dumps(check(sys.argv[1])))
