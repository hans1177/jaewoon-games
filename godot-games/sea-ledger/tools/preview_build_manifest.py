#!/usr/bin/env python3
"""Optional package receipt and read-only APK source check; never duplicate/download APK."""
import argparse, hashlib, json, re, subprocess
from pathlib import Path
import ai_review_artifact as a

NAME="sea-ledger-preview-build-v1.json"
SCHEMA="sea-ledger-preview-package-v1"
WINDOWS="SeaLedger-windows.zip"
ANDROID="SeaLedger-android-test.apk"
PACKAGES={WINDOWS,"SeaLedger-web.zip",ANDROID}
MAX_PACKAGE=2*1024**3-1

def package_file(path):
    a.require(path.is_file() and not path.is_symlink(),"package must be regular file")
    size=path.stat().st_size
    a.require(0<size<=MAX_PACKAGE,"package size outside release limit")
    h=hashlib.sha256(); read=0
    with path.open("rb") as f:
        for chunk in iter(lambda:f.read(1024*1024),b""):
            h.update(chunk);read+=len(chunk)
    a.require(read==size and path.stat().st_size==size,"local package changed while hashing")
    return {"sha256":h.hexdigest(),"bytes":size}

def matches(s,m):
    a.require((s["source_prefix"],s["release_id"],s["alias_ref"])==
              (m["source_sha"][:12],m["release_id"],m["alias_ref"]),"build source/alias mismatch")
    rows=m["packages"]
    a.require(m.get("schema")==SCHEMA and isinstance(m.get("android_present"),bool) and
              set(rows)<=PACKAGES and WINDOWS in rows and m["android_present"]==(ANDROID in rows),"bad package coverage")
    for n,row in rows.items():
        a.require(0<row["bytes"]<=MAX_PACKAGE and re.fullmatch(r"[0-9a-f]{64}",row["sha256"]),"invalid package receipt")
        a.require(s["assets"].get(n)=={"id":row["asset_id"],"sha256":row["sha256"],"bytes":row["bytes"]},"package ID/digest changed")

def prepare(dist,output,source,run_id,attempt):
    source,run_id,attempt=a.identity(source,run_id,attempt)
    a.public_repo()
    dist,output=Path(dist),Path(output)
    a.require(output.name==NAME and not output.exists(),"manifest destination invalid")
    rows={}
    for n in sorted(PACKAGES):
        p=dist/n
        if p.exists() and p.stat().st_size>0:rows[n]=package_file(p)
    a.require(WINDOWS in rows,"Windows package missing")
    wanted=set(rows)|{NAME}
    s=a.snapshot(wanted)
    a.require(s["source_prefix"]==source[:12],"published title/notes do not match this build")
    for n,row in rows.items():
        asset=s["assets"].get(n,{})
        a.require(asset.get("sha256")==row["sha256"] and asset.get("bytes")==row["bytes"],"uploaded package differs from exact local bytes")
        row["asset_id"]=asset["id"]
    m={"schema":SCHEMA,"source_sha":source,"run_id":run_id,"run_attempt":attempt,
       "release_id":s["release_id"],"alias_ref":s["alias_ref"],"packages":rows,"android_present":ANDROID in rows}
    matches(a.snapshot(wanted),m)
    data=(json.dumps(m,indent=2,sort_keys=True)+"\n").encode()
    a.require(len(data)<=a.MAX_MANIFEST,"manifest budget exceeded")
    output.write_bytes(data);return m

def publish(dist,output,source,run_id,attempt):
    m=prepare(dist,output,source,run_id,attempt)
    subprocess.run(["gh","release","upload",a.TAG,"--repo",a.REPO,"--clobber",str(output)],check=True,timeout=60)
    s=a.snapshot(set(m["packages"])|{NAME});matches(s,m)
    a.require(s["assets"].get(NAME,{}).get("sha256")==a.sha(Path(output).read_bytes()),"manifest changed after upload")
    print("PREVIEW_BUILD_MANIFEST_PUBLISHED",source,run_id,attempt,"android_present",m["android_present"])

def trusted_run(source,run,attempt):
    r=a.gh(f"repos/{a.REPO}/actions/runs/{run}")
    a.require(r.get("head_sha")==source and r.get("head_branch")=="main" and r.get("event") in {"push","workflow_dispatch"} and
             (r.get("head_repository") or {}).get("full_name")==a.REPO and
             r.get("workflow_id")==a.gh(f"repos/{a.REPO}/actions/workflows/sea-ledger-build.yml").get("id"),"untrusted build run")
    jobs=a.gh(f"repos/{a.REPO}/actions/runs/{run}/attempts/{attempt}/jobs?per_page=100")
    wanted={"Export Windows, Web, Android","Publish preview release","Publish exact preview build manifest"}
    a.require(any(j.get("name")=="build" and wanted<={s.get("name") for s in j.get("steps",[]) if s.get("conclusion")=="success"}
                  for j in jobs.get("jobs",[])),"package publication unverified")

def check():
    a.public_repo()
    initial=a.snapshot({NAME});a.require(NAME in initial["assets"],"no exact public package manifest")
    m=json.loads(a.asset_bytes(initial["assets"][NAME],a.MAX_MANIFEST))
    source,run,attempt=a.identity(m["source_sha"],m["run_id"],m["run_attempt"])
    a.require(set(m["packages"])<=PACKAGES,"unexpected package")
    wanted=set(m["packages"])|{NAME};s=a.snapshot(wanted)
    a.require(s["assets"].get(NAME)==initial["assets"][NAME],"manifest asset changed")
    matches(s,m);trusted_run(source,run,attempt)
    a.require(a.snapshot(wanted)==s,"release changed while verifying package")
    if m["android_present"]:
        row=m["packages"][ANDROID]
        print("APK_SOURCE_METADATA_VERIFIED",source,run,attempt,row["asset_id"],row["sha256"],row["bytes"])
    else:print("APK_ABSENT_IN_EXACT_BUILD",source,run,attempt,"do not present retained APK as current")
    return m

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="mode",required=True)
    x=sub.add_parser("publish")
    for n in ("dist","output","source","run-id","attempt"):x.add_argument("--"+n,required=True)
    sub.add_parser("check");v=p.parse_args()
    try:
        if v.mode=="publish":publish(v.dist,v.output,v.source,v.run_id,v.attempt)
        else:check()
    except (a.Hold,OSError,ValueError,TypeError,KeyError,subprocess.SubprocessError) as e:
        print("PREVIEW_PACKAGE_HOLD",str(e) if isinstance(e,a.Hold) else type(e).__name__);return 3
    return 0
if __name__=="__main__":raise SystemExit(main())
