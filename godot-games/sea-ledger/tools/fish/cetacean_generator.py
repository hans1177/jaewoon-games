#!/usr/bin/env python3
"""Independent dolphin/cetacean candidate from exact three-view project original.
Observed body/fin landmarks, not universal image-to-3D. No surrogate fish,
external mesh or animation; no visual approval, runtime placement or taxonomy
claim. The source has no true ventral view and side flukes are off-angle.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator,CubicSpline
from scipy.ndimage import distance_transform_edt
from fish_gltf import GLB
from swim_motion import quat_axis

PROFILES={"dolphin":{"sha":"2f79c866fd89e07583a57d1e1514125ea7fcb82cecad48473663a0c76e262bf6","key":"zoo_dolphin"}}
# Explicit measured side landmarks in original 1254 square; interpolated body
# contour behind fin masks (bottom at x315–450, top x580–710) is authored, not
# blindly taken from full silhouette. Dorsal width likewise excludes flippers.
XS=np.array([18,35,60,90,120,160,210,260,315,380,450,520,580,640,710,790,880,960,1030,1095,1130,1150])
UP=np.array([258,240,231,217,180,151,128,114,103,95,88,86,88,102,121,142,172,195,215,231,238,244])
DN=np.array([267,275,274,272,272,275,282,290,298,307,313,316,313,308,299,286,281,281,275,267,261,253])
TX=np.array([35,60,90,120,160,210,260,315,380,450,520,580,640,710,790,880,960,1030,1095,1130,1150])
TL=np.array([623,612,606,597,573,556,547,536,527,520,518,524,534,550,567,586,601,609,616,620,623])
TR=np.array([634,646,651,659,680,699,708,720,728,732,733,729,721,707,693,676,660,647,638,633,630])
SIDE0=18.;SIDE_LENGTH=1216.;DORSAL0=34.;DORSAL_LENGTH=1200.
AXIAL=[.08,.27,.46,.63,.76,.86,.92]
CLIPS={"Idle":(3.,1,.048,0,0,True),"Idle_Look":(2.8,1,.07,.04,0,True),"Swim_Slow":(1.6,1,.28,0,0,True),"Swim_Fast":(.85,2,.43,0,0,True),"Swim_Start":(1.4,1,.28,0,0,False),"Swim_Stop":(1.5,1,.28,0,0,False),"Turn_L":(1.7,1,.24,.28,0,False),"Turn_R":(1.7,1,.24,-.28,0,False),"Feed":(2.,1,.12,0,.05,True),"Alert":(.8,1,.18,0,.08,False),"Flee_Start":(.7,1,.48,.1,0,False),"Surface":(1.8,1,.27,0,-.18,False),"Dive":(1.8,1,.27,0,.18,False)}
# Fin outlines from actual dorsal/body drawings. Closed profile root polygons
# deliberately enter the measured body envelope, not stand as floating pieces.
DORSAL=[(553,99),(586,76),(622,48),(664,22),(703,9),(721,10),(711,30),(701,54),(703,80),(721,103),(757,140),(705,126),(635,108),(585,104)]
PECTORAL=[(306,701),(321,729),(355,764),(396,796),(439,816),(474,820),(479,813),(454,784),(431,749),(402,722),(364,709)]
FLUKE_L=[(1052,619),(1077,594),(1100,558),(1134,514),(1171,488),(1210,471),(1225,473),(1210,493),(1201,534),(1203,577),(1197,609),(1186,626),(1140,635),(1092,637)]
FLUKE_R=[(1052,626),(1082,652),(1114,700),(1147,744),(1183,776),(1219,784),(1232,779),(1212,752),(1200,724),(1205,682),(1197,645),(1184,624),(1145,617),(1092,616)]

def sha(p): return hashlib.sha256(p.read_bytes()).hexdigest()
def panel_source(rgb):
    if rgb.shape!=(1254,1254,3):raise ValueError("expected original RGB square")
    # Three horizontal panels with explicit white gutter rows; keep exact raw.
    views=[(0,420),(430,836),(846,1254)];masks=[];bounds=[]
    for y0,y1 in views:
        d=rgb[y0:y1].astype(float)/255
        bg=np.median(np.concatenate([d[:5].reshape(-1,3),d[-5:].reshape(-1,3),d[:,:5].reshape(-1,3),d[:,-5:].reshape(-1,3)]),0)
        mask=np.max(abs(d-bg),2)>.10
        yy,xx=np.where(mask)
        if len(xx)<5000:raise ValueError("source silhouette too small")
        masks.append(mask);bounds.append([int(xx.min()),int(yy.min()+y0),int(xx.max()),int(yy.max()+y0)])
    if bounds[0][2]-bounds[0][0]<.8*1254 or bounds[1][2]-bounds[1][0]<.8*1254 or bounds[2][2]-bounds[2][0]<.25*1254:
        raise ValueError("three-view layout uncertain")
    # Exact visible edge anchor consistency, excluding fin-occluded authored priors.
    observed={"side_top":[0,1,2,3,4,5,6,7,8,9,10,11,15,16,17,18,19],
              "side_bottom":[0,1,2,3,4,5,6,7,11,12,13,14,15,16,17,18,19],
              "dorsal_top":[0,1,2,3,4,5,6,7,10,11,12,13,14,15,16,17],
              "dorsal_bottom":[0,1,2,3,4,5,6,7,10,11,12,13,14,15,16,17]}
    errors=[]
    for title,idxs in observed.items():
        side=title.startswith("side");upper=title.endswith("top")
        m=masks[0 if side else 1];off=0 if side else 430;xx=XS if side else TX
        ys=UP if side and upper else DN if side else TL if upper else TR
        for i in idxs:
            q=np.flatnonzero(m[:,xx[i]])
            if len(q):errors.append(abs(int(q[0] if upper else q[-1])+off-int(ys[i])))
    if not errors or max(errors)>8:raise ValueError("exact visible anchors differ from approved reference")
    return masks,bounds,{"visible_anchor_samples":len(errors),"visible_anchor_max_px":int(max(errors)),"fin_occluded_body_edges":"author interpolation, not measured full silhouette"}

def profiles():
    return [PchipInterpolator(XS/SIDE_LENGTH, y) for y in (UP,DN)]+[PchipInterpolator(TX/DORSAL_LENGTH,y) for y in (TL,TR)]
def values(u,pr):
    a,b,c,d=pr
    xs=SIDE0+u*SIDE_LENGTH;xd=DORSAL0+u*DORSAL_LENGTH
    return float(a(xs/SIDE_LENGTH)),float(b(xs/SIDE_LENGTH)),float(c(xd/DORSAL_LENGTH)),float(d(xd/DORSAL_LENGTH))
def body_params(u,pr):
    up,dn,tl,tr=values(u,pr)
    return (250-(up+dn)/2)/SIDE_LENGTH,max(.0007,(dn-up)/2/SIDE_LENGTH),max(.0007,(tr-tl)/2/DORSAL_LENGTH)
def compile_bones():
    bones=[("root",None,[0,0,0])]
    for i,f in enumerate(AXIAL):
        name=("head","body","spine_1","spine_2","peduncle","tail_base","tail")[i]
        bones.append((name,i,[0,0,.5-f]))
    bones += [("pectoral_l",2,[-.054,-.025,.5-.245]),("pectoral_r",2,[.054,-.025,.5-.245]),
              ("dorsal",3,[0,.08,.5-.48]),("fluke_l",7,[-.015,0,.5-.89]),("fluke_r",7,[.015,0,.5-.89])]
    return bones
def axial_skin(u):
    if u<=AXIAL[0]:return [1,0,0,0],[1.,0,0,0]
    i=min(len(AXIAL)-2,max(0,int(np.searchsorted(AXIAL,u)-1)))
    t=float(np.clip((u-AXIAL[i])/(AXIAL[i+1]-AXIAL[i]),0,1));t=t*t*(3-2*t)
    return [i+1,i+2,0,0],[1-t,t,0,0]

def closed_metrics(p,t,where):
    p=np.asarray(p,np.float32);t=np.asarray(t,np.uint32)
    area=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
    vol=float(np.einsum("ij,ij->i",p[t[:,0]],np.cross(p[t[:,1]],p[t[:,2]])).sum()/6)
    if vol<0:t=t[:,::-1].copy();area=-area;vol=-vol
    _,inv=np.unique(np.rint(p*1e7).astype(np.int64),axis=0,return_inverse=True)
    tv=inv[t];norm=np.zeros((int(inv.max())+1,3))
    for i in range(3):np.add.at(norm,tv[:,i],area)
    lengths=np.linalg.norm(norm,axis=1)
    if np.any(lengths<1e-12):raise ValueError(where+" zero normals")
    norm=(norm/lengths[:,None])[inv]
    edges=np.sort(np.concatenate([tv[:,[0,1]],tv[:,[1,2]],tv[:,[2,0]]]),1);_,ct=np.unique(edges,axis=0,return_counts=True)
    m={"triangles":len(t),"boundary_edges":int(np.sum(ct==1)),"nonmanifold_edges":int(np.sum(ct>2)),"degenerate_faces":int(np.sum(np.linalg.norm(area,axis=1)<1e-12)),"signed_volume":vol}
    if any(m[k] for k in ("boundary_edges","nonmanifold_edges","degenerate_faces")):raise ValueError(where+" topology "+str(m))
    return p,t,norm,m
def body(pr,lod,params=body_params,umax=(1150-SIDE0)/SIDE_LENGTH,skin=axial_skin):
    n,m=(126,28) if lod=="pc" else (76,18)
    us=np.linspace(.0008,umax-.0008,n)
    p=[];uv=[];jo=[];we=[];t=[]
    for u in us:
        yc,yr,xr=params(u,pr)
        for k in range(m+1):
            a=2*math.pi*k/m;ss=math.sin(a);cc=math.cos(a)
            if k==m:ss=0.;cc=1.
            p.append([xr*cc,yc+yr*ss,.5-u]);uv.append([u/umax,k/m]);j,w=skin(float(u));jo.append(j);we.append(w)
    for i in range(n-1):
        for k in range(m):
            a=i*(m+1)+k;b=a+m+1;t+= [[a,b,a+1],[a+1,b,b+1]]
    for i in (0,n-1):
        ring=[i*(m+1)+k for k in range(m)]
        c=np.mean(np.asarray([p[k] for k in ring]),0);ci=len(p);p.append(c.tolist());uv.append([us[i]/umax,.5]);j,w=skin(float(us[i]));jo.append(j);we.append(w)
        for a,b in zip(ring,ring[1:]+ring[:1]):t.append([ci,a,b] if i==0 else [ci,b,a])
    pos,tri,norm,metrics=closed_metrics(p,t,"body")
    # UV closing ring positions and joint weights exactly identical.
    metrics["uv_seam_skin_mismatch"]=sum(jo[i*(m+1)]!=jo[i*(m+1)+m] or we[i*(m+1)]!=we[i*(m+1)+m] for i in range(n))
    return pos,tri,norm,np.asarray(uv),np.asarray(jo),np.asarray(we),metrics
def inside(p,pr):
    u=.5-p[2]
    if not 0<=u<=(1150-SIDE0)/SIDE_LENGTH:return False
    yc,yr,xr=body_params(u,pr)
    return (p[0]/xr)**2+((p[1]-yc)/yr)**2<1.01
def outline(points,count):
    p=np.asarray(points,float);p=np.vstack([p,p[0]])
    ds=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1))];ds/=ds[-1]
    return CubicSpline(ds,p,axis=0,bc_type="periodic")(np.linspace(0,1,count,endpoint=False))
def fin(name,points,project,normal,thickness,bone,pr,lod,contains=inside,skin=axial_skin,root_span=(.053,.035)):
    m,rings=(48,4) if lod=="pc" else (28,3)
    border=outline(points,m);center=np.mean(border,0);normal=np.asarray(normal,float)
    p=[];uv=[];jo=[];we=[];t=[];idx={}
    # Thick rounded closed fin with a shared exact outer seam. Root footprint
    # intersects body; no detached pectoral or tail pieces accepted.
    edge=[]
    for k in range(m):
        q=border[k];edge.append(len(p));p.append(project(q).tolist());uv.append(q/1253);jo.append([bone,0,0,0]);we.append([1.,0,0,0])
    for sign in (1,-1):
        ci=len(p);p.append((project(center)+normal*sign*thickness).tolist());uv.append(center/1253);jo.append([bone,0,0,0]);we.append([1.,0,0,0]);last=[]
        for j in range(1,rings):
            frac=j/rings;cur=[]
            for q0 in border:
                q=center+(q0-center)*frac
                xyz=project(q)+normal*sign*thickness*math.sqrt(1-frac*frac)
                cur.append(len(p));p.append(xyz.tolist());uv.append(q/1253);jo.append([bone,0,0,0]);we.append([1.,0,0,0])
            if not last:
                for k in range(m):t.append([ci,cur[k],cur[(k+1)%m]] if sign==1 else [ci,cur[(k+1)%m],cur[k]])
            else:
                for k in range(m):
                    a,b=last[k],last[(k+1)%m];c,d=cur[k],cur[(k+1)%m]
                    pair=[[a,c,b],[b,c,d]];t.extend(pair if sign==1 else [z[::-1] for z in pair])
            last=cur
        for k in range(m):
            a,b=last[k],last[(k+1)%m];c,d=edge[k],edge[(k+1)%m]
            pair=[[a,c,b],[b,c,d]];t.extend(pair if sign==1 else [z[::-1] for z in pair])
    pos,tri,norm,metrics=closed_metrics(p,t,name)
    metrics["root_intersection_vertices"]=int(sum(contains(q,pr) for q in pos))
    if metrics["root_intersection_vertices"]<3:raise ValueError(name+" floating root footprint")
    # Skin root blend: anchored embedded vertices follow the body at their
    # longitudinal coordinate, outboard vertices interpolate to fin control.
    for i,q in enumerate(pos):
        if contains(q,pr):
            root_i,root_w=skin(float(.5-q[2]));jo[i]=root_i;we[i]=root_w
        elif bone in (8,9): # pectorals; feather root blending prevents hinge seam
            f=float(np.clip((abs(q[0])-root_span[0])/root_span[1],0,1));f=f*f*(3-2*f)
            jo[i]=[2,bone,0,0];we[i]=[1-f,f,0,0]
    return pos,tri,norm,np.asarray(uv),np.asarray(jo),np.asarray(we),metrics
def bake(rgb,pr,out):
    # Circumferential source-color projection. Mirror one observed side; blend
    # dorsal only near top. No unseen exact belly or blowhole claim.
    w,h=1024,512;umax=(1150-SIDE0)/SIDE_LENGTH
    yy,xx=np.mgrid[0:h,0:w];u=xx/(w-1)*umax;ang=yy/(h-1)*2*math.pi
    xs=SIDE0+u*SIDE_LENGTH;xd=DORSAL0+u*DORSAL_LENGTH
    up,dn,tl,tr=[f((xs if i<2 else xd)/(SIDE_LENGTH if i<2 else DORSAL_LENGTH)) for i,f in enumerate(pr)]
    sy=(up+dn)/2-(dn-up)/2*np.sin(ang);dy=(tl+tr)/2+(tr-tl)/2*np.cos(ang)
    def sample(im,x,y):return im[np.rint(y).astype(int).clip(0,1253),np.rint(x).astype(int).clip(0,1253)]
    a=sample(rgb,xs,sy);b=sample(rgb,xd,dy)
    alpha=np.clip((np.sin(ang)-.32)/.68,0,1)**2
    image=np.uint8(np.clip(a*(1-alpha[:,:,None])+b*alpha[:,:,None],0,255))
    p=out/"dolphin_body.png";Image.fromarray(image,"RGB").save(p)
    f=out/"dolphin_fins.png";Image.fromarray(rgb,"RGB").resize((1024,1024),Image.Resampling.LANCZOS).save(f)
    return p,f
def motion(g,bones,clips=CLIPS):
    for name,(dur,cycles,amp,turn,pitch,loop) in clips.items():
        tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);ti=g.acc(tt,"SCALAR",5126,mm=True)
        an={"name":name,"samplers":[],"channels":[]}
        for bi,(b,pa,_) in enumerate(bones):
            arr=[]
            for z0 in tt/dur:
                z=float(z0);smooth=z*z*(3-2*z);env=smooth if name=="Swim_Start" else 1-smooth if name=="Swim_Stop" else 1 if loop else math.sin(math.pi*z)**2
                wave=2*math.pi*cycles*z
                if 1<=bi<=7:
                    q=(bi-1)/6;angle=amp*q**1.85*math.sin(wave-q*1.55)*env
                    # Cetacean tail beat is dorso-ventral (X-axis flexion),
                    # not the side-to-side yaw of bony fish.
                    x=quat_axis(angle,0);y=quat_axis(turn*q*.16*env,1)
                    arr.append(quat_mul(y,x))
                elif b.startswith("pectoral"):
                    sign=-1 if b.endswith("_l") else 1
                    arr.append(quat_axis(sign*(.035+.10*amp)*math.sin(wave+.7)*env,2))
                elif b.startswith("fluke"):
                    arr.append(quat_axis(.08*amp*math.sin(wave-1.9)*env,0))
                elif b=="dorsal":arr.append(quat_axis(.012*math.sin(wave)*env,2))
                else:arr.append(quat_axis(pitch*math.sin(wave)*env,0))
            ai=g.acc(np.asarray(arr,dtype="<f4"),"VEC4",5126)
            an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"})
            an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
        g.j["animations"].append(an)
def quat_mul(a,b):
    av,aw=np.asarray(a[:3]),a[3];bv,bw=np.asarray(b[:3]),b[3]
    return np.r_[aw*bv+bw*av+np.cross(av,bv),aw*bw-np.dot(av,bv)]
def export_candidate(out,tex,fintex,profile,bones,body_mesh,fins,species,clips=CLIPS):
    g=GLB("Sea Ledger independent cetacean measured loft and horizontal flukes");j=g.j
    ti=g.tx(tex,"image/png");fi=g.tx(fintex,"image/png")
    j["materials"]=[{"name":species.title()+" observed side and dorsal countershading","pbrMetallicRoughness":{"baseColorTexture":{"index":ti},"metallicFactor":0,"roughnessFactor":.39}},{"name":"Observed fin projections","pbrMetallicRoughness":{"baseColorTexture":{"index":fi},"metallicFactor":0,"roughnessFactor":.43}}]
    j["nodes"].append({"name":profile["key"],"children":[1]})
    for name,pa,origin in bones:
        c=np.asarray(origin)-(np.asarray(bones[pa][2]) if pa is not None else 0)
        j["nodes"].append({"name":name,"translation":c.tolist()})
    for i,(_,pa,_) in enumerate(bones):
        if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
    inv=np.tile(np.eye(4),(len(bones),1,1));inv[:,3,:3]=-np.asarray([b[2] for b in bones])
    j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(inv.reshape(-1,16).astype("<f4"),"MAT4",5126)})
    prim=[];metrics={"body":body_mesh[-1],**{name:mesh[-1] for name,mesh in fins}}
    for mat,group in enumerate([[body_mesh],[m for _,m in fins]]):
        offsets=np.cumsum([0]+[len(m[0]) for m in group[:-1]])
        p=np.concatenate([m[0] for m in group]);t=np.concatenate([m[1]+o for m,o in zip(group,offsets)])
        n=np.concatenate([m[2] for m in group]);uv=np.concatenate([m[3] for m in group]);jo=np.concatenate([m[4] for m in group]);we=np.concatenate([m[5] for m in group])
        if not np.isfinite(p).all() or np.max(abs(we.sum(1)-1))>1e-6:raise ValueError("invalid weighted geometry")
        att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(uv.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(we.astype("<f4"),"VEC4",5126,34962)}
        prim.append({"attributes":att,"indices":g.acc(t.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat})
    j["meshes"].append({"name":"body and five attached anatomically distinct fins","primitives":prim})
    j["nodes"].append({"name":species+" mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
    motion(g,bones,clips);glb=out/(profile["key"]+"_original.glb");g.save(glb)
    return glb,metrics
def produce(reference,out,species,lod):
    profile=PROFILES[species]
    if sha(reference)!=profile["sha"]:raise ValueError("exact original source mismatch")
    im=Image.open(reference)
    if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("exact source format mismatch")
    rgb=np.asarray(im);masks,bounds,anchor=panel_source(rgb);pr=profiles();bones=compile_bones()
    body_mesh=body(pr,lod)
    def side_project(q):return np.array([0.,(250-q[1])/SIDE_LENGTH,.5-(q[0]-SIDE0)/SIDE_LENGTH])
    def pectoral_project(q,sign):
        u=(q[0]-DORSAL0)/DORSAL_LENGTH;x=sign*(q[1]-627)/DORSAL_LENGTH
        span=abs(x);f=float(np.clip((span-.055)/.065,0,1))
        # Bounded root inset after measured floating footprint; preserve outer
        # observed silhouette and move only the innermost attachment.
        x=sign*(span-.020*(1-f))
        span_f=float(np.clip((span-.045)/.125,0,1))
        # Side-observed swept/downward chord pitch: prevent the front view
        # from collapsing to a rod, without replacing the dorsal outline.
        y=.015-.105*span_f-.5*(u-.26)*(1-.35*span_f)
        return np.array([x,y,.5-u])
    def fluke_project(q):
        u=(q[0]-DORSAL0)/DORSAL_LENGTH;x=(q[1]-625)/DORSAL_LENGTH
        return np.array([x,-.002-.017*(abs(x)/.13)**1.6,.5-u])
    fins=[("dorsal",fin("dorsal",DORSAL,side_project,(1,0,0),.007,10,pr,lod)),
          ("pectoral_l",fin("pectoral_l",PECTORAL,lambda q:pectoral_project(q,-1),(0,1,0),.008,8,pr,lod)),
          ("pectoral_r",fin("pectoral_r",PECTORAL,lambda q:pectoral_project(q,1),(0,1,0),.008,9,pr,lod)),
          ("fluke_l",fin("fluke_l",FLUKE_L,fluke_project,(0,1,0),.009,11,pr,lod)),
          ("fluke_r",fin("fluke_r",FLUKE_R,fluke_project,(0,1,0),.009,12,pr,lod))]
    out.mkdir(parents=True,exist_ok=False);tex,fintex=bake(rgb,pr,out)
    glb,metrics=export_candidate(out,tex,fintex,profile,bones,body_mesh,fins,species)
    rec={"schema":"sea-ledger-cetacean-producer-v1","species":species,"asset_key":profile["key"],"source_sha256":sha(reference),"lod":lod,
         "panel_bounds":bounds,"measured_anchors":anchor,"geometry":metrics,"triangles":sum(m["triangles"] for m in metrics.values()),"bone_count":len(bones),
         "clips":list(CLIPS),"glb":glb.name,"glb_sha256":sha(glb),"textures":{"body":sha(tex),"fins":sha(fintex)},
         "measured_repair":"initial pectoral footprint did not intersect body; bounded inner root inset 0.020 body lengths. Actual front render revealed edge-on fins; added side-observed chord pitch, dorsal outer plan retained.",
         "anatomical_limit":"Side flukes angled; true horizontal fluke plan from dorsal. Full underside, hidden eye side, oral cavity and exact species not measured. Closed separate body/fin skins overlap roots; no single-solid print or interpenetration guarantee.",
         "status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False}
    (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
def main():
    p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=tuple(PROFILES),required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True)
    a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.species,a.lod)))
if __name__=="__main__":main()
