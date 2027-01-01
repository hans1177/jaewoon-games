#!/usr/bin/env python3
"""Optional offline geometric review for original benign animal master GLBs.
No mesh generation/repair, no print instructions, no auto approval or activation.
"""
import argparse
from collections import Counter,defaultdict
import hashlib
import json
import math
from pathlib import Path
import struct

Q=1000000 # positions rounded to one micrometre (GLB model coordinates in metres)
EPS=1e-10
MAX_TRIANGLES=300000
MAX_PAIRS=250000
MAX_BROAD_COMPARISONS=2000000
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def ident(node):
    return ("matrix" not in node or node["matrix"]==[1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1]) and node.get("translation",[0,0,0])==[0,0,0] and node.get("rotation",[0,0,0,1])==[0,0,0,1] and node.get("scale",[1,1,1])==[1,1,1]
def read_mesh(path):
    raw=path.read_bytes()
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("invalid GLB v2")
    n,k=struct.unpack_from("<I4s",raw,12)
    if k!=b"JSON" or 28+n>len(raw):raise ValueError("invalid GLB JSON")
    j=json.loads(raw[20:20+n]);m,k=struct.unpack_from("<I4s",raw,20+n)
    if k!=b"BIN\x00" or 28+n+m>len(raw):raise ValueError("missing/invalid binary GLB")
    b=memoryview(raw)[28+n:28+n+m]
    def vals(ai):
        a=j["accessors"][ai];v=j["bufferViews"][a["bufferView"]]
        if a.get("sparse") or v.get("buffer",0)!=0:raise ValueError("sparse/external buffer not supported")
        c=struct.Struct("<"+{5121:"B",5123:"H",5125:"I",5126:"f"}[a["componentType"]]*{"SCALAR":1,"VEC3":3}[a["type"]])
        start=v.get("byteOffset",0)+a.get("byteOffset",0);stride=v.get("byteStride",c.size);count=a["count"]
        if start<0 or count<0 or stride<c.size or start+max(0,count-1)*stride+c.size>len(b):raise ValueError("invalid geometry accessor range")
        return [c.unpack_from(b,start+i*stride) for i in range(count)]
    static=not j.get("skins") and not j.get("animations")
    instances=Counter(n["mesh"] for n in j.get("nodes",[]) if "mesh" in n)
    identity=all(ident(n) for n in j.get("nodes",[])) and instances==Counter({i:1 for i in range(len(j.get("meshes",[])))})
    faces=[];normals=[];bad_normal=0
    for mesh in j["meshes"]:
        for pr in mesh["primitives"]:
            if pr.get("mode",4)!=4:raise ValueError("triangle meshes required")
            if pr.get("targets"):static=False
            pos=vals(pr["attributes"]["POSITION"]);normal=vals(pr["attributes"]["NORMAL"]) if "NORMAL" in pr["attributes"] else []
            if not all(math.isfinite(x) for p in pos for x in p):raise ValueError("nonfinite positions")
            bad_normal+=abs(len(normal)-len(pos))+sum(not all(math.isfinite(x) for x in v) or not .9<=dot(v,v)<=1.1 for v in normal)
            ids=[x[0] for x in vals(pr["indices"])] if "indices" in pr else list(range(len(pos)))
            if len(ids)%3 or any(i<0 or i>=len(pos) for i in ids):raise ValueError("invalid triangle indices")
            if len(faces)+len(ids)//3>MAX_TRIANGLES:raise ValueError("geometry exceeds bounded local master review triangle budget")
            for a in range(0,len(ids),3):
                ix=ids[a:a+3];faces.append(tuple(tuple(round(x*Q)/Q for x in pos[k]) for k in ix))
                normals.append(tuple(sum(normal[k][t] for k in ix)/3 for t in range(3)) if len(normal)==len(pos) else None)
    return faces,normals,static,identity,bad_normal,hashlib.sha256(raw).hexdigest()

def seg_hit(p,q,a,b,c):
    # Proper interior non-coplanar segment intersection; endpoint/coincident/tangent cases not claimed.
    d=sub(q,p);e1=sub(b,a);e2=sub(c,a);h=cross(d,e2);det=dot(e1,h)
    if abs(det)<EPS:return False
    inv=1/det;s=sub(p,a);u=dot(s,h)*inv
    if u<=EPS or u>=1-EPS:return False
    qv=cross(s,e1);v=dot(d,qv)*inv;t=dot(e2,qv)*inv
    return v>EPS and u+v<1-EPS and EPS<t<1-EPS

def overlaps(faces):
    bounds=[tuple((min(v[i] for v in f),max(v[i] for v in f)) for i in range(3)) for f in faces]
    order=sorted(range(len(faces)),key=lambda i:bounds[i][0][0]);active=[];pairs=hits=checked=0
    for i in order:
        b=bounds[i];active=[k for k in active if bounds[k][0][1]>=b[0][0]]
        for k in active:
            checked+=1
            if checked>MAX_BROAD_COMPARISONS:return hits,pairs,False,MAX_BROAD_COMPARISONS
            c=bounds[k]
            if any(b[d][1]<c[d][0] or c[d][1]<b[d][0] for d in (1,2)):continue
            if set(faces[i]) & set(faces[k]):continue # skip topologically adjacent/contact-sharing vertices
            pairs+=1
            if pairs>MAX_PAIRS:return hits,MAX_PAIRS,False,checked
            f,g=faces[i],faces[k]
            if any(seg_hit(f[t],f[(t+1)%3],*g) or seg_hit(g[t],g[(t+1)%3],*f) for t in range(3)):hits+=1
        active.append(i)
    return hits,pairs,True,checked

def measure(faces,normals):
    incidence=defaultdict(list);degenerate=opposite=0;valid=[];valid_normals=[]
    for f,n in zip(faces,normals):
        a,b,c=f;area=cross(sub(b,a),sub(c,a))
        if len(set(f))<3 or dot(area,area)<1e-28:degenerate+=1;continue
        if n is not None and dot(area,n)<-EPS:opposite+=1
        idx=len(valid);valid.append(f);valid_normals.append(n)
        for u,v in ((a,b),(b,c),(c,a)):
            e=tuple(sorted((u,v)));incidence[e].append((idx,1 if (u,v)==e else -1))
    boundary=sum(len(rows)==1 for rows in incidence.values());nonmanifold=sum(len(rows)>2 for rows in incidence.values());orientation=sum(len(rows)==2 and rows[0][1]==rows[1][1] for rows in incidence.values())
    # Connected components by welded shared edge, signed tetrahedral volume (only reliable for closed oriented shells).
    DS=list(range(len(valid)))
    def find(i):
        while DS[i]!=i:DS[i]=DS[DS[i]];i=DS[i]
        return i
    for rows in incidence.values():
        f0=rows[0][0]
        for idx,_ in rows[1:]:DS[find(idx)]=find(f0)
    volumes=defaultdict(float);shell_faces=Counter();shell_bad=Counter()
    for i,(a,b,c) in enumerate(valid):
        k=find(i);volumes[k]+=dot(a,cross(b,c))/6;shell_faces[k]+=1
    for rows in incidence.values():
        if len(rows)!=2 or rows[0][1]==rows[1][1]:shell_bad[find(rows[0][0])]+=1
    shells=[{"triangles":shell_faces[k],"signed_volume_m3":v,"closed_oriented_by_edge_scan":shell_bad[k]==0} for k,v in volumes.items()]
    hits,pairs,complete,broad=overlaps(valid)
    return {"triangles":len(faces),"valid_triangles":len(valid),"degenerate_faces":degenerate,
            "welded_boundary_edges":boundary,"welded_nonmanifold_edges":nonmanifold,"inconsistent_winding_edges":orientation,
            "face_normal_opposed_count":opposite,"shells":shells,"obvious_noncoplanar_intersection_pairs":hits,
            "intersection_candidate_pairs_tested":pairs,"broadphase_comparisons":broad,"bounded_intersection_scan_finished":complete,
            "intersection_scope":"nonadjacent proper segment/face intersections only; coplanar/tangent/contact sharing and nesting not ruled out",
            "thickness_measured":False,"weld_quantization_m":1/Q}

def review(path):
    f,n,static,identity,bad,sha=read_mesh(path)
    result=measure(f,n);issues=[]
    if not static:issues.append("articulated_or_morphing_game_mesh_not_static_master")
    if not identity:issues.append("unbaked_or_instanced_mesh_transform")
    if not result["valid_triangles"]:issues.append("empty_mesh")
    for k in ("degenerate_faces","welded_boundary_edges","welded_nonmanifold_edges","inconsistent_winding_edges","face_normal_opposed_count","obvious_noncoplanar_intersection_pairs"):
        if result[k]:issues.append(k)
    if bad:issues.append("invalid_or_missing_normals")
    if any(s["closed_oriented_by_edge_scan"] and s["signed_volume_m3"]<=0 for s in result["shells"]):
        issues.append("nonpositive_closed_shell_signed_volume")
    if not result["bounded_intersection_scan_finished"]:issues.append("intersection_scan_budget_exceeded")
    # Even a clean scan is not confirmation of printer suitability (thickness, self-intersection, physical process).
    return {"schema":"sea-ledger-godot-volume-review-v1","asset_sha256":sha,"static_candidate":static,"identity_mesh_instances":identity,
            "invalid_or_missing_normals":bad,"measurements":result,"issues":issues,
            "status":"HOLD" if issues else "TOPOLOGY_REVIEW_READY",
            "physical_printability_verified":False,"visual_approval":False,"production_activation":False}

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--asset",type=Path,required=True)
    p.add_argument("--domain",choices=["avian","animal"],required=True,help="benign original animal visual assets only")
    p.add_argument("--expected-sha256",required=True);p.add_argument("--out",type=Path,required=True)
    a=p.parse_args();asset=a.asset.resolve();out=a.out.resolve()
    if out.exists():raise SystemExit("new review report path only")
    if asset.suffix.lower()!=".glb" or not asset.is_file() or asset.stat().st_size>128*1024*1024:raise SystemExit("HOLD: GLB <=128MB required")
    if hashlib.sha256(asset.read_bytes()).hexdigest()!=a.expected_sha256:raise SystemExit("HOLD: exact input SHA mismatch")
    try:r=review(asset)
    except (ValueError,OSError,KeyError,TypeError,struct.error) as e:r={"schema":"sea-ledger-godot-volume-review-v1","status":"HOLD","reason":str(e),"physical_printability_verified":False,"visual_approval":False,"production_activation":False}
    r["domain"]=a.domain
    out.parent.mkdir(parents=True,exist_ok=True);out.write_text(json.dumps(r,indent=2)+"\n",encoding="utf-8");print(json.dumps(r,indent=2))
if __name__=="__main__":main()
