#!/usr/bin/env python3
"""Non-functional ship appearance review only. Never writes files or mutates game state."""
import argparse, hashlib, json
from pathlib import Path

DATA=json.loads(Path(__file__).with_name("ship_cosmetic_profile.json").read_text())

def git_blob(data):
    return hashlib.sha1(b"blob "+str(len(data)).encode()+b"\0"+data).hexdigest()

def review_plan(requested_id, source_file=None, selected=None):
    style=selected if selected is not None else DATA["default_profile"]
    if style not in DATA["styles"]: raise ValueError("unknown cosmetic choice")
    resolved=DATA["requests"].get(requested_id)
    if resolved is None:
        return {"status":"HOLD_UNKNOWN_ID","operations":[],"requested_id":requested_id}
    m=DATA["models"][resolved]
    actual=git_blob(Path(source_file).read_bytes()) if source_file else None
    common={"requested_id":requested_id,"resolved_model_id":resolved,"selected_profile":style,
            "actual_source_blob":actual,"expected_source_blob":m.get("source_git_blob"),
            "nonfunctional":True,"operations":[]}
    if style=="as_original":
        return dict(common,status="PRESERVE_ORIGINAL")
    if m["review_status"]!="NAMED_MATERIAL_REVIEW_ONLY":
        return dict(common,status="HOLD_UNREVIEWED_MODEL")
    if actual!=m.get("source_git_blob"):
        return dict(common,status="HOLD_SOURCE_MISMATCH")
    operations=[]
    for surface in m["candidate_surfaces"]:
        intent=DATA["styles"][style].get(surface["role"])
        if intent is None: continue
        operations.append(dict(surface,review_only=True,treatment_intent=intent["intent"]))
    common["operations"]=operations
    key=json.dumps(common,sort_keys=True,separators=(",",":"),ensure_ascii=False)
    return dict(common,status="REVIEW_PLAN_ONLY",local_cache_key=hashlib.sha256(key.encode()).hexdigest())

if __name__=="__main__":
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("ship_id")
    p.add_argument("--source",type=Path)
    p.add_argument("--profile",choices=list(DATA["styles"]))
    a=p.parse_args()
    print(json.dumps(review_plan(a.ship_id,a.source,a.profile),ensure_ascii=False,indent=2))
