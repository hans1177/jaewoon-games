#!/usr/bin/env python3
"""Optional single-material cask roughness proof only; no live source/metadata write."""
import argparse, copy, hashlib, json, struct
from pathlib import Path

PROFILE = json.loads(Path(__file__).with_name("goods_package_profile.json").read_text())

def digest(b):
    return hashlib.sha256(b).hexdigest()

def git_blob(b):
    return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()

def profile_for(gid, source_art, sha):
    p = PROFILE["casks"].get(gid)
    if p and p["art"] == source_art and p["art_sha256"] == sha:
        return {"family":"barrel","roughness_baseline":0.8,"scope":"single material only; iron, wood and liquid roles not separated"}
    return None

def read_glb(raw):
    if len(raw)<28 or struct.unpack_from("<4sII",raw)!= (b"glTF",2,len(raw)):
        raise ValueError("invalid GLB container")
    jn,jt=struct.unpack_from("<I4s",raw,12)
    if jt!=b"JSON" or 20+jn+8>len(raw): raise ValueError("invalid JSON")
    bn,bt=struct.unpack_from("<I4s",raw,20+jn)
    if bt!=b"BIN\0" or 28+jn+bn!=len(raw): raise ValueError("extra/malformed chunks")
    return json.loads(raw[20:20+jn]), raw[28+jn:]

def make_candidate(gid, glb, meta, art, out):
    exact=PROFILE["verified_candidate_only"].get(gid)
    p=PROFILE["casks"].get(gid)
    if not exact or not p: raise ValueError("HOLD: no verified model candidate")
    glb,meta,art,out=map(Path,(glb,meta,art,out))
    if out.resolve() in [glb.resolve(),meta.resolve(),art.resolve()] or out.exists():
        raise ValueError("refuse overwrite; use a new private output")
    raw=glb.read_bytes(); mb=meta.read_bytes(); m=json.loads(mb)
    if digest(raw)!=exact["source_glb_sha256"] or git_blob(mb)!=p["metadata_git_blob"]:
        raise ValueError("HOLD: exact model/metadata hash mismatch")
    if m.get("good")!=gid or m.get("art")!=art.name or m.get("art_sha256")!=digest(art.read_bytes()) or not profile_for(gid,art.name,m["art_sha256"]):
        raise ValueError("HOLD: source art provenance mismatch")
    j,bin_data=read_glb(raw)
    mats=j.get("materials",[])
    if len(mats)!=1 or len(j.get("meshes",[]))!=1 or len(j["meshes"][0].get("primitives",[]))!=1 or j["meshes"][0]["primitives"][0].get("material")!=0:
        raise ValueError("HOLD: package has multiple roles/materials")
    pbr=mats[0].get("pbrMetallicRoughness",{})
    if "baseColorTexture" not in pbr or pbr.get("roughnessFactor")!=exact["before"] or "metallicRoughnessTexture" in pbr:
        raise ValueError("HOLD: material contract mismatch")
    original=copy.deepcopy(j)
    pbr["roughnessFactor"]=exact["after"]
    js=json.dumps(j,separators=(",",":"),ensure_ascii=True).encode()
    js+=b" "*(-len(js)%4)
    result=struct.pack("<4sII",b"glTF",2,28+len(js)+len(bin_data))+struct.pack("<I4s",len(js),b"JSON")+js+struct.pack("<I4s",len(bin_data),b"BIN\0")+bin_data
    rj,rb=read_glb(result)
    rj["materials"][0]["pbrMetallicRoughness"]["roughnessFactor"]=exact["before"]
    if rb!=bin_data or rj!=original: raise ValueError("non-roughness change detected")
    with out.open("xb") as f: f.write(result)
    return {"id":gid,"source_sha256":digest(raw),"candidate_sha256":digest(result),"art_sha256":m["art_sha256"],"metadata_git_blob":git_blob(mb),"bin_sha256":digest(bin_data),"bin_byte_equal":True,"all_other_json_equal":True,"roughness_before":exact["before"],"roughness_after":exact["after"],"status":"PRIVATE material-only candidate; not commercial or runtime approved"}

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("gid");p.add_argument("glb",type=Path);p.add_argument("meta",type=Path);p.add_argument("art",type=Path);p.add_argument("new_output",type=Path)
    a=p.parse_args();print(json.dumps(make_candidate(a.gid,a.glb,a.meta,a.art,a.new_output),indent=2))
