#!/usr/bin/env python3
"""Bounded real source-backed lobster correction loop; no registry/game writes.

The existing source specialist already has a deterministic projection repair.
This controller first generates the same geometry with that operation disabled,
measures the actual contaminated samples, chooses the one matching operation,
regenerates once and retains the objectively improved but still HOLD candidate.
Unknown anatomy/visual failures are explicitly outside this repair capability.
"""
import argparse,hashlib,json,os,struct,subprocess
from pathlib import Path
import crustacean_generator as maker

TARGET43_SHA="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
OPERATION="neutral_bright_source_remap"
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def canonical(obj):return json.dumps(obj,sort_keys=True,separators=(",",":")).encode()
def write(path,obj):
 with path.open("x",encoding="utf-8") as f:json.dump(obj,f,indent=2);f.write("\n")

def geometry_signature(path):
 """Compare all actual non-texture accessors and structural JSON. Vibe GLB
 writer packs separate accessor views; refuse sparse/strided accessors.
 """
 data=path.read_bytes()
 magic,version,total=struct.unpack_from("<4sII",data)
 if magic!=b"glTF" or version!=2 or total!=len(data):raise ValueError("invalid GLB")
 length,tag=struct.unpack_from("<I4s",data,12)
 if tag!=b"JSON":raise ValueError("JSON absent")
 obj=json.loads(data[20:20+length]);size,tag=struct.unpack_from("<I4s",data,20+length)
 if tag!=b"BIN\0":raise ValueError("BIN absent")
 binary=data[28+length:28+length+size];accessors=[]
 for acc in obj["accessors"]:
  if "sparse" in acc:raise ValueError("sparse accessor unsupported")
  view=obj["bufferViews"][acc["bufferView"]]
  if view.get("buffer")!=0 or view.get("byteStride") or acc.get("byteOffset",0):raise ValueError("unexpected accessor packing")
  start=view.get("byteOffset",0);end=start+view["byteLength"]
  if not 0<=start<end<=len(binary):raise ValueError("bad accessor range")
  metadata={k:v for k,v in acc.items() if k!="bufferView"}
  accessors.append({"meta":metadata,"bytes_sha256":hashlib.sha256(binary[start:end]).hexdigest()})
 # Full skeleton, scene, meshes, skins, animations, and materials must agree.
 # Buffer offsets and image bytes may differ; all accessor bytes remain exact.
 stable={k:v for k,v in obj.items() if k not in {"bufferViews","buffers","images","accessors"}}
 stable["accessors"]=accessors
 return hashlib.sha256(canonical(stable)).hexdigest()

def select_operation(receipt):
 metric=receipt.get("texture_repair",{})
 count=metric.get("neutral_bright_after");evidence=metric.get("source_detected_neutral_bright_pixels");n=metric.get("sample_vertices")
 if not all(type(x) is int for x in (count,evidence,n)) or not 0<=count<=n or n<=0 or evidence<0:return None,"HOLD_INVALID_METRIC"
 if count==0:return None,"HOLD_NO_DETECTED_PROJECTION_DEFECT"
 if evidence==0:return None,"HOLD_NO_SOURCE_BACKED_REPAIR"
 return OPERATION,"DETECTED_NEUTRAL_BRIGHT_PROJECTION_CONTAMINATION"

def official_engine(path):
 if path is None:return None
 p=Path(path).resolve()
 if not p.is_file() or sha(p)!=TARGET43_SHA:return None
 try:r=subprocess.run([str(p),"--version"],capture_output=True,text=True,timeout=10)
 except (OSError,subprocess.SubprocessError):return None
 if r.returncode or not r.stdout.startswith("4.3.stable.official.77dcf97d8"):return None
 return p

def native_probe(engine,model,project,probe):
 if engine is None:return {"status":"HOLD_NATIVE_43_UNAVAILABLE"}
 try:
  # Explicit runner path is pinned, no provider token or network needed.
  env={**os.environ,"GODOT_SILENCE_ROOT_WARNING":"1"}
  r=subprocess.run([str(engine),"--headless","--path",str(project),"--script",str(probe),"--",str(model)],capture_output=True,text=True,timeout=60,env=env)
  rows=[]
  for line in r.stdout.splitlines():
   if line.startswith("{"):
    try:rows.append(json.loads(line))
    except ValueError:pass
  if len(rows)!=1 or r.returncode or rows[0].get("failures")!=0:return {"status":"HOLD_NATIVE_PROBE_FAILED","returncode":r.returncode,"stdout":r.stdout[-4000:],"stderr":r.stderr[-1000:]}
  doc=rows[0]
  if doc.get("bones")!=59 or {x.get("clip") for x in doc.get("rows",[])}!=set(maker.CLIPS) or any(x.get("pass") is not True for x in doc["rows"]):return {"status":"HOLD_NATIVE_INCOMPLETE","result":doc}
  return {"status":"NATIVE_MOTION_PASS","engine_sha256":TARGET43_SHA,"result":doc,"stderr":r.stderr[-1000:],"native_render_verified":False}
 except (OSError,subprocess.SubprocessError,ValueError,KeyError) as e:return {"status":"HOLD_NATIVE_PROBE_ERROR","reason":str(e)[:200]}

def run(reference:Path,out:Path,lod:str,engine:Path|None=None):
 reference=Path(reference).resolve();out_arg=Path(out)
 if out_arg.is_symlink():raise ValueError("candidate output symlink refused")
 out=out_arg.resolve()
 if sha(reference)!=maker.SOURCE_SHA:raise ValueError("exact original mismatch")
 # New isolated candidate folder only; no game asset/path or symlink target.
 if out.exists() or not out.parent.is_dir():raise ValueError("fresh external candidate folder required")
 for parent in Path(__file__).resolve().parents:
  if (parent/"godot-games/sea-ledger").is_dir() and out.is_relative_to(parent):raise ValueError("candidate output inside repository refused")
 out.mkdir(exist_ok=False)
 # Baseline preserves the final anatomy, teeth, rig and geometry. Only the
 # known projection operation is disabled; don't regress other repairs.
 base=maker.produce(reference,out/"baseline",lod,repair_projection=False)
 base_path=out/"baseline"/(maker.KEY+"_original.glb")
 base_sig=geometry_signature(base_path)
 op,reason=select_operation(base)
 project=out/"native_probe";project.mkdir()
 (project/"project.godot").write_text('[application]\nconfig/name="Lobster repair native probe"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
 eng=official_engine(engine)
 probe=Path(__file__).with_name("crustacean_motion_probe.gd").resolve()
 native_base=native_probe(eng,base_path,project,probe) if engine is None or eng is not None else {"status":"HOLD_NATIVE_ENGINE_REFUSED"}
 doc={"schema":"sea-ledger-crustacean-auto-repair-v1","source_sha256":maker.SOURCE_SHA,"lod":lod,
      "baseline":{"candidate":"baseline/"+base_path.name,"sha256":sha(base_path),"geometry_skin_animation_signature":base_sig,"measurement":base["texture_repair"],"native":native_base},
      "detected_reason":reason,"selected_operation":op,"repair_attempts":0,"max_repair_attempts":1,
      "selected_candidate":"baseline/"+base_path.name,"status":"REVIEW_HOLD","visual_approval":False,
      "production_activation":False,"unresolved_source_conflict":base["source_conflict"]}
 if op==OPERATION:
  doc["repair_attempts"]=1
  try:
   candidate=maker.produce(reference,out/"candidate",lod,repair_projection=True)
   cp=out/"candidate"/(maker.KEY+"_original.glb");sig=geometry_signature(cp)
   before=base["texture_repair"];after=candidate["texture_repair"]
   same_geometry=(sig==base_sig)
   same_evidence=all(candidate.get(k)==base.get(k) for k in ("triangles","parts","bones","walking_pairs","claws","abdomen_segments","fan_paddles","long_antennae","teeth_evidence","root_attachments","clips","source_conflict"))
   improved=(after["sample_vertices"]==before["sample_vertices"] and after["neutral_bright_after"]<before["neutral_bright_after"] and after["source_detected_neutral_bright_pixels"]==before["source_detected_neutral_bright_pixels"] and after["source_rejected_neutral_bright_pixels"]>0 and sha(cp)!=sha(base_path))
   native_after=native_probe(eng,cp,project,probe) if engine is None or eng is not None else {"status":"HOLD_NATIVE_ENGINE_REFUSED"}
   native_ok=(native_base["status"]=="NATIVE_MOTION_PASS" and native_after["status"]=="NATIVE_MOTION_PASS" and native_base["result"]==native_after["result"])
   native_missing=(native_base["status"]==native_after["status"]=="HOLD_NATIVE_43_UNAVAILABLE")
   doc["candidate"]={"candidate":"candidate/"+cp.name,"sha256":sha(cp),"geometry_skin_animation_signature":sig,"measurement":after,"native":native_after}
   doc["comparison"]={"same_geometry_skin_animation":same_geometry,"same_anatomy_evidence":same_evidence,"strict_measured_improvement":improved,"native_motion_equivalent":native_ok}
   # A native failure or any non-texture difference cannot select the new
   # candidate. Missing engine may select only a metric-improved review HOLD,
   # never positive validation, publication or a substitute engine.
   if same_geometry and same_evidence and improved and (native_ok or native_missing):
    doc["selected_candidate"]="candidate/"+cp.name
    doc["result"]="METRIC_IMPROVED_NATIVE_MOTION_PASS_REVIEW_HOLD" if native_ok else "METRIC_IMPROVED_NATIVE_PENDING_REVIEW_HOLD"
   else:doc["result"]="REPAIR_NOT_SELECTED_REVIEW_HOLD"
  except (ValueError,OSError,KeyError,subprocess.SubprocessError) as e:
   doc["result"]="REPAIR_ATTEMPT_FAILED_REVIEW_HOLD";doc["repair_error"]=str(e)[:500]
 else:doc["result"]=reason
 write(out/"auto_repair_receipt.json",doc)
 return doc
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);p.add_argument("--engine",type=Path);a=p.parse_args();print(json.dumps(run(a.reference,a.output,a.lod,a.engine)))
