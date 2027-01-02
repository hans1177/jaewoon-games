#!/usr/bin/env python3
"""Whale shark profile for the existing fusiform generator primitives.
Separate recipe identity preserves the three registered fusiform variants.
A single exact stacked source provides measured side, dorsal body and front mouth.
The contradictory dorsal tail is not used; oral cavity depth is inferred.
"""
import argparse, hashlib, json
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from fusiform_generator import sha, norm, foreground, nearest_fill, sample, project_polygon, GLB, add_swim_clips
PROFILES={"whale_shark":{
"hashes":("744f63d0eea322e9eff5ce7fdc21e03f007f470ca5896667c4564f03643e89f0","744f63d0eea322e9eff5ce7fdc21e03f007f470ca5896667c4564f03643e89f0"),
"stacked":True,"mouth":True,
"side":[(31,157,247),(55,148,258),(150,129,279),(270,108,291),(400,91,294),(520,93,281),(640,96,269),(770,124,251),(900,143,229),(1000,165,214),(1050,178,217)],
"top":[(40,151,301),(70,118,328),(180,106,348),(300,111,345),(400,122,321),(500,137,315),(650,153,292),(800,182,270),(950,202,247),(1050,208,243)],
"side_fins":[("dorsal_1",[(593,95),(635,75),(688,35),(736,21),(751,28),(758,94),(786,123),(758,125)]),("dorsal_2",[(858,145),(896,127),(913,123),(922,130),(925,154)]),("anal",[(857,230),(895,250),(920,252),(934,222)]),("tail",[(1010,168),(1060,142),(1110,101),(1184,47),(1235,25),(1228,47),(1170,144),(1132,216),(1141,270),(1152,342),(1151,361),(1140,363),(1100,331),(1047,269),(1008,215)])],
"paired":[("pectoral",[(288,110),(328,53),(372,19),(431,4),(475,5),(480,11),(459,37),(437,68),(437,102),(445,125)],[(288,346),(328,398),(372,429),(431,448),(475,450),(480,445),(459,419),(437,387),(437,356),(445,318)]),("pelvic",[(687,160),(722,149),(744,162),(733,185)],[(687,285),(722,294),(744,288),(733,267)])],
"pace":1.30,"stiff":2.25}}
def produce(species,side_path,top_path,out,lod):
 p=PROFILES[species];out=Path(out);out.mkdir(parents=True,exist_ok=False)
 if (sha(side_path),sha(top_path))!=p["hashes"]:raise ValueError("exact calibrated source mismatch")
 s=np.asarray(Image.open(side_path).convert("RGB"),float)/255;t=np.asarray(Image.open(top_path).convert("RGB"),float)/255
 front=None
 if p.get("stacked"):
  if s.shape!=(1254,1254,3) or t.shape!=(1254,1254,3):raise ValueError("stacked source dimensions changed")
  front=s[866:].copy();s=s[:388].copy();t=t[398:855].copy()
 else:
  if s.shape!=(1000,2000,3) or t.shape!=(1254,1254,3):raise ValueError("source dimensions changed")
 sm,tm=foreground(s),foreground(t)
 if not p.get("stacked"):tm[850:]=False # front separately measured, not projected as dorsal
 sr,tr=np.array(p["side"]),np.array(p["top"])
 xu,xv=sr[0,0],sr[-1,0];tu,tv=tr[0,0],tr[-1,0]
 # Source profile validity: every measured landmark center must lie in its source silhouette.
 for rows,mask in ((sr,sm),(tr,tm)):
  for x,a,b in rows:
   if not mask[int((a+b)/2),int(x)]:
    # A real visible gap is expected only at the exact first mouth cross section.
    if not (p.get("mouth") and rows is sr and x==xu and mask[int(a)+2,int(x)] and mask[int(b)-2,int(x)]):
     raise ValueError("source landmark not foreground")
 up,dn=(PchipInterpolator(sr[:,0],sr[:,i]) for i in (1,2))
 tl,br=(PchipInterpolator(tr[:,0],tr[:,i]) for i in (1,2))
 side_to_top=lambda x:tu+(x-xu)/(xv-xu)*(tv-tu)
 top_to_side=lambda x:xu+(x-tu)/(tv-tu)*(xv-xu)
 scale=1/(max(max(x for x,y in q) for n,q in p["side_fins"])-xu)
 mid=(sr[-1,1]+sr[-1,2])/2
 center=lambda x:(up(x)+dn(x))/2
 width=lambda x:(br(side_to_top(x))-tl(side_to_top(x)))/2*(xv-xu)/(tv-tu)
 xyz=lambda x,y,lateral:np.array([lateral*scale,(mid-y)*scale,(1000-x)*scale])
 # Body texture uses valid source pixels. Flying fish side fin overlaps body;
 # region under folded pectoral fin is reconstructed from adjacent valid scales.
 xg,yg=np.meshgrid(np.arange(s.shape[1]),np.arange(s.shape[0]))
 xx=np.clip(xg,xu,xv);bodymask=sm&(xg>=xu)&(xg<=xv)&(yg>=up(xx)+2)&(yg<=dn(xx)-2)
 if species=="flying_fish":bodymask &= ~((xg>405)&(xg<1210)&(yg>420+(xg-405)*.12))
 sidefill=nearest_fill(s,bodymask)
 tx,ty=np.meshgrid(np.arange(t.shape[1]),np.arange(t.shape[0]));xt=np.clip(tx,tu,tv)
 topfill=nearest_fill(t,tm&(tx>=tu)&(tx<=tv)&(ty>=tl(xt)+2)&(ty<=br(xt)-2))
 nx,nt,W,H=(65,25,1024,512) if lod=="pc" else (37,17,512,256)
 a=np.linspace(0,2*np.pi,H)[:,None]+np.zeros((H,W));x=np.linspace(xu,xv,W)[None,:]+np.zeros((H,W))
 sidecol=sample(sidefill,x,center(x)-(dn(x)-up(x))/2*np.cos(a)*.92)
 tx=side_to_top(x);topcol=sample(topfill,tx,(tl(tx)+br(tx))/2+(br(tx)-tl(tx))/2*np.sin(a)*.88)
 blend=np.clip((np.cos(a)-.60)/.40,0,1)[...,None];col=sidecol*(1-blend)+topcol*blend
 body_v=.94 if p.get("mouth") else 1.
 if p.get("mouth"):
  # Recessed mouth cavity tinted from the visible dark oral interior in front view.
  # Rear oral internals are unobserved, not modeled as anatomical gills.
  oral=front[230:283,490:760]
  patch=np.asarray(Image.fromarray(np.uint8(oral*255+.5)).resize((W,max(1,H-int(H*body_v)))),float)/255
  body=np.asarray(Image.fromarray(np.uint8(np.clip(col,0,1)*255+.5)).resize((W,int(H*body_v))),float)/255
  col=np.concatenate((body,patch),axis=0)
 Image.fromarray(np.uint8(np.clip(col,0,1)*255+.5)).save(out/"body.jpg",quality=90)
 Image.fromarray(np.uint8(nearest_fill(s,sm)*255+.5)).resize((W,H)).save(out/"side.jpg",quality=90)
 Image.fromarray(np.uint8(nearest_fill(t,tm)*255+.5)).resize((W,H)).save(out/"top.jpg",quality=90)
 bones=[("root",None,[0,0,0])]
 xs=np.linspace(xu+(xv-xu)*(.28 if species=="swordfish" else .12),xv,7)
 for i,(n,x) in enumerate(zip(("head","spine_1","spine_2","spine_3","spine_4","peduncle","tail"),xs)):
  bones.append((n,i,xyz(x,center(x),0).tolist()))
 for n,q in p["side_fins"]:
  if n!="tail":
   x,y=q[0];pa=int(np.clip(np.searchsorted(xs,x),1,6));bones.append((n,pa,xyz(x,y,0).tolist()))
 for n,q,r in p["paired"]:
  for sign,outline in ((-1,q),(1,r)):
   x,y=outline[0];sx=top_to_side(x);lat=sign*width(sx)*.85
   bones.append((n+("_l" if sign<0 else "_r"),2,xyz(sx,center(sx),lat).tolist()))
 idb={n:i for i,(n,_,__) in enumerate(bones)}
 def bind(x):
  j=int(np.clip(np.searchsorted(xs,x),1,6));f=float(np.clip((x-xs[j-1])/(xs[j]-xs[j-1]),0,1));return (j,j+1,0,0),(1-f,f,0,0)
 parts=[]
 def part(n,P,T,U,J,A,mat):
  P=np.asarray(P,float);T=np.asarray(T,np.uint32);N=np.zeros_like(P);F=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
  if np.any(np.linalg.norm(F,axis=1)<=1e-10):raise ValueError("degenerate geometry")
  for k in range(3):np.add.at(N,T[:,k],F)
  parts.append((n,P,T,norm(N),np.array(U),np.array(J),np.array(A),mat))
 P=[];U=[];J=[];A=[];T=[]
 for i,x in enumerate(np.linspace(xu,xv,nx)):
  for j in range(nt):
   a=j/(nt-1)*2*np.pi
   ca,sa=np.cos(a),np.sin(a)
   if p.get("mouth"):
    # Blunt flattened anterior section, tending to the standard ellipse rearward.
    power=0.67+0.33*min(1.,(x-xu)/max(1.,.25*(xv-xu)))
    ca=np.sign(ca)*abs(ca)**power;sa=np.sign(sa)*abs(sa)**power
   P.append(xyz(x,center(x)-(dn(x)-up(x))/2*ca,width(x)*sa));U.append((i/(nx-1),j/(nt-1)*body_v));b,w=bind(x);J.append(b);A.append(w)
 for i in range(nx-1):
  for j in range(nt-1):
   a=i*nt+j;b=a+nt;T.extend([(a,b+1,b),(a,a+1,b+1)])
 for i,reverse in ((0,True),(nx-1,False)):
  x=np.linspace(xu,xv,nx)[i];previous=i*nt
  if reverse and p.get("mouth"):
   # Two inset elliptical rings and recessed closure. This is a closed oriented
   # body with a real cavity rather than black paint on a flat face.
   rh=(dn(x)-up(x))/2;rw=width(x);yc=center(x)+.18*rh
   for depth,hh,ww in ((7,.43,.83),(65,.25,.49)):
    start=len(P)
    for j in range(nt):
     a=j/(nt-1)*2*np.pi
     P.append(xyz(x+depth,yc-rh*hh*np.cos(a),rw*ww*np.sin(a)));U.append((.5+.45*np.sin(a),.965));b,w=bind(x);J.append(b);A.append(w)
    for j in range(nt-1):
     aa=previous+j;bb=start+j;T.extend([(aa+1,aa,bb),(aa+1,bb,bb+1)])
    previous=start
   cap=len(P);P.append(xyz(x+80,yc,0));U.append((.5,.985));b,w=bind(x);J.append(b);A.append(w)
  else:
   cap=len(P);P.append(xyz(x,center(x),0));U.append((i/(nx-1),.5*body_v));b,w=bind(x);J.append(b);A.append(w)
  for j in range(nt-1):
   row=(cap,previous+j,previous+j+1);T.append(row[::-1] if reverse else row)
 part("body",P,T,U,J,A,0)
 # Explicit source-traced 2D fin outlines become articulated surfaces; thickness
 # and folded/extended pectorals are not asserted as a true scan.
 for n,q in p["side_fins"]:
  b=idb[n];P=[xyz(x,y,0) for x,y in q];part(n,P,project_polygon(q),[(x/s.shape[1],y/s.shape[0]) for x,y in q],[(b,0,0,0)]*len(q),[(1,0,0,0)]*len(q),1)
 for n,q,r in p["paired"]:
  for sign,outline in ((-1,q),(1,r)):
   name=n+("_l" if sign<0 else "_r");b=idb[name];P=[]
   for x,y in outline:
    sx=top_to_side(x);cx=(tl(x)+br(x))/2;lat=(y-cx)*(xv-xu)/(tv-tu);P.append(xyz(sx,center(sx)+abs(lat)*.12,lat))
   part(name,P,project_polygon(outline),[(x/t.shape[1],y/t.shape[0]) for x,y in outline],[(b,0,0,0)]*len(outline),[(1,0,0,0)]*len(outline),2)
 g=GLB("Sea Ledger source-calibrated fusiform family");j=g.j
 for n in ("body","side","top"):
  tex=g.tx(out/(n+".jpg"),"image/jpeg");j["materials"].append({"name":n,"doubleSided":n!="body","pbrMetallicRoughness":{"baseColorTexture":{"index":tex},"metallicFactor":0,"roughnessFactor":.47}})
 j["nodes"].append({"name":"zoo_"+species,"children":[1]})
 for n,pa,o in bones:j["nodes"].append({"name":n,"translation":(np.array(o)-(np.array(bones[pa][2]) if pa is not None else 0)).tolist()})
 for i,(_,pa,__) in enumerate(bones):
  if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(bones),1,1));ib[:,3,:3]=-np.array([o for _,__,o in bones])
 j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
 primitive=[]
 for mat in range(3):
  group=[k for k in parts if k[-1]==mat];offsets=np.cumsum([0]+[len(k[1]) for k in group[:-1]])
  P=np.concatenate([k[1] for k in group]);T=np.concatenate([k[2]+o for k,o in zip(group,offsets)])
  N,U,J,A=(np.concatenate([k[i] for k in group]) for i in (3,4,5,6))
  primitive.append({"attributes":{"POSITION":g.acc(P.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(N.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(U.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(J.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(A.astype("<f4"),"VEC4",5126,34962)},"indices":g.acc(T.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat})
 j["meshes"].append({"name":species,"primitives":primitive});j["nodes"].append({"name":"skinned_fish","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 clips={"Idle":(3,2,.10,0,0,True),"Idle_Look":(2,1,.12,.10,0,True),"Swim_Slow":(1.2,2,.25,0,0,True),"Swim_Fast":(.8,2,.41,0,0,True),"Swim_Start":(1,2,.32,0,0,False),"Swim_Stop":(1,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(1.2,2,.28,0,-.20,False),"Dive":(1.2,2,.28,0,.20,False)}
 clips={n:(round(v[0]*p["pace"],3),*v[1:]) for n,v in clips.items()};add_swim_clips(g,j,bones,clips,p["stiff"])
 model=out/("zoo_"+species+"_original.glb");g.save(model)
 result={"schema":"sea-ledger-fusiform-candidate-v1","species":species,"lod":lod,"source_side_sha256":sha(side_path),"source_supplement_sha256":sha(top_path),"glb":model.name,"glb_sha256":sha(model),"triangles":sum(len(k[2]) for k in parts),"bones":len(bones),"clips":list(clips),"meshes":1,"material_surfaces":3,"body_profile_anchor_count":len(sr)+len(tr),"status":"REVIEW_HOLD","reason":("open mouth visible; oral cavity depth inferred; dorsal tail contradictory; side tail used; native visual review pending" if p.get("mouth") else "hidden anatomy inferred; independent fin poses and front registration not established"),"native_render_verified":False,"visual_approval":False,"production_activation":False}
 (out/"receipt.json").write_text(json.dumps(result,indent=2)+"\n");return result
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=PROFILES,required=True);a.add_argument("--side",type=Path,required=True);a.add_argument("--supplement",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);args=a.parse_args()
 root=Path(__file__).resolve().parents[2];out=args.output.resolve()
 if "assets" in out.parts or out.is_relative_to(root/"assets"):raise SystemExit("candidate scratch only")
 print(json.dumps(produce(args.species,args.side,args.supplement,out,args.lod)))
