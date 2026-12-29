#!/usr/bin/env python3
"""Preconnect the existing Godot quadruped producer to native source staging.
Only committed source profiles are supported. Legacy maker and active game are unchanged.
"""
import argparse,hashlib,json,math,shutil,struct,subprocess,sys
from pathlib import Path
from importlib.metadata import version,PackageNotFoundError
GAME=Path(__file__).resolve().parents[2];ROOT=GAME.parents[1]
sys.path.insert(0,str(GAME/"tools"))
import vibe_native_job as native
from fish import flat_ray_stage as shared
PROFILES=json.loads(Path(__file__).with_name("quadruped_family_profiles.json").read_text())
SUPPORTED=frozenset(k for k,p in PROFILES.items() if not p.get("source_hold"))
EXTRA_PINS={"fast-simplification":"0.2.0","scikit-image":"0.26.0"}
def asset_key(species):
    if species not in SUPPORTED:raise ValueError("unsupported quadruped profile")
    return PROFILES[species]["asset_id"]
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
    if (ref!=(GAME/rel).resolve() or src!={"blob":p["source_git_blob"],"sha256":p["source_sha256"]} or rc["blob"]!=p["source_receipt_git_blob"] or d.get("schema")!="sea-ledger-beast-reference-intake-v1" or d.get("platform")!="godot" or d.get("species")!=species
        or d.get("reference")!=ref.name or d.get("reference_sha256")!=src["sha256"] or d.get("reference_git_blob")!=src["blob"] or d.get("bytes")!=ref.stat().st_size
        or d.get("reference_origin")!=p.get("source_origin","generated_original_composite") or d.get("reference_review")!="SOURCE_AVAILABLE_HOLD" or d.get("status")!="SOURCE_ONLY_HOLD"
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("layout",{}).get("kind")!="quadruped_side_front_rear"
        or any(d.get(k) is not False for k in ("source_semantics_verified","geometry_produced","rig_generated","native_render_verified","visual_approval","production_activation"))):raise ValueError("exact source receipt mismatch")
    im=d.get("image",{})
    if im.get("format")!="PNG" or im.get("mode")!="RGB" or im.get("alpha") is not False or im.get("width")!=im.get("height") or not isinstance(im.get("width"),int):raise ValueError("square RGB source required")
    life=read("data/life.json").get("species",{})
    if life.get(p.get("life_species",species),{}).get("key")!=p["life_key"]:raise ValueError("canonical Life identity missing")
    fresh=p.get("independent_review_only") is True
    current_paths=["assets/animals/"+p["asset_id"]+"_original.glb","assets/animals/"+p["asset_id"]+".glb"]
    if not fresh:current_paths.extend(["assets/beasts/"+species+".glb","assets/animals/"+species+".glb"])
    for path in current_paths:
        if (GAME/path).exists() or shared.git("ls-tree",source_commit,"--","godot-games/sea-ledger/"+path):raise ValueError("existing exact model preserved")
    if fresh:
        old=p["preserve_legacy"]
        if old["path"]!="assets/beasts/"+p["life_species"]+".glb" or shared.git("rev-parse",source_commit+":godot-games/sea-ledger/"+old["path"])!=old["git_blob"]:
            raise ValueError("existing legacy source identity changed")
        if d.get("provenance",{}).get("independent_of_legacy_roblox") is not True or p.get("source_origin") not in ("generated_original","generated_original_composite"):
            raise ValueError("fresh independent Godot source required")
    paths=["tools/beasts/quadruped_family_stage.py","tools/beasts/quadruped_family_profiles.json","tools/beasts/quadruped_family_motion_probe.gd","tools/beasts/beast.py","tools/beasts/auto.py","tools/beasts/heads.py","tools/vibe_native_job.py","tools/vibe_native_batch.py","tools/fish/flat_ray_stage.py","data/life.json","scripts/beast.gd","shaders/beast_fur.gdshader"]
    parents=d.get("parents",[])
    if fresh:
        expected_parents=p.get("source_parent_paths",[])
        if p["source_origin"]=="generated_original":
            if parents or expected_parents:raise ValueError("fresh original must not reuse old parent source")
        elif len(parents)!=2 or len(expected_parents)!=2:
            raise ValueError("fresh corrected source requires exact two independent original parents")
        else:
            proof_fields=("path","receipt_path","git_blob","sha256","receipt_git_blob")
            if [{k:row.get(k) for k in proof_fields} for row in parents]!=expected_parents:
                raise ValueError("corrected fresh parent binding mismatch")
    elif not isinstance(parents,list) or len(parents) not in (2,3):raise ValueError("exact two-view or corrected three-parent composite required")
    seen=set()
    for row in parents:
        raw=row.get("path","");rp=row.get("receipt_path","")
        if raw.startswith("godot-games/sea-ledger/"):raw=raw[len("godot-games/sea-ledger/"):]
        if rp.startswith("godot-games/sea-ledger/"):rp=rp[len("godot-games/sea-ledger/"):]
        # A source-only fresh correction can reference its exact archived original;
        # otherwise keep legacy reference-only path restriction.
        roots=("tools/beasts/references/","tools/beasts/evidence/") if fresh else ("tools/beasts/references/",)
        if fresh and p.get("source_recovery"):
            # The exact recovered Godot source pair is pinned by profile and receipts;
            # no arbitrary legacy ref image path allowed.
            roots=roots+("tools/beasts/ref/",)
        if not raw.startswith(roots) or not rp.startswith(roots) or ".." in Path(raw).parts or ".." in Path(rp).parts or raw==rel or raw in seen:raise ValueError("invalid source parent path")
        seen.add(raw)
        actual=shared.committed(raw,source_commit);proof=shared.committed(rp,source_commit)
        if actual["blob"]!=row.get("git_blob") or actual["sha256"]!=row.get("sha256") or proof["blob"]!=row.get("receipt_git_blob"):raise ValueError("changed parent source identity")
        if fresh:
            parent=read(rp);prov=parent.get("provenance",{})
            independent=prov.get("independent_of_legacy_roblox") is True
            recovery=p.get("source_recovery")
            if recovery:
                source_original=expected_parents[0]
                if row==parents[0]:
                    independent=(parent.get("reference_origin")=="existing_godot_original_recovered" and
                        all(prov.get(k)==recovery[k] for k in ("source_pr","source_commit","source_path")))
                else:
                    condition=prov.get("conditioned_on",{})
                    independent=(parent.get("reference_origin")=="generated_original" and prov.get("only_missing_views") is True
                        and condition.get("git_blob")==source_original["git_blob"] and condition.get("sha256")==source_original["sha256"])
            if (parent.get("species")!=species or parent.get("platform")!="godot" or parent.get("reference_git_blob")!=actual["blob"]
                or parent.get("reference_sha256")!=actual["sha256"] or not independent
                or parent.get("production_activation") is not False):
                raise ValueError("corrected original parent proof changed")
        paths.extend([raw,rp])
    if len(parents)==3:
        prior=d.get("transformation",{}).get("prior_composite",{})
        raw=prior.get("path","");rp=prior.get("receipt_path","")
        if not raw.startswith("tools/beasts/evidence/") or not rp.startswith("tools/beasts/evidence/") or ".." in Path(raw).parts or ".." in Path(rp).parts:raise ValueError("corrected source must preserve exact archived prior composite")
        actual=shared.committed(raw,source_commit);proof=shared.committed(rp,source_commit)
        if actual["blob"]!=prior.get("git_blob") or actual["sha256"]!=prior.get("sha256") or proof["blob"]!=prior.get("receipt_git_blob"):raise ValueError("archived prior source identity changed")
        old=read(rp)
        if old.get("species")!=species or old.get("reference_sha256")!=actual["sha256"] or old.get("reference_git_blob")!=actual["blob"]:raise ValueError("archived prior receipt mismatch")
        paths.extend([raw,rp])
    if p.get("source_anatomy",{}).get("source_antler_profile"):paths.append("tools/beasts/cervid_source.py")
    if p.get("observed_review"):paths.append(p["observed_review"]["observation"])
    bindings={f:shared.committed(f,source_commit) for f in paths}
    return {"recipe_family":"quadruped_existing_beast","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],
            "implementation":bindings["tools/beasts/quadruped_family_stage.py"]["sha256"],"recipe_sources":bindings,
            "extra_dependencies":EXTRA_PINS,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def repair_body_indices(positions,normals,faces):
    """Repair only index-level numeric micro defects in intended closed body.
    Preserve every vertex, rig channel, skin weight, normal and texture coordinate.
    Refuse unknown seam, coincident vertices or inconsistent orientation.
    """
    from collections import defaultdict
    original=[tuple(x) for x in faces];tri=list(original)
    def incidence(rows):
        out=defaultdict(list)
        for i,row in enumerate(rows):
            for a,b in ((row[0],row[1]),(row[1],row[2]),(row[2],row[0])):out[tuple(sorted((a,b)))].append((i,a,b))
        return out
    def counts(e):return {"boundary_edges":sum(len(v)==1 for v in e.values()),"nonmanifold_edges":sum(len(v)>2 for v in e.values())}
    before=incidence(tri);report={"before":counts(before),"removed_opposite_duplicate_pairs":[],"filled_micro_triangle_loops":[],"vertex_arrays_unchanged":True}
    def hold(reason):
        report.update(status="HOLD_UNREPAIRED_BODY",reason=reason,after=report["before"])
        return original,report
    if not any(report["before"].values()):report.update(status="NO_BODY_REPAIR_NEEDED",after=report["before"]);return original,report
    quant=[tuple(round(x*1e6) for x in p) for p in positions]
    if len(set(quant))!=len(quant):return hold("coincident body vertices require separate authored seam review")
    groups=defaultdict(list)
    for i,row in enumerate(tri):groups[tuple(sorted(row))].append(i)
    drops=set()
    for key,rows in groups.items():
        if len(rows)==1:continue
        if len(rows)!=2:return hold("more than two duplicate body faces")
        i,j=rows;a,b,c=tri[i];rev={(a,c,b),(c,b,a),(b,a,c)}
        if tri[j] not in rev:return hold("duplicate body winding not opposite")
        edges=[tuple(sorted(x)) for x in ((a,b),(b,c),(c,a))]
        if not any(len(before[x])>2 for x in edges):return hold("duplicate pair unrelated to nonmanifold body edge")
        if any(len(before[x])-2 not in (0,2) for x in edges):return hold("pair removal could create seam")
        drops.update(rows);report["removed_opposite_duplicate_pairs"].append({"face_indices":rows,"vertex_indices":list(key)})
    tri=[row for i,row in enumerate(tri) if i not in drops];edge=incidence(tri)
    if any(len(x)>2 for x in edge.values()):return hold("unresolved body nonmanifold")
    bd={e:x[0] for e,x in edge.items() if len(x)==1};adj=defaultdict(set)
    for a,b in bd:adj[a].add(b);adj[b].add(a)
    visited=set()
    for start in sorted(adj):
        if start in visited:continue
        component=set();todo=[start]
        while todo:
            x=todo.pop()
            if x in component:continue
            component.add(x);todo.extend(adj[x]-component)
        visited|=component
        if len(component)!=3 or any(len(adj[x])!=2 for x in component):return hold("body boundary is not an isolated triangle")
        a,b,c=sorted(component)
        if bd[tuple(sorted((a,b)))][1:]==(a,b):a,b=b,a
        if any(bd[tuple(sorted((x,y)))][1:]!=(y,x) for x,y in ((a,b),(b,c),(c,a))):return hold("invalid directed micro-hole boundary")
        span=max(math.dist(positions[x],positions[y]) for x,y in ((a,b),(b,c),(c,a)))
        if span>.0005:return hold("body boundary exceeds 0.5mm numeric repair limit")
        u=[positions[b][i]-positions[a][i] for i in range(3)];v=[positions[c][i]-positions[a][i] for i in range(3)]
        q=(u[1]*v[2]-u[2]*v[1],u[2]*v[0]-u[0]*v[2],u[0]*v[1]-u[1]*v[0]);area=math.sqrt(sum(x*x for x in q))
        if area<=1e-12:return hold("micro-hole closure creates degenerate face")
        w=[quant[b][i]-quant[a][i] for i in range(3)];z=[quant[c][i]-quant[a][i] for i in range(3)]
        if not any((w[1]*z[2]-w[2]*z[1],w[2]*z[0]-w[0]*z[2],w[0]*z[1]-w[1]*z[0])):return hold("quantized micro-hole closure is degenerate")
        mean=[sum(normals[x][i] for x in (a,b,c))/3 for i in range(3)];agreement=sum(x*y for x,y in zip(q,mean))/area
        if agreement<.8:return hold("micro-hole normal inconsistent with existing surface")
        tri.append((a,b,c));report["filled_micro_triangle_loops"].append({"vertex_indices":[a,b,c],"span_m":span,"double_area_m2":area,"normal_agreement":agreement})
    after=counts(incidence(tri))
    if any(after.values()):return hold("body incidence not closed after narrow repair")
    report.update(status="MICRO_BODY_INDEX_REPAIR",after=after)
    return tri,report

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
    tex=doc.setdefault("textures",[]);index=len(tex);tex.append({"source":ti});materials=doc["materials"];mapped=0;body_repair=None
    for mesh in doc["meshes"]:
        if mesh["name"]!="body":continue
        for prim in mesh["primitives"]:
            attrs=prim["attributes"];values=floats(attrs["POSITION"],3);outbuf=bytearray()
            normals=floats(attrs["NORMAL"],3)
            ai=doc["accessors"][prim["indices"]];view=doc["bufferViews"][ai["bufferView"]]
            if ai["type"]!="SCALAR" or ai["componentType"]!=5125 or ai["count"]%3 or ai.get("sparse") or view.get("byteStride",4)!=4:raise ValueError("unsupported exact legacy body index layout")
            off=view.get("byteOffset",0)+ai.get("byteOffset",0)
            if off+ai["count"]*4>len(binary):raise ValueError("body index bounds")
            faces=[struct.unpack_from("<III",binary,off+i*12) for i in range(ai["count"]//3)]
            repaired,body_repair=repair_body_indices(values,normals,faces)
            if body_repair["status"]=="MICRO_BODY_INDEX_REPAIR":
                ib=b"".join(struct.pack("<III",*face) for face in repaired);vi=add(ib);doc["bufferViews"][vi]["target"]=34963
                prim["indices"]=len(doc["accessors"]);doc["accessors"].append({"bufferView":vi,"componentType":5125,"count":3*len(repaired),"type":"SCALAR"})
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
    return body_repair

def intended_open_layout(species,source_sha,actual,repair,skin_sha):
    """Exact reviewed closed body plus distinct legacy open extras; not a
    claim of anatomical/material equivalence or closed whole-model topology."""
    p=PROFILES[species];obs=p.get("observed_review");top=actual["topology"];parts=top["primitives"]
    if not obs:return False
    if (source_sha!=p["source_sha256"] or skin_sha!=obs["source_skin_sha256"]
        or actual["triangles"]!=obs["triangles"] or actual["joints"]!=p["joints"] or len(actual["clips"])!=obs["clips"]
        or len(parts)!=len(obs["parts"]) or any(top[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
        or top["welded_boundary_edges"]!=sum(x["boundary"] for x in obs["parts"])
        or not isinstance(repair,dict) or repair.get("status")!=obs.get("body_repair_status","MICRO_BODY_INDEX_REPAIR") or repair.get("vertex_arrays_unchanged") is not True
        or repair.get("before")!=obs["body_repair_before"] or repair.get("after")!=obs["body_repair_after"]):
        return False
    return all(a["mesh"]==b["mesh"] and a["primitive"]==0 and a["triangles"]==b["triangles"] and a["welded_boundary_edges"]==b["boundary"]
        and not any(a[k] for k in ("welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals")) for a,b in zip(parts,obs["parts"]))
def produce(reference,stage,species):
    p=PROFILES[species]
    actual_deps={}
    for n,v in EXTRA_PINS.items():
        try:actual_deps[n]=version(n)
        except PackageNotFoundError as e:raise ValueError("exact existing quadruped dependency unavailable: "+n) from e
        if actual_deps[n]!=v:raise ValueError("exact existing quadruped dependency mismatch: "+n)
    stage.mkdir(exist_ok=False);legacy=stage/"legacy";legacy.mkdir()
    # Existing exact maker CLI, no independent geometry implementation.
    args=[sys.executable,str(GAME/"tools/beasts/beast.py"),p["maker_arg"],str(legacy),str(reference)]
    if p["maker_arg"]=="source_family":args.append(species)
    result=subprocess.run(args,capture_output=True,text=True,timeout=780)
    (stage/"producer.log").write_text(result.stdout+"\n"+result.stderr)
    if result.returncode:raise ValueError("existing beast maker refused source, inspect exact producer log")
    original=legacy/(species+".glb");skin=legacy/(species+"_skin.jpg");meta=legacy/"beasts.json"
    if not all(x.is_file() for x in (original,skin,meta)):raise ValueError("existing maker output incomplete")
    data=native.read_json(meta)[species];candidate=stage/(p["asset_id"]+"_original.glb")
    body_repair=embed_skin(original,skin,data,candidate)
    a=native.actual_glb(candidate)
    required={"idle","walk","run","die"}
    if not required.issubset(set(a["clips"])) or a["triangles"]>p["triangle_budget"] or a["joints"]!=p["joints"]:raise ValueError("existing beast model/rig/LOD proof mismatch")
    good=all(a["topology"][k]==0 for k in ("welded_boundary_edges","welded_nonmanifold_edges","degenerate_faces","invalid_or_missing_normals"))
    open_proven=intended_open_layout(species,sha(reference),a,body_repair,sha(skin))
    technical="HOLD_TARGET43_UNAVAILABLE"; motion=None; exe=shared.engine()
    if exe:
        (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated quadruped motion review"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
        motionlog=stage/"native43_motion.log"
        args=[str(exe),"--headless","--audio-driver","Dummy","--path",str(stage),"--script",str(GAME/"tools/beasts/quadruped_family_motion_probe.gd"),"--",str(candidate),str(p["joints"])]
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
        technical=("NATIVE43_MOTION_METRICS_PASS_DUMMY_RENDER_HOLD" if dummy_only else "NATIVE43_TECHNICAL_MOTION_PASS") if good_motion and (good or open_proven) else "HOLD_NATIVE_MOTION"
        motion={"artifact":motionlog.name,"sha256":sha(motionlog),"metrics":metric,"exit_code":run.returncode}
    proof={"schema":"sea-ledger-quadruped-family-producer-v1","species":species,"source_sha256":sha(reference),"rows":[{"lod":"mobile","candidate":candidate.name,"candidate_sha256":sha(candidate),"triangles":a["triangles"],"joints":a["joints"],"clips":a["clips"],"topology":a["topology"]}],
        "legacy_glb_sha256":sha(original),"source_skin_sha256":sha(skin),"source_metadata_sha256":sha(meta),"single_all_device_lod":True,"source_texture_embedded":True,
        "texture_scope":"Exact existing maker source side projection; hidden/front/rear appearance and fur-shell rendering inferred, not native shader equivalence.",
        "body_index_repair":body_repair,"technical_topology_pass":good,"intended_open_nonbody_proof":open_proven,"actual_extra_dependencies":actual_deps,"technical_status":technical,"native_motion_proof":motion,"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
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
        single_all_device_lod=True,source_texture_embedded=True,technical_motion_verified=passed,native_43_motion_proof={"status":technical,"engine_sha256":m["native_runner_sha256"]},retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)
if __name__=="__main__":
    a=argparse.ArgumentParser();a.add_argument("--produce",action="store_true",required=True);a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--species",choices=tuple(SUPPORTED),required=True);x=a.parse_args();produce(x.reference,x.output,x.species)
