#!/usr/bin/env python3
"""Independent flat-ray geometry from an observed dorsal/side/front source.
No Roblox model/motion. No automatic visual approval or placement.
Current profiles require exact reviewed project original bytes and compatible
three-panel layout. Missing ventral view is explicit HOLD for visual review.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import binary_closing,binary_fill_holes,label,distance_transform_edt
from fish_gltf import GLB
from swim_motion import quat_axis

PROFILES={"stingray":{"sha":"d3e389dde132f67ffd857ec570b400fc6fc015c4e526e2495398d3f90b2b3fae","key":"zoo_stingray","disk_end":.49}}
CLIPS={"Idle":(3.,2,.07,0,0,True),"Idle_Look":(2.,1,.09,.1,0,True),"Swim_Slow":(1.8,1,.30,0,0,True),"Swim_Fast":(.9,2,.46,0,0,True),"Swim_Start":(1.4,1,.30,0,0,False),"Swim_Stop":(1.6,1,.30,0,0,False),"Turn_L":(1.5,1,.32,.18,0,False),"Turn_R":(1.5,1,.32,-.18,0,False),"Feed":(2.2,1,.10,0,.04,True),"Alert":(.8,1,.22,0,.03,False),"Flee_Start":(.6,1,.56,.12,0,False),"Surface":(1.6,1,.28,0,-.13,False),"Dive":(1.6,1,.28,0,.13,False)}

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def views(rgb):
    a=rgb.astype(float)/255
    bg=np.median(np.vstack((a[:5].reshape(-1,3),a[-5:].reshape(-1,3),a[:,:5].reshape(-1,3),a[:,-5:].reshape(-1,3))),0)
    mask=(a.max(2)-a.min(2)>.05)&(np.max(abs(a-bg),2)>.07)
    mask=binary_fill_holes(binary_closing(mask,iterations=1))
    lab,n=label(mask);counts=np.bincount(lab.ravel());counts[0]=0
    largest=np.argsort(counts)[-3:];parts=[]
    for k in largest:
        yy,xx=np.where(lab==k)
        if len(xx)<1500:raise ValueError("incomplete source panel")
        parts.append((lab==k,[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())],float(yy.mean()),float(xx.mean())))
    parts.sort(key=lambda x:x[2]);top=parts[0];side,front=sorted(parts[1:],key=lambda x:x[3]);h,w=a.shape[:2]
    if not(top[1][3]<min(side[1][1],front[1][1]) and side[1][2]<front[1][0]
           and top[1][2]-top[1][0]>.65*w and top[1][3]-top[1][1]>.25*h
           and side[1][2]-side[1][0]>.4*w and front[1][2]-front[1][0]>.2*w):
        raise ValueError("expected separated upper dorsal, lower-left side, lower-right front")
    return top,side,front

def columns(mask,bounds,at):
    x0,y0,x1,y1=bounds;xx=[];lo=[];hi=[]
    for x in range(x0,x1+1):
        ys=np.flatnonzero(mask[:,x])
        if len(ys):xx.append(x);lo.append(ys[0]);hi.append(ys[-1])
    return np.interp(at,xx,lo),np.interp(at,xx,hi)

def make_bones(profile):
    bones=[("root",None,[0,0,0]),("body",0,[0,0,.30])]
    wings={}
    for side,sign in (("l",-1),("r",1)):
        for row,f in enumerate((.16,.29,.42)):
            z=.5-f
            inner=len(bones);bones.append((f"wing_{side}_{row}_inner",1,[sign*.065,0,z]))
            outer=len(bones);bones.append((f"wing_{side}_{row}_outer",inner,[sign*.19,0,z]))
            wings[side,row]=(inner,outer)
    tail=[]
    pa=1
    for i,f in enumerate((profile["disk_end"],.63,.78,.91)):
        idx=len(bones);bones.append(("tail" if i==3 else "tail_"+str(i),pa,[0,0,.5-f]))
        tail.append(idx);pa=idx
    return bones,wings,tail

def skin(f,side,fraction,profile,wings,tail):
    if f>=profile["disk_end"]:
        positions=[profile["disk_end"],.63,.78,.91,1.0]
        k=min(3,max(0,int(np.searchsorted(positions,f,side="right")-1)))
        t=(f-positions[k])/max(1e-7,positions[k+1]-positions[k]);prev=1 if k==0 else tail[k-1]
        return [prev,tail[k],0,0],[1-t,t,0,0]
    rows=[.16,.29,.42]
    k=min(1,max(0,int(np.searchsorted(rows,f,side="right")-1)))
    q=float(np.clip((f-rows[k])/(rows[k+1]-rows[k]),0,1))
    b0,b1=wings[side,k],wings[side,k+1]
    # Disk center remains stable; smooth span influence with fore-aft phase.
    s=max(0,min(1,(fraction-.12)/.35))
    t=max(0,min(1,(fraction-.47)/.42))
    if fraction<.47:return [1,b0[0],b1[0],0],[1-s,s*(1-q),s*q,0]
    return [b0[0],b0[1],b1[0],b1[1]],[(1-q)*(1-t),(1-q)*t,q*(1-t),q*t]

def mesh(top,side,profile,wings,tail,lod):
    dm,db,*_=top;sm,sb,*_=side
    n,m=(132,14) if lod=="pc" else (80,9)
    xs=np.linspace(db[0]+1,db[2]-1,n);length=db[2]-db[0]
    fractions=(xs-db[0])/length
    low,high=columns(dm,db,xs)
    center=float((db[1]+db[3])/2)
    slo,shi=columns(sm,sb,sb[0]+fractions*(sb[2]-sb[0]))
    # Dorsal controls plan outline; side controls height. Different generated
    # panel scales are normalized by measured nose-tail extent independently.
    thick=(shi-slo)/(sb[2]-sb[0])
    p=[];uv=[];ji=[];we=[];tri=[]
    for half in range(2):
        sign=1 if half==0 else -1
        offset=len(p)
        for i,(f,x) in enumerate(zip(fractions,xs)):
            # Closed cross-section with a thicker central disk and thin flexible
            # pectoral edges. The actual underside is inferred, not observed.
            mid=(low[i]+high[i])/2;rad=max(.6,(high[i]-low[i])/2)
            for k in range(m+1):
                ang=math.pi*k/m
                c=math.cos(ang);src_y=mid+rad*c
                span=(src_y-center)/length
                dome=max(0.,math.sin(ang))
                bulge=.28+.72*math.exp(-((c/.43)**2))
                y=sign*max(.0006,thick[i]*.50)*dome**.6*bulge
                if k in (0,m):y=0.
                p.append([span,y,.5-f])
                # Upper texture is direct source projection. Lower atlas is an
                # intentionally neutral observed-color approximation, no fake claim.
                uv.append([x/(dm.shape[1]-1), (src_y/(dm.shape[0]-1)+half)*.5])
                j,w=skin(float(f),"l" if span<0 else "r",abs(c),profile,wings,tail)
                ji.append(j);we.append(w)
        for i in range(n-1):
            for k in range(m):
                a=offset+i*(m+1)+k;b=a+m+1
                faces=[[a,b,a+1],[a+1,b,b+1]]
                tri.extend(faces if half==0 else [z[::-1] for z in faces])
    # Ring endpoint caps: duplicate UV seam vertices are welded for manifold
    # measures; center points use matching same geometric skin influence.
    for i in (0,n-1):
        ring=[i*(m+1)+k for k in range(m+1)]
        off=n*(m+1)
        ring += [off+i*(m+1)+k for k in range(m-1,0,-1)]
        cen=np.mean(np.array([p[k] for k in ring]),0)
        ci=len(p);p.append(cen.tolist());uv.append(uv[ring[0]]);ji.append(ji[ring[0]]);we.append(we[ring[0]])
        for a,b in zip(ring,ring[1:]+ring[:1]):tri.append([ci,a,b] if i==0 else [ci,b,a])
    p=np.asarray(p,dtype=np.float32);tri=np.asarray(tri,dtype=np.uint32)
    # Correct whole winding to positive outward volume.
    vol=float(np.einsum("ij,ij->i",p[tri[:,0]],np.cross(p[tri[:,1]],p[tri[:,2]])).sum()/6)
    if vol<0:tri=tri[:,::-1].copy()
    q=np.rint(p*1e7).astype(np.int64);_,inverse=np.unique(q,axis=0,return_inverse=True)
    t=inverse[tri];a=np.cross(p[tri[:,1]]-p[tri[:,0]],p[tri[:,2]]-p[tri[:,0]])
    normals=np.zeros((int(inverse.max())+1,3),dtype=np.float64)
    for k in range(3):np.add.at(normals,t[:,k],a)
    nn=np.linalg.norm(normals,axis=1)
    if np.any(nn<1e-11):raise ValueError("invalid mesh normals")
    normals=(normals/nn[:,None])[inverse]
    edges=np.sort(np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])),1)
    _,counts=np.unique(edges,axis=0,return_counts=True)
    deg=int(np.sum(np.linalg.norm(a,axis=1)<1e-12))
    boundary=int(np.sum(counts==1));nonmanifold=int(np.sum(counts>2))
    if boundary or nonmanifold or deg:raise ValueError(f"closed disk topology refused: boundary {boundary}, nonmanifold {nonmanifold}, degenerate {deg}")
    # Duplicate UV seam positions must deform identically; the texture seam
    # does not imply an open or split moving mesh.
    joints=np.asarray(ji);weights=np.asarray(we);groups={}
    for i,k in enumerate(inverse):groups.setdefault(int(k),[]).append(i)
    mismatch=0;seams=0
    for ids in groups.values():
        if len(ids)<2:continue
        seams+=len(ids)-1
        ref={int(k):float(w) for k,w in zip(joints[ids[0]],weights[ids[0]]) if w>1e-7}
        for i in ids[1:]:
            other={int(k):float(w) for k,w in zip(joints[i],weights[i]) if w>1e-7}
            if ref.keys()!=other.keys() or any(abs(ref[k]-other[k])>1e-7 for k in ref):mismatch+=1
    if mismatch:raise ValueError("deforming UV seam mismatch")
    return p,tri,normals,np.array(uv),joints,weights,{"triangles":len(tri),"welded_boundary_edges":boundary,"nonmanifold_edges":nonmanifold,"degenerate_faces":deg,"signed_volume":abs(vol),"uv_seam_duplicates":seams,"uv_seam_skin_mismatches":mismatch,"weight_sum_max_error":float(np.max(abs(weights.sum(1)-1)))}

def texture(rgb,top,front,out):
    dm,db,*_=top;fm,fb,*_=front
    nearest=distance_transform_edt(~dm,return_distances=False,return_indices=True)
    upper=rgb[nearest[0],nearest[1]]
    yy,xx=np.where(fm);cut=(yy>np.percentile(yy,65))&(np.abs(xx-np.median(xx))<.30*(fb[2]-fb[0]))
    color=np.median(rgb[yy[cut],xx[cut]],axis=0)
    # Use actual observed lower front color only; do not invent belly gills or
    # underside texture as if measured. Store provenance explicitly.
    lower=np.broadcast_to(color,upper.shape).astype(np.uint8).copy()
    atlas=Image.fromarray(np.concatenate([upper,lower],0),"RGB").resize((1024,2048),Image.Resampling.LANCZOS)
    p=out/"ray_skin.png";atlas.save(p);return p,color.tolist()

def motion(g,bones):
    for name,(dur,cycles,amp,turn,pitch,loop) in CLIPS.items():
        tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32)
        an={"name":name,"samplers":[],"channels":[]};ti=g.acc(tt,"SCALAR",5126,mm=True)
        for bi,(bone,pa,_) in enumerate(bones):
            arr=[]
            for time in tt/dur:
                z=float(time);wave=2*math.pi*cycles*z
                smooth=z*z*(3-2*z)
                envelope=(smooth if name=="Swim_Start" else 1-smooth if name=="Swim_Stop" else 1 if loop else math.sin(math.pi*z)**2)
                if bone.startswith("wing_"):
                    _,side,row,depth=bone.split("_");sign=-1 if side=="l" else 1
                    angle=sign*amp*(.60 if depth=="inner" else .83)*math.sin(wave-int(row)*.68-(0 if depth=="inner" else .60))*envelope
                    if not loop:angle+=turn*sign*.08*envelope
                    arr.append(quat_axis(angle,2))
                elif bone.startswith("tail"):
                    # Tail trails; primary lift comes from pectoral waves.
                    i=3 if bone=="tail" else int(bone.split("_")[1])
                    arr.append(quat_axis((.09+amp*.09)*math.sin(wave-i*.55-.5)*envelope + turn*.18*envelope,1))
                else:arr.append(quat_axis(pitch*math.sin(wave)*envelope,0))
            ai=g.acc(np.array(arr,dtype="<f4"),"VEC4",5126)
            an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"})
            an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
        g.j["animations"].append(an)

def produce(reference,out,species,lod):
    profile=PROFILES[species];actual=sha(reference)
    if actual!=profile["sha"]:raise ValueError("exact original reference mismatch")
    image=Image.open(reference)
    if image.mode!="RGB" or image.size!=(1254,1254):raise ValueError("source format mismatch")
    rgb=np.array(image);top,side,front=views(rgb)
    bones,wings,tail=make_bones(profile)
    p,t,n,uv,jo,we,m=mesh(top,side,profile,wings,tail,lod)
    if not np.isfinite(p).all() or np.max(abs(we.sum(1)-1))>1e-6:raise ValueError("invalid weights or geometry")
    out.mkdir(parents=True,exist_ok=False);tex,color=texture(rgb,top,front,out)
    g=GLB("Sea Ledger independent flat ray observed profile");j=g.j
    ti=g.tx(tex,"image/png")
    j["materials"]=[{"name":"Observed dorsal skin; unmeasured ventral approximation","pbrMetallicRoughness":{"baseColorTexture":{"index":ti},"metallicFactor":0,"roughnessFactor":.48}}]
    j["nodes"].append({"name":profile["key"],"children":[1]})
    for nme,pa,origin in bones:
        pos=np.asarray(origin)-(np.asarray(bones[pa][2]) if pa is not None else 0)
        j["nodes"].append({"name":nme,"translation":pos.tolist()})
    for i,(nme,pa,origin) in enumerate(bones):
        if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
    ib=np.tile(np.eye(4),(len(bones),1,1));ib[:,3,:3]=-np.asarray([b[2] for b in bones])
    j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
    att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(we.astype("<f4"),"VEC4",5126,34962)}
    j["meshes"].append({"name":"continuous ray disk and tail","primitives":[{"attributes":att,"indices":g.acc(t.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":0}]})
    j["nodes"].append({"name":"ray mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
    motion(g,bones)
    glb=out/(profile["key"]+"_original.glb");g.save(glb)
    receipt={"schema":"sea-ledger-flat-ray-producer-v1","species":species,"asset_key":profile["key"],"lod":lod,"source_reference_sha256":actual,"source_bytes":reference.stat().st_size,
        "panel_bounds":{"dorsal":top[1],"side":side[1],"front":front[1]},"geometry":m,"bone_count":len(bones),"clips":list(CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"texture":tex.name,"texture_sha256":sha(tex),
        "ventral_color_observed_front":color,"ventral_accuracy":"NOT_VERIFIED; underside texture/shape inferred only","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
    (out/"receipt.json").write_text(json.dumps(receipt,indent=2)+"\n");return receipt

def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=tuple(PROFILES),required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True)
    a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.species,a.lod)))
if __name__=="__main__":main()
