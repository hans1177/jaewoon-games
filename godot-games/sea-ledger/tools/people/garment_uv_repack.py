#!/usr/bin/env python3
"""Exact existing apron UV-only repair, candidate-local. No body replacement.

Repack existing index-disconnected charts with positive uniform scale per chart
and translation only. Transfer the existing tiled leather maps by inverse UV
mapping. No topology/skin/morph/animation changes, commercial approval, or
runtime material adoption. Existing procedural wear uses UV: its appearance can
change and must remain HOLD. No xatlas seam split or new generic maker.
"""
import argparse, hashlib, json, math, struct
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

def run(body,route,ref,receipt,tex,out):
    raw=body.read_bytes();source=json.loads(receipt.read_text())
    if [sha(raw),sha(route.read_bytes()),sha(ref.read_bytes()),sha(receipt.read_bytes())]!=[BODY,ROUTE,REF,RECEIPT]:
        raise ValueError("unreviewed original body/role source")
    if (source.get("target_asset_key")!="m_cooper" or source.get("source_sha256")!=REF
        or source.get("source_git_blob")!=blob(ref.read_bytes()) or source.get("project_original") is not True
        or source.get("role_identity",{}).get("runtime_glb_git_blob")!=blob(raw)
        or "apron_long:leather" not in source.get("role_identity",{}).get("source_focus",[])
        or source.get("production_activation") is not False):
        raise ValueError("role provenance mismatch")
    if any(sha((tex/("fab_leather_"+q+".jpg")).read_bytes())!=h for q,h in MAPS.items()):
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
    node=next(n for n in doc["nodes"] if n.get("name")==PIECE)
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
    if not 2<=k<=8 or np.any(label[tr]!=label[tr[:,0]][:,None]):raise ValueError("unsupported chart connectivity")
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
    if len(candidate)!=len(raw) or candidate[:start]!=raw[:start] or candidate[end:]!=raw[end:]:
        raise ValueError("non-UV bytes changed")
    out.mkdir(parents=True,exist_ok=False)
    (out/"human_m_cooper_uv_candidate.glb").write_bytes(candidate)
    files=[]
    for q in MAPS:
        im=np.asarray(Image.open(tex/("fab_leather_"+q+".jpg")).convert("RGB"),dtype=np.float32)/255
        height,width=im.shape[:2];u=(transfer[:,:,0]*SCALE%1)*(width-1);v0=(transfer[:,:,1]*SCALE%1)*(height-1)
        output=np.stack([map_coordinates(im[:,:,i],[v0,u],order=1,mode="wrap") for i in range(3)],-1)
        output[~filled]=[.5,.5,1] if q=="nor" else [.5,.5,.5]
        if q=="nor":
            vec=output*2-1;vec/=np.maximum(np.linalg.norm(vec,axis=2,keepdims=True),1e-6);output=vec*.5+.5
        target=out/("bake_apron_long_m_"+q+".jpg")
        Image.fromarray(np.uint8(np.clip(output*255,0,255)),"RGB").save(target,"JPEG",quality=94,subsampling=0)
        files.append({"file":target.name,"sha256":sha(target.read_bytes()),"bytes":target.stat().st_size})
    data={"schema":"sea-ledger-uv-chart-repair-v1","role":"m_cooper","piece":PIECE,"status":"REVIEW_HOLD",
        "body_sha256":BODY,"candidate_sha256":sha(candidate),"source_sha256":REF,"source_receipt_sha256":RECEIPT,
        "route_sha256":ROUTE,"material_source_sha256":MAPS,"source_role_context_only":True,"uv_byte_range":[start,end],
        "all_non_uv_glb_bytes_unchanged":True,"indices_positions_normals_skin_morph_animation_unchanged":True,
        "baseline":baseline,"candidate":after,"charts":chart_rows,"atlas_transform":[0,0,1,1],
        "files":files,"native_render_verified":False,"visual_approval":False,"production_activation":False,
        "limitations":"Transferred existing tiled leather textures; not a new role-source material or full garment. Existing procedural wear depends on UV, resolution and appearance may differ."}
    (out/"uv_repair_receipt.json").write_text(json.dumps(data,indent=2)+"\n")
    return data

def main():
    p=argparse.ArgumentParser(description=__doc__)
    for key in ("body","route","reference","receipt","tex","out"):p.add_argument("--"+key,type=Path,required=True)
    a=p.parse_args()
    if "godot-games" in Path(__file__).resolve().parts and a.out.resolve().is_relative_to(Path(__file__).resolve().parents[4]):
        raise ValueError("external review directory required")
    print(json.dumps(run(a.body,a.route,a.reference,a.receipt,a.tex,a.out),indent=2))
if __name__=="__main__":main()
