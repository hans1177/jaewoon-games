#!/usr/bin/env python3
"""Review-only deterministic reduction of source-labelled boundary seam thickness."""
import argparse, hashlib, json, math, struct, time
from pathlib import Path
from prepare_planks import unpack,array,comps,expect

SOURCE="7d7695f2a19f54d7366af8b63c7883536b8ee167"
TARGET="caravel_hull_seam"
def sub(a,b):return tuple(x-y for x,y in zip(a,b))
def dot(a,b):return sum(x*y for x,y in zip(a,b))
def cross(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
def mean(v):return tuple(sum(a[k] for a in v)/len(v) for k in range(3))
def unit(v):
    n=math.sqrt(dot(v,v));expect(n>1e-9,"degenerate normal");return tuple(x/n for x in v)
def pack(d,raw):
    js=json.dumps(d,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*((-len(js))%4)
    return struct.pack("<4sII",b"glTF",2,28+len(js)+len(raw))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(raw),b"BIN\0")+raw
def bake(src):
    start=time.perf_counter()
    expect(hashlib.sha1(b"blob "+str(len(src)).encode()+b"\0"+src).hexdigest()==SOURCE,"unreviewed exact candidate")
    d,raw=unpack(src);before=json.loads(json.dumps(d));buf=bytearray(raw)
    nodes={n["name"]:n for n in d["nodes"] if "mesh" in n}
    def get(name):
        p=d["meshes"][nodes[name]["mesh"]]["primitives"][0]
        return p,array(d,raw,p["attributes"]["POSITION"]),[a[0] for a in array(d,raw,p["indices"])]
    sides=[]
    for name in ("caravel_hull_hull","caravel_hull_hull2"):
        _,pos,ids=get(name);expect(len(pos)==456 and len(ids)==448*3,"unexpected shell")
        normals=[[] for _ in pos]
        for j in range(0,len(ids),3):
            a,b,c=ids[j:j+3];v=unit(cross(sub(pos[b],pos[a]),sub(pos[c],pos[a])))
            if v[2]*pos[a][2]<0:v=tuple(-x for x in v)
            for i in (a,b,c):normals[i].append(v)
        sides.append((pos,[unit(mean(v)) for v in normals]))
    p,pos,ids=get(TARGET);expect(d["materials"][p["material"]]["name"]=="seam","material identity")
    expect(len(pos)==7344 and len(ids)==11840*3,"unexpected seam")
    parts=list(comps(len(pos),ids));expect(len(parts)==712 and sum(len(c)==12 for c in parts)==112 and sum(len(c)==10 for c in parts)==600,"unexpected seam components")
    a=d["accessors"][p["attributes"]["POSITION"]];v=d["bufferViews"][a["bufferView"]]
    expect(a["componentType"]==5126 and a["type"]=="VEC3" and "byteStride" not in v,"unsupported source accessor")
    off=v.get("byteOffset",0)+a.get("byteOffset",0)
    new=list(pos); changed=set(); centers=[]; r0=[];r1=[];bounds0=[];bounds1=[];center_error=[];interface_count=0
    for c in parts:
        if len(c)!=12:continue
        expect(c==list(range(c[0],c[0]+12)),"unverified ring packing")
        for ids6 in (c[:6],c[6:]):
            ring=[pos[i] for i in ids6];center=mean(ring)
            near=[]
            for q,normals in sides:
                j=min(range(len(q)),key=lambda k:math.dist(q[k],center));err=math.dist(q[j],center)
                expect(err<2e-6,"ring not attached to both shell strip boundaries")
                center_error.append(err);near.append(normals[j])
            normal=unit(mean(near))
            signed0=[dot(sub(p,center),normal) for p in ring]
            expect(min(signed0)<-.02 and max(signed0)>.02,"ring does not cross shared shell tangent")
            for i in ids6:
                radius=math.dist(pos[i],center);expect(abs(radius-.154)<2e-6,"unverified oversize radius")
                r0.append(radius);new[i]=tuple(center[k]+.5*(pos[i][k]-center[k]) for k in range(3))
                packed=struct.pack("<3f",*new[i]);new[i]=struct.unpack("<3f",packed)
                buf[off+12*i:off+12*i+12]=packed;changed.add(i);r1.append(math.dist(new[i],center))
            newcenter=mean([new[i] for i in ids6]);expect(math.dist(newcenter,center)<2e-6,"moved seam attachment")
            signed1=[dot(sub(new[i],center),normal) for i in ids6]
            expect(min(signed1)<-.01 and max(signed1)>.01,"lost shell interface")
            expect(all(abs(b-.5*a)<2e-6 for a,b in zip(signed0,signed1)),"changed contact side")
            centers.append((center,newcenter));bounds0.append([min(signed0),max(signed0)]);bounds1.append([min(signed1),max(signed1)]);interface_count+=1
    expect(len(changed)==1344 and interface_count==224,"coverage")
    for i in range(len(pos)):
        if i not in changed:expect(new[i]==pos[i],"modified other seam part")
    allowed=set(k for i in changed for k in range(off+12*i,off+12*i+12))
    changed_bytes=sum(a!=b for a,b in zip(raw,buf))
    expect(all(a==b or i in allowed for i,(a,b) in enumerate(zip(raw,buf))),"changed other mesh bytes")
    for key,fn in [("min",min),("max",max)]:a[key]=[fn(p[k] for p in new) for k in range(3)]
    restored=json.loads(json.dumps(d));restored["accessors"][p["attributes"]["POSITION"]]=before["accessors"][p["attributes"]["POSITION"]]
    expect(restored==before,"changed other metadata")
    out=pack(d,buf)
    return out,{"status":"HOLD review-only; internal ribs remain separate","source_sha256":hashlib.sha256(src).hexdigest(),"output_sha256":hashlib.sha256(out).hexdigest(),"source_bytes":len(src),"output_bytes":len(out),"seam_components_total":len(parts),"verified_components_corrected":112,"other_components_unchanged":600,"changed_seam_vertices":len(changed),"unchanged_seam_vertices":len(pos)-len(changed),"index_triangles_unchanged":len(ids)//3,"other_meshes_unchanged":len(d["meshes"])-1,"changed_bin_bytes":changed_bytes,"untouched_bin_bytes":len(raw)-changed_bytes,"ring_centers_both_shells":224,"max_original_center_to_shell_vertex":max(center_error),"max_corrected_center_displacement":max(math.dist(a,b) for a,b in centers),"radius_before_range":[min(r0),max(r0)],"radius_after_range":[min(r1),max(r1)],"shell_tangent_interface_crossing_rings":interface_count,"interface_signed_extent_before":[min(a[0] for a in bounds0),max(a[1] for a in bounds0)],"interface_signed_extent_after":[min(a[0] for a in bounds1),max(a[1] for a in bounds1)],"seam_bounds_before":[before["accessors"][p["attributes"]["POSITION"]]["min"],before["accessors"][p["attributes"]["POSITION"]]["max"]],"seam_bounds_after":[a["min"],a["max"]],"seconds":time.perf_counter()-start}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("output",type=Path);p.add_argument("receipt",type=Path);a=p.parse_args()
    expect(a.source.resolve()!=a.output.resolve(),"refuse overwrite")
    out,receipt=bake(a.source.read_bytes());a.output.write_bytes(out);a.receipt.write_text(json.dumps(receipt,indent=2)+"\n");print(json.dumps(receipt,indent=2))
