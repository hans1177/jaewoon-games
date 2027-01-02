#!/usr/bin/env python3
"""Reproduce aggregate figures from JSON chunks produced by hero_compare.gd."""
import glob, hashlib, json, math, pathlib, sys
ROOT=pathlib.Path(sys.argv[1] if len(sys.argv)>1 else ".")
HUMAN={"elysia","arden","valen","kyle"}
ALIASES={"ellysia":"elysia","necron":"nechron"}
def canonical(k):return ALIASES.get(k,k)
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def wilson(w,n):
    z=1.96; p=w/n; d=1+z*z/n
    mid=(p+z*z/(2*n))/d; half=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/d
    return [round(100*(mid-half),4),round(100*(mid+half),4)]
def paired_stats(p):
    n=sum(p); lost=p[2]; gained=p[1]; delta=(gained-lost)/n
    se=math.sqrt(max(0,(gained+lost)-n*delta*delta)/(n*(n-1))) if n>1 else 0
    ci=[100*(delta-1.96*se),100*(delta+1.96*se)]
    return {"n":n,"loss_loss":p[0],"loss_win":gained,"win_loss":lost,"win_win":p[3],"baseline_win_percent":100*(p[2]+p[3])/n,"candidate_win_percent":100*(p[1]+p[3])/n,"delta_pp":round(delta*100,4),"paired_normal_ci95_pp":[round(v,4) for v in ci],"point_within_5pp":abs(delta)<=.05,"ci_wholly_within_5pp":ci[0]>=-5 and ci[1]<=5}
def read_group(mode):
    records=[]
    for p in ROOT.glob(mode+"_all_*.json"):
        a=json.loads(p.read_text())
        if a["mode"]!=mode:continue
        records.append((int(a["offset"]),p,a))
    records.sort(key=lambda x:x[0])
    if not records:raise ValueError(mode+" missing chunks")
    expected=0
    base=[0,0,0]; hero={}; raw={}; fixture=[]
    for offset,p,a in records:
        assert offset==expected
        expected+=int(a["n"])
        assert not a["failures"] and not a["regression_mismatch"]
        assert a["seed"]==records[0][2]["seed"]
        for i,v in enumerate(a["baseline"]):base[i]+=v
        fixture.append({"offset":offset,"n":a["n"],"sha256":sha(p),"fixture_sha256":a.get("fixture_sha256"),"elapsed_s":a["elapsed_s"]})
        for oldid,rec in a["heroes"].items():
            key=canonical(oldid);side=0 if key in HUMAN else 1
            total=hero.setdefault(key,{"wins":[0,0,0],"pairs":[0,0,0,0],"by":[[0,0,0,0] for _ in range(3)],"metrics":{},"metrics_games":{},"peak":0,"sum_margin":0.0})
            assert len(rec["rows"])==a["n"]
            check=[0,0,0,0];bycheck=[[0,0,0,0] for _ in range(3)]
            for q in rec["rows"]:
                slot,bw,hw,baseacts,heroacts=q[:5]
                j=2*int(bw==side)+int(hw==side)
                check[j]+=1;bycheck[int(slot)//5][j]+=1
                # Compact exact row index implicit: one hex slot character, winner(0/1/2) x2, three base act winners, three hero act winners. 9 chars.
                raw[key]=raw.get(key,"")+format(slot,"x")+str(bw)+str(hw)+"".join(map(str,baseacts))+"".join(map(str,heroacts))
            assert check==rec["paired"] and bycheck==rec["act_by_slot"]
            for i in range(3):total["wins"][i]+=rec["wins"][i]
            for i in range(4):total["pairs"][i]+=check[i]
            for j in range(3):
                for i in range(4):total["by"][j][i]+=bycheck[j][i]
            for k,v in rec["metrics"].items():
                k=canonical(k.split("_")[0])+"_"+k.split("_",1)[1] if "_" in k else canonical(k)
                total["metrics"][k]=total["metrics"].get(k,0)+v
            for k,v in rec["metrics_games"].items():
                k=canonical(k.split("_")[0])+"_"+k.split("_",1)[1] if "_" in k else canonical(k)
                total["metrics_games"][k]=total["metrics_games"].get(k,0)+v
            total["peak"]=max(total["peak"],rec["peak"])
            total["sum_margin"]+=rec["sum_margin"]
    seed=records[0][2]["seed"]; params=records[0][2]["params"]
    for key,v in hero.items():
        side=0 if key in HUMAN else 1
        assert sum(v["wins"])==expected and len(raw[key])==9*expected
        assert v["pairs"][2]+v["pairs"][3]==base[side]
        assert v["pairs"][1]+v["pairs"][3]==v["wins"][side]
        v["paired"]=paired_stats(v.pop("pairs"));v["by_hero_deploy_act"]=[paired_stats(x) for x in v.pop("by")]
        v["baseline_wilson_ci95_percent"]=wilson(base[side],expected)
        v["candidate_wilson_ci95_percent"]=wilson(v["wins"][side],expected)
        v["avg_score_margin_delta"]=round(v.pop("sum_margin")/expected,5)
        v["metrics"]={k:round(z,5) for k,z in sorted(v["metrics"].items())}
    return {"mode":mode,"seed":seed,"n":expected,"baseline_wins_h_u_tie":base,"params":params,"failures":0,"chunks":fixture,"heroes":hero},raw
pilot,praw=read_group("pilot");holdout,hraw=read_group("holdout")
output={"source_commit":"f9671ce05368f02fabf4a192f33b89582d443e8f","engine":"Godot 4.3.stable.official.77dcf97d8","paired_method":"D_i = candidate win indicator minus same seed control win indicator; tie counts as not a win. CI normal paired difference ±1.96 * sqrt(sample var(D)/n), not independent/Wilson. Individual rates Wilson 95%. No multiplicity adjustment. All data are simulated fixed default card composition, not PvP.","phase_groups":"Hero deployment slot stratification (1/2/3 act), not per-act winner; paired CI subgroup sizes differ by faction.","pilot_aliases":ALIASES,"pilot":pilot,"holdout":holdout}
(ROOT/"receipt.json").write_text(json.dumps(output,ensure_ascii=False,indent=2,sort_keys=True)+"\n")
(ROOT/"paired_outcomes.json").write_text(json.dumps({"format":"Each row 9 chars: slot index 0-e hex; baseline winner 0H/1U/2tie; candidate winner; 3 baseline act winners; 3 candidate act winners. Rows are sequential seed-offset order. Pilot IDs canonicalized, final uses matching art IDs.","pilot":praw,"holdout":hraw},ensure_ascii=False,indent=2,sort_keys=True)+"\n")
print(json.dumps({"pilot_n":pilot["n"],"holdout_n":holdout["n"],"baseline":holdout["baseline_wins_h_u_tie"],"point":sum(v["paired"]["point_within_5pp"] for v in holdout["heroes"].values()),"ci":sum(v["paired"]["ci_wholly_within_5pp"] for v in holdout["heroes"].values())}))

