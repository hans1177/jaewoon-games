import json, math, statistics, hashlib
from pathlib import Path
from collections import Counter
from zipfile import ZipFile, ZIP_DEFLATED
P=Path(__file__).parent
SEEDS=(20270118,20270119)
def ci(values):
    m=statistics.mean(values)
    d=1.96*statistics.stdev(values)/math.sqrt(len(values)) if len(values)>1 else 0
    return [round(100*x,3) for x in (m,m-d,m+d)]
def rates(records,side):
    paths=Counter(); first=0; n=len(records); casts=Counter()
    for r in records:
        assert r["ok"]
        a=r["acts"][:2 if r["decided_act"]==2 else 3]
        first+= a[0]==side
        for k,v in r["cast"].items():
            if k.startswith(str(side)+":"): casts[k.split(":",1)[1]]+=v
        if r["w"]==side:
            if a[:2]==[side,side]: paths["2:0"]+=1
            elif a[0]==side and len(a)==3 and a[2]==side: paths["1+3"]+=1
            elif a[1]==side and len(a)==3 and a[2]==side: paths["2+3"]+=1
            else: paths["other"]+=1
    wins=sum(paths.values()); draws=sum(r["w"]==2 for r in records)
    return {"n":n,"wins":wins,"losses":n-wins-draws,"draws":draws,"first_act_wins":first,"paths":dict(paths),"win_pct":round(100*wins/n,3),"casts":dict(casts)}
inputs={}
for m in ("abc","special"):
    inputs[m]=[]
    for s in SEEDS:
        data=json.loads((P/f"head_to_head_{m}_{s}.json").read_text())
        assert not data["failures"],data["failures"]
        assert all(len(x["rows"])==200 for x in data["results"])
        inputs[m].append(data)
out={"native_engine":"4.3.stable.official.77dcf97d8","native_exec_sha256":hashlib.sha256((P/"Godot_v4.3-stable_linux.x86_64").read_bytes()).hexdigest(),"fixture_seeds":SEEDS,"same_faction_mirror":"HOLD: begin() requires side0 human and side1 undead, faction-specific leaders; no engine edits","prior_head":"750ee6c844d2e1a27b62976b7754fbb98fd78796","abc":{},"special":{}}
for x,y in zip(*[d["results"] for d in inputs["abc"]]):
    assert x["id"]==y["id"]
    rows=x["rows"]+y["rows"]
    entry={"concept":x["hname"]+"/"+x["uname"],"leader":[x["hl"],x["ul"]],"fixture_hashes":[x["fixture_sha256"],y["fixture_sha256"]],"orientations":{},"symmetric":{}}
    for pairing in ("AB","AC","BA","BC","CA","CB"):
        rr=[r[pairing] for r in rows]
        entry["orientations"][pairing]={"human":rates(rr,0),"undead":rates(rr,1)}
    for a,b in ("AB","AC","BC"):
        vals=[((r[a+b]["w"]==0)+(r[b+a]["w"]==1))/2 for r in rows]
        ds=[((r[a+b]["w"]==2)+(r[b+a]["w"]==2))/2 for r in rows]
        entry["symmetric"][a+b]={"win_rate_pct_ci95_of_first_strategy":ci(vals),"draw_pct":round(statistics.mean(ds)*100,3),"pair_count":len(vals),"matches":len(vals)*2,"first_strategy_wins":int(sum(vals)*2),"second_strategy_wins":int((len(vals)-sum(ds)-sum(vals))*2)}
    out["abc"][str(x["id"])]=entry
for x,y in zip(*[d["results"] for d in inputs["special"]]):
    assert x["id"]==y["id"]
    rows=x["rows"]+y["rows"]; side=x["side"]
    a=[r["off"] for r in rows]; b=[r["on"] for r in rows]
    diff=[int(v["w"]==side)-int(u["w"]==side) for u,v in zip(a,b)]
    out["special"][str(x["id"]) ]={"concept":x["hname"]+"/"+x["uname"],"side":side,"off_card":x["off"],"on_card":x["on"],"fixture_hashes":[x["fixture_sha256"],y["fixture_sha256"]],"off":rates(a,side),"on":rates(b,side),"paired_delta_pp_ci95":ci(diff),"improved":diff.count(1),"worsened":diff.count(-1)}
out["native_battles"]=sum(len(d["results"])*200*(6 if d["mode"]=="abc" else 2) for ds in inputs.values() for d in ds)
(P/"head_to_head_summary.json").write_text(json.dumps(out,ensure_ascii=False,indent=2))
with ZipFile(P/"head_to_head_native.zip","w",compression=ZIP_DEFLATED,compresslevel=9) as z:
    for m in ("abc","special"):
        for s in SEEDS:
            for ext in ("json","log"):
                p=P/f"head_to_head_{m}_{s}.{ext}"
                z.write(p,p.name)
print(json.dumps(out,ensure_ascii=False,indent=2))
