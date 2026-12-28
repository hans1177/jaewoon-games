#!/usr/bin/env python3
"""Original Godot Atlantic bluefin tuna representative from an independently generated side/top/head sheet.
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
assert hashlib.sha256(raw_ref).hexdigest()=="2c9043444eaeb1ef76c569760d5cdcf7bd9d14955d93b13b3ef20253bbf2290b"
R=np.asarray(Image.open(ref).convert("RGB"),dtype=np.float32)/255
assert R.shape==(1254,1254,3)
# Profile upper/lower edge and top-view width; direct visual landmark samples in reference pixels.
XP=np.array([18,40,80,120,170,230,300,360,420,500,580,660,740,820,900,970,1030,1070,1100,1130],float)
UP=np.array([249,233,205,185,164,145,128,110,102,99,107,118,141,164,196,227,250,252,257,260],float)
DN=np.array([302,337,352,367,383,398,410,416,420,420,411,397,378,356,327,295,285,282,284,282],float)
TL=np.array([690,680,645,616,600,585,570,565,565,570,580,596,616,640,658,674,682,683,685,690],float)
TR=np.array([714,729,749,771,786,800,808,813,814,808,799,783,766,746,726,710,704,703,701,700],float)
from multiview_infer import refine_profiles
(UP,DN,TL,TR),profile_receipt=refine_profiles(R,XP,UP,DN,TL,TR)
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
# Blend the actual front/head panel into the forward-facing snout only.
# This removes the mirrored side seam at the lips while preserving the side iris/markings.
fx=619+(tr(xx)-tl(xx))*.5*np.sin(ang)*1.10
fy=1049+(sy-250)*(47.0/35.0)
front_col=sample(R,fx,fy)
front_mix=np.clip(1-(xx-30)/115,0,1)
front_mix=front_mix*front_mix*(3-2*front_mix)
# Front reference oral ellipse. Use the exact front panel where the skin approaches the mouth.
mouth_rad=((fx-619)/72)**2+((fy-1096)/28)**2
mouth_blend=np.clip(1-mouth_rad,0,1)*np.clip((155-xx)/85,0,1)*.94
front_mix=np.maximum(front_mix,mouth_blend)
col=col*(1-front_mix[...,None])+front_col*front_mix[...,None]
# Preserve photo scale detail; texture has lighting but no generated normal from source other than the reference.
wrap_img=Image.fromarray(np.uint8(np.clip(col,0,1)*255+.5),"RGB").resize((768,512),Image.Resampling.LANCZOS)
front_patch=Image.fromarray(np.uint8(np.clip(R[875:1240,470:770],0,1)*255+.5),"RGB").resize((248,400),Image.Resampling.LANCZOS)
body_img=Image.new("RGB",(1024,512),(105,105,105));body_img.paste(wrap_img,(0,0));body_img.paste(front_patch,(772,56))
# Replicate edge colors into gutters for stable filtering.
body_img.paste(wrap_img.crop((767,0,768,512)).resize((4,512)),(768,0))

side_img=Image.fromarray(np.uint8(np.clip(sidefill,0,1)*255+.5),"RGB").resize((1024,418),Image.Resampling.LANCZOS)
# Normal map from band-limited scale detail (not broad painted shading).
atlas=np.asarray(body_img,dtype=np.float32)/255
luma=(atlas[...,0]*.2126+atlas[...,1]*.7152+atlas[...,2]*.0722)
detail=gaussian_filter(luma,.7)-gaussian_filter(luma,4.5)
gy,gx=np.gradient(detail);nm=np.stack([-gx*2.2,-gy*1.5,np.ones_like(gx)],-1);nm/=np.linalg.norm(nm,axis=-1,keepdims=True)
normal_img=Image.fromarray(np.uint8(np.clip(nm*.5+.5,0,1)*255+.5),"RGB").resize((512,256),Image.Resampling.LANCZOS)
body_img.save(D+"/tuna_skin_bake.jpg",quality=91)
side_img.save(D+"/tuna_fin_bake.jpg",quality=90)
normal_img.save(D+"/tuna_skin_normal.png",optimize=True)
def pixpos(px,py,x):return np.array([x,(310-py)/1200,(627-px)/1200],float)
# bones: model +Z forward, root and axial spine chain, dedicated pectoral/pelvic/dorsal/anal rays.
bones=[("root",None,[0,0,0]),("head",0,[0,.015,.43]),("spine_1",1,[0,.0,.25]),("spine_2",2,[0,.0,.10]),("spine_3",3,[0,.0,-.05]),("spine_4",4,[0,.0,-.20]),("peduncle",5,[0,.0,-.34]),("tail",6,[0,.0,-.36])]
for n,pa,px,py,x in [("pectoral_l",2,360,263,.094),("pectoral_r",2,360,263,-.094),("pelvic_l",3,355,414,.016),("pelvic_r",3,355,414,-.016),("dorsal_1",3,486,110,0),("dorsal_2",5,730,145,0),("anal",5,770,366,0)]:
  bones.append((n,pa,pixpos(px,py,x).tolist()))
B={n:i for i,(n,p,o) in enumerate(bones)}
ax=np.array([bones[i][2][2] for i in range(1,8)])
def axis_bind(z):
  q=np.searchsorted(-ax,-z); q=int(np.clip(q,1,len(ax)-1));a,b=q,q+1;f=float(np.clip((ax[q-1]-z)/max(1e-8,ax[q-1]-ax[q]),0,1))
  return (a,b,0,0),(1-f,f,0,0)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
meshes=[]
# 40 body rings; 24 angular subdivisions with seam duplication. Closed axial endpoint caps.
nx=45;nt=27
xs=np.concatenate([np.array([18,24,30,38,45,52,60,70,80,90,105,120,140,160,180]),np.linspace(180,XP[-1],31)[1:]])
pv=[];uv=[];joints=[];weights=[]
for i,x in enumerate(xs):
  center=(up(x)+dn(x))*.5;rh=(dn(x)-up(x))*.5/1200;rw=(tr(x)-tl(x))*.5/1200
  for j in range(nt):
    a=j/(nt-1)*2*math.pi
    yy=center-rh*1200*math.cos(a)
    p=pixpos(x,yy,rw*math.sin(a))
    # Shallow upper/lower jaw separation inferred from the head and side views,
    # retaining a closed surface. It is not an open articulated mouth.
    fx=619+rw*1200*math.sin(a)*1.10;fy=1049+(yy-250)*(47.0/35.0)
    roral=math.sqrt(((fx-619)/72)**2+((fy-1096)/28)**2)
    front=math.exp(-((x-65)/72)**2)
    # A rounded concavity and raised lip ring, with no topological hole in body master.
    oral=np.clip((1.05-roral)/.40,0,1)
    oral=oral*oral*(3-2*oral)
    p[2]-=.050*oral*front
    p[2]+=.006*math.exp(-((roral-1)/.20)**2)*front
    pv.append(p);uv.append(((x-XP[0])/(XP[-1]-XP[0])*(767/1023),j/(nt-1)))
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
# Planar UV on genuinely anterior-facing triangles uses the actual head source rather than
# pinching the circumferential side texture into the longitudinal cap.
uv=np.array(uv);joints=np.array(joints);weights=np.array(weights)
face_n=np.cross(pv[tri[:,1]]-pv[tri[:,0]],pv[tri[:,2]]-pv[tri[:,0]])
face_n=norm(face_n)
face_center=pv[tri].mean(1)
front_faces=(face_n[:,2]>.50)&(face_center[:,2]>(627-142)/1200)
new_tri=tri.copy()
lookup={}
for fi in np.where(front_faces)[0]:
 for k,vi in enumerate(tri[fi]):
  vi=int(vi)
  if vi not in lookup:
   q=pv[vi];px=619+q[0]*1200*1.10;py=1049+((310-q[1]*1200)-250)*(47.0/35.0)
   texu=(772+np.clip((px-470)/300,0,1)*247)/1023
   texv=(56+np.clip((py-875)/365,0,1)*399)/511
   lookup[vi]=len(pv);pv=np.vstack((pv,q));n=np.vstack((n,n[vi]));uv=np.vstack((uv,[texu,texv]));joints=np.vstack((joints,joints[vi]));weights=np.vstack((weights,weights[vi]))
  new_tri[fi,k]=lookup[vi]
tri=new_tri
meshes.append(("body",pv,tri,n,uv,joints,weights,0))
# Thin fins: profile outline and radial rib fan, actual slight cupping. Separate proper paired fins.
def fin(name,base,outline,bone,side=0,spread=0.0,base_x=0.0):
  if side:
    cx,cy=base;mid=(up(cx)+dn(cx))*.5;rh=(dn(cx)-up(cx))*.5;rw=(tr(cx)-tl(cx))*.5/1200
    # Insert the actual root to 87% of the elliptical skin cross-section.
    base_x=side*rw*math.sqrt(max(.0,1-((cy-mid)/max(1.,rh))**2))*.87
  ps=[pixpos(base[0],base[1],base_x)];tex=[(base[0]/1254,base[1]/512)]
  for i,(x,y) in enumerate(outline):
    dx=float(x-base[0]);dy=float(y-base[1]);edge=math.hypot(dx,dy)/1200
    lateral=base_x+side*spread*(.35+.65*min(1.,edge/.15)); lateral+=.003*math.sin(i*1.5)
    ps.append(pixpos(x,y,lateral));tex.append((x/1254,y/512))
  p=np.array(ps)
  if side:
    # Real shallow membrane camber: keep outer silhouette and attached root, add one
    # interior radial ring for smooth shape instead of a flat triangular plywood fan.
    count=len(ps)-1;outer=p[1:];inner=p[0]+(outer-p[0])*.53
    camber=np.sin(np.linspace(0,np.pi,count))
    inner[:,1]-=.006*camber;inner[:,0]+=side*.004*camber
    p=np.vstack((p[0],inner,outer))
    tex=np.vstack((tex[0],np.asarray(tex[0])+(np.asarray(tex[1:])-np.asarray(tex[0]))*.53,np.asarray(tex[1:])))
    faces=[]
    for k in range(count-1):
      a=1+k;b=1+count+k
      faces.extend([(0,a,a+1),(a,b,b+1),(a,b+1,a+1)])
    t=np.array(faces,np.uint32)
  else:t=np.array([(0,i,i+1) for i in range(1,len(ps)-1)],np.uint32)
  normal=normals(p,t)
  jj=[];ww=[]
  for k,pos in enumerate(p):
    if k==0:
      a,w=axis_bind(pos[2]);jj.append((a[0],bone,0,0));ww.append((.8,.2,0,0))
    else:jj.append((bone,0,0,0));ww.append((1,0,0,0))
  meshes.append((name,p,t,normal,np.array(tex),np.array(jj),np.array(ww),1))
# Atlantic bluefin as a representative of the existing generic tuna kind.
# Two separated dorsals, lunate caudal fin, one anal, yellow dorsal/anal finlets.
fin("spiny_dorsal",(494,109),[(350,110),(374,77),(400,45),(440,6),(446,26),(453,28),(466,42),(478,54),(495,64),(506,76),(526,80),(539,87),(555,89),(572,94),(596,98),(618,103),(636,111),(575,111),(510,108)],B["dorsal_1"])
fin("soft_dorsal",(732,139),[(665,116),(699,94),(744,66),(789,48),(776,68),(763,97),(756,119),(762,132),(775,145),(744,146),(708,130)],B["dorsal_2"])
fin("lunate_tail",(1104,268),[(1054,252),(1091,206),(1130,156),(1182,104),(1220,80),(1246,71),(1230,92),(1204,133),(1177,185),(1156,239),(1147,268),(1157,312),(1180,366),(1208,421),(1244,478),(1229,475),(1201,459),(1160,427),(1112,375),(1061,284)],B["tail"])
for side,j in [(1,"l"),(-1,"r")]:
 fin("pectoral_"+j,(361,266),[(351,258),(389,243),(427,231),(470,226),(514,224),(553,224),(587,229),(615,235),(600,244),(560,258),(519,276),(474,294),(430,307),(404,294),(378,281)],B["pectoral_"+j],side,.073,side*.094)
 fin("pelvic_"+j,(354,413),[(344,410),(368,415),(389,425),(410,445),(426,466),(439,492),(424,486),(405,472),(384,448),(363,426)],B["pelvic_"+j],side,.035,side*.016)
fin("anal",(758,375),[(711,386),(738,405),(763,427),(792,445),(817,456),(806,435),(795,413),(789,390),(795,369),(803,363),(771,376)],B["anal"])
for i,(x,y,dx,dy) in enumerate([(770,146,15,7),(802,159,18,6),(845,176,18,8),(889,195,17,7),(929,211,17,9),(964,226,14,7),(995,238,13,7),(1024,249,13,6)]):
 fin("dorsal_finlet_"+str(i+1),(x+dx*.5,y+2),[(x,y),(x+dx*.6,y-dy),(x+dx,y+4)],B["spine_4"] if i<4 else B["peduncle"])
for i,(x,y,dx,dy) in enumerate([(788,365,15,7),(815,361,18,8),(851,346,17,7),(893,328,18,8),(930,316,17,8),(965,304,15,7),(995,294,14,6),(1024,285,13,5)]):
 fin("anal_finlet_"+str(i+1),(x+dx*.5,y-1),[(x,y),(x+dx*.65,y+dy),(x+dx,y-3)],B["spine_4"] if i<4 else B["peduncle"])
# Small eye lens on either flank with photographic UV from the actual reference eye region.
def eye(side):
  cx,cy=137,250
  def surf(px,py):
    center=(up(px)+dn(px))*.5;r=(dn(px)-up(px))*.5
    w=(tr(px)-tl(px))*.5/1200
    return side*w*math.sqrt(max(.02,1-((py-center)/max(1.,r))**2))
  center=pixpos(cx,cy,surf(cx,cy))
  tangent=np.array([side*.56,0,-.8285]);vertical=np.array([0,1,0])
  normal_axis=np.array([side*.8285,0,.56])
  p=[];ue=[];t=[]
  def point(r,a):
    # Lens is anatomically oblique (front and lateral views); cap lies on actual head skin.
    q=center+.0135*r*math.cos(a)*tangent+.014*r*math.sin(a)*vertical
    q+=normal_axis*(.0015+.006*(1-r*r))
    px=627-q[2]*1200;py=310-q[1]*1200
    q[0]=side*max(abs(q[0]),abs(surf(np.clip(px,XP[0],XP[-1]),py))+.0007)
    return q,( (cx+20*r*math.cos(a))/1254,(cy-20*r*math.sin(a))/512 )
  q,v=point(0,0);p.append(q);ue.append(v)
  for ir in range(1,4):
    r=ir/3
    for k in range(17):
      q,v=point(r,2*math.pi*k/16);p.append(q);ue.append(v)
  for k in range(16):t.append((0,1+k,2+k))
  for ir in range(2):
    for k in range(16):
      a=1+ir*17+k;b=a+17;t.extend([(a,b,b+1),(a,b+1,a+1)])
  p=np.array(p);t=np.asarray(t,np.uint32);n=normals(p,t)
  if np.mean(n[:,0])*side<0:t=t[:,::-1];n=normals(p,t)
  meshes.append(("eye_"+str(side),p,t,n,np.array(ue),np.tile([B["head"],0,0,0],(len(p),1)),np.tile([1,0,0,0],(len(p),1)),2))
eye(1);eye(-1)
# Automatically reconcile lateral paired-fin spread with the measured top silhouette.
# Side and frontal source panels use inconsistent scale/fin poses, so do not force
# the full front width. Bound this correction to the actual top reference and 1.8x.
from multiview_infer import extract_views
mv_receipt={"mode":"prior_only"}
try:
  topmask=extract_views(R)["top"];yy,xx=np.where(topmask)
  allp=np.concatenate([m[1] for m in meshes])
  target=float((yy.max()-yy.min()+1)/(xx.max()-xx.min()+1)*(allp[:,2].max()-allp[:,2].min()))
  before=float(allp[:,0].max()-allp[:,0].min())
  max_scale=1.0
  corrected=[]
  for m in meshes:
    name,p,t,n,u,j,w,mat=m
    if name.startswith(("pectoral_","pelvic_")) and target>before*1.04:
      root=float(p[0,0]);cur=float(np.max(np.abs(p[:,0]-root)))
      if cur>1e-6:
        # Only rotate/spread away from the actual inserted base; never move the root.
        factor=float(np.clip((target*.5-abs(root))/cur,1.,1.8))
        q=p.copy();q[:,0]=root+(p[:,0]-root)*factor
        n=normals(q,t);p=q;max_scale=max(max_scale,factor)
    corrected.append((name,p,t,n,u,j,w,mat))
  meshes=corrected
  allp=np.concatenate([m[1] for m in meshes])
  mv_receipt={"mode":"top_silhouette_bounded_fin_spread","sourceWidthPx":int(yy.max()-yy.min()+1),"sourceLengthPx":int(xx.max()-xx.min()+1),"targetWidth":target,"beforeWidth":before,"afterWidth":float(allp[:,0].max()-allp[:,0].min()),"maxFinScale":max_scale}
except ValueError as e:mv_receipt={"mode":"prior_only","reason":str(e)}
from mesh_repair import repair_parts
meshes, mesh_repair_receipt=repair_parts(meshes,len(bones))
# Write exact standalone glTF binary + native animations.
class GLB:
 def __init__(self):
  self.raw=bytearray();self.j={"asset":{"version":"2.0","generator":"Sea Ledger independent tuna multi-view loft/skin bake 2"},"scene":0,"scenes":[{"nodes":[0]}],"nodes":[],"meshes":[],"materials":[],"skins":[],"animations":[],"accessors":[],"bufferViews":[],"buffers":[{}],"images":[],"textures":[],"samplers":[{"wrapS":33071,"wrapT":33071,"magFilter":9729,"minFilter":9987}]}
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
bodytex=g.tx(D+"/tuna_skin_bake.jpg","image/jpeg");fintex=g.tx(D+"/tuna_fin_bake.jpg","image/jpeg");normaltex=g.tx(D+"/tuna_skin_normal.png","image/png")
j["materials"]=[{"name":"Baked Atlantic bluefin tuna representative scales","pbrMetallicRoughness":{"baseColorTexture":{"index":bodytex},"metallicFactor":0,"roughnessFactor":.37},"normalTexture":{"index":normaltex,"scale":.35}},{"name":"Reference baked fins","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.64}},{"name":"Reference baked glossy eyes","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.28}}]
j["nodes"].append({"name":"zoo_tuna","children":[1]})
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
clips={"Idle":(3.0,2,.10,0,0,True),"Idle_Look":(2.0,1,.12,.10,0,True),"Swim_Slow":(.93,2,.32,0,0,True),"Swim_Fast":(.62,2,.43,0,0,True),"Swim_Start":(1.0,2,.32,0,0,False),"Swim_Stop":(1.0,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(.93,2,.32,0,-.20,False),"Dive":(.93,2,.32,0,.20,False)}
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
    ratio=max(0,(bi-1)/6);ang=amp*ratio**2.6*math.sin(wave-ratio*2.3)*envelope+(turn*ratio*.35*envelope)
    arr.append(quat_axis(ang,1))
   elif bi==0:arr.append(quat_axis(pitch*(math.sin(math.pi*z) if not loop else math.sin(wave)),0))
   else:
    sign=-1 if bname.endswith("_r") else 1;ang=sign*(.045+.09*amp)*math.sin(wave+bi*.45)*envelope
    arr.append(quat_axis(ang,2 if bname.startswith(("pectoral","pelvic")) else 1))
  ai=g.acc(np.array(arr,dtype="<f4"),"VEC4",5126);an["samplers"].append({"input":ti,"output":ai,"interpolation":"LINEAR"});an["channels"].append({"sampler":len(an["samplers"])-1,"target":{"node":bi+1,"path":"rotation"}})
 j["animations"].append(an)
g.save(D+"/zoo_tuna_original.glb")
receipt={"species":"Thunnus thynnus (Atlantic bluefin tuna representative)","sourceReferenceSha256":hashlib.sha256(raw_ref).hexdigest(),"sourceReferenceGitBlob":"06d0a6bfdec5f47b91184a4f53679fe8661fc2e4","created":"Godot-only independently lofted body, own fin mesh, photographic reference bake and custom swimmer rig/motions","license":"PROJECT_ORIGINAL_ART","aiDisclosure":"Generated reference art; independently written modeling/baking/animation code; Steam AI disclosure required","noRobloxSource":True,"triangles":sum(len(m[2]) for m in meshes),"meshes":1,"materialSurfaces":3,"sourceMeshParts":len(meshes),"bones":len(bones),"clips":list(clips),"bodyTexture":"1024x512 circumferential side/top and landmark-aligned frontal oral bake","finTexture":"1024x418 nearest-filled side projection","normalTexture":"512x256 band-limited source scale detail","status":"REVIEW_ONLY"}
receipt["multiViewFinRepair"]=mv_receipt
receipt["visibleProfileInference"]=profile_receipt
receipt["runtimeSpeciesNote"]="Representative Atlantic bluefin for generic tuna kind; not an assertion of global species distribution."
receipt["numericRepair"]=mesh_repair_receipt
receipt["glbSha256"]=hashlib.sha256(open(D+"/zoo_tuna_original.glb","rb").read()).hexdigest();receipt["bytes"]=os.path.getsize(D+"/zoo_tuna_original.glb")
json.dump(receipt,open(D+"/tuna_receipt.json","w"),indent=2);print(json.dumps(receipt,ensure_ascii=False))

