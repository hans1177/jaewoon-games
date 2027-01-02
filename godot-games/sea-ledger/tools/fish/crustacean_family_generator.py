#!/usr/bin/env python3
"""Source-driven clawless crustacean extension using existing swept loft and joint animation.
Exact old clawed-lobster producer unchanged. Dorsal-only creative inference remains HOLD.
"""
import argparse,json,math
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from fish_gltf import GLB
from crustacean_generator import Build as LegacyBuild, norm, sha, animations as legacy_animations
PROFILES=json.loads(Path(__file__).with_name("crustacean_family_profiles.json").read_text())
class FamilyBuild(LegacyBuild):
 def __init__(self,lod,profile):
  super().__init__(lod);self.profile=profile;self.scale=profile["length_m"]/profile["body_length_pixels"]
  self.cx,self.cy=profile["center"];self.w,self.h=profile["size"]
 def pos(self,x,y,h):return np.array([(y-self.cy)*self.scale,h*self.scale,(self.cx-x)*self.scale],float)
 def uv(self,p):return [(self.cx-p[2]/self.scale)/self.w,(self.cy+p[0]/self.scale)/self.h]
 def loft(self,*args,**kwargs):
  super().loft(*args,**kwargs)
  name,p,f,n,_,bone,mat=self.parts[-1]
  self.parts[-1]=(name,p,f,n,np.asarray([self.uv(x) for x in p]),bone,mat)
 def path(self,name,track,heights,radius,depth,bone,material=0):
  pts=[self.pos(*xy,h) for xy,h in zip(track,heights)]
  a,b=pts[0],pts[-1];d=norm(pts[1]-a);e=norm(b-pts[-2])
  pts=[a-d*radius[0]*self.scale*.25]+pts+[b+e*max(radius[-1],1)*self.scale*.25]
  self.loft(name,pts,np.asarray([0]+list(radius)+[0])*self.scale,np.asarray([0]+list(depth)+[0])*self.scale,bone,material=material)
 def body(self):
  p=self.profile;s=self.scale;body=self.bone("carapace",0,self.pos(p["center"][0]-220,p["center"][1],60))
  points=[self.pos(x,y,60) for x,y,r,d in p["body"]]
  self.loft("cephalothorax",[points[0]+np.array([0,0,4*s])]+points+[points[-1]-np.array([0,0,4*s])],[0]+[v[2]*s for v in p["body"]]+[0],[0]+[v[3]*s for v in p["body"]]+[0],body)
  parent=body
  for i,(a,b,r,d) in enumerate(p["abdomen"]):
   bb=self.bone("abdomen_"+str(i+1),parent,self.pos(a,self.cy,57-i*2));parent=bb
   x=[a-4,a,a+(b-a)*.25,a+(b-a)*.64,b,b+3];form=[0,.80,1,.98,.80,0]
   self.loft("overlapping abdominal plate "+str(i+1),[self.pos(xx,self.cy,56-i*2) for xx in x],[r*z*s for z in form],[d*z*s for z in form],bb)
  for i,track in enumerate(p["fan"]):
   bb=self.bone("fan_"+str(i),parent,self.pos(*track[0],37));self.path("tail fan paddle "+str(i),track,[37,33,30,29],[15,40,35,7],[7,6,5,2],bb)
  return body
 def anchor(self,xy,height):
  shell=self.parts[0][1];old=self.pos(*xy,height)
  nearest=shell[np.argmin(np.linalg.norm(shell-old,axis=1))]
  axis=np.array([0.,60*self.scale,nearest[2]])
  new=nearest+norm(axis-nearest)*5*self.scale
  self.attachments.append({"source_xy":xy,"source_to_anchor_m":float(np.linalg.norm(old-new)),"inward_m":float(np.linalg.norm(new-nearest))})
  return [self.cx-new[2]/self.scale,self.cy+new[0]/self.scale],new[1]/self.scale
 def appendages(self,body):
  p=self.profile
  if sorted(p["legs"])!=["L","R"] or any(len(x)!=5 for x in p["legs"].values()):raise ValueError("five observed pairs required")
  for side,tracks in p["legs"].items():
   for i,track in enumerate(tracks):
    parent=body;root,h=self.anchor(track[0],40);track=[root]+track[1:];heights=[h,30,14,3]
    for k in range(3):
     bb=self.bone(f"leg_{side}{i+1}_{k+1}",parent,self.pos(*track[k],heights[k]));parent=bb
     rs=[(17,14),(14,10),(10,2)][k]
     self.path(f"leg {side}{i+1} {k+1}",track[k:k+2],heights[k:k+2],rs,[r*.8 for r in rs],bb)
  for side,track in zip(("L","R"),p["antennae"]):
   parent=body;root,h=self.anchor(track[0],48);track=[root]+track[1:]
   for k in range(len(track)-1):
    height=h if k==0 else 48+k*2;next_h=48+(k+1)*2
    bb=self.bone(f"antenna_{side}_{k+1}",parent,self.pos(*track[k],height));parent=bb
    radii=(max(1,13-k*2.5),max(.8,10-k*2.5))
    self.path("long antenna "+side+str(k+1),track[k:k+2],[height,next_h],radii,[r*.75 for r in radii],bb)
  for side,track in zip(("L","R"),p["antennules"]):
   bb=self.bone("antennule_"+side,body,self.pos(*track[0],44));self.path("short antennule "+side,track,[44,46,47,48,49],[5,3,2,1.5,1],[3,2,1.5,1,.8],bb)
  for side,(x,y) in zip(("L","R"),p["eyes"]):
   bb=self.bone("eye_"+side,body,self.pos(x,y,70));self.path("eye "+side,[(x-11,y),(x,y),(x+11,y)],[70,73,70],[3,12,3],[3,11,3],bb,1)
def produce(reference,out,species,lod):
 pr=PROFILES[species]
 if sha(reference)!=pr["source_sha256"]:raise ValueError("exact corrected source mismatch")
 im=Image.open(reference)
 if im.mode!="RGB" or list(im.size)!=pr["size"]:raise ValueError("source mode or dimension mismatch")
 rgb=np.asarray(im);a=rgb.astype(float)
 bg=np.median(a[:32,:32].reshape(-1,3),axis=0);mask=np.max(abs(a-bg),axis=2)>25
 if mask.sum()<.12*mask.size:raise ValueError("source foreground too sparse")
 near=distance_transform_edt(~mask,return_distances=False,return_indices=True)
 out.mkdir(parents=True,exist_ok=False);Image.fromarray(rgb[near[0],near[1]]).save(out/"shell.png")
 b=FamilyBuild(lod,pr);body=b.body();b.appendages(body)
 g=GLB("Sea Ledger source-bound clawless crustacean candidate");j=g.j;tx=g.tx(out/"shell.png","image/png")
 j["materials"]=[{"name":"Observed corrected dorsal shell; inferred underside","pbrMetallicRoughness":{"baseColorTexture":{"index":tx},"metallicFactor":0,"roughnessFactor":.55}},{"name":"Eyes","pbrMetallicRoughness":{"baseColorFactor":[.035,.024,.015,1],"metallicFactor":0,"roughnessFactor":.18}}]
 j["nodes"]=[{"name":pr["key"],"children":[1]}]
 for name,pa,o in b.bones:j["nodes"].append({"name":name,"translation":(o-(b.bones[pa][2] if pa is not None else 0)).tolist()})
 for i,(name,pa,o) in enumerate(b.bones):
  if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
 ib=np.tile(np.eye(4),(len(b.bones),1,1));ib[:,3,:3]=-np.asarray([x[2] for x in b.bones])
 j["skins"]=[{"joints":list(range(1,len(b.bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)}]
 tris=0;prims=[]
 for mat in range(2):
  pp=[];ff=[];nn=[];uvs=[];jo=[];we=[];offset=0
  for name,p,f,n,uvv,bone,material in b.parts:
   if material!=mat:continue
   pp.extend(p);ff.extend(f+offset);nn.extend(n);uvs.extend(uvv);jo.extend([[bone,0,0,0]]*len(p));we.extend([[1,0,0,0]]*len(p));offset+=len(p)
  if not pp:continue
  tris+=len(ff)
  att={"POSITION":g.acc(np.asarray(pp,dtype="<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(np.asarray(nn,dtype="<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(np.asarray(uvs,dtype="<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(np.asarray(jo,dtype="u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(np.asarray(we,dtype="<f4"),"VEC4",5126,34962)}
  prims.append({"attributes":att,"indices":g.acc(np.asarray(ff,dtype="<u4").ravel(),"SCALAR",5125,34963),"material":mat})
 j["meshes"]=[{"name":"articulated clawless crustacean parts","primitives":prims}];j["nodes"].append({"name":"clawless crustacean mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
 legacy_animations(g,b.bones);j["animations"]=[x for x in j["animations"] if x["name"]!="Claw_Display"]
 glb=out/(pr["key"]+"_original.glb");g.save(glb)
 doc={"schema":"sea-ledger-clawless-crustacean-candidate-v1","species":species,"asset_key":pr["key"],"source_sha256":sha(reference),"parent_source_sha256":pr["parent_source_sha256"],"lod":lod,"glb":glb.name,"glb_sha256":sha(glb),"triangles":tris,"parts":len(b.parts),"bones":len(b.bones),"walking_pairs":5,"claws":0,"abdomen_segments":len(pr["abdomen"]),"fan_paddles":len(pr["fan"]),"long_antennae":2,"root_attachments":b.attachments,"individual_parts_watertight":True,"clips":[x["name"] for x in j["animations"]],"source_limitation":pr["anatomy"],"visual_approval":False,"native_render_verified":False,"production_activation":False,"status":"REVIEW_HOLD"}
 (out/"receipt.json").write_text(json.dumps(doc,indent=2)+"\n");return doc
if __name__=="__main__":
 p=argparse.ArgumentParser(description=__doc__);p.add_argument("--reference",type=Path,required=True);p.add_argument("--output",type=Path,required=True);p.add_argument("--species",choices=tuple(PROFILES),required=True);p.add_argument("--lod",choices=("pc","mobile"),required=True);a=p.parse_args();print(json.dumps(produce(a.reference,a.output,a.species,a.lod)))
