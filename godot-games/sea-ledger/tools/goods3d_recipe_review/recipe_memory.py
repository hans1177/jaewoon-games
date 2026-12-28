"""Read-only source-specific reviewed recipe selector. No model or history writes."""
import hashlib
import io
import json
import math
import re
from pathlib import Path
from PIL import Image

SCHEMA = "goods3d_reviewed_recipe_v1"
VIEWS = ("front", "left", "rear", "right")
PACKAGE_KEYS = {"python","pillow","numpy","scipy","torch","trimesh","xatlas","tsr_source_commit"}
CONTEXT_KEYS = {"good_id","source_sha256","mask_sha256","rgba_pixel_sha256","matte_method",
                "producer_git_blob","adapter_git_blob","model","generation","packages","package_profile_sha256"}
GEN_KEYS = {"mc_resolution","smooth","max_tris","texture_px","project","roughness_profile_sha256","hints_sha256"}

def digest_bytes(data):
    return hashlib.sha256(data).hexdigest()

def canonical(obj):
    return json.dumps(obj,ensure_ascii=False,sort_keys=True,separators=(",",":"),allow_nan=False).encode("utf-8")

def digest(obj):
    return digest_bytes(canonical(obj))

def hex_digest(s,n=64):
    return isinstance(s,str) and bool(re.fullmatch("[0-9a-f]{"+str(n)+"}",s))

def text(s):
    return isinstance(s,str) and bool(s.strip())

def exact_keys(d,keys):
    return isinstance(d,dict) and set(d)==set(keys)

def valid_context(c):
    if not exact_keys(c,CONTEXT_KEYS): return False
    if not isinstance(c["good_id"],str) or not re.fullmatch(r"[a-z0-9_]+",c["good_id"]): return False
    if not all(hex_digest(c[k]) for k in ("source_sha256","mask_sha256","rgba_pixel_sha256","package_profile_sha256")): return False
    if c["matte_method"] not in ("manual_alpha","border_near_white_4conn_v1"): return False
    if not all(hex_digest(c[k],40) for k in ("producer_git_blob","adapter_git_blob")): return False
    m=c["model"];g=c["generation"];p=c["packages"]
    if not exact_keys(m,{"id","weights_sha256","config_sha256"}) or not text(m["id"]) or not all(hex_digest(m[k]) for k in ("weights_sha256","config_sha256")): return False
    if not exact_keys(g,GEN_KEYS): return False
    if not all(type(g[k]) is int and g[k]>=0 for k in ("mc_resolution","smooth","max_tris","texture_px")): return False
    if g["mc_resolution"]<1 or g["max_tris"]<1 or type(g["project"]) is not bool: return False
    if not all(hex_digest(g[k]) for k in ("roughness_profile_sha256","hints_sha256")): return False
    if not exact_keys(p,PACKAGE_KEYS) or not all(text(v) for v in p.values()) or not hex_digest(p["tsr_source_commit"],40): return False
    return c["package_profile_sha256"]==digest(p)

def valid_recipe(r):
    # New RGB mode must not reintroduce largest-component backdrop stripping.
    return (exact_keys(r,{"fg","strip"}) and type(r["fg"]) in (float,int)
            and math.isfinite(r["fg"]) and 0.0<r["fg"]<=1.0 and r["strip"] is False)

def resolve_safe(root,name):
    if not isinstance(name,str) or not name or Path(name).is_absolute(): return None
    root=Path(root).resolve()
    p=(root/name).resolve()
    try:p.relative_to(root)
    except ValueError:return None
    return p if p.is_file() else None

def verified_bytes(root,ref):
    if not exact_keys(ref,{"path","sha256"}) or not hex_digest(ref["sha256"]):return None
    p=resolve_safe(root,ref["path"])
    if not p:return None
    try:data=p.read_bytes()
    except OSError:return None
    return data if digest_bytes(data)==ref["sha256"] else None

def verify_png(data,crop):
    if data is None:return False
    try:
        with Image.open(io.BytesIO(data)) as im:
            if im.format!="PNG":return False
            w,h=im.size
            if crop and (w,h)!=(192,192):return False
            if not crop and (w<192 or h<192):return False
            im.verify()
    except (OSError,ValueError):return False
    return True

def valid_glb(data):
    if data is None or len(data)<20 or data[:4]!=b'glTF' or int.from_bytes(data[4:8],'little')!=2 or int.from_bytes(data[8:12],'little')!=len(data):return False
    pos=12;doc=None;bin_size=0
    try:
        while pos<len(data):
            if pos+8>len(data):return False
            n=int.from_bytes(data[pos:pos+4],'little');kind=data[pos+4:pos+8];pos+=8
            if n%4 or pos+n>len(data):return False
            if kind==b'JSON' and doc is None:doc=json.loads(data[pos:pos+n].decode('utf-8'))
            elif kind==b'BIN\x00':bin_size=n
            pos+=n
        if not isinstance(doc,dict) or doc.get('asset',{}).get('version')!='2.0' or not doc.get('meshes') or not bin_size:return False
        accessors=doc.get('accessors',[]);views=doc.get('bufferViews',[])
        for mesh in doc['meshes']:
            for prim in mesh.get('primitives',[]):
                pi=prim.get('attributes',{}).get('POSITION')
                if type(pi) is not int or not 0<=pi<len(accessors):continue
                a=accessors[pi];vi=a.get('bufferView')
                if a.get('type')=='VEC3' and a.get('count',0)>=3 and type(vi) is int and 0<=vi<len(views):return True
    except (ValueError,TypeError,KeyError,AttributeError,UnicodeDecodeError):return False
    return False

def accepted_evidence(record,root,allow_fixture=False):
    """Human acceptance is explicit; verify evidence content hashes and formats.
    Hash checks do not prove semantic visual quality or that an actor truly rendered
    a scene; the reviewer attestation and actual image inspection remain required."""
    if root is None:return False
    v=record.get("review")
    if not exact_keys(v,{"decision","reviewer","kind","engine_version","views","fixture_only"}):return False
    if v["decision"]!="ACCEPT" or not text(v["reviewer"]) or v["kind"]!="actual_native_four_view_192":return False
    if not text(v["engine_version"]) or type(v["fixture_only"]) is not bool:return False
    if v["fixture_only"] and not allow_fixture:return False
    candidate=verified_bytes(root,record.get("candidate_glb"))
    if not valid_glb(candidate):return False
    if not exact_keys(v["views"],VIEWS):return False
    hashes=[]
    for direction in VIEWS:
        a=v["views"][direction]
        if not exact_keys(a,{"decision","full","crop192"}) or a["decision"]!="ACCEPT":return False
        for k,crop in (("full",False),("crop192",True)):
            data=verified_bytes(root,a[k])
            if not verify_png(data,crop):return False
            hashes.append(a[k]["sha256"])
    # Reusing the same image for multiple angles is not four-view evidence.
    if len(set(hashes))!=8:return False
    return True

def select_recipe(context,records,evidence_root=None,*,allow_fixture=False):
    """Never mutates input/history. Return a single exact verified accepted recipe,
    or explicit HOLD. Distinct positives/conflicting review decisions do not pick
    a winner from scores or timestamps. Identical canonical receipt duplicates collapse."""
    if not valid_context(context):
        return {"status":"HOLD","reason":"invalid_or_incomplete_current_context","reused":False}
    hits={};negative=set();seen=set();stats={"input_records":0,"exact_context":0,"duplicates":0,"rejected":0}
    for r in records:
        stats["input_records"]+=1
        if not isinstance(r,dict) or r.get("schema")!=SCHEMA or not valid_context(r.get("context")) or r["context"]!=context:
            stats["rejected"]+=1;continue
        stats["exact_context"]+=1
        try:rid=digest(r)
        except (ValueError,TypeError):stats["rejected"]+=1;continue
        if rid in seen:
            stats["duplicates"]+=1;continue
        seen.add(rid)
        recipe=r.get("recipe")
        if not valid_recipe(recipe):
            stats["rejected"]+=1;continue
        key=digest(recipe)
        review=r.get("review")
        # HOLD/FAIL/REJECT positives cannot override a negative for this same recipe.
        # An unrecognized or unverifiable receipt is not a usable positive.
        decision=review.get("decision") if isinstance(review,dict) else None
        if decision in ("HOLD","FAIL","REJECT"):
            negative.add(key);stats["rejected"]+=1;continue
        if not accepted_evidence(r,evidence_root,allow_fixture=allow_fixture):
            stats["rejected"]+=1;continue
        hits.setdefault(key,[]).append((rid,r))
    for key in negative:hits.pop(key,None)
    if len(hits)!=1:
        return {"status":"HOLD","reason":"no_exact_verified_positive" if not hits else "multiple_verified_recipes_review_required","reused":False,**stats}
    receipts=next(iter(hits.values()))
    # The same recipe may be reviewed for multiple outputs. Distinct output
    # bytes invalidate certainty; exact duplicates are already coalesced.
    if len({r["candidate_glb"]["sha256"] for _,r in receipts})!=1:
        return {"status":"HOLD","reason":"multiple_output_hashes_review_required","reused":False,**stats}
    rid,r=sorted(receipts,key=lambda x:x[0])[0]
    return {"status":"REVIEWED","reason":"exact_verified_positive","reused":True,
            "recipe":dict(r["recipe"]),"receipt_sha256":rid,"candidate_sha256":r["candidate_glb"]["sha256"],
            "fixture_only":r["review"]["fixture_only"],**stats}

if __name__=="__main__":
    import argparse
    p=argparse.ArgumentParser(description="Read-only exact-source recipe lookup. Never invokes producer.")
    p.add_argument("context");p.add_argument("records");p.add_argument("evidence_root")
    a=p.parse_args()
    context=json.loads(Path(a.context).read_text(encoding="utf-8"))
    records=json.loads(Path(a.records).read_text(encoding="utf-8"))
    if not isinstance(records,list):p.error("records must be a JSON list")
    print(json.dumps(select_recipe(context,records,a.evidence_root),indent=2))
