#!/usr/bin/env python3
"""Preconnect the existing Godot quadruped producer to native source staging.
Only committed source profiles are supported. Legacy maker and active game are unchanged.
"""
import argparse,hashlib,json,math,shutil,struct,subprocess,sys
from pathlib import Path
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILES=json.loads(Path(__file__).with_name("quadruped_family_profiles.json").read_text())
SUPPORTED=frozenset(PROFILES)
def source_path(species):
    if species not in SUPPORTED:raise ValueError("unsupported quadruped profile")
    return PROFILES[species]["source"]
def sha(path):return native.digest(path)
def read(rel):return native.read_json(GAME/rel)
def identity(job,jobpath,source_commit):
    species=job.get("species")
    if species not in SUPPORTED or job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("unsupported exact quadruped profile")
    p=PROFILES[species];ref=native.validate_reference(job,jobpath);rel=source_path(species);receipt=rel[:-4]+".receipt.json"
    src=shared.committed(rel,source_commit);rc=shared.committed(receipt,source_commit);d=read(receipt)
    if (ref!=(GAME/rel).resolve() or d.get("schema")!="sea-ledger-beast-reference-intake-v1" or d.get("platform")!="godot" or d.get("species")!=species
        or d.get("reference")!=ref.name or d.get("reference_sha256")!=src["sha256"] or d.get("reference_git_blob")!=src["blob"] or d.get("bytes")!=ref.stat().st_size
        or d.get("reference_origin")!="generated_original_composite" or d.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or d.get("status")!="SOURCE_ONLY_HOLD"
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("layout",{}).get("kind")!="quadruped_side_front_rear"
        or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","rig_generated","native_render_verified","visual_approval","production_activation"))):raise ValueError("exact composite source receipt mismatch")
    im=d.get("image",{})
    if im.get("format")!="PNG" or im.get("mode")!="RGB" or im.get("alpha") is not False or im.get("width")!=im.get("height") or not isinstance(im.get("width"),int):raise ValueError("square RGB source required")
    life=read("data/life.json").get("species",{})
    if life.get(species,{}).get("key")!=p["life_key"]:raise ValueError("canonical Life identity missing")
    for path in ("assets/beasts/"+species+".glb","assets/animals/zoo_"+species+"_original.glb","assets/animals/"+species+".glb"):
        if (GAME/path).exists() or shared.git("ls-tree",source_commit,"--","godot-games/sea-ledger/"+path):raise ValueError("existing exact model preserved")
    paths=["tools/beasts/quadruped_family_stage.py","tools/beasts/quadruped_family_profiles.json","tools/beasts/quadruped_family_motion_probe.gd","tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/fish/flat_ray_stage.py","data/life.json","scripts/beast.gd","shaders/beast_fur.gdshader"]
    parents=d.get("parents",[])
    if not isinstance(parents,list) or len(parents)!=2:raise ValueError("two exact composite parent sources required")
    seen=set()
    for row in parents:
        raw=row.get("path","");rp=row.get("receipt_path","")
        if raw.startswith("godot-games/sea-ledger/"):raw=raw[len("godot-games/sea-ledger/"):]
        if rp.startswith("godot-games/sea-ledger/"):rp=rp[len("godot-games/sea-ledger/"):]
        if not raw.startswith("tools/beasts/references/") or not rp.startswith("tools/beasts/references/") or ".." in Path(raw).parts or ".." in Path(rp).parts or raw==rel or raw in seen:raise ValueError("invalid source parent path")
        seen.add(raw)
        actual=shared.committed(raw,source_commit);proof=shared.committed(rp,source_commit)
        if actual["blob"]!=row.get("git_blob") or actual["sha256"]!=row.get("sha256") or proof["blob"]!=row.get("receipt_git_blob"):raise ValueError("changed parent source identity")
        paths.extend([raw,rp])
    bindings={f:shared.committed(f,source_commit) for f in paths}
    return {"recipe_family":"quadruped_existing_beast","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "implementation":bindings["tools/beasts/quadruped_family_stage.py"]["sha256"],"recipe_sources":bindings,
            "target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def embed_skin(original,skin,metadata,out):
    """Only for detached asset-only preview. Preserve original legacy GLB.
    Exact existing shader rest-position projection is applied to TEXCOORD_0.
    This is not recreation of fur-shell shading or proof of hidden anatomy.
    """
    raw=original.read_bytes()
    if struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("invalid existing maker GLB")
    size,tag=struct.unpack_from("<I4s",raw,12)
    if tag!=b"JSON":raise ValueError("invalid GLB JSON")
    doc=json.loads(raw[20:20+size]);at=20+size;bs,bk=struct.unpack_from("<I4s",raw,at)
    if bk!=b"BIN\x00" or at+8+bs!=len(raw):raise ValueError("invalid binary block")
    binary=bytearray(raw[at+8:]);uv=metadata.get("uv",[])
    if len(uv)!=4 or not all(isinstance(x,(int,float)) and math.isfinite(x) for x in uv):raise ValueError("existing source UV metadata missing")
    if metadata.get("head"):raise ValueError("separate head texture requires own exact source projection")
    def add(buf):
        while len(binary)%4:binary.append(0)
        i=len(doc["bufferViews"]);doc["bufferViews"].append({"buffer":0,"byteOffset":len(binary),"byteLength":len(buf)});binary.extend(buf);return i
    def floats(idx,components):
        acc=doc["accessors"][idx];view=doc["bufferViews"][acc["bufferView"]]
        if acc["componentType"]!=5126 or acc["type"]!=f"VEC{components}" or view.get("buffer",0)!=0 or acc.get("sparse"):raise ValueError("unsupported original accessor")
        at=view.get("byteOffset",0)+acc.get("byteOffset",0);stride=view.get("byteStride",4*components)
        if at+max(0,acc["count"]-1)*stride+4*components>len(binary):raise ValueError("source accessor bounds")
        return [struct.unpack_from("<"+"f"*components,binary,at+i*stride) for i in range(acc["count"])]
    payload=skin.read_bytes();imageidx=doc.setdefault("images",[]);ti=len(imageidx);imageidx.append({"bufferView":add(payload),"mimeType":"image/jpeg","name":"Exact existing maker side-skin source"})
    tex=doc.setdefault("textures",[]);index=len(tex);tex.append({"source":ti});materials=doc["materials"];mapped=0
    for mesh in doc["meshes"]:
        if mesh["name"]!="body":continue
        for prim in mesh["primitives"]:
            attrs=prim["attributes"];values=floats(attrs["POSITION"],3);outbuf=bytearray()
            for x,y,z in values:
                a=uv[0]-z*uv[1];b=uv[2]-y*uv[3]
                if not math.isfinite(a+b):raise ValueError("nonfinite projected source UV")
                outbuf.extend(struct.pack("<ff",min(1.,max(0.,a)),min(1.,max(0.,b))))
            vi=add(outbuf);doc["bufferViews"][vi]["target"]=34962
            idx=len(doc["accessors"]);doc["accessors"].append({"bufferView":vi,"componentType":5126,"count":len(values),"type":"VEC2"})
            attrs["TEXCOORD_0"]=idx;attrs.pop("COLOR_0",None)
            material=materials[prim["material"]];material["pbrMetallicRoughness"]={"baseColorTexture":{"index":index},"metallicFactor":0.,"roughnessFactor":.78};mapped+=1
    if mapped!=1:raise ValueError("expected exactly one legacy body primitive")
    for mat in materials:mat.setdefault("pbrMetallicRoughness",{"metallicFactor":0.,"roughnessFactor":.72})
    while len(binary)%4:binary.append(0)
    doc["buffers"][0]["byteLength"]=len(binary);j=json.dumps(doc,separators=(",",":")).encode();j+=b" "*(-len(j)%4)
    out.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(j)+len(binary))+struct.pack("<I4s",len(j),b"JSON")+j+struct.pack("<I4s",len(binary),b"BIN\x00")+binary)

def produce(reference,stage,species):
    p=PROFILES[species];stage.mkdir(exist_ok=False);legacy=stage/"legacy";legacy.mkdir()
    # Existing exact maker CLI, no independent geometry implementation.
    result=subprocess.run([sys.executable,str(GAME/"tools/beasts/beast.py"),p["maker_arg"],str(legacy),str(reference)],capture_output=True,text=True,timeout=780)
    (stage/"producer.log").write_text(result.stdout+"\n"+result.stderr)
    if result.returncode:raise ValueError("existing beast maker refused source, inspect exact producer log")
    original=legacy/(species+".glb");skin=legacy/(species+"_skin.jpg");meta=legacy/"beasts.json"
    if not all(x.is_file() for x in (original,skin,meta)):raise ValueError("existing maker output incomplete")
    data=native.read_json(meta)[species];candidate=stage/("zoo_"+species+"_original.glb")
    embed_skin(original,skin,data,candidate)
    a=native.actual_glb(candidate)
    required={"idle","walk","run","die"}
    if not required.issubset(set(a["clips"])) or a["triangles"]>p["triangle_budget"] or a["joints"]!=p["joints"]:raise ValueError("existing beast model/rig/LOD proof mismatch")
    good=all(a["topology"][k]==0 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
    technical="HOLD_TARGET43_UNAVAILABLE"; motion=None; exe=shared.engine()
    if exe:
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated quadruped motion review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        motionlog=stage/"native43_motion.log"
        args=[str(exe),"--headless","--path",str(stage),"--script",str(GAME/"tools/beasts/quadruped_family_motion_probe.gd"),"--",str(candidate),str(p["joints"])]
        run=subprocess.run(args,capture_output=True,text=True,timeout=100)
        raw=run.stdout+"\n"+run.stderr;motionlog.write_text(raw)
        metric={}
        for line in run.stdout.splitlines():
            if line.startswith("{"):
                try:metric=json.loads(line)
                except ValueError:pass
        lines=raw.splitlines();errors=[i for i,x in enumerate(lines) if "ERROR:" in x or "WARNING:" in x]
        dummy_only=bool(errors) and all(lines[i]=='ERROR: Parameter "m" is null.' and i+1<len(lines) and lines[i+1].strip()=="at: mesh_get_surface_count (servers/rendering/dummy/storage/mesh_storage.h:120)" for i in errors)
        good_motion=(run.returncode==0 and metric.get("bones")==p["joints"] and metric.get("failures")==0 and len(metric.get("rows",[]))==4 and all(x.get("pass") is True for x in metric["rows"]) and (not errors or dummy_only))
        technical=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_TECHNICAL_MOTION_PASS") if good_motion and good else "HOLD_NATIVE_MOTION"
        motion={"artifact":motionlog.name,"sha256":sha(motionlog),"metrics":metric,"exit_code":run.returncode}
    proof={"schema":"sea-ledger-quadruped-family-producer-v1","species":species,"source_sha256":sha(reference),"rows":[{"lod":"mobile","candidate":candidate.name,"candidate_sha256":sha(candidate),"triangles":a["triangles"],"joints":a["joints"],"clips":a["clips"],"topology":a["topology"]}],
        "legacy_glb_sha256":sha(original),"source_skin_sha256":sha(skin),"source_metadata_sha256":sha(meta),"single_all_device_lod":True,"source_texture_embedded":True,
        "texture_scope":"Exact existing maker source side projection; hidden/front/rear appearance and fur-shell rendering inferred, not native shader equivalence.",
        "technical_topology_pass":good,"technical_status":technical,"native_motion_proof":motion,"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(proof,indent=2)+"\n")
def run(job,jobpath,out,report,key,timeout):
    species=job["species"];ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if sha(copy)!=key["reference_sha256"]:raise ValueError("copied source changed")
    stage=out/"quadruped_stage";code=native.call(Path(__file__),["--produce","--reference",copy,"--output",stage,"--species",species],out,timeout,report)
    if code:report.update(status="HOLD",reason="existing exact beast maker refused source",retry_same_identity=False);return
    mp=stage/"manifest.json";m=native.read_json(mp)
    if m.get("schema")!="sea-ledger-quadruped-family-producer-v1" or m.get("species")!=species or m.get("source_sha256")!=key["reference_sha256"] or any(m.get(k) is not False for k in ("visual_approval","native_render_verified","production_activation")) or len(m.get("rows",[]))!=1:raise ValueError("stage identity mismatch")
    row=m["rows"][0];candidate=native.within(stage,row["candidate"]);a=native.actual_glb(candidate)
    if row["lod"]!="mobile" or sha(candidate)!=row["candidate_sha256"]:raise ValueError("candidate changed")
    outputs=[{**a,"lod":"mobile","candidate":candidate.relative_to(out).as_posix(),"technical_status":m["technical_status"]}]
    for name in ("manifest.json","producer.log","legacy/"+species+".glb","legacy/"+species+"_skin.jpg","legacy/beasts.json"):
        q=native.within(stage,name);outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"proof"})
    if m.get("native_runner_sha256")!=key["target_43_sha256"]:raise ValueError("native runner identity changed")
    motion=m.get("native_motion_proof")
    if motion:
        q=native.within(stage,motion["artifact"])
        if sha(q)!=motion["sha256"]:raise ValueError("native motion log changed")
        outputs.append({"candidate":q.relative_to(out).as_posix(),"sha256":sha(q),"artifact_kind":"native_motion_proof"})
    technical=m["technical_status"];passed=technical in ("NATIVE43_TECHNICAL_MOTION_PASS","NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD")
    report.update(status="REVIEW_HOLD",reason="actual legacy source geometry and embedded side skin; hidden surface and fur-shell visual fit pending",recipe_family="quadruped_existing_beast",reference_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),stage_manifest=mp.relative_to(out).as_posix(),stage_manifest_sha256=sha(mp),outputs=outputs,
        technical_motion_verified=passed,native_43_motion_proof={"status":technical,"engine_sha256":m["native_runner_sha256"]},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--produce",action="store_true",required=True);a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",choices=tuple(SUPPORTED),required=True);x=a.parse_args();produce(x.reference,x.output,x.species)
