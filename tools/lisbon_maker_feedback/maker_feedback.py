"""Optional exact-identity preflight for the current Lisbon skirt maker.
No canonical learning writes; no automatic production approval or registration.
"""
import argparse
import json
from pathlib import Path

from quality_feedback import (
    Scope, assert_hash, digest_obj, normalize, read_pin, sha,
    skirt_measurements, source_fingerprint,
)

RECIPE_ROLES = ("builder", "gait", "sync", "motion", "project", "measure")
MAX_FILE = 2_000_000

def file_hash(path):
    p = Path(path)
    if p.is_symlink() or not p.is_file() or p.stat().st_size > MAX_FILE:
        raise ValueError("expected bounded regular source file")
    return sha(p.read_bytes())

def rig_signature(gait):
    """Hash the actual 65-joint source rest signature, not the motion logic."""
    p = Path(gait)
    file_hash(p)
    data = p.read_text(encoding="utf-8")
    marker = "const FEMALE_REST_SIGNATURE := ["
    if data.count(marker) != 1:
        raise ValueError("exact measured rig signature missing")
    signature = data.split(marker, 1)[1].split("\n]", 1)[0]
    if signature.count('\n\t["') != 65:
        raise ValueError("expected 65 rest joints")
    return sha(signature.encode())

def source_identity(directory, manifest, manifest_sha):
    data=read_pin(manifest,manifest_sha)
    files=data["files"]
    if len(files)!=11 or len({x["file"] for x in files})!=11:
        raise ValueError("exact 11 source manifest entries required")
    return source_fingerprint(directory,{x["file"]:x["sha256"] for x in files})

def recipe_identity(files):
    """Use actual builder AND motion-controller bytes; equal GLBs may differ."""
    if set(files)!=set(RECIPE_ROLES):
        raise ValueError("all exact recipe roles required")
    return digest_obj([(role,file_hash(files[role])) for role in RECIPE_ROLES])

def motion_row(scope, recipe_sha, artifact_sha, receipt_hashes, receipt, final_width,
               visual_verdict="HOLD", reason="VISUAL_RUNTIME_PENDING"):
    """Normalize separately measured source and motion scope; numeric only."""
    assert_hash(recipe_sha)
    metrics, numeric = skirt_measurements(receipt)
    if receipt["status"]!="HOLD_VISUAL_AND_RUNTIME":
        raise ValueError("expected private diagnostic receipt")
    # Use existing validated schema for base fields; add narrow extra metrics.
    row=normalize(scope,artifact_sha,receipt_hashes,metrics,numeric,visual_verdict,reason)
    del row["receipt_id"]
    values={"hem_max_frame_delta_mm":receipt["hem_max_frame_delta_mm"],
            "hem_min_ground_height_m":receipt["hem_min_ground_height_m"],
            "final_foreaft_m":final_width}
    import math
    for number in values.values():
        if type(number) not in (int,float) or not math.isfinite(number) or not 0<number<1000:
            raise ValueError("invalid motion measurement")
    row["measurements"].update(values)
    row["recipe_sha256"]=recipe_sha
    row["receipt_id"]=digest_obj(row)
    return row

def exact_advice(scope, recipe_sha, records):
    assert_hash(recipe_sha)
    candidates=[]
    for r in records:
        if r.get("scope")!=dict(source_sha256=scope.source_sha256,rig_signature_sha256=scope.rig_signature_sha256,category=scope.category) or r.get("recipe_sha256")!=recipe_sha:
            continue
        if r.get("authority")!="PRIVATE_ADVISORY_ONLY" or r.get("xp")!=0 or r.get("runtime_pass") is not False or r.get("production_approval") is not False:
            raise ValueError("non-advisory authorization in record")
        core={k:v for k,v in r.items() if k!="receipt_id"}
        if digest_obj(core)!=r.get("receipt_id"):
            raise ValueError("corrupt receipt")
        candidates.append(r)
    unique={x["receipt_id"]:x for x in candidates}
    # Same exact recipe with conflicting outcomes must be remeasured, never preferred.
    if len(unique)>1:
        return {"action":"CONFLICT_REMEASURE","records":len(unique),"production_approval":False,"xp":0}
    if not unique:
        return {"action":"NO_EXACT_EXPERIENCE","records":0,"production_approval":False,"xp":0}
    r=next(iter(unique.values()))
    if r["visual_verdict"]=="REJECT":
        action="AVOID_EXACT_VISUAL_REJECT"
    elif r["numeric_status"]=="MEASURED_FAILURE":
        action="AVOID_EXACT_MEASURED_FAILURE"
    else:
        action="REMEASURE_SAMPLED_CANDIDATE"
    return {"action":action,"records":1,"recipe_sha256":recipe_sha,
            "artifact_sha256":r["artifact_sha256"],"visual_verdict":r["visual_verdict"],
            "measurements":r["measurements"],"production_approval":False,"xp":0}

def preflight(args):
    scope=Scope(source_identity(args.source,args.manifest,args.manifest_sha),
                rig_signature(args.gait),args.category)
    recipe=recipe_identity({role:getattr(args,role) for role in RECIPE_ROLES})
    package=read_pin(args.advisory,args.advisory_sha)
    if package.get("format")!="LISBON_PRIVATE_MOTION_ADVISORY_V1":
        raise ValueError("unexpected private receipt format")
    return exact_advice(scope,recipe,package["records"])

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for role in RECIPE_ROLES:p.add_argument("--"+role,required=True)
    for field in ("source","manifest","manifest-sha","advisory","advisory-sha"):p.add_argument("--"+field,required=True)
    p.add_argument("--category",default="LOWER_SKIRT")
    args=p.parse_args()
    try: result=preflight(args)
    except (ValueError,KeyError,TypeError,OSError) as exc:
        p.exit(1,"PRIVATE_FEEDBACK_INVALID: "+str(exc)+"\n")
    print(json.dumps(result,sort_keys=True))
    # Optional local caller can avoid an exact measured/rejected recipe.
    # No exact experience means attempt a fresh candidate and measure normally.
    return 2 if result["action"].startswith("AVOID_EXACT_") else 0
if __name__=="__main__":
    raise SystemExit(main())
