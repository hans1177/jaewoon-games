#!/usr/bin/env python3
"""Aggregate native paired Godot outcome rows; 95% Wilson and paired mean-difference CI."""
import json, math, pathlib, statistics, hashlib
P=pathlib.Path(__file__).parent
def wilson(k,n):
 if not n:return [None,None]
 p=k/n;z=1.96;den=1+z*z/n;c=(p+z*z/(2*n))/den;d=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/den
 return [round(100*(c-d),3),round(100*(c+d),3)]
def pct(k,n):return round(100*k/n,3) if n else None
def outcome(rows,key,side):
 v=[r[key] for r in rows];n=len(v);w=sum(a["w"]==side for a in v);loss=sum(a["acts"][0]==1-side for a in v);cb=sum(a["acts"]==[1-side,side,side] for a in v)
 return dict(n=n,wins=w,win_pct=pct(w,n),win_ci95=wilson(w,n),first_wins=sum(a["acts"][0]==side for a in v),first_win_pct=pct(sum(a["acts"][0]==side for a in v),n),first_losses=loss,comeback=cb,comeback_pct=pct(cb,loss),comeback_ci95=wilson(cb,loss),revive_total=sum(a["revive"] for a in v),revive_by_act=[sum(a["revive_per_act"][i] for a in v) for i in range(3)],two_act_locked=sum(a["acts"][0]==a["acts"][1] and a["acts"][0] in [0,1] for a in v),win_paths={"2:0":sum(a["w"]==side and a["acts"][:2]==[side,side] for a in v),"1+3":sum(a["w"]==side and a["acts"]==[side,1-side,side] for a in v),"2+3":sum(a["w"]==side and a["acts"]==[1-side,side,side] for a in v),"tie_other":sum(a["w"]==side and 2 in a["acts"] and a["acts"][:2]!=[side,side] for a in v)},leader_activations=sum(a["active"][1] for a in v),leader_event_scope="full90 for earlier cap run; contested otherwise" if any(a.get("legacy_full90_leader_counts",False) for a in v) else "contested",leader_revived_total=sum(a["leader_revived"] for a in v),cap4_games=sum(max(a["revive_per_act"])>=4 for a in v),cap5_games=sum(max(a["revive_per_act"])>=5 for a in v),max_units=max((a["peak"] for a in v),default=0))
def compare(rows,a,b,side):
 dd=[int(r[b]["w"]==side)-int(r[a]["w"]==side) for r in rows];n=len(dd);mu=sum(dd)/n;se=statistics.stdev(dd)/math.sqrt(n) if n>1 else 0
 shared=[r for r in rows if r[a]["acts"][0]==1-side]
 return dict(baseline=outcome(rows,a,side),candidate=outcome(rows,b,side),delta_pp=round(100*mu,3),delta_ci95=[round(100*(mu-1.96*se),3),round(100*(mu+1.96*se),3)],paired_improved=dd.count(1),paired_worse=dd.count(-1),baseline_first_loss_cohort_n=len(shared),baseline_cohort_comeback=sum(r[a]["acts"]==[1-side,side,side] for r in shared),candidate_cohort_comeback=sum(r[b]["acts"]==[1-side,side,side] for r in shared),candidate_cohort_win=sum(r[b]["w"]==side for r in shared))
def area_metrics(rows,key,side,card):
 k=f"{side}:{card}";vals=[x for r in rows for x in r[key]["area"].get(k,[])];n=len(rows)
 return dict(cast_games=sum(k in r[key]["cast"] for r in rows),total_casts=sum(r[key]["cast"].get(k,0) for r in rows),area_events=len(vals),actual_targets_le2=sum(x<=2 for x in vals),actual_targets_ge3=sum(x>=3 for x in vals),target_counts={str(x):vals.count(x) for x in sorted(set(vals))})
def run_stats(mode,records):
 output=[]
 for rec in records:
  rows=rec["rows"];side=rec["side"];d={k:v for k,v in rec.items() if k!="rows"}
  if mode.startswith("area"):
   d["swap_current"]=compare(rows,"base","current",side)
   d["swap_gate3"]=compare(rows,"base","gate3",side)
   d["gate3_vs_current"]=compare(rows,"current","gate3",side)
   d["current_target_metrics"]=area_metrics(rows,"current",side,rec["on"])
   d["gate3_target_metrics"]=area_metrics(rows,"gate3",side,rec["on"])
  elif mode=="revive":
   d["cap4"]=compare(rows,"base","cap4",1);d["cap5"]=compare(rows,"base","cap5",1);d["cap5_vs_cap4"]=compare(rows,"cap4","cap5",1);d["cap5_vs_cap4"]["act_arrays_different"]=sum(r["cap4"]["acts"]!=r["cap5"]["acts"] for r in rows)
  else:
   for side,key in ([(0,"late_h"),(1,"late_u"),(0,"sweep_h"),(1,"sweep_u"),(0,"middle_sacrifice_h"),(1,"middle_sacrifice_u")] if mode=="sequence_more" else [(0,"late_h"),(1,"late_u")]):
    d[key]=compare(rows,"base",key,side);costkey=("early_cost_h" if side==0 else "early_cost_u") if key.startswith("late_") else "cost_"+key
    d[key]["early_cost_before_avg"]=round(statistics.mean(r[costkey][0] for r in rows),3)
    d[key]["early_cost_after_avg"]=round(statistics.mean(r[costkey][1] for r in rows),3)
    d[key]["early_cost_reduced"]=sum(r[costkey][1]<r[costkey][0] for r in rows)
  output.append(d)
 return output
def main():
 all_summary={};raw_meta={};compact={}
 for mode in ["area_targeted","revive","sequence","sequence_more"]:
  combined={};seeds={}
  for seed in [20270118,20270119]:
   p=P/f"{mode}_{seed}.json" if mode!="sequence_more" else P/f"sequence_more_repaired_{seed}.json";raw=p.read_bytes();j=json.loads(raw)
   assert j["n"]>=200 and not j["failures"],(mode,seed,j["failures"])
   raw_meta[p.name]={"sha256":hashlib.sha256(raw).hexdigest(),"size":len(raw),"exact_parity_checks":j["exact_parity_checks"]}
   # Earlier revive diagnostic output carries full90 event totals. Extract contested
   # revival count from exact per-act counters. Leader-active totals are full90
   # only where decided_act field absent; this is explicitly marked in report.
   for rec in j["results"]:
    for r in rec["rows"]:
     for key in ["base","current","gate3","cap4","cap5","late_h","late_u"]:
      if key not in r:continue
      a=r[key]
      if "decided_act" not in a:
       a["legacy_full90_leader_counts"]=True
       if a["acts"][0]==a["acts"][1] and a["acts"][0] in [0,1]:
        a["revive_per_act"]=a["revive_per_act"][:2]+[0]
       a["revive"]=sum(a["revive_per_act"])
   seeds[str(seed)]=run_stats(mode,j["results"])
   for r in j["results"]:
    assert len(r["rows"])==j["n"]
    k=r["id"]
    if k not in combined:combined[k]={**r,"rows":[],"fixture_sha256":[]}
    combined[k]["rows"]+=r["rows"];combined[k]["fixture_sha256"].append(r["fixture_sha256"])
   # losslessly retain native JSON as supplied, separately compressed in bundle
  all_summary[mode]={"per_seed":seeds,"combined":run_stats(mode,list(combined.values()))}
  allrows=[r for c in combined.values() for r in c["rows"]]
  all_summary[mode]["baseline_faction"]=dict(human=outcome(allrows,"base",0),undead=outcome(allrows,"base",1))
  if mode=="revive":
   all_summary[mode]["across_selected_matches"]={key:dict(human=outcome(allrows,key,0),undead=outcome(allrows,key,1)) for key in ["base","cap4","cap5"]}
  if mode in ["sequence","sequence_more"]:
   all_summary[mode]["across_selected_matches"]={key:dict(human=outcome(allrows,key,0),undead=outcome(allrows,key,1)) for key in (["base","late_h","late_u","sweep_h","sweep_u","middle_sacrifice_h","middle_sacrifice_u"] if mode=="sequence_more" else ["base","late_h","late_u"])}
 fixture_rows={};fixture_by_cell={}
 for seed in [20270118,20270119]:
  p=P/f"fixture_audit_{seed}.json";raw=p.read_bytes();j=json.loads(raw);assert not j["failures"]
  raw_meta[p.name]={"sha256":hashlib.sha256(raw).hexdigest(),"size":len(raw)}
  seq=json.loads((P/f"sequence_{seed}.json").read_text())
  for c in j["results"]:
   other=next(r for r in seq["results"] if r["id"]==c["id"])
   assert c["fixture_sha256"]==other["fixture_sha256"]
   fixture_by_cell.setdefault(c["id"],[]).extend(c["rows"])
 for cid,rows in fixture_by_cell.items():
  d={}
  for k in ["h_base","h_early","h_middle","h_late","u_base","u_early","u_middle","u_late"]:
   d[k]=[{field:round(statistics.mean(r[k][i][field] for r in rows),3) for field in ["cost","troop","spawn_hp","raw_dps","specials"]} for i in range(3)]
  fixture_rows[str(cid)]=d
 result={"raw_metadata":raw_meta,"candidate_results":all_summary,"fixture_deployment_proxies":fixture_rows,"proxy_note":"planned slots, troop count, sum base spawn HP and raw DPS excluding healers. NOT act-end actual battlefield score or surviving troops."}
 (P/"aggregated_results.json").write_text(json.dumps(result,ensure_ascii=False,indent=2)+"\n")
 print(json.dumps(result,ensure_ascii=False))
if __name__=="__main__":main()
