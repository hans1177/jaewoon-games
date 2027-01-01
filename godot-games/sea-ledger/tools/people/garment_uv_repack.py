#!/usr/bin/env python3
"""Exact garment UV-only repair, candidate-local. No body replacement.

Repack existing index-disconnected charts with positive uniform scale per chart
and translation only. Transfer the verified fabric maps by inverse UV
mapping. No topology/skin/morph/animation changes, commercial approval, or
runtime material adoption. Existing procedural wear uses UV: its appearance can
change and must remain HOLD. No xatlas seam split or new generic maker.
"""
import argparse, base64, hashlib, json, math, struct
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates
from scipy.sparse import csr_matrix
from scipy.sparse.csgraph import connected_components
from PIL import Image

BODY="072e0568d275b5a418134dad2644c7778e2803e86d2daa590b1bc1f1e6f33661"
ROUTE="39415e03b451027614459e929738d8613a67de7df67e49f03a316abb4c320db8"
REF="39eccf9c2bc2ba645f4fb9f855fff199cb81fab7bf3d68be6b3da2ce82f5e8d3"
RECEIPT="82f78be9cb43cefaec91ed43042be0df5f039a03b7b63f2bf0f3ec8129871ab1"
MAPS={"dif":"3a98db98ffbd83c915bc9f5a7938c18991982e8e23226c6fb1476071df93416e",
"nor":"d25aacda6b8f692b013a5d85fa381bbbe1c7fb5e29633722dff1545eee819b6c",
"rou":"4fa0a165648922c280c0f7b5d3f913d78eacd1f410d796be4fdd02738c71d027"}
N=512
PAD=6
SCALE=.8
PIECE="apron_long"
PROFILES={
    "m_cooper":{"body":BODY,"route":ROUTE,"ref":REF,"receipt":RECEIPT,"maps":MAPS,"sex":"m","piece":PIECE,"material":"leather","scale":SCALE},
    "f_fishwife":{"body":"ed31c3eed56d67137a81ccaf33b565daf9f7e933cb2cf0dffbe1e35cdccabcc3","route":ROUTE,
        "ref":"ea4e4cebeab3a08a01285efd80f1d8c48a6a7f6adbe98b85f763af5034d2d8b5",
        "receipt":"545e96f678d0b6cc1f46e99b39fa49a2672947ecfd9d438b0a5e8291932810c1",
        "maps":{"dif":"bb2058c56b468df15c83c0d3fb6526c4e6cb60749ba107acbe1812cd282901a7",
                "nor":"f53155d6bc387cf26301a8d5e5fbefca1e8a52b940a4b4fd5f730a8c83809373",
                "rou":"2399bc169e0262f353a25582554958d74caf0b052ee9bb2b26921da13b2da59d"},
        "sex":"f","piece":"apron","material":"linen","scale":2.0}
}
# Shared role profiles supply exact body, source and material digests.
# Repack only these reviewed mesh routes and only on measured overlap.
if __package__:
    from . import role_fabric_profile as fabric
else:
    import role_fabric_profile as fabric
REPAIR_SCALE={"f_wife":2.0,"f_caftan":1.0,"m_caftan":1.0,"m_hunter":1.0,"m_merchant":1.6,
              "m_pirate":1.0,"m_sailor":1.0,"m_voyager":1.0}
for name,scale in REPAIR_SCALE.items():
    row=fabric.ROLE_PROFILES[name]
    part,material=row["focus"].split(":")
    PROFILES[name]={"body":row["body_sha"],"route":row["route_sha"],"ref":row["role_sha"],
        "receipt":row["receipt_sha"],"maps":fabric.MATERIAL_SHA[material],
        "sex":row["sex"],"piece":part,"material":material,"scale":scale}
PATCH_SCHEMA="sea-ledger-compact-uv-patch-v1"

def sha(b):return hashlib.sha256(b).hexdigest()
def blob(b):return hashlib.sha1(b"blob "+str(len(b)).encode()+b"\0"+b).hexdigest()

def raster(pos,uv,tr):
    """Exact existing baker spatial conflict criterion (>3mm at same texel)."""
    xyz=np.zeros((N,N,3),np.float32);valid=np.zeros((N,N),bool);bad=np.zeros_like(valid)
    for face in tr:
        a=uv[face]*N;b0=a[0];v0=a[1]-b0;v1=a[2]-b0
        den=v0[0]*v1[1]-v0[1]*v1[0]
        if abs(den)<1e-10:continue
        lo=np.maximum(0,np.floor(a.min(0)).astype(int));hi=np.minimum(N-1,np.ceil(a.max(0)).astype(int))
        if np.any(hi<lo):continue
        yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
        q=np.column_stack((xx.ravel()+.5,yy.ravel()+.5))
        du=((q[:,0]-b0[0])*v1[1]-(q[:,1]-b0[1])*v1[0])/den
        dv=(v0[0]*(q[:,1]-b0[1])-v0[1]*(q[:,0]-b0[0]))/den
        good=(du>=-1e-5)&(dv>=-1e-5)&(du+dv<=1.00001)
        if not good.any():continue
        w=np.c_[1-du[good]-dv[good],du[good],dv[good]]
        x=xx.ravel()[good];y=yy.ravel()[good];p=w@pos[face]
        bad[y,x]|=valid[y,x]&(np.linalg.norm(xyz[y,x]-p,axis=1)>.003)
        xyz[y,x]=p;valid[y,x]=True
    return {"occupied":int(valid.sum()),"conflict":int(bad.sum())}

def norm_uv(uv):
    lo=uv.min(0);span=np.ptp(uv,axis=0)
    if np.any(span<=1e-8):raise ValueError("degenerate original chart")
    return (uv-lo+span*.025)/(span*1.05)

def layout(charts,density):
    """Deterministic unrotated bottom-left packing; chart area weighted."""
    dimensions={}
    for c in charts:
        span=c["span"];s=min(density*math.sqrt(c["area"]/float(np.prod(span))),(N-2*PAD-1)/max(span))
        if min(span*s)<5:return None
        size=np.ceil(span*s).astype(int)+2*PAD+1
        dimensions[c["id"]]=(size,s)
    packed={}
    for c in sorted(charts,key=lambda c:(-int(np.prod(dimensions[c["id"]][0])),c["id"])):
        i=c["id"];(w,h),s=dimensions[i]
        points={(0,0)}
        xs={0}|{a+W for a,b,W,H,S in packed.values()};ys={0}|{b+H for a,b,W,H,S in packed.values()}
        points|={(x,y) for x in xs for y in ys}
        for x,y in sorted(points,key=lambda p:(p[1],p[0])):
            if x+w>N or y+h>N:continue
            if any(x<a+W and x+w>a and y<b+H and y+h>b for a,b,W,H,S in packed.values()):continue
            packed[i]=(int(x),int(y),int(w),int(h),float(s));break
        else:return None
    return packed

def uv_range(raw,piece):
    """Exact independent contiguous UV accessor; no other view or JSON changes."""
    if raw[:4]!=b"glTF" or struct.unpack_from("<I",raw,8)[0]!=len(raw):
        raise ValueError("unexpected GLB")
    length=struct.unpack_from("<I",raw,12)[0]
    doc=json.loads(raw[20:20+length])
    node=next(n for n in doc["nodes"] if n.get("name")==piece)
    prims=doc["meshes"][node["mesh"]]["primitives"]
    if len(prims)!=1:raise ValueError("unexpected garment primitive count")
    ai=prims[0]["attributes"]["TEXCOORD_0"]
    a=doc["accessors"][ai];v=doc["bufferViews"][a["bufferView"]]
    if ("min" in a or "max" in a or a.get("byteOffset",0)!=0 or a["componentType"]!=5126
        or a["type"]!="VEC2" or "sparse" in a or "byteStride" in v or v.get("buffer",0)!=0
        or v["byteLength"]!=a["count"]*8 or sum(x.get("bufferView")==a["bufferView"] for x in doc["accessors"])!=1
        or sum(x.get("mesh")==node["mesh"] for x in doc["nodes"])!=1):
        raise ValueError("UV view not independently replaceable")
    start=28+length+v.get("byteOffset",0);end=start+v["byteLength"]
    if start<28+length or end>len(raw) or end-start>65536:
        raise ValueError("UV view out of bounded range")
    return start,end

def patch_document(raw,candidate,role,start,end):
    profile=PROFILES[role]
    patch=candidate[start:end]
    if sha(raw)!=profile["body"] or (start,end)!=uv_range(raw,profile["piece"]):
        raise ValueError("patch original identity mismatch")
    if len(candidate)!=len(raw) or candidate[:start]!=raw[:start] or candidate[end:]!=raw[end:]:
        raise ValueError("non-UV bytes changed")
    return {"schema":PATCH_SCHEMA,"role":role,"piece":profile["piece"],"original_sha256":sha(raw),
        "candidate_sha256":sha(candidate),"uv_byte_range":[start,end],"uv_original_sha256":sha(raw[start:end]),
        "uv_patch_sha256":sha(patch),"uv_patch_bytes":len(patch),"uv_patch_base64":base64.b64encode(patch).decode("ascii"),
        "production_activation":False,"visual_approval":False}

def reconstruct(raw,doc):
    """Reconstruct only the independently bound UV bytes of exact original GLB."""
    profile=PROFILES[doc["role"]];start,end=uv_range(raw,profile["piece"])
    if (doc.get("schema")!=PATCH_SCHEMA or doc.get("piece")!=profile["piece"] or doc.get("original_sha256")!=sha(raw)
        or sha(raw)!=profile["body"] or doc.get("uv_byte_range")!=[start,end] or doc.get("uv_original_sha256")!=sha(raw[start:end])
        or doc.get("uv_patch_bytes")!=end-start or any(doc.get(k) is not False for k in ("production_activation","visual_approval"))):
        raise ValueError("compact UV original identity mismatch")
    encoded=doc["uv_patch_base64"]
    if len(encoded)!=4*((end-start+2)//3):raise ValueError("compact UV payload length mismatch")
    patch=base64.b64decode(encoded,validate=True)
    if len(patch)!=end-start or sha(patch)!=doc.get("uv_patch_sha256"):
        raise ValueError("compact UV payload digest mismatch")
    uv=np.frombuffer(patch,"<f4")
    if not np.isfinite(uv).all() or np.any(uv<0) or np.any(uv>1):
        raise ValueError("compact UV patch outside atlas")
    candidate=raw[:start]+patch+raw[end:]
    if sha(candidate)!=doc.get("candidate_sha256"):
        raise ValueError("compact reconstructed candidate digest mismatch")
    return candidate

def run(body,route,ref,receipt,tex,out,role="m_cooper",compact=False):
    profile=PROFILES[role]
    role_body,role_route,role_ref,role_receipt=(profile[k] for k in ("body","route","ref","receipt"))
    maps=profile["maps"];piece=profile["piece"];mat=profile["material"];scale=profile["scale"];sex=profile["sex"]
    raw=body.read_bytes();source=json.loads(receipt.read_text())
    if [sha(raw),sha(route.read_bytes()),sha(ref.read_bytes()),sha(receipt.read_bytes())]!=[role_body,role_route,role_ref,role_receipt]:
        raise ValueError("unreviewed original body/role source")
    if (source.get("target_asset_key")!=role or source.get("source_sha256")!=role_ref
        or source.get("source_git_blob")!=blob(ref.read_bytes()) or source.get("project_original") is not True
        or source.get("role_identity",{}).get("runtime_glb_git_blob")!=blob(raw)
        or piece+":"+mat not in source.get("role_identity",{}).get("source_focus",[])
        or source.get("production_activation") is not False):
        raise ValueError("role provenance mismatch")
    if any(sha((tex/("fab_"+mat+"_"+q+".jpg")).read_bytes())!=h for q,h in maps.items()):
        raise ValueError("existing material source changed")
    if raw[:4]!=b"glTF" or struct.unpack_from("<I",raw,8)[0]!=len(raw):raise ValueError("unexpected GLB")
    length=struct.unpack_from("<I",raw,12)[0];doc=json.loads(raw[20:20+length]);off=28+length
    def accessor(i):
        a=doc["accessors"][i];v=doc["bufferViews"][a["bufferView"]]
        dim={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]
        dt={5126:"<f4",5123:"<u2",5125:"<u4",5121:"u1"}[a["componentType"]]
        count=a["count"]*dim;start=off+v.get("byteOffset",0)+a.get("byteOffset",0)
        if "sparse" in a or "byteStride" in v or v.get("buffer",0)!=0:raise ValueError("unsupported access layout")
        return np.frombuffer(raw,dt,count,start).reshape(-1,dim).copy(),start
    node=next(n for n in doc["nodes"] if n.get("name")==piece)
    prims=doc["meshes"][node["mesh"]]["primitives"]
    if len(prims)!=1:raise ValueError("unexpected garment primitive count")
    p=prims[0];attrs=p["attributes"];ai=attrs["TEXCOORD_0"];a=doc["accessors"][ai];v=doc["bufferViews"][a["bufferView"]]
    if ("min" in a or "max" in a or a.get("byteOffset",0)!=0 or a["componentType"]!=5126
        or a["type"]!="VEC2" or v["byteLength"]!=a["count"]*8
        or sum(x.get("bufferView")==a["bufferView"] for x in doc["accessors"])!=1
        or sum(x.get("mesh")==node["mesh"] for x in doc["nodes"])!=1):
        raise ValueError("UV view not independently replaceable")
    pos,_=accessor(attrs["POSITION"]);uv,start=accessor(ai);tr=accessor(p["indices"])[0].reshape(-1,3).astype(int)
    e=np.concatenate([tr[:,[0,1]],tr[:,[1,2]],tr[:,[2,0]]])
    k,label=connected_components(csr_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(pos),len(pos))),directed=False)
    if not 2<=k<=32 or np.any(label[tr]!=label[tr[:,0]][:,None]):raise ValueError("unsupported chart connectivity")
    baseline=raster(pos,norm_uv(uv),tr)
    if baseline["conflict"]<=0:raise ValueError("no measured repair needed")
    charts=[]
    for i in range(k):
        mask=label==i;faces=tr[label[tr[:,0]]==i];xyz=pos[faces]
        local=uv[mask];lo=local.min(0);span=np.ptp(local,axis=0)
        q=uv.copy();q[mask]=norm_uv(local)
        intra=raster(pos,q,faces)
        if intra["conflict"]:raise ValueError("intra-chart overlap; no safe repack")
        area=float(np.linalg.norm(np.cross(xyz[:,1]-xyz[:,0],xyz[:,2]-xyz[:,0]),axis=1).sum()/2)
        if area<=0:raise ValueError("invalid physical chart")
        charts.append({"id":i,"mask":mask,"lo":lo,"span":span,"area":area,"intra":intra})
    # Fixed bounded search. No rerun after identical input, no topology alteration.
    good=None
    for density in range(120,1001,4):
        packed=layout(charts,density)
        if packed:good=packed
    if not good:raise ValueError("no safe unrotated chart layout")
    new=uv.copy();chart_rows=[]
    transfer=np.zeros((N,N,2),np.float32);filled=np.zeros((N,N),bool)
    for c in charts:
        x,y,w,h,s=good[c["id"]];origin=np.array([x+PAD,y+PAD])
        new[c["mask"]]=(origin+(uv[c["mask"]]-c["lo"])*s)/N
        yy,xx=np.mgrid[y:y+h,x:x+w]
        old=(np.stack([xx+.5,yy+.5],-1)-origin)/s+c["lo"]
        # Padding repeats only nearest chart rectangle; never sample another chart.
        old=np.clip(old,c["lo"],c["lo"]+c["span"])
        transfer[y:y+h,x:x+w]=old;filled[y:y+h,x:x+w]=True
        chart_rows.append({"id":c["id"],"vertices":int(c["mask"].sum()),"old_intra":c["intra"],
            "area_m2":c["area"],"old_uv_min":c["lo"].tolist(),"old_uv_span":c["span"].tolist(),
            "new_rect_px":[x,y,w,h],"pixels_per_old_uv_unit":s})
    after=raster(pos,new,tr)
    if after["conflict"] or after["occupied"]<baseline["occupied"]:raise ValueError("UV repair insufficient")
    patch=new.astype("<f4").tobytes();end=start+len(patch)
    candidate=raw[:start]+patch+raw[end:]
    if (start,end)!=uv_range(raw,piece) or len(candidate)!=len(raw) or candidate[:start]!=raw[:start] or candidate[end:]!=raw[end:]:
        raise ValueError("non-UV bytes changed")
    out.mkdir(parents=True,exist_ok=False)
    if compact:
        patch_doc=patch_document(raw,candidate,role,start,end)
        if reconstruct(raw,patch_doc)!=candidate:raise ValueError("compact reconstruction differs")
        (out/"uv_patch.json").write_text(json.dumps(patch_doc,sort_keys=True,separators=(",",":"))+"\n")
    else:
        (out/("human_"+role+"_uv_candidate.glb")).write_bytes(candidate)
    metrics=None
    if role in REPAIR_SCALE:
        import tempfile
        with tempfile.TemporaryDirectory(dir=out) as tmp:
            row=fabric.ROLE_PROFILES[role]
            inputs=Path(tmp)/"tex"
            metrics=fabric.role_inputs(ref,tex.parent,inputs,row["patches"],row["holdout"],mat)
            images={q:(inputs/("fab_"+mat+"_"+q+".jpg")).read_bytes() for q in maps}
    else:
        images={q:(tex/("fab_"+mat+"_"+q+".jpg")).read_bytes() for q in maps}
    import io
    files=[]
    for q in maps:
        im=np.asarray(Image.open(io.BytesIO(images[q])).convert("RGB"),dtype=np.float32)/255
        height,width=im.shape[:2];u=(transfer[:,:,0]*scale%1)*(width-1);v0=(transfer[:,:,1]*scale%1)*(height-1)
        output=np.stack([map_coordinates(im[:,:,i],[v0,u],order=1,mode="wrap") for i in range(3)],-1)
        output[~filled]=[.5,.5,1] if q=="nor" else [.5,.5,.5]
        if q=="nor":
            vec=output*2-1;vec/=np.maximum(np.linalg.norm(vec,axis=2,keepdims=True),1e-6);output=vec*.5+.5
        target=out/("bake_"+piece+"_"+sex+"_"+q+".jpg")
        Image.fromarray(np.uint8(np.clip(output*255,0,255)),"RGB").save(target,"JPEG",quality=94,subsampling=0)
        files.append({"file":target.name,"sha256":sha(target.read_bytes()),"bytes":target.stat().st_size})
    data={"schema":"sea-ledger-uv-chart-repair-v1","role":role,"piece":piece,"status":"REVIEW_HOLD",
        "body_sha256":role_body,"candidate_sha256":sha(candidate),"source_sha256":role_ref,"source_receipt_sha256":role_receipt,
        "route_sha256":role_route,"material_source_sha256":maps,"source_role_context_only":True,"uv_byte_range":[start,end],
        "all_non_uv_glb_bytes_unchanged":True,"indices_positions_normals_skin_morph_animation_unchanged":True,
        "baseline":baseline,"candidate":after,"charts":chart_rows,"atlas_transform":[0,0,1,1],
        "files":files,"native_render_verified":False,"visual_approval":False,"production_activation":False,
        "limitations":"Transferred existing tiled "+mat+" textures; not a new role-source material or full garment. Existing procedural wear depends on UV, resolution and appearance may differ."}
    if metrics:
        data.update(role_material_metrics=metrics,source_role_context_only=False,
                    limitations="Role fabric on repacked charts only. Native appearance review pending.")
    if compact:
        pp=out/"uv_patch.json"
        data["compact_patch"]={"file":pp.name,"sha256":sha(pp.read_bytes()),"bytes":pp.stat().st_size,"raw_uv_bytes":end-start}
    (out/"uv_repair_receipt.json").write_text(json.dumps(data,indent=2)+"\n")
    return data

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ("body","out"):p.add_argument("--"+key,type=Path,required=True)
    for key in ("route","reference","receipt","tex"):p.add_argument("--"+key,type=Path)
    p.add_argument("--role",choices=sorted(PROFILES),default="m_cooper")
    p.add_argument("--compact",action="store_true")
    p.add_argument("--reconstruct-patch",type=Path)
    a=p.parse_args()
    if "godot-games" in Path(__file__).resolve().parts and a.out.resolve().is_relative_to(Path(__file__).resolve().parents[4]):
        raise ValueError("external review directory required")
    if a.reconstruct_patch:
        raw=a.body.read_bytes();doc=json.loads(a.reconstruct_patch.read_text())
        candidate=reconstruct(raw,doc)
        with a.out.open("xb") as f:f.write(candidate)
        print(json.dumps({"candidate_sha256":sha(a.out.read_bytes()),"production_activation":False}))
    else:
        if not all((a.route,a.reference,a.receipt,a.tex)):p.error("generation requires route, reference, receipt, tex")
        print(json.dumps(run(a.body,a.route,a.reference,a.receipt,a.tex,a.out,a.role,a.compact),indent=2))
if __name__=="__main__":main()
