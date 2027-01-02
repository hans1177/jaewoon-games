#!/usr/bin/env python3
"""Aggregate separate native Godot B-rule holdouts and optional strategy matrix."""
import collections,glob,hashlib,json,math,pathlib,sys
R=pathlib.Path(sys.argv[1] if len(sys.argv)>1 else ".")
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def wilson(w,n):
 z=1.96;p=w/n;d=1+z*z/n;mid=(p+z*z/(2*n))/d;hw=z*math.sqrt(p*(1-p)/n+z*z/(4*n*n))/d
 return [round((mid-hw)*100,4),round((mid+hw)*100,4)]
def paired(p):
 n=sum(p);delta=(p[1]-p[2])/n;se=math.sqrt(max(0,p[1]+p[2]-n*delta*delta)/(n*(n-1)))
 return {"n":n,"ll_lw_wl_ww":p,"delta_pp":round(delta*100,4),"paired_normal_ci95_pp":[round((delta-1.96*se)*100,4),round((delta+1.96*se)*100,4)]}
def group(records,mode):
 s=[r["summary"][mode] for r in records];n=sum(r["n"] for r in records)
 def v(k):return [sum(q[k][i] for q in s) for i in range(len(s[0][k]))]
 match=v("match");final=v("final");loss=v("first_loss_h_u");comeback=v("comeback_h_u")
 agg={"n":n,"match":match,"final_survivor_diagnostic":final,"human_match_pct":round(match[0]/n*100,4),"human_match_wilson95":wilson(match[0],n),"undead_match_pct":round(match[1]/n*100,4),"first_loss_h_u":loss,"comeback_h_u":comeback,"comeback_pct_h_u":[round(comeback[i]/loss[i]*100,4) if loss[i] else None for i in range(2)],"comeback_pct_total":round(sum(comeback)/sum(loss)*100,4),"first_two_decided":sum(x["first_two_decided"] for x in s),"peak":max(x["peak"] for x in s),"max_revived":max(x["max_revived"] for x in s),"phase_cost_h": [round(sum(r["n"]*r["summary"][mode]["phase_cost_h"][i] for r in records)/n,4) for i in range(3)],"phase_cost_u":[round(sum(r["n"]*r["summary"][mode]["phase_cost_u"][i] for r in records)/n,4) for i in range(3)]}
 for key in ("events","event_games","changes"):
  total=collections.Counter()
  for x in s:total.update(x[key])
  agg[key]=dict(sorted(total.items()))
 leader={}
 for q in s:
  for k,z in q["leader_matchup"].items():
   leader[k]=[a+b for a,b in zip(leader.get(k,[0,0,0]),z)]
 agg["leader_matchup"]=leader
 return agg
files=sorted(R.glob("holdout_*.json"));records=[json.loads(p.read_text()) for p in files]
assert len(records)==6 and sum(r["n"] for r in records)==1200
assert {(r["seed"],r["budget"]) for r in records}=={(s,b) for s in (20270112,20270113) for b in (75,80,85)}
modes=list(records[0]["summary"]);raw={}
changes=["","ironwall_formation","kings_command","emergency_healing","soul_shield","death_pact","life_drain","tactical_retreat"]
matrix_modes={}
for r in records:
 assert not r["failures"] and r["n"]==200 and set(r["summary"])==set(modes)
 raw[r["name"]]={}
 for m in modes:
  rows=r["rows"][m];assert len(rows)==r["n"]
  for a,b in ((0,"match"),(1,"final")):assert [sum(x[a]==i for x in rows) for i in range(3)]==r["summary"][m][b]
  compact=""
  for x in rows:
   # 7 characters: match winner, final-survivor diagnostic winner, 3 raw act winners, human and undead tactical swap IDs.
   compact+=str(x[0])+str(x[1])+''.join(map(str,x[2]))+str(changes.index(x[5]))+str(changes.index(x[6]))
  raw[r["name"]][m]=compact
out={"source_commit":"f9671ce05368f02fabf4a192f33b89582d443e8f","rule_board":"#23747; 1-point act / first to 2; no-2-wins provisional draw and visual third act locked.","engine":"Godot 4.3.stable.official.77dcf97d8","six_holdout_chunks":[{"name":r["name"],"seed":r["seed"],"budget":r["budget"],"n":r["n"],"file_sha256":sha(p),"fixture_sha256":r["fixture_sha256"]} for p,r in zip(files,records)],"modes":{m:group(records,m) for m in modes},"by_seed":{},"by_budget":{},"paired_comparisons":{}}
for rseed in (20270112,20270113):out["by_seed"][str(rseed)]={m:group([r for r in records if r["seed"]==rseed],m) for m in modes}
for b in (75,80,85):out["by_budget"][str(b)]={m:group([r for r in records if r["budget"]==b],m) for m in modes}
for a,b in [("original","B"),("B","B_special"),("B","B_lateH"),("B","B_lateU")]:
 p=[0,0,0,0]
 for r in records:
  for x,y in zip(r["rows"][a],r["rows"][b]):p[2*int(x[0]==0)+int(y[0]==0)]+=1
 out["paired_comparisons"][a+"__"+b]=paired(p)
(R/"integrated_receipt.json").write_text(json.dumps(out,ensure_ascii=False,indent=2,sort_keys=True)+"\n")
(R/"integrated_outcomes.json").write_text(json.dumps({"format":"Each row 7 chars: match winner, final survivor diagnostic winner, three raw act winners; H and U special swap code. Winner codes 0H/1U/2draw.", "swap_codes":changes,"rows":raw},ensure_ascii=False,indent=2,sort_keys=True)+"\n")
print(json.dumps({"n":1200,"mode":{m:{"match":q["match"],"come":q["comeback_pct_total"]} for m,q in out["modes"].items()}}))
# Matrix optional until all 2 seeds x 48 cells present.
mfiles=sorted(R.glob("matrix_2027*.json"))
if len(mfiles)==12:
 matrix_records=[json.loads(p.read_text()) for p in mfiles]
 cells={};mraw={}
 for p,r in zip(mfiles,matrix_records):
  assert not r["failures"] and r["n"]==200
  for x in r["results"]:
   key=(r["seed"],x["cell"]);assert key not in cells
   assert len(x["rows"])==200 and [sum(q[0]==i for q in x["rows"]) for i in range(3)]==x["wins"]
   assert all(y[3]==y[4] for y in x["rows"])
   cells[key]=x
   mraw[str(r["seed"])+"_"+str(x["cell"])]= "".join(str(q[0])+str(q[1])+''.join(map(str,q[2]))+format(q[3]-74,"x") for q in x["rows"])
 assert len(cells)==96
 outm={"files":[{"name":r["name"],"seed":r["seed"],"file_sha256":sha(p),"n":r["n"]} for p,r in zip(mfiles,matrix_records)],"by_seed":{},"pooled":{}}
 for se in (20270114,20270115,0):
  d={};hrow={};ucol={};wins=[0,0,0];loss=[0,0];come=[0,0]
  for c in range(48):
   a=[cells[s,c] for s in ((20270114,20270115) if se==0 else (se,))]
   n=sum(sum(x["wins"]) for x in a);w=[sum(x["wins"][i] for x in a) for i in range(3)]
   hrow.setdefault(a[0]["human"],[0,0]);ucol.setdefault(a[0]["undead"],[0,0])
   hrow[a[0]["human"]][0]+=w[0];hrow[a[0]["human"]][1]+=n
   ucol[a[0]["undead"]][0]+=w[1];ucol[a[0]["undead"]][1]+=n
   wins=[i+j for i,j in zip(wins,w)];loss=[sum(x["losses"][i] for x in a)+loss[i] for i in range(2)];come=[sum(x["comeback"][i] for x in a)+come[i] for i in range(2)]
   d[str(c)]={"human":a[0]["human"],"undead":a[0]["undead"],"h_leader":a[0]["h_leader"],"u_leader":a[0]["u_leader"],"n":n,"wins":w,"human_pct":round(w[0]/n*100,4),"human_wilson95":wilson(w[0],n),"undead_pct":round(w[1]/n*100,4),"undead_wilson95":wilson(w[1],n),"fixture_sha256":[x["fixture_sha256"] for x in a]}
  agg={"cells":d,"row_H_own_win_pct":{k:round(v[0]/v[1]*100,4) for k,v in hrow.items()},"col_U_own_win_pct":{k:round(v[0]/v[1]*100,4) for k,v in ucol.items()},"overall_wins":wins,"overall_pct":[round(x/sum(wins)*100,4) for x in wins],"loss_h_u":loss,"come_h_u":come}
  targets={0:("swarm>charge",1),4:("charge>ranged",0),28:("ranged>hero",1),24:("hero>swarm",0),10:("defense>ranged",0),8:("plague>defense",1),31:("revive>attrition",1),38:("cleanse>plague",0),42:("fireball>swarm",0)}
  agg["targets"]={label:{"favored_win_pct":d[str(c)]["human_pct" if side==0 else "undead_pct"],"unfavored_win_pct":d[str(c)]["undead_pct" if side==0 else "human_pct"]} for c,(label,side) in targets.items()}
  if se==0:outm["pooled"]=agg
  else:outm["by_seed"][str(se)]=agg
 (R/"matrix_receipt.json").write_text(json.dumps(outm,ensure_ascii=False,indent=2,sort_keys=True)+"\n")
 (R/"matrix_outcomes.json").write_text(json.dumps({"format":"Each row 6 chars: match winner, survivor diagnostic winner, 3 act winners, equal deck cost minus 74 encoded hex. Winner 0H/1U/2draw.","rows":mraw},indent=2,sort_keys=True)+"\n")
 print(json.dumps({"matrix":outm["pooled"]["overall_pct"],"targets":outm["pooled"]["targets"]}))
