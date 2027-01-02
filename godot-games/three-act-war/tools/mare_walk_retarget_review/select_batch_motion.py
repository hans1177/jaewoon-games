"""Source-pinned selection for all 132 original human motion review entries.
Equipment-specific intent always resolves exact named source; no generic fallback.
"""
import json,sys,hashlib
from pathlib import Path
DEFAULTS={
"shield":{"idle":"idle_shield","walk":"walk_shield","run":"run_shield","guard":"shield_guard","attack":"shield_1","combo":"shield_chain","ultimate":"ult_shield","block":"block_shield"},
"blade":{"idle":"idle_blade","walk":"walk_blade","run":"run_blade","guard":"blade_guard","attack":"blade_1","combo":"blade_chain","ultimate":"ult_blade"},
"pole":{"idle":"idle_pole","walk":"walk_pole","run":"run_pole","guard":"pole_guard","attack":"pole_1","combo":"pole_chain","ultimate":"ult_pole"},
"bow":{"idle":"idle_bow","walk":"walk_bow","run":"run_bow"},
"arch":{"idle":"idle_arch","walk":"walk_arch","run":"run_arch"},
"sight":{"idle":"idle_sight","walk":"walk_sight","run":"run_sight"},
"katana":{"guard":"katana_guard","attack":"katana_1","combo":"katana_chain","ultimate":"ult_katana"},
"heavy":{"guard":"heavy_guard","attack":"heavy_1","combo":"heavy_chain","ultimate":"ult_heavy"},
"dagger":{"guard":"dagger_guard","attack":"dagger_1","combo":"dagger_chain","ultimate":"ult_dagger"},
"generic_humanoid":{"idle":"idle","walk":"walk","run":"run","sprint":"sprint","jump":"jump","hit":"hit","death":"die_back"}
}
SOURCE_SHA="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661"
LIB_SHA="570452f2a1099937cf997e3473fe459adfdbb4c3524fbbf84484f06e7d49be89"
def hash_of(p):
    try:return hashlib.sha256(Path(p).read_bytes()).hexdigest()
    except OSError:return ""
def select(src,library,manifest_path,context,role,exact=False):
    hold=lambda reason:{"status":"HOLD","reason":reason,"activation":False}
    if hash_of(src)!=SOURCE_SHA:return hold("WRONG_MARE_SOURCE")
    if hash_of(library)!=LIB_SHA:return hold("WRONG_REVIEW_LIBRARY")
    try:manifest=json.loads(Path(manifest_path).read_text())
    except (OSError,ValueError):return hold("MISSING_MANIFEST")
    if manifest.get("source_sha256")!=SOURCE_SHA or manifest.get("result_sha256")!=LIB_SHA or manifest.get("activation") is not False:
        return hold("WRONG_MANIFEST")
    entries=manifest.get("entries",[])
    by_name={e.get("source_clip"):e for e in entries}
    if len(entries)!=132 or len(by_name)!=132:return hold("INVALID_MOTION_INVENTORY")
    desired=role if exact else DEFAULTS.get(context,{}).get(role)
    item=by_name.get(desired)
    if item is None:return hold("NO_EXACT_CONTEXT_ROLE")
    if item.get("family")!=context:return hold("EQUIPMENT_OR_CONTEXT_MISMATCH")
    if item.get("activation") is not False:return hold("UNEXPECTED_ACTIVATION")
    return {"status":"REVIEW_TECHNICAL_ONLY","source_clip":desired,"review_clip":item["review_clip"],"family":context,"frames":item["source_frames"],"duration":item["duration_seconds"],"activation":False,"route":item["shield_route"]}
if __name__=="__main__":
    # --exact selects named source under its exact family, not a fallback.
    args=sys.argv[1:]
    exact=bool(args and args[-1]=="--exact")
    if exact:args.pop()
    print(json.dumps(select(*args,exact=exact),ensure_ascii=False,indent=2))
