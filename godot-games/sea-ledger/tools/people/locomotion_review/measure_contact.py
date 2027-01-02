#!/usr/bin/env python3
"""Actual native ankle proxy drift summary; no physical COM/sole-contact simulation claim."""
import argparse,json,math,statistics
from pathlib import Path
def quantile(x,q):
    a=sorted(x);k=(len(a)-1)*q;i=int(k);return a[i]+(a[min(i+1,len(a)-1)]-a[i])*(k-i)
def main():
    p=argparse.ArgumentParser();p.add_argument("--poses",type=Path,required=True);p.add_argument("--profile",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
    j=json.loads(a.poses.read_text());profile=json.loads(a.profile.read_text())["sexes"];out={}
    for sex in ("m","f"):
        for tag in ("before","after"):
            rows=j[sex+"_"+tag]
            if len(rows)!=660:raise ValueError("native review frame count mismatch")
            out[sex+"_"+tag]={}
            for scope in ("walk","run","transition","all"):
                values=[];height=[]
                for i in range(1,len(rows)):
                    r,q=rows[i],rows[i-1];state=r["state"]
                    if state not in ("walk","run") or q["state"]!=state:continue
                    if scope in ("walk","run") and (state!=scope or not (2<=r["t"]<4.5 if scope=="walk" else 5.5<=r["t"]<8)):continue
                    if scope=="transition" and not (1<=r["t"]<2 or 4.5<=r["t"]<5.5 or 8<=r["t"]<9.5):continue
                    for side,key in (("l","left"),("r","right")):
                        w=profile[sex][state][key]["weight"]
                        if min(w[int(r["phase"]*120)%120],w[int(q["phase"]*120)%120])<.8:continue
                        x,y=r["foot_"+side],q["foot_"+side]
                        values.append(math.hypot(x[0]-y[0],x[2]-y[2])*60);height.append(x[1])
                if values:out[sex+"_"+tag][scope]={"samples":len(values),"mean":statistics.mean(values),"p95":quantile(values,.95),"max":max(values),"ankle_y_range":[min(height),max(height)]}
    issues=[]
    for sex in ("m","f"):
        for scope in ("walk","run","transition","all"):
            before=out[sex+"_before"].get(scope);after=out[sex+"_after"].get(scope)
            if not before or not after:issues.append(sex+" "+scope+" missing samples");continue
            for metric in ("p95","max"):
                if after[metric]>before[metric]+.05:issues.append(f"{sex} {scope} {metric} regression")
    report={"schema":"sea-ledger-native-human-locomotion-review-v1","status":"HOLD" if issues else "READY_FOR_NATIVE_VISUAL_REVIEW",
            "issues":issues,"units":"world ankle horizontal joint proxy m/s, not physical sole/force/COM","metrics":out,
            "production_activation":False,"visual_approval":False}
    if a.out.exists():raise SystemExit("new review file required")
    a.out.write_text(json.dumps(report,indent=2)+"\n")
if __name__=="__main__":main()
