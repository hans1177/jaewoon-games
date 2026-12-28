#!/usr/bin/env python3
"""Learn only observed transition phase failures, retain original clip phase in those windows."""
import argparse,json,hashlib,math
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__);p.add_argument("--actual",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
r=json.loads(a.actual.read_text());guard={"schema":"sea-ledger-native-transition-guard-v1","source_sha256":hashlib.sha256(a.actual.read_bytes()).hexdigest(),"threshold_mps":.05,"phase_radius":.045,"fallback":{},"observed_failures":[],"production_activation":False}
for sex in ("m","f"):
 guard["fallback"][sex]={}
 for initial in sorted({q["initial"] for q in r if q["sex"]==sex}):
  old=next(q for q in r if q["sex"]==sex and not q["enabled"] and q["initial"]==initial)
  new=next(q for q in r if q["sex"]==sex and q["enabled"] and q["initial"]==initial)
  if len(old["switches"])!=len(new["switches"]):raise ValueError("transition count differs; HOLD")
  for x,y in zip(old["switches"],new["switches"]):
   if x["from"]!=y["from"] or x["to"]!=y["to"]:raise ValueError("transition sequence differs; HOLD")
   foot=max(y["foot3d_mps"])-max(x["foot3d_mps"]);pel=y["pelvis3d_mps"]-x["pelvis3d_mps"]
   if max(foot,pel)>.05:
    idx=round(y["t"]*60)-1
    phase=new["rows"][idx]["phase"]
    key=y["from"]+"_to_"+y["to"]
    guard["fallback"][sex].setdefault(key,[]).append(phase)
    guard["observed_failures"].append({"sex":sex,"initial":initial,"transition":key,"source_phase":phase,"foot_delta_mps":foot,"pelvis_delta_mps":pel})
if a.out.exists():raise SystemExit("new review output required")
a.out.write_text(json.dumps(guard,indent=2)+"\n")
