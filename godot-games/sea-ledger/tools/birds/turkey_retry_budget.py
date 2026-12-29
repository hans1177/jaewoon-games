"""One durable repair reservation per exact turkey recipe; no model invocation.
The marker is written before generation, so a crash/no-output consumes the attempt.
Never delete or clobber the immutable Concepts release assets.
"""
import hashlib, json, os, re, subprocess, tempfile
from pathlib import Path
from birds.turkey_source_preflight import REJECTED_SOURCE, REJECTED_RIG, REJECTED_RECEIPT, VERSION

PREFIX="turkey-retry-v2-"
SCHEMA="sea-ledger-turkey-retry-reservation-v1"
MAX_MARKER=16384
TOOLS=("creature_art.json","char_design.json","char_design.py","char_sheet_score.py","char_handoff.py","char_vision_setup.sh",
       "turkey_intake.py","birds/turkey_source_preflight.py","birds/turkey_retry_budget.py",
       "birds/galliform_turkey.py","vibe_native_job.py","vibe_native_batch.py")
BAD={"source_sha256":REJECTED_SOURCE,"rig_sha256":REJECTED_RIG,"receipt_sha256":REJECTED_RECEIPT}
HEX=re.compile("[0-9a-f]{64}")
RUN=re.compile("[1-9][0-9]{0,15}")
def canonical(obj):return json.dumps(obj,sort_keys=True,separators=(",",":"),ensure_ascii=False)
def digest(data):return hashlib.sha256(data).hexdigest()
def recipe_key(recipe):return digest(canonical(recipe).encode("utf-8"))
def marker_name(key):return PREFIX+key+".json"
def recipe_identity(game,root):
    # Verify exact committed producer/config bytes; unrelated main commits do not change the recipe.
    result={}
    for name in TOOLS:
        p=game/"tools"/name
        raw=p.read_bytes()
        committed=subprocess.check_output(["git","-C",str(root),"show","HEAD:"+p.relative_to(root).as_posix()],timeout=20)
        if raw!=committed:raise ValueError("uncommitted turkey producer/config: "+name)
        result[name]=digest(raw)
    return {"version":VERSION,"producer_sha256":result}
def valid_recipe(recipe,key):
    if not isinstance(recipe,dict) or recipe.get("version")!=VERSION or recipe_key(recipe)!=key:return False
    sources=recipe.get("producer_sha256")
    return isinstance(sources,dict) and set(sources)==set(TOOLS) and all(HEX.fullmatch(str(v)) for v in sources.values())
def valid_marker(data,key):
    if not isinstance(data,dict) or data.get("schema")!=SCHEMA or data.get("status")!="RESERVED_NO_OUTPUT":
        return False
    if data.get("rejected_original")!=BAD or data.get("production_activation") is not False or data.get("geometry_produced") is not False or data.get("visual_approval") is not False:
        return False
    recipe=data.get("recipe")
    if not valid_recipe(recipe,key):return False
    return (data.get("recipe_sha256")==key and re.fullmatch("[0-9a-f]{40}",str(data.get("source_commit",""))) is not None
            and all(RUN.fullmatch(str(data.get(k,""))) for k in ("run_number","run_id","run_attempt")))
def marker_inventory(indexed,download):
    # Any malformed/partial marker, regardless of recipe, is an explicit safety hold.
    keys=set()
    if sum(name.startswith(PREFIX) for name in indexed)>32:raise ValueError("too many retry reservations for bounded review")
    for name,row in indexed.items():
        if not name.startswith(PREFIX): continue
        m=re.fullmatch(PREFIX+r"([0-9a-f]{64})\.json",name)
        if not m or row.get("state","uploaded")!="uploaded" or not 0<row.get("size",0)<=MAX_MARKER:
            raise ValueError("partial/invalid turkey retry reservation")
        raw=download(name,MAX_MARKER)
        if len(raw)!=row["size"] or row.get("digest")!="sha256:"+digest(raw):
            raise ValueError("retry reservation digest mismatch")
        if not valid_marker(json.loads(raw),m[1]):raise ValueError("invalid turkey retry reservation")
        keys.add(m[1])
    return keys
def reserve(game,root,repo,indexed,download,permit=False,known_keys=None):
    if not permit:return "HOLD"
    if (os.environ.get("GITHUB_REF")!="refs/heads/main" or os.environ.get("VIBE_AUTO")!="1"
        or os.environ.get("ART_CFG")!="creature_art.json" or os.environ.get("GITHUB_ACTIONS")!="true"
        or os.environ.get("GITHUB_REPOSITORY")!=repo or not os.environ.get("GH_TOKEN")):return "HOLD"
    workflow=os.environ.get("GITHUB_WORKFLOW_REF","")
    event=os.environ.get("GITHUB_EVENT_NAME")
    if not ((event=="schedule" and workflow==repo+"/.github/workflows/sea-ledger-build.yml@refs/heads/main") or
            (event=="workflow_dispatch" and os.environ.get("VIBE_AUTO_CANARY")=="turkey"
             and workflow==repo+"/.github/workflows/sea-ledger-vibe-canary.yml@refs/heads/main")):return "HOLD"
    recipe=recipe_identity(game,root);key=recipe_key(recipe)
    if key in (marker_inventory(indexed,download) if known_keys is None else known_keys):return "HOLD"
    data={"schema":SCHEMA,"status":"RESERVED_NO_OUTPUT","recipe_sha256":key,"recipe":recipe,
          "source_commit":subprocess.check_output(["git","-C",str(root),"rev-parse","HEAD"],text=True,timeout=20).strip(),
          "run_number":os.environ.get("GITHUB_RUN_NUMBER"),"run_id":os.environ.get("GITHUB_RUN_ID"),
          "run_attempt":os.environ.get("GITHUB_RUN_ATTEMPT"),"rejected_original":BAD,
          "geometry_produced":False,"visual_approval":False,"production_activation":False}
    if not valid_marker(data,key):return "HOLD"
    # Counters are workflow-local; never consume or publish under an occupied candidate prefix.
    prefix="r"+data["run_number"]+"a"+data["run_attempt"]+"_cr_an_turkey"
    if any(prefix+s in indexed for s in (".png","_rig.json","_receipt.json")):return "HOLD"
    raw=(canonical(data)+"\n").encode("utf-8")
    name=marker_name(key)
    if len(raw)>MAX_MARKER or name in indexed:return "HOLD"
    with tempfile.TemporaryDirectory(prefix="turkey-reserve-") as tmp:
        p=Path(tmp)/name; p.write_bytes(raw)
        # No --clobber. If a concurrent runner created it after inventory, upload fails and we HOLD.
        result=subprocess.run(["gh","release","upload","sea-ledger-concepts",str(p),"--repo",repo],
                              capture_output=True,timeout=30)
        if result.returncode or download(name,MAX_MARKER)!=raw:return "HOLD"
        # Confirm server-side uploaded state and digest, not just CLI exit status.
        tag=subprocess.run(["gh","api","repos/"+repo+"/releases/tags/sea-ledger-concepts","--jq",".id"],capture_output=True,text=True,timeout=20)
        release_id=tag.stdout.strip()
        if tag.returncode or not RUN.fullmatch(release_id):return "HOLD"
        selector='.[] | select(.name == "'+name+'") | {name,size,digest,state}'
        listing=subprocess.run(["gh","api","--paginate","repos/"+repo+"/releases/"+release_id+"/assets?per_page=100","--jq",selector],capture_output=True,text=True,timeout=30)
        if listing.returncode:return "HOLD"
        hits=[json.loads(line) for line in listing.stdout.splitlines() if line.strip()]
        if hits!=[{"name":name,"size":len(raw),"digest":"sha256:"+digest(raw),"state":"uploaded"}]:return "HOLD"
    return "NONE"
