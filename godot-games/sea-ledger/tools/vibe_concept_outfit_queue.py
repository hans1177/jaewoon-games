#!/usr/bin/env python3
"""Exact concept outfit repair queue. Only retain candidates; never activate game assets."""
import argparse,hashlib,json,os,re,shutil,subprocess,sys,tempfile
from pathlib import Path
from concurrent.futures import ThreadPoolExecutor

SCHEMA="sea-ledger-vibe-concept-outfit-queue-v1"
GAME=Path(__file__).resolve().parents[1]
PROJECT_PREFIX="godot-games/sea-ledger/"
PROFILE_PATH="tools/vibe_concept_outfit_profiles.json"
TRUSTED_KINDS={"male_merchant","female_voyager","male_dockhand"}
HEX=re.compile(r"[0-9a-f]{64}",re.ASCII)
def sha(p):
    with p.open("rb") as f:return hashlib.file_digest(f,"sha256").hexdigest()
def check_sha(h):
    if not isinstance(h,str) or not HEX.fullmatch(h):raise ValueError("invalid sha256")
def inside(root,rel):
    if not isinstance(rel,str) or not rel or Path(rel).is_absolute() or ".." in Path(rel).parts:raise ValueError("unsafe relative path")
    p=root/rel
    if p.resolve()!=root.resolve()/rel:raise ValueError("symlink or aliased path")
    return p
def exact(p,h):
    check_sha(h)
    return p.is_file() and sha(p)==h
def env():
    return {k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
def load_manifest(game):
    m=json.loads(inside(game,PROFILE_PATH).read_text())
    if m.get("schema")!=SCHEMA or m.get("recipe")!="tools/people/merchant_baker.py":raise ValueError("unexpected manifest schema or recipe")
    check_sha(m["recipe_sha256"])
    rows=m["profiles"]
    if not rows or len(rows)>len(TRUSTED_KINDS) or len({r["profile"] for r in rows})!=len(rows):raise ValueError("duplicate/unbounded profiles")
    for r in rows:
        pid=r["profile"]
        if pid not in TRUSTED_KINDS:raise ValueError("unsupported profile")
        gender="f" if pid=="female_voyager" else "m"; name=pid.split("_",1)[1]
        expected_model=f"assets/people/{name}_concept_{gender}.glb"
        expected_receipt=f"tools/people/{name}_bake_receipt.json"
        expected_prefix=f"assets/people/tex/bake_{name}_"
        if r["source"]!=f"assets/people/human_{gender}.glb" or r["source"] not in r["input_sha256"]:raise ValueError("invalid source profile")
        if not {expected_model,expected_receipt}<=set(r["output_sha256"]):raise ValueError("missing exact output names")
        for k,v in {**r["input_sha256"],**r["output_sha256"]}.items():inside(game,k);check_sha(v)
        if any(k not in (expected_model,expected_receipt) and (not k.startswith(expected_prefix) or not k.endswith((f"_{gender}_dif.jpg",f"_{gender}_nor.jpg"))) for k in r["output_sha256"]):raise ValueError("unexpected profile output")
        if len({Path(k).name for k in r["output_sha256"]})!=len(r["output_sha256"]):raise ValueError("ambiguous output filenames")
        if set(r["output_bytes"])!=set(r["output_sha256"]) or any(type(v) is not int or not 0<v<=8_000_000 for v in r["output_bytes"].values()):raise ValueError("unexpected output size")
        if pid=="male_dockhand":
            if r.get("palette")!="tools/people/dockhand_prior_palette.json" or r["palette"] not in r["input_sha256"] or "prior" in r:raise ValueError("dockhand observation missing")
        else:
            prior=r["prior"]
            if not re.fullmatch(r"[0-9a-f]{40}",prior["commit"]) or prior["reference_path"]!=expected_receipt or prior["candidate_path"]!=expected_model:raise ValueError("invalid pinned prior path")
            check_sha(prior["reference_sha256"]);check_sha(prior["candidate_sha256"])
        check_sha(r["reference_sha256"])
    return m
def identity(m,r):
    return hashlib.sha256(json.dumps({"recipe":m["recipe_sha256"],"profile":r},sort_keys=True,separators=(",",":")).encode()).hexdigest()
def materialize_prior(game,prior,folder):
    # No network or checkout mutation: exact, already fetched immutable Git objects only.
    for role,key in (("receipt","reference"),("candidate","candidate")):
        dst=folder/role
        cmd=["git","-C",str(game),"show",prior["commit"]+":"+PROJECT_PREFIX+prior[key+"_path"]]
        with dst.open("wb") as stream:subprocess.run(cmd,stdout=stream,stderr=subprocess.PIPE,check=True,env=env(),timeout=20)
        if not exact(dst,prior[key+"_sha256"]):raise ValueError("prior "+role+" sha mismatch")
    return folder/"receipt",folder/"candidate"
def check_outputs(folder,r):
    files={Path(k).name:h for k,h in r["output_sha256"].items()}
    return folder.is_dir() and {x.name for x in folder.iterdir()}==set(files) and all(exact(folder/n,h) for n,h in files.items())
def process(game,out,m,r,produce=True,remote_exact=False):
    pid=r["profile"]; key=identity(m,r); report={"profile":pid,"key":key,"visual_approval":False,"production_activation":False,"registration_performed":False}
    try:
        recipe=inside(game,m["recipe"])
        if not exact(recipe,m["recipe_sha256"]):raise ValueError("recipe changed")
        for path,h in r["input_sha256"].items():
            if not exact(inside(game,path),h):raise ValueError("source absent or changed: "+path)
        missing=[]; conflict=[]
        for path,h in r["output_sha256"].items():
            p=inside(game,path)
            if not p.exists():missing.append(path)
            elif not exact(p,h):conflict.append(path)
        report.update(expected_outputs=len(r["output_sha256"]),missing=missing,conflict=conflict)
        if conflict:return {**report,"status":"HOLD_ACTIVE_OUTPUT_CONFLICT"}
        if not missing:return {**report,"status":"SKIP_PRESENT_EXACT","outputs_present_exact":True}
        candidate=out/key
        if candidate.exists():
            return {**report,"status":"SKIP_RETAINED_EXACT_CANDIDATE" if check_outputs(candidate,r) else "HOLD_CANDIDATE_CONFLICT","candidate_dir":str(candidate)}
        if remote_exact:return {**report,"status":"SKIP_REMOTE_EXACT_CANDIDATE"}
        if not produce:return {**report,"status":"MISSING_EXACT_OUTPUTS"}
        with tempfile.TemporaryDirectory(prefix="concept-attempt-",dir=out) as tmp:
            temp=Path(tmp); stage=temp/"candidate"
            if pid=="male_dockhand":
                ref=inside(game,r["palette"]);args=["--fit","--recorded-dockhand-palette"]
            else:
                ref,prev=materialize_prior(game,r["prior"],temp);args=["--detail","--fit","--previous-candidate",str(prev)]
            # Repository uses bake_* filenames; the exact producer's local
            # input aliases are built privately from verified bytes, never
            # written into the checkout.
            texdir=temp/"tex";texdir.mkdir()
            for rel,h in r["input_sha256"].items():
                if not rel.startswith("assets/people/tex/"):continue
                basename=Path(rel).name
                if not basename.startswith("bake_"):raise ValueError("unexpected source textile path")
                alias=basename[5:]
                if pid=="male_merchant":alias=alias.replace("_m_","_",1)
                dst=texdir/alias
                if dst.exists():raise ValueError("duplicate textile alias")
                shutil.copyfile(inside(game,rel),dst)
                if not exact(dst,h):raise ValueError("copied textile bytes changed")
            argv=[sys.executable,str(recipe),str(inside(game,r["source"])),str(texdir),str(ref),str(stage),"--profile",pid]+args
            subprocess.run(argv,env=env(),stdout=subprocess.DEVNULL,stderr=subprocess.PIPE,check=True,timeout=120)
            if not check_outputs(stage,r):raise ValueError("reproduced model/maps/receipt mismatch")
            # Atomic, scoped publish into external candidate storage, never repo.
            stage.rename(candidate)
        return {**report,"status":"EXACT_CANDIDATE_RETAINED_REVIEW_ONLY","candidate_dir":str(candidate)}
    except (ValueError,OSError,KeyError,TypeError,subprocess.SubprocessError) as e:
        return {**report,"status":"HOLD_SOURCE_OR_RECIPE","reason":str(e)[:200]}
def run(game,out,produce=True,workers=2,remote_exact=frozenset()):
    game=game.resolve();out=out.resolve()
    if out==game or game in out.parents:raise ValueError("candidate output must be external to game")
    m=load_manifest(game);out.mkdir(parents=True,exist_ok=True)
    with ThreadPoolExecutor(max_workers=max(1,min(2,workers))) as pool:
        rows=list(pool.map(lambda r:process(game,out,m,r,produce,r["profile"] in remote_exact),m["profiles"]))
    return {"schema":SCHEMA,"profiles":rows,"production_activation":False,"registration_performed":False}
def expected_blobs(r):
    return [{"name":"vibe-native-blob-"+h+Path(k).suffix,"sha256":h,"bytes":r["output_bytes"][k],"source_artifact":k} for k,h in r["output_sha256"].items()]
def retain_in_category(out,repo):
    """Reuse existing immutable release blob lane; no new registry or scheduler."""
    import vibe_native_source_lane as lane
    game=GAME.resolve();out=lane.external(out)
    if repo!=os.environ.get("GITHUB_REPOSITORY") or not os.environ.get("GH_TOKEN"):
        raise ValueError("existing authorized category context required")
    # First inspect local exact rows; no release API at all for installed outputs.
    inventory=run(game,out/"candidate",False)
    pending=[x for x in inventory["profiles"] if x["status"]=="MISSING_EXACT_OUTPUTS"]
    if not pending:return inventory
    m=load_manifest(game);specs={r["profile"]:r for r in m["profiles"]}
    assets=lane.release_inventory(repo)
    def complete(r):
        return all(lane.matches_remote(assets.get(v["name"],{}),v) for v in expected_blobs(r))
    remote=frozenset(x["profile"] for x in pending if complete(specs[x["profile"]]))
    result=run(game,out/"candidate",True,remote_exact=remote)
    proof=out/"publish";proof.mkdir(exist_ok=True)
    files=[]
    for row in result["profiles"]:
        if row["status"] not in ("EXACT_CANDIDATE_RETAINED_REVIEW_ONLY","SKIP_RETAINED_EXACT_CANDIDATE"):continue
        r=specs[row["profile"]];candidate=Path(row["candidate_dir"])
        if not check_outputs(candidate,r):raise ValueError("candidate changed")
        for item in expected_blobs(r):
            x=lane.collect_blob(proof,candidate/Path(item["source_artifact"]).name,item["sha256"],"concept_outfit_review_only",item["source_artifact"])
            if x["bytes"]!=item["bytes"]:raise ValueError("candidate unexpected size")
            existing=assets.get(x["name"])
            if existing and not lane.matches_remote(existing,x):raise ValueError("immutable blob conflict")
            if not existing and x["name"] not in files:files.append(x["name"])
    if files:
        lane.gh("release","upload",lane.TAG,*[str(proof/n) for n in files],"--repo",repo)
        assets=lane.release_inventory(repo)
    for row in result["profiles"]:
        if row["status"] in ("EXACT_CANDIDATE_RETAINED_REVIEW_ONLY","SKIP_RETAINED_EXACT_CANDIDATE"):
            if not complete(specs[row["profile"]]):raise ValueError("exact candidate retention not verified")
            row["status"]="EXACT_RELEASE_CANDIDATE_RETAINED_REVIEW_ONLY"
    return result

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--out",required=True,type=Path);p.add_argument("--inventory-only",action="store_true");p.add_argument("--category-repo");a=p.parse_args()
    print(json.dumps(retain_in_category(a.out,a.category_repo) if a.category_repo else run(GAME,a.out,not a.inventory_only),sort_keys=True))
if __name__=="__main__": main()
