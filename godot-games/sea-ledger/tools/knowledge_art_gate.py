#!/usr/bin/env python3
"""One current missing card, review-only. Existing creator and Concepts release."""
import argparse,base64,hashlib,json,os,re,shutil,subprocess,urllib.error,urllib.request
from pathlib import Path
import ai_review_artifact as a

ID="min_chalk"
TAG="sea-ledger-concepts"
MARKER="knowledge_min_chalk_attempt_v1.json"
DOC="godot-games/sea-ledger/docs/ART_REQUESTS.json"
CARD="godot-games/sea-ledger/assets/cards/min_chalk.webp"
SCHEMA="sea-ledger-knowledge-art-review-v1"
CONFIG="godot-games/sea-ledger/tools/knowledge_art.json"
RELEVANT=(CONFIG,"godot-games/sea-ledger/tools/char_design.py","godot-games/sea-ledger/tools/knowledge_art_gate.py",
          "godot-games/sea-ledger/tools/ai_review_artifact.py",".github/workflows/sea-ledger-build.yml")

def api(path):
    a.require(os.environ.get("GITHUB_REPOSITORY")==a.REPO,"wrong repository")
    # Existing GitHub token only; never include it in a URL, print it, or pass it to inference.
    token=os.environ.get("GH_TOKEN")
    a.require(bool(token),"GitHub token unavailable")
    req=urllib.request.Request("https://api.github.com/repos/"+a.REPO+"/"+path,
        headers={"Authorization":"Bearer "+token,"Accept":"application/vnd.github+json","User-Agent":"SeaLedger-knowledge-art"})
    try:
        with urllib.request.urlopen(req,timeout=30) as r:return r.status,json.load(r)
    except urllib.error.HTTPError as e:
        if e.code==404:return 404,None
        raise a.Hold("GitHub API unavailable (not authoritative absence)")

def get(path):
    status,data=api(path);a.require(status==200,"required source unavailable");return data

def main_ref():
    r=get("git/ref/heads/main")["object"]
    a.require(r.get("type")=="commit" and re.fullmatch("[0-9a-f]{40}",r["sha"]),"invalid main ref")
    return r["sha"]

def current_missing(ref):
    a.require(re.fullmatch("[0-9a-f]{40}",ref),"invalid source SHA")
    obj=get("contents/"+DOC+"?ref="+ref)
    a.require(obj.get("encoding")=="base64","canonical document unavailable")
    raw=base64.b64decode(obj["content"])
    blob=hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()
    a.require(blob==obj.get("sha"),"canonical Git blob mismatch")
    rows=[x for x in json.loads(raw)["cards"] if x.get("id")==ID]
    a.require(len(rows)==1 and rows[0].get("field")=="Mineral" and rows[0].get("rarity")=="Common" and rows[0].get("quests",0)>0,
              "canonical missing-card request not verified")
    status,_=api("contents/"+CARD+"?ref="+ref)
    a.require(status==404,"card already present or lookup not authoritative")
    return blob

def git_blob(raw):
    return hashlib.sha1(b"blob "+str(len(raw)).encode()+b"\0"+raw).hexdigest()

def source_blobs(ref):
    blobs={}
    for path in RELEVANT:
        obj=get("contents/"+path+"?ref="+ref)
        blob=obj.get("sha")
        a.require(obj.get("type")=="file" and isinstance(blob,str) and re.fullmatch("[0-9a-f]{40}",blob),
                  "relevant producer source unavailable")
        blobs[path]=blob
    return blobs

def compatible_source(source):
    """A queued main run may survive drift only if all relevant source and request blobs are exact."""
    live=main_ref()
    blob=current_missing(source)
    producer=source_blobs(source)
    if live!=source:
        a.require(current_missing(live)==blob and source_blobs(live)==producer,
                  "current canonical or relevant producer source changed")
    return live,blob,producer

def release_assets():
    release=get("releases/tags/"+TAG)
    a.require(release.get("tag_name")==TAG and release.get("draft") is False and release.get("prerelease") is True,
              "existing concepts review release unavailable")
    rid=int(release["id"]);assets=[]
    for page in range(1,12):
        rows=get(f"releases/{rid}/assets?per_page=100&page={page}")
        a.require(isinstance(rows,list),"asset list unavailable")
        assets+=rows
        if len(rows)<100:return rid,assets
    raise a.Hold("concept catalog pagination bound reached")

def json_bytes(v):return (json.dumps(v,indent=2,sort_keys=True,ensure_ascii=False)+"\n").encode()
def file_receipt(path):
    p=Path(path);a.require(p.is_file() and not p.is_symlink() and 0<p.stat().st_size<=5*1024*1024,"invalid local candidate")
    b=p.read_bytes();return {"sha256":a.sha(b),"bytes":len(b)}
def asset_match(assets,name,row):
    found=[x for x in assets if x.get("name")==name]
    a.require(len(found)==1,"review asset missing/duplicated")
    q=found[0]
    a.require(q.get("state")=="uploaded" and q.get("digest")=="sha256:"+row["sha256"] and q.get("size")==row["bytes"],"review asset hash mismatch")
    return {"name":name,"assetId":int(q["id"]),"sha256":row["sha256"],"bytes":row["bytes"]}

def put(*paths):
    subprocess.run(["gh","release","upload",TAG,*map(str,paths),"--repo",a.REPO],check=True,timeout=90)

def write_output(key,value):
    with Path(os.environ["GITHUB_OUTPUT"]).open("a") as f:f.write(f"{key}={value}\n")

def preflight(config,work,mode):
    """Schedule fallback remains ordinary creature on any noneligible/unknown case."""
    work=Path(work);work.mkdir(parents=True,exist_ok=True)
    try:
        a.public_repo()
        source,run,attempt=a.identity(os.environ["GITHUB_SHA"],os.environ["GITHUB_RUN_ID"],os.environ["GITHUB_RUN_ATTEMPT"])
        cfg=json.loads(Path(config).read_text())
        a.require(cfg.get("kind")=="knowledge_card" and cfg.get("per_run")==1 and cfg.get("model",{}).get("paid") is False and
                  len(cfg.get("subjects",[]))==1 and cfg["subjects"][0].get("id")==ID,"knowledge recipe unavailable")
        live,blob,producer=compatible_source(source)
        a.require(git_blob(Path(config).read_bytes())==producer[CONFIG],"local recipe not exact run source")
        rid,assets=release_assets()
        a.require(not any(ID in str(x.get("name","")).lower() for x in assets),"card already attempted or pending review")
        # Serial workflow group + no-clobber unique existing release asset is a durable one-shot reservation.
        marker=work/MARKER
        proof={"id":ID,"sourceRef":source,"canonicalBlob":blob,"canonicalVerified":True,"asset404":True,"pendingReview":False,
               "verifiedMainRef":live,"producerBlobs":producer,"runId":run,"runAttempt":attempt,"runNumber":int(os.environ["GITHUB_RUN_NUMBER"]),"releaseId":rid}
        live2,blob2,producer2=compatible_source(source)
        a.require(blob2==blob and producer2==producer,"source changed before reservation")
        proof["verifiedMainRef"]=live2
        marker.write_bytes(json_bytes({**proof,"status":"ATTEMPT_RESERVED_REVIEW_ONLY","activation":False,"automaticRetry":False}))
        put(marker)
        rid2,assets2=release_assets();a.require(rid==rid2,"review release changed")
        proof["reservation"]=asset_match(assets2,MARKER,file_receipt(marker))
        a.require(all(ID not in str(x.get("name","")).lower() or x.get("name")==MARKER for x in assets2),"another candidate appeared")
        path=work/"knowledge_missing_proof.json";path.write_bytes(json_bytes(proof))
        with Path(os.environ["GITHUB_ENV"]).open("a") as f:
            f.write(f"ART_CFG=knowledge_art.json\nCARD_MISSING_PROOF_FILE={path.resolve()}\n")
        write_output("knowledge_selected","true");write_output("run_creator","true")
        print("KNOWLEDGE_ONE_SHOT_RESERVED",ID,source,run,attempt)
    except (a.Hold,OSError,KeyError,ValueError,TypeError,subprocess.SubprocessError):
        print("KNOWLEDGE_HOLD no authoritative unattempted missing-card eligibility")
        write_output("run_creator","true" if mode=="schedule" else "false")

def candidate(out,proof_path):
    from PIL import Image
    out=Path(out);proof=json.loads(Path(proof_path).read_text());rows=json.loads((out/"meta.json").read_text())
    a.require(len(rows)==1,"review must contain one candidate")
    row=rows[0]
    a.require(row.get("id")==ID and row.get("ok") is True and row.get("decision")=="HOLD_REVIEW" and row.get("activation") is False and
              row.get("proof")==proof and row.get("imageSize")==[512,384],"candidate receipt mismatch")
    raw=out/"_raw"/(ID+".png");webp=out/"_raw"/(ID+".webp")
    rr=file_receipt(raw);wr=file_receipt(webp)
    a.require(rr["sha256"]==row["rawSha256"] and wr["sha256"]==row["candidateWebpSha256"] and wr["bytes"]==row["candidateWebpBytes"],
              "candidate hash mismatch")
    for fn in (raw,webp):
        with Image.open(fn) as im:
            a.require(im.size==(512,384) and (im.mode=="RGB" or im.mode=="RGBA" and im.getchannel("A").getextrema()==(255,255)),
                      "candidate must be opaque 512x384")
    return proof,row,raw,webp,rr,wr

def screen_prepare(out,proof_path,work):
    from PIL import Image
    _,_,raw,webp,rr,wr=candidate(out,proof_path)
    work=Path(work);work.mkdir(parents=True,exist_ok=True)
    # Decode actual WebP pixels to temporary PNG only for existing llama image interface.
    decoded=work/"webp-screen.png"
    with Image.open(webp) as im:im.convert("RGB").save(decoded)
    (work/"screen-input.json").write_bytes(json_bytes({"raw":rr,"webp":wr,"decoded":file_receipt(decoded)}))

def publish(out,proof_path,work,screened):
    a.require(screened=="both-NO","both existing exposure checks required")
    proof,row,raw,webp,rr,wr=candidate(out,proof_path)
    work=Path(work);screen=json.loads((work/"screen-input.json").read_text())
    a.require(screen=={"raw":rr,"webp":wr,"decoded":file_receipt(work/"webp-screen.png")},"screen input changed")
    current,blob,producer=compatible_source(proof["sourceRef"])
    a.require(blob==proof["canonicalBlob"] and producer==proof["producerBlobs"],"canonical or producer changed during generation")
    rid,assets=release_assets()
    a.require(rid==proof["releaseId"] and asset_match(assets,MARKER,proof["reservation"])==proof["reservation"],"reservation changed")
    a.require(all(ID not in str(x.get("name","")).lower() or x.get("name")==MARKER for x in assets),"another review appeared")
    prefix=f"r{proof['runNumber']}_{ID}"
    raw_out=work/(prefix+"_raw.png");final_out=work/(prefix+".webp")
    shutil.copyfile(raw,raw_out);shutil.copyfile(webp,final_out)
    put(raw_out,final_out)
    rid2,assets2=release_assets();a.require(rid2==rid,"release changed")
    current,blob,producer=compatible_source(proof["sourceRef"])
    a.require(blob==proof["canonicalBlob"] and producer==proof["producerBlobs"],"card or producer changed before review receipt")
    receipt={"schema":SCHEMA,"id":ID,"sourceRef":proof["sourceRef"],"canonicalBlob":proof["canonicalBlob"],"proof":proof,
             "verifiedMainRef":proof["verifiedMainRef"],"verifiedPublishMainRef":current,"producerBlobs":producer,
             "runId":proof["runId"],"runAttempt":proof["runAttempt"],"runNumber":proof["runNumber"],"releaseId":rid,
             "raw":asset_match(assets2,raw_out.name,rr),"finalWebp":asset_match(assets2,final_out.name,wr),
             "exposure":{"raw":"NO","webp":"NO"},"modelHashes":row["modelHashes"],"runtimeSha256":row["runtimeSha256"],
             "runtimeCommit":row["runtimeCommit"],"producer":row,"decision":"HOLD_REVIEW","activation":False}
    receipt_path=work/(prefix+"_receipt.json");receipt_path.write_bytes(json_bytes(receipt))
    a.require(receipt_path.stat().st_size<=a.MAX_MANIFEST,"receipt too large")
    put(receipt_path)
    rid3,assets3=release_assets();a.require(rid3==rid,"release changed after receipt")
    asset_match(assets3,receipt_path.name,file_receipt(receipt_path))
    a.require(asset_match(assets3,raw_out.name,rr)==receipt["raw"] and asset_match(assets3,final_out.name,wr)==receipt["finalWebp"],"review asset changed")
    body=f"## [지식 원화 검수 대기] {ID}\n정확한 소스 {proof['sourceRef']} · 원본/최종 모두 기존 노출 검사 NO · **미채택, 게임 미연결**\n"
    for name in (raw_out.name,final_out.name,receipt_path.name):body+=f"[{name}](https://github.com/{a.REPO}/releases/download/{TAG}/{name})\n"
    subprocess.run(["gh","api",f"repos/{a.REPO}/issues/{a.BOARD}/comments","-f","body="+body,"-q",".html_url"],check=True,timeout=60)
    print("KNOWLEDGE_REVIEW_PUBLISHED",ID,"HOLD_REVIEW")

def finish(proof_path,work,generation,exposure):
    if generation=="success" and exposure=="success":return
    proof=json.loads(Path(proof_path).read_text());work=Path(work)
    status="HOLD_GENERATION_FAILED" if generation!="success" else "HOLD_EXPOSURE_OR_PUBLICATION"
    p=work/f"r{proof['runNumber']}_{ID}_hold.json"
    p.write_bytes(json_bytes({"id":ID,"sourceRef":proof["sourceRef"],"runId":proof["runId"],"runAttempt":proof["runAttempt"],
                             "status":status,"automaticRetry":False,"activation":False}))
    put(p)
    print("KNOWLEDGE_TERMINAL_HOLD",status)

def main():
    p=argparse.ArgumentParser(description=__doc__);sub=p.add_subparsers(dest="mode",required=True)
    x=sub.add_parser("preflight")
    for n in ("config","work","mode"):x.add_argument("--"+n,required=True,dest="selection_mode" if n=="mode" else n)
    x=sub.add_parser("screen-prepare")
    for n in ("out","proof","work"):x.add_argument("--"+n,required=True)
    x=sub.add_parser("publish")
    for n in ("out","proof","work","screened"):x.add_argument("--"+n,required=True)
    x=sub.add_parser("finish")
    for n in ("proof","work","generation","exposure"):x.add_argument("--"+n,required=True)
    v=p.parse_args()
    try:
        if v.mode=="preflight":preflight(v.config,v.work,v.selection_mode)
        elif v.mode=="screen-prepare":screen_prepare(v.out,v.proof,v.work)
        elif v.mode=="publish":publish(v.out,v.proof,v.work,v.screened)
        else:finish(v.proof,v.work,v.generation,v.exposure)
    except (a.Hold,OSError,KeyError,ValueError,TypeError,subprocess.SubprocessError):
        print("KNOWLEDGE_HOLD unverified candidate or review publication");return 3
    return 0
if __name__=="__main__":raise SystemExit(main())
