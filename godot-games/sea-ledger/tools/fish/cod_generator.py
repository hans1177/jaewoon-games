#!/usr/bin/env python3
"""Original Godot Atlantic cod from an independently generated side/top/head sheet.
No incoming geometry, skin, motion or material from another model. The reference is only a 2D source.
Body profile measured on the sheet; elliptical cross-sections lofted, side/top color projection baked
to circumferential UVs; fins and 18 joint swimmer rig generated; procedural keyframed motion.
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
assert hashlib.sha256(raw_ref).hexdigest()=="1ab1b571d003d7a92dbf0122bf273a3e21c9c6f5be2715d6016b0bacfb4d7f28"
R=np.asarray(Image.open(ref).convert("RGB"),dtype=np.float32)/255
assert R.shape==(1254,1254,3)
# Profile upper/lower edge and top-view width; direct visual landmark samples in reference pixels.
XP=np.array([10,35,60,95,140,190,250,320,380,450,520,580,650,730,810,890,970,1030,1090,1120],float)
UP=np.array([270,242,223,207,191,175,151,132,127,126,130,138,151,164,176,183,199,213,215,209],float)
DN=np.array([284,334,346,356,365,376,389,399,406,408,402,395,378,359,339,323,302,292,290,301],float)
TL=np.array([680,650,635,623,611,598,588,581,577,580,585,591,600,611,620,630,646,659,667,669],float)
TR=np.array([685,714,729,743,760,773,781,787,790,789,784,778,764,753,741,728,716,707,704,705],float)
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
body_img.save(D+"/cod_skin_bake.jpg",quality=91)
side_img.save(D+"/cod_fin_bake.jpg",quality=90)
normal_img.save(D+"/cod_skin_normal.png",optimize=True)
def pixpos(px,py,x):return np.array([x,(310-py)/1200,(627-px)/1200],float)
# bones: model +Z forward, root and axial spine chain, dedicated pectoral/pelvic/dorsal/anal rays.
bones=[("root",None,[0,0,0]),("head",0,[0,.015,.43]),("spine_1",1,[0,.0,.25]),("spine_2",2,[0,.0,.10]),("spine_3",3,[0,.0,-.05]),("spine_4",4,[0,.0,-.20]),("peduncle",5,[0,.0,-.34]),("tail",6,[0,.0,-.36])]
for n,pa,px,py,x in [("pectoral_l",2,365,265,.072),("pectoral_r",2,365,265,-.072),("pelvic_l",2,303,385,.020),("pelvic_r",2,303,385,-.020),("dorsal_1",2,452,132,0),("dorsal_2",4,713,171,0),("dorsal_3",5,959,211,0),("anal_1",4,748,361,0),("anal_2",5,975,298,0),("barbel",1,43,337,0)]:
  bones.append((n,pa,pixpos(px,py,x).tolist()))
B={n:i for i,(n,p,o) in enumerate(bones)}
ax=np.array([bones[i][2][2] for i in range(1,8)])
def axis_bind(z):
  q=np.searchsorted(-ax,-z); q=int(np.clip(q,1,len(ax)-1));a,b=q,q+1;f=float(np.clip((ax[q-1]-z)/max(1e-8,ax[q-1]-ax[q]),0,1))
  return (a,b,0,0),(1-f,f,0,0)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
meshes=[]
# 40 body rings; 24 angular subdivisions with seam duplication. Closed axial endpoint caps.
nx=35;nt=21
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
# Atlantic cod's three dorsal, two anal fins, rounded caudal, paired pectoral and pelvic.
fin("dorsal_1",(452,131),[(365,128),(397,90),(441,43),(479,15),(513,13),(531,38),(548,77),(557,116),(544,133),(503,138),(460,135)],B["dorsal_1"])
fin("dorsal_2",(711,168),[(588,147),(626,111),(668,79),(700,65),(735,68),(773,94),(814,128),(840,171),(802,181),(748,175),(657,159)],B["dorsal_2"])
fin("dorsal_3",(957,211),[(870,183),(905,154),(946,128),(979,125),(1001,145),(1024,180),(1048,207),(1022,216),(984,215),(920,203)],B["dorsal_3"])
fin("tail_round",(1100,253),[(1067,216),(1105,192),(1145,171),(1186,160),(1222,158),(1237,169),(1245,210),(1246,267),(1243,320),(1230,360),(1217,371),(1178,364),(1136,344),(1082,306),(1067,295)],B["tail"])
for side,label in [(1,"l"),(-1,"r")]:
 fin("pectoral_"+label,(367,266),[(350,249),(380,243),(425,244),(471,249),(512,259),(537,276),(535,298),(510,318),(475,335),(445,343),(409,331),(378,311)],B["pectoral_"+label],side,.052,side*.072)
 fin("pelvic_"+label,(307,386),[(293,380),(320,382),(349,392),(371,413),(377,439),(371,480),(355,466),(329,442),(311,417)],B["pelvic_"+label],side,.035,side*.020)
fin("anal_1",(746,362),[(610,391),(650,413),(700,438),(737,446),(769,434),(800,401),(828,365),(854,334),(822,334),(775,348),(697,370)],B["anal_1"])
fin("anal_2",(965,309),[(869,324),(915,355),(952,377),(977,388),(997,365),(1015,331),(1034,302),(1021,293),(985,298),(941,311)],B["anal_2"])
# Cod's slender chin barbel: physical tapered tube, not a painted line.
def barbel():
  p=[];u=[];j=[];w=[];t=[]
  centers=[(44,335,2.9),(37,350,2.6),(30,365,2.0),(28,379,1.25),(29,391,.35)]
  for k,(px,py,r) in enumerate(centers):
    for m in range(9):
      a=m*math.tau/8;p.append(pixpos(px+r*math.cos(a),py,r*math.sin(a)/1200));u.append((px/1254,py/512));j.append((B["barbel"],B["head"],0,0));w.append((k/4,1-k/4,0,0))
  p=np.array(p)
  for k in range(4):
    for m in range(8):
      a=k*9+m;b=a+9;t.extend([(a,b,b+1),(a,b+1,a+1)])
  t=np.asarray(t,np.uint32);nn=normals(p,t)
  meshes.append(("chin_barbel",p,t,nn,np.array(u),np.array(j),np.array(w),1))
barbel()
# Small eye lens on either flank with photographic UV from the actual reference eye region.
def eye(side):
  cx,cy=143,233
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
      a=2*math.pi*k/16;px=cx+23*r*math.cos(a);py=cy+23*r*math.sin(a)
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
  self.raw=bytearray();self.j={"asset":{"version":"2.0","generator":"Sea Ledger independent cod reference loft/skin bake 4"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"materials":[],"skins":[],"animations":[],"accessors":[],"bufferViews":[],"buffers":[{}],"images":[],"textures":[],"samplers":[{"wrapS":33071,"wrapT":33071,"magFilter":9729,"minFilter":9987}]}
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
bodytex=g.tx(D+"/cod_skin_bake.jpg","image/jpeg");fintex=g.tx(D+"/cod_fin_bake.jpg","image/jpeg");normaltex=g.tx(D+"/cod_skin_normal.png","image/png")
j["materials"]=[{"name":"Baked Atlantic cod scales","pbrMetallicRoughness":{"baseColorTexture":{"index":bodytex},"metallicFactor":0,"roughnessFactor":.37},"normalTexture":{"index":normaltex,"scale":.35}},{"name":"Reference baked fins","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.64}},{"name":"Reference baked glossy eyes","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.28}}]
j["nodes"].append({"name":"zoo_cod","children":[1]})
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
clips={"Idle":(3.0,2,.10,0,0,True),"Idle_Look":(2.0,1,.12,.10,0,True),"Swim_Slow":(1.4,2,.24,0,0,True),"Swim_Fast":(1.0,2,.38,0,0,True),"Swim_Start":(1.0,2,.32,0,0,False),"Swim_Stop":(1.0,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(1.4,2,.24,0,-.20,False),"Dive":(1.4,2,.24,0,.20,False)}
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
g.save(D+"/zoo_cod_original.glb")
receipt={"species":"Gadus morhua (Atlantic cod)","sourceReferenceSha256":hashlib.sha256(raw_ref).hexdigest(),"sourceReferenceLibrary":"libfile_3d26799c0ff4819186d8d2e6d398e276","created":"Godot-only independently lofted body, own fin mesh, photographic reference bake and custom swimmer rig/motions","license":"PROJECT_ORIGINAL_ART","aiDisclosure":"Generated reference art; independently written modeling/baking/animation code; Steam AI disclosure required","noRobloxSource":True,"triangles":sum(len(m[2]) for m in meshes),"meshes":1,"materialSurfaces":3,"sourceMeshParts":len(meshes),"bones":len(bones),"clips":list(clips),"bodyTexture":"1024x512 circumferential side/top bake","finTexture":"1024x418 nearest-filled side projection","normalTexture":"512x256 band-limited source scale detail","status":"REVIEW_ONLY"}
receipt["numericRepair"]=mesh_repair_receipt
receipt["glbSha256"]=hashlib.sha256(open(D+"/zoo_cod_original.glb","rb").read()).hexdigest();receipt["bytes"]=os.path.getsize(D+"/zoo_cod_original.glb")
json.dump(receipt,open(D+"/cod_receipt.json","w"),indent=2);print(json.dumps(receipt,ensure_ascii=False))

