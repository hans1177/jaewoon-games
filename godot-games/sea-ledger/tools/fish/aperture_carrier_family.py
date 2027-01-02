#!/usr/bin/env python3
"""Source-pinned aperture-carrying crustacean: hollow shell, asymmetrical
claws and separately articulated visible appendages. Hidden abdomen omitted."""
import argparse,json,math,hashlib
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw
from scipy.interpolate import PchipInterpolator
import cetacean_generator as core
from marine_iguana_family import mesh_tube
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
CLIPS={"Idle":(3.,1,.06,True),"Walk":(1.7,1,.28,True),"Run":(1.,2,.39,True),"Turn_L":(1.8,1,.26,False),"Turn_R":(1.8,1,.26,False),"Claw_Display":(2.,1,.31,True),"Probe":(2.4,1,.22,True),"Feed":(2.5,1,.24,True),"Retreat":(1.2,1,.32,False)}
def motion(g,bones,clips):
 for name,(dur,cyc,amp,loop) in clips.items():
  tt=np.linspace(0,dur,int(dur*30)+1,dtype="<f4");ti=g.acc(tt,"SCALAR",5126,mm=True);an={"name":name,"samplers":[],"channels":[]}
  for i,(bone,pa,_) in enumerate(bones):
   rot=[];translations=[]
   for t in tt:
    z=float(t/dur);w=2*math.pi*cyc*z;env=1. if loop else math.sin(math.pi*z)**2
    walking=name in ("Walk","Run","Turn_L","Turn_R","Retreat")
    sign=-1 if "left" in bone else 1
    if bone=="root":q=core.quat_axis(amp*.10*math.sin(w)*env,2)
    elif bone=="shell":q=core.quat_axis(amp*.10*math.sin(w+.4)*env,0)
    elif bone=="body":q=core.quat_axis(amp*.14*math.sin(w+.7)*env,1)
    elif bone.startswith("leg_"):
     phase=w+(math.pi if (sign<0)==("outer" in bone) else 0.);stride=amp*(1. if walking else .14)*math.sin(phase)*env
     if bone.endswith("_upper"):q=core.quat_mul(core.quat_axis(sign*stride*.52,1),core.quat_axis(sign*stride*.34,2))
     elif bone.endswith("_lower"):q=core.quat_axis(-sign*stride*.74,2)
     else:q=core.quat_axis(sign*stride*.36,2)
    elif bone.startswith("claw_"):
     f=1. if name in ("Claw_Display","Feed") else .15
     if bone.endswith("_jaw0") or bone.endswith("_jaw1"):
      direction=1 if bone.endswith("_jaw0") else -1;q=core.quat_axis(direction*amp*f*(.5+.5*math.sin(w))*env,1)
     else:q=core.quat_axis(sign*amp*f*math.sin(w+.55)*env,0)
    elif bone.startswith("eye_"):q=core.quat_axis(sign*amp*.3*math.sin(w)*env,1)
    elif bone.startswith("antenna_"):q=core.quat_axis(sign*amp*(1. if name=="Probe" else .3)*math.sin(w+1)*env,2)
    else:q=core.quat_axis(0,0)
    rot.append(q)
   idx=g.acc(np.asarray(rot,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":idx,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":i+1,"path":"rotation"}})
  g.j["animations"].append(an)
class CrabGLB(core.GLB):
 def save(self,path):
  self.j["asset"]["generator"]="Sea Ledger source measured shell aperture carrier specialist"
  self.j["meshes"][0]["name"]="Hollow shell aperture and independently articulated exposed hermit crab appendages"
  for i,m in enumerate(self.j["materials"]):
   m["name"]="Source side observed weathered shell" if i==0 else "Source projected visible crustacean appendages";m["pbrMetallicRoughness"]["roughnessFactor"]=.84 if i==0 else .61
  super().save(path)
def rigid(i):return lambda q:([i,0,0,0],[1.,0.,0.,0.])
def ellipse(name,center,radii,lod,joint,uv):
 # Closed ellipsoid using existing longitudinal body exporter and exact source UV.
 center=np.asarray(center);r=np.asarray(radii);n,m=(36,20) if lod=="pc" else (22,12)
 p=[];t=[]
 for a in np.linspace(.003,math.pi-.003,n):
  for b in np.arange(m)*2*math.pi/m:p.append(center+r*np.array([math.sin(a)*math.cos(b),math.cos(a),math.sin(a)*math.sin(b)]))
 for i in range(n-1):
  for k in range(m):a=i*m+k;b=i*m+(k+1)%m;c=a+m;d=b+m;t.extend([[a,c,b],[b,c,d]])
 for i,sgn in ((0,1),(n-1,-1)):
  c=len(p);p.append(center+[0,sgn*r[1],0])
  for k in range(m):a=i*m+k;b=i*m+(k+1)%m;t.append([c,a,b] if i==0 else [c,b,a])
 pp,tt,nn,me=core.closed_metrics(p,t,name);return pp,tt,nn,np.array([uv(q) for q in pp]),np.tile([joint,0,0,0],(len(pp),1)),np.tile([1.,0.,0.,0.],(len(pp),1)),me
def produce(ref,out,species,lod,profiles):
 d=json.loads(Path(profiles).read_text());p=d["profiles"][species]
 if d["schema"]!="sea-ledger-aperture-carrier-profiles-v1" or sha(ref)!=p["source_sha256"] or Path(ref).stat().st_size!=p["source_bytes"]:raise ValueError("exact shell source mismatch")
 im=Image.open(ref)
 if im.mode!="RGB" or im.size!=(1254,1254):raise ValueError("source format mismatch")
 s=p["side"];v=p["top"];f=p["front"];stations=np.asarray(p["shell_stations"],float);spl=[PchipInterpolator(stations[:,0],stations[:,i]) for i in range(1,5)]
 def uv_shell(q):return [(s["tip_x"]+(q[2]+.52)*s["length"]/.72)/1253.,(s["center_y"]-q[1]*s["length"])/1253.]
 def uv_front(q):return [(f["center_x"]+q[0]*f["scale"])/1253.,(f["center_y"]-q[1]*f["scale"])/1253.]
 def params(u):
  a,b,c,d=[float(q(u)) for q in spl];return (s["center_y"]-(a+b)/2)/s["length"],max(.008,(b-a)/2/s["length"]),max(.008,(d-c)/2/v["length"])
 bones=[("root",None,[0,0,0]),("shell",0,[0,0,0]),("body",0,[0,-.04,.12])]
 # Source loft with bounded ridges on outer only; aperture rim joins inner
 # winding to a rear cavity cap. No sealed front disc, no fake buried limbs.
 n,m=(94,32) if lod=="pc" else (54,20)
 uu=np.linspace(.002,1.,n);inner=np.linspace(1.,.42,n//2)
 pts=[];tris=[]
 for is_inner,us in ((False,uu),(True,inner)):
  for u in us:
   yc,yr,xr=params(u)
   for th in np.arange(m)*2*math.pi/m:
    if is_inner:
     progress=(u-.42)/.58;inset=.036+.018*(1-progress);factor=.12+.88*progress**.65
     y=yc+max(.006,yr-inset)*factor*math.sin(th);x=max(.006,xr-inset)*factor*math.cos(th)
    else:
     wave=1.+.028*math.sin(2*math.pi*5.1*u-th)+.009*math.sin(12*th+15*u)
     x=xr*wave*math.cos(th);y=yc+yr*wave*math.sin(th)
    pts.append([x,y,-.52+.72*u+u**4*(-p["aperture_tilt"]["recession"]+p["aperture_tilt"]["forward_top"]*math.sin(th))])
 rings=len(uu)+len(inner)
 for i in range(rings-1):
  for k in range(m):a=i*m+k;b=i*m+(k+1)%m;c=a+m;dd=b+m;tris.extend([[a,c,b],[b,c,dd]])
 for i in (0,rings-1):
  ci=len(pts);pts.append(np.mean(pts[i*m:(i+1)*m],0))
  for k in range(m):a=i*m+k;b=i*m+(k+1)%m;tris.append([ci,a,b] if i==0 else [ci,b,a])
 pos,tri,norm,met=core.closed_metrics(pts,tris,"hollow_shell");shell=(pos,tri,norm,np.array([uv_shell(q) for q in pos]),np.tile([1,0,0,0],(len(pos),1)),np.tile([1.,0.,0.,0.],(len(pos),1)),met)
 # Aperture retains actual annular rim and a measurable unobstructed cavity
 # section before attaching body; no biological internal shell assertion.
 opening_outer=np.array(pts[(n-1)*m:n*m]);opening_inner=np.array(pts[n*m:(n+1)*m])
 yc,yr,xr=params(1);rim_min=min(np.linalg.norm(opening_outer-opening_inner,axis=1));hole_area=math.pi*(np.ptp(opening_inner[:,0])/2)*(np.ptp(opening_inner[:,1])/2)
 if rim_min<.012 or hole_area<.04 or np.ptp(opening_inner[:,2])<.25:raise ValueError("shell aperture not retained")
 # Cast straight front-to-back rays inside the measured aperture projected
 # disk: the first shell surface must lie recessed inside its open cavity.
 # This is mesh-space evidence before attaching the visible crab, not CT.
 verts=pos[tri];A=verts[:,0];B=verts[:,1]-A;C=verts[:,2]-A;det=B[:,0]*C[:,1]-B[:,1]*C[:,0];valid=np.abs(det)>1e-10;hits=[]
 for x in np.linspace(-.05,.05,5):
  for y in yc+np.linspace(-.035,.035,5):
   w=np.array([x,y])-A[:,:2];den=np.where(valid,det,1.);u=(w[:,0]*C[:,1]-w[:,1]*C[:,0])/den;v0=(B[:,0]*w[:,1]-B[:,1]*w[:,0])/den
   m0=valid&(u>=-1e-7)&(v0>=-1e-7)&(u+v0<=1+1e-7)
   z=A[:,2]+u*B[:,2]+v0*C[:,2]
   if not np.any(m0):raise ValueError("interior ray misses closed shell material")
   mouth_z=.2-p["aperture_tilt"]["recession"]+p["aperture_tilt"]["forward_top"]*(y-yc)/yr
   depth=float(mouth_z-np.max(z[m0]));hits.append(depth)
 if min(hits)<.06:raise ValueError("aperture front obstructed "+str(min(hits)))

 # Compare against side and dorsal outlines traced from visible shell
 # boundaries, with the partially occluded aperture explicitly approximate.
 fits={}
 for view,outline in (("side",p["side_shell_outline"]),("dorsal",p["top_shell_outline"])):
  target=Image.new("1",(1254,1254));ImageDraw.Draw(target).polygon([tuple(q) for q in outline],fill=1)
  projected=Image.new("1",(1254,1254));draw=ImageDraw.Draw(projected)
  xy=(np.c_[s["tip_x"]+(pos[:,2]+.52)*s["length"]/.72,s["center_y"]-pos[:,1]*s["length"]] if view=="side" else np.c_[v["center_x"]+pos[:,0]*v["length"],v["tip_y"]-(pos[:,2]+.52)*v["length"]/.72])
  for face in tri:draw.polygon([tuple(q) for q in xy[face]],fill=1)
  observed=np.asarray(target);rendered=np.asarray(projected);fits[view]=float((observed&rendered).sum()/(observed|rendered).sum())
 if min(fits.values())<.72:raise ValueError("visible shell outline fit insufficient "+str(fits))
 models=[];body=ellipse("visible_body",[0,-.026,.18],[.20,.146,.12],lod,2,uv_front);models.append(("visible_body",body))
 contacts={}
 for nm,l in p["legs"].items():
  a=np.asarray(l["path"]);rs=l["radii"];par=2
  for j,suf in enumerate(("upper","lower","tip")):
   nmj="leg_"+nm+"_"+suf;i=len(bones);bones.append((nmj,par,a[j].tolist()));par=i
   dv=a[j+1]-a[j];unit=dv/np.linalg.norm(dv);r0,r1=rs[j:j+2]
   seg=mesh_tube(nmj,[a[j]-unit*r0*.14,a[j]+dv*.42,a[j+1]+unit*r1*.22],[r0*.83,r0,r1],lod,rigid(i),uv_front);models.append((nmj,seg))
   if j==0:
    n0=int(sum(np.linalg.norm((q-np.array([0,-.026,.18]))/np.array([.20,.146,.12]))<1.22 for q in seg[0]));contacts[nm]=n0
    if n0<3:raise ValueError("leg body contact "+nm)
 for nm,l in p["claws"].items():
  a=np.asarray(l["path"]);rs=l["radii"];par=2;sign=-1 if nm=="left" else 1
  for j,suf in enumerate(("arm","wrist")):
   name="claw_"+nm+"_"+suf;i=len(bones);bones.append((name,par,a[j].tolist()));par=i;dv=a[j+1]-a[j];unit=dv/np.linalg.norm(dv);r0,r1=rs[j:j+2]
   seg=mesh_tube(name,[a[j]-unit*r0*.15,a[j]+dv*.55,a[j+1]+unit*r1*.19],[r0*.8,r0,r1],lod,rigid(i),uv_front);models.append((name,seg))
  i=len(bones);pc=a[2];name="claw_"+nm+"_palm";bones.append((name,par,pc.tolist()));models.append((name,ellipse(name,pc,l["palm"],lod,i,uv_front)));par=i
  for j,side in enumerate((-1,1)):
   root=pc+[side*l["palm"][0]*.51,-l["palm"][1]*.6,.022];end=pc+[side*l["palm"][0]*.19,-l["jaw_length"],.09];mid=pc+[side*l["palm"][0]*.88,-l["jaw_length"]*.72,.06]
   name="claw_"+nm+"_jaw"+str(j);i=len(bones);bones.append((name,par,root.tolist()));rad=l["jaw_radius"]
   models.append((name,mesh_tube(name,[root,mid,end],[rad,rad*.78,max(.003,rad*.13)],lod,rigid(i),uv_front)))
 for sign,nm in ((-1,"left"),(1,"right")):
  a=np.array([sign*.072,.06,.25]);b=np.array([sign*.095,.205,.29]);name="eye_"+nm;i=len(bones);bones.append((name,2,a.tolist()));models.append((name+"_stalk",mesh_tube(name,[a,a+(b-a)*.5,b],[.018,.018,.016],lod,rigid(i),uv_front)));models.append((name+"_tip",ellipse(name,b,[.019,.028,.018],lod,i,uv_front)))
  a=np.array([sign*.046,.035,.29]);name="antenna_"+nm;i=len(bones);bones.append((name,2,a.tolist()));coords=[a,a+[sign*.17,.04,.10],a+[sign*.34,.02,.22],a+[sign*.52,-.055,.26],a+[sign*.66,-.13,.28]]
  models.append((name,mesh_tube(name,coords,[.008,.006,.0045,.003,.0015],lod,rigid(i),uv_front)))
 # The exact source projected side and front maps; both point to original bytes
 # in this deterministic export. No unrelated generic crustacean textures.
 out.mkdir(parents=True,exist_ok=False);tex=out/"shell.png";im.save(tex);ft=out/"appendages.png";im.save(ft)
 old_m,old_g=core.motion,core.GLB;core.motion=motion;core.GLB=CrabGLB
 try:glb,metrics=core.export_candidate(out,tex,ft,{"key":p["key"]},bones,shell,models,species,CLIPS)
 finally:core.motion,core.GLB=old_m,old_g
 report={"schema":"sea-ledger-aperture-carrier-producer-v1","species":species,"asset_key":p["key"],"source_sha256":sha(ref),"profile_sha256":sha(profiles),"lod":lod,"geometry":metrics,"triangles":sum(m["triangles"] for m in metrics.values()),"bone_count":len(bones),"clips":list(CLIPS),"shell_source_outline_iou":fits,"shell_opening_projected_area_m2":hole_area,"shell_cavity_ray_count":len(hits),"shell_min_ray_recess_m":min(hits),"shell_rim_min_m":float(rim_min),"shell_cavity_depth_m":.72*(1-.42)-p["aperture_tilt"]["recession"]*(1-.42**4),"visible_leg_root_contacts":contacts,"claw_palm_width_ratio":p["claws"]["right"]["palm"][0]/p["claws"]["left"]["palm"][0],"glb":glb.name,"glb_sha256":sha(glb),"glb_bytes":glb.stat().st_size,"status":"REVIEW_HOLD","visual_approval":False,"native_render_verified":False,"production_activation":False,"source_limitations":p["limitations"]}
 (out/"receipt.json").write_text(json.dumps(report,indent=2)+"\n");return report
if __name__=="__main__":
 a=argparse.ArgumentParser();a.add_argument("--reference",type=Path,required=True);a.add_argument("--output",type=Path,required=True);a.add_argument("--lod",choices=("pc","mobile"),required=True);a.add_argument("--profiles",type=Path,required=True);a.add_argument("--species",default="crab_hermit");q=a.parse_args();print(json.dumps(produce(q.reference,q.output,q.species,q.lod,q.profiles)))
