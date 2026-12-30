#!/usr/bin/env python3
"""Source-calibrated fusiform fish candidate family, independent of the eleven live fish.
Two independent raw images are SHA-bound; normalized scale alignment uses nose and
peduncle landmarks. Measured body cross sections are lofted; projecting fins have
source-traced outlines and separate bones. Hidden side and fin pose are inferred;
output is permanently review-only, no runtime writes or approval.
"""
import argparse, hashlib, json, math
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt, binary_fill_holes, map_coordinates
from scipy.interpolate import PchipInterpolator
from fish_gltf import GLB
from swim_motion import add_swim_clips

# View-space landmarks (x, dorsal edge, ventral edge); spans excluding fins.
# Where the side fin occludes body, interpolation is explicitly inferred.
PROFILES={
"barracuda":{
"hashes":("86c9d572912158e9ef6f5068446521c9bf2d64de9f491b42f8d97159c90f69e2","58bdfe1d28708728108f42f1fc1b082edde37b62c4ef5467e69f18c2e7158c41"),
"side":[(126,506,516),(200,479,544),(350,440,581),(550,407,603),(700,398,608),(950,402,607),(1200,412,600),(1420,438,569),(1550,452,551),(1660,450,562)],
"top":[(27,345,350),(100,322,371),(200,302,390),(300,294,400),(400,295,400),(600,297,399),(800,304,389),(1000,322,371),(1100,336,355)],
"side_fins":[("dorsal_1",[(751,403),(789,346),(832,284),(856,291),(877,305),(903,322),(937,401)]),("dorsal_2",[(1270,418),(1352,361),(1428,323),(1441,380),(1478,444)]),("anal",[(1282,592),(1350,645),(1420,690),(1440,629),(1470,574)]),("tail",[(1640,452),(1732,400),(1815,348),(1888,333),(1813,431),(1785,505),(1815,580),(1888,668),(1810,653),(1719,607),(1640,553)])],
"paired":[("pectoral",[(285,295),(312,246),(353,190),(377,168),(390,225),(379,271),(350,294)],[(285,399),(312,448),(353,504),(377,526),(390,469),(379,423),(350,400)])],
"pace":.92,"stiff":1.6},
"swordfish":{
"hashes":("c18476f64d4fa4f9897699b99a61b7973fb875d85b0cfb0299cefbe9aae6c924","6a718a88f719b1c3e05da3df9ca51d42744a941a998989af82bf3cacd0305665"),
"side":[(118,524,528),(300,513,534),(500,496,542),(650,448,587),(800,395,623),(1000,406,630),(1200,432,613),(1400,457,569),(1540,485,547),(1610,486,544)],
"top":[(40,324,329),(200,316,336),(320,303,349),(400,269,385),(510,250,404),(650,257,394),(800,274,377),(950,297,354),(1080,318,334)],
"side_fins":[("dorsal_1",[(754,404),(813,287),(909,214),(1000,180),(1030,183),(973,211),(925,280),(917,332),(934,365),(1002,406)]),("dorsal_2",[(1450,471),(1499,443),(1496,461),(1515,481)]),("anal",[(1250,604),(1354,680),(1336,640),(1368,582)]),("tail",[(1580,490),(1640,420),(1744,310),(1839,265),(1887,265),(1828,291),(1750,389),(1704,482),(1708,551),(1750,637),(1838,734),(1888,771),(1820,772),(1728,716),(1640,611),(1580,540)])],
"paired":[("pectoral",[(474,249),(480,174),(513,111),(569,66),(620,51),(581,95),(553,158),(546,249)],[(474,402),(480,477),(513,540),(569,585),(620,600),(581,556),(553,493),(546,402)])],
"pace":1.08,"stiff":2.4},
"flying_fish":{
"hashes":("6603135a6059787002cfed4788d6c32cccc70da0f084545e0b7f3e9081e7d24c","993471317fe4a3d0af40fa61df779a330ec5f05913416c858a9110052ea4e35e"),
"side":[(129,437,446),(200,380,501),(350,350,538),(500,340,547),(800,341,546),(1000,345,539),(1200,350,521),(1400,385,494),(1500,402,479),(1570,398,482)],
"top":[(51,417,424),(120,389,460),(220,366,477),(400,367,473),(600,374,468),(750,380,460),(900,396,447),(1000,408,434)],
"side_fins":[("dorsal_1",[(1195,355),(1270,290),(1355,242),(1363,304),(1375,350),(1405,389)]),("anal",[(1270,513),(1327,553),(1378,570),(1369,531),(1390,495)]),("tail",[(1535,407),(1627,359),(1730,301),(1809,278),(1760,340),(1692,397),(1633,442),(1692,505),(1803,617),(1872,682),(1778,650),(1625,548),(1535,480)])],
"paired":[("pectoral",[(220,367),(249,264),(341,178),(473,101),(610,45),(723,24),(737,35),(695,122),(592,254),(475,342),(341,371)],[(220,473),(249,576),(341,662),(473,739),(610,791),(723,809),(737,798),(695,711),(592,583),(475,495),(341,476)])],
"pace":.84,"stiff":1.8}}
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def foreground(im):
 bg=np.median(im[:32,:32].reshape(-1,3),0)
 return binary_fill_holes(np.max(np.abs(im-bg),2)>25/255)
def nearest_fill(im,mask):
 if mask.sum()<1000:raise ValueError("insufficient source pixels")
 i=distance_transform_edt(~mask,return_distances=False,return_indices=True)
 return im[i[0],i[1]]
def sample(im,x,y):
 return np.stack([map_coordinates(im[:,:,i],[y,x],order=1,mode="nearest") for i in range(3)],-1)
def project_polygon(points):
 # Ear clipping of nonconvex source-traced outline.
 pts=np.array(points,float);area=(pts[:,0]*np.roll(pts[:,1],-1)-pts[:,1]*np.roll(pts[:,0],-1)).sum()
 ids=list(range(len(pts)));tri=[]
 if area<0:ids.reverse()
 cross=lambda a,b,c:np.cross(b-a,c-a)
 while len(ids)>3:
  for k,b in enumerate(ids):
   a,c=ids[k-1],ids[(k+1)%len(ids)]
   if cross(pts[a],pts[b],pts[c])<=1e-7:continue
   if any(min(cross(pts[a],pts[b],pts[d]),cross(pts[b],pts[c],pts[d]),cross(pts[c],pts[a],pts[d]))>=-1e-7 for d in ids if d not in (a,b,c)):continue
   tri.append((a,b,c));ids.pop(k);break
  else:raise ValueError("invalid source outline")
 tri.append(tuple(ids));return np.array(tri,np.uint32)
def produce(species,side_path,top_path,out,lod,*,profile=None):
 p=PROFILES[species] if profile is None else profile;out=Path(out);out.mkdir(parents=True,exist_ok=False)
 if (sha(side_path),sha(top_path))!=p["hashes"]:raise ValueError("exact calibrated source mismatch")
 s=np.asarray(Image.open(side_path).convert("RGB"),float)/255;t=np.asarray(Image.open(top_path).convert("RGB"),float)/255
 if profile is None:
  if s.shape!=(1000,2000,3) or t.shape!=(1254,1254,3):raise ValueError("source dimensions changed")
  sm,tm=foreground(s),foreground(t);tm[850:]=False # front separately measured, not projected as dorsal
 else:
  if s.shape!=tuple(p["source_shape"]) or t.shape!=tuple(p["source_shape"]):raise ValueError("exact sheet dimensions changed")
  sx0,sy0,sx1,sy1=p["side_crop"];tx0,ty0,tx1,ty1=p["top_crop"]
  s=s[sy0:sy1,sx0:sx1];t=t[ty0:ty1,tx0:tx1];sm,tm=foreground(s),foreground(t)
  # Different panels can overlap only in unused margins. Restrict source texture
  # projection to observed body anchors and known traced fin polygons.
  side_keep=np.zeros(sm.shape,dtype=bool);top_keep=np.zeros(tm.shape,dtype=bool)
  from PIL import ImageDraw
  for keep,rows,polygons in ((side_keep,p["side"],[q for _,q in p["side_fins"]]+[q for _,q,_ in p.get("side_pairs",[])]),(top_keep,p["top"],[q for _,a,b in p["paired"] for q in (a,b)])):
   silhouette=Image.new("1",(keep.shape[1],keep.shape[0]));draw=ImageDraw.Draw(silhouette)
   draw.polygon([(x,a) for x,a,b in rows]+[(x,b) for x,a,b in rows[::-1]],fill=1)
   for polygon in polygons:draw.polygon(polygon,fill=1)
   keep[:]=np.asarray(silhouette)
  sm&=side_keep;tm&=top_keep
 sr,tr=np.array(p["side"]),np.array(p["top"])
 xu,xv=sr[0,0],sr[-1,0];tu,tv=tr[0,0],tr[-1,0]
 # Source profile validity: every measured landmark center must lie in its source silhouette.
 for rows,mask in ((sr,sm),(tr,tm)):
  for x,a,b in rows:
   if not mask[int((a+b)/2),int(x)]:raise ValueError("source landmark not foreground")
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
 for n,q,span in p.get("side_pairs",[]):
  x,y=q[0];pa=int(np.clip(np.searchsorted(xs,x),1,6))
  for sign in (-1,1):
   bones.append((n+("_l" if sign<0 else "_r"),pa,xyz(x,y,sign*width(x)*.55).tolist()))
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
   P.append(xyz(x,center(x)-(dn(x)-up(x))/2*np.cos(a),width(x)*np.sin(a)));U.append((i/(nx-1),j/(nt-1)));b,w=bind(x);J.append(b);A.append(w)
 for i in range(nx-1):
  for j in range(nt-1):
   a=i*nt+j;b=a+nt;T.extend([(a,b+1,b),(a,a+1,b+1)])
 for i,reverse in ((0,True),(nx-1,False)):
  x=np.linspace(xu,xv,nx)[i];cap=len(P);P.append(xyz(x,center(x),0));U.append((i/(nx-1),.5));b,w=bind(x);J.append(b);A.append(w)
  for j in range(nt-1):
   row=(cap,i*nt+j,i*nt+j+1);T.append(row[::-1] if reverse else row)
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
 for n,q,span in p.get("side_pairs",[]):
  # Source-visible side appendage, mirror depth inferred where dorsal hides it.
  # Exact side outline and texture, separate bilateral placement.
  x0,y0=q[0]
  for sign in (-1,1):
   name=n+("_l" if sign<0 else "_r");b=idb[name];P=[]
   for x,y in q:
    lateral=width(x0)*.55+span*min(1.,math.hypot(x-x0,y-y0)/max(1.,max(math.hypot(a-x0,c-y0) for a,c in q)))
    P.append(xyz(x,y,sign*lateral))
   part(name,P,project_polygon(q),[(x/s.shape[1],y/s.shape[0]) for x,y in q],[(b,0,0,0)]*len(q),[(1,0,0,0)]*len(q),1)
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
 result={"schema":"sea-ledger-fusiform-candidate-v1","species":species,"lod":lod,"source_side_sha256":sha(side_path),"source_supplement_sha256":sha(top_path),"glb":model.name,"glb_sha256":sha(model),"triangles":sum(len(k[2]) for k in parts),"bones":len(bones),"clips":list(clips),"meshes":1,"material_surfaces":3,"body_profile_anchor_count":len(sr)+len(tr),"status":"REVIEW_HOLD","reason":"hidden anatomy inferred; independent fin poses and front registration not established","native_render_verified":False,"visual_approval":False,"production_activation":False}
 (out/"receipt.json").write_text(json.dumps(result,indent=2)+"\n");return result
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--species",choices=PROFILES,required=True);a.add_argument("--side",type=Path,required=True);a.add_argument("--supplement",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);args=a.parse_args()
 root=Path(__file__).resolve().parents[2];out=args.output.resolve()
 if "assets" in out.parts or out.is_relative_to(root/"assets"):raise SystemExit("candidate scratch only")
 print(json.dumps(produce(args.species,args.side,args.supplement,out,args.lod)))
