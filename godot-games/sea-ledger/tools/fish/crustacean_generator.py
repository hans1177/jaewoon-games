#!/usr/bin/env python3
"""Exact source-bound clawed lobster candidate. No production activation.
The reference has four dorsal upper-side walking legs but five lower-side
roots. Use four homologous anatomical pairs, explicitly omit the unmatched
lower root. Other depth/underside inference remains REVIEW_HOLD.
"""
import argparse,hashlib,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from scipy.interpolate import PchipInterpolator
from fish_gltf import GLB
from swim_motion import quat_axis

SOURCE_SHA="6e3a05052fe263636c23973c651d6eee9ee55aef5ee378c185f8ebefb46e247a"
KEY="zoo_lobster";SCALE=.34/(1234-355)
# Exact dorsal observed joint tracks, cephalothorax paired stations; root637
# extra lower limb explicitly excluded. Axis is image x toward tail, y lateral.
LEGS={
"L":[[(567,260),(635,170),(589,124),(485,91)],[(680,253),(681,145),(632,91),(532,19)],[(729,257),(771,136),(749,82),(693,10)],[(774,269),(828,162),(875,75),(932,22)]],
"R":[[(573,469),(522,572),(462,628),(382,650)],[(675,475),(686,583),(654,645),(596,722)],[(727,468),(770,576),(766,652),(735,724)],[(779,455),(831,576),(882,630),(914,704)]]}
CLAWS={
"L":{"arm":[(518,277),(472,193),(437,129)],"palm":[(437,129),(375,162),(298,212)],"fixed":[(298,212),(193,207),(118,238),(75,290)],"finger":[(298,212),(244,273),(164,307),(100,293)],"r":(67,41)},
"R":{"arm":[(524,452),(454,504),(363,544)],"palm":[(363,544),(322,520),(260,498)],"fixed":[(260,498),(179,472),(111,446),(104,450)],"finger":[(260,498),(218,544),(160,544),(99,481)],"r":(53,28)}}
BODY=[(355,356,10,7),(384,355,39,22),(428,355,67,41),(510,355,91,61),(600,360,111,71),(690,362,102,68),(752,362,92,62),(775,362,78,55)]
ABDOMEN=[(760,818,91,52),(815,884,93,51),(879,944,88,47),(938,1003,79,42),(996,1060,73,39),(1054,1120,65,34)]
FAN=[[(1100,320),(1148,238),(1193,199),(1216,229)],[(1102,338),(1162,279),(1201,263),(1230,302)],[(1105,356),(1171,356),(1224,367),(1235,380)],[(1102,381),(1165,443),(1207,476),(1230,437)],[(1100,402),(1145,503),(1198,546),(1218,532)]]
ANT=[[(369,343),(302,340),(237,338),(161,332),(84,311),(15,271)],[(369,382),(303,389),(232,396),(154,416),(81,443),(16,477)]]
# Visible dorsal tooth landmarks (x,y, approximate observed radius in pixels).
# The independent side panel corroborates crusher rounded nodules vs small
# cutter teeth, but does not supply a second exact matched tooth count.
TEETH={
("L","fixed"):[(234,220,9),(209,225,10),(182,231,11),(147,245,10),(126,249,7),(108,259,4)],
("L","movable"):[(226,236,8),(198,250,10),(155,271,8),(126,286,5)],
("R","fixed"):[(132,461,3),(147,467,3),(160,472,4),(171,476,3),(181,480,3),(197,486,4),(215,491,3),(219,493,2),(231,495,2)],
("R","movable"):[(111,477,2),(123,482,2),(137,489,3),(147,493,4),(166,501,4),(179,503,3),(192,506,4),(200,508,2),(211,508,2),(222,510,3),(234,510,2),(245,509,2)]}
CLIPS={"Idle":(3.,True),"Walk":(1.4,True),"Antenna_Scan":(2.4,True),"Claw_Display":(2.,True),"Tail_Flex":(1.2,True),"Alert":(.8,False)}

def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
def pos(x,y,h):return np.array([(y-356)*SCALE,h*SCALE,(760-x)*SCALE],float)
def uv(p):return [(760-p[2]/SCALE)/1254,(356+p[0]/SCALE)/750]
def norm(v):return v/max(np.linalg.norm(v),1e-12)
class Build:
 def __init__(self,lod):
  self.lod=lod;self.bones=[("root",None,np.zeros(3))];self.parts=[];self.groups={};self.attachments=[];self.tooth_evidence=[]
 def bone(self,name,parent,origin):
  self.bones.append((name,parent,np.asarray(origin)));self.groups[name]=len(self.bones)-1;return len(self.bones)-1
 def loft(self,name,points,radii,depth,bone,steps=None,material=0):
  # Closed swept elliptical section, one welded pole each end. Adjacent rigid
  # segments overlap at joints; no false assertion of a single fused solid.
  if len(points)!=len(radii):raise ValueError("profile mismatch")
  pts=np.asarray(points);rad=np.asarray(radii);dep=np.asarray(depth)
  # Densify the observed profile, preserving exact endpoint and joint stations.
  # PCHIP avoids spline overshoot in radius/depth and smooths blocky claws/fan.
  q=np.r_[0,np.cumsum(np.linalg.norm(np.diff(pts,axis=0),axis=1))]
  if np.any(np.diff(q)<=1e-10):raise ValueError("duplicate profile station "+name)
  sub=3 if self.lod=="pc" else 2
  fine=np.concatenate([np.linspace(q[k],q[k+1],sub+1)[:-1] for k in range(len(q)-1)]+[q[-1:]])
  pts=PchipInterpolator(q,pts,axis=0)(fine);rad=np.maximum(0,PchipInterpolator(q,rad)(fine));dep=np.maximum(0,PchipInterpolator(q,dep)(fine))
  n=steps or (18 if self.lod=="pc" else 12);p=[pts[0]];f=[]
  for k in range(1,len(pts)-1):
   direction=norm(pts[min(k+1,len(pts)-1)]-pts[k-1]);cross=norm(np.cross(direction,np.array([0.,1.,0.])))
   if np.linalg.norm(cross)<.5:cross=np.array([1.,0.,0.])
   vert=norm(np.cross(cross,direction))
   for j in range(n):
    a=2*math.pi*j/n;p.append(pts[k]+cross*rad[k]*math.cos(a)+vert*dep[k]*math.sin(a))
  end=len(p);p.append(pts[-1]);R=len(pts)-2
  for j in range(n):
   z=(j+1)%n;f.append([0,1+z,1+j])
   for k in range(R-1):
    a=1+k*n+j;b=1+k*n+z;c=a+n;d=b+n;f.extend([[a,b,d],[a,d,c]])
   f.append([end,1+(R-1)*n+j,1+(R-1)*n+z])
  p=np.asarray(p);f=np.asarray(f);a=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]])
  v=np.sum(np.einsum("ij,ij->i",p[f[:,0]],np.cross(p[f[:,1]],p[f[:,2]])))/6
  if v<0:f=f[:,::-1].copy();a=-a
  no=np.zeros_like(p)
  for k in range(3):np.add.at(no,f[:,k],a)
  if np.any(np.linalg.norm(a,axis=1)<1e-14) or np.any(np.linalg.norm(no,axis=1)<1e-14):raise ValueError("degenerate "+name)
  no=np.asarray([norm(x) for x in no]);edge=np.sort(np.concatenate((f[:,[0,1]],f[:,[1,2]],f[:,[2,0]])),axis=1);_,ct=np.unique(edge,axis=0,return_counts=True)
  if np.any(ct!=2):raise ValueError("non-watertight "+name)
  self.parts.append((name,p,f,no,np.asarray([uv(x) for x in p]),bone,material))
 def path(self,name,track,heights,radius,depth,bone,material=0):
  pts=[pos(*xy,h) for xy,h in zip(track,heights)]
  # Pad observed endpoints with a small overlap at the shared joint; no
  # exaggerated detached spheres.
  if len(pts)==2:
   a,b=pts;d=norm(b-a);overlap=radius[0]*SCALE*.33
   pts=[a-d*overlap,a,a*.5+b*.5,b,b+d*overlap]
   radius=[0,radius[0],(radius[0]+radius[-1])*.5,radius[-1],0]
   depth=[0,depth[0],(depth[0]+depth[-1])*.5,depth[-1],0]
  else:
   a,b=pts[0],pts[-1];d=norm(pts[1]-a);e=norm(b-pts[-2]);pts=[a-d*radius[0]*SCALE*.25]+pts+[b+e*radius[-1]*SCALE*.25];radius=[0]+list(radius)+[0];depth=[0]+list(depth)+[0]
  self.loft(name,pts,np.asarray(radius)*SCALE,np.asarray(depth)*SCALE,bone,material=material)
 def body(self):
  bone=self.bone("carapace",0,pos(650,356,40))
  pts=[pos(x,y,58) for x,y,r,d in BODY];r=[v[2]*SCALE for v in BODY];d=[v[3]*SCALE for v in BODY]
  self.loft("cephalothorax",[pts[0]-np.array([0,0,-.001])]+pts+[pts[-1]-np.array([0,0,.002])],[0]+r+[0],[0]+d+[0],bone)
  parent=bone
  for i,(a,b,r,d) in enumerate(ABDOMEN):
   bb=self.bone("abdomen_"+str(i+1),parent,pos(a,356,55-i*2));parent=bb
   x=[a-4,a,a+(b-a)*.25,a+(b-a)*.64,b,b+3];profile=[0,.80,1,.98,.80,0]
   self.loft("overlapping abdominal plate "+str(i+1),[pos(xx,356,54-i*2) for xx in x],[r*z*SCALE for z in profile],[d*z*SCALE for z in profile],bb)
  for i,track in enumerate(FAN):
   bb=self.bone("fan_"+str(i),parent,pos(*track[0],36));self.path("tail fan paddle "+str(i),track,[36,32,28,27],[14,35,31,7],[5,5,4,2],bb)
  return bone
 def root_anchor(self,xy,height):
  # Actual shell sample, then move inward toward its local central axis to
  # provide measured overlap. Retain original source-root evidence.
  shell=self.parts[0][1];old=pos(*xy,height);query=pos(min(xy[0],770),xy[1],height)
  nearest=shell[np.argmin(np.linalg.norm(shell-query,axis=1))]
  axis=np.array([0.,58*SCALE,nearest[2]])
  inward=norm(axis-nearest);new=nearest+inward*(4*SCALE)
  self.attachments.append({"source_xy":xy,"old_nearest_vertex_distance_m":float(np.min(np.linalg.norm(shell-old,axis=1))),"anchor_offset_inward_m":float(np.linalg.norm(new-nearest)),"source_to_anchor_m":float(np.linalg.norm(old-new))})
  return (760-new[2]/SCALE,356+new[0]/SCALE),new[1]/SCALE
 @staticmethod
 def section(mesh,z):
  # Exact generated triangle/longitudinal plane intersection, so a mobile
  # station does not lose a tooth simply because its nearest vertex is sparse.
  p,f=mesh;edges=p[f[:,[0,1,1,2,2,0]]].reshape(-1,2,3)
  a,b=edges[:,0],edges[:,1];za=a[:,2]-z;zb=b[:,2]-z
  good=(za*zb<=0)&(np.abs(za-zb)>1e-10)
  t=za[good]/(za[good]-zb[good])
  return a[good]+(b[good]-a[good])*t[:,None]
 def claw_teeth(self,side,fixed,movable,fixed_bone,movable_bone,rgb):
  """Recover only witnessed individual nodules that physically fit the
  existing jaw gap. Anchors measured on actual candidate shell surfaces.
  Refuse unsupported source pixels and insufficient opposing-jaw clearance.
  """
  for which,own,other,bone,sign in (("fixed",fixed,movable,fixed_bone,1),("movable",movable,fixed,movable_bone,-1)):
   for k,(sx,sy,rad) in enumerate(TEETH[side,which]):
    row={"claw":side,"jaw":which,"source_xy":[sx,sy],"source_radius_px":rad}
    # Within annotated tooth patch, require original warm, non-background
    # pixels; use the closest such source pixel and retain exact coordinates.
    radius=max(2,int(rad*.55));a=rgb[sy-radius:sy+radius+1,sx-radius:sx+radius+1].astype(float)
    warm=(a[:,:,0]-a[:,:,2]>24)&(a[:,:,0]>100)&(a.mean(2)<220)
    yy,xx=np.where(warm)
    if not len(xx):
     row.update(status="HOLD_NO_VISIBLE_WARM_TOOTH_PIXEL");self.tooth_evidence.append(row);continue
    u=int(np.argmin((xx-radius)**2+(yy-radius)**2));tx=sx-radius+int(xx[u]);ty=sy-radius+int(yy[u])
    z=(760-sx)*SCALE
    # Choose inner surface point at source longitudinal station. Avoid
    # inventing a floating tooth when the opposite generated jaw overlaps.
    near=self.section(own,z)
    if len(near)<3:
     row.update(status="HOLD_NO_JAW_SURFACE");self.tooth_evidence.append(row);continue
    q=near[np.argmax(near[:,0]*sign)].copy()
    opposite=self.section(other,z)
    if not len(opposite):
     row.update(status="HOLD_NO_OPPOSING_JAW_EVIDENCE");self.tooth_evidence.append(row);continue
    gap=float(np.min(opposite[:,0]*sign)-q[0]*sign)
    protrusion=min(rad*SCALE*.78,gap*.36)
    if protrusion<.00045:
     row.update(status="HOLD_INSUFFICIENT_JAW_GAP",gap_m=gap);self.tooth_evidence.append(row);continue
    inward=np.array([sign,0.,0.]);base=q-inward*.00055
    pts=[base, q, q+inward*protrusion*.48,q+inward*protrusion]
    width=max(.00035,min(rad*SCALE*.78,protrusion*(1.0 if side=="L" else .76)))
    if side=="L":r=[0,width,width*.87,0];d=[0,width*.73,width*.68,0]
    else:r=[0,width,width*.42,0];d=[0,width*.70,width*.32,0]
    name=f"visible {side} {which} tooth {k+1}"
    self.loft(name,pts,r,d,bone,steps=10 if self.lod=="pc" else 7,material=2)
    name,pp,ff,nn,_,bi,ma=self.parts[-1]
    # Dedicated texture sample uses directly observed tooth texture instead
    # of projecting the newly protruding mesh onto the grey background.
    uvv=np.empty((len(pp),2),float)
    uvv[:,0]=(tx+np.clip(-(pp[:,2]-q[2])/SCALE,-radius*.6,radius*.6))/1254
    uvv[:,1]=(ty+np.clip((pp[:,1]-q[1])/SCALE,-radius*.6,radius*.6))/750
    self.parts[-1]=(name,pp,ff,nn,uvv,bi,ma)
    row.update(status="SOURCE_TOOTH_FIT",sample_xy=[tx,ty],gap_m=gap,protrusion_m=protrusion,anchor_m=q.tolist(),bone=self.bones[bone][0])
    self.tooth_evidence.append(row)
 def appendages(self,body,rgb):
  for side,tracks in LEGS.items():
   for i,track in enumerate(tracks):
    parent=body;root,h=self.root_anchor(track[0],40);track=[root]+track[1:];heights=[h,26,11,3]
    for k in range(3):
     a,b=track[k:k+2];bb=self.bone(f"leg_{side}{i+1}_{k+1}",parent,pos(*a,heights[k]));parent=bb
     rs=[(15,12),(12,8),(8,2)][k];self.path(f"walking leg {side}{i+1} segment{k+1}",[a,b],heights[k:k+2],rs,[v*.80 for v in rs],bb)
  for side,data in CLAWS.items():
   parent=body;arm=data["arm"];root,h=self.root_anchor(arm[0],36);arm=[root]+arm[1:];heights=[h,39,45]
   for k in range(2):
    bb=self.bone(f"claw_{side}_arm{k+1}",parent,pos(*arm[k],heights[k]));parent=bb
    self.path(f"claw {side} arm{k+1}",arm[k:k+2],heights[k:k+2],[30,26] if k==0 else [28,25],[20,18],bb)
   palm=data["palm"];bb=self.bone(f"claw_{side}_palm",parent,pos(*palm[0],45));pr,fr=data["r"]
   self.path("crusher palm" if side=="L" else "cutter palm",palm,[45,45,42],[30,pr,fr],[22,pr*.53,fr*.45],bb)
   self.path("fixed chela "+side,data["fixed"],[42,40,38,34],[fr,fr*.86,fr*.42,1.5],[fr*.43,fr*.40,fr*.2,1],bb);fixed=self.parts[-1][1:3]
   finger=data["finger"];fb=self.bone(f"claw_{side}_finger",bb,pos(*finger[0],42));self.path("movable chela "+side,finger,[42,40,37,34],[fr*.58,fr*.62,fr*.40,1.5],[fr*.38,fr*.35,fr*.2,1],fb);movable=self.parts[-1][1:3]
   self.claw_teeth(side,fixed,movable,bb,fb,rgb)
  for side,track in zip(("L","R"),ANT):
   parent=body
   for k in range(len(track)-1):
    a,b=track[k:k+2];height=40+k*4;bb=self.bone(f"antenna_{side}_{k+1}",parent,pos(*a,height));parent=bb
    radius=(max(1,6-k),max(.8,5-k));self.path("long antenna "+side+str(k+1),[a,b],[height,height+4],radius,[r*.9 for r in radius],bb)
  # Eyes and two short antennules, witnessed on dorsal.
  for side,y in (("L",312),("R",401)):
   bb=self.bone("eye_"+side,body,pos(418,y,66));self.path("eye "+side,[(410,y),(418,y),(426,y)],[66,69,66],[2,12,2],[2,11,2],bb,1)
   bb=self.bone("antennule_"+side,body,pos(373,343 if side=="L" else 373,43))
   self.path("short antennule "+side,[(373,343 if side=="L" else 373),(337,337 if side=="L" else 411),(286,366 if side=="L" else 459)],[43,45,49],[4,2,1],[3,2,1],bb)

def animations(g,bones):
 for clip,(duration,loop) in CLIPS.items():
  tt=np.linspace(0,duration,int(duration*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":clip,"samplers":[],"channels":[]}
  for i,(name,parent,origin) in enumerate(bones):
   if i==0:continue
   arr=[]
   for z in tt/duration:
    wave=2*math.pi*float(z);en=math.sin(math.pi*float(z))**2; angle=0.;axis=1
    if name.startswith("leg_"):
     side=1 if name[4]=="L" else -1;idx=int(name[5]);seg=int(name[-1]);phase=wave+math.pi*(idx+(side<0))
     angle=(.16 if seg==1 else .07)*math.sin(phase)*side if clip=="Walk" else .014*math.sin(phase)
     if seg>1:axis=2
    elif name.startswith("antenna_"):
     side=1 if name[8]=="L" else -1;idx=int(name[-1]);angle=side*(.13 if clip=="Antenna_Scan" else .055)*math.sin(wave-idx*.36)
    elif name.endswith("_finger"):
     angle=(.30 if clip=="Claw_Display" else .06)*(.5-.5*math.cos(wave))
    elif name.startswith("abdomen_"):
     axis=0;idx=int(name[-1]);angle=(.23 if clip=="Tail_Flex" else .018)*en*math.sin(wave-idx*.30)
    elif name.startswith("fan_"):
     angle=.04*math.sin(wave) if clip=="Tail_Flex" else .012*math.sin(wave)
    elif name.startswith("claw_") and clip=="Claw_Display":angle=.09*math.sin(wave)
    if not loop:angle*=en
    arr.append(quat_axis(angle,axis))
   ai=g.acc(np.asarray(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
def produce(reference,out,lod,*,repair_projection=True):
 if sha(reference)!=SOURCE_SHA:raise ValueError("exact source mismatch")
 im=Image.open(reference)
 if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("source mode")
 rgb=np.array(im)[:750];a=rgb.astype(float)/255
 # Original masks admitted neutral light edge pixels from the grey backdrop.
 # Reject just the measured neutral-bright contaminant, retaining actual warm
 # highlights/teeth. Replace only rejected/outside samples by nearest observed
 # accepted shell pixel, never colour-paint new imagery.
 oldmask=((a.max(2)-a.min(2))>.045)|(a.mean(2)<.53)
 suspect=(rgb.mean(2)>160)&(np.ptp(rgb.astype(float),axis=2)<35)
 mask=(oldmask&~suspect) if repair_projection else oldmask
 if mask.sum()<.15*mask.size:raise ValueError("shell texture coverage too low")
 near0=distance_transform_edt(~oldmask,return_distances=False,return_indices=True);oldtex=rgb[near0[0],near0[1]]
 distance,near=distance_transform_edt(~mask,return_indices=True);tex=rgb[near[0],near[1]]
 out.mkdir(parents=True,exist_ok=False);Image.fromarray(tex).save(out/"shell.png")
 b=Build(lod);body=b.body();b.appendages(body,rgb)
 # Quantify the same UV sample positions under old/new atlas mapping.
 coords=np.concatenate([u for name,p,f,n,u,bo,ma in b.parts if ma==0])
 xx=np.clip(np.rint(coords[:,0]*1254),0,1253).astype(int);yy=np.clip(np.rint(coords[:,1]*750),0,749).astype(int)
 before=oldtex[yy,xx].astype(float);after=tex[yy,xx].astype(float)
 is_suspect=lambda q:(q.mean(1)>160)&(np.ptp(q,axis=1)<35)
 repair={"operation_enabled":repair_projection,"source_detected_neutral_bright_pixels":int(np.sum(oldmask&suspect)),"source_rejected_neutral_bright_pixels":int(np.sum(oldmask&suspect)) if repair_projection else 0,"sample_vertices":len(xx),"neutral_bright_before":int(is_suspect(before).sum()),"neutral_bright_after":int(is_suspect(after).sum()),"source_remap_distance_px_p95":float(np.percentile(distance[yy,xx],95))}
 if repair["neutral_bright_after"]>repair["neutral_bright_before"]:raise ValueError("texture repair regression")
 g=GLB("Sea Ledger source-bound clawed lobster candidate");j=g.j;tx=g.tx(out/"shell.png","image/png")
 j["materials"]=[{"name":"Observed dorsal shell; inferred underside","pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":.55}},{"name":"Eyes","pbrMetallicRoughness":{"baseColorFactor":[.035,.024,.015,1],"metallicFactor":0,"roughnessFactor":.18}},{"name":"Observed tooth sample","pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":.48}}]
 j["nodes"]=[{"name":KEY,"children":[1]}]
 for name,pa,o in b.bones:j["nodes"].append({"name":name,"translation":(o-(b.bones[pa][2] if pa is not None else 0)).tolist()})
 for i,(name,pa,o) in enumerate(b.bones):
  if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(b.bones),1,1));ib[:,3,:3]=-np.asarray([x[2] for x in b.bones])
 j["skins"]=[{"joints":list(range(1,len(b.bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
 tris=0;prims=[]
 for mat in (0,1,2):
  pp=[];ff=[];nn=[];uvs=[];jo=[];we=[];offset=0
  for name,p,f,n,uvv,bone,material in b.parts:
   if material!=mat:continue
   pp.extend(p);ff.extend(f+offset);nn.extend(n);uvs.extend(uvv);jo.extend([[bone,0,0,0]]*len(p));we.extend([[1,0,0,0]]*len(p));offset+=len(p)
  if not pp:continue
  tris+=len(ff)
  att={"POSITION":g.acc(np.asarray(pp,dtype="<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(np.asarray(nn,dtype="<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(np.asarray(uvs,dtype="<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(np.asarray(jo,dtype="u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(np.asarray(we,dtype="<f4"),"VEC4",5126,34962)}
  prims.append({"attributes":att,"indices":g.acc(np.asarray(ff,dtype="<u4").ravel(),"SCALAR",5125,34963),"material":mat})
 j["meshes"]=[{"name":"articulated lobster parts","primitives":prims}];j["nodes"].append({"name":"lobster mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 animations(g,b.bones);glb=out/(KEY+"_original.glb");g.save(glb)
 doc={"schema":"sea-ledger-crustacean-candidate-v3","source_sha256":SOURCE_SHA,"asset_key":KEY,"lod":lod,"glb_sha256":sha(glb),"triangles":tris,"parts":len(b.parts),"bones":len(b.bones),"walking_pairs":4,"claws":2,"abdomen_segments":6,"fan_paddles":5,"long_antennae":2,"root_attachments":b.attachments,"texture_repair":repair,"teeth_evidence":b.tooth_evidence,"source_side_corroboration":"Side panel shows larger rounded crusher nodules and smaller cutter teeth; not used as exact repeated count.","individual_parts_watertight":True,"clips":list(CLIPS),"source_conflict":"Dorsal upper-side four walking roots; lower side five. Unmatched lower x637 omitted using four homologous root stations. Hidden depth and underside inferred.","visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(doc,indent=2)+"\n");return doc
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.lod)))
