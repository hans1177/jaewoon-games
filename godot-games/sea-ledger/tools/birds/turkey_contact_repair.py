#!/usr/bin/env python3
"""Bounded native galliform gait ground-offset correction. No visual approval."""
import hashlib,json,math,struct
from pathlib import Path
TARGET="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
def digest(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def correct(source,dest,expected_sha,metric,proof):
    if source.resolve()==dest.resolve() or dest.exists() or source.is_symlink():raise ValueError("immutable distinct candidate required")
    if digest(source)!=expected_sha or proof.get("engine_sha256")!=TARGET or proof.get("status")!="HOLD_NATIVE43_MOTION_OR_IMPORT_WARNING":raise ValueError("exact native baseline required")
    if not proof.get("logs") or any(x.get("exit_code")!=0 for x in proof["logs"]):raise ValueError("native execution must have succeeded")
    if metric.get("joints")!=79 or set(metric.get("gait",{}))!={"Walk","Run"}:raise ValueError("exact galliform gait proof required")
    shifts={}
    for clip,g in metric["gait"].items():
        y=g["min_toe_y_m"];slide=g["max_adjacent_stance_slide_m"]
        if not all(math.isfinite(v) for v in (y,slide)) or y<-.005 or slide>.003:raise ValueError("gait requires different repair")
        if y<-.0005:shifts[clip]=max(0.,-.00015-y)
    if not shifts:return None
    raw=source.read_bytes();magic,version,total=struct.unpack_from("<III",raw)
    if magic!=0x46546C67 or version!=2 or total!=len(raw):raise ValueError("invalid GLB")
    n,typ=struct.unpack_from("<I4s",raw,12)
    if typ!=b"JSON":raise ValueError("expected JSON chunk")
    doc=json.loads(raw[20:20+n]);size,typ=struct.unpack_from("<I4s",raw,20+n)
    buf=bytearray(raw[28+n:])
    if typ!=b"BIN\0" or size!=len(buf):raise ValueError("expected one binary chunk")
    touched=[]
    for a in doc["animations"]:
        if a["name"] not in shifts:continue
        channels=[c for c in a["channels"] if c["target"]["path"]=="translation" and doc["nodes"][c["target"]["node"]]["name"]=="root"]
        if len(channels)!=1:raise ValueError("exact root translation track required")
        sampler=a["samplers"][channels[0]["sampler"]]
        if sampler.get("interpolation","LINEAR")!="LINEAR":raise ValueError("unsupported interpolation")
        idx=sampler["output"];acc=doc["accessors"][idx];view=doc["bufferViews"][acc["bufferView"]]
        if acc["componentType"]!=5126 or acc["type"]!="VEC3" or acc.get("sparse") or view.get("byteStride") or view.get("buffer")!=0 or acc.get("byteOffset",0):raise ValueError("expected packed float VEC3")
        if sum(s.get("output")==idx for aa in doc["animations"] for s in aa["samplers"])!=1:raise ValueError("shared track")
        if view["byteLength"]!=acc["count"]*12 or view.get("byteOffset",0)+view["byteLength"]>len(buf):raise ValueError("invalid track range")
        ys=[]
        for i in range(acc["count"]):
            off=view.get("byteOffset",0)+12*i+4;y=struct.unpack_from("<f",buf,off)[0]+shifts[a["name"]]
            struct.pack_into("<f",buf,off,y);ys.append(struct.unpack_from("<f",buf,off)[0])
        acc["min"][1]=min(ys);acc["max"][1]=max(ys);touched.append(a["name"])
    if set(touched)!=set(shifts):raise ValueError("missing gait tracks")
    js=json.dumps(doc,separators=(",",":"),ensure_ascii=False).encode();js+=b" "*(-len(js)%4)
    result=struct.pack("<III",magic,version,28+len(js)+len(buf))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(buf),b"BIN\0")+buf
    dest.parent.mkdir(parents=True,exist_ok=True)
    with dest.open("xb") as f:f.write(result)
    return {"source_sha256":expected_sha,"candidate_sha256":digest(dest),"root_shift_m":shifts,"scope":"EXACT_WALK_RUN_ROOT_TRANSLATION_ONLY","visual_approval":False,"production_activation":False}
