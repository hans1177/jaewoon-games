#!/usr/bin/env python3
"""Transfer only proven seam and lower support geometry corrections to exact cloth-stage asset."""
import argparse,hashlib,json,struct,time
from pathlib import Path
from prepare_planks import unpack,array,expect
from prepare_seam import pack
SOURCE="eacda27bd2e8c7046d3fa5e2d6f65612f6f99895"
REVIEW="e88a3f25eb426f488324fbdee37aa5f9eede1e5e"
REVIEW_BEFORE="7d7695f2a19f54d7366af8b63c7883536b8ee167"
def oid(x):return hashlib.sha1(b"blob "+str(len(x)).encode()+b"\0"+x).hexdigest()
def get(d,b,name):
    n=next(n for n in d["nodes"] if n.get("name")==name)
    p=d["meshes"][n["mesh"]]["primitives"][0]
    i=p["attributes"]["POSITION"];a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]]
    expect(a["componentType"]==5126 and a["type"]=="VEC3" and "byteStride" not in v,"unpacked source")
    return i,a,array(d,b,i),v.get("byteOffset",0)+a.get("byteOffset",0),array(d,b,p["indices"])
def bake(src,pre,post):
    expect(oid(src)==SOURCE and oid(pre)==REVIEW_BEFORE and oid(post)==REVIEW,"source hash mismatch")
    d,raw=unpack(src);d0,b0=unpack(pre);d1,b1=unpack(post);before=json.loads(json.dumps(d));buf=bytearray(raw)
    allowed=set();rows=[]
    for name,num in (("caravel_hull_seam",1344),("caravel_hull_darkwood",324)):
        i,a,v,off,ids=get(d,raw,name);_,_,q,_,ids0=get(d0,b0,name);_,a1,q1,_,ids1=get(d1,b1,name)
        expect(v==q and ids==ids0==ids1,"prior review changed source position/index")
        changed=[j for j,(x,y) in enumerate(zip(v,q1)) if x!=y]
        expect(len(changed)==num,"unreviewed changed vertices")
        for j in changed:
            if name.endswith("darkwood"):expect(v[j][:2]==q1[j][:2],"non-z rib edit")
            buf[off+12*j:off+12*j+12]=struct.pack("<3f",*q1[j])
            allowed.update(range(off+12*j,off+12*j+12))
        a["min"]=a1["min"];a["max"]=a1["max"]
        rows.append({"node":name,"changed_vertices":len(changed),"other_vertices_unchanged":len(v)-len(changed),"triangles_unchanged":len(ids)//3,"accessor":i})
    restored=json.loads(json.dumps(d))
    for row in rows:restored["accessors"][row["accessor"]]=before["accessors"][row["accessor"]]
    expect(restored==before and all(x==y or i in allowed for i,(x,y) in enumerate(zip(raw,buf))),"other geometry/material/UV/cloth changed")
    out=pack(d,buf);n=sum(x!=y for x,y in zip(raw,buf))
    return out,{"status":"review candidate: geometry-only; no HOLD material/UV transfer","source_git_blob":SOURCE,"source_sha256":hashlib.sha256(src).hexdigest(),"output_git_blob":oid(out),"output_sha256":hashlib.sha256(out).hexdigest(),"source_bytes":len(src),"output_bytes":len(out),"bin_changed_bytes":n,"bin_untouched_bytes":len(raw)-n,"positions_changed":rows,"other_meshes_unchanged":len(d["meshes"])-2,"no_new_uv_normals_tangent_textures":True}
if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("source",type=Path);p.add_argument("before_review",type=Path);p.add_argument("after_review",type=Path);p.add_argument("output",type=Path);p.add_argument("receipt",type=Path);a=p.parse_args();expect(a.source.resolve()!=a.output.resolve(),"refuse overwrite")
    out,r=bake(a.source.read_bytes(),a.before_review.read_bytes(),a.after_review.read_bytes());a.output.write_bytes(out);a.receipt.write_text(json.dumps(r,indent=2)+"\n");print(json.dumps(r,indent=2))
