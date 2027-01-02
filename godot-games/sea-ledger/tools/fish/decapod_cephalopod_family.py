#!/usr/bin/env python3
"""Exact parent mantle/fin + parent-linked corrected visible 8+2 appendages.
Species-specific terminal rhomboid or continuous lateral ribbon fins.
No hidden root, scientific sucker count or organ anatomy inference."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt
import cetacean_generator as core
from aperture_carrier_family import ellipse,rigid
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(3.,1,.08,True),"Jet_Drift":(2.3,1,.18,True),"Jet_Pulse":(1.3,2,.24,True),"Jet_Start":(2.3,1,.18,False),"Jet_Stop":(2.3,1,.18,False),"Arm_Fan":(3.,1,.30,True),"Tentacle_Reach":(3.,1,.24,True),"Feed":(2.5,1,.20,True),"Turn_L":(2.,1,.18,False),"Turn_R":(2.,1,.18,False)}
def motion(g,bones,clips):
 for name,(dur,cyc,amp,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for i,(bone,pa,_) in enumerate(bones):
   rot=[]
   for t in tt:
    z=float(t/dur);sm=z*z*(3-2*z);env=sm if name=="Jet_Start" else 1-sm if name=="Jet_Stop" else 1. if loop else math.sin(math.pi*z)**2
    w=2*math.pi*cyc*z
    if bone=="root":q=core.quat_axis(amp*.30*math.sin(w)*env,0)
    elif bone=="mantle":q=core.quat_axis(amp*.12*math.sin(w+.3)*env,1)
    elif bone=="head":q=core.quat_axis(amp*.17*math.sin(w+.6)*env,0)
    elif bone.startswith("eye_"):q=core.quat_axis(amp*.12*math.sin(w+.5)*env,1)
    elif bone.startswith("fin_"):
     fields=bone.split("_");sign=-1 if fields[1]=="l" else 1;j=int(fields[2]);q=core.quat_axis(sign*amp*.72*math.sin(w-j*.85)*env,2)
    else:
     _,a,j=bone.split("_");a=int(a);j=int(j);sgn=-1 if a<=4 or a==9 else 1
     boost=(1.5 if name=="Tentacle_Reach" and a>=9 else 1.25 if name=="Arm_Fan" and a<=8 else 1.)
     turn=.09 if name=="Turn_L" else -.09 if name=="Turn_R" else 0.
     q=core.quat_mul(core.quat_axis(amp*boost*(.15+.045*j)*math.sin(w-j*.57+a*.37)*env,0),core.quat_axis((sgn*amp*boost*(.10+.04*j)*math.sin(w-j*.4+a*.31)+turn)*env,1))
    rot.append(q)
   idx=g.acc(np.asarray(rot,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":idx,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
class DecapodGLB(core.GLB):
 def save(self,path):
  self.j["asset"]["generator"]="Sea Ledger exact two-source decapod mantle and visible 8+2 appendage specialist"
  self.j["meshes"][0]["name"]="Parent mantle and species fins; eight articulated arms and two independent club-bearing tentacles"
  for i,m in enumerate(self.j["materials"]):
   m["name"]="Parent observed side/dorsal mantle" if i==0 else "Parent fins and corrected supplement tissue texture"
   m["pbrMetallicRoughness"]["roughnessFactor"]=.67
  super().save(path)
def tube(name,points,radii,lod,skin,uv,flatten):
 pts=[];tri=[];jo=[];we=[];uvs=[];K=12 if lod=="pc" else 8
 for i,(p,r) in enumerate(zip(points,radii)):
  d=points[min(i+1,len(points)-1)]-points[max(0,i-1)];d/=np.linalg.norm(d);a=np.cross(d,[0,1.,0]);a/=np.linalg.norm(a);b=np.cross(d,a)
  for angle in np.arange(K)*2*math.pi/K:
   q=p+a*r*math.cos(angle)+b*r*flatten[i]*math.sin(angle);pts.append(q);jo0,we0=skin(q,i);jo.append(jo0);we.append(we0);uvs.append(uv(q,p,a,r))
 for i in range(len(points)-1):
  for j in range(K):a=i*K+j;b=i*K+(j+1)%K;c=a+K;d=b+K;tri.extend([[a,c,b],[b,c,d]])
 for i in (0,len(points)-1):
  p=points[i];ci=len(pts);pts.append(p);j,w=skin(p,i);jo.append(j);we.append(w);uvs.append(uv(p,p,np.array([1.,0,0]),radii[i]))
  for j in range(K):a=i*K+j;b=i*K+(j+1)%K;tri.append([ci,a,b] if i==0 else [ci,b,a])
 po,tr,nn,met=core.closed_metrics(pts,tri,name);return po,tr,nn,np.asarray(uvs),np.asarray(jo),np.asarray(we),met
def produce(ref,supp,out,species,lod,profiles):
 d=json.loads(Path(profiles).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-8plus2-cephalopod-profiles-v1" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"] or sha(supp)!=p["supplement_sha256"] or Path(supp).stat().st_size!=p["supplement_bytes"]:raise ValueError("exact parent/supplement mismatch")
 im=Image.open(ref);sim=Image.open(supp)
 if any(x.mode!="RGB" or x.size!=(1254,1254) for x in (im,sim)):raise ValueError("source format")
 rgb=np.asarray(im);srgb=np.asarray(sim);side=p["side"];dorsal=p["dorsal"];sl=abs(side["head"]-side["tail"]);dl=abs(dorsal["head"]-dorsal["tail"]);a=np.asarray(p["mantle_stations"],float);pr=[PchipInterpolator(a[:,0],a[:,i]) for i in range(1,5)]
 def params(u):
  lo,hi,L,R=[float(q(u)) for q in pr];return (side["center"]-(lo+hi)/2)/sl,max(.002,(hi-lo)/2/sl),max(.002,(R-L)/2/dl)
 def mparams(u,p0):return params(1-u)
 def into_panel(q,view):
  u=q[2]+.5
  if view is side:return [view["tail"]+u*(view["head"]-view["tail"]),view["center"]-q[1]*sl]
  s=view["tail"]+u*(view["head"]-view["tail"]);t=view["center"]+q[0]*dl
  return [s,t] if view["axis"]=="x" else [t,s]
 def inside(q):
  u=q[2]+.5
  if not 0<=u<=1:return False
  yc,yr,xr=params(u);return (q[0]/xr)**2+((q[1]-yc)/yr)**2<=1.05
 def parent_uv(q):xy=into_panel(q,dorsal);return [xy[0]/2508.,xy[1]/1253.]
 def supuv(x,y):return [(1254+np.clip(x,0,1253))/2507.,np.clip(y,0,1253)/1253.]
 bones=[("root",None,[0,0,0]),("mantle",0,[0,0,0]),("head",1,p["head_center"])]
 hc=np.array(p["head_center"]);hr=np.array(p["head_radii"])
 def hinside(q):return np.linalg.norm((q-hc)/hr)<1.08
 for sign,name in ((-1,"eye_l"),(1,"eye_r")):
  q=list(p["eye_center"]);q[0]*=sign;bones.append((name,2,q))
 body=core.body(pr,lod,mparams,1.,lambda u:rigid(1)(None))
 # Actual observed parent mantle contour alone, not the ambiguous parent arms.
 fits={}
 for name,v in (("side",side),("dorsal",dorsal)):
  target=Image.new("1",(1254,1254));ImageDraw.Draw(target).polygon([tuple(q) for q in p[name+"_mantle_outline"]],fill=1);proj=Image.new("1",(1254,1254));draw=ImageDraw.Draw(proj)
  xy=np.array([into_panel(q,v) for q in body[0]])
  for face in body[1]:draw.polygon([tuple(x) for x in xy[face]],fill=1)
  x=np.asarray(target);y=np.asarray(proj);fits[name]=float((x&y).sum()/(x|y).sum())
 if min(fits.values())<.82:raise ValueError("parent mantle silhouette mismatch "+str(fits))
 models=[];fin_names=[];fin_metrics={}
 if p["fin_kind"]=="terminal_rhomboids":
  for sign,nm in ((-1,"left"),(1,"right")):
   name="fin_"+("l" if sign<0 else "r")+"_1";i=len(bones);bones.append((name,1,[sign*.07,0,-.30]))
   def proj(q):
    u=(q[1]-dorsal["tail"])/(dorsal["head"]-dorsal["tail"]);x=(q[0]-dorsal["center"])/dl;yc,yr,xr=params(float(np.clip(u,0,1)));return np.array([x,yc,-.5+u])
   m=core.fin(name,p["fin_polygons"][nm],proj,(0,1,0),.013,i,pr,lod,lambda q,p0:inside(q),lambda u:rigid(1)(None));uv=m[3].copy();uv[:,0]*=1253/2507.
   m=m[:3]+(uv,)+m[4:];models.append((name,m));fin_names.append(name);fin_metrics[name]=m[-1]["root_intersection_vertices"]
 else:
  f=np.array(p["fin_outer_stations"],float);outer=[PchipInterpolator(f[:,0],f[:,i]) for i in (1,2)]
  for sign,nm in ((-1,"l"),(1,"r")):
   ids=[]
   for j,u in enumerate(np.linspace(.06,.94,5)):
    yc,yr,xr=params(u);i=len(bones);name=f"fin_{nm}_{j+1}";bones.append((name,1,[sign*xr,yc,-.5+u]));ids.append(i);fin_names.append(name)
   us=np.linspace(.006,.994,90 if lod=="pc" else 54);K=12 if lod=="pc" else 8;pts=[];tr=[];joints=[];weights=[]
   for u in us:
    yc,yr,xr=params(u);edge=abs(float(outer[0 if sign<0 else 1](u))-dorsal["center"])/dl;inner=xr*.88;edge=max(edge,inner+.002)
    mid=(inner+edge)*.5;wid=(edge-inner)*.5
    for th in np.arange(K)*2*np.pi/K:
     q=[sign*(mid+wid*math.cos(th)),yc+max(.0013,.013*math.sin(math.pi*u))*math.sin(th),-.5+u];pts.append(q)
     if inside(q):joints.append([1,0,0,0]);weights.append([1.,0.,0.,0.])
     else:
      v=u*4;j=min(int(v),3);ff=v-j;joints.append([ids[j],ids[j+1],0,0]);weights.append([1-ff,ff,0.,0.])
   for i in range(len(us)-1):
    for k in range(K):a0=i*K+k;b=i*K+(k+1)%K;c=a0+K;dd=b+K;tr.extend([[a0,c,b],[b,c,dd]])
   for i in (0,len(us)-1):
    ci=len(pts);pts.append(np.mean(pts[i*K:(i+1)*K],0));joints.append([1,0,0,0]);weights.append([1.,0.,0.,0.])
    for k in range(K):a0=i*K+k;b=i*K+(k+1)%K;tr.append([ci,a0,b] if i==0 else [ci,b,a0])
   po,t,no,me=core.closed_metrics(pts,tr,"ribbon_"+nm);contacts=int(sum(inside(q) for q in po))
   if contacts<10:raise ValueError("lateral ribbon detached")
   m=(po,t,no,np.asarray([parent_uv(q) for q in po]),np.asarray(joints),np.asarray(weights),me);models.append(("ribbon_"+nm,m));fin_metrics["ribbon_"+nm]=contacts
 # Measure complete mantle+species fin projection against exact parent
 # dorsal foreground in the independent mantle region (exclude head/arms).
 for_view=Image.new("1",(1254,1254));df=ImageDraw.Draw(for_view)
 for m in [body]+[m for _,m in models]:
  xy=np.asarray([into_panel(q,dorsal) for q in m[0]])
  for face in m[1]:df.polygon([tuple(v) for v in xy[face]],fill=1)
 parent_fg=rgb.astype(float).max(2)-rgb.astype(float).min(2)>9
 if species=="squid_giant":roi=(slice(0,286),slice(1010,1180))
 else:roi=(slice(0,535),slice(560,1235))
 a0=parent_fg[roi];b0=np.asarray(for_view)[roi];fin_fit=float((a0&b0).sum()/(a0|b0).sum())
 if fin_fit<.70:raise ValueError("parent body and fin silhouette insufficient "+str(fin_fit))
 # Externally witnessed actual head/paired eyes projected from supplement.
 hrect=p["supp_head_rect"]
 def head_uv(q):
  x=hrect[0]+(q[0]-hc[0]+hr[0])/(2*hr[0])*(hrect[2]-hrect[0]);y=hrect[1]+(q[2]-hc[2]+hr[2])/(2*hr[2])*(hrect[3]-hrect[1]);return supuv(x,y)
 models.append(("head",ellipse("head",hc,hr,lod,2,head_uv)))
 for i in (3,4):
  center=np.array(bones[i][2]);er=np.array(p["eye_radii"]);sx0,sy0=p["supp_eyes"][i-3]
  def eyeuv(q):return supuv(sx0+(q[0]-center[0])/er[0]*15,sy0+(q[2]-center[2])/er[2]*21)
  if species=="cuttlefish":
   def eyeuv(q):return supuv(sx0+(q[0]-center[0])/er[0]*31,sy0+(q[2]-center[2])/er[2]*40)
  models.append((bones[i][0],ellipse(bones[i][0],center,er,lod,i,eyeuv)))
 # Corrected supplement supplies only appendage outlines. Preserve exact
 # visible eight short and two club tips; depth at overlapping roots inferred.
 sx,sy=p["supplement_center"];scale=p["supplement_scale"];xf=p["arm_lateral_scale"]/scale;zf=p["arm_forward_scale"]/scale;zroot=p["arm_z_root"]
 def to_world(x,y,depth):return [(x-sx)*xf,depth,zroot+(y-sy)*zf]
 def arm_screen(q):return np.array([sx+q[0]/xf,sy+(q[2]-zroot)/zf])
 color=srgb.astype(float);fg=color.max(2)-color.min(2)>9;fg[:int(sy-35)]=False
 distance=distance_transform_edt(fg);outside=distance_transform_edt(~fg)
 endpoints=[];arms=[];arm_models=[];max_short=0.;min_club=999.;club_ratios=[]
 if len(p["arms"])!=10 or sum(a["kind"]=="club" for a in p["arms"])!=2:raise ValueError("corrected source must select 8+2")
 for idx,arm in enumerate(p["arms"]):
  name=f"arm_{idx+1}";isclub=arm["kind"]=="club";xy=np.array(arm["path"],float)
  ds=np.r_[0,np.cumsum(np.linalg.norm(np.diff(xy,axis=0),axis=1))];count=max(18,int(ds[-1]/(9 if lod=="pc" else 15)));t=np.linspace(0,ds[-1],count)
  raw=np.c_[PchipInterpolator(ds,xy[:,0])(t),PchipInterpolator(ds,xy[:,1])(t)];pix=np.rint(raw).astype(int).clip(0,1253);err=outside[pix[:,1],pix[:,0]]
  if np.mean(err<=12)<.84:raise ValueError("observed arm trace insufficient "+name)
  observed=[];radius=[];clip_start=p["club_start_y"];max_r=30 if species=="cuttlefish" else 21
  for i,(x,y) in enumerate(pix):
   # Small local centreline refinement against the exact source silhouette.
   xa,xb=max(0,x-12),min(1254,x+13);ya,yb=max(0,y-12),min(1254,y+13);Y,X=np.mgrid[ya:yb,xa:xb];score=distance[ya:yb,xa:xb]-.43*np.hypot(X-x,Y-y)
   ix=np.unravel_index(np.argmax(score),score.shape);px,py=float(X[ix]),float(Y[ix]);r=float(distance[int(py),int(px)])
   if i in (0,len(pix)-1):px,py=raw[i]
   else:px,py=.78*np.array([px,py])+.22*raw[i]
   cap=(45 if species=="cuttlefish" else 39) if isclub and py>=clip_start else (14 if isclub else max_r)
   radius.append(float(np.clip(r,.8,cap)));observed.append([px,py])
  observed=np.array(observed);r=np.asarray(radius);r=np.convolve(np.pad(r,(1,1),mode="edge"),[.25,.5,.25],mode="valid");r[-1]=.9;r[0]=min(r[0],max_r*.75)
  depth_index=(idx%4)-1.5 if idx<8 else 0.;depth_scale=p["arm_depth_envelope"]*depth_index/1.5
  a0=np.linspace(0,1,len(observed));ys=depth_scale*(.35+.65*np.sin(np.pi*a0/2))
  pts=np.array([to_world(x,y,yy) for (x,y),yy in zip(observed,ys)]);pts[0]=hc+(pts[0]-hc)*.48
  num=7 if isclub else 5;cuts=np.rint(np.linspace(0,len(pts)-1,num+1)).astype(int);ids=[];parent=2
  for seg in range(num):i=len(bones);ids.append(i);bones.append((f"arm_{idx+1}_{seg+1}",parent,pts[cuts[seg]].tolist()));parent=i
  rr=r*math.sqrt(xf*zf)*1.08;flatten=np.where((observed[:,1]>=clip_start)&isclub,.42,.79)
  def skin(q,j):
   z=np.interp(j,cuts,np.arange(num+1));k=min(int(z),num-1);f=float(np.clip(z-k,0,1));return [ids[k],ids[min(k+1,num-1)],0,0],[1-f,f,0.,0.]
  def auv(q,center,axis,rad):
   # Witnessed ventral texture; opposite side samples only the nearby
   # observed pigmented arm edge, not duplicated sucker columns.
   qq=q if q[1]<=center[1] else center+axis*rad*.90
   x,y=arm_screen(qq);return supuv(x,y)
  m=tube(name,pts,rr,lod,skin,auv,flatten);contacts=int(sum(hinside(q) for q in m[0]))
  if contacts<3:raise ValueError("observed appendage root floating "+name)
  end=xy[-1];endpoints.append(end);reach=float(np.linalg.norm(pts[-1]-pts[0]));tiperr=float(outside[int(round(end[1])),int(round(end[0]))])
  if tiperr>12:raise ValueError("corrected tip missing")
  if isclub:
   stem=r[(observed[:,1]>sy+60)&(observed[:,1]<clip_start-40)];club=r[observed[:,1]>=clip_start];ratio=float(np.max(club)/max(1,np.median(stem)));club_ratios.append(ratio);min_club=min(min_club,reach)
  else:max_short=max(max_short,reach)
  models.append((name,m));arm_models.append(m);arms.append({"arm":idx+1,"kind":arm["kind"],"tip_xy":end.tolist(),"source_support_within12px":float(np.mean(err<=12)),"tip_distance_px":tiperr,"root_contact_vertices":contacts,"reach_m":reach})
 endpoints=np.array(endpoints);mind=min(np.linalg.norm(endpoints[i]-endpoints[j]) for i in range(10) for j in range(i+1,10))
 if mind<15 or min(club_ratios)<1.9 or min_club<max_short*1.25:raise ValueError("corrected distinct tipped arms and elongated clubs refused "+str([mind,club_ratios,min_club,max_short]))
 # Compare actual assembled projected silhouettes against corrected source
 # in the distal area, excluding merged head/root ambiguity.
 q=Image.new("1",(1254,1254));draw=ImageDraw.Draw(q)
 for m in arm_models:
  xy=np.asarray([arm_screen(v) for v in m[0]])
  for face in m[1]:draw.polygon([tuple(v) for v in xy[face]],fill=1)
 cut=int(sy+40);rendered=np.asarray(q)[cut:];observed=fg[cut:];fit=float((rendered&observed).sum()/(rendered|observed).sum())
 if fit<.68:raise ValueError("corrected appendage projected silhouette insufficient "+str(fit))
 out.mkdir(parents=True,exist_ok=False)
 # Two material maps: parent side/dorsal circumferential mantle and a
 # parent/supplement atlas for fins/exposed anatomy.
 yy,xx=np.mgrid[:512,:1024];u=1-xx/1023.;ang=yy/511.*2*np.pi;lo,hi,L,R=[q(u) for q in pr];sx0=side["tail"]+u*(side["head"]-side["tail"]);sy0=(lo+hi)/2-(hi-lo)/2*np.sin(ang)
 dx=dorsal["tail"]+u*(dorsal["head"]-dorsal["tail"]);dy=(L+R)/2+(R-L)/2*np.cos(ang)
 def sample(x,y):return rgb[np.rint(y).astype(int).clip(0,1253),np.rint(x).astype(int).clip(0,1253)]
 sidepixels=sample(sx0,sy0);dorsalpixels=sample(dx,dy) if dorsal["axis"]=="x" else sample(dy,dx);blend=np.clip((np.sin(ang)-.28)/.72,0,1)**2
 tex=out/"parent_mantle.png";Image.fromarray(np.uint8(sidepixels*(1-blend[:,:,None])+dorsalpixels*blend[:,:,None])).save(tex)
 ft=out/"parent_supplement_atlas.png";atlas=Image.new("RGB",(2508,1254));atlas.paste(im,(0,0));atlas.paste(sim,(1254,0));atlas.save(ft)
 old_m,old_g=core.motion,core.GLB;core.motion=motion;core.GLB=DecapodGLB
 try:glb,metrics=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,body,models,species,CLIPS)
 finally:core.motion,core.GLB=old_m,old_g
 rec={"schema":"sea-ledger-8plus2-cephalopod-producer-v1","species":species,"asset_key":p["key"],"source_sha256":sha(ref),"supplement_sha256":sha(supp),"profile_sha256":sha(profiles),"lod":lod,"geometry":metrics,"triangles":sum(x["triangles"] for x in metrics.values()),"bone_count":len(bones),"clips":list(CLIPS),"parent_mantle_outline_iou":fits,"fin_kind":p["fin_kind"],"parent_dorsal_mantle_fin_iou":fin_fit,"fin_root_contact_vertices":fin_metrics,"visible_short_arms":8,"visible_feeding_clubs":2,"distinct_tip_min_distance_px":float(mind),"arm_metrics":arms,"appendage_projection_iou":fit,"club_width_to_stem_ratios":club_ratios,"long_club_to_short_reach_ratio":min_club/max_short,"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"source_limitations":p["limitations"]}
 (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--supplement",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",choices=("squid_giant","cuttlefish"),required=True);q=a.parse_args();print(json.dumps(produce(q.reference,q.supplement,q.output,q.species,q.lod,q.profiles)))
