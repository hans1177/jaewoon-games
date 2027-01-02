#!/usr/bin/env python3
"""Original Godot Atlantic salmon from an independently generated side/top/head sheet.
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
assert hashlib.sha256(raw_ref).hexdigest()=="594b54daf22f3395279f10a1cc8917c5b45b26a616353ea628bf3b0d5bdd19e6"
R=np.asarray(Image.open(ref).convert("RGB"),dtype=np.float32)/255
assert R.shape==(1254,1254,3)
# Profile upper/lower edge and top-view width; direct visual landmark samples in reference pixels.
XP=np.array([18,40,75,115,150,200,250,320,400,480,560,640,720,800,880,950,1010,1050,1090,1120],float)
UP=np.array([274,260,243,224,210,190,173,157,145,136,134,140,148,160,176,185,200,207,208,243],float)
DN=np.array([324,328,342,356,370,385,397,410,415,420,418,412,403,389,366,334,313,311,310,274],float)
TL=np.array([670,650,633,619,610,603,597,592,587,587,589,595,602,612,622,634,644,650,650,675],float)
TR=np.array([694,713,732,740,750,759,767,771,774,774,772,765,756,745,735,721,714,709,709,681],float)
up,dn,tl,tr=[PchipInterpolator(XP,v) for v in [UP,DN,TL,TR]]
from head_cap import cap_position,front_uv,blend_front_patch
head_base=95
head_landmarks={'cx': 630, 'sx': 1.28, 'eye_fy': 1050, 'eye_sy': 278, 'sy': 1.5714285714285714, 'crop': [485, 875, 770, 1220], 'nose_x': 18, 'mouth_x': 630, 'mouth_y': 1105, 'mouth_w': 73, 'mouth_h': 29, 'mouth_depth': 0.053}
head_center=(up(head_base)+dn(head_base))*.5;head_rh=(dn(head_base)-up(head_base))*.5/1200;head_rw=(tr(head_base)-tl(head_base))*.5/1200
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
fx=630+(tr(xx)-tl(xx))*.5*np.sin(ang)*1.28
fy=1050+(sy-278)*(55.0/35.0)
front_col=sample(R,fx,fy)
front_mix=np.clip(1-(xx-30)/115,0,1)
front_mix=front_mix*front_mix*(3-2*front_mix)
# Front reference oral ellipse. Use the exact front panel where the skin approaches the mouth.
mouth_rad=((fx-630)/73)**2+((fy-1105)/29)**2
mouth_blend=np.clip(1-mouth_rad,0,1)*np.clip((155-xx)/85,0,1)*.94
front_mix=np.maximum(front_mix,mouth_blend)
col=col*(1-front_mix[...,None])+front_col*front_mix[...,None]
# Periodic dorsal UV seam: feather both wrapped edge bands to equal matched colors.
for k in range(16):
  a=col[k].copy();b=col[-1-k].copy();w=(1-k/16)**2
  mean=(a+b)*.5
  col[k]=a*(1-w)+mean*w;col[-1-k]=b*(1-w)+mean*w
# Preserve photo scale detail; texture has lighting but no generated normal from source other than the reference.
wrap_img=Image.fromarray(np.uint8(np.clip(col,0,1)*255+.5),"RGB").resize((768,512),Image.Resampling.LANCZOS)
front_patch=blend_front_patch(R,col,head_base,XP[0],XP[-1],head_center,head_rh,head_rw,head_landmarks)
body_img=Image.new("RGB",(1024,512),(105,105,105));body_img.paste(wrap_img,(0,0));body_img.paste(front_patch,(772,56))
# Replicate edge colors into gutters for stable filtering.
body_img.paste(wrap_img.crop((767,0,768,512)).resize((4,512)),(768,0))

side_img=Image.fromarray(np.uint8(np.clip(sidefill,0,1)*255+.5),"RGB").resize((1024,418),Image.Resampling.LANCZOS)
# Normal map from band-limited scale detail (not broad painted shading).
atlas=np.asarray(body_img,dtype=np.float32)/255
luma=(atlas[...,0]*.2126+atlas[...,1]*.7152+atlas[...,2]*.0722)
detail=gaussian_filter(luma,.7)-gaussian_filter(luma,4.5)
gy=(np.roll(detail,-1,axis=0)-np.roll(detail,1,axis=0))*.5;gx=np.gradient(detail,axis=1);nm=np.stack([-gx*2.2,-gy*1.5,np.ones_like(gx)],-1);nm/=np.linalg.norm(nm,axis=-1,keepdims=True)
normal_img=Image.fromarray(np.uint8(np.clip(nm*.5+.5,0,1)*255+.5),"RGB").resize((512,256),Image.Resampling.LANCZOS)
body_img.save(D+"/salmon_skin_bake.jpg",quality=91)
side_img.save(D+"/salmon_fin_bake.jpg",quality=90)
normal_img.save(D+"/salmon_skin_normal.png",optimize=True)
def pixpos(px,py,x):return np.array([x,(310-py)/1200,(627-px)/1200],float)
# bones: model +Z forward, root and axial spine chain, dedicated pectoral/pelvic/dorsal/anal rays.
bones=[("root",None,[0,0,0]),("head",0,[0,.015,.43]),("spine_1",1,[0,.0,.25]),("spine_2",2,[0,.0,.10]),("spine_3",3,[0,.0,-.05]),("spine_4",4,[0,.0,-.20]),("peduncle",5,[0,.0,-.34]),("tail",6,[0,.0,-.36])]
for n,pa,px,py,x in [("pectoral_l",2,275,360,.075),("pectoral_r",2,275,360,-.075),("pelvic_l",4,622,410,.018),("pelvic_r",4,622,410,-.018),("dorsal",3,615,143,0),("adipose",6,950,192,0),("anal",5,892,347,0)]:
  bones.append((n,pa,pixpos(px,py,x).tolist()))
B={n:i for i,(n,p,o) in enumerate(bones)}
ax=np.array([bones[i][2][2] for i in range(1,8)])
def axis_bind(z):
  q=np.searchsorted(-ax,-z); q=int(np.clip(q,1,len(ax)-1));a,b=q,q+1;f=float(np.clip((ax[q-1]-z)/max(1e-8,ax[q-1]-ax[q]),0,1))
  return (a,b,0,0),(1-f,f,0,0)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
meshes=[]
# 40 body rings; 24 angular subdivisions with seam duplication. Closed axial endpoint caps.
nx=39;nt=27
xs=np.concatenate([np.array([head_base,head_base+12,head_base+25,head_base+43,head_base+65,180]),np.linspace(180,XP[-1],34)[1:]])
pv=[];uv=[];joints=[];weights=[]
for i,x in enumerate(xs):
  center=(up(x)+dn(x))*.5;rh=(dn(x)-up(x))*.5/1200;rw=(tr(x)-tl(x))*.5/1200
  for j in range(nt):
    a=j/(nt-1)*2*math.pi
    yy=center-rh*1200*math.cos(a)
    p=pixpos(x,yy,rw*math.sin(a))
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
# True continuous anterior face dome: 5 radial inner rings and an oral relief.
# The side body ring remains at the actual measured joined cross-section.
cap_faces_start=len(tri);prev=0;cap_rings=[]
for ir in range(5,0,-1):
 r=ir/6;first=len(pv);cap_rings.append(first)
 for j in range(nt):
  angle=j/(nt-1)*math.tau
  q=cap_position(r,angle,head_base,head_center,head_rh,head_rw,head_landmarks)
  pv=np.vstack((pv,q));uv.append(front_uv(q[0],310-q[1]*1200,head_landmarks));joints.append((B["head"],0,0,0));weights.append((1,0,0,0))
 faces=[]
 for j in range(nt-1):
  a=prev+j;b=first+j;faces.extend([(a,b,b+1),(a,b+1,a+1)])
 faces=np.asarray(faces,np.uint32)
 fn=np.cross(pv[faces[:,1]]-pv[faces[:,0]],pv[faces[:,2]]-pv[faces[:,0]])
 if fn[:,2].sum()<0:faces=faces[:,::-1]
 tri=np.vstack((tri,faces));prev=first
q=cap_position(0,0,head_base,head_center,head_rh,head_rw,head_landmarks)
idx=len(pv);pv=np.vstack((pv,q));uv.append(front_uv(q[0],310-q[1]*1200,head_landmarks));joints.append((B["head"],0,0,0));weights.append((1,0,0,0))
faces=np.asarray([(idx,prev+j,prev+j+1) for j in range(nt-1)],np.uint32)
fn=np.cross(pv[faces[:,1]]-pv[faces[:,0]],pv[faces[:,2]]-pv[faces[:,0]])
if fn[:,2].sum()<0:faces=faces[:,::-1]
tri=np.vstack((tri,faces));cap_faces_end=len(tri)
ring=(nx-1)*nt;cap=pv[ring:ring+nt-1].mean(0)
idx=len(pv);pv=np.vstack((pv,cap));uv.append((uv[ring][0],.5));jj,ww=axis_bind(cap[2]);joints.append(jj);weights.append(ww)
faces=np.asarray([(idx,ring+k,ring+k+1) for k in range(nt-1)],np.uint32)
nn=np.cross(pv[faces[:,1]]-pv[faces[:,0]],pv[faces[:,2]]-pv[faces[:,0]])
if nn[:,2].sum()>0:faces=faces[:,::-1]
tri=np.vstack((tri,faces))
# Compute smooth normals with seam averaging; actual fins can remain flat but smooth in their surface.
def normals(p,t):
  n=np.zeros_like(p);q=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
  for i in range(3):np.add.at(n,t[:,i],q)
  return norm(n)
n=normals(pv,tri)
for i in range(nx):
 a=i*nt;b=a+nt-1;k=norm(n[a]+n[b]);n[a]=k;n[b]=k
# Share true normals across the joined ring, duplicate UVs only (no geometric gap).
for ir in cap_rings:
 k=norm(n[ir]+n[ir+nt-1]);n[ir]=k;n[ir+nt-1]=k
uv=np.array(uv);joints=np.array(joints);weights=np.array(weights)
joined={}
for vi in range(nt):
 q=pv[vi];joined[vi]=len(pv);pv=np.vstack((pv,q));n=np.vstack((n,n[vi]));uv=np.vstack((uv,front_uv(q[0],310-q[1]*1200,head_landmarks)));joints=np.vstack((joints,joints[vi]));weights=np.vstack((weights,weights[vi]))
for i in range(cap_faces_start,cap_faces_end):
 for j in range(3):
  if int(tri[i,j]) in joined:tri[i,j]=joined[int(tri[i,j])]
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
  p=np.array(ps);t=np.array([(0,i,i+1) for i in range(1,len(ps)-1)],np.uint32)
  normal=normals(p,t)
  jj=[];ww=[]
  for k,pos in enumerate(p):
    if k==0:
      a,w=axis_bind(pos[2]);jj.append((a[0],bone,0,0));ww.append((.8,.2,0,0))
    else:jj.append((bone,0,0,0));ww.append((1,0,0,0))
  meshes.append((name,p,t,normal,np.array(tex),np.array(jj),np.array(ww),1))
# Adult Atlantic salmon: one true dorsal, fleshy adipose fin, paired pectoral/pelvic, anal and shallow-fork caudal.
fin("dorsal",(625,143),[(538,136),(579,94),(615,59),(649,39),(655,49),(673,78),(689,103),(706,121),(725,138),(702,147),(654,148)],B["dorsal"])
fin("tail_shallow_fork",(1104,259),[(1063,207),(1101,178),(1148,141),(1195,113),(1232,97),(1242,99),(1236,131),(1227,181),(1216,235),(1212,259),(1219,298),(1229,355),(1241,418),(1240,426),(1218,422),(1183,409),(1141,382),(1092,345),(1063,321)],B["tail"])
for side,label in [(1,"l"),(-1,"r")]:
 fin("pectoral_"+label,(275,360),[(266,355),(298,348),(343,349),(383,355),(414,365),(425,376),(413,385),(391,394),(360,400),(330,390),(300,378)],B["pectoral_"+label],side,.055,side*.075)
 fin("pelvic_"+label,(619,410),[(609,404),(636,398),(668,399),(696,408),(714,418),(717,441),(715,468),(702,468),(679,455),(651,438),(630,421)],B["pelvic_"+label],side,.045,side*.018)
fin("anal",(894,351),[(837,376),(864,394),(894,415),(925,425),(934,422),(942,389),(951,354),(957,326),(936,326),(899,343),(866,364)],B["anal"])
# The adipose fin is fleshy, with a closed lenticular cross-section rather than a flat triangular plane.
def adipose():
 p=[];uv=[];j=[];w=[];t=[]
 # x, dorsal base y, top y, half-width px
 rings=[(919,183,182,1),(932,188,178,4),(944,192,173,7),(955,195,171,8),(966,197,174,6),(975,197,181,3),(981,197,196,1)]
 for ix,(x,base,top,width) in enumerate(rings):
  c=(base+top)/2;rh=max(.5,(base-top)/2)
  for k in range(13):
   a=k*math.tau/12;yy=c+rh*math.cos(a);p.append(pixpos(x,yy,width*math.sin(a)/1200));uv.append((x/1254,yy/512))
   j.append((B["adipose"],B["peduncle"],0,0));wf=.35+.65*math.sin(a/2)**2;w.append((wf,1-wf,0,0))
 p=np.array(p)
 for ix in range(len(rings)-1):
  for k in range(12):
   a=ix*13+k;b=a+13;t.extend([(a,b,b+1),(a,b+1,a+1)])
 for start,axis in [(0,1),((len(rings)-1)*13,-1)]:
  idx=len(p);cap=p[start:start+12].mean(0);p=np.vstack((p,cap));uv.append(uv[start]);j.append((B["adipose"],0,0,0));w.append((1,0,0,0))
  faces=np.array([(idx,start+k,start+k+1) for k in range(12)],np.uint32);nn=np.cross(p[faces[:,1]]-p[faces[:,0]],p[faces[:,2]]-p[faces[:,0]])
  if nn[:,2].sum()*axis<0:faces=faces[:,::-1]
  t.extend(faces.tolist())
 t=np.asarray(t,np.uint32)
 # Make consistent exterior normals on the lenticular lobe.
 nn=normals(p,t)
 meshes.append(("adipose_fleshy",p,t,nn,np.array(uv),np.array(j),np.array(w),1))
adipose()
# Small eye lens on either flank with photographic UV from the actual reference eye region.
def eye(side):
  cx,cy=114,278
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
    return q,( (cx+16*r*math.cos(a))/1254,(cy-16*r*math.sin(a))/512 )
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
from fish_gltf import GLB
g=GLB('Sea Ledger independent salmon radial head master 2');j=g.j
bodytex=g.tx(D+"/salmon_skin_bake.jpg","image/jpeg");fintex=g.tx(D+"/salmon_fin_bake.jpg","image/jpeg");normaltex=g.tx(D+"/salmon_skin_normal.png","image/png")
j["materials"]=[{"name":"Baked Atlantic salmon scales","pbrMetallicRoughness":{"baseColorTexture":{"index":bodytex},"metallicFactor":0,"roughnessFactor":.52},"normalTexture":{"index":normaltex,"scale":.35}},{"name":"Reference baked fins","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.64}},{"name":"Reference baked glossy eyes","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.28}}]
j["nodes"].append({"name":"zoo_salmon","children":[1]})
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
from swim_motion import add_swim_clips
clips={"Idle":(3.0,2,.10,0,0,True),"Idle_Look":(2.0,1,.12,.10,0,True),"Swim_Slow":(1.1,2,.30,0,0,True),"Swim_Fast":(.75,2,.43,0,0,True),"Swim_Start":(1.0,2,.32,0,0,False),"Swim_Stop":(1.0,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(1.1,2,.30,0,-.20,False),"Dive":(1.1,2,.30,0,.20,False)}
add_swim_clips(g,j,bones,clips,1.4)
g.save(D+"/zoo_salmon_original.glb")
receipt={"species":"Salmo salar (Atlantic salmon)","sourceReferenceSha256":hashlib.sha256(raw_ref).hexdigest(),"sourceReferenceLibrary":"libfile_c2a293cfb1a48191ad0151441c480b65","created":"Godot-only independently lofted body, own fin mesh, photographic reference bake and custom swimmer rig/motions","license":"PROJECT_ORIGINAL_ART","aiDisclosure":"Generated reference art; independently written modeling/baking/animation code; Steam AI disclosure required","noRobloxSource":True,"triangles":sum(len(m[2]) for m in meshes),"meshes":1,"materialSurfaces":3,"sourceMeshParts":len(meshes),"bones":len(bones),"clips":list(clips),"bodyTexture":"1024x512 circumferential side/top and landmark-aligned frontal oral bake","finTexture":"1024x418 nearest-filled side projection","normalTexture":"512x256 band-limited source scale detail","status":"REVIEW_ONLY"}
receipt["multiViewFinRepair"]=mv_receipt
receipt["frontMaster"]={"mode":"closed nonplanar radial head dome with mouth relief and blended actual front atlas seam","headJoinPx":head_base,"interiorRings":5,"mouthDepthMeters":head_landmarks["mouth_depth"]}
receipt["numericRepair"]=mesh_repair_receipt
receipt["motionRecipe"]={"fps":30,"axialStiffnessPower":1.4,"swimSlowSeconds":clips["Swim_Slow"][0],"swimFastSeconds":clips["Swim_Fast"][0],"source":"own parametric bone rotations; runtime displacement not implied"}
receipt["glbSha256"]=hashlib.sha256(open(D+"/zoo_salmon_original.glb","rb").read()).hexdigest();receipt["bytes"]=os.path.getsize(D+"/zoo_salmon_original.glb")
json.dump(receipt,open(D+"/salmon_receipt.json","w"),indent=2);print(json.dumps(receipt,ensure_ascii=False))

