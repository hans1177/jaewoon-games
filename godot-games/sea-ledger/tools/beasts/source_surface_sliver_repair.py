#!/usr/bin/env python3
"""Detached source-observed index-only triangular sliver repair.
Not a general hole filler, not a wider numeric gap limit, not an activation route.
A long edge is allowed only when the actual missing surface is a micron-wide
sliver locally supported by directed neighbors, source UV and continuous skin.
"""
import argparse, hashlib, json, struct, sys
from collections import defaultdict
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage as nd
import beast

def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()

def load_glb(path):
    raw=Path(path).read_bytes()
    if struct.unpack_from("<4sII",raw)!=(b"glTF",2,len(raw)):raise ValueError("invalid GLB")
    n,tag=struct.unpack_from("<I4s",raw,12)
    if tag!=b"JSON":raise ValueError("invalid GLB JSON")
    d=json.loads(raw[20:20+n]);at=20+n
    size,tag=struct.unpack_from("<I4s",raw,at)
    if tag!=b"BIN\x00" or at+8+size!=len(raw):raise ValueError("invalid GLB binary")
    return d,raw[at+8:]

def accessor(d,bin,i,typ,k):
    a=d["accessors"][i];v=d["bufferViews"][a["bufferView"]]
    dt={5126:"<f4",5125:"<u4",5121:"u1",5123:"<u2"}[typ]
    if a["componentType"]!=typ or a["type"]!={1:"SCALAR",2:"VEC2",3:"VEC3",4:"VEC4"}[k] or a.get("sparse") or v.get("buffer",0)!=0:raise ValueError("unsupported source array")
    if v.get("byteStride",np.dtype(dt).itemsize*k)!=np.dtype(dt).itemsize*k:raise ValueError("interleaved source array")
    off=v.get("byteOffset",0)+a.get("byteOffset",0)
    if off+a["count"]*k*np.dtype(dt).itemsize>len(bin):raise ValueError("source array bounds")
    return np.frombuffer(bin,dtype=dt,count=a["count"]*k,offset=off).reshape(-1,k)

def edges_for(t):
    ed=defaultdict(list)
    for f,(a,b,c) in enumerate(t):
        for x,y,z in ((a,b,c),(b,c,a),(c,a,b)):
            x,y,z=map(int,(x,y,z));ed[tuple(sorted((x,y)))].append((f,x,y,z))
    return ed

def silhouette(p,t,uv,fg):
    # Pixel-level source-side silhouette, plus orthogonal actual geometry silhouettes.
    h,w=fg.shape;im=Image.new("1",(w,h));draw=ImageDraw.Draw(im)
    q=np.stack([uv[:,0]*(w-1),uv[:,1]*(h-1)],1)
    for f in t:draw.polygon([tuple(x) for x in q[f]],fill=1)
    m=np.asarray(im).astype(bool)
    iou=(m&fg).sum()/max(1,(m|fg).sum())
    return m,float(iou)

def projected_masks(p,t):
    results=[]
    for dims in ((2,1),(0,1),(0,2)):
        q=p[:,dims];lo=q.min(0);hi=q.max(0);q=(q-lo)/max(1e-9,float(np.max(hi-lo)))*2040+4
        im=Image.new("1",(2048,2048));d=ImageDraw.Draw(im)
        for f in t:d.polygon([tuple(x) for x in q[f]],fill=1)
        results.append(np.asarray(im).astype(bool))
    return results

def repair(baseline,normalized,meta_path,species,out,expected_baseline,expected_normalized,expected_meta):
    if out.exists():raise ValueError("existing candidate preserved")
    for file,expected in ((baseline,expected_baseline),(normalized,expected_normalized),(meta_path,expected_meta)):
        if sha(file)!=expected:raise ValueError("source-bound repair input identity changed")
    d,bin=load_glb(baseline);bodies=[m for m in d["meshes"] if m["name"]=="body"]
    if len(bodies)!=1 or len(bodies[0]["primitives"])!=1:raise ValueError("exact single body required")
    pr=bodies[0]["primitives"][0];attrs=pr["attributes"]
    p=accessor(d,bin,attrs["POSITION"],5126,3).astype(float)
    normals=accessor(d,bin,attrs["NORMAL"],5126,3).astype(float)
    uv=accessor(d,bin,attrs["TEXCOORD_0"],5126,2).astype(float)
    j=accessor(d,bin,attrs["JOINTS_0"],5121,4)
    weights=accessor(d,bin,attrs["WEIGHTS_0"],5126,4).astype(float)
    t=accessor(d,bin,pr["indices"],5125,1).reshape(-1,3)
    if not all(np.isfinite(x).all() for x in (p,normals,uv,weights)):raise ValueError("nonfinite body attributes")
    quant=np.rint(p*1e6).astype(np.int64)
    if len(np.unique(quant,axis=0))!=len(p):raise ValueError("coincident positions require separate authored seam review")
    ed=edges_for(t)
    if any(len(v)>2 for v in ed.values()):raise ValueError("nonmanifold source unsupported")
    boundary={k:v[0] for k,v in ed.items() if len(v)==1}
    if not boundary:raise ValueError("no boundary repair needed")
    adj=defaultdict(set)
    for a,b in boundary:adj[a].add(b);adj[b].add(a)
    meta=json.loads(meta_path.read_text())[species];coeff=meta["uv"]
    verify_uv=np.clip(np.stack([coeff[0]-p[:,2]*coeff[1],coeff[2]-p[:,1]*coeff[3]],1),0,1)
    if float(np.max(abs(verify_uv-uv)))>1e-6:raise ValueError("source projected UV identity mismatch")
    beast.SHEETS[species]=str(normalized)
    _,fg=beast.outline(species);dist=nd.distance_transform_edt(fg);h,w=fg.shape
    repairs=[];added=[];seen=set()
    for start in sorted(adj):
        if start in seen:continue
        todo=[start];group=set()
        while todo:
            x=todo.pop()
            if x in group:continue
            group.add(x);todo.extend(adj[x]-group)
        seen|=group
        if len(group)!=3 or any(len(adj[x])!=2 for x in group):raise ValueError("not an isolated triangular loop")
        a,b,c=sorted(group)
        if boundary[tuple(sorted((a,b)))][1:3]==(a,b):a,b=b,a
        face=(a,b,c);e0=[(a,b,c),(b,c,a),(c,a,b)]
        if any(boundary[tuple(sorted((x,y)))][1:3]!=(y,x) for x,y,z in e0):raise ValueError("directed loop inconsistent")
        v0,v1,v2=p[list(face)];q=np.cross(v1-v0,v2-v0);area=float(np.linalg.norm(q))
        if not 1e-12<area<=1e-7:raise ValueError("missing face not an original writer-scale sliver")
        if not np.any(np.cross(quant[b]-quant[a],quant[c]-quant[a])):raise ValueError("quantized triangle degenerate")
        normal=q/area
        n_agreement=float(normal@np.mean(normals[list(face)],0))
        if n_agreement<.8:raise ValueError("source normal direction mismatch")
        lens=[float(np.linalg.norm(p[y]-p[x])) for x,y,z in e0];short=int(np.argmin(lens));long=max(lens);height=area/long
        micro=long<=.0005
        if not micro and not (lens[short]<=.00005 and height<=.000010):
            raise ValueError("long missing face has real width, not a narrow sliver")
        if not np.all(j[list(face)]==j[a]) or any(abs(weights[x].sum()-1)>.001 for x in face):
            raise ValueError("source skin seam or invalid weights")
        sx,sy,_=e0[short];short_uv=float(np.linalg.norm(uv[sx]-uv[sy]));short_weight=float(np.max(abs(weights[sx]-weights[sy])))
        if short_uv>.0001 or short_weight>.001:raise ValueError("short-edge UV/skin discontinuity")
        if min(float(normals[x]@normals[y]) for x,y,z in e0)<.95:
            raise ValueError("vertex normal seam")
        adjacent_normals=[];opposite=[];local_long=0.;local_uv=0.;local_weight=0.
        for x,y,z in e0:
            fi,_,_,other=boundary[tuple(sorted((x,y)))]
            tr=t[fi];A,B,C=p[tr];cross=np.cross(B-A,C-A)
            nn=float(np.linalg.norm(cross))
            if nn<=1e-12:raise ValueError("adjacent degenerate")
            agree=float(normal@(cross/nn));adjacent_normals.append(agree)
            axis=p[y]-p[x]
            alt=float(np.cross(axis,p[other]-p[x])@normal/np.linalg.norm(axis));opposite.append(alt)
            if agree<.75 or alt>=0:raise ValueError("adjacent face not on compatible opposite side")
            for ia,ib in ((tr[0],tr[1]),(tr[1],tr[2]),(tr[2],tr[0])):
                local_long=max(local_long,float(np.linalg.norm(p[ia]-p[ib])))
                local_uv=max(local_uv,float(np.linalg.norm(uv[ia]-uv[ib])))
                local_weight=max(local_weight,float(np.max(abs(weights[ia]-weights[ib]))))
        if long>local_long or max(float(np.linalg.norm(uv[x]-uv[y])) for x,y,z in e0)>local_uv+1e-6 or max(float(np.max(abs(weights[x]-weights[y]))) for x,y,z in e0)>local_weight+1e-6:
            raise ValueError("missing face exceeds local adjacent observed support")
        samples=[]
        for i in range(5):
            for k in range(5-i):
                f=i/4;g=k/4;samples.append(uv[a]*f+uv[b]*g+uv[c]*(1-f-g))
        sample=np.asarray(samples);dd=nd.map_coordinates(dist,[sample[:,1]*(h-1),sample[:,0]*(w-1)],order=1)
        if float(dd.min())<1:raise ValueError("source surface projection crosses foreground edge")
        added.append(face)
        repairs.append({"indices":list(face),"kind":"existing_micro_triangle" if micro else "source_surface_sliver",
             "edges_m":lens,"double_area_m2":area,"altitude_m":height,"face_normal_agreement":n_agreement,
             "adjacent_normal_agreement":adjacent_normals,"neighbor_opposite_side_altitude_m":opposite,
             "local_adjacent_max_edge_m":local_long,"short_edge_uv_delta":short_uv,"short_edge_max_weight_delta":short_weight,
             "source_foreground_min_px":float(dd.min()),"existing_attributes_unchanged":True})
    new=np.concatenate([t,np.asarray(added,dtype=t.dtype)],0);after=edges_for(new)
    if any(len(v)!=2 for v in after.values()):raise ValueError("repaired body not closed")
    before_mask,before_iou=silhouette(p,t,uv,fg);after_mask,after_iou=silhouette(p,new,uv,fg)
    projections_before=projected_masks(p,t);projections_after=projected_masks(p,new)
    diff=[int(np.sum(a!=b)) for a,b in zip(projections_before,projections_after)]
    source_diff=int(np.sum(before_mask!=after_mask))
    if source_diff>2 or any(v>4 for v in diff):raise ValueError("patch changes projected visible silhouette")
    # Append index payload only; byte-identical prefix preserves every original buffer.
    payload=bytearray(bin);payload.extend(b" "*(-len(payload)%4));offset=len(payload);ib=new.astype("<u4").tobytes();payload.extend(ib)
    vi=len(d["bufferViews"]);d["bufferViews"].append({"buffer":0,"byteOffset":offset,"byteLength":len(ib),"target":34963})
    ai=len(d["accessors"]);d["accessors"].append({"bufferView":vi,"componentType":5125,"count":len(new)*3,"type":"SCALAR"})
    old_index=pr["indices"];pr["indices"]=ai;d["buffers"][0]["byteLength"]=len(payload)
    jdoc=json.dumps(d,separators=(",",":")).encode();jdoc+=b" "*(-len(jdoc)%4)
    out.write_bytes(struct.pack("<4sII",b"glTF",2,28+len(jdoc)+len(payload))+struct.pack("<I4s",len(jdoc),b"JSON")+jdoc+struct.pack("<I4s",len(payload),b"BIN\x00")+payload)
    qdoc,qbin=load_glb(out)
    if qbin[:len(bin)]!=bin:raise ValueError("original buffer bytes changed")
    qpr=[m for m in qdoc["meshes"] if m["name"]=="body"][0]["primitives"][0]
    if qpr["attributes"]!=attrs:raise ValueError("original vertex array references changed")
    return {"schema":"sea-ledger-source-surface-sliver-repair-v1","species":species,"baseline_sha256":sha(baseline),"candidate_sha256":sha(out),
        "normalized_source_sha256":sha(normalized),"source_metadata_sha256":sha(meta_path),"faces_added":repairs,"old_index_accessor":old_index,"new_index_accessor":ai,
        "body_boundary_before":len(boundary),"body_boundary_after":0,"body_nonmanifold_before":0,"body_nonmanifold_after":0,
        "old_buffer_prefix_byte_identical":True,"all_original_vertex_attributes_preserved":True,"source_side_pixels_changed":source_diff,
        "source_side_iou_before":before_iou,"source_side_iou_after":after_iou,"orthogonal_projection_pixels_changed_2048":diff,
        "visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"DETACHED_REVIEW_HOLD"}

if __name__=="__main__":
    a=argparse.ArgumentParser()
    for name in ("baseline","normalized","meta","out","receipt"):a.add_argument("--"+name,type=Path,required=True)
    for name in ("species","expected-baseline","expected-normalized","expected-meta"):a.add_argument("--"+name,required=True)
    x=a.parse_args()
    if x.receipt.exists():raise ValueError("existing receipt preserved")
    r=repair(x.baseline,x.normalized,x.meta,x.species,x.out,x.expected_baseline,x.expected_normalized,x.expected_meta)
    x.receipt.write_text(json.dumps(r,indent=2)+"\n");print(json.dumps(r))
