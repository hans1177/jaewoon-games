#!/usr/bin/env python3
"""Review-only lower internal rib fit against exact existing triangulated caravel shell."""
import argparse,hashlib,json,struct,time
from pathlib import Path
import numpy as np
from prepare_planks import unpack,array,comps,expect
from prepare_seam import pack
SOURCE="4fdf02c30679a04be9b4c54dceb985e046ba8962"
MARGIN=.025
def bake(src):
    start=time.perf_counter()
    expect(hashlib.sha1(b"blob "+str(len(src)).encode()+b"\0"+src).hexdigest()==SOURCE,"unreviewed seam-stage source")
    d,raw=unpack(src);before=json.loads(json.dumps(d));buf=bytearray(raw)
    nodes={n["name"]:n for n in d["nodes"] if "mesh" in n}
    def get(n):
        p=d["meshes"][nodes[n]["mesh"]]["primitives"][0]
        return p,np.array(array(d,raw,p["attributes"]["POSITION"])),np.array([a[0] for a in array(d,raw,p["indices"])]).reshape(-1,3)
    p,D,T=get("caravel_hull_darkwood");expect(d["materials"][p["material"]]["name"]=="darkwood","source material mismatch")
    expect(len(D)==900 and len(T)==1324,"source geometry mismatch")
    cs=list(comps(len(D),T.ravel().tolist()))
    expect(len(cs)==58 and sum(len(c)==114 for c in cs)==2 and sum(len(c)==12 for c in cs)==56,"source topology mismatch")
    # Both long shell strips with this material are explicitly protected. The two
    # planar end caps are also protected. Only the other internal support tubes.
    ribs=[c for c in cs if len(c)==12 and np.ptp(D[c],axis=0)[0]>.1]
    expect(len(ribs)==54,"unreviewed internal components")
    shell=[]
    for n in ("caravel_hull_hull","caravel_hull_hull2"):
        _,v,t=get(n);shell.extend(v[t])
    sel={i for c in cs if len(c)==114 for i in c}
    shell.extend(D[t] for t in T if all(i in sel for i in t))
    shell=np.array(shell);expect(len(shell)==1120,"shell face count")
    # Exact projected triangle intersections at (x,y), outermost signed z.
    # This is an actual side shell query; no AABB or guessed hull parabola.
    axes={}
    for side in (-1,1):
        tri=shell[np.all(shell[:,:,2]*side>0,axis=1)];a=tri[:,0];ab=tri[:,1]-a;ac=tri[:,2]-a;det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0];mask=abs(det)>1e-9
        axes[side]=(a,ab,ac,det,mask)
    def outside(p):
        sd=int(np.sign(p[2]));expect(sd!=0,"centerline rib")
        a,ab,ac,det,mask=axes[sd];ap=p-a
        u=np.zeros(len(a));v=u.copy()
        u[mask]=(ap[mask,0]*ac[mask,1]-ap[mask,1]*ac[mask,0])/det[mask]
        v[mask]=(ab[mask,0]*ap[mask,1]-ab[mask,1]*ap[mask,0])/det[mask]
        hit=mask&(u>=-1e-7)&(v>=-1e-7)&(u+v<=1+1e-7)
        if not hit.any():return None
        return abs(p[2])-max(sd*(a[hit,2]+u[hit]*ab[hit,2]+v[hit]*ac[hit,2]))
    P=D.copy();shifts=[];lower0=[];lower1=[];changed=set()
    for c in ribs:
        expect(c==list(range(c[0],c[0]+12)),"unverified ring indices");lo=c[:6];hi=c[6:]
        expect(D[lo,1].max()<D[hi,1].min()-3.,"not vertical support")
        expect(len(set(np.sign(D[c,2])))==1,"rib side")
        ds=[outside(D[i]) for i in lo];expect(all(x is not None for x in ds),"lower support outside shell query")
        lower0.extend(ds);shift=max(0,max(ds)+MARGIN);expect(0<shift<.46,"unreviewed displacement")
        # Rigid translate lower ring inward along z, not local scale or removal.
        # x/y, upper ring/attachments, topology and lower section shape preserved.
        P[lo,2]-=np.sign(D[lo,2])*shift;P[lo]=P[lo].astype(np.float32).astype(float)
        lower1.extend(outside(P[i]) for i in lo);changed.update(lo);shifts.append(shift)
        v0=D[lo]-D[lo].mean(0);v1=P[lo]-P[lo].mean(0)
        expect(np.max(abs(v0-v1))<2e-6,"deformed cross section")
        expect(np.array_equal(D[hi],P[hi]),"moved upper attachment")
    expect(len(changed)==324 and max(lower1)<-.02499 and min(shifts)>.24,"unexpected lower repair result")
    expect(np.array_equal(P[:,:2],D[:,:2]),"changed x or y")
    # 21 barycentric probes/triangle on original and corrected ribs; tangential
    # containment for lower 25%, middle 50%; upper support zone reported as-is.
    fields=[]
    for arr in (D,P):
        bins=[[],[],[]]
        for c in ribs:
            lower=D[c[:6],1].mean();upper=D[c[6:],1].mean()
            ts=[t for t in T if all(i in c for i in t)]
            for t in ts:
                for a in range(6):
                    for b in range(6-a):
                        w=np.array([a/5,b/5,1-(a+b)/5]);q=w@arr[t];o=outside(q)
                        if o is None:continue
                        y=(q[1]-lower)/(upper-lower);i=0 if y<.25 else (1 if y<.75 else 2);bins[i].append(o)
        fields.append([{"samples":len(x),"outside":int(sum(a>1e-5 for a in x)),"max_outside_m":float(max(x))} for x in bins])
    expect(fields[0][0]["outside"]>0 and fields[1][0]["outside"]==0 and fields[1][1]["outside"]==0,"lower sampled containment fails")
    a=d["accessors"][p["attributes"]["POSITION"]];v=d["bufferViews"][a["bufferView"]];expect(a["componentType"]==5126 and a["type"]=="VEC3" and "byteStride" not in v,"packed source")
    off=v.get("byteOffset",0)+a.get("byteOffset",0)
    for i in changed:buf[off+12*i:off+12*i+12]=struct.pack("<3f",*P[i])
    allowed=set(k for i in changed for k in range(off+12*i+8,off+12*i+12))
    expect(all(x==y or i in allowed for i,(x,y) in enumerate(zip(raw,buf))),"changed non-lower-z bytes")
    for key,fn in [("min",np.min),("max",np.max)]:a[key]=fn(P,axis=0).tolist()
    restored=json.loads(json.dumps(d));restored["accessors"][p["attributes"]["POSITION"]]=before["accessors"][p["attributes"]["POSITION"]];expect(restored==before,"unexpected metadata")
    out=pack(d,buf);changed_bytes=sum(x!=y for x,y in zip(raw,buf))
    rec={"status":"HOLD review-only; upper support geometry intentionally unchanged","source_git_blob":SOURCE,"source_sha256":hashlib.sha256(src).hexdigest(),"output_sha256":hashlib.sha256(out).hexdigest(),"source_bytes":len(src),"output_bytes":len(out),"rib_components":54,"protected_end_caps":2,"protected_same_material_shell_strips":2,"lower_ring_vertices_changed":324,"upper_ring_vertices_unchanged":324,"total_darkwood_vertices_unchanged_including_upper":576,"other_meshes_unchanged":len(d["meshes"])-1,"triangles_unchanged":len(T),"shell_triangles_queried":len(shell),"lower_outside_vertices_before":int(sum(x>0 for x in lower0)),"lower_outside_vertices_after":int(sum(x>0 for x in lower1)),"max_lower_outside_before":max(lower0),"max_lower_outside_after":max(lower1),"translation_inward_m_range":[min(shifts),max(shifts)],"samples_before":dict(zip(("lower25","middle50","upper25"),fields[0])),"samples_after":dict(zip(("lower25","middle50","upper25"),fields[1])),"changed_bin_bytes":changed_bytes,"untouched_bin_bytes":len(raw)-changed_bytes,"seconds":time.perf_counter()-start}
    return out,rec
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path);p.add_argument("receipt",type=Path);a=p.parse_args();expect(a.source.resolve()!=a.output.resolve(),"refuse overwrite")
    out,rec=bake(a.source.read_bytes());a.output.write_bytes(out);a.receipt.write_text(json.dumps(rec,indent=2)+"\n");print(json.dumps(rec,indent=2))
