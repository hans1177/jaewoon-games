#!/usr/bin/env python3
"""Exact source-family full humanoid review maker. No generic body fallback or registration."""
import hashlib, json, os, pathlib, shutil, struct, subprocess, sys, tempfile, zipfile
from PIL import Image
import numpy, scipy, PIL

SOURCE_SHA="a664ea43d382de96130c06fcef975fcd5dd842d87d8a211c19726c1d486f45f6"
BUNDLE_SHA="1e8b5c3efbfeeba087b8f329fa7215c40e9f57127ed6d8dcaaa03e07362f0b55"
BASE_SHA="8e761e6624b8f54536409135d1636da63b32486a90d4897f84e121d144f6fb4c"
REFERENCE_SHA="cbc9b5b14059bd1d34ab3bbb154f101e1ed5bb2714e9774cbf4587279d1390a8"
PIN="a8bc2d54ff0ac92e78ff71431b1023eda42bf482"
CLIPS=["idle","walk","attack","hit","death"]
FILES={"mh08.obj","MAKEHUMAN-LICENSE.ASSETS.md","MAKEHUMAN-LICENSE.md","fit_anatomy_v4.py","grip_fit_v5.py","prepare_v10_inputs.py","bleed_v5.py","material_atlas_v6.py","wrapped_material_v10.py","bake_shield_v10.py","repair_head_uv_v10.py"}
REFERENCE_STAGES={'shared/anatomy': {'anatomy_neutral.json': '25f83b0a815de0459612b3091c6245e0c0a2e5ed8cd9b2a70d99512488ab251c', 'anatomy_full.json': 'e6346dfd8eb4d5a95cee3186e23548a2909d0aef5073184de1228f1308d34c94'}, 'shared/material': {'source_projection.png': 'f3dffa877882c9a5d655d21c5733d2796637e99d551b8d9ba02e57fe69cac172', 'material_tiles_v6.json': 'd92b499edd69c452d482496ed69a749c591a201ba3204ba082a73c6b761de471', 'wrap_tiles_v10.json': 'a6016ca8d48d13f84a4f55c99ed50edc525c6cb429377ea0e96615bb80c5962f'}}
EXACT_LODS={"pc":{"recipe":"v10_full_original_uv_fixed","ring_sides":32},"mobile":{"recipe":"v10_mobile_batched_no_side_uv_regression","ring_sides":18}}
MARKER="# actual model render, neutral studio"
BAD_SIDE_LINE="   if abs(p.normal.x)>.91 and abs(p.normal.y)<.4 and 40<zp<109:return 756-a[1]*S*1.18,zp\n"

def sha(p):return hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
def key(obj):return hashlib.sha256(json.dumps(obj,sort_keys=True,separators=(",",":")).encode()).hexdigest()
def put_json(p,obj):p.write_text(json.dumps(obj,sort_keys=True,separators=(",",":"))+"\n")
def fail_if(not_ok,reason):
    if not_ok:raise ValueError(reason)
def run(cmd,cwd,timeout=120,env=None):
    proc=subprocess.run([str(x) for x in cmd],cwd=cwd,capture_output=True,text=True,timeout=timeout,env=env)
    if proc.returncode:raise ValueError("source recipe subprocess failed: "+str(cmd[0])+" exit "+str(proc.returncode)+"\n"+(proc.stdout+proc.stderr)[-2000:])
    return proc.stdout+proc.stderr
def extract_bundle(bundle,work):
    with zipfile.ZipFile(bundle) as z:
        names=set(z.namelist())
        fail_if(not FILES<=names,"pinned recipe incomplete")
        for name in FILES:
            zi=z.getinfo(name)
            fail_if(zi.file_size>4_000_000 or pathlib.PurePosixPath(name).name!=name,"invalid recipe member")
            (work/name).write_bytes(z.read(zi))
    fail_if(sha(work/"mh08.obj")!=BASE_SHA,"pinned CC0 neutral base mismatch")
def work_source(bundle,source,work):
    extract_bundle(bundle,work)
    shutil.copyfile(source,work/"shield.png")
    fail_if(sha(work/"shield.png")!=SOURCE_SHA,"source copy mismatch")
def glb_summary(path):
    raw=path.read_bytes()
    magic,version,total=struct.unpack_from("<4sII",raw)
    fail_if(magic!=b"glTF" or version!=2 or total!=len(raw),"invalid GLB")
    n,t=struct.unpack_from("<I4s",raw,12)
    fail_if(t!=b"JSON","missing GLB JSON")
    j=json.loads(raw[20:20+n])
    fail_if(len(j.get("skins",[]))!=1,"full recipe skin missing")
    joints=j["skins"][0]["joints"]
    clips=[a.get("name") for a in j.get("animations",[])]
    fail_if(len(joints)!=17 or set(clips)!=set(CLIPS) or len(clips)!=5,"full recipe rig/clip missing")
    ps=[p for m in j["meshes"] for p in m["primitives"]]
    fail_if(not ps or any(p.get("mode",4)!=4 or "indices" not in p or not {"POSITION","NORMAL","TEXCOORD_0","JOINTS_0","WEIGHTS_0"}<=set(p.get("attributes",{})) for p in ps),"full recipe mesh/skin layout missing")
    fail_if(not j.get("images") or any("bufferView" not in im for im in j["images"]),"embedded original projected material missing")
    return {"triangles":sum(j["accessors"][p["indices"]]["count"]//3 for p in ps),"mesh_primitives":len(ps),"joints":len(joints),"clips":sorted(clips),"bone_names":[j["nodes"][i].get("name") for i in joints],"bytes":len(raw),"sha256":sha(path)}

NATIVE_SCRIPT='''extends SceneTree
func _load_model(path:String):
 var doc=GLTFDocument.new()
 var st=GLTFState.new()
 if doc.append_from_file(path,st)!=OK:return null
 return doc.generate_scene(st)
func _initialize():
 var a=_load_model("res://models/pc.glb")
 var b=_load_model("res://models/mobile.glb")
 if a==null or b==null:print("FULL_NATIVE_FAILED import");quit(2);return
 root.add_child(a);root.add_child(b)
 var meshes1=a.find_children("*","MeshInstance3D",true,false)
 var meshes2=b.find_children("*","MeshInstance3D",true,false)
 var sk1=a.find_children("*","Skeleton3D",true,false)
 var sk2=b.find_children("*","Skeleton3D",true,false)
 var ap1=a.find_children("*","AnimationPlayer",true,false)
 var ap2=b.find_children("*","AnimationPlayer",true,false)
 if sk1.size()!=1 or sk2.size()!=1 or ap1.size()!=1 or ap2.size()!=1:print("FULL_NATIVE_FAILED rig");quit(3);return
 var s1:Skeleton3D=sk1[0]
 var s2:Skeleton3D=sk2[0]
 var p1:AnimationPlayer=ap1[0]
 var p2:AnimationPlayer=ap2[0]
 var ok=s1.get_bone_count()==17 and s2.get_bone_count()==17 and meshes1.size()>0 and meshes2.size()==1
 for k in range(s1.get_bone_count()):
  ok=ok and s1.get_bone_name(k)==s2.get_bone_name(k) and s1.get_bone_rest(k)==s2.get_bone_rest(k)
 var textured=[0,0]
 for m in meshes1:
  for i in range(m.mesh.get_surface_count()):
   var mat=m.get_active_material(i)
   if mat is StandardMaterial3D and mat.albedo_texture!=null:textured[0]+=1
 for m in meshes2:
  for i in range(m.mesh.get_surface_count()):
   var mat=m.get_active_material(i)
   if mat is StandardMaterial3D and mat.albedo_texture!=null:textured[1]+=1
 var results={}
 var samples=0
 var largest=0.0
 for clip in ["idle","walk","attack","hit","death"]:
  if not p1.has_animation(clip) or not p2.has_animation(clip):ok=false;continue
  var a1=p1.get_animation(clip)
  var a2=p2.get_animation(clip)
  ok=ok and a1.length>0 and a1.length==a2.length and a1.get_track_count()>0 and a2.get_track_count()>0
  p1.play(clip);p2.play(clip)
  var err=0.0
  var motion=0.0
  p1.seek(0,true)
  var rest:Array[Quaternion]=[]
  for k in range(17):rest.append(s1.get_bone_pose_rotation(k))
  for t in [0.0,0.12,0.30,0.37,0.50,0.72,0.91,0.999]:
   p1.seek(a1.length*t,true);p2.seek(a2.length*t,true)
   for k in range(17):
    var x=s1.get_bone_pose_rotation(k);var y=s2.get_bone_pose_rotation(k)
    err=max(err,abs(x.x-y.x),abs(x.y-y.y),abs(x.z-y.z),abs(x.w-y.w),s1.get_bone_pose_position(k).distance_to(s2.get_bone_pose_position(k)),s1.get_bone_pose_scale(k).distance_to(s2.get_bone_pose_scale(k)))
    motion=max(motion,rest[k].angle_to(x))
    samples+=1
  largest=max(largest,err)
  ok=ok and motion>0.0001
  results[clip]={"duration":a1.length,"pc_tracks":a1.get_track_count(),"mobile_tracks":a2.get_track_count(),"sampled_pose_delta":err,"actual_motion_rad":motion}
 ok=ok and largest<0.000001 and samples==680 and textured[0]>0 and textured[1]>0
 print("FULL_NATIVE_RESULT "+JSON.stringify({"ok":ok,"pc_meshes":meshes1.size(),"mobile_meshes":meshes2.size(),"joints":17,"textured_surfaces":textured,"bone_pose_samples":samples,"max_pose_delta":largest,"clips":results,"raster":false}))
 quit(0 if ok else 4)
'''
def native_proof(godot,pc,mobile,work):
    (work/"models").mkdir()
    shutil.copyfile(pc,work/"models/pc.glb");shutil.copyfile(mobile,work/"models/mobile.glb")
    (work/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Full humanoid review evidence"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    (work/"proof.gd").write_text(NATIVE_SCRIPT)
    log=run([godot,"--headless","--path",str(work),"-s","proof.gd"],work,120)
    line=next((l for l in log.splitlines() if l.startswith("FULL_NATIVE_RESULT ")),None)
    fail_if(line is None,"no native review result")
    result=json.loads(line.removeprefix("FULL_NATIVE_RESULT "))
    fail_if(not result.get("ok"),"native structural/motion review mismatch")
    result["engine_stdout_tail"]=log[-1800:]
    result["pc_sha256"]=sha(pc);result["mobile_sha256"]=sha(mobile)
    result["scope"]="standalone Godot native import/pose comparison only, no raster/device/gameplay approval"
    return result
def execute_full(source,profile_path,out,p,meshopt,blender,godot,io_helpers):
    """Called only inside current maker's per-output exclusive lock."""
    bind_output,dump=io_helpers
    source=source.resolve();out=out.resolve();profile_path=profile_path.resolve()
    fail_if(p.get("asset_id")!="shield" or p.get("component")!="full_humanoid_source_bound" or p.get("family_profile")!="triwar_shield_exact_three_view_v10","unsupported full family profile; no generic fallback")
    fail_if(p.get("source_sha256")!=SOURCE_SHA or sha(source)!=SOURCE_SHA,"source hash differs from exact traced full shield profile")
    fail_if(p.get("source_size_px")!=[1536,1024] or list(Image.open(source).size)!=p.get("source_size_px"),"source dimensions changed")
    fail_if(p.get("recipe_bundle")!="shield_full/shield_v10_repro_source.zip" or p.get("recipe_bundle_sha256")!=BUNDLE_SHA or p.get("reference_pc_sha256")!=REFERENCE_SHA,"full recipe pin differs")
    fail_if(p.get("body_source",{}).get("sha256")!=BASE_SHA or p.get("body_source",{}).get("commit")!=PIN or p.get("body_source",{}).get("license")!="CC0-1.0","full body provenance differs")
    fail_if(p.get("reference_stage_sha256")!=REFERENCE_STAGES,"known exact stage receipt pin differs")
    fail_if(p.get("lod")!=EXACT_LODS or p.get("expected_rig")!={"joints":17,"clips":CLIPS},"unsupported full recipe LOD/rig parameters")
    bundle=pathlib.Path(__file__).resolve().parent/p["recipe_bundle"]
    fail_if(sha(bundle)!=BUNDLE_SHA,"full shield recipe bundle hash differs")
    blender=pathlib.Path(blender or shutil.which("blender") or "").resolve()
    fail_if(not blender.is_file(),"actual Blender 4.3.2 binary required")
    bv=run([blender,"--version"],out,20).splitlines()[0]
    fail_if(bv!="Blender 4.3.2" or p.get("blender_version")!="4.3.2","pinned Blender version required")
    dep={"python":sys.version.split()[0],"numpy":numpy.__version__,"scipy":scipy.__version__,"pillow":PIL.__version__}
    tool={"blender_version":bv,"blender_sha256":sha(blender)}
    ps=sha(profile_path);adapter=sha(__file__);integration=sha(pathlib.Path(__file__).with_name("source_profile_maker.py"))
    manifest=out/"manifest.json";prior=json.loads(manifest.read_text()) if manifest.exists() else {}
    bind_output(out,{"schema":1,"asset_id":p["asset_id"],"component":p["component"],"source_sha256":SOURCE_SHA},prior)
    result={"schema":1,"asset_id":p["asset_id"],"component":p["component"],"source_sha256":SOURCE_SHA,"profile_sha256":ps,"adapter_sha256":adapter,"maker_integration_sha256":integration,
        "bundle_sha256":BUNDLE_SHA,"body_source":p["body_source"],"toolchain":{**dep,**tool},
        "stages":{},"visual_approval":False,"game_registration":False,"hold_reasons":["user rejected commercial visual quality; source-bound geometry, material and motion are review-only","hand-traced source covers visible views only; hidden depth/volume and PBR not measured","native GPU raster/device/gameplay not verified","unsupported full humanoid families require explicit new source-linked recipe"]}
    notices=[]
    def stage(name,inputs,files,job):
        ident=key({"name":name,"profile":ps,"source":SOURCE_SHA,"bundle":BUNDLE_SHA,"adapter":adapter,"maker":integration,"inputs":inputs})
        old=prior.get("stages",{}).get(name,{})
        fail_if(any((out/f).is_symlink() for f in files),"symlink output forbidden")
        if old.get("cache_key")==ident and all((out/f).is_file() and sha(out/f)==old.get("files",{}).get(f) for f in files):
            result["stages"][name]=old;notices.append(name+": CACHE_HIT");return
        ref=REFERENCE_STAGES.get(name)
        if ref and set(ref)==set(files) and all((out/f).is_file() and sha(out/f)==ref[f] for f in files):
            result["stages"][name]={"cache_key":ident,"files":ref,"state":"FULL_HUMANOID_EVIDENCE_ONLY","reference_exact":True}
            notices.append(name+": EXACT_REFERENCE_REUSED")
            dump(manifest,result)
            return
        with tempfile.TemporaryDirectory(prefix=".shield-stage-",dir=out) as d:
            w=pathlib.Path(d);job(w)
            fail_if(any(not (w/f).is_file() or (w/f).is_symlink() for f in files),"recipe did not produce all stage outputs")
            hashes={f:sha(w/f) for f in files}
            for f in files:os.replace(w/f,out/f)
        result["stages"][name]={"cache_key":ident,"files":hashes,"state":"FULL_HUMANOID_EVIDENCE_ONLY"};notices.append(name+": BUILT")
        dump(manifest,result)
    def anatomy(w):
        work_source(bundle,source,w)
        for script in ["fit_anatomy_v4.py","grip_fit_v5.py","prepare_v10_inputs.py"]:run([sys.executable,script],w)
        shutil.move(w/"fitted_anatomy_v4.json",w/"anatomy_neutral.json")
        shutil.move(w/"fitted_anatomy_v10.json",w/"anatomy_full.json")
    stage("shared/anatomy",dep,["anatomy_neutral.json","anatomy_full.json"],anatomy)
    def material(w):
        work_source(bundle,source,w)
        for script in ["bleed_v5.py","material_atlas_v6.py","wrapped_material_v10.py"]:run([sys.executable,script],w)
        shutil.move(w/"shield_projection_v10.png",w/"source_projection.png")
    stage("shared/material",dep,["source_projection.png","material_tiles_v6.json","wrap_tiles_v10.json"],material)
    def rig_job(w,lod):
        work_source(bundle,source,w)
        for a,b in [("anatomy_neutral.json","fitted_anatomy_v4.json"),("anatomy_full.json","fitted_anatomy_v10.json"),("source_projection.png","shield_projection_v10.png"),("material_tiles_v6.json","material_tiles_v6.json"),("wrap_tiles_v10.json","wrap_tiles_v10.json")]:shutil.copyfile(out/a,w/b)
        script=(w/"bake_shield_v10.py").read_text()
        fail_if(script.count(MARKER)!=1,"source recipe render boundary changed")
        script=script.split(MARKER,1)[0] # geometry/material/rig export same; no automatic render reroll
        if lod=="mobile":
            fail_if(script.count(BAD_SIDE_LINE)!=1,"known UV correction boundary changed")
            script=script.replace(BAD_SIDE_LINE,"") # head-specific UV repair before joined skin, not generic fallback
        (w/"export_only.py").write_text("import os\nos.chdir(os.path.dirname(os.path.abspath(__file__)))\n"+script)
        env=dict(os.environ);env.pop("SHIELD_MOBILE",None);env["PWD"]=str(w)
        if lod=="mobile":env["SHIELD_MOBILE"]="1"
        bl=run([blender,"-t","4","-b","--python-exit-code","3","--python",str(w/"export_only.py")],w,180,env)
        fail_if(not (w/("shield_v10.glb" if lod=="pc" else "shield_v10_mobile_batched.glb")).is_file(),"Blender did not export: "+bl[-1800:])
        if lod=="pc":
            run([sys.executable,"repair_head_uv_v10.py"],w)
            model=w/"shield_v10_uvfixed.glb"
        else:model=w/"shield_v10_mobile_batched.glb"
        info=glb_summary(model);fail_if(lod=="mobile" and info["mesh_primitives"]!=1,"mobile combined skin missing")
        if lod=="pc":info["reference_sha256"]=REFERENCE_SHA;info["reference_exact"]=info["sha256"]==REFERENCE_SHA
        info["scope"]="review-only full source-derived assembly; no commercial quality approval"
        shutil.move(model,w/(lod+".glb"));put_json(w/(lod+".rig.receipt.json"),info)
    common=[sha(out/f) for f in ["anatomy_neutral.json","anatomy_full.json","source_projection.png","material_tiles_v6.json","wrap_tiles_v10.json"]]
    for lod in ["pc","mobile"]:
        stage(lod+"/rig_export",[common,tool,p["lod"][lod]], [lod+".glb",lod+".rig.receipt.json"],lambda w,lod=lod:rig_job(w,lod))
        info=json.loads((out/(lod+".rig.receipt.json")).read_text())
        result["stages"][lod+"/rig_export"]["geometry_evidence"]=info
    fail_if(result["stages"]["mobile/rig_export"]["geometry_evidence"]["triangles"]>=result["stages"]["pc/rig_export"]["geometry_evidence"]["triangles"],"mobile LOD reduction missing")
    if godot:
        godot=pathlib.Path(godot).resolve();fail_if(not godot.is_file(),"Godot executable unavailable")
        version=run([godot,"--version"],out,20).splitlines()[0]
        fail_if(not version.startswith("4.3."),"native Godot4.3 required for this requested evidence")
        stage("native/pc_mobile_pair",[sha(out/"pc.glb"),sha(out/"mobile.glb"),version,sha(godot),key(NATIVE_SCRIPT)],["native-full-pair.json"],lambda w:put_json(w/"native-full-pair.json",native_proof(godot,out/"pc.glb",out/"mobile.glb",w)))
    if meshopt:
        script,library=meshopt;pin="9e1f07b159d3cb777f1c67ed31fc11fd117986f4"
        tid={"upstream_commit":pin,"license":"MIT","adapter_sha256":sha(script),"library_sha256":sha(library),"pin_manifest_sha256":sha(script.with_name("upstream_pin.json")),"build_receipt_sha256":sha(library.with_name(library.name+".build.json"))}
        for lod in ["pc","mobile"]:
            def opt(w,lod=lod):
                src=out/(lod+".glb");dest=w/(lod+".meshopt.glb");receipt=w/(lod+".meshopt.receipt.json")
                run([sys.executable,script,src,dest,"--library",library,"--report",receipt],w,60)
                r=json.loads(receipt.read_text())
                fail_if(r.get("upstream_commit")!=pin or r.get("license")!="MIT" or r.get("status")!="REVIEW_ONLY_NO_REGISTRATION" or r.get("input_sha256")!=sha(src) or r.get("output_sha256")!=sha(dest) or r.get("adapter_sha256")!=tid["adapter_sha256"] or r.get("library_sha256")!=tid["library_sha256"] or r.get("source_pin_manifest_sha256")!=tid["pin_manifest_sha256"] or not r.get("equivalence") or set(r["equivalence"].values())!={"EXACT"},"meshoptimizer evidence mismatch")
            name=lod+"/meshopt"
            try:stage(name,[sha(out/(lod+".glb")),tid],[lod+".meshopt.glb",lod+".meshopt.receipt.json"],opt)
            except (ValueError,OSError,subprocess.TimeoutExpired) as exc:
                result["stages"][name]={"state":"HOLD_UNSUPPORTED_OR_FAILED","reason":str(exc)[-1500:],"upstream":tid};notices.append(name+": HOLD")
    dump(manifest,result)
    print("\n".join(notices));print("FULL_HUMANOID_VISUAL_HOLD; no registry/game writes")
    return result
