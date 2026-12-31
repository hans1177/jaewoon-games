#!/usr/bin/env python3
"""Existing automatic char_design controller: alternate direct cards and creatures.
No new job/schedule/provider, permission or production activation. Card-only
review storage shards preserve the existing Concepts/native release capacity.
"""
import argparse
import base64
import binascii
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import time
import zipfile

from card_art_stage import (GAME,PREFIX,SCHEMA,RECIPE,ID,HEX,COMMIT,encoded,digest,file_sha,inventory,stage,
                            canonical_paths,MAX_SOURCE,GEN_BUDGET,JOB_LIMIT,JOB_TAIL,CONTROL_BUDGET)
from char_handoff import command, git as handoff_git

ROOT=GAME.parents[1]
TAG_BASE="sea-ledger-card-review-v1-"
SHARDS=8
INVENTORY_BUDGET=900  # Full 4,800+ PR roster; existing job limit unchanged.
HEAD_ALIAS_BATCH=32  # immutable commit objects, not nested moving PR pages
HEAD_ALIAS_WORKERS=2
HEAD_REST_FALLBACK_MAX=32
ROSTER_STABILITY_RETRIES=1  # One complete canonical-path change only, same deadline.
ROSTER_PAGE_RESTARTS=1  # One partial total-drift restart per refresh, same deadline.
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

# Direct-card planning needs only the exact canonical source paths in open
# PR heads. A head snapshot is a conservative superset of source additions:
# an inherited artwork also blocks a missing main card. A path deleted from
# the head cannot introduce a competing original; existing main paths remain
# blocked separately by inventory(). No partial changed-file list is trusted.
TREE_MODES={0o40000,0o100644,0o100755,0o120000,0o160000}
CARD_DIRS=(("assets","cards"),("tools","cardart","references"))

def exact_tree(sha,entries,*,graphql):
    """Prove completeness by rebuilding the Git tree object, not a page count."""
    if not isinstance(sha,str) or not COMMIT.fullmatch(sha) or not isinstance(entries,list) or len(entries)>50000:
        raise ValueError("exact PR tree unavailable")
    seen={}
    for row in entries:
        if not isinstance(row,dict):raise ValueError("invalid PR tree entry")
        try:
            name=base64.b64decode(row["nameRaw"],validate=True) if graphql else row["path"].encode("utf-8")
            mode=row["mode"] if graphql else int(row["mode"],8)
            oid=row["oid"] if graphql else row["sha"]
        except (KeyError,TypeError,ValueError,AttributeError,binascii.Error,UnicodeError):
            raise ValueError("invalid PR tree entry") from None
        if (not name or b"/" in name or b"\x00" in name or name in (b".",b"..") or name in seen
            or type(mode) is not int or mode not in TREE_MODES or not isinstance(oid,str) or not COMMIT.fullmatch(oid)):
            raise ValueError("invalid PR tree entry")
        seen[name]=(mode,oid)
    body=b"".join(format(mode,"o").encode()+b" "+name+b"\x00"+bytes.fromhex(oid)
                  for name,(mode,oid) in sorted(seen.items(),key=lambda x:x[0]+(b"/" if x[1][0]==0o40000 else b"")))
    if hashlib.sha1(b"tree "+str(len(body)).encode()+b"\x00"+body).hexdigest()!=sha:
        raise ValueError("PR tree object hash mismatch")
    return seen

def child_tree(entries,name):
    item=entries.get(name.encode())
    if item is None:return None
    if item[0]!=0o40000:raise ValueError("canonical PR folder is not a tree")
    return item[1]

def source_entries(entries,folder):
    """Exact canonical path -> verified Git mode/object identity."""
    paths={}
    for name,identity in entries.items():
        try:n=name.decode("ascii")
        except UnicodeDecodeError:continue
        if folder==CARD_DIRS[0]:
            if not n.endswith(".webp") or not ID.fullmatch(n[:-5]):continue
        else:
            suffix=next((v for v in ("_reference.png","_reference.receipt.json") if n.endswith(v)),None)
            if suffix is None or not ID.fullmatch(n[:-len(suffix)]):continue
        paths[PREFIX+"/".join(folder)+"/"+n]=identity
    return paths

def source_names(entries,folder):
    # Preserve the existing path-only projection for callers.
    return set(source_entries(entries,folder))

# Emit only closed diagnostic codes and bounded counts. Never print raw CLI
# stderr, exception messages, paths, PR numbers, release IDs or tokens.
INVENTORY_PHASES=("runner_context","fetch_main","source_pin","open_pr_files_roster",
                  "open_pr_files","open_pr_heads","open_pr_stable_roster","release_list",
                  "release_assets","storage_validation","main_recheck","claim_identity","planner")
INVENTORY_REASONS={
    "existing single scheduled creator only":"CONTEXT_REFUSED",
    "unexpected project":"CONTEXT_REFUSED",
    "invalid existing run identity":"CONTEXT_REFUSED",
    "dedicated runner stage unavailable":"CONTEXT_REFUSED",
    "latest main absent":"MAIN_ABSENT",
    "open PR GraphQL inventory unavailable":"GRAPHQL_RESPONSE_REFUSED",
    "open PR GraphQL access refused":"GRAPHQL_ACCESS_REFUSED",
    "open PR GraphQL limit refused":"GRAPHQL_LIMIT_REFUSED",
    "open PR GraphQL query refused":"GRAPHQL_QUERY_REFUSED",
    "absent open PR connection":"PR_CONNECTION_ABSENT",
    "incomplete open PR":"PR_CONNECTION_INCOMPLETE",
    "invalid open PR pagination":"PR_PAGINATION_INVALID",
    "unstable open PR inventory":"PR_ROSTER_UNSTABLE",
    "unstable open PR roster":"PR_ROSTER_UNSTABLE",
    "open PR total changed during pagination":"PR_ROSTER_TOTAL_CHANGED",
    "repeated open PR cursor":"PR_PAGINATION_INVALID",
    "invalid open PR identity":"PR_IDENTITY_INVALID",
    "incomplete open PR roster":"PR_ROSTER_INCOMPLETE",
    "absent PR path connection":"PR_FILES_CONNECTION_ABSENT",
    "incomplete PR path":"PR_FILES_CONNECTION_INCOMPLETE",
    "invalid PR path pagination":"PR_FILES_PAGINATION_INVALID",
    "unstable PR path inventory":"PR_FILES_UNSTABLE",
    "unstable PR paths":"PR_FILES_UNSTABLE",
    "duplicate/invalid PR path":"PR_FILES_IDENTITY_INVALID",
    "PR changed during inventory":"PR_CHANGED",
    "partial PR path inventory":"PR_FILES_INCOMPLETE",
    "REST PR detail refused":"PR_REST_DETAIL_REFUSED",
    "REST PR file inventory incomplete":"PR_REST_FILES_INCOMPLETE",
    "REST PR file cap exceeded":"PR_REST_FILE_CAP_EXCEEDED",
    "exact PR tree unavailable":"PR_TREE_UNAVAILABLE",
    "invalid PR tree entry":"PR_TREE_ENTRY_INVALID",
    "PR tree object hash mismatch":"PR_TREE_HASH_MISMATCH",
    "canonical PR folder is not a tree":"PR_TREE_FOLDER_INVALID",
    "exact PR head unavailable":"PR_HEAD_UNAVAILABLE",
    "incomplete exact PR head batch":"PR_HEAD_BATCH_INCOMPLETE",
    "exact PR head object mismatch":"PR_HEAD_OBJECT_MISMATCH",
    "exact PR head REST fallback cap":"PR_HEAD_FALLBACK_CAP",
    "open PR roster changed during inventory":"PR_ROSTER_CHANGED",
    "open PR canonical paths changed during inventory":"PR_CANONICAL_PATHS_CHANGED",
    "main changed during inventory":"MAIN_CHANGED",
    "incomplete API inventory":"STORAGE_INVENTORY_INCOMPLETE",
    "invalid exact review storage release":"STORAGE_RELEASE_INVALID",
    "incomplete/concurrent release inventory":"STORAGE_ASSETS_INCOMPLETE",
    "unexpected storage shard inventory":"STORAGE_SHARD_INVALID",
    "invalid storage shard capacity":"STORAGE_CAPACITY_INVALID",
    "invalid release asset row":"STORAGE_ASSET_INVALID",
    "duplicate release asset name":"STORAGE_ASSET_DUPLICATE",
    "unknown asset in dedicated card shard":"STORAGE_ASSET_UNKNOWN",
    "card in wrong deterministic shard":"STORAGE_SHARD_INVALID",
    "invalid claim creation receipt":"STORAGE_CLAIM_INVALID",
    "owned claim or concurrent candidate mismatch":"CLAIM_IDENTITY_MISMATCH",
    "invalid exact source commit":"SOURCE_COMMIT_INVALID",
    "unexpected canonical checkout":"SOURCE_CHECKOUT_INVALID",
    "existing free model configuration mismatch":"MODEL_CONFIG_MISMATCH",
    "duplicate JSON key":"SOURCE_JSON_DUPLICATE",
    "canonical Explore/commit unavailable":"CANONICAL_SOURCE_UNAVAILABLE",
    "noncanonical card ID":"CANONICAL_CARD_INVALID",
    "existing free provider identity unavailable":"MODEL_IDENTITY_INVALID",
    "trusted controller inventory incomplete or stale":"PLANNER_SNAPSHOT_INVALID",
    "invalid/incomplete open_paths":"PLANNER_OPEN_PATHS_INVALID",
    "invalid/incomplete queued_ids":"PLANNER_QUEUED_IDS_INVALID",
    "invalid local claim":"PLANNER_LOCAL_CLAIM_INVALID",
    "invalid release inventory":"PLANNER_RELEASE_INVENTORY_INVALID",
    "invalid/duplicate release inventory identity":"PLANNER_RELEASE_IDENTITY_INVALID",
    "job-tail/handoff time budget exhausted":"TIME_BUDGET_EXHAUSTED",
    "handoff subprocess timed out; owned process group stopped":"OWNED_SUBPROCESS_TIMEOUT",
}
INVENTORY_COUNTS=("file_roster_pages","file_roster_expected","file_roster_seen",
                  "stable_roster_pages","stable_roster_expected","stable_roster_seen",
                  "extra_pr_file_pages","rest_pr_file_fallbacks","release_shards",
                  "pr_tree_roots","pr_tree_batches","pr_tree_rest_fallbacks","pr_tree_unique",
                  "pr_head_expected","pr_head_seen","pr_head_batches","pr_head_rest_fallbacks","pr_head_cache_hits","pr_roster_retries","pr_roster_page_restarts","pr_roster_prior_total","pr_roster_equivalent_paths","pr_roster_path_changes")

def inventory_diagnostic(exc,controller):
    phase=getattr(controller,"inventory_phase","runner_context")
    if phase not in INVENTORY_PHASES:phase="runner_context"
    kind=type(exc).__name__
    if kind not in ("ValueError","KeyError","TypeError","OSError","FileNotFoundError","CalledProcessError","TimeoutExpired","JSONDecodeError"):
        kind="Other"
    reason="UNCLASSIFIED"
    if isinstance(exc,json.JSONDecodeError):reason="JSON_DECODE_REFUSED"
    elif isinstance(exc,ValueError):
        msg=str(exc)
        reason=INVENTORY_REASONS.get(msg,"UNCLASSIFIED")
        if msg.startswith("handoff command failed: "):
            reason="OWNED_COMMAND_FAILED"
            normalized=msg.lower()
            if any(x in normalized for x in ("rate limit","http 429","secondary rate")):
                reason="API_RATE_REFUSED"
            elif any(x in normalized for x in ("resource not accessible by integration","http 401","bad credentials","requires authentication")):
                reason="API_AUTH_OR_ACCESS_REFUSED"
            elif "http 403" in normalized:
                reason="API_ACCESS_OR_LIMIT_REFUSED"
            elif any(x in normalized for x in ("http 500","http 502","http 503","http 504")):
                reason="API_SERVICE_REFUSED"
            elif "http 404" in normalized:
                reason="API_OBJECT_NOT_FOUND"
            elif any(x in normalized for x in ("context deadline exceeded","i/o timeout","connection reset","tls handshake timeout")):
                reason="API_TRANSPORT_REFUSED"
    elif isinstance(exc,subprocess.TimeoutExpired):reason="OWNED_SUBPROCESS_TIMEOUT"
    elif isinstance(exc,subprocess.CalledProcessError):reason="OWNED_COMMAND_FAILED"
    counts=getattr(controller,"inventory_counts",{})
    bounded={k:v for k,v in counts.items() if k in INVENTORY_COUNTS and type(v) is int and 0<=v<=50000}
    return {"phase":phase,"reason":reason,"exception":kind,"counts":bounded}

def authorized_auto_event(env):
    """Permit only the existing main workflow's explicitly requested immediate run."""
    event=env.get("GITHUB_EVENT_NAME")
    if event=="schedule":
        return True  # existing scheduled path unchanged
    if event not in ("workflow_dispatch","push"):
        return False
    if env.get("GITHUB_WORKFLOW_REF")!="hans1177/jaewoon-games/.github/workflows/sea-ledger-build.yml@refs/heads/main":
        return False
    try:
        path=Path(env["GITHUB_EVENT_PATH"])
        if not path.is_file() or path.stat().st_size>2*1024*1024:
            return False
        doc=json.loads(path.read_text(encoding="utf-8"))
        repo=doc.get("repository",{})
        if repo.get("full_name")!="hans1177/jaewoon-games" or repo.get("private") is not False:
            return False
        if event=="workflow_dispatch":
            inputs=doc.get("inputs",{})
            return inputs.get("auto_artwork") in (True,"true") and inputs.get("char_design") in (False,"false",None)
        commit=doc.get("head_commit",{})
        message=commit.get("message","")
        return (doc.get("ref")=="refs/heads/main" and commit.get("id")==env.get("GITHUB_SHA")
                and bool(re.fullmatch(r"[0-9a-f]{40}",env.get("GITHUB_SHA","")))
                and "[vibe-artwork-now]" in message)
    except (OSError,KeyError,TypeError,ValueError,AttributeError):
        return False


class Controller:
    def __init__(self,out):
        self.out=out
        self.inventory_phase="runner_context"
        self.inventory_counts={}
        if (os.environ.get("VIBE_AUTO")!="1" or not authorized_auto_event(os.environ)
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
        self.tree_cache={}  # immutable, cryptographically verified content only
        self.head_roots={}  # exact commit -> proven godot-games tree (or proven absence)
        self.validated_roster=None
        self.validated_paths=None

    def gh(self,args,deadline,limit=30):
        return command(["gh",*args],deadline,limit,token=True)[1]

    def graphql(self,query,variables,deadline):
        options=["api","graphql","-f","query="+query]
        for k,v in variables.items():
            if v is None:continue
            options+=["-F" if isinstance(v,int) else "-f",k+"="+str(v)]
        response=json.loads(self.gh(options,deadline))
        if response.get("errors") or not isinstance(response.get("data"),dict):
            # GitHub may return GraphQL errors with a successful transport.
            # Classify only documented/static categories, not message text.
            errors=response.get("errors")
            types={e["type"] for e in errors if isinstance(e,dict) and isinstance(e.get("type"),str)} if isinstance(errors,list) else set()
            if types.intersection({"FORBIDDEN","UNAUTHORIZED","RESOURCE_NOT_ACCESSIBLE"}):
                raise ValueError("open PR GraphQL access refused")
            if types.intersection({"RATE_LIMITED","MAX_NODE_LIMIT_EXCEEDED"}):
                raise ValueError("open PR GraphQL limit refused")
            if types.intersection({"GRAPHQL_VALIDATION_FAILED","GRAPHQL_PARSE_FAILED"}):
                raise ValueError("open PR GraphQL query refused")
            raise ValueError("open PR GraphQL inventory unavailable")
        return response["data"]["repository"]

    def rest_tree(self,sha,deadline):
        if sha in self.tree_cache:return self.tree_cache[sha]
        if not isinstance(sha,str) or not COMMIT.fullmatch(sha):raise ValueError("exact PR tree unavailable")
        row=json.loads(self.gh(["api","repos/"+self.repo+"/git/trees/"+sha],deadline,25))
        if not isinstance(row,dict) or row.get("sha")!=sha or row.get("truncated") is not False:
            raise ValueError("exact PR tree unavailable")
        proven=exact_tree(sha,row.get("tree"),graphql=False)
        self.tree_cache[sha]=proven
        self.inventory_counts["pr_tree_rest_fallbacks"]=self.inventory_counts.get("pr_tree_rest_fallbacks",0)+1
        return proven

    def head_rest_fallback(self,deadline,head,tree_sha=None):
        # An inaccessible or incomplete object may use a bounded exact REST
        # proof; never turn a batch failure into thousands of per-PR calls.
        n=self.inventory_counts.get("pr_head_rest_fallbacks",0)
        if n>=HEAD_REST_FALLBACK_MAX:raise ValueError("exact PR head REST fallback cap")
        self.inventory_counts["pr_head_rest_fallbacks"]=n+1
        if tree_sha is None:
            row=json.loads(self.gh(["api","repos/"+self.repo+"/git/commits/"+head,"--jq","{sha,tree:.tree.sha}"],deadline,25))
            if not isinstance(row,dict) or row.get("sha")!=head or not isinstance(row.get("tree"),str) or not COMMIT.fullmatch(row["tree"]):
                raise ValueError("exact PR head unavailable")
            tree_sha=row["tree"]
        return self.rest_tree(tree_sha,deadline)

    def head_root(self,node,head,deadline):
        # Each alias requests the immutable exact Git object identified by
        # the complete open roster. A missing response is not absent art.
        if node is None:return self.head_rest_fallback(deadline,head)
        if not isinstance(node,dict) or node.get("oid")!=head:
            raise ValueError("exact PR head object mismatch")
        root=node.get("tree")
        if isinstance(root,dict) and isinstance(root.get("oid"),str) and COMMIT.fullmatch(root["oid"]):
            sha=root["oid"]
            if sha not in self.tree_cache:
                try:self.tree_cache[sha]=exact_tree(sha,root.get("entries"),graphql=True)
                except ValueError:self.head_rest_fallback(deadline,head,sha)
            return self.tree_cache[sha]
        return self.head_rest_fallback(deadline,head)

    def load_head_roots(self,heads,deadline):
        if any(not isinstance(head,str) or not COMMIT.fullmatch(head) for head in heads):
            raise ValueError("exact PR head unavailable")
        # Resolve each unique immutable commit once. A changed open roster can
        # reuse exact head proofs, but still requires the full stable roster.
        todo=sorted(set(heads)-set(self.head_roots))
        self.inventory_counts["pr_head_expected"]=len(heads)
        self.inventory_counts["pr_head_cache_hits"]=len(heads)-len(todo)
        self.inventory_counts["pr_head_seen"]=len(heads)-len(todo)
        self.inventory_counts["pr_head_batches"]=0
        # Keep the same per-refresh fallback cap across the bounded retry.
        self.inventory_counts.setdefault("pr_head_rest_fallbacks",0)
        groups=[todo[i:i+HEAD_ALIAS_BATCH] for i in range(0,len(todo),HEAD_ALIAS_BATCH)]
        def read_group(group):
            fields=" ".join('h'+str(j)+':object(oid:"'+head+'"){... on Commit{oid tree{oid entries{nameRaw mode oid}}}}' for j,head in enumerate(group))
            q=("query($owner:String!,$name:String!){repository(owner:$owner,name:$name){"+fields+"}}")
            rows=self.graphql(q,{"owner":self.owner,"name":self.name},deadline)
            if not isinstance(rows,dict) or set(rows)!={"h"+str(j) for j in range(len(group))}:
                raise ValueError("incomplete exact PR head batch")
            return group,rows
        # Fewer objects per query and no nested pullRequests/commits
        # connections. Only bounded parallel requests; verify Git tree bytes
        # and mutate caches on caller thread. Never accept partial coverage.
        with ThreadPoolExecutor(max_workers=HEAD_ALIAS_WORKERS) as pool:
            for i in range(0,len(groups),HEAD_ALIAS_WORKERS):
                for group,rows in pool.map(read_group,groups[i:i+HEAD_ALIAS_WORKERS]):
                    self.inventory_counts["pr_head_batches"]+=1
                    for j,head in enumerate(group):
                        root=self.head_root(rows["h"+str(j)],head,deadline)
                        self.head_roots[head]=child_tree(root,"godot-games")
                        self.inventory_counts["pr_head_seen"]+=1
        if not set(heads).issubset(self.head_roots):raise ValueError("incomplete exact PR head batch")
        return {self.head_roots[h] for h in heads if self.head_roots[h] is not None}

    def load_trees(self,shas,deadline):
        # Query only the small set of unique, immutable directory IDs; reuse
        # exact proofs across branches and the pre-claim/pre-publish rechecks.
        todo=sorted(set(shas)-set(self.tree_cache))
        if any(not isinstance(sha,str) or not COMMIT.fullmatch(sha) for sha in todo):raise ValueError("exact PR tree unavailable")
        for i in range(0,len(todo),30):
            group=todo[i:i+30]
            fields=" ".join('t'+str(j)+':object(oid:"'+sha+'"){... on Tree{oid entries{nameRaw mode oid}}}' for j,sha in enumerate(group))
            q=("query($owner:String!,$name:String!){repository(owner:$owner,name:$name){"+fields+"}}")
            rows=self.graphql(q,{"owner":self.owner,"name":self.name},deadline)
            self.inventory_counts["pr_tree_batches"]=self.inventory_counts.get("pr_tree_batches",0)+1
            for j,sha in enumerate(group):
                row=rows.get("t"+str(j)) if isinstance(rows,dict) else None
                if isinstance(row,dict) and row.get("oid")==sha:
                    try:self.tree_cache[sha]=exact_tree(sha,row.get("entries"),graphql=True)
                    except ValueError:self.rest_tree(sha,deadline)
                else:self.rest_tree(sha,deadline)
            self.inventory_counts["pr_tree_unique"]=len(self.tree_cache)

    def descend_trees(self,shas,name,deadline):
        self.load_trees(shas,deadline)
        return {child for sha in shas if (child:=child_tree(self.tree_cache[sha],name)) is not None}

    def open_roster(self,deadline,with_files):
        # A count change in the middle of pagination invalidates *every*
        # identity from that partial snapshot. Retry from the first page only
        # once per refresh. Cursor loops, identity faults and API failures
        # still fail closed immediately; never reuse partial paths or counts.
        while True:
            try:
                roster=self.read_open_roster(deadline,with_files)
                break
            except ValueError as exc:
                used=self.inventory_counts.get("pr_roster_page_restarts",0)
                if str(exc)!="open PR total changed during pagination" or used>=ROSTER_PAGE_RESTARTS:
                    raise
                self.inventory_counts["pr_roster_page_restarts"]=used+1
        return roster

    def read_open_roster(self,deadline,with_files):
        fields="number headRefOid baseRefName"
        def query(fields):
            return ("query($owner:String!,$name:String!,$cursor:String){repository(owner:$owner,name:$name){"
                    "pullRequests(states:OPEN,baseRefName:\"main\",orderBy:{field:CREATED_AT,direction:ASC},first:100,after:$cursor){totalCount pageInfo{hasNextPage endCursor} nodes{"+fields+"}}}}")
        q=query(fields)
        seen={};paths=set();cursor=None;expected=None;cursors=set()
        prefix="file_roster" if with_files else "stable_roster"
        self.inventory_counts[prefix+"_pages"]=0
        self.inventory_counts[prefix+"_seen"]=0
        def page_ids(nodes):
            ids=[]
            for pr in nodes:
                n=pr.get("number");head=pr.get("headRefOid")
                if not isinstance(n,int) or not isinstance(head,str) or not COMMIT.fullmatch(head) or pr.get("baseRefName")!="main":
                    raise ValueError("invalid open PR identity")
                ids.append((n,head))
            return ids
        while True:
            c=self.graphql(q,{"owner":self.owner,"name":self.name,"cursor":cursor},deadline)["pullRequests"]
            total,nodes,next_cursor=validate_pr_connection(c,seen,"open PR")
            self.inventory_counts[prefix+"_pages"]+=1
            self.inventory_counts[prefix+"_expected"]=total
            if expected is None:expected=total
            if total!=expected:
                self.inventory_counts["pr_roster_prior_total"]=expected
                raise ValueError("open PR total changed during pagination")
            if next_cursor is not None:
                if next_cursor in cursors:raise ValueError("repeated open PR cursor")
                cursors.add(next_cursor)
            identities=page_ids(nodes)
            for n,head in identities:
                if n in seen:raise ValueError("invalid open PR identity")
                seen[n]=head
                self.inventory_counts[prefix+"_seen"]=len(seen)
            if next_cursor is None:break
            cursor=next_cursor
        if len(seen)!=expected:raise ValueError("incomplete open PR roster")
        if with_files:paths=self.paths_for_roster(seen,deadline)
        return seen,paths

    def paths_for_roster(self,seen,deadline):
        # Only called for a complete, freshly validated roster. The head
        # identities and each immutable tree must still be proven exactly.
        self.inventory_phase="open_pr_heads"
        roots=self.load_head_roots(set(seen.values()),deadline)
        self.inventory_phase="open_pr_files"
        self.inventory_counts["pr_tree_roots"]=len(roots)
        games=self.descend_trees(roots,"sea-ledger",deadline)
        paths={}
        for folder in CARD_DIRS:
            shas=games
            for part in folder:shas=self.descend_trees(shas,part,deadline)
            self.load_trees(shas,deadline)
            for sha in shas:
                for path,identity in source_entries(self.tree_cache[sha],folder).items():
                    paths.setdefault(path,set()).add(identity)
        # Multiple heads inheriting the same exact object do not create a
        # new claim, but any distinct relevant mode/blob changes projection.
        return {path:frozenset(identities) for path,identities in paths.items()}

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
        self.inventory_phase="release_list"
        releases=self.releases(deadline)
        self.inventory_counts["release_shards"]=len(releases)
        self.inventory_phase="release_assets"
        by_tag={tag:self.assets(tag,rid,deadline) for tag,rid in releases.items()}
        self.inventory_phase="storage_validation"
        return releases,by_tag,inspect_storage(releases,by_tag)

    def refresh(self,deadline,ignore_owned=None):
        # Do not mutate checkout or trust a stale workflow event SHA.
        self.inventory_counts={"extra_pr_file_pages":0}
        self.inventory_phase="fetch_main"
        command(["git","fetch","--no-tags","--depth=1","origin","main"],deadline,35,cwd=ROOT)
        commit=handoff_git(deadline,"rev-parse","FETCH_HEAD")
        if not COMMIT.fullmatch(commit):raise ValueError("latest main absent")
        self.inventory_phase="source_pin"
        command(["git","diff","--quiet","HEAD",commit,"--",*RECIPE_PATHS],deadline,20,cwd=ROOT)
        self.inventory_phase="open_pr_files_roster"
        # A complete fresh roster with the same exact head IDs can reuse the
        # immutable tree proof within this run. Changed rosters are rescanned,
        # and the existing second roster read still catches concurrent changes.
        roster=None
        if self.validated_roster is not None:
            current,_=self.open_roster(deadline,False)
            roster=current
            if current==self.validated_roster:
                paths=dict(self.validated_paths)
            else:
                paths=self.paths_for_roster(current,deadline)
        if roster is None:roster,paths=self.open_roster(deadline,True)
        for retry in range(ROSTER_STABILITY_RETRIES+1):
            self.inventory_phase="open_pr_stable_roster"
            stable,_=self.open_roster(deadline,False)
            if roster==stable:break
            # Two complete, independently validated rosters can differ in
            # unrelated PR numbers/heads without changing the only open-PR
            # input used by the missing-card planner: canonical paths and exact
            # mode/blob identities, not unrelated file or head churn.
            # Resolve every new head through the existing exact Git object
            # proof before comparing. Never compare counts or reuse partial
            # rosters; never union old snapshots, subtract, or guess absent paths.
            stable_paths=self.paths_for_roster(stable,deadline)
            self.inventory_phase="open_pr_stable_roster"
            if paths==stable_paths:
                self.inventory_counts["pr_roster_equivalent_paths"]=1
                roster,paths=stable,stable_paths
                break
            self.inventory_counts["pr_roster_path_changes"]=retry+1
            if retry==ROSTER_STABILITY_RETRIES:raise ValueError("open PR canonical paths changed during inventory")
            # A real canonical-path or object change must still obtain a second
            # equivalent complete snapshot, within the original deadline.
            self.inventory_counts["pr_roster_retries"]=retry+1
            roster,paths=stable,stable_paths
        self.validated_roster=dict(roster);self.validated_paths=dict(paths)
        releases,by_tag,storage=self.storage(deadline)
        self.inventory_phase="main_recheck"
        current=self.gh(["api","repos/"+self.repo+"/git/ref/heads/main","--jq",".object.sha"],deadline,20).decode().strip()
        if current!=commit:raise ValueError("main changed during inventory")
        # Ignore only the exact claim that this same runner just acquired. All
        # concurrent publication/open source paths remain visible and block it.
        queued=set(storage["queued"])
        assets=[a for rows in by_tag.values() for a in rows]
        if ignore_owned is not None:
            self.inventory_phase="claim_identity"
            card,asset_id=ignore_owned
            own=[a for a in assets if a.get("id")==asset_id and a.get("name")=="card_"+card+"__claim.json" and valid_uploaded(a)]
            others=[a for a in assets if a.get("id")!=asset_id and any((rx.fullmatch(a["name"]) and rx.fullmatch(a["name"]).group(1)==card) for rx in (CLAIM_RE,BUNDLE_RE,FILE_RE))]
            if len(own)!=1 or others:raise ValueError("owned claim or concurrent candidate mismatch")
            queued.discard(card)
            assets=[a for a in assets if a.get("id")!=asset_id]
        snapshot={"schema":SCHEMA,"source_commit":commit,"open_paths_complete":True,"queued_ids_complete":True,
                  "release_assets_complete":True,"open_paths":sorted(paths),"queued_ids":sorted(queued),"release_assets":assets}
        self.inventory_phase="planner"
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
        controller=None
        try:
            controller=Controller(a.out)
            plan,_,_,by_tag,state=controller.refresh(time.monotonic()+INVENTORY_BUDGET)
            usable=[row for row in plan["pending"] if len(by_tag.get(shard(row["id"]),[]))+3<=CAP]
            lane=choose_lane(original["pending"]=="true",bool(usable),state)
            print("VIBE_DIRECT_CARD_PLAN",json.dumps({"pending":len(usable),"present":len(plan["present"]),
                  "lane":lane,"open_or_source_hold":len(plan["source_or_open_hold"]),"queued_hold":len(plan["queued_hold"])}),flush=True)
        except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError) as e:
            print("VIBE_CARD_CONTROLLER_INVENTORY_HOLD",json.dumps(inventory_diagnostic(e,controller),sort_keys=True),flush=True)
            lane="creature" if original["pending"]=="true" else "none"
        if lane=="card":original={"pending":"true","leopard":"false","planned_subjects":str(min(2,len(usable)))}
        with open(os.environ["GITHUB_OUTPUT"],"a") as f:
            for k,v in original.items():print(k+"="+v,file=f)
            print("lane="+lane,file=f)
        return
    # This executes only after the existing model installation step.
    controller=None
    try:
        controller=Controller(a.out)
        started=float(os.environ["VIBE_JOB_STARTED_UNIX"])
        hard=time.monotonic()+started+JOB_LIMIT-JOB_TAIL-time.time()
        deadline=min(hard,time.monotonic()+INVENTORY_BUDGET)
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
        print("VIBE_CARD_CONTROLLER_HOLD",json.dumps(inventory_diagnostic(e,controller),sort_keys=True),flush=True)

