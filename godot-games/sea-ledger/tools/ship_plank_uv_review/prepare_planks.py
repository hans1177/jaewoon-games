#!/usr/bin/env python3
"""Exact reviewed caravel side-board UV stage; no live asset modification."""
import argparse, hashlib, json, math, struct, time
from pathlib import Path

GIT_SOURCE = "eacda27bd2e8c7046d3fa5e2d6f65612f6f99895"
TARGETS = {"caravel_hull_hull": "hull", "caravel_hull_hull2": "hull2"}
def expect(ok, msg):
    if not ok: raise ValueError(msg)
def unpack(b):
    size, tag = struct.unpack_from("<I4s", b, 12)
    expect(b[:4]==b"glTF" and tag==b"JSON", "GLB header")
    d=json.loads(b[20:20+size])
    n,tag=struct.unpack_from("<I4s",b,20+size)
    expect(tag==b"BIN\0", "GLB BIN")
    return d,b[28+size:28+size+n]
def array(d,b,i):
    a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]]
    n={"SCALAR":1,"VEC3":3}[a["type"]]
    fmt={5126:"f",5123:"H",5125:"I"}[a["componentType"]]
    expect("byteStride" not in v and "sparse" not in a, "non-packed source")
    return list(struct.iter_unpack("<"+fmt*n,b[v.get("byteOffset",0)+a.get("byteOffset",0):][:a["count"]*n*struct.calcsize(fmt)]))
def comps(n, ids):
    adj=[set() for _ in range(n)]
    for i in range(0,len(ids),3):
        t=ids[i:i+3]
        for j in t: adj[j].update(t)
    done=set()
    for i in range(n):
        if i in done:continue
        todo=[i];done.add(i);c=[]
        while todo:
            q=todo.pop();c.append(q)
            for k in adj[q]:
                if k not in done:done.add(k);todo.append(k)
        yield sorted(c)
def append_uv(d, buf, values, semantic="VEC2"):
    while len(buf)%4:buf.append(0)
    off=len(buf); packed=b"".join(struct.pack("<"+"f"*len(p),*p) for p in values);buf.extend(packed)
    v=len(d["bufferViews"]);d["bufferViews"].append({"buffer":0,"byteOffset":off,"byteLength":len(packed),"target":34962})
    a=len(d["accessors"]);d["accessors"].append({"bufferView":v,"componentType":5126,"count":len(values),"type":semantic})
    return a
def bake(src):
    start=time.perf_counter(); expect(hashlib.sha1(b"blob "+str(len(src)).encode()+b"\0"+src).hexdigest()==GIT_SOURCE, "unreviewed source")
    d,raw=unpack(src);buf=bytearray(raw); before=json.loads(json.dumps(d))
    result=[]
    for node in d["nodes"]:
        name=node.get("name")
        if name not in TARGETS:continue
        p=d["meshes"][node["mesh"]]["primitives"][0]
        expect(set(p["attributes"])=={"POSITION"}, "existing UV/attribute conflict")
        expect(d["materials"][p["material"]]["name"]==TARGETS[name],"material mismatch")
        pos=array(d,raw,p["attributes"]["POSITION"]); ids=[a[0] for a in array(d,raw,p["indices"])]
        parts=list(comps(len(pos),ids));expect(len(parts)==4,"strip count")
        uv=[None]*len(pos); stats=[]
        for k,part in enumerate(parts):
            stations={}
            for i in part:stations.setdefault(pos[i][0],[]).append(i)
            expect(len(part)==114 and len(stations)==57 and all(len(v)==2 for v in stations.values()),"strip station topology")
            expect(all(pos[i][2]>0 for i in part) or all(pos[i][2]<0 for i in part),"cross-center strip")
            dist=0.;prev=None; widths=[]
            for x,pair in sorted(stations.items()):
                lo,hi=sorted(pair,key=lambda i:pos[i][1])
                expect(pos[hi][1]>pos[lo][1],"cross-strip ordering")
                c=tuple((pos[lo][j]+pos[hi][j])*0.5 for j in range(3))
                if prev is not None:dist+=math.dist(prev,c)
                prev=c;widths.append(math.dist(pos[lo],pos[hi]))
                # longitudinal metric repetitions, transverse UV exactly at physical strip edges
                u=dist/8.0+k*0.371
                uv[lo]=(u,0.);uv[hi]=(u,1.)
            stats.append({"component":k,"stations":57,"longitudinal_m":round(dist,5),"width_m_min":round(min(widths),5),"width_m_max":round(max(widths),5)})
        expect(all(u is not None for u in uv),"UV incomplete")
        # all triangles in the original geometry must have nonzero UV area
        area=[]
        for j in range(0,len(ids),3):
            a,b,c=[uv[i] for i in ids[j:j+3]]
            area.append(abs((b[0]-a[0])*(c[1]-a[1])-(b[1]-a[1])*(c[0]-a[0]))*.5)
        expect(min(area)>1e-7,"UV-degenerate triangle")
        # Derive smooth native normals and tangent frame directly from unchanged triangles.
        def sub(a,b):return tuple(x-y for x,y in zip(a,b))
        def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
        def unit(a):
            n=math.sqrt(sum(x*x for x in a));expect(n>1e-10,"invalid frame");return tuple(x/n for x in a)
        def dot(a,b):return sum(x*y for x,y in zip(a,b))
        norms=[[0.]*3 for _ in pos];tans=[[0.]*3 for _ in pos];bits=[[0.]*3 for _ in pos]
        for j in range(0,len(ids),3):
            a,b,c=ids[j:j+3]; e1=sub(pos[b],pos[a]);e2=sub(pos[c],pos[a])
            t1=sub(uv[b],uv[a]);t2=sub(uv[c],uv[a]);det=t1[0]*t2[1]-t2[0]*t1[1]
            nn=cross(e1,e2)
            tt=tuple((e1[k]*t2[1]-e2[k]*t1[1])/det for k in range(3))
            bb=tuple((e2[k]*t1[0]-e1[k]*t2[0])/det for k in range(3))
            for i in (a,b,c):
                for k in range(3):norms[i][k]+=nn[k];tans[i][k]+=tt[k];bits[i][k]+=bb[k]
        normals=[unit(n) for n in norms];tangents=[]
        for n,t,b in zip(normals,tans,bits):
            t=unit(tuple(t[k]-n[k]*dot(n,t) for k in range(3)))
            expect(abs(dot(n,t))<1e-7,"nonorthogonal tangent")
            tangents.append((*t,1. if dot(cross(n,t),b)>0 else -1.))
        p["attributes"]["TEXCOORD_0"]=append_uv(d,buf,uv)
        p["attributes"]["NORMAL"]=append_uv(d,buf,normals,"VEC3")
        p["attributes"]["TANGENT"]=append_uv(d,buf,tangents,"VEC4")
        result.append({"node":name,"source_mesh":node["mesh"],"vertices":len(pos),"triangles":len(ids)//3,"minimum_uv_triangle_area":min(area),"strips":stats})
    expect(len(result)==2,"missing hull surface")
    # Prove original BIN byte-for-byte and all original mesh metadata unchanged after undoing UV additions.
    after=json.loads(json.dumps(d))
    for row in result:
        for a in ("TEXCOORD_0","NORMAL","TANGENT"):del after["meshes"][row["source_mesh"]]["primitives"][0]["attributes"][a]
    after["accessors"]=after["accessors"][:len(before["accessors"])]
    after["bufferViews"]=after["bufferViews"][:len(before["bufferViews"])]
    expect(after==before and bytes(buf[:len(raw)])==raw,"unexpected source change")
    d["buffers"][0]["byteLength"]=len(buf)
    js=json.dumps(d,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*((-len(js))%4)
    out=struct.pack("<4sII",b"glTF",2,12+8+len(js)+8+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\0")+buf
    return out,{"source_git_blob":GIT_SOURCE,"source_sha256":hashlib.sha256(src).hexdigest(),"output_sha256":hashlib.sha256(out).hexdigest(),"input_bytes":len(src),"output_bytes":len(out),"original_bin_preserved_bytes":len(raw),"source_meshes":len(d["meshes"]),"new_uv_vertices":sum(x["vertices"] for x in result),"geometry_changes":0,"source_material_changes":0,"added_normals_and_tangents":912,"source_other_attributes_changes":0,"strip_details":result,"seconds":round(time.perf_counter()-start,5),"status":"HOLD no native verification or material application"}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path);p.add_argument("receipt",type=Path);a=p.parse_args()
    expect(a.source.resolve()!=a.output.resolve(),"refuse overwrite original")
    out,receipt=bake(a.source.read_bytes());a.output.write_bytes(out);a.receipt.write_text(json.dumps(receipt,ensure_ascii=False,indent=2)+"\n")
    print(json.dumps(receipt,indent=2))
