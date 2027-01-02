#!/usr/bin/env python3
"""Read-only canonical port composition inventory for Vibe staging.
No new plots, model placement, economy edits, export activation or source rewrite.
"""
import argparse
import hashlib
import json
from pathlib import Path

NAMES=("ports","landforms","port_relief","port_plots","port_growth","port_kits","catalog")

def read(project):
    docs={}; hashes={}
    for name in NAMES:
        path=project/"data"/(name+".json")
        raw=path.read_bytes()
        docs[name]=json.loads(raw)
        hashes[name]=hashlib.sha256(raw).hexdigest()
    return docs,hashes

def compose(docs, pid, stage):
    ports=docs["ports"]["Ports"]
    p=ports[pid]
    plan=docs["port_plots"]["ports"][pid]
    form=docs["landforms"][pid]
    growth=docs["port_growth"]["ports"][pid]
    kit=docs["port_kits"]["kits"].get(pid,{})
    lots=[q for q in plan["lots"] if q[4]<=stage]
    fields=[q for q in plan.get("field",[]) if q[5]<=stage]
    wells=[q for q in plan.get("well",[]) if q[2]<=stage]
    facility_counts={f:rows[stage-1]["plots"] for f,rows in docs["catalog"]["facility"].items()}
    return {"port":pid,"stage":stage,"country":p.get("country"),"region":kit.get("region"),
      "landform":form,"relief":"MODERN_ELEVATION_COMPRESSED" if pid in docs["port_relief"]["ports"] else "PROCEDURAL_FALLBACK",
      "layout":plan["t"],"currentLots":len(lots),"currentFields":len(fields),"currentWells":len(wells),
      "eligibleZoneIds":[k for k,v in growth["zones"].items() if v<=stage],
      "facilityPlotLimits":facility_counts,
      "existingRiverPoints":len(plan.get("river",[])),"existingCanalPoints":len(plan.get("canal",[])),
      "existingRoadPoints":len(plan.get("road",[])),
      "legacyKitOwn":bool(kit.get("own")),"legacyKitPolicy":"AUDIT_ONLY_NO_NEW_REUSE",
      "cavePolicy":"NO_CANONICAL_PORT_CAVE_SLOT_DO_NOT_INVENT",
      "candidate":"FAR_TERRAIN_ONLY_EXISTING_NATIVE_MESH","protected":["near terrain","lots","water","roads","fields","wells","economy","save"],
      "noActivation":True}

def main():
    ap=argparse.ArgumentParser()
    ap.add_argument("--project",type=Path,default=Path(__file__).resolve().parent.parent)
    ap.add_argument("--output",type=Path,required=True)
    ap.add_argument("--port",action="append")
    ap.add_argument("--stage",type=int,choices=range(1,6))
    args=ap.parse_args()
    docs,hashes=read(args.project)
    ports=args.port or sorted(docs["ports"]["Ports"])
    stages=[args.stage] if args.stage else range(1,6)
    rows=[compose(docs,p,s) for p in ports for s in stages]
    result={"schema":"godot-port-composition-receipt-v1","sourceSha256":hashes,"rows":rows,
      "decision":"SOURCE_COMPOSITION_ONLY_NATIVE_PREVIEW_SEPARATE","noActivation":True}
    args.output.parent.mkdir(parents=True,exist_ok=True)
    with args.output.open("x",encoding="utf8") as f: json.dump(result,f,ensure_ascii=False,indent=2)
if __name__=="__main__": main()
