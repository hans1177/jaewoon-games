#!/usr/bin/env python3
"""Exact texture-only proof transfer for the same persisted dolphin lineage.
No pose recheck when every motion-relevant byte and structure is unchanged.
"""
import hashlib,json,struct
from pathlib import Path
MAX=8*1024*1024
def sha(b):return hashlib.sha256(b).hexdigest()
def parse(path):
    p=Path(path)
    if p.is_symlink() or not p.is_file() or not 20<p.stat().st_size<=MAX:raise ValueError("unsafe GLB input")
    raw=p.read_bytes()
    if struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("invalid GLB")
    n,k=struct.unpack_from("<I4s",raw,12)
    if k!=b"JSON" or 20+n+8>len(raw):raise ValueError("invalid GLB JSON")
    d=json.loads(raw[20:20+n]);bs,bk=struct.unpack_from("<I4s",raw,20+n)
    if bk!=b"BIN\0" or 28+n+bs!=len(raw):raise ValueError("invalid GLB BIN")
    binary=raw[28+n:];buffers=d.get("buffers",[])
    if len(buffers)!=1 or buffers[0].get("uri") is not None or not 0<buffers[0].get("byteLength",0)<=len(binary):raise ValueError("unsupported external or multi-buffer GLB")
    views=d.get("bufferViews",[]);images=d.get("images",[])
    image_views={x.get("bufferView") for x in images}
    if not images or None in image_views or len(image_views)!=len(images) or not all(type(i)==int and 0<=i<len(views) for i in image_views):raise ValueError("invalid embedded image views")
    if any(x.get("uri") is not None or x.get("mimeType") not in ("image/png","image/jpeg") for x in images):raise ValueError("unexpected embedded image format")
    for a in d.get("accessors",[]):
        if "sparse" in a or a.get("bufferView") in image_views or a.get("bufferView") is None:raise ValueError("image-backed or sparse accessor unsupported")
    spans=[];parts={}
    for i,v in enumerate(views):
        off=v.get("byteOffset",0);length=v.get("byteLength")
        if (v.get("buffer",0)!=0 or type(off)!=int or type(length)!=int or off<0 or length<=0 or off+length>buffers[0]["byteLength"]):
            raise ValueError("invalid GLB view")
        spans.append((off,off+length,i));parts[i]=binary[off:off+length]
    spans.sort()
    if any(a[1]>b[0] for a,b in zip(spans,spans[1:])):raise ValueError("overlapping GLB buffer views")
    # Only independently encoded image payloads, their offsets/lengths, and
    # total packed buffer length may differ. All other JSON structure is exact.
    skeleton=json.loads(json.dumps(d));skeleton["buffers"][0].pop("byteLength",None)
    for i,v in enumerate(skeleton["bufferViews"]):
        v.pop("byteOffset",None)
        if i in image_views:v.pop("byteLength",None)
    return {"sha":sha(raw),"normalized_structure":skeleton,"parts":parts,"images":image_views}
def compare(before,after):
    a,b=parse(before),parse(after)
    if a["sha"]==b["sha"]:raise ValueError("not a texture revision")
    if a["normalized_structure"]!=b["normalized_structure"] or a["images"]!=b["images"] or set(a["parts"])!=set(b["parts"]):raise ValueError("non-texture GLB structure changed")
    unchanged=sorted(i for i in a["parts"] if i not in a["images"])
    if any(a["parts"][i]!=b["parts"][i] for i in unchanged):raise ValueError("non-image buffer bytes changed")
    changed=[i for i in sorted(a["images"]) if a["parts"][i]!=b["parts"][i]]
    if not changed:raise ValueError("no embedded texture payload change")
    proof={"baseline_sha256":a["sha"],"candidate_sha256":b["sha"],"normalized_structure_sha256":sha(json.dumps(a["normalized_structure"],sort_keys=True,separators=(",",":")).encode()),
        "non_image_buffer_views":len(unchanged),"non_image_buffer_views_sha256":sha(json.dumps([(i,sha(a["parts"][i])) for i in unchanged],separators=(",",":")).encode()),
        "changed_image_views":[{"index":i,"baseline_sha256":sha(a["parts"][i]),"candidate_sha256":sha(b["parts"][i])} for i in changed],
        "exact_non_image_bytes":True,"exact_mesh_rig_animation_material_structure":True,
        "physical_scan_verified":False,"visual_approval":False,"production_activation":False}
    return proof
