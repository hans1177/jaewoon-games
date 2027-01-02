#!/usr/bin/env python3
"""Repeat independently produced Godot fish assets from their exact approved reference sheets.

The species-specific geometry profiles live in the corresponding generator modules.
This parallel builder stages files in scratch; it never modifies game placement,
publishes, registers or replaces project assets.
"""
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
import argparse, hashlib, json, subprocess, sys

SHEET_FISH={"sardine","skipjack","croaker","seabream","seabass"}
RECIPES = {
 "croaker": ("b430e8e7a59e88749114bcef1300ecbbf74c6323402e3a8735810aa20f5ebe17", "6cf2f1917ab6bf9cc9ac8aa62705c5277d7950ad7d434cb24933532ef321c59b"),
 "seabass": ("e828775b50b96a9c2638437a679860ab6af726045e73eec2886275e210fec374", "af46dbc6c6414763578304c5ceb8e34da39453edc6881957614d13501f296b12"),
 "skipjack": ("0d2f1400a7eca8b40789a2a52ace60a8a46d896822bd8d5e6b0f9b8000dba17d", "e6d7fb1969e9245b91f1769219126c28edd2e739f02f0dff1823bf43a1d66f69"),
 "seabream": ("d3d0f6041ededcaffe4948c7123a3b58971932f2375a8e68996c6be1efdb02b5", "a6a4c99f165795e7aa6b6831e23fedee53f8298801b316b8c25f1618527e1b5f"),

 "sardine": ("627ddb43732a9a5dce1b4efa3a5c1cd5d303376f038d43b83ffbdae2b9626190", "266a17f20f7c870ea03476371dc33a4a6c06e6b72da19fc1a446ddd49e161e3e"),
 "mahi": ("a05516a05eb584e96f3269f6f175b9d63800b0d9bcbb25f328aa514b3508aeb3", "ec53b52323c2e60419de5b1937f9d34a464f7c715a379d827a2a5022c23f5dcd"),
 "tuna": ("2c9043444eaeb1ef76c569760d5cdcf7bd9d14955d93b13b3ef20253bbf2290b", "4f50e8d6e5240b69e891ce312e5b7ff4f02b674a433b3f9467d44c37e59c7c9b"),
 "salmon": ("594b54daf22f3395279f10a1cc8917c5b45b26a616353ea628bf3b0d5bdd19e6", "db640b9121bc54eb430d429d18da595334171768e2696d483cb1e93f7e34b8d8"),
 "mackerel": ("4d941f1c3c5a2077cf2c9f08c5329ff30e30e277739dc586e243546718c4c88c", "77d3a9d8f5f05a539a00b6904be157f87c73e99e430d8c64a8748f0abc92d350"),
 "herring": ("45d45805e353bd40bd7ee924379520970f52aa80e4f95361b3bf9f4957ec8d2c", "b514ee42f5031199be00ddfde671b046a9ff7d5c3ac7b8968fd9d2389b9fd250"),
 "cod": ("1ab1b571d003d7a92dbf0122bf273a3e21c9c6f5be2715d6016b0bacfb4d7f28", "c17a2b100de20b50e421abe7305566a1968d344a120b778b9af13bdeb6b7145d"),
}
def sha(p):
 return hashlib.sha256(p.read_bytes()).hexdigest()
def produce(spec, refs, output):
 ref=refs / (spec+"_reference.png")
 ref_hash, expected=RECIPES[spec]
 if sha(ref)!=ref_hash: raise ValueError(spec+" reference SHA mismatch; use the exact reference, not different anatomy.")
 out=output/spec
 out.mkdir(parents=True,exist_ok=True)
 generator=Path(__file__).resolve().parent/(("herring" if spec in SHEET_FISH else spec)+"_generator.py")
 subprocess.run([sys.executable,str(generator),str(out),str(ref)],check=True,capture_output=True,text=True)
 glb=out/("zoo_"+spec+"_original.glb")
 receipt=json.loads((out/(spec+"_receipt.json")).read_text())
 actual=sha(glb)
 if actual!=receipt["glbSha256"]: raise ValueError(spec+" receipt SHA mismatch")
 return {"species":spec,"referenceSha256":ref_hash,"glbSha256":actual,"expectedSha256":expected,"matchesReviewedBytes":actual==expected,"triangles":receipt["triangles"],"bones":receipt["bones"],"clips":len(receipt["clips"])}
def main():
 p=argparse.ArgumentParser()
 p.add_argument("--references",type=Path,default=Path(__file__).resolve().parent/"references")
 p.add_argument("--output",type=Path,required=True)
 p.add_argument("--jobs",type=int,default=2)
 p.add_argument("--geometry-report",action="store_true",help="optional actual closed-body and normalized multi-view report")
 p.add_argument("--native-godot",type=Path,help="optional Godot 4.3 executable; actual AnimationPlayer.advance report")
 p.add_argument("--native-project",type=Path,help="optional isolated Godot project for native report; defaults to repository game project")
 p.add_argument("--species",nargs="+",choices=list(RECIPES),default=[sp for sp in RECIPES if sp not in SHEET_FISH])
 a=p.parse_args()
 output=a.output.resolve()
 output.mkdir(parents=True,exist_ok=True)
 with ThreadPoolExecutor(max_workers=min(max(1,a.jobs),len(set(a.species)))) as ex:
  rows=list(ex.map(lambda s:produce(s,a.references.resolve(),output),dict.fromkeys(a.species)))
 if a.geometry_report:
  from body_master_check import inspect
  from multiview_infer import silhouette_report
  for row in rows:
   sp=row["species"];model=output/sp/("zoo_"+sp+"_original.glb")
   body=inspect(model);body["file"]=model.name;row["bodyMaster"]=body
   try:row["multiView"]=silhouette_report(a.references.resolve()/(sp+"_reference.png"),model)
   except ValueError as e:row["multiView"]={"status":"uncertain","reason":str(e)}
 if a.native_godot:
  project=a.native_project.resolve() if a.native_project else Path(__file__).resolve().parents[2]
  script=Path(__file__).resolve().parent/"native_motion_report.gd"
  for row in rows:
   sp=row["species"];model=output/sp/("zoo_"+sp+"_original.glb")
   run=subprocess.run([str(a.native_godot.resolve()),"--headless","--path",str(project),"--script",str(script),"--",str(model),str(row["bones"])],capture_output=True,text=True)
   reports=[line for line in run.stdout.splitlines() if line.startswith("{")]
   row["nativeMotion"]=json.loads(reports[-1]) if reports else {"status":"not_verified","exitCode":run.returncode}
   if run.returncode: row["nativeMotion"]["status"]="not_verified"
   if "model" in row["nativeMotion"]:row["nativeMotion"]["model"]=model.name
 (output/"original_fish_batch_receipt.json").write_text(json.dumps(rows,indent=2)+"\n")
 print(json.dumps(rows,indent=2))
 if a.native_godot and any(r["nativeMotion"].get("failures")!=0 or r["nativeMotion"].get("status")=="not_verified" for r in rows):
  raise SystemExit("Native motion verification failed")
 if not all(r["matchesReviewedBytes"] for r in rows):
  raise SystemExit("Generated bytes differ from reviewed input/tool version; retain as a new review candidate.")
if __name__=="__main__":
 main()
