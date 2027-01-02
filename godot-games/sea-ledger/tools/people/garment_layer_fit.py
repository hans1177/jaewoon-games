#!/usr/bin/env python3
"""Bounded pose-layer fit for exact source-specific garment. Review only.
Uses existing Vibe garment_fit surface, morph and skin mathematics.
No body inference, generic scale, runtime changes, or approval.
"""
from pathlib import Path
import argparse, hashlib, json, struct
import numpy as np
from scipy.spatial import cKDTree
from garment_fit import read_model, skin, comp, closest, posed_surface

# A new role requires a separately measured native profile, not inferred paths.
PROFILES = {
    "male_dockhand": {
        "source_sha256": "072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661",
        "garment_sha256": "392e06494867eb8e478217f1aaae585fd77c61fb2d6396fe81126260f0238685",
        "outer": "dockhand_vest", "under": "dockhand_shirt",
        "region_y": [1.03, 1.40], "cap_m": .004, "low_m": .002, "high_m": .018,
        "expected_vertices": 766, "expected_poses": 48,
        "pose_sha256": "31edf58aefcf9286a451b82c32c7341447f32ecf26f9d8e11f2da15f671c19ea",
    }
}
def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def require(cond, reason):
    if not cond: raise ValueError(reason)

def patch_position(source, out, name, positions):
    raw=source.read_bytes()
    magic,version,total=struct.unpack_from("<4sII",raw,0)
    require(magic==b'glTF' and version==2 and total==len(raw), "invalid GLB")
    jlen,jkind=struct.unpack_from("<I4s",raw,12)
    require(jkind==b'JSON', "invalid JSON chunk")
    j=json.loads(raw[20:20+jlen]); blen,bkind=struct.unpack_from("<I4s",raw,20+jlen)
    require(bkind==b'BIN\0' and 28+jlen+blen==len(raw), "invalid BIN chunk")
    binary=bytearray(raw[28+jlen:])
    node=next(n for n in j["nodes"] if n.get("name")==name)
    mesh=j["meshes"][node["mesh"]]; require(len(mesh["primitives"])==1,"unsupported multi-primitive")
    ai=mesh["primitives"][0]["attributes"]["POSITION"]; a=j["accessors"][ai]
    require(a["type"]=="VEC3" and a["componentType"]==5126 and "sparse" not in a,"unsupported position")
    require(sum(p["attributes"].get("POSITION")==ai for m in j["meshes"] for p in m["primitives"])==1,"shared position accessor")
    view=j["bufferViews"][a["bufferView"]]
    require(view.get("byteStride",12)==12 and positions.shape==(a["count"],3),"invalid position size")
    require(sum(v.get("bufferView")==a["bufferView"] for v in j["accessors"])==1,"shared position buffer")
    off=view.get("byteOffset",0)+a.get("byteOffset",0)
    buf=np.asarray(positions,dtype="<f4").tobytes()
    require(off>=0 and off+len(buf)<=len(binary),"invalid offset")
    binary[off:off+len(buf)]=buf
    a["min"]=np.min(positions,axis=0).astype(float).tolist();a["max"]=np.max(positions,axis=0).astype(float).tolist()
    js=json.dumps(j,separators=(",",":"),ensure_ascii=False).encode()
    js+=b' '*((-len(js))%4)
    # Only original POSITION bytes and its bounds change. Relative morph deltas, UV,
    # skin/weights, normals, indices, materials and every other buffer are preserved.
    result=struct.pack("<4sII",b'glTF',2,12+8+len(js)+8+len(binary))+struct.pack("<I4s",len(js),b'JSON')+js+struct.pack("<I4s",len(binary),b'BIN\0')+binary
    out.write_bytes(result)
    return {"position_accessor":ai,"byte_offset_bin":off,"position_bytes":len(buf),"changed_buffer_bytes":sum(a!=b for a,b in zip(raw[28+jlen:],binary))}

def fit(source, garment, pose_path, output, profile):
    p=PROFILES[profile]
    require(sha(source)==p["source_sha256"],"source rig hash mismatch")
    require(sha(garment)==p["garment_sha256"],"source garment hash mismatch")
    require(sha(pose_path)==p["pose_sha256"],"exact native pose hash mismatch")
    poses=json.loads(pose_path.read_text())
    expected={(k,c,t) for k in ["normal","thin","heavy"] for c in ["idle","walk","run","hammer"] for t in [.12,.35,.60,.85]}
    require(len(poses)==p["expected_poses"] and {(x["kind"],x["clip"],x["phase"]) for x in poses}==expected,"invalid native pose roster")
    require(all(x["sex"]=="m" and np.asarray(x["matrices"]).shape==(69,4,3) and np.isfinite(x["matrices"]).all() for x in poses),"invalid native matrices")
    candidate=read_model(garment); outer=candidate(p["outer"]); under=candidate(p["under"])
    ids=np.where((outer["v"][:,1]>p["region_y"][0])&(outer["v"][:,1]<p["region_y"][1]))[0]
    require(len(ids)==p["expected_vertices"],"unexpected source region topology")
    rows=[]
    for pose in poses:
        points,J=skin(outer,pose); tri,N=posed_surface(under,pose)
        d,n=closest(points[ids],tri,N);g=np.einsum("vij,vi->vj",J[ids],n)
        rows.append((d,g,points[ids],J[ids],tri,N))
    D=np.stack([r[0] for r in rows]);G=np.stack([r[1] for r in rows])
    require(np.isfinite(D).all() and np.isfinite(G).all(),"invalid surface")
    _,inv,_=comp(outer); neigh=cKDTree(outer["v"][ids]).query(outer["v"][ids],k=12)[1]
    delta=np.zeros((len(ids),3))
    for _ in range(28):
        now=D+np.einsum("pvi,vi->pv",G,delta)
        err=np.maximum(p["low_m"]-now,0)-np.maximum(now-p["high_m"],0)
        ix=np.argmax(abs(err),axis=0);r=err[ix,np.arange(len(ids))]
        grad=G[ix,np.arange(len(ids))]
        delta+=r[:,None]*grad/np.maximum(np.sum(grad*grad,axis=1,keepdims=True),.2)*.55
        delta=.72*delta+.28*delta[neigh].mean(1)
        mag=np.linalg.norm(delta,axis=1,keepdims=True);delta*=np.minimum(1,p["cap_m"]/np.maximum(mag,1e-9))
    for a in np.unique(inv[ids]):
        z=inv[ids]==a;delta[z]=delta[z].mean(0)
    def distances(v):
        return np.stack([closest(points+np.einsum("vij,vj->vi",J,v),tri,N)[0] for _,_,points,J,tri,N in rows])
    A=distances(delta)
    # Freeze every bad vertex globally and all its welded twins. If a twin is
    # outside the selected region, freeze that group too; no seam tearing.
    bad=np.any(((A<-.002)&(D>=-.002))|((A>.020)&(D<=.020)),axis=0)
    badgroups=set(inv[ids[bad]])|{a for a in np.unique(inv[ids]) if np.sum(inv==a)!=np.sum(inv[ids]==a)}
    delta[np.isin(inv[ids],list(badgroups))]=0
    A=distances(delta)
    # Verify actual float32 candidate, not just double precision proposal.
    proposed=outer["v"].copy();proposed[ids]=(proposed[ids]+delta).astype(np.float32)
    actual_delta=proposed[ids].astype(float)-outer["v"][ids].astype(float)
    A=distances(actual_delta)
    new_bad=int(((A<-.002)&(D>=-.002)).sum())
    new_high=int(((A>.020)&(D<=.020)).sum())
    require(new_bad==0 and new_high==0 and (A<-.002).sum()<(D<-.002).sum() and (A>.020).sum()<(D>.020).sum(),"candidate regression or no improvement")
    require(np.linalg.norm(actual_delta,axis=1).max()<=p["cap_m"]+1e-6,"offset cap")
    output.mkdir(parents=True,exist_ok=True)
    name=output/"dockhand_concept_m_layer_fit_review.glb"
    diff=patch_position(garment,name,p["outer"],proposed)
    result={"status":"HOLD_REVIEW_ONLY","profile":profile,"source_sha256":sha(source),"garment_sha256":sha(garment),"pose_sha256":sha(pose_path),"candidate_sha256":sha(name),
            "pose_count":len(poses),"sample_count":int(D.size),"vertices":len(ids),"changed_vertices":int((np.linalg.norm(actual_delta,axis=1)>1e-6).sum()),"frozen_weld_groups":len(badgroups),
            "old_negative2mm":int((D<-.002).sum()),"new_negative2mm":int((A<-.002).sum()),"old_excess20mm":int((D>.020).sum()),"new_excess20mm":int((A>.020).sum()),"new_negative_samples":new_bad,"new_excess_samples":new_high,
            "old_min":float(D.min()),"new_min":float(A.min()),"old_max":float(D.max()),"new_max":float(A.max()),"max_offset":float(np.linalg.norm(actual_delta,axis=1).max()),"binary_delta":diff,
            "scope":"Existing vest vs existing shirt only; no lower-body skin, not exact collision, visual fit unapproved. Original unchanged. No runtime registration.","visual_approval":False,"production_activation":False,
            "offsets":[{"vertex":int(k),"delta":[float(v) for v in d]} for k,d in zip(ids,actual_delta) if np.linalg.norm(d)>1e-6]}
    (output/"dockhand_layer_fit_receipt.json").write_text(json.dumps(result,ensure_ascii=False,indent=1)+"\n")
    return result

def main():
    a=argparse.ArgumentParser();a.add_argument("--source",type=Path,required=True);a.add_argument("--garment",type=Path,required=True);a.add_argument("--poses",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--profile",choices=PROFILES,default="male_dockhand")
    x=a.parse_args();r=fit(x.source,x.garment,x.poses,x.output,x.profile);print(json.dumps({k:v for k,v in r.items() if k!="offsets"},sort_keys=True))
if __name__=="__main__": main()
