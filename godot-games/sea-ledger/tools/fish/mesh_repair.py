"""Conservative local repair of procedural fish mesh parts before glTF export.

Repairs only deterministic numeric faults. Doesn't invent geometry, select
species, change anatomy, assign unknown positive bone weights, or override review.
No CI registration/publishing logic.
"""
import numpy as np

def repair_parts(parts, bone_count):
    result=[]; report={"degenerate_faces_removed":0,"nonunit_weight_rows_normalized":0,"zero_weight_joint_indices_cleaned":0,"invalid_normals_recomputed":0}
    for part in parts:
        name,p,t,n,u,jo,we,mat=part
        if not np.isfinite(p).all() or not np.isfinite(u).all():
            raise ValueError(f"{name}: nonfinite position or UV; regenerate anatomical profile")
        if len(t)==0 or np.min(t)<0 or np.max(t)>=len(p):
            raise ValueError(f"{name}: invalid mesh indices; regenerate topology")
        area=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1)
        keep=np.isfinite(area)&(area>1e-10)
        if not keep.all():
            report["degenerate_faces_removed"]+=int((~keep).sum())
            t=t[keep]
            if len(t)==0: raise ValueError(f"{name}: all faces invalid")
        if not np.isfinite(we).all() or (we<0).any():
            raise ValueError(f"{name}: unknown invalid joint weights")
        bad=(jo<0)|(jo>=bone_count)
        if (bad&(we>1e-8)).any(): raise ValueError(f"{name}: unknown positive joint weight")
        if bad.any():
            jo=jo.copy();jo[bad]=0;report["zero_weight_joint_indices_cleaned"]+=int(bad.sum())
        total=we.sum(axis=1)
        if (total<=1e-8).any():raise ValueError(f"{name}: missing skin assignment")
        wbad=np.abs(total-1)>1e-5
        if wbad.any():
            we=we.copy();we[wbad]/=total[wbad,None];report["nonunit_weight_rows_normalized"]+=int(wbad.sum())
        badn=~np.isfinite(n).all(1)|(np.linalg.norm(n,axis=1)<.9)
        if badn.any():
            nn=np.zeros_like(p);q=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
            for i in range(3):np.add.at(nn,t[:,i],q)
            length=np.linalg.norm(nn,axis=1)
            if (length[badn]<1e-10).any():raise ValueError(f"{name}: unrepairable isolated normal")
            n=n.copy();n[badn]=nn[badn]/length[badn,None];report["invalid_normals_recomputed"]+=int(badn.sum())
        result.append((name,p,t,n,u,jo,we,mat))
    return result,report
