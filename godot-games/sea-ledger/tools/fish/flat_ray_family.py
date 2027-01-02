#!/usr/bin/env python3
"""Data-pinned ray-family extension of the existing verified flat-ray core.
Separate module preserves original stingray producer/cache bytes. No activation.
"""
import argparse, hashlib, json, math
from pathlib import Path
def _load_producer_dependencies():
    # Planning/identity imports this module before bounded dependencies exist.
    global np, Image, binary_closing, binary_fill_holes, label, distance_transform_edt, core, GLB
    import numpy as np
    from PIL import Image
    from scipy.ndimage import binary_closing,binary_fill_holes,label,distance_transform_edt
    import flat_ray_generator as core
    from fish_gltf import GLB

def _stage_shared():
    try:
        from . import flat_ray_stage as shared
    except ImportError:
        import flat_ray_stage as shared
    return shared

def digest(p): return hashlib.sha256(p.read_bytes()).hexdigest()

def source_panels(rgb,profile):
    h,w=rgb.shape[:2]
    bg=np.median(np.vstack((rgb[:5].reshape(-1,3),rgb[-5:].reshape(-1,3),rgb[:,:5].reshape(-1,3),rgb[:,-5:].reshape(-1,3))),0)
    result={}
    for k,p in profile["panels"].items():
        x0,y0,x1,y1=p["crop"]
        if not 0<=x0<x1<=w or not 0<=y0<y1<=h:raise ValueError("bad panel crop")
        c=(np.max(np.abs(rgb[y0:y1,x0:x1].astype(float)-bg),2)>profile["mask_threshold"])
        lab,n=label(binary_fill_holes(binary_closing(c,iterations=1)))
        count=np.bincount(lab.ravel());count[0]=0
        if count.max()<1500:raise ValueError("panel missing")
        mm=lab==count.argmax();yy,xx=np.nonzero(mm)
        box=[int(xx.min()+x0),int(yy.min()+y0),int(xx.max()+x0),int(yy.max()+y0)]
        if box!=p["expected_bbox"]:raise ValueError("source panel drift "+k+str(box))
        mask=np.zeros((h,w),bool);mask[y0:y1,x0:x1]=mm
        result[k]=(mask,box,float(yy.mean()+y0),float(xx.mean()+x0))
    if set(result)!={"dorsal","side","ventral"} or profile["panels"]["ventral"]["rotation"]!="ccw90":raise ValueError("incompatible panel semantics")
    if any(np.any(result[a][0]&result[b][0]) for a,b in [("dorsal","side"),("dorsal","ventral"),("side","ventral")]):raise ValueError("overlapping parts")
    return result

def strip_tail_fins(side,profile):
    mask,box,*rest=side;body=mask.copy();fins=[]
    for fin in profile["tail_fin_ranges"]:
        x0,x1=fin["x"];ys=np.interp(np.arange(x0,x1+1),[x0,x1],fin["baseline_y"])
        top=[]
        for x,y in zip(range(x0,x1+1),ys):
            candidates=np.flatnonzero(mask[:,x])
            if len(candidates)==0:raise ValueError("fin source gap")
            top.append(float(candidates[0]))
            body[:int(round(y)),x]=False
        if max(ys-np.array(top))<10:raise ValueError("fin absent")
        fins.append((np.arange(x0,x1+1,dtype=float),np.array(top),ys))
    return (body,box,*rest),fins

def texture(rgb,top,ventral,out):
    dm,db,*_=top;vm,vb,*_=ventral
    # Rotate actual ventral panel to head-left, never treat it as frontal.
    vr=np.rot90(rgb);v=np.rot90(vm)
    yy,xx=np.nonzero(v);vx0,vy0,vx1,vy1=int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())
    nearest=distance_transform_edt(~dm,return_distances=False,return_indices=True)
    y,x=nearest;upper=rgb[y,x]
    fu=np.clip((x-db[0])/(db[2]-db[0]),0,1)
    dlo,dhi=core.columns(dm,db,x.astype(float).reshape(-1))
    frac=np.clip((y.reshape(-1)-dlo)/np.maximum(1,dhi-dlo),0,1)
    tx=np.rint(vx0+fu*(vx1-vx0)).astype(int)
    vlow,vhigh=core.columns(v,[vx0,vy0,vx1,vy1],tx.astype(float).reshape(-1))
    ty=np.rint(vlow+frac*(vhigh-vlow)).astype(int).reshape(tx.shape)
    vn=distance_transform_edt(~v,return_distances=False,return_indices=True)
    lower=vr[vn[0,ty,tx],vn[1,ty,tx]]
    p=out/"ray_family_atlas.png";Image.fromarray(np.concatenate([upper,lower],0),"RGB").resize((1024,2048),Image.Resampling.LANCZOS).save(p)
    f=out/"ray_family_side.png";Image.fromarray(rgb,"RGB").resize((1024,1024),Image.Resampling.LANCZOS).save(f)
    return p,f,[vx0,vy0,vx1,vy1]

def fin_mesh(fins,side_box,profile,wings,tail,lod):
    # Each observed sagittal fin is a closed cross-section strip with the root
    # inside the continuous tail. Articulates on the existing tail joints.
    result=[];sx0,sy0,sx1,sy1=side_box;length=sx1-sx0
    for i,(xs,top,base) in enumerate(fins):
        at=np.linspace(xs[0],xs[-1],18 if lod=="pc" else 10)
        low=np.interp(at,xs,base);high=np.interp(at,xs,np.minimum(top,base-.6))
        p=[];uv=[];jo=[];we=[];tris=[]
        for x,t,b in zip(at,high,low):
            f=(x-sx0)/length;z=.5-f
            # Root overlaps the torso centerline and positive upper fin grows
            # by measured side-image height. Fin thickness is inferred.
            ytop=(b-t)/length; ybase=0.001
            j,w=core.skin(float(f),"l",0.,profile,wings,tail)
            for xx,yy,sy in [(-.0015,ybase,b),(.0015,ybase,b),(.0015,ytop+.002,t),(-.0015,ytop+.002,t)]:
                p.append((xx,yy,z));uv.append((x/1253,sy/1253));jo.append(j);we.append(w)
        for x in range(len(at)-1):
            for k in range(4):
                a=x*4+k;b=x*4+(k+1)%4;c=(x+1)*4+k;d=(x+1)*4+(k+1)%4
                tris.extend([(a,c,b),(b,c,d)])
        k=(len(at)-1)*4;tris.extend([(0,1,2),(0,2,3),(k,k+2,k+1),(k,k+3,k+2)])
        p=np.asarray(p,np.float32);tri=np.asarray(tris,np.uint32)
        vol=np.einsum("ij,ij->i",p[tri[:,0]],np.cross(p[tri[:,1]],p[tri[:,2]])).sum()/6
        if vol<0:tri=tri[:,::-1].copy()
        cross=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
        n=np.zeros_like(p)
        for k in range(3):np.add.at(n,tri[:,k],cross)
        lengths=np.linalg.norm(n,axis=1)
        edges=np.sort(np.concatenate([tri[:,[0,1]],tri[:,[1,2]],tri[:,[2,0]]]),1)
        _,counts=np.unique(edges,axis=0,return_counts=True)
        if np.any(lengths<1e-11) or np.any(counts!=2) or np.any(np.linalg.norm(cross,axis=1)<1e-12):raise ValueError("fin topology refused")
        result.append((p,tri,n/lengths[:,None],np.asarray(uv),np.asarray(jo),np.asarray(we),{"name":"tail_fin_"+str(i+1),"triangles":len(tri),"boundary":0,"nonmanifold":0,"degenerate":0,"root_overlap":"INFERRED_OVERLAP_REQUIRES_VISUAL_CHECK"}))
    return result

def primitive(g,geom,mat):
    p,t,n,uv,jo,we,_=geom
    att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(we.astype("<f4"),"VEC4",5126,34962)}
    return {"attributes":att,"indices":g.acc(t.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat}

def produce(reference,out,species,lod,profiles):
    _load_producer_dependencies()
    data=json.loads(Path(profiles).read_text())
    if data["schema"]!="sea-ledger-flat-ray-family-profile-v1":raise ValueError("profile schema")
    profile=data["profiles"][species]
    if digest(reference)!=profile["source_sha256"] or reference.stat().st_size!=profile["source_size_bytes"]:raise ValueError("exact source mismatch")
    image=Image.open(reference)
    if image.mode!="RGB" or list(image.size)!=profile["source_pixels"]:raise ValueError("source dimensions")
    rgb=np.asarray(image);panels=source_panels(rgb,profile)
    top,side,ventral=(panels[k] for k in ("dorsal","side","ventral"))
    db=top[1];profile["disk_end"]=(profile["disk_end_x"]-db[0])/(db[2]-db[0])
    if not .45<profile["disk_end"]<.63:raise ValueError("core rig incompatible; separate reviewed family needed")
    body_side,fins=strip_tail_fins(side,profile)
    bones,wings,tail=core.make_bones(profile)
    geom=core.mesh(top,body_side,profile,wings,tail,lod)
    fin_geometry=fin_mesh(fins,side[1],profile,wings,tail,lod)
    out.mkdir(parents=True,exist_ok=False);atlas,side_tex,vb=texture(rgb,top,ventral,out)
    g=GLB("Sea Ledger data-pinned flat-ray family extension");j=g.j
    for tx,name in [(atlas,"dorsal and observed ventral creative projection"),(side_tex,"observed paired dorsal tail fins")]:
        j["materials"].append({"name":name,"pbrMetallicRoughness":{"baseColorTexture":{"index":g.tx(tx,"image/png")},"metallicFactor":0,"roughnessFactor":.48}})
    j["nodes"].append({"name":profile["asset_key"],"children":[1]})
    for name,pa,origin in bones:
        pos=np.asarray(origin)-(np.asarray(bones[pa][2]) if pa is not None else 0);j["nodes"].append({"name":name,"translation":pos.tolist()})
    for i,(_,pa,_) in enumerate(bones):
        if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
    ib=np.tile(np.eye(4),(len(bones),1,1));ib[:,3,:3]=-np.asarray([x[2] for x in bones])
    j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
    j["meshes"].append({"name":"continuous ray disk and tail with observed tail fins","primitives":[primitive(g,geom,0)]+[primitive(g,x,1) for x in fin_geometry]})
    j["nodes"].append({"name":"ray family mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
    core.motion(g,bones)
    model=out/(profile["asset_key"]+"_original.glb");g.save(model)
    rec={"schema":"sea-ledger-flat-ray-family-producer-v1","asset_key":profile["asset_key"],"species":species,"lod":lod,"source_sha256":digest(reference),"source_git_blob":profile["source_git_blob"],"profile_sha256":digest(Path(profiles)),"panel_bounds":{k:v[1] for k,v in panels.items()},"ventral_rotated_bbox":vb,"disk_end":profile["disk_end"],"core_geometry":geom[-1],"fin_geometry":[x[-1] for x in fin_geometry],"triangles":geom[-1]["triangles"]+sum(x[-1]["triangles"] for x in fin_geometry),"bones":len(bones),"clips":list(core.CLIPS),"model_sha256":digest(model),"model_bytes":model.stat().st_size,"texture_sha256":digest(atlas),"side_texture_sha256":digest(side_tex),"source_limitations":["MISSING_TRUE_FRONT","CREATIVE_VENTRAL_NOT_PHYSICAL_SCAN","FIN_THICKNESS_INFERRED","NATIVE_MESH_AND_VISUAL_PROOF_REQUIRED"],"source_semantics_verified":False,"visual_approval":False,"production_activation":False,"status":"REVIEW_HOLD"}
    (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec


def identity(job,jobpath,source_commit):
    """Existing batch's exact-source identity hook; does not mutate the queue."""
    shared=_stage_shared()
    native=shared.native;game=shared.GAME
    species=job.get("species")
    if job.get("kind")!="missing_knowledge" or job.get("requested_quality","game_candidate")!="game_candidate":raise ValueError("family candidate only")
    profile=native.read_json(game/"tools/fish/flat_ray_family_profiles.json")["profiles"][species]
    source=f"tools/fish/references/{species}_reference.png";receipt=f"tools/fish/references/{species}_reference_receipt.json"
    ref=native.validate_reference(job,jobpath);src=shared.committed(source,source_commit);rc=shared.committed(receipt,source_commit);d=native.read_json(game/receipt)
    if (ref!=(game/source).resolve() or src["blob"]!=profile["source_git_blob"] or src["sha256"]!=profile["source_sha256"] or rc["blob"]!=profile["source_receipt_blob"]
        or job.get("reference_proof")!="source_receipt_sha256:"+rc["sha256"] or job.get("reference_receipt_sha256")!=rc["sha256"]
        or d.get("schema")!="sea-ledger-original-source-art-v1" or d.get("platform")!="godot" or d.get("source_origin")!="generated_original"
        or d.get("target_asset_key")!=profile["asset_key"] or d.get("source_sha256")!=profile["source_sha256"] or d.get("source_git_blob")!=profile["source_git_blob"]
        or d.get("source_bytes")!=ref.stat().st_size or d.get("source_review")!=profile["source_review"] or d.get("project_original") is not True
        or d.get("visual_approval") is not False or d.get("production_activation") is not False):raise ValueError("family exact original/profile mismatch")
    if not any(n.get("id")==profile["asset_key"] and n.get("disc")=="zoology" for n in native.read_json(game/"data/knowledge.json")["nodes"]):raise ValueError("canonical knowledge absent")
    if not any(native.read_json(game/f).get("cards",{}).get(profile["asset_key"],{}).get("field")=="Zoology" for f in ("data/sea_cards.json","data/explore.json","data/story.json")):raise ValueError("canonical card absent")
    rel="godot-games/sea-ledger/assets/animals/"+profile["asset_key"]+"_original.glb"
    if shared.git("ls-tree",source_commit,"--",rel) or (shared.ROOT/rel).exists():raise ValueError("existing runtime model preserved")
    files=["tools/fish/"+p for p in ("flat_ray_family.py","flat_ray_family_profiles.json","flat_ray_stage.py","flat_ray_generator.py","fish_gltf.py","swim_motion.py","flat_ray_motion_probe.gd","native_motion_report.gd")]
    files+=["tools/vibe_native_job.py","data/knowledge.json","data/sea_cards.json","data/explore.json","data/story.json"]
    binds={p:shared.committed(p,source_commit) for p in files}
    return {"recipe_family":"flat_ray_family_observed_ventral","reference_sha256":src["sha256"],"source_receipt_sha256":rc["sha256"],"implementation":binds["tools/fish/flat_ray_family.py"]["sha256"],"recipe_sources":binds,"target_43_sha256":shared.TARGET_43_SHA if shared.engine() else None}

def stage_produce(ref,stage,species,profiles):
    shared=_stage_shared()
    stage.mkdir(exist_ok=False)
    (stage/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Isolated data-driven flat-ray candidate"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    exe=shared.engine();rows=[]
    for lod in ("pc","mobile"):
        r=produce(ref,stage/lod,species,lod,profiles)
        model=stage/lod/(r["asset_key"]+"_original.glb");proofs=[];status="HOLD_TARGET43_UNAVAILABLE"
        if exe:
            proofs=[shared.probe(exe,stage,"native_motion_report.gd",model,[str(r["bones"])]),shared.probe(exe,stage,"flat_ray_motion_probe.gd",model,[])]
            tail,wing=[p["metrics"] for p in proofs]
            good=(all(p["exit_code"]==0 for p in proofs) and tail.get("failures")==0 and len(tail.get("clips",[]))==13 and wing.get("failures")==0 and len(wing.get("clip_rows",[]))==13 and len(wing.get("transition_rows",[]))==2)
            status="NATIVE43_TECHNICAL_MOTION_PASS" if good else "HOLD_NATIVE_MOTION"
        rows.append({"lod":lod,"receipt":lod+"/receipt.json","receipt_sha256":digest(stage/lod/"receipt.json"),"technical_status":status,"native_motion_proofs":proofs})
    manifest={"schema":"sea-ledger-flat-ray-stage-v1","species":species,"source_sha256":digest(ref),"native_runner_sha256":shared.TARGET_43_SHA if exe else None,"rows":rows,
              "status":"REVIEW_HOLD","reason":"MISSING_TRUE_FRONT; CREATIVE_VENTRAL_NOT_PHYSICAL_SCAN; "+",".join(sorted(set(r["technical_status"] for r in rows))),
              "retry_same_identity":False,"visual_approval":False,"native_render_verified":False,"production_activation":False}
    (stage/"manifest.json").write_text(json.dumps(manifest,indent=2)+"\n")

def run(job,jobpath,out,report,key,timeout):
    import shutil
    shared=_stage_shared()
    native=shared.native;ref=native.validate_reference(job,jobpath);copy=out/"original_reference.png";shutil.copyfile(ref,copy)
    if digest(copy)!=key["reference_sha256"]:raise ValueError("family retained input changed")
    species=job["species"];stage=out/"ray_stage"
    code=native.call(Path(__file__),["--stage","--reference",copy,"--output",stage,"--species",species],out,timeout,report)
    if code:raise ValueError("family producer refused; changed recipe/input required")
    manifest=stage/"manifest.json";m=native.read_json(manifest)
    if m.get("schema")!="sea-ledger-flat-ray-stage-v1" or m.get("species")!=species or m.get("source_sha256")!=key["reference_sha256"] or m.get("native_runner_sha256")!=key["target_43_sha256"] or sorted(r["lod"] for r in m["rows"])!=["mobile","pc"]:raise ValueError("family stage identity mismatch")
    outputs=[]
    for row in m["rows"]:
        lod=row["lod"];p=native.within(stage,row["receipt"]);r=native.read_json(p);candidate=native.within(p.parent,r["asset_key"]+"_original.glb");a=native.actual_glb(candidate);geom=r["core_geometry"]
        if (digest(p)!=row["receipt_sha256"] or r["source_sha256"]!=key["reference_sha256"] or a["sha256"]!=r["model_sha256"] or a["triangles"]!=r["triangles"] or a["joints"]!=r["bones"] or set(a["clips"])!=set(r["clips"])
            or any(geom[k] for k in ("welded_boundary_edges","degenerate_faces","nonmanifold_edges","uv_seam_skin_mismatches"))
            or any(x[k] for x in r["fin_geometry"] for k in ("boundary","nonmanifold","degenerate")) or any(r.get(k) is not False for k in ("visual_approval","production_activation","source_semantics_verified"))):raise ValueError("family geometry/rig identity mismatch")
        outputs.append({**a,"lod":lod,"candidate":candidate.relative_to(out).as_posix(),"technical_status":row["technical_status"]})
        for name,sha in [("receipt.json",row["receipt_sha256"]),("ray_family_atlas.png",r["texture_sha256"]),("ray_family_side.png",r["side_texture_sha256"])]:
            f=native.within(p.parent,name)
            if digest(f)!=sha:raise ValueError("family artifact changed")
            outputs.append({"candidate":f.relative_to(out).as_posix(),"sha256":sha,"artifact_kind":"proof"})
        for proof in row["native_motion_proofs"]:
            log=native.within(stage,proof["artifact"])
            if digest(log)!=proof["sha256"]:raise ValueError("family native evidence changed")
            outputs.append({"candidate":log.relative_to(out).as_posix(),"sha256":digest(log),"artifact_kind":"native_motion_proof"})
    report.update(status="REVIEW_HOLD",reason=m["reason"],recipe_family=key["recipe_family"],reference_sha256=key["reference_sha256"],implementation_sha256=key["implementation"],original_reference_copy=copy.relative_to(out).as_posix(),
                  stage_manifest=manifest.relative_to(out).as_posix(),stage_manifest_sha256=digest(manifest),outputs=outputs,
                  technical_motion_verified=all(r["technical_status"]=="NATIVE43_TECHNICAL_MOTION_PASS" for r in m["rows"]),retry_same_identity=False,native_render_verified=False,visual_approval=False,production_activation=False)

if __name__=="__main__":
    ap=argparse.ArgumentParser(description=__doc__);ap.add_argument("--reference",type=Path,required=True);ap.add_argument("--output",type=Path,required=True);ap.add_argument("--profiles",type=Path,default=Path(__file__).with_name("flat_ray_family_profiles.json"));ap.add_argument("--species",required=True);ap.add_argument("--lod",choices=("pc","mobile"));ap.add_argument("--stage",action="store_true");a=ap.parse_args()
    if a.stage:stage_produce(a.reference,a.output,a.species,a.profiles)
    elif a.lod:print(json.dumps(produce(a.reference,a.output,a.species,a.lod,a.profiles)))
    else:ap.error("--lod or --stage required")

