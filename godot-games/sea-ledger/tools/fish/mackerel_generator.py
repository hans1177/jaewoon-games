#!/usr/bin/env python3
"""Original Godot Atlantic mackerel from an independently generated side/top/head sheet.
No incoming geometry, skin, motion or material from another model. The reference is only a 2D source.
Body profile measured on the sheet; elliptical cross-sections lofted, side/top color projection baked
to circumferential UVs; fins and 15 joint swimmer rig generated; procedural keyframed motion.
"""
import os,sys,json,struct,hashlib,io,math
import numpy as np
from PIL import Image
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import map_coordinates,gaussian_filter,distance_transform_edt,binary_fill_holes
D=sys.argv[1]
ref=sys.argv[2]
os.makedirs(D,exist_ok=True)
raw_ref=open(ref,'rb').read()
assert hashlib.sha256(raw_ref).hexdigest()=="4d941f1c3c5a2077cf2c9f08c5329ff30e30e277739dc586e243546718c4c88c"
R=np.asarray(Image.open(ref).convert("RGB"),dtype=np.float32)/255
assert R.shape==(1254,1254,3)
# Profile upper/lower edge and top-view width; direct visual landmark samples in reference pixels.
XP=np.array([20,40,70,110,145,195,250,310,370,440,500,570,640,710,780,850,920,990,1050,1100,1125],float)
UP=np.array([248,230,215,201,189,177,165,155,144,140,139,143,148,155,166,181,203,223,232,234,231],float)
DN=np.array([258,300,312,324,329,338,345,352,361,365,367,365,359,350,335,316,294,281,273,274,273],float)
TL=np.array([631,614,601,590,579,568,562,556,553,553,555,558,564,575,584,596,605,613,620,623,624],float)
TR=np.array([644,661,674,685,696,705,711,715,718,717,716,713,707,697,685,674,664,651,646,643,642],float)
up,dn,tl,tr=[PchipInterpolator(XP,v) for v in [UP,DN,TL,TR]]
# Side reference atlas 1254x512; nearest-fill only for background margin, using foreground geometry.
side=R[:512].copy(); bg=np.median(side[:60].reshape(-1,3),0)
fg=(np.abs(side-bg).max(2)>.055)|(side.max(2)-side.min(2)>.055)
fg=binary_fill_holes(fg)
ii=distance_transform_edt(~fg,return_distances=False,return_indices=True); sidefill=side[ii[0],ii[1]]
def sample(img,x,y):
  return np.stack([map_coordinates(img[...,i],[y,x],order=1,mode='nearest') for i in range(3)],-1)
def srgb_to_lin(x):return np.where(x<.04045,x/12.92,((x+.055)/1.055)**2.4)
def lin_to_srgb(x):return np.where(x<.0031308,x*12.92,1.055*np.power(np.maximum(x,0),1/2.4)-.055)
# Baked wrap atlas: side profile preserves the reference scales; dorsal view only blended near top.
W,H=1024,512
xx=np.linspace(XP[0],XP[-1],W)[None,:]+np.zeros((H,1))
ang=np.linspace(0,2*np.pi,H)[:,None]+np.zeros((1,W))
uy=up(xx);dy=dn(xx);cy=(uy+dy)*.5;ry=(dy-uy)*.5
sy=cy-ry*np.cos(ang)*.94
sx=xx
sy=np.clip(sy,uy+np.minimum(1.0,ry*.4),dy-np.minimum(1.0,ry*.4))
colside=sample(sidefill,sx,sy)
ty=(tl(xx)+tr(xx))*.5+(tr(xx)-tl(xx))*.5*np.sin(ang)*.9
coltop=sample(R,sx,ty)
blend=np.clip((np.cos(ang)-.62)/.38,0,1);blend=blend*blend*(3-2*blend)
col=colside*(1-blend[...,None])+coltop*blend[...,None]
# Preserve photo scale detail; texture has lighting but no generated normal from source other than the reference.
body_img=Image.fromarray(np.uint8(np.clip(col,0,1)*255+.5),"RGB")
side_img=Image.fromarray(np.uint8(np.clip(sidefill,0,1)*255+.5),"RGB").resize((1024,418),Image.Resampling.LANCZOS)
# Normal map from band-limited scale detail (not broad painted shading).
luma=(col[...,0]*.2126+col[...,1]*.7152+col[...,2]*.0722)
detail=gaussian_filter(luma,.7)-gaussian_filter(luma,4.5)
gy,gx=np.gradient(detail);nm=np.stack([-gx*2.2,-gy*1.5,np.ones_like(gx)],-1);nm/=np.linalg.norm(nm,axis=-1,keepdims=True)
normal_img=Image.fromarray(np.uint8(np.clip(nm*.5+.5,0,1)*255+.5),"RGB").resize((512,256),Image.Resampling.LANCZOS)
body_img.save(D+"/mackerel_skin_bake.jpg",quality=91)
side_img.save(D+"/mackerel_fin_bake.jpg",quality=90)
normal_img.save(D+"/mackerel_skin_normal.png",optimize=True)
def pixpos(px,py,x):return np.array([x,(310-py)/1200,(627-px)/1200],float)
# bones: model +Z forward, root and axial spine chain, dedicated pectoral/pelvic/dorsal/anal rays.
bones=[("root",None,[0,0,0]),("head",0,[0,.015,.43]),("spine_1",1,[0,.0,.25]),("spine_2",2,[0,.0,.10]),("spine_3",3,[0,.0,-.05]),("spine_4",4,[0,.0,-.20]),("peduncle",5,[0,.0,-.34]),("tail",6,[0,.0,-.36])]
for n,pa,px,py,x in [("pectoral_l",2,323,232,.061),("pectoral_r",2,323,232,-.061),("pelvic_l",2,370,357,.018),("pelvic_r",2,370,357,-.018),("dorsal_1",2,453,145,0),("dorsal_2",4,822,177,0),("anal",4,819,334,0)]:
  bones.append((n,pa,pixpos(px,py,x).tolist()))
B={n:i for i,(n,p,o) in enumerate(bones)}
ax=np.array([bones[i][2][2] for i in range(1,8)])
def axis_bind(z):
  q=np.searchsorted(-ax,-z); q=int(np.clip(q,1,len(ax)-1));a,b=q,q+1;f=float(np.clip((ax[q-1]-z)/max(1e-8,ax[q-1]-ax[q]),0,1))
  return (a,b,0,0),(1-f,f,0,0)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
meshes=[]
# 40 body rings; 24 angular subdivisions with seam duplication. Closed axial endpoint caps.
nx=39;nt=21
pv=[];uv=[];joints=[];weights=[]
for i,x in enumerate(np.linspace(XP[0],XP[-1],nx)):
  center=(up(x)+dn(x))*.5;rh=(dn(x)-up(x))*.5/1200;rw=(tr(x)-tl(x))*.5/1200
  for j in range(nt):
    a=j/(nt-1)*2*math.pi
    p=pixpos(x,center-rh*1200*math.cos(a),rw*math.sin(a))
    pv.append(p);uv.append(((x-XP[0])/(XP[-1]-XP[0]),j/(nt-1)))
    jj,ww=axis_bind(p[2]);joints.append(jj);weights.append(ww)
pv=np.array(pv);tri=[]
for i in range(nx-1):
  for j in range(nt-1):
    a=i*nt+j;b=a+nt;tri.extend([(a,b,b+1),(a,b+1,a+1)])
# Orient body outward (test face normal vs transverse vector; consistent mesh winding).
tri=np.asarray(tri,np.uint32);fc=np.cross(pv[tri[:,1]]-pv[tri[:,0]],pv[tri[:,2]]-pv[tri[:,0]])
cen=pv[tri].mean(1);rad=cen.copy();rad[:,2]=0;rad[:,1]-=(310-(up((627-cen[:,2]*1200))+dn((627-cen[:,2]*1200)))*.5)/1200
if (fc*rad).sum()<0:tri=tri[:,::-1]
# Close the tiny snout opening and the caudal peduncle beneath the tail.
# The end-ring shares normal and skin weights; the cap fan winding is checked axially.
for ring,axis in [(0,1),((nx-1)*nt,-1)]:
  cap=pv[ring:ring+nt-1].mean(0)
  idx=len(pv);pv=np.vstack((pv,cap));uv.append((uv[ring][0],.5))
  jj,ww=axis_bind(cap[2]);joints.append(jj);weights.append(ww)
  faces=np.asarray([(idx,ring+k,ring+k+1) for k in range(nt-1)],np.uint32)
  nn=np.cross(pv[faces[:,1]]-pv[faces[:,0]],pv[faces[:,2]]-pv[faces[:,0]])
  if nn[:,2].sum()*axis<0:faces=faces[:,::-1]
  tri=np.vstack((tri,faces))
# Compute smooth normals with seam averaging; actual fins can remain flat but smooth in their surface.
def normals(p,t):
  n=np.zeros_like(p);q=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
  for i in range(3):np.add.at(n,t[:,i],q)
  return norm(n)
n=normals(pv,tri)
for i in range(nx):
 a=i*nt;b=a+nt-1;k=norm(n[a]+n[b]);n[a]=k;n[b]=k
meshes.append(("body",pv,tri,n,np.array(uv),np.array(joints),np.array(weights),0))
# Thin fins: profile outline and radial rib fan, actual slight cupping. Separate proper paired fins.
def fin(name,base,outline,bone,side=0,spread=0.0,base_x=0.0):
  ps=[pixpos(base[0],base[1],base_x)];tex=[(base[0]/1254,base[1]/512)]
  for i,(x,y) in enumerate(outline):
    dx=float(x-base[0]);dy=float(y-base[1]);edge=math.hypot(dx,dy)/1200
    lateral=base_x+side*spread*(.35+.65*min(1.,edge/.15)); lateral+=.003*math.sin(i*1.5)
    ps.append(pixpos(x,y,lateral));tex.append((x/1254,y/512))
  p=np.array(ps);t=np.array([(0,i,i+1) for i in range(1,len(ps)-1)],np.uint32)
  normal=normals(p,t)
  jj=[];ww=[]
  for k,pos in enumerate(p):
    if k==0:
      a,w=axis_bind(pos[2]);jj.append((a[0],bone,0,0));ww.append((.8,.2,0,0))
    else:jj.append((bone,0,0,0));ww.append((1,0,0,0))
  meshes.append((name,p,t,normal,np.array(tex),np.array(jj),np.array(ww),1))
# Atlantic mackerel: two separated dorsal fins, one anal fin, five dorsal and anal finlets.
fin("spiny_dorsal",(450,142),[(376,144),(407,105),(436,67),(466,36),(472,54),(479,58),(480,75),(492,83),(493,98),(509,104),(509,119),(523,120),(529,133),(541,143),(502,147),(462,145)],B["dorsal_1"])
fin("soft_dorsal",(824,179),[(755,158),(787,137),(824,114),(832,136),(849,149),(875,169),(887,185),(859,191),(817,180)],B["dorsal_2"])
fin("forked_tail",(1100,253),[(1078,234),(1126,195),(1168,161),(1211,129),(1240,114),(1229,137),(1200,183),(1174,227),(1150,254),(1170,286),(1197,334),(1236,405),(1213,403),(1166,374),(1125,337),(1084,274)],B["tail"])
for side,label in [(1,"l"),(-1,"r")]:
 fin("pectoral_"+label,(321,235),[(306,231),(332,219),(370,215),(407,217),(438,223),(458,232),(448,247),(420,260),(383,270),(351,263),(329,250)],B["pectoral_"+label],side,.040,side*.061)
 fin("pelvic_"+label,(370,355),[(359,353),(382,355),(408,368),(429,384),(432,403),(421,426),(417,440),(402,423),(382,390)],B["pelvic_"+label],side,.027,side*.018)
fin("anal",(816,333),[(763,345),(786,364),(811,388),(820,391),(825,374),(850,348),(878,319),(885,313),(856,319),(822,333)],B["anal"])
# Individual finlets follow the axial tail skeleton; physical silhouettes, not painted shapes.
for i,(x,y,dx,dy) in enumerate([(899,195,22,8),(934,207,24,8),(971,218,20,7),(1008,229,18,7),(1040,235,14,5)]):
 fin("dorsal_finlet_"+str(i+1),(x+dx*.55,y+2),[(x,y),(x+dx*.60,y-dy),(x+dx,y+4)],B["spine_4"] if i<2 else B["peduncle"])
for i,(x,y,dx,dy) in enumerate([(896,303,20,8),(932,294,23,8),(968,286,21,8),(1003,278,19,7),(1039,273,15,5)]):
 fin("anal_finlet_"+str(i+1),(x+dx*.5,y-1),[(x,y),(x+dx*.65,y+dy),(x+dx,y-3)],B["spine_4"] if i<2 else B["peduncle"])
# Small eye lens on either flank with photographic UV from the actual reference eye region.
def eye(side):
  cx,cy=145,239
  # Lens conforms to the actual loft rather than being a protruding sphere.
  def surf(px,py):
    center=(up(px)+dn(px))*.5
    r=(dn(px)-up(px))*.5
    w=(tr(px)-tl(px))*.5/1200
    return side*w*math.sqrt(max(.02,1-((py-center)/max(1.,r))**2))
  p=[pixpos(cx,cy,surf(cx,cy)+side*.008)];ue=[(cx/1254,cy/512)];t=[]
  for ir in range(1,4):
    r=ir/3
    for k in range(17):
      a=2*math.pi*k/16;px=cx+29*r*math.cos(a);py=cy+29*r*math.sin(a)
      x=surf(px,py)+side*(.002+.006*(1-r*r))
      p.append(pixpos(px,py,x));ue.append((px/1254,py/512))
  for k in range(16):t.append((0,1+k,2+k))
  for ir in range(2):
    for k in range(16):
      a=1+ir*17+k;b=a+17
      t.extend([(a,b,b+1),(a,b+1,a+1)])
  p=np.array(p);t=np.asarray(t,np.uint32);n=normals(p,t)
  if np.mean(n[:,0])*side<0:t=t[:,::-1];n=normals(p,t)
  meshes.append(("eye_"+str(side),p,t,n,np.array(ue),np.tile([B["head"],0,0,0],(len(p),1)),np.tile([1,0,0,0],(len(p),1)),2))
eye(1);eye(-1)
from mesh_repair import repair_parts
meshes, mesh_repair_receipt=repair_parts(meshes,len(bones))
# Write exact standalone glTF binary + native animations.
class GLB:
 def __init__(self):
  self.raw=bytearray();self.j={"asset":{"version":"2.0","generator":"Sea Ledger independent mackerel reference loft/skin bake 1"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"materials":[],"skins":[],"animations":[],"accessors":[],"bufferViews":[],"buffers":[{}],"images":[],"textures":[],"samplers":[{"wrapS":33071,"wrapT":33071,"magFilter":9729,"minFilter":9987}]}
 def view(self,b,t=None):
  while len(self.raw)%4:self.raw.append(0)
  o=len(self.raw);self.raw.extend(b);v={"buffer":0,"byteOffset":o,"byteLength":len(b)}
  if t:v["target"]=t
  self.j["bufferViews"].append(v);return len(self.j["bufferViews"])-1
 def acc(self,a,ty,ct,t=None,mm=False):
  a=np.ascontiguousarray(a);v=self.view(a.tobytes(),t);d={"bufferView":v,"componentType":ct,"count":len(a),"type":ty}
  if mm:d.update(min=np.atleast_1d(a.min(0)).tolist(),max=np.atleast_1d(a.max(0)).tolist())
  self.j["accessors"].append(d);return len(self.j["accessors"])-1
 def tx(self,p,mt):
  v=self.view(open(p,"rb").read());self.j["images"].append({"bufferView":v,"mimeType":mt,"name":os.path.basename(p)});self.j["textures"].append({"source":len(self.j["images"])-1,"sampler":0});return len(self.j["textures"])-1
 def save(self,p):
  while len(self.raw)%4:self.raw.append(0)
  self.j["buffers"][0]["byteLength"]=len(self.raw);b=json.dumps(self.j,separators=(",",":")).encode();b+=b" "*(-len(b)%4)
  open(p,"wb").write(struct.pack("<4sII",b"glTF",2,12+8+len(b)+8+len(self.raw))+struct.pack("<I4s",len(b),b"JSON")+b+struct.pack("<I4s",len(self.raw),b"BIN\0")+self.raw)
g=GLB();j=g.j
bodytex=g.tx(D+"/mackerel_skin_bake.jpg","image/jpeg");fintex=g.tx(D+"/mackerel_fin_bake.jpg","image/jpeg");normaltex=g.tx(D+"/mackerel_skin_normal.png","image/png")
j["materials"]=[{"name":"Baked Atlantic mackerel scales","pbrMetallicRoughness":{"baseColorTexture":{"index":bodytex},"metallicFactor":0,"roughnessFactor":.37},"normalTexture":{"index":normaltex,"scale":.35}},{"name":"Reference baked fins","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.64}},{"name":"Reference baked glossy eyes","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.28}}]
j["nodes"].append({"name":"zoo_mackerel","children":[1]})
for i,(n,pa,o) in enumerate(bones):
 p=np.array(o)-(np.array(bones[pa][2]) if pa is not None else 0)
 j["nodes"].append({"name":n,"translation":p.tolist()})
for i,(n,pa,o) in enumerate(bones):
 if pa is not None:j["nodes"][pa+1].setdefault("children",[]).append(i+1)
ib=np.tile(np.eye(4),(len(bones),1,1));ib[:,3,:3]=-np.array([x[2] for x in bones])
j["skins"].append({"joints":list(range(1,len(bones)+1)),"skeleton":1,"inverseBindMatrices":g.acc(ib.reshape(-1,16).astype("<f4"),"MAT4",5126)})
# The original body and fin/eye UVs use three materials. Batch all same-material
# geometry into one skinned draw mesh with three independent material surfaces.
primitives=[]
for mat in range(3):
 group=[m for m in meshes if m[6] is not None and m[7]==mat]
 # tuple: name, position, triangles, normal, uv, joints, weights, material
 offsets=np.cumsum([0]+[len(m[1]) for m in group[:-1]])
 p=np.concatenate([m[1] for m in group]);t=np.concatenate([m[2]+o for m,o in zip(group,offsets)])
 n=np.concatenate([m[3] for m in group]);u=np.concatenate([m[4] for m in group])
 jo=np.concatenate([m[5] for m in group]);we=np.concatenate([m[6] for m in group])
 att={"POSITION":g.acc(p.astype("<f4"),"VEC3",5126,34962,True),"NORMAL":g.acc(n.astype("<f4"),"VEC3",5126,34962),"TEXCOORD_0":g.acc(u.astype("<f4"),"VEC2",5126,34962),"JOINTS_0":g.acc(jo.astype("u1"),"VEC4",5121,34962),"WEIGHTS_0":g.acc(we.astype("<f4"),"VEC4",5126,34962)}
 primitives.append({"attributes":att,"indices":g.acc(t.reshape(-1).astype("<u2"),"SCALAR",5123,34963),"material":mat})
j["meshes"].append({"name":"Herring skinned batched","primitives":primitives})
j["nodes"].append({"name":"Herring mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
def quat_axis(a,axis):
 v=np.zeros(4);v[axis]=math.sin(a/2);v[3]=math.cos(a/2);return v
# Loop clips use an integer cycle count with identical endpoint. Nonloops add envelope and turn/pitch.
clips={"Idle":(3.0,2,.10,0,0,True),"Idle_Look":(2.0,1,.12,.10,0,True),"Swim_Slow":(.95,2,.24,0,0,True),"Swim_Fast":(.65,2,.39,0,0,True),"Swim_Start":(1.0,2,.32,0,0,False),"Swim_Stop":(1.0,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(.95,2,.24,0,-.20,False),"Dive":(.95,2,.24,0,.20,False)}
for name,(dur,cycles,amp,turn,pitch,loop) in clips.items():
 tt=np.linspace(0,dur,int(dur*30)+1,dtype=np.float32);u=tt/dur
 an={"name":name,"samplers":[],"channels":[]};ti=g.acc(tt,"SCALAR",5126,mm=True)
 for bi,bone in enumerate(bones):
  bname=bone[0];arr=[]
  for z in u:
   envelope=1.0
   if name=="Swim_Start":envelope=.12+.88*z
   elif name=="Swim_Stop":envelope=1-.88*z
   elif not loop:envelope=max(0.0,math.sin(math.pi*float(z)))**.65
   wave=2*math.pi*cycles*z
   if 1<=bi<=7:
    ratio=max(0,(bi-1)/6);ang=amp*ratio**1.4*math.sin(wave-ratio*2.3)*envelope+(turn*ratio*.35*envelope)
    arr.append(quat_axis(ang,1))
   elif bi==0:arr.append(quat_axis(pitch*(math.sin(math.pi*z) if not loop else math.sin(wave)),0))
   else:
    sign=-1 if bname.endswith("_r") else 1;ang=sign*(.045+.09*amp)*math.sin(wave+bi*.45)*envelope
    arr.append(quat_axis(ang,2 if bname.startswith(("pectoral","pelvic")) else 1))
  ai=g.acc(np.array(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
 j["animations"].append(an)
g.save(D+"/zoo_mackerel_original.glb")
receipt={"species":"Scomber scombrus (Atlantic mackerel)","sourceReferenceSha256":hashlib.sha256(raw_ref).hexdigest(),"sourceReferenceLibrary":"libfile_d463d454575881919f0bbf2e4c81458e","created":"Godot-only independently lofted body, own fin mesh, photographic reference bake and custom swimmer rig/motions","license":"PROJECT_ORIGINAL_ART","aiDisclosure":"Generated reference art; independently written modeling/baking/animation code; Steam AI disclosure required","noRobloxSource":True,"triangles":sum(len(m[2]) for m in meshes),"meshes":1,"materialSurfaces":3,"sourceMeshParts":len(meshes),"bones":len(bones),"clips":list(clips),"bodyTexture":"1024x512 circumferential side/top bake","finTexture":"1024x418 nearest-filled side projection","normalTexture":"512x256 band-limited source scale detail","status":"REVIEW_ONLY"}
receipt["numericRepair"]=mesh_repair_receipt
receipt["glbSha256"]=hashlib.sha256(open(D+"/zoo_mackerel_original.glb","rb").read()).hexdigest();receipt["bytes"]=os.path.getsize(D+"/zoo_mackerel_original.glb")
json.dump(receipt,open(D+"/mackerel_receipt.json","w"),indent=2);print(json.dumps(receipt,ensure_ascii=False))

