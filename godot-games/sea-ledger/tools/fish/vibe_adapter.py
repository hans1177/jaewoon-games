#!/usr/bin/env python3
"""Per-category adapter for the existing Godot Vibe dispatcher.

Reproduce only active, exact approved original fish recipes. Records real staged
bytes and attempts. No separate queue, no game write/publish, no HOLD acceptance.
"""
from pathlib import Path
import argparse,hashlib,json,re,shutil,subprocess,sys,time,uuid
from batch_original_fish import RECIPES

KIND={
 "sardine": "정어리", "skipjack": "가다랑어", "seabream": "도미", "seabass": "농어", "croaker": "조기",
 "herring":"청어","cod":"대구","mackerel":"고등어",
 "salmon":"연어","tuna":"참치","mahi":"만새기",
}
def sha(path):
 return hashlib.sha256(Path(path).read_bytes()).hexdigest()
def active_mapping(project):
 p=project/"scripts/fishing_view.gd"
 text=p.read_text(encoding="utf-8")
 m=re.search(r"^const MODEL := (\{[^\n]+\})",text,re.M)
 if not m:raise ValueError("actual fishing MODEL dictionary absent")
 data=json.loads(m.group(1))
 return {sp:{"kind":kind,"runtimePath":f"assets/animals/zoo_{sp}_original.glb"} for sp,kind in KIND.items() if sp in RECIPES and data.get(kind)==f"zoo_{sp}_original"}
def read_json(path):
 return json.loads(path.read_text(encoding="utf-8"))
def run_one(project,stage,refs,sp,native_godot=None,runner=subprocess.run):
 selected=active_mapping(project)
 result={"schemaVersion":1,"category":"fish","species":sp,"runId":uuid.uuid4().hex,"noActivation":True,"attempts":[]}
 if sp not in selected:
  result.update(decision="HOLD_NOT_ACTIVE",reason="exact original kind mapping not currently active")
  return result,None
 result.update(selected[sp])
 expected_ref,expected_glb=RECIPES[sp]
 result.update(expectedReferenceSha256=expected_ref,expectedCandidateSha256=expected_glb)
 current=project/result["runtimePath"];ref=refs/(sp+"_reference.png")
 if not current.is_file() or sha(current)!=expected_glb:
  result.update(decision="HOLD_ACTIVE_IDENTITY_MISMATCH",reason="active runtime GLB does not match reviewed recipe")
  return result,None
 result["activeInputSha256"]=sha(current)
 if not ref.is_file() or sha(ref)!=expected_ref:
  result.update(decision="HOLD_REFERENCE_IDENTITY_MISMATCH",reason="original source does not match exact recipe")
  return result,None
 result["sourceReferenceSha256"]=sha(ref)
 existing_stage=stage/sp/f"zoo_{sp}_original.glb"
 if existing_stage.exists() and sha(existing_stage)!=expected_glb:
  result.update(decision="HOLD_STAGE_CONFLICT",reason="existing stage candidate has a different hash; no overwrite")
  return result,None
 batch=Path(__file__).with_name("batch_original_fish.py")
 supports_geometry="--geometry-report" in batch.read_text(encoding="utf-8")
 supports_native="--native-godot" in batch.read_text(encoding="utf-8")
 if native_godot and not supports_native:
  result.update(decision="HOLD_NATIVE_UNAVAILABLE",reason="current approved batch source has no native report option")
  return result,None
 for attempt in (1,2):
  temp=stage/".attempts"/sp/result["runId"]/f"attempt{attempt}"
  temp.mkdir(parents=True,exist_ok=True)
  cmd=[sys.executable,str(batch),"--references",str(refs),"--output",str(temp),"--jobs","1","--species",sp]
  if supports_geometry:cmd.append("--geometry-report")
  if native_godot:cmd.extend(["--native-godot",str(native_godot),"--native-project",str(project)])
  began=time.monotonic()
  try:
   proc=runner(cmd,capture_output=True,text=True,timeout=150)
  except (subprocess.TimeoutExpired,OSError) as exc:
   result["attempts"].append({"attempt":attempt,"elapsedSeconds":round(time.monotonic()-began,3),"status":"TRANSIENT_EXECUTION_FAILURE","errorType":type(exc).__name__})
   if attempt==1:continue
   result.update(decision="HOLD_EXECUTION_FAILED",reason="bounded retry exhausted")
   return result,None
  elapsed=round(time.monotonic()-began,3)
  receipt=temp/"original_fish_batch_receipt.json"
  if proc.returncode!=0:
   # Existing batch hash mismatch or deterministic anatomical/skin failure is not
   # transient; preserve its receipt, never retry to fish for a false pass.
   details=(proc.stderr or "")+"\n"+(proc.stdout or "")
   status="DETERMINISTIC_HOLD" if receipt.exists() or any(x in details for x in ("SHA mismatch","differ from reviewed","invalid mesh","unknown positive joint","nonfinite position","missing skin assignment","unrepairable","reference SHA")) else "EXECUTION_FAILURE"
   result["attempts"].append({"attempt":attempt,"elapsedSeconds":elapsed,"status":status,"returnCode":proc.returncode})
   if status=="EXECUTION_FAILURE" and attempt==1:continue
   result.update(decision="HOLD_UNREVIEWED_OUTPUT" if status=="DETERMINISTIC_HOLD" else "HOLD_EXECUTION_FAILED",reason="candidate not automatically accepted")
   return result,None
  try:
   rows=read_json(receipt);row=rows[0]
   model=temp/sp/f"zoo_{sp}_original.glb"
   if len(rows)!=1 or row["species"]!=sp or row["referenceSha256"]!=expected_ref or not row["matchesReviewedBytes"] or row["glbSha256"]!=expected_glb or sha(model)!=expected_glb:
    raise ValueError("exact candidate SHA mismatch")
   if supports_geometry and row.get("bodyMaster",{}).get("closedOrientedBody") is not True:
    raise ValueError("closed original body not demonstrated")
   if native_godot and row.get("nativeMotion",{}).get("failures")!=0:
    raise ValueError("requested native motion verification not successful")
  except (ValueError,KeyError,IndexError,OSError,TypeError):
   result["attempts"].append({"attempt":attempt,"elapsedSeconds":elapsed,"status":"HOLD_OUTPUT_IDENTITY_OR_PROOF"})
   result.update(decision="HOLD_UNREVIEWED_OUTPUT",reason="actual generated identity or proof differs; do not publish")
   return result,None
  target=stage/sp
  target.mkdir(parents=True,exist_ok=True)
  existing=target/model.name
  if existing.exists() and sha(existing)!=expected_glb:
   result["attempts"].append({"attempt":attempt,"elapsedSeconds":elapsed,"status":"HOLD_STAGE_CONFLICT"})
   result.update(decision="HOLD_STAGE_CONFLICT",reason="existing stage candidate has a different hash; no overwrite")
   return result,None
  if not existing.exists():shutil.copy2(model,existing)
  shutil.copy2(temp/sp/(sp+"_receipt.json"),target/(sp+"_receipt.json"))
  result["attempts"].append({"attempt":attempt,"elapsedSeconds":elapsed,"status":"EXACT_REPRODUCTION_SUCCESS"})
  result.update(decision="READY_FOR_NATIVE_VISUAL_REVIEW",candidateSha256=sha(target/model.name),candidatePath=str(Path(sp)/model.name),triangles=row["triangles"],bones=row["bones"],clips=row["clips"],exactReviewedBytes=True,bodyMaster=row.get("bodyMaster",{"status":"NOT_RUN_CURRENT_LEGACY_TOOL_RECIPE"}))
  if native_godot:result["nativeMotion"]=row.get("nativeMotion")
  # Successful duplicate work files belong to this unique attempt, not the project
  # or a previous failure. The staged candidate and actual receipt already exist.
  try:
   shutil.rmtree(temp)
   result["temporarySuccessCopyRemoved"]=True
  except OSError as exc:
   result["temporarySuccessCopyRemoved"]=False
   result["cleanupErrorType"]=type(exc).__name__
  return result,row
 return result,None
def main():
 p=argparse.ArgumentParser()
 p.add_argument("--project",type=Path,required=True)
 p.add_argument("--output",type=Path,required=True)
 p.add_argument("--references",type=Path,default=Path(__file__).resolve().parent/"references")
 p.add_argument("--species",nargs="+",choices=list(KIND))
 p.add_argument("--native-godot",type=Path)
 a=p.parse_args();project=a.project.resolve();stage=a.output.resolve();refs=a.references.resolve()
 if stage==project or stage.is_relative_to(project/"assets") or stage.is_relative_to(refs):
  raise SystemExit("candidate output must be a separate staging directory")
 stage.mkdir(parents=True,exist_ok=True)
 report=[];producer_rows=[]
 for sp in dict.fromkeys(a.species or list(active_mapping(project))):
  row,producer=run_one(project,stage,refs,sp,a.native_godot.resolve() if a.native_godot else None)
  report.append(row)
  if producer is not None:producer_rows.append(producer)
 (stage/"fish_stage_manifest.json").write_text(json.dumps(report,ensure_ascii=False,indent=2)+"\n",encoding="utf-8")
 (stage/"original_fish_batch_receipt.json").write_text(json.dumps(producer_rows,indent=2)+"\n",encoding="utf-8")
 print(json.dumps(report,ensure_ascii=False,indent=2))
if __name__=="__main__":
 main()
