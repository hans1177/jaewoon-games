#!/usr/bin/env python3
"""Exact female merchant first candidate, review-only. Reuses existing Vibe
geometry fitting, compact POSITION reconstruction and durable category lane.
The old male merchant/voyager restore queue is deliberately untouched."""
import argparse,base64,hashlib,json,os,re,shutil,struct,subprocess,tempfile
from pathlib import Path
import numpy as np
from scipy.spatial import cKDTree
from PIL import Image
import vibe_native_job as native
import vibe_native_source_lane as lane

GAME=Path(__file__).resolve().parents[1]
PEOPLE=GAME/"tools/people"
import sys
sys.path.insert(0,str(PEOPLE))
from garment_fit import read_model,skin,comp
from garment_layer_fit import patch_position
from merchant_baker_exact_surface import closest_surface

ROLE="f_merchant"
SCHEMA="sea-ledger-vibe-female-merchant-candidate-v1"
BODY="assets/people/human_f.glb"
BODY_SHA="ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3"
REF="tools/people/ref/active_garment_bake/female_merchant_reference.png"
REF_SHA="2b70afe043608ba066c5da51401c33c94a81e041f6507092f70aca4267706be2"
PROFILE=REF.replace(".png",".receipt.json")
PROBE="tools/people/female_merchant_pose_probe.gd"
ME="tools/vibe_female_merchant_stage.py"
SOURCES={"assets/people/tex/bake_coat_f_dif.jpg":"809bd1b32ad44d711f6279782fbd70f4645a6f61",
         "assets/people/tex/bake_coat_skirt_f_dif.jpg":"eb1406790a5162080f8754b6004f90cb23e4aea9"}
HELPERS=("tools/people/garment_fit.py","tools/people/garment_layer_fit.py",
         "tools/people/merchant_baker.py","tools/people/merchant_baker_exact_surface.py")
ENGINE_SHA="6e100966e49c69a2d4c163673f606eec1bafe54b4c6170eec5a6a2ee50756ddd"
CAP=.012 # existing bounded local fit, no global scale
LOW=.002; HIGH=.020

def require(cond,reason):
    if not cond:raise ValueError(reason)
def digest(p):return native.digest(p)
def enc(value):return (json.dumps(value,sort_keys=True,separators=(",",":"),ensure_ascii=False)+"\n").encode()
def blob(p):
    b=p.read_bytes();return hashlib.sha1(f"blob {len(b)}\0".encode()+b).hexdigest()
def identity(commit):
    from vibe_outfit_stage import _committed_sources
    paths=(BODY,REF,PROFILE,PROBE,ME,*HELPERS,*SOURCES)
    files=_committed_sources(commit,paths,paths)
    require(files[BODY]==BODY_SHA and files[REF]==REF_SHA,"female body or concept changed")
    require(all(blob(GAME/p)==h for p,h in SOURCES.items()),"exact female original textile changed")
    p=json.loads((GAME/PROFILE).read_text())
    require(p["scope"]["outfit"]=="merchant" and p["scope"]["sex"]=="f" and p["source"]["sha256"]==REF_SHA and p["exact_body"]["sha256"]==BODY_SHA,"female merchant source identity changed")
    return {"role":ROLE,"kind":"female_merchant_source_candidate","source_files":files,"recipe_scope_sha256":hashlib.sha256(enc(files)).hexdigest()}
def marker(i):return "vibe-native-role-"+i["recipe_scope_sha256"]+".json"

def prior(i,assets,repo):
    item=assets.get(marker(i))
    if not item:return None
    raw=lane.gh("api","--header","Accept: application/octet-stream","repos/"+repo+"/releases/assets/"+str(item["id"]))
    require(len(raw)==item["size"] and "sha256:"+hashlib.sha256(raw).hexdigest()==item["digest"],"female merchant terminal changed")
    r=json.loads(raw)
    require(r.get("schema")==SCHEMA and r.get("identity")==i and r.get("status") in ("REVIEW_HOLD","HOLD") and r.get("visual_approval") is False and r.get("production_activation") is False and r.get("stage_only") is True,"female merchant terminal scope changed")
    require(lane.manifest_valid(r) and all(lane.matches_remote(assets.get(f["name"],{}),f) for f in r["artifacts"]),"female merchant retained artifact changed")
    return {"role":ROLE,"status":"SKIP_PERSISTED_EXACT_FEMALE_MERCHANT_"+r["status"],"terminal":marker(i),"native_pose_verified":r.get("native_pose_verified",False)}

def env():return {k:v for k,v in os.environ.items() if k not in ("GH_TOKEN","GITHUB_TOKEN")}
def native_poses(engine,source,folder):
    folder.mkdir();shutil.copyfile(source,folder/"human_f.glb");shutil.copyfile(GAME/PROBE,folder/"probe.gd")
    (folder/"project.godot").write_text('config_version=5\n[application]\nconfig/name="Female merchant native source proof"\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n')
    report=folder/"poses.json"
    for cmd in ([str(engine),"--headless","--editor","--path",str(folder),"--import"],
                [str(engine),"--headless","--path",str(folder),"--script","probe.gd","--",str(report)]):
        subprocess.run(cmd,env=env(),stdout=subprocess.PIPE,stderr=subprocess.STDOUT,check=True,timeout=100)
    data=json.loads(report.read_text())
    expect={(k,c,t) for k in ("normal","heavy","thin") for c in ("idle","walk","run") for t in (.12,.35,.60,.85)}
    require(data["bones"]==69 and len(data["poses"])==36 and {(p["kind"],p["clip"],p["phase"]) for p in data["poses"]}==expect,"native pose roster changed")
    require(all(p["sex"]=="f" and np.asarray(p["matrices"]).shape==(69,4,3) and np.isfinite(p["matrices"]).all() for p in data["poses"]),"invalid native matrices")
    binds=data["meshes"]["coat_skirt"]["binds"]
    require(data["meshes"]["hose"]["binds"]==binds,"incompatible exact garment skin binding")
    return data,report

def covered_hose_faces(vertices,faces):
    """Source-specific support proof for collapsed hose faces, not a general
    tolerance relaxation. The exact global oriented triangle solver remains
    unchanged. Only a face with exactly zero computed area and an entire
    point/segment hull lying on an original valid face edge may be omitted.
    Tiny nonzero slivers, uncovered points/segments and missing normals HOLD.
    Original mesh, face order, weights and topology are never rewritten.
    """
    vertices=np.asarray(vertices,dtype=np.float64)
    faces=np.asarray(faces)
    require(vertices.ndim==2 and vertices.shape[1]==3 and faces.ndim==2 and faces.shape[1]==3 and len(faces)>0
            and np.issubdtype(faces.dtype,np.integer) and faces.min()>=0 and faces.max()<len(vertices)
            and np.isfinite(vertices).all(),"unsupported exact hose triangle layout")
    tri=vertices[faces]
    cross=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0])
    area2=np.linalg.norm(cross,axis=1)
    bad=area2<=1e-12
    if not bad.any():
        return faces,{"covered_points":0,"covered_segments":0,"valid_faces":int(len(faces))}
    require(np.all(cross[bad]==0.0),"tiny nonzero hose target sliver; exact support cannot be discarded")
    from fractions import Fraction
    def rational(v):return tuple(Fraction(float(x)) for x in v)
    def sub(a,b):return tuple(x-y for x,y in zip(a,b))
    def cross_exact(a,b):return (a[1]*b[2]-a[2]*b[1],a[2]*b[0]-a[0]*b[2],a[0]*b[1]-a[1]*b[0])
    def dot(a,b):return sum(x*y for x,y in zip(a,b))
    def rational_edge_covers(t,edge):
        a,b=map(rational,edge);d=sub(b,a);l=dot(d,d)
        if l<=0:return False
        for v in t:
            q=sub(rational(v),a)
            if any(cross_exact(q,d)) or not 0<=dot(q,d)<=l:return False
        return True
    require((~bad).any(),"hose contains no valid oriented target faces")
    valid=tri[~bad]
    # Every valid original edge remains part of that oriented triangle surface.
    edges=valid[:,[[0,1],[1,2],[2,0]],:].reshape(-1,2,3)
    start=edges[:,0];direction=edges[:,1]-start
    length2=np.einsum("ij,ij->i",direction,direction)
    require(np.all(length2>0),"valid hose face has collapsed edge")
    valid_points={tuple(x) for x in valid.reshape(-1,3)}
    points=segments=0
    for t in tri[bad]:
        if np.array_equal(t[0],t[1]) and np.array_equal(t[1],t[2]):
            require(tuple(t[0]) in valid_points,"uncovered collapsed hose point; exact support cannot be discarded")
            points+=1
            continue
        # Exact rational arithmetic on binary source coordinates prevents a
        # floating cross-product cancellation from erasing a nonzero sliver.
        a,b,c=map(rational,t)
        require(not any(cross_exact(sub(b,a),sub(c,a))),"nonzero exact hose sliver; exact support cannot be discarded")
        # All three points must be exactly collinear on the SAME original
        # valid edge and inside the closed edge interval. This proves coverage
        # of the complete convex hull, not only its endpoint proximity.
        rel=t[None,:,:]-start[:,None,:]
        collinear=np.all(np.cross(rel,direction[:,None,:])==0.0,axis=(1,2))
        along=np.einsum("eki,ei->ek",rel,direction)
        in_edge=np.all((along>=0.0)&(along<=length2[:,None]),axis=1)
        require(any(rational_edge_covers(t,edges[k]) for k in np.flatnonzero(collinear&in_edge)),"uncovered collapsed hose segment; exact support cannot be discarded")
        segments+=1
    return faces[~bad],{"covered_points":points,"covered_segments":segments,"valid_faces":int((~bad).sum())}

def fit_positions(body,native_data,folder):
    poses=native_data["poses"]
    get=read_model(body);outer=get("coat_skirt");under=get("hose")
    require(all(set(m["targets"])==set(native_data["meshes"][m["name"]]["morphs"]) for m in (outer,under)),"source/native morph roster mismatch")
    v=outer["v"];y=v[:,1]; span=float(np.ptp(y));require(span>0,"invalid original coat skirt")
    # Only the upper quarter near the sewn waist, derived from exact source
    # bounds. The hem and skirt opening are untouched, retaining walking drape.
    ids=np.flatnonzero(y>=float(y.max())-.25*span)
    require(32<=len(ids)<len(v),"unsupported exact waistband geometry")
    _,inv,_=comp(outer)
    groups=np.unique(inv[ids]);whole=np.bincount(inv);selected=np.bincount(inv[ids],minlength=len(whole))
    ids=ids[selected[inv[ids]]==whole[inv[ids]]]
    require(len(ids)>=32,"no complete welded waist region")
    rows=[];support=[]
    for p in poses:
        op,J=skin(outer,p);up,B=skin(under,p)
        n=np.einsum("vij,vj->vi",B,under["n"])
        try:supported,topology=covered_hose_faces(up,under["f"])
        except ValueError as exc:raise ValueError(f"{p['kind']}/{p['clip']}/{p['phase']}: {exc}") from exc
        d,g,_=closest_surface(op[ids],up,supported,n)
        support.append({"body":p["kind"],"clip":p["clip"],"phase":p["phase"],**topology})
        rows.append((d,np.einsum("vij,vi->vj",J[ids],g),op[ids],J[ids],up,n,supported))
    D=np.stack([r[0] for r in rows]);G=np.stack([r[1] for r in rows])
    require(np.isfinite(D).all() and np.isfinite(G).all(),"invalid actual posed fit")
    neighbors=cKDTree(v[ids]).query(v[ids],k=min(8,len(ids)))[1]
    delta=np.zeros((len(ids),3))
    for _ in range(16):
        now=D+np.einsum("pvi,vi->pv",G,delta)
        err=np.maximum(LOW-now,0)-np.maximum(now-HIGH,0)
        ix=np.argmax(abs(err),axis=0);g=G[ix,np.arange(len(ids))]
        delta+=.5*err[ix,np.arange(len(ids)),None]*g/np.maximum(np.sum(g*g,axis=1,keepdims=True),.2)
        delta=.76*delta+.24*delta[neighbors].mean(1)
        mag=np.linalg.norm(delta,axis=1,keepdims=True)
        delta*=np.minimum(1,CAP/np.maximum(mag,1e-9))
    for group in np.unique(inv[ids]):
        mask=inv[ids]==group;delta[mask]=delta[mask].mean(0)
    def exact_dist(changes):
        return np.stack([closest_surface(points+np.einsum("vij,vj->vi",J,changes),up,supported,n)[0] for _,_,points,J,up,n,supported in rows])
    A=exact_dist(delta)
    bad=np.any(((A<-.002)&(D>=-.002))|((A>HIGH)&(D<=HIGH)),axis=0)
    delta[np.isin(inv[ids],inv[ids[bad]])]=0
    proposed=v.copy();proposed[ids]=(v[ids]+delta).astype(np.float32)
    actual=proposed[ids].astype(float)-v[ids].astype(float);A=exact_dist(actual)
    old_excess=float(np.maximum(D-HIGH,0).sum());new_excess=float(np.maximum(A-HIGH,0).sum())
    new_neg=int(((A<-.002)&(D>=-.002)).sum());new_high=int(((A>HIGH)&(D<=HIGH)).sum())
    require(new_neg==0 and new_high==0 and (A<-.002).sum()<=(D<-.002).sum() and new_excess<old_excess-1e-6 and np.linalg.norm(actual,axis=1).max()<=CAP+1e-6,"no safe actual waistband clearance improvement")
    path=folder/"human_f_candidate.glb";info=patch_position(body,path,"coat_skirt",proposed)
    # Verify compact reconstruction identity and preserve all non-position bytes.
    raw=body.read_bytes();new=path.read_bytes();j=struct.unpack_from("<I",raw,12)[0];k=struct.unpack_from("<I",new,12)[0]
    b0=raw[j+28:];b1=new[k+28:];off=info["byte_offset_bin"];size=info["position_bytes"]
    require(len(b0)==len(b1) and b0[:off]==b1[:off] and b0[off+size:]==b1[off+size:],"non-position bytes changed")
    patch={"schema":"sea-ledger-female-merchant-position-patch-v1","source_sha256":BODY_SHA,"candidate_sha256":digest(path),"mesh":"coat_skirt","position_accessor":info["position_accessor"],"byte_offset_bin":off,"position_bytes":size,"before_sha256":hashlib.sha256(b0[off:off+size]).hexdigest(),"after_position_base64":base64.b64encode(b1[off:off+size]).decode(),"min":proposed.min(0).tolist(),"max":proposed.max(0).tolist(),"all_other_bin_bytes_preserved":True}
    patch_path=folder/"female_merchant_position_patch.json";patch_path.write_bytes(enc(patch))
    metrics={"pose_count":len(poses),"vertices":len(ids),"changed_vertices":int((np.linalg.norm(actual,axis=1)>1e-6).sum()),"samples":int(D.size),"old_excess_sum_m":old_excess,"new_excess_sum_m":new_excess,"old_negative2mm":int((D<-.002).sum()),"new_negative2mm":int((A<-.002).sum()),"new_negative_samples":new_neg,"new_excess_samples":new_high,"max_offset_m":float(np.linalg.norm(actual,axis=1).max()),"only_upper_waistband":True,"hem_unchanged":True,"exact_target_support_preserved":True,"covered_zero_area_points":sum(x["covered_points"] for x in support),"covered_zero_area_segments":sum(x["covered_segments"] for x in support),"target_support_by_pose":support}
    return path,patch_path,metrics

def material_maps(folder):
    image=Image.open(GAME/REF)
    require(image.mode=="RGB" and image.size==(1536,1024),"concept image dimensions changed")
    rgb=np.asarray(image)
    # Front chest and back coat are independently observed fabric areas.
    front=rgb[255:300,425:450,:].reshape(-1,3);back=rgb[230:285,1050:1090,:].reshape(-1,3)
    palette=np.median(np.concatenate((front,back),axis=0),axis=0)
    collar=np.median(rgb[145:160,1030:1085,:].reshape(-1,3),axis=0)
    require(palette[0]>palette[1]+10 and palette[0]>palette[2]+10,"unrecognized burgundy coat reference")
    maps=[]
    for src in SOURCES:
        img=Image.open(GAME/src).convert("RGB");a=np.asarray(img,dtype=float)
        lum=a@np.array([.2126,.7152,.0722]);base=max(1,float(np.median(lum)))
        color=np.clip(palette[None,None,:]*np.clip(lum/base,.4,1.7)[:,:,None],0,255).astype(np.uint8)
        out=folder/Path(src).name.replace("bake_","female_merchant_review_");Image.fromarray(color).save(out,quality=92,subsampling=0);maps.append(out)
    return maps,{"coat_median_rgb":palette.tolist(),"navy_collar_sample_rgb":collar.tolist(),"relative_source_texture_shading_reused":True,"normal_roughness_original_unchanged":True,"trim_geometry_and_material_route_not_changed":True}

def retain(out,repo,commit):
    i=identity(commit);assets=lane.release_inventory(repo)
    existing=prior(i,assets,repo)
    if existing:return existing
    engine=Path(os.environ.get("VIBE_GODOT43_BIN","/unavailable"))
    if not engine.is_file() or digest(engine)!=ENGINE_SHA:return {"role":ROLE,"status":"HOLD_NATIVE_ENGINE_UNAVAILABLE"}
    folder=out/"female_merchant_source_candidate";folder.mkdir();proof=folder/"publish";proof.mkdir()
    job=folder/"female_merchant_stage_receipt.json"
    r={"schema":SCHEMA,"identity":i,"source_commit":commit,"status":"HOLD","stage_only":True,"visual_approval":False,"production_activation":False,"native_pose_verified":False}
    files=[];metrics={}
    # All geometry work in an isolated disposable folder, never mutate checkout.
    try:
        with tempfile.TemporaryDirectory(prefix="female-merchant-fit-",dir=folder) as tmp:
            t=Path(tmp);original,original_pose=native_poses(engine,GAME/BODY,t/"original")
            candidate,patch,metrics=fit_positions(GAME/BODY,original,t)
            revised,revised_pose=native_poses(engine,candidate,t/"candidate")
            require(original==revised,"candidate native binds, morphs or clip poses changed")
            maps,palette=material_maps(t)
            r.update(status="REVIEW_HOLD",native_pose_verified=True,fit=metrics,material=palette,
                     original_pose_sha256=digest(original_pose),candidate_pose_sha256=digest(revised_pose),candidate_body_sha256=digest(candidate),
                     scope="Actual upper-waistband/under-hose fit and source-derived coat textures only, not full visual or runtime approval.")
            for p,kind in [(patch,"position_patch"),(original_pose,"native_pose_proof"),*((p,"source_color_map") for p in maps)]:
                files.append(lane.collect_blob(proof,p,digest(p),kind,p.name))
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError,StopIteration,IndexError) as exc:
        # Preserve exact measured HOLD, never retry identical geometry or fake native success.
        # Engine/transport errors are not published as semantic source HOLD.
        if isinstance(exc,(OSError,subprocess.SubprocessError)):
            return {"role":ROLE,"status":"HOLD_NATIVE_EXECUTION_UNAVAILABLE","reason":str(exc)[:180]}
        files=[];r.update(status="HOLD",native_pose_verified=False,reason=str(exc)[:180])
    job.write_bytes(enc(r));job_sha=digest(job)
    files.append(lane.collect_blob(proof,job,job_sha,"job_receipt",job.name))
    terminal={**r,"artifacts":files,"candidate_sha256s":[x["sha256"] for x in files if x["kind"]!="job_receipt"],"job_receipt_sha256":job_sha}
    require(lane.manifest_valid(terminal),"female merchant receipt cap or manifest invalid")
    new=[]
    for f in files:
        if f["name"] in assets:require(lane.matches_remote(assets[f["name"]],f),"immutable female merchant artifact conflict")
        else:new.append(proof/f["name"])
    if new:lane.gh("release","upload",lane.TAG,*map(str,new),"--repo",repo)
    assets=lane.release_inventory(repo);require(all(lane.matches_remote(assets.get(x["name"],{}),x) for x in files),"female merchant artifacts not retained")
    p=proof/marker(i);lane.dump(p,terminal);require(p.name not in assets,"unexpected female merchant marker collision")
    lane.gh("release","upload",lane.TAG,str(p),"--repo",repo)
    require(prior(i,lane.release_inventory(repo),repo) is not None,"female merchant terminal not retained")
    return {"role":ROLE,"status":"FEMALE_MERCHANT_"+r["status"]+"_PERSISTED","terminal":p.name,"native_pose_verified":r["native_pose_verified"],"fit":r.get("fit"),"reason":r.get("reason")}

if __name__=="__main__":
    p=argparse.ArgumentParser();p.add_argument("--needs-native",action="store_true",required=True);p.add_argument("--repo",required=True);a=p.parse_args()
    # A persisted exact terminal needs no engine or rebake.
    try:
        i=identity(lane.git("rev-parse","HEAD"));present=prior(i,lane.release_inventory(a.repo),a.repo)
    except (ValueError,KeyError,TypeError,OSError,subprocess.SubprocessError):sys.exit(2)
    sys.exit(1 if present else 0)
