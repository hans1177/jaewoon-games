#!/usr/bin/env python3
"""Capacity-safe immutable source-art releases; no changes to generation or acceptance."""
import argparse, hashlib, json, re, subprocess, time
from pathlib import Path

PRIMARY="sea-ledger-concepts"
PREFIX=PRIMARY+"-art-"
CAP=900
TAG_RE=re.compile(re.escape(PREFIX)+r"([0-9]{6})\Z")
REPO_RE=re.compile(r"[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+\Z")
NAME_RE=re.compile(r"[A-Za-z0-9_.-]{1,250}\Z")
def digest(path):
    h=hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda:f.read(1024*1024),b""):h.update(block)
    return "sha256:"+h.hexdigest()
def rows(raw):
    result=[json.loads(line) for line in raw.decode().splitlines() if line.strip()]
    if len(result)>50000 or any(not isinstance(r,dict) for r in result):raise ValueError("invalid art storage inventory")
    return result
class ArtStore:
    def __init__(self,repo,deadline=None):
        if not REPO_RE.fullmatch(repo):raise ValueError("invalid repo")
        self.repo=repo;self.deadline=deadline or time.monotonic()+180
    def gh(self,*args):
        left=self.deadline-time.monotonic()
        if left<1:raise ValueError("art storage deadline")
        return subprocess.check_output(["gh",*args],timeout=min(45,left),stderr=subprocess.PIPE)
    def inventory(self):
        release_rows=rows(self.gh("api","--paginate","repos/"+self.repo+"/releases?per_page=100","--jq",".[] | {id,tag_name,draft,prerelease,immutable}"))
        found={};by_tag={};names={}
        for r in release_rows:
            tag=r.get("tag_name","")
            if tag!=PRIMARY and not TAG_RE.fullmatch(tag):continue
            if tag in found or type(r.get("id")) is not int or r["id"]<=0 or r.get("draft") is not False:raise ValueError("invalid art release")
            if tag!=PRIMARY and (r.get("prerelease") is not True or r.get("immutable") is not False):raise ValueError("invalid art shard")
            found[tag]=r["id"]
        for tag,rid in found.items():
            base="repos/"+self.repo+"/releases/"+str(rid)
            assets=rows(self.gh("api","--paginate",base+"/assets?per_page=100","--jq",".[] | {name,id,size,digest,state}"))
            detail=json.loads(self.gh("api",base,"--jq","{tag_name,assets:[.assets[].id]}"))
            if len(assets)>1000 or detail.get("tag_name")!=tag or sorted(a["id"] for a in assets)!=sorted(detail.get("assets",[])) or len({a["id"] for a in assets})!=len(assets):raise ValueError("incomplete art release inventory")
            by_tag[tag]=assets
            for a in assets:
                name=a.get("name")
                if not isinstance(name,str) or name in names:raise ValueError("duplicate immutable concept name")
                names[name]={**a,"release_tag":tag}
        return found,by_tag,names
    def publish(self,paths):
        paths=list(map(Path,paths))
        if not paths or len(paths)>CAP or len({p.name for p in paths})!=len(paths):raise ValueError("invalid art upload group")
        if any(not NAME_RE.fullmatch(p.name) or not p.is_file() or p.is_symlink() or not p.stat().st_size for p in paths):raise ValueError("invalid art file")
        expected={p.name:(p.stat().st_size,digest(p)) for p in paths}
        found,by_tag,names=self.inventory()
        present=[names[p.name] for p in paths if p.name in names]
        def matches(a):
            return a.get("state")=="uploaded" and (a.get("size"),a.get("digest"))==expected[a["name"]]
        if any(not matches(a) for a in present):raise ValueError("immutable art name conflict")
        if present:
            tags={a["release_tag"] for a in present}
            if len(tags)!=1:raise ValueError("split immutable art group")
            tag=next(iter(tags))
            if len(present)==len(paths):return tag
            if len(by_tag[tag])+len(paths)-len(present)>1000:raise ValueError("partial immutable art group capacity HOLD")
        else:
            # Never write new material into the shared legacy primary.
            shards=sorted(t for t in found if TAG_RE.fullmatch(t))
            tag=next((t for t in reversed(shards) if len(by_tag[t])+len(paths)<=CAP),None)
            if tag is None:
                index=max((int(t[-6:]) for t in shards),default=0)+1
                if index>999999:raise ValueError("art shard namespace exhausted")
                tag=PREFIX+f"{index:06d}"
                # Manual shards can race on creation; re-read authoritative inventory.
                try:self.gh("release","create",tag,"--repo",self.repo,"--target","main","--prerelease","--latest=false","--title","Sea Ledger source art review "+tag[-6:],"--notes","Immutable source-only art and exact receipts. No game activation or visual approval.")
                except subprocess.CalledProcessError:pass
                found,by_tag,names=self.inventory()
                if tag not in found or len(by_tag[tag])+len(paths)>CAP or any(p.name in names for p in paths):raise ValueError("art shard allocation changed")
        missing=[p for p in paths if p.name not in names]
        # Preserve receipt-first/source-last order. Never clobber; partial writes stay HOLD.
        for p in missing:
            if (p.stat().st_size,digest(p))!=expected[p.name]:raise ValueError("art changed during publication")
            self.gh("release","upload",tag,str(p),"--repo",self.repo)
        _,_,after=self.inventory()
        if any(p.name not in after or after[p.name]["release_tag"]!=tag or not matches(after[p.name]) for p in paths):raise ValueError("art upload exact digest unverified")
        return tag
def main():
    parser=argparse.ArgumentParser();parser.add_argument("mode",choices=("inventory","publish"));parser.add_argument("--repo",required=True);parser.add_argument("paths",nargs="*",type=Path);a=parser.parse_intermixed_args()
    store=ArtStore(a.repo)
    if a.mode=="inventory":
        _,_,names=store.inventory()
        for row in names.values():print(json.dumps(row,separators=(",",":")))
    else:print(store.publish(a.paths))
if __name__=="__main__":main()
