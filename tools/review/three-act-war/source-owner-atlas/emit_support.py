#!/usr/bin/env python3
"""Emit read-only raw source-support maps for an exact existing neutral head atlas.

Conservative geometric visibility and hand-reviewed source masks; not a UV bake,
not semantic or camera approval. Outputs NPZ review bundles, never a GLB/texture.
"""
import argparse, hashlib, importlib.util, io, json, struct
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components

def sha(path): return hashlib.sha256(Path(path).read_bytes()).hexdigest()

def parse_head(glb, atlas, xat, uvat, profile):
    b=glb.read_bytes()
    magic,ver,total=struct.unpack_from("<4sII",b)
    if (magic,ver,total)!=(b"glTF",2,len(b)):raise ValueError("exact GLB2 expected")
    n,t=struct.unpack_from("<I4s",b,12)
    if t!=b"JSON":raise ValueError("JSON chunk required")
    j=json.loads(b[20:20+n]);nb,bt=struct.unpack_from("<I4s",b,20+n)
    if bt!=b"BIN\0":raise ValueError("BIN chunk required")
    buf=b[28+n:28+n+nb]
    def access(i):
        a=j["accessors"][i];v=j["bufferViews"][a["bufferView"]]
        dt=np.dtype({5126:"<f4",5123:"<u2",5125:"<u4",5121:"u1"}[a["componentType"]])
        cols={"VEC2":2,"VEC3":3,"VEC4":4,"SCALAR":1}[a["type"]]
        if a.get("sparse") or v.get("byteStride",cols*dt.itemsize)!=cols*dt.itemsize or v.get("buffer",0)!=0:
            raise ValueError("unsupported accessor layout")
        return np.frombuffer(buf,dt,count=a["count"]*cols,offset=v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,cols)
    heads=[m for m in j["meshes"] if m["name"]==profile["head_mesh"]]
    if len(heads)!=1 or len(heads[0]["primitives"])!=1:raise ValueError("explicit head primitive missing")
    p=heads[0]["primitives"][0];mat=p["material"]
    texture=j["materials"][mat]["pbrMetallicRoughness"]["baseColorTexture"]["index"]
    image=j["images"][j["textures"][texture]["source"]]
    view=j["bufferViews"][image["bufferView"]]
    embedded=buf[view["byteOffset"]:view["byteOffset"]+view["byteLength"]]
    if embedded!=atlas.read_bytes():raise ValueError("existing atlas not exact embedded material")
    pos=access(p["attributes"]["POSITION"]);norm=access(p["attributes"]["NORMAL"])
    uv=access(p["attributes"]["TEXCOORD_0"]);idx=access(p["indices"]).reshape(-1,3)
    v=xat.read_bytes()
    if v[:4]!=b"XAT1":raise ValueError("pinned xatlas output required")
    W,H,charts,nv,ni,ac=struct.unpack_from("<6I",v,4)
    dt=np.dtype([("xref","<u4"),("atlas","<u4"),("chart","<u4"),("uv","<f4",(2,))])
    rows=np.frombuffer(v,dtype=dt,count=nv,offset=32)
    faces=np.frombuffer(v,"<u4",count=ni,offset=32+20*nv).reshape(-1,3)
    if [W,H]!=profile["atlas_size"] or ac!=1 or not np.array_equal(uv,rows["uv"]) or not np.array_equal(idx,faces) or np.any(rows["atlas"]!=0):
        raise ValueError("atlas/UV/triangle correspondence differs")
    old=uvat.read_bytes()
    if old[:4]!=b"UVAT":raise ValueError("pinned xatlas input required")
    vn,fn=struct.unpack_from("<II",old,4)
    xyz=np.frombuffer(old,"<f4",count=vn*3,offset=12).reshape(-1,3)
    vnrm=np.frombuffer(old,"<f4",count=vn*3,offset=12+vn*12).reshape(-1,3)
    original_faces=np.frombuffer(old,"<u4",count=fn*3,offset=12+vn*24).reshape(-1,3)
    xr=rows["xref"]
    if not (np.array_equal(pos,xyz[xr]) and np.array_equal(norm,vnrm[xr]) and np.array_equal(xr[faces],original_faces)):
        raise ValueError("UV source correspondence differs")
    chart=rows["chart"][idx]
    if np.any(chart!=chart[:,:1]):raise ValueError("triangle crosses chart")
    q,inv=np.unique(np.round(xyz,6),axis=0,return_inverse=True)
    f=inv[original_faces];e=np.concatenate([f[:,[0,1]],f[:,[1,2]],f[:,[2,0]]])
    nc,lab=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(q),len(q))),directed=False)
    if nc!=3:raise ValueError("explicit head + two eye components expected")
    labs=lab[inv][xr];eyes=np.all(labs[idx]!=np.bincount(lab).argmax(),axis=1)
    return pos,norm,uv,idx.astype(np.int32),chart[:,0].astype(np.int32),mat,eyes

def raster_samples(q, W, H):
    lo=np.maximum(np.floor(q.min(axis=0)).astype(int),0)
    hi=np.minimum(np.ceil(q.max(axis=0)).astype(int),[W-1,H-1])
    if np.any(hi<lo):return None
    M=np.column_stack([q[1]-q[0],q[2]-q[0]])
    if abs(np.linalg.det(M))<1e-10:return None
    y,x=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
    xy=np.column_stack([x.ravel()+.5,y.ravel()+.5]);w12=(xy-q[0])@np.linalg.inv(M).T
    bc=np.column_stack([1-w12.sum(1),w12]);inside=np.all(bc>=-1e-8,axis=1)
    if not inside.any():return None
    return y.ravel()[inside],x.ravel()[inside],bc[inside]

def uv_samples(pos,norm,uv,idx,charts,eyes,W,H):
    fi=np.full((H,W),-1,np.int32);overlap=np.zeros((H,W),bool)
    xyz=np.zeros((H,W,3),np.float32);normal=np.zeros_like(xyz)
    chart=np.full_like(fi,-1);eye=np.zeros_like(overlap)
    for i,t in enumerate(idx):
        r=raster_samples(uv[t]*[W,H],W,H)
        if r is None:continue
        yy,xx,bc=r;overlap[yy,xx]|=(fi[yy,xx]>=0)
        fi[yy,xx]=i;xyz[yy,xx]=bc@pos[t];normal[yy,xx]=bc@norm[t]
        chart[yy,xx]=charts[i];eye[yy,xx]=eyes[i]
    occupied=fi>=0;valid=occupied&~overlap
    length=np.linalg.norm(normal,axis=-1)
    valid &= length>1e-8
    normal[valid]/=length[valid,None]
    return fi,xyz,normal,chart,eye,occupied,valid,overlap

def matrix(view,xyz):return xyz@np.asarray(view["matrix"],float).T+np.asarray(view["offset"])
def depth_winners(meshes,profile,view):
    W,H=profile["source_size"];head=profile["head_mesh"]
    depth=np.full((H,W),-np.inf);winner=np.full((H,W),-1,np.int32)
    direction=np.asarray(view["depth_direction"])
    for name,parts in meshes.items():
        for pos,tri in parts:
            q=matrix(view,pos);z=pos@direction
            for i,t in enumerate(tri):
                r=raster_samples(q[t],W,H)
                if r is None:continue
                yy,xx,bc=r;zz=bc@z[t];near=zz>depth[yy,xx]+1e-9
                depth[yy[near],xx[near]]=zz[near]
                winner[yy[near],xx[near]]=i if name==head else -2
    return winner

def source_roles(profile,view):
    W,H=profile["source_size"];roles=np.full((H,W),-1,np.int32)
    for name,polys in view["polygons"].items():
        mask=Image.new("1",(W,H));d=ImageDraw.Draw(mask)
        for poly in polys:d.polygon([tuple(p) for p in poly],fill=1)
        keep=binary_erosion(np.asarray(mask),iterations=1)
        if np.any(keep&(roles>=0)):raise ValueError("manual semantic polygons overlap after erosion")
        roles[keep]=profile["roles"][name]
    return roles

def view_samples(profile,view,rolemap,winner,source,fi,xyz,normal,valid):
    W,H=profile["source_size"];ah,aw=fi.shape
    yy,xx=np.nonzero(valid);q=matrix(view,xyz[yy,xx]);px=np.floor(q[:,0]).astype(int);py=np.floor(q[:,1]).astype(int)
    inside=(px>=0)&(px<W)&(py>=0)&(py<H)
    yc,xc,px,py=yy[inside],xx[inside],px[inside],py[inside]
    same=(winner[py,px]==fi[yc,xc])
    facing=(normal[yc,xc]@np.asarray(view["depth_direction"])>.15)
    traced=rolemap[py,px]>=0
    keep=same&facing&traced
    y,x,px,py=yc[keep],xc[keep],px[keep],py[keep]
    visible=np.zeros((ah,aw),bool);visible[y,x]=True
    rgb=np.zeros((ah,aw,3),np.uint8);rgb[y,x]=source[py,px]
    role=np.full((ah,aw),-1,np.int32);role[y,x]=rolemap[py,px]
    coords=np.full((ah,aw,2),-1,np.int32);coords[y,x]=np.column_stack([px,py])
    return {"rgb":rgb,"visible":visible,"role":role,"sample_xy":coords,
            "counts":{"projected_in_bounds":int(inside.sum()),"same_head_triangle_depth_visible":int(same.sum()),
                      "depth_and_facing":int((same&facing).sum()),"traced_raw_visible_support":int(keep.sum())}}

def bundles(profile,base,front,side,chart,mat,eye,valid):
    f,o=front["visible"],side["visible"]
    feature=[f&(front["role"]==profile["roles"][k]) for k in ("eye","brow","lip")]
    locked=eye|feature[0]|feature[1]|feature[2]|~valid
    same=f&o&(front["role"]==side["role"])
    skin=np.isin(front["role"],[profile["roles"]["forehead"],profile["roles"]["cheek"]])
    overlap=same&skin&~locked
    role=np.full_like(chart,-1)
    role[f&~o]=front["role"][f&~o];role[o&~f]=side["role"][o&~f];role[same]=front["role"][same]
    arr={"base_rgb":base,"front_rgb":front["rgb"],"other_rgb":side["rgb"],
         "front_visible":f,"other_visible":o,"front_eye":feature[0],"front_brow":feature[1],"front_lip":feature[2],"locked":locked,
         "base_chart":np.where(valid,chart,-1).astype(np.int32),"base_material":np.where(valid,mat,-1).astype(np.int32),"base_role":role,
         "front_chart":np.where(f,chart,-1).astype(np.int32),"front_material":np.where(f,mat,-1).astype(np.int32),"front_role":front["role"],
         "other_chart":np.where(o,chart,-1).astype(np.int32),"other_material":np.where(o,mat,-1).astype(np.int32),"other_role":side["role"]}
    front_match=np.all(base==front["rgb"],axis=-1)
    counts={"front_support":int(f.sum()),"side_support":int(o.sum()),"dual_support":int((f&o).sum()),
            "same_semantic_skin_dual_support_unlocked":int(overlap.sum()),
            "front_eye":int(feature[0].sum()),"front_brow":int(feature[1].sum()),"front_lip":int(feature[2].sum()),
            "front_feature_base_exact":int((front_match&(feature[0]|feature[1]|feature[2])).sum()),
            "front_feature_base_mismatch":int((~front_match&(feature[0]|feature[1]|feature[2])).sum()),
            "eye_component_locked":int(eye.sum())}
    return arr,overlap,counts

def main():
    a=argparse.ArgumentParser(description=__doc__)
    for k in ("source","glb","atlas","xat","uvat","fidelity-tool","profile","out"):
        a.add_argument("--"+k,type=Path,required=True)
    arg=a.parse_args()
    try:
        p=json.loads(arg.profile.read_text())
        for path,k in [(arg.source,"source"),(arg.glb,"candidate"),(arg.atlas,"atlas"),(arg.xat,"xatlas"),(arg.uvat,"uvat"),(arg.fidelity_tool,"geometry_loader")]:
            if sha(path)!=p[k+"_sha256"]:raise ValueError("exact input pin mismatch: "+k)
        spec=importlib.util.spec_from_file_location("pinned_source_fidelity",arg.fidelity_tool)
        module=importlib.util.module_from_spec(spec);spec.loader.exec_module(module)
        meshes=module.load_glb(arg.glb)
        pos,norm,uv,idx,charts,mat,eyes=parse_head(arg.glb,arg.atlas,arg.xat,arg.uvat,p)
        hmesh=meshes[p["head_mesh"]]
        if len(hmesh)!=1 or not np.array_equal(hmesh[0][0],pos) or not np.array_equal(hmesh[0][1],idx):
            raise ValueError("geometry loader order differs from exact UV topology")
        source=np.asarray(Image.open(arg.source).convert("RGB"))
        base=np.asarray(Image.open(arg.atlas).convert("RGB"))
        if list(source.shape[1::-1])!=p["source_size"] or list(base.shape[1::-1])!=p["atlas_size"]:
            raise ValueError("source/atlas dimensions changed")
        W,H=p["atlas_size"];fi,xyz,normal,chart,eye,occupied,valid,ambiguous=uv_samples(pos,norm,uv,idx,charts,eyes,W,H)
        views={}
        for name in ("front","side_primary","side_sensitivity"):
            view=p["views"][name];polys=p["views"]["side_primary"] if name=="side_sensitivity" else view
            roles=source_roles(p,polys);winner=depth_winners(meshes,p,view)
            views[name]=view_samples(p,view,roles,winner,source,fi,xyz,normal,valid)
            views[name]["counts"]["manual_source_role_pixels"]={k:int((roles==v).sum()) for k,v in p["roles"].items()}
        arg.out.mkdir(parents=True,exist_ok=False)
        summary={}
        overlaps=[]
        for name in ("side_primary","side_sensitivity"):
            arrays,ov,counts=bundles(p,base,views["front"],views[name],chart,mat,eye,valid)
            path=arg.out/(name+"-support-audit.npz")
            np.savez_compressed(path,**arrays)
            samples=arg.out/(name+"-raw-source-coordinates.npz")
            np.savez_compressed(samples,front_xy=views["front"]["sample_xy"],other_xy=views[name]["sample_xy"])
            summary[name]={"counts":counts,"bundle_sha256":sha(path),"coordinates_sha256":sha(samples)}
            overlaps.append(ov)
        receipt={"status":"HOLD_AMBIGUOUS_SIDE_CORRESPONDENCE_AND_FRONT_OWNERSHIP",
            "scope":"ACTUAL_EXISTING_SOURCE_SUPPORT_AUDIT_ONLY","semantic_mask_status":"UNVERIFIED_SIDE_CORRESPONDENCE_HOLD",
            "source_sha256":sha(arg.source),"candidate_sha256":sha(arg.glb),"atlas_sha256":sha(arg.atlas),
            "profile_sha256":sha(arg.profile),"tool_sha256":sha(__file__),
            "geometry_loader_sha256":sha(arg.fidelity_tool),"xatlas_sha256":sha(arg.xat),"uvat_sha256":sha(arg.uvat),
            "uv_occupied":int(occupied.sum()),"uv_unique_valid":int(valid.sum()),"uv_ambiguous_overlap":int(ambiguous.sum()),
            "view_counts":{k:v["counts"] for k,v in views.items()},"bundles":summary,
            "skin_overlap_both_side_hypotheses":int((overlaps[0]&overlaps[1]).sum()),
            "limits":p["limits"],"actual_blending_invoked":False,"base_atlas_modified":False,
            "visual_approval":False,"game_registration":False,"production_activation":False}
        (arg.out/"receipt.json").write_text(json.dumps(receipt,indent=2,sort_keys=True)+"\n")
        print(json.dumps(receipt,indent=2,sort_keys=True))
    except (OSError,ValueError,KeyError) as exc:
        print("HOLD:",exc);return 2
    return 0
if __name__=="__main__":raise SystemExit(main())
