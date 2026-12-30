#!/usr/bin/env python3
"""Existing scheduled char_design controller: alternate direct cards and creatures.
No new job/schedule/provider, permission or production activation. Card-only
review storage shards preserve the existing Concepts/native release capacity.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import zipfile

from card_art_stage import (GAME,PREFIX,SCHEMA,RECIPE,ID,HEX,COMMIT,encoded,digest,file_sha,inventory,stage,
                            canonical_paths,MAX_SOURCE,GEN_BUDGET,JOB_LIMIT,JOB_TAIL)
from char_handoff import command, git as handoff_git

ROOT=GAME.parents[1]
TAG_BASE="sea-ledger-card-review-v1-"
SHARDS=8
CAP=900   # below official GitHub 1,000 asset/release hard cap.
CLAIM_RE=re.compile(r"card_([a-z][a-z0-9_]{0,100})__claim\.json\Z")
TURN_RE=re.compile(r"card_([a-z][a-z0-9_]{0,100})__creature_turn_([1-9][0-9]{0,19})\.json\Z")
BUNDLE_RE=re.compile(r"card_([a-z][a-z0-9_]{0,100})__([0-9a-f]{64})__qualified_([0-9a-f]{64})\.zip\Z")
FILE_RE=re.compile(r"card_([a-z][a-z0-9_]{0,100})__[0-9a-f]{64}__(?:raw\.png|card\.webp|receipt_[0-9a-f]{64}\.json)\Z")
RECIPE_PATHS=[PREFIX+"tools/"+n for n in ("card_art_stage.py","card_art_controller.py","char_design.py","char_handoff.py","char_vision_setup.sh","creature_art.json","char_design.json")]

def shard(card):
    if not ID.fullmatch(card):raise ValueError("invalid canonical card ID")
    return TAG_BASE+format(int(hashlib.sha256(card.encode()).hexdigest()[:8],16)%SHARDS,"02d")

def tags():
    return [TAG_BASE+format(i,"02d") for i in range(SHARDS)]

def checked_rows(raw):
    rows=[json.loads(s) for s in raw.decode().splitlines() if s.strip()]
    if len(rows)>50000 or any(not isinstance(x,dict) for x in rows):raise ValueError("incomplete API inventory")
    return rows

def valid_uploaded(row):
    return (row.get("state")=="uploaded" and isinstance(row.get("id"),int) and row["id"]>0
            and isinstance(row.get("size"),int) and row["size"]>0
            and isinstance(row.get("digest"),str) and re.fullmatch(r"sha256:[0-9a-f]{64}",row["digest"]) is not None)

def inspect_storage(releases,by_tag):
    """Pure: claims, qualified bundles and partial uploads are all dedup holds.
    The exact deterministic shard is part of the identity, never arbitrary fallback.
    """
    names=set();queued=set();claims=[];turns=set()
    if len(set(releases)-set(tags())) or set(by_tag)!=set(releases):raise ValueError("unexpected storage shard inventory")
    for tag,assets in by_tag.items():
        if not isinstance(assets,list) or len(assets)>1000:raise ValueError("invalid storage shard capacity")
        seen=set()
        for row in assets:
            if not isinstance(row,dict):raise ValueError("invalid release asset row")
            name=row.get("name")
            if not isinstance(name,str) or name in seen or name in names:
                raise ValueError("duplicate release asset name")
            seen.add(name);names.add(name)
            claim=CLAIM_RE.fullmatch(name);turn=TURN_RE.fullmatch(name);bundle=BUNDLE_RE.fullmatch(name);file=FILE_RE.fullmatch(name)
            if not any((claim,turn,bundle,file)):raise ValueError("unknown asset in dedicated card shard")
            card=(claim or turn or bundle or file).group(1)
            if shard(card)!=tag:raise ValueError("card in wrong deterministic shard")
            queued.add(card)
            if claim and valid_uploaded(row):
                created=row.get("created_at")
                if not isinstance(created,str) or not re.fullmatch(r"[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z",created):
                    raise ValueError("invalid claim creation receipt")
                claims.append((created,row["id"],card,tag))
            if turn and valid_uploaded(row):turns.add((int(turn.group(2)),card,tag))
    latest=max(claims)[1:] if claims else None
    return {"queued":sorted(queued),"latest_claim":latest,"turn_pending":latest is not None and latest not in turns}

def choose_lane(creature_pending,card_pending,storage):
    # A durable card claim requests one existing creature turn before another
    # card batch. Failed creature generation still consumes its actual attempt.
    if creature_pending and (not card_pending or storage["turn_pending"]):return "creature"
    if card_pending:return "card"
    return "none"

def validate_pr_connection(conn,seen,field):
    if not isinstance(conn,dict):raise ValueError("absent "+field+" connection")
    total=conn.get("totalCount");nodes=conn.get("nodes");info=conn.get("pageInfo")
    if not isinstance(total,int) or not 0<=total<=50000 or not isinstance(nodes,list) or any(not isinstance(n,dict) for n in nodes) or not isinstance(info,dict) or type(info.get("hasNextPage")) is not bool:
        raise ValueError("incomplete "+field)
    if info["hasNextPage"] and (not isinstance(info.get("endCursor"),str) or not info["endCursor"] or not nodes):
        raise ValueError("invalid "+field+" pagination")
    if len(seen)>total:raise ValueError("unstable "+field+" inventory")
    return total,nodes,info["endCursor"] if info["hasNextPage"] else None

class Controller:
    def __init__(self,out):
        self.out=out
        if (os.environ.get("VIBE_AUTO")!="1" or os.environ.get("GITHUB_EVENT_NAME")!="schedule"
            or os.environ.get("GITHUB_REF")!="refs/heads/main" or os.environ.get("ART_CFG")!="creature_art.json"
            or os.environ.get("CHAR_SHARDS")!="1" or os.environ.get("CHAR_SHARD")!="0"):
            raise ValueError("existing single scheduled creator only")
        self.repo=os.environ["GITHUB_REPOSITORY"]
        if self.repo!="hans1177/jaewoon-games":raise ValueError("unexpected project")
        self.owner,self.name=self.repo.split("/")
        self.run=os.environ["GITHUB_RUN_ID"];self.attempt=os.environ["GITHUB_RUN_ATTEMPT"]
        if any(not re.fullmatch(r"[1-9][0-9]{0,19}",v) for v in (self.run,self.attempt)):
            raise ValueError("invalid existing run identity")
        if not self.out.is_dir() or self.out.is_symlink():raise ValueError("dedicated runner stage unavailable")
        self.owned={}

    def gh(self,args,deadline,limit=30):
        return command(["gh",*args],deadline,limit,token=True)[1]

    def graphql(self,query,variables,deadline):
        options=["api","graphql","-f","query="+query]
        for k,v in variables.items():
            if v is None:continue
            options+=["-F" if isinstance(v,int) else "-f",k+"="+str(v)]
        response=json.loads(self.gh(options,deadline))
        if response.get("errors") or not isinstance(response.get("data"),dict):
            raise ValueError("open PR GraphQL inventory unavailable")
        return response["data"]["repository"]

    def open_roster(self,deadline,with_files):
        fields="number headRefOid baseRefName"
        if with_files:fields+=" files(first:100){totalCount nodes{path} pageInfo{hasNextPage endCursor}}"
        q=("query($owner:String!,$name:String!,$cursor:String){repository(owner:$owner,name:$name){"
           "pullRequests(states:OPEN,baseRefName:\"main\",first:20,after:$cursor){totalCount pageInfo{hasNextPage endCursor} nodes{"+fields+"}}}}")
        seen={};paths=set();cursor=None;expected=None
        while True:
            c=self.graphql(q,{"owner":self.owner,"name":self.name,"cursor":cursor},deadline)["pullRequests"]
            total,nodes,next_cursor=validate_pr_connection(c,seen,"open PR")
            if expected is None:expected=total
            if total!=expected or next_cursor is not None and next_cursor==cursor:raise ValueError("unstable open PR roster")
            for pr in nodes:
                n=pr.get("number");head=pr.get("headRefOid")
                if not isinstance(n,int) or n in seen or not isinstance(head,str) or not COMMIT.fullmatch(head) or pr.get("baseRefName")!="main":
                    raise ValueError("invalid open PR identity")
                seen[n]=head
                if with_files:paths.update(self.pr_paths(n,head,pr["files"],deadline))
            if next_cursor is None:break
            cursor=next_cursor
        if len(seen)!=expected:raise ValueError("incomplete open PR roster")
        return seen,paths

    def pr_paths(self,number,head,conn,deadline):
        q=("query($owner:String!,$name:String!,$number:Int!,$cursor:String){repository(owner:$owner,name:$name){"
           "pullRequest(number:$number){headRefOid state files(first:100,after:$cursor){totalCount nodes{path} pageInfo{hasNextPage endCursor}}}}}")
        seen=set();expected=None;cursor=None
        while True:
            total,nodes,next_cursor=validate_pr_connection(conn,seen,"PR path")
            if expected is None:expected=total
            if total!=expected or next_cursor is not None and next_cursor==cursor:raise ValueError("unstable PR paths")
            for row in nodes:
                path=row.get("path")
                if not isinstance(path,str) or path in seen:raise ValueError("duplicate/invalid PR path")
                seen.add(path)
            if next_cursor is None:break
            cursor=next_cursor
            pr=self.graphql(q,{"owner":self.owner,"name":self.name,"number":number,"cursor":cursor},deadline)["pullRequest"]
            if pr.get("headRefOid")!=head or pr.get("state")!="OPEN":raise ValueError("PR changed during inventory")
            conn=pr["files"]
        if len(seen)!=expected:raise ValueError("partial PR path inventory")
        return {p for p in seen if p.startswith(PREFIX+"assets/cards/") or p.startswith(PREFIX+"tools/cardart/references/")}

    def releases(self,deadline):
        rows=checked_rows(self.gh(["api","--paginate","repos/"+self.repo+"/releases?per_page=100",
                                  "--jq",".[] | {id,tag_name,draft,prerelease,immutable}"],deadline,45))
        found={}
        for row in rows:
            tag=row.get("tag_name")
            if tag not in tags():continue
            if tag in found or row.get("draft") is not False or row.get("prerelease") is not True or row.get("immutable") is not False or not isinstance(row.get("id"),int):
                raise ValueError("invalid exact review storage release")
            found[tag]=row["id"]
        return found

    def assets(self,tag,release_id,deadline):
        root="repos/"+self.repo+"/releases/"+str(release_id)
        # Independently compare complete paginated list to the release's
        # own asset IDs; a concurrent mutation refuses this snapshot.
        rows=checked_rows(self.gh(["api","--paginate",root+"/assets?per_page=100","--jq",".[] | {id,name,size,digest,state,created_at}"],deadline,35))
        detail=json.loads(self.gh(["api",root,"--jq","{tag_name, assets:[.assets[].id]}"],deadline,25))
        if detail.get("tag_name")!=tag or sorted(r["id"] for r in rows)!=sorted(detail.get("assets",[])) or len(set(r["id"] for r in rows))!=len(rows):
            raise ValueError("incomplete/concurrent release inventory")
        return rows

    def storage(self,deadline):
        releases=self.releases(deadline);by_tag={tag:self.assets(tag,rid,deadline) for tag,rid in releases.items()}
        return releases,by_tag,inspect_storage(releases,by_tag)

    def refresh(self,deadline,ignore_owned=None):
        # Do not mutate checkout or trust a stale workflow event SHA.
        command(["git","fetch","--no-tags","--depth=1","origin","main"],deadline,35,cwd=ROOT)
        commit=handoff_git(deadline,"rev-parse","FETCH_HEAD")
        if not COMMIT.fullmatch(commit):raise ValueError("latest main absent")
        command(["git","diff","--quiet","HEAD",commit,"--",*RECIPE_PATHS],deadline,20,cwd=ROOT)
        roster,paths=self.open_roster(deadline,True)
        stable,_=self.open_roster(deadline,False)
        if roster!=stable:raise ValueError("open PR roster changed during inventory")
        releases,by_tag,storage=self.storage(deadline)
        current=self.gh(["api","repos/"+self.repo+"/git/ref/heads/main","--jq",".object.sha"],deadline,20).decode().strip()
        if current!=commit:raise ValueError("main changed during inventory")
        # Ignore only the exact claim that this same runner just acquired. All
        # concurrent publication/open source paths remain visible and block it.
        queued=set(storage["queued"])
        assets=[a for rows in by_tag.values() for a in rows]
        if ignore_owned is not None:
            card,asset_id=ignore_owned
            own=[a for a in assets if a.get("id")==asset_id and a.get("name")=="card_"+card+"__claim.json" and valid_uploaded(a)]
            others=[a for a in assets if a.get("id")!=asset_id and any((rx.fullmatch(a["name"]) and rx.fullmatch(a["name"]).group(1)==card) for rx in (CLAIM_RE,BUNDLE_RE,FILE_RE))]
            if len(own)!=1 or others:raise ValueError("owned claim or concurrent candidate mismatch")
            queued.discard(card)
            assets=[a for a in assets if a.get("id")!=asset_id]
        snapshot={"schema":SCHEMA,"source_commit":commit,"open_paths_complete":True,"queued_ids_complete":True,
                  "release_assets_complete":True,"open_paths":sorted(paths),"queued_ids":sorted(queued),"release_assets":assets}
        planned,model=inventory(snapshot,None,commit)
        return planned,model,releases,by_tag,storage

    def ensure_shard(self,tag,commit,releases,deadline):
        if tag in releases:return releases[tag]
        self.gh(["release","create",tag,"--repo",self.repo,"--target",commit,"--prerelease",
                 "--title","Sea Ledger direct card review only "+tag[-2:],
                 "--notes","Source-only generated originals and exact technical/vision HOLD receipts. No game activation or visual approval."],deadline,45)
        found=self.releases(deadline)
        if tag not in found:raise ValueError("created review shard not verified")
        return found[tag]

    def upload(self,tag,rid,path,deadline):
        # No --clobber: GitHub rejects duplicate asset names. Read exact bytes
        # digest and size after upload; partial/unknown assets are durable HOLD.
        self.gh(["release","upload",tag,str(path),"--repo",self.repo],deadline,45)
        rows=self.assets(tag,rid,deadline)
        found=[a for a in rows if a.get("name")==path.name]
        if len(found)!=1 or not valid_uploaded(found[0]) or found[0]["digest"]!="sha256:"+file_sha(path) or found[0]["size"]!=path.stat().st_size:
            raise ValueError("uploaded review asset exact digest unverified")
        return found[0]

    def claim(self,row,source_commit,deadline):
        card=row["id"];tag=shard(card)
        try:
            plan,_,releases,by_tag,_=self.refresh(deadline)
            if not any(r["id"]==card and r["claim_sha256"]==row["claim_sha256"] for r in plan["pending"]):
                raise ValueError("card no longer exact pending")
            rid=self.ensure_shard(tag,plan["source_commit"],releases,deadline)
            rows=by_tag.get(tag,[])
            if len(rows)+3>CAP:raise ValueError("review shard capacity HOLD")
            path=self.out/("card_"+card+"__claim.json")
            rec={"schema":"sea-ledger-direct-card-claim-v1","card_id":card,"claim_sha256":row["claim_sha256"],
                 "source_commit":source_commit,"reserved_main":plan["source_commit"],"run_id":self.run,
                 "run_attempt":self.attempt,"status":"SOURCE_ONLY_CLAIM_HOLD","visual_approval":False,"production_activation":False}
            with path.open("xb") as f:f.write(encoded(rec))
            asset=self.upload(tag,rid,path,deadline)
            self.owned[card]=(asset["id"],tag,rid,row["claim_sha256"])
            return True
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            print("VIBE_CARD_CLAIM_HOLD",card,type(e).__name__,flush=True)
            return False

    def publish(self,receipt,raw,card_path,receipt_path,deadline):
        card=receipt["card_id"]
        try:
            marker,tag,rid,claim=self.owned[card]
            if receipt.get("claim_sha256")!=claim:raise ValueError("owned claim mismatch")
            plan,_,_,by_tag,_=self.refresh(deadline,ignore_owned=(card,marker))
            if not any(r["id"]==card and r["claim_sha256"]==claim for r in plan["pending"]):
                raise ValueError("card source changed or now present/open")
            if len(by_tag[tag])+2>CAP:raise ValueError("card review shard capacity HOLD")
            proof=receipt["format_proof"]
            if (receipt.get("status")!="TECHNICAL_AND_VISION_PASSED_REVIEW_HOLD"
                or receipt.get("visual_approval") is not False or receipt.get("production_activation") is not False
                or receipt.get("exposure",{}).get("answer")!="NO" or receipt.get("semantic",{}).get("answer")!="YES"
                or receipt.get("source_name")!=raw.name or receipt.get("candidate_name")!=card_path.name
                or any(p.is_symlink() or not p.is_file() for p in (raw,card_path,receipt_path))
                or not 0<raw.stat().st_size<=MAX_SOURCE or not 0<card_path.stat().st_size<=MAX_SOURCE
                or not 0<receipt_path.stat().st_size<=128*1024):
                raise ValueError("qualified exact source/candidate/receipt mismatch")
            # One atomic qualified bundle; failed/ambiguous raw art is NEVER
            # published. No extraction or automatic game use in this lane.
            members=[(raw.name,raw.read_bytes(),proof["raw_sha256"]),(card_path.name,card_path.read_bytes(),proof["card_sha256"]),
                     (receipt_path.name,receipt_path.read_bytes(),digest(encoded(receipt)))]
            if any(digest(data)!=expected for _,data,expected in members):
                raise ValueError("qualified bundle bytes changed")
            tmp=self.out/("card_"+card+"__"+claim+"__bundle.tmp")
            with zipfile.ZipFile(tmp,"x",compression=zipfile.ZIP_STORED) as z:
                for name,data,_ in members:
                    info=zipfile.ZipInfo(name,date_time=(1980,1,1,0,0,0));info.compress_type=zipfile.ZIP_STORED
                    z.writestr(info,data)
            bundle=self.out/("card_"+card+"__"+claim+"__qualified_"+file_sha(tmp)+".zip")
            if bundle.exists():raise ValueError("local bundle already exists")
            tmp.rename(bundle)
            asset=self.upload(tag,rid,bundle,deadline)
            print("VIBE_CARD_REVIEW_BUNDLE",card,asset["id"],asset["digest"],flush=True)
            return True
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            print("VIBE_CARD_PUBLICATION_HOLD",card,type(e).__name__,flush=True)
            return False

    def creature_turn(self,deadline):
        releases,by_tag,state=self.storage(deadline)
        if not state["turn_pending"]:return
        asset_id,card,tag=state["latest_claim"]
        if len(by_tag[tag])+1>CAP:raise ValueError("creature turn marker capacity HOLD")
        path=self.out/("card_"+card+"__creature_turn_"+str(asset_id)+".json")
        with path.open("xb") as f:f.write(encoded({"schema":"sea-ledger-direct-card-creature-turn-v1","claim_asset_id":asset_id,
             "card_id":card,"run_id":self.run,"run_attempt":self.attempt,"status":"CREATURE_ATTEMPT_SELECTED"}))
        self.upload(tag,releases[tag],path,deadline)
        print("VIBE_ART_CREATURE_TURN",asset_id,flush=True)

def read_creature_plan(path):
    pairs={}
    for line in path.read_text().splitlines():
        k,sep,v=line.partition("=")
        if not sep or k in pairs:raise ValueError("existing creature planner output invalid")
        pairs[k]=v
    if set(pairs)!={"pending","leopard","planned_subjects"} or pairs["pending"] not in ("true","false") or pairs["leopard"] not in ("true","false") or pairs["planned_subjects"] not in ("0","1","2"):
        raise ValueError("existing creature planner output incomplete")
    if (pairs["pending"]=="true")!=(pairs["planned_subjects"]!="0") or pairs["leopard"]=="true" and pairs["pending"]!="true":
        raise ValueError("existing creature planner counts inconsistent")
    return pairs

def cli_entry(argv,draw_command):
    mode=argv[0]
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--out",type=Path,required=True)
    p.add_argument("--creature-plan",type=Path)
    p.add_argument("--cli",type=Path);p.add_argument("--models",type=Path)
    a=p.parse_args(argv[1:])
    if mode=="--card-controller-plan":
        original=read_creature_plan(a.creature_plan)
        try:
            controller=Controller(a.out)
            plan,_,_,by_tag,state=controller.refresh(time.monotonic()+120)
            usable=[row for row in plan["pending"] if len(by_tag.get(shard(row["id"]),[]))+3<=CAP]
            lane=choose_lane(original["pending"]=="true",bool(usable),state)
            print("VIBE_DIRECT_CARD_PLAN",json.dumps({"pending":len(usable),"present":len(plan["present"]),
                  "lane":lane,"open_or_source_hold":len(plan["source_or_open_hold"]),"queued_hold":len(plan["queued_hold"])}),flush=True)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            print("VIBE_CARD_CONTROLLER_INVENTORY_HOLD",type(e).__name__,flush=True)
            lane="creature" if original["pending"]=="true" else "none"
        if lane=="card":original={"pending":"true","leopard":"false","planned_subjects":str(min(2,len(usable)))}
        with open(os.environ["GITHUB_OUTPUT"],"a") as f:
            for k,v in original.items():print(k+"="+v,file=f)
            print("lane="+lane,file=f)
        return
    # This executes only after the existing model installation step.
    try:
        controller=Controller(a.out)
        started=float(os.environ["VIBE_JOB_STARTED_UNIX"])
        hard=time.monotonic()+started+JOB_LIMIT-JOB_TAIL-time.time()
        deadline=min(hard,time.monotonic()+120)
        if mode=="--card-controller-creature-turn":
            controller.creature_turn(deadline);return
        if mode!="--card-controller-run" or not a.cli or not a.models:raise ValueError("existing card stage arguments missing")
        plan,model,_,by_tag,state=controller.refresh(deadline)
        # An already claimed card from another attempt requests a creature
        # turn, never start another card on a stale controller decision.
        original=read_creature_plan(a.creature_plan)
        plan["pending"]=[r for r in plan["pending"] if len(by_tag.get(shard(r["id"]),[]))+3<=CAP]
        if choose_lane(original["pending"]=="true",bool(plan["pending"]),state)!="card":
            print("VIBE_CARD_CONTROLLER_STALE_HOLD",flush=True);return
        os.environ["VIBE_DIRECT_CARDS"]="1"
        stage(plan,model,a.cli,a.models,a.out,draw_command,reserve=controller.claim,publish=controller.publish)
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
        print("VIBE_CARD_CONTROLLER_HOLD",type(e).__name__,flush=True)
