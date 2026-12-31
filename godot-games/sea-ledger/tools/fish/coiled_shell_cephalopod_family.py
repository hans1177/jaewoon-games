#!/usr/bin/env python3
"""Exact-source external coiled-shell cephalopod. Observed selected tentacles,
hood, paired eyes, open aperture; no hidden chambers or invented arm count."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import distance_transform_edt
import cetacean_generator as core
from aperture_carrier_family import ellipse,rigid
from marine_iguana_family import mesh_tube
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(4.,1,.09,True),"Jet_Drift":(3.,1,.16,True),"Jet_Pulse":(2.,1,.24,True),"Jet_Start":(3.,1,.16,False),"Jet_Stop":(3.,1,.16,False),"Tentacle_Reach":(3.,1,.31,True),"Feed":(3.,1,.24,True),"Turn_L":(2.5,1,.20,False),"Turn_R":(2.5,1,.20,False)}
def motion(g,bones,clips):
 for name,(dur,cyc,amp,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for i,(bone,pa,_) in enumerate(bones):
   rot=[]
   for t in tt:
    z=float(t/dur);smooth=z*z*(3-2*z);env=smooth if name=="Jet_Start" else 1-smooth if name=="Jet_Stop" else 1. if loop else math.sin(math.pi*z)**2
    w=2*math.pi*cyc*z
    if bone=="root":q=core.quat_axis(amp*.24*math.sin(w)*env,0)
    elif bone=="shell":q=core.quat_axis(amp*.11*math.sin(w+.5)*env,2)
    elif bone=="head":q=core.quat_axis(amp*.15*math.sin(w+.2)*env,0)
    elif bone=="hood":q=core.quat_axis(amp*.33*math.sin(w+.3)*env,0)
    elif bone.startswith("eye_"):q=core.quat_axis(amp*.20*math.sin(w+.5)*env,1)
    else:
     seq=(i-6)//5;seg=(i-6)%5;f=.16+.06*seg
     turn=.08 if name=="Turn_L" else -.08 if name=="Turn_R" else 0.
     q=core.quat_mul(core.quat_axis(amp*f*math.sin(w-seg*.7+seq*.31)*env,0),core.quat_axis((amp*f*.65*math.sin(w-seg*.5+seq*.57)+turn)*env,1))
    rot.append(q)
   idx=g.acc(np.asarray(rot,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":idx,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
class CoiledGLB(core.GLB):
 def save(self,path):
  self.j["asset"]["generator"]="Sea Ledger observed outer coiled shell and articulated selected tentacles"
  self.j["meshes"][0]["name"]="Observed shell aperture, separate hood, paired eyes and visible tentacles"
  for i,m in enumerate(self.j["materials"]):
   m["name"]="Striped observed external shell" if i==0 else "Source projected spotted hood and exposed tentacle tissue"
   m["pbrMetallicRoughness"]["roughnessFactor"]=.45 if i==0 else .69
  super().save(path)
def produce(ref,out,species,lod,profiles):
 d=json.loads(Path(profiles).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-coiled-shell-cephalopod-profile-v1" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"]:raise ValueError("exact coiled shell source changed")
 im=Image.open(ref)
 if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("reference format changed")
 rgb=np.asarray(im);side=p["side"];dorsal=p["dorsal"];front=p["front"];rows=np.asarray(p["shell_stations"],float);spl=[PchipInterpolator(rows[:,0],rows[:,i]) for i in range(1,7)]
 def params(u):
  x,a,b,dx,c,d=[float(q(u)) for q in spl];return (side["center_y"]-(a+b)/2)/side["scale"],max(.005,(b-a)/2/side["scale"]),max(.006,(d-c)/2/dorsal["scale"]),(side["center_x"]-x)/side["scale"]
 def sideuv(q):return [(side["center_x"]-q[2]*side["scale"])/1253.,(side["center_y"]-q[1]*side["scale"])/1253.]
 def frontuv(q):return [(front["center_x"]+q[0]*front["scale"])/1253.,(front["center_y"]-q[1]*front["scale"])/1253.]
 def project(x,y,z):return np.array([(x-front["center_x"])/front["scale"],(front["center_y"]-y)/front["scale"],z])
 n,k=(102,32) if lod=="pc" else (58,20);uu=np.linspace(.002,1.,n);ii=np.linspace(1.,.5,n//2);pts=[];tri=[]
 for inner,us in ((False,uu),(True,ii)):
  for u in us:
   yc,yr,xr,z0=params(u)
   for th in np.arange(k)*2*np.pi/k:
    ss,cc=math.sin(th),math.cos(th);z=z0-p["aperture_tilt"]*u**4*ss
    if inner:
     prog=(u-.5)/.5;f=.10+.90*prog**.63;r=.032+.018*(1-prog)
     x=max(.005,xr-r)*f*cc;y=yc+max(.005,yr-r)*f*ss
    else:
     y=yc+yr*ss
     # Visible central shallow coil depression on each side. Do not create
     # or claim internal chambers from an exterior-only source.
     hollow=.063*math.exp(-((z-.015)/.18)**2-((y-.12)/.20)**2)*abs(cc)**2
     x=max(.005,xr-hollow)*cc
    pts.append([x,y,z])
 rings=len(uu)+len(ii)
 for i in range(rings-1):
  for j in range(k):a=i*k+j;b=i*k+(j+1)%k;c=a+k;dd=b+k;tri.extend([[a,c,b],[b,c,dd]])
 for i in (0,rings-1):
  ci=len(pts);pts.append(np.mean(pts[i*k:(i+1)*k],0))
  for j in range(k):a=i*k+j;b=i*k+(j+1)%k;tri.append([ci,a,b] if i==0 else [ci,b,a])
 pos,tri,norm,met=core.closed_metrics(pts,tri,"coiled_shell")
 shell=(pos,tri,norm,np.array([sideuv(q) for q in pos]),np.tile([1,0,0,0],(len(pos),1)),np.tile([1.,0.,0.,0.],(len(pos),1)),met)
 yc,yr,xr,z0=params(1);outer=pos[(n-1)*k:n*k];inner=pos[n*k:(n+1)*k];rim=float(min(np.linalg.norm(outer-inner,axis=1)));area=float(math.pi*np.ptp(inner[:,0])*np.ptp(inner[:,1])/4)
 if rim<.012 or area<.08:raise ValueError("shell aperture rim absent")
 verts=pos[tri];A=verts[:,0];B=verts[:,1]-A;C=verts[:,2]-A;det=B[:,0]*C[:,1]-B[:,1]*C[:,0];valid=np.abs(det)>1e-10;hits=[]
 for x in np.linspace(-.045,.045,5):
  for y in yc+np.linspace(-.04,.04,5):
   w=np.array([x,y])-A[:,:2];den=np.where(valid,det,1.);u=(w[:,0]*C[:,1]-w[:,1]*C[:,0])/den;v=(B[:,0]*w[:,1]-B[:,1]*w[:,0])/den
   mask=valid&(u>=-1e-7)&(v>=-1e-7)&(u+v<=1+1e-7);z=A[:,2]+u*B[:,2]+v*C[:,2]
   if not np.any(mask):raise ValueError("closed shell material missing")
   hits.append(float(z0-p["aperture_tilt"]*(y-yc)/yr-np.max(z[mask])))
 if min(hits)<.06:raise ValueError("front opening obstructed "+str(min(hits)))
 fits={}
 for view,outline in (("side",p["side_shell_outline"]),("dorsal",p["dorsal_shell_outline"])):
  a=Image.new("1",(1254,1254));ImageDraw.Draw(a).polygon([tuple(q) for q in outline],fill=1);b=Image.new("1",(1254,1254));draw=ImageDraw.Draw(b)
  if view=="side":xy=np.c_[side["center_x"]-pos[:,2]*side["scale"],side["center_y"]-pos[:,1]*side["scale"]]
  else:xy=np.c_[dorsal["back_x"]-(pos[:,2]-params(0)[3])*(dorsal["back_x"]-dorsal["front_x"])/(params(1)[3]-params(0)[3]),dorsal["center_y"]+pos[:,0]*dorsal["scale"]]
  for face in tri:draw.polygon([tuple(q) for q in xy[face]],fill=1)
  aa=np.asarray(a);bb=np.asarray(b);fits[view]=float((aa&bb).sum()/(aa|bb).sum())
 if min(fits.values())<.72:raise ValueError("observed shell outline fit insufficient "+str(fits))
 bones=[("root",None,[0,0,0]),("shell",0,[0,0,0]),("head",0,[0,-.075,.35]),("hood",2,[0,.13,.31]),("eye_l",2,[-.204,0,.37]),("eye_r",2,[.204,0,.37])]
 hc=np.array([0,-.075,.35]);hr=np.array([.223,.205,.185])
 def inside(q):return np.linalg.norm((q-hc)/hr)<1.10
 models=[("exposed_head",ellipse("exposed_head",hc,hr,lod,2,frontuv))]
 def hproj(q):return project(q[0],q[1],.28+.22*(q[1]-175)/200)
 hood=core.fin("observed_hood",p["hood_outline"],hproj,(0,0,1),.075,3,None,lod,lambda q,pr:inside(q),lambda u:rigid(2)(None))
 models.append(("observed_hood",hood))
 source_hood=Image.new("1",(1254,1254));ImageDraw.Draw(source_hood).polygon([tuple(q) for q in p["hood_outline"]],fill=1)
 rendered_hood=Image.new("1",(1254,1254));dh=ImageDraw.Draw(rendered_hood);hp,ht=hood[:2];hxy=np.c_[front["center_x"]+hp[:,0]*front["scale"],front["center_y"]-hp[:,1]*front["scale"]]
 for face in ht:dh.polygon([tuple(q) for q in hxy[face]],fill=1)
 a0,b0=np.asarray(source_hood),np.asarray(rendered_hood);hood_fit=float((a0&b0).sum()/(a0|b0).sum())
 if hood_fit<.88:raise ValueError("observed hood projection fit insufficient")

 for name,i in (("eye_l",4),("eye_r",5)):models.append((name,ellipse(name,bones[i][2],[.046,.067,.069],lod,i,frontuv)))
 # Selected visible front trajectories. Distal endpoints confirmed against
 # the observed exterior silhouette; overlapping roots are not counted.
 # Side reaches supply only an independent length/depth envelope, not a
 # claimed one-to-one correspondence of hidden strands.
 color=rgb.astype(float);fg=(color[:,:,0]-color[:,:,2]>13)&(color[:,:,0]-color[:,:,1]>1);fg[:355]=False;fg[:,:870]=False;fg[:,1225:]=False;fg[735:]=False
 dist,nearest=distance_transform_edt(~fg,return_indices=True);traces=[]
 for k,tr in enumerate(p["tentacle_paths"]):
  xy=np.asarray(tr["front_path"],float);ys=np.linspace(xy[0,1],xy[-1,1],max(14,int((xy[-1,1]-xy[0,1])/(8 if lod=="pc" else 14))))
  xs=PchipInterpolator(xy[:,1],xy[:,0])(ys);raw=np.c_[xs,ys];rxy=np.rint(raw).astype(int).clip(0,1253);err=dist[rxy[:,1],rxy[:,0]]
  if float(np.mean(err<=12))<.80:raise ValueError("front trace insufficient "+str(k)+" "+str(float(np.mean(err<=12))))
  points=[]
  for i,(x,y) in enumerate(raw):
   ri=rxy[i];near=np.array([nearest[1,ri[1],ri[0]],nearest[0,ri[1],ri[0]]],float)
   if i and err[i]<=12:x,y=np.array([x,y])+np.clip(near-[x,y],-6,6)*.62
   f=i/(len(raw)-1);z=.39+((side["center_x"]-tr["side_tip_x"])/side["scale"]-.39)*f**.80;points.append(project(x,y,z))
  points=np.array(points);points[0]=hc+(points[0]-hc)*.68
  cuts=np.rint(np.linspace(0,len(points)-1,6)).astype(int);ids=[];parent=2
  for seg in range(5):i=len(bones);ids.append(i);bones.append((f"strand_{k+1}_{seg+1}",parent,points[cuts[seg]].tolist()));parent=i
  def skin(q):
   i=int(np.argmin(np.linalg.norm(points-q,axis=1)));z=np.interp(i,cuts,np.arange(6));j=min(int(z),4);f=float(np.clip(z-j,0,1));return ([ids[j],ids[min(j+1,4)],0,0],[1-f,f,0.,0.])
  r=tr["radius_px"]/front["scale"];rr=np.maximum(r*.13,r*(1-np.linspace(0,.87,len(points))));rr[0]*=1.12
  m=mesh_tube(f"strand_{k+1}",points,rr,lod,skin,frontuv);contacts=int(sum(inside(q) for q in m[0]))
  if contacts<3:raise ValueError("visible strand root floating")
  models.append((f"strand_{k+1}",m));traces.append({"strand":k+1,"front_chromatic_support_within12px":float(np.mean(err<=12)),"mean_distance_px":float(err.mean()),"root_contact_vertices":contacts})
 out.mkdir(parents=True,exist_ok=False);tex=out/"shell.png"
 # Preserve observed striped shell pixels; extend only nearest witnessed shell
 # colours outside the manual silhouette so small geometric projection
 # differences never paste gray background or hood onto the shell.
 side_mask=Image.new("1",(1254,1254));ImageDraw.Draw(side_mask).polygon([tuple(q) for q in p["side_shell_outline"]],fill=1)
 mask=np.asarray(side_mask);_,near=distance_transform_edt(~mask,return_indices=True);shell_rgb=rgb.copy()
 outside=~mask;shell_rgb[outside]=rgb[near[0][outside],near[1][outside]]
 Image.fromarray(shell_rgb).save(tex);ft=out/"hood_and_tentacles.png";im.save(ft)
 old_m,old_g=core.motion,core.GLB;core.motion=motion;core.GLB=CoiledGLB
 try:glb,metrics=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,shell,models,species,CLIPS)
 finally:core.motion,core.GLB=old_m,old_g
 rec={"schema":"sea-ledger-coiled-shell-cephalopod-producer-v1","species":species,"asset_key":p["key"],"source_sha256":sha(ref),"profile_sha256":sha(profiles),"lod":lod,"geometry":metrics,"triangles":sum(x["triangles"] for x in metrics.values()),"bone_count":len(bones),"clips":list(CLIPS),"shell_source_outline_iou":fits,"shell_aperture_projected_area_m2":area,"shell_rim_min_m":rim,"shell_cavity_ray_count":len(hits),"shell_min_ray_recess_m":min(hits),"hood_root_contact_vertices":hood[-1]["root_intersection_vertices"],"hood_front_outline_iou":hood_fit,"shell_texture_sha256":sha(tex),"visible_trace_metrics":traces,"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"source_limitations":p["limitations"]}
 (out/"receipt.json").write_text(json.dumps(rec,indent=2)+"\n");return rec
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",default="nautilus");q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.species,q.lod,q.profiles)))
