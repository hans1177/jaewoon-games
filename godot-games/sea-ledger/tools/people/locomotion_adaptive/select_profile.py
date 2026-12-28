#!/usr/bin/env python3
"""Select bounded actual measured locomotion settings, fail closed on tail regression."""
import argparse,json,hashlib,statistics
from pathlib import Path
p=argparse.ArgumentParser(description=__doc__);p.add_argument("--steady",type=Path,required=True);p.add_argument("--pelvis",type=Path,required=True);p.add_argument("--out",type=Path,required=True);a=p.parse_args()
steady=json.loads(a.steady.read_text());pelvis=json.loads(a.pelvis.read_text())
EPS=.005 # measured tail comparison tolerance m/s for native floating point sampling, not visual pass
result={"schema":"sea-ledger-native-locomotion-sweep-selection-v1","tail_tolerance_mps":EPS,"steady_sha256":hashlib.sha256(a.steady.read_bytes()).hexdigest(),"pelvis_sha256":hashlib.sha256(a.pelvis.read_bytes()).hexdigest(),"status":"REVIEW_ONLY_PENDING_COMBINED_NATIVE","production_activation":False,"settings":{}}
def eligible(rows,base):
 return len(rows)==4 and {q["initial"] for q in rows}==set(base) and all(q["finite"] and q["samples"]==base[q["initial"]]["samples"] and all(q[k]<=base[q["initial"]][k]+EPS for k in ("p95","max","mean")) for q in rows)
for sex in ("m","f"):
 result["settings"][sex]={}
 for clip in ("walk","run"):
  x=[q for q in steady if q["sex"]==sex and q["clip"]==clip];base={q["initial"]:q for q in x if q["cap"]==0}
  choices=[]
  for cap in sorted(set(q["cap"] for q in x)):
   rows=[q for q in x if q["cap"]==cap]
   if eligible(rows,base):choices.append((statistics.mean(q["mean"] for q in rows),cap,rows[0]["rate"]))
  _,cap,rate=min(choices) if choices else (0.,0.,0.)
  x=[q for q in pelvis if q["sex"]==sex and q["clip"]==clip];base={q["initial"]:q for q in x if q["pelvis_cap"]==0}
  choices=[]
  for pc in sorted(set(q["pelvis_cap"] for q in x)):
   rows=[q for q in x if q["pelvis_cap"]==pc]
   if eligible(rows,base):choices.append((statistics.mean(q["support_gap_mean"] for q in rows),pc))
  if choices:
   best=min(q[0] for q in choices);pc=min(q[1] for q in choices if q[0]<=best+.0003)
  else:pc=0.
  result["settings"][sex][clip]={"cap":cap,"rate":rate,"pelvis_cap":pc}
if a.out.exists():raise SystemExit("new review output required")
a.out.write_text(json.dumps(result,indent=2)+"\n")
