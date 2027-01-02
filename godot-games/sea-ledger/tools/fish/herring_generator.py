#!/usr/bin/env python3
"""Original Godot fish loft from an independently generated side/top/head sheet.
No incoming geometry, skin, motion or material from another model. The reference is only a 2D source.
Body profile measured on the sheet; elliptical cross-sections lofted, side/top color projection baked
to circumferential UVs; fins and 14 joint swimmer rig generated; procedural keyframed motion.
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
source_hash=hashlib.sha256(raw_ref).hexdigest()
# Measured from independent 1254px sheets. Rows are x, upper, lower, dorsal half-width.
# Fin polygons are in side-view pixels. No mesh, texture or animation files imported.
profiles={
 'skipjack': (
 [(62,242,259,6),(100,200,269,36),(180,161,302,60),(270,131,323,72),(385,106,338,82),(500,99,342,87),(630,100,335,84),(745,114,318,75),(840,144,286,52),(920,177,253,30),(990,201,229,15),(1038,203,227,12)],
 610,(179,211,22),.72,1.85,
 [(407,108),(430,60),(438,77),(475,15),(476,46),(510,20),(514,44),(551,37),(570,62),(595,55),(612,81),(666,104)],
 [(1030,203),(1057,183),(1129,100),(1200,68),(1152,130),(1106,214),(1136,293),(1192,375),(1132,341),(1079,276),(1030,226)],
 [(346,217),(406,199),(465,192),(532,201),(475,221),(402,255),(365,242)],
 [(366,333),(421,345),(431,403),(390,371)],
 [(725,318),(825,295),(798,316),(822,357),(770,340)]),
 'seabream': (
 [(124,283,308,10),(154,240,336,32),(210,178,357,55),(280,131,375,72),(380,86,392,83),(476,74,395,90),(570,87,393,84),(670,114,390,70),(735,145,372,55),(800,178,322,40),(870,208,298,25),(920,214,296,17)],
 637,(233,218,26),1.22,1.36,
 [(381,91),(415,33),(422,60),(462,7),(455,42),(509,4),(496,40),(548,10),(531,44),(580,20),(565,50),(614,31),(594,57),(646,41),(626,65),(679,55),(651,78),(712,75),(690,100),(770,92),(821,112),(865,155),(878,196),(806,188)],
 [(905,216),(972,191),(1104,132),(1178,117),(1137,150),(1069,272),(1154,411),(1098,389),(985,329),(905,294)],
 [(379,281),(466,243),(541,226),(614,229),(544,263),(464,329),(390,326)],
 [(396,388),(484,393),(519,477),(453,444)],
 [(651,385),(720,370),(802,325),(857,321),(787,407),(741,426),(705,416)]),
 'seabass': (
 [(36,247,262,6),(70,211,285,35),(125,192,302,55),(195,163,325,72),(289,128,339,81),(390,106,345,86),(504,104,349,88),(637,118,339,81),(740,140,327,65),(834,168,302,49),(935,184,278,30),(996,184,274,23)],
 612,(171,204,21),.97,1.54,
 [(387,111),(400,81),(407,103),(427,57),(437,83),(473,34),(473,60),(513,21),(520,51),(547,19),(544,59),(580,38),(571,75),(603,59),(592,89),(624,82),(654,125)],
 [(986,186),(1043,173),(1159,117),(1217,102),(1209,177),(1189,231),(1218,358),(1173,350),(1060,295),(987,273)],
 [(352,253),(426,224),(510,206),(535,228),(508,274),(449,300),(363,286)],
 [(378,340),(474,350),(481,428),(423,395)],
 [(742,326),(863,291),(914,297),(880,390),(813,370)]),
 'croaker': (
 [(61,245,272,6),(92,211,296,37),(150,179,313,59),(230,145,327,74),(330,121,334,80),(430,116,336,82),(548,122,331,78),(650,137,320,62),(778,165,298,45),(872,192,280,29),(950,205,279,16)],
 611,(147,223,23),1.10,1.48,
 [(360,120),(433,50),(431,67),(461,40),(465,57),(492,56),(531,93),(562,108),(624,82),(705,97),(839,135),(927,173),(945,201),(886,197)],
 [(940,206),(1018,187),(1140,141),(1203,135),(1137,248),(1190,351),(1118,334),(1020,295),(940,275)],
 [(301,254),(366,234),(441,222),(469,237),(402,295),(330,288)],
 [(322,332),(390,342),(407,396),(362,373)],
 [(652,317),(792,285),(865,291),(812,324),(775,373),(713,355)])}
species='herring' if source_hash=="45d45805e353bd40bd7ee924379520970f52aa80e4f95361b3bf9f4957ec8d2c" else {'b430e8e7a59e88749114bcef1300ecbbf74c6323402e3a8735810aa20f5ebe17': 'croaker', '627ddb43732a9a5dce1b4efa3a5c1cd5d303376f038d43b83ffbdae2b9626190': 'sardine', 'e828775b50b96a9c2638437a679860ab6af726045e73eec2886275e210fec374': 'seabass', '0d2f1400a7eca8b40789a2a52ace60a8a46d896822bd8d5e6b0f9b8000dba17d': 'skipjack', 'd3d0f6041ededcaffe4948c7123a3b58971932f2375a8e68996c6be1efdb02b5': 'seabream'}.get(source_hash)
if not species: raise ValueError("unmeasured source")
sardine=species=="sardine"
custom=species in profiles
mid=258 if sardine else 310
if custom:
    rows,center,eye_data,pace,stiff,dorsal,tail,pectoral,pelvic,anal=profiles[species]
    XP,UP,DN,width=np.array(rows,float).T
    mid=(UP[-1]+DN[-1])/2
    TL,TR=center-width,center+width
R=np.asarray(Image.open(ref).convert("RGB"),dtype=np.float32)/255
assert R.shape==(1254,1254,3)
# Profile upper/lower edge and top-view width; direct visual landmark samples in reference pixels.
if sardine:
    # Side and dorsal bounds measured separately, skipping projecting fins.
    XP=np.array([59,70,90,115,150,200,260,310,370,430,500,540,600,670,730,780,840,910,970,1000,1020],float)
    UP=np.array([251,239,228,218,206,193,185,180,178,177,176,175,178,184,190,196,204,214,224,226,224])
    DN=np.array([262,273,286,298,311,322,332,337,341,340,338,337,335,330,326,321,314,304,288,287,291])
    TL=np.array([629,619,608,601,589,582,577,573,571,570,571,572,575,581,587,592,598,607,616,619,621])
    TR=np.array([646,654,666,674,686,691,697,700,702,703,703,702,698,694,688,682,676,668,659,656,654])
elif not custom:
    XP=np.array([29,50,80,115,160,220,300,400,500,600,700,800,900,980,1035,1060],float)
    UP=np.array([307,286,269,252,236,214,199,187,183,184,192,211,235,254,263,267],float)
    DN=np.array([315,331,352,371,388,401,416,424,425,419,407,386,361,340,335,333],float)
    TL=np.array([683,660,646,630,619,612,605,605,610,620,634,649,663,671,675,677],float)
    TR=np.array([690,707,723,736,745,751,758,763,760,750,736,720,707,700,695,692],float)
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
body_img.save(D+"/"+species+"_skin_bake.jpg",quality=91)
side_img.save(D+"/"+species+"_fin_bake.jpg",quality=90)
normal_img.save(D+"/"+species+"_skin_normal.png",optimize=True)
def pixpos(px,py,x):return np.array([x,(mid-py)/1200,(627-px)/1200],float)
# bones: model +Z forward, root and axial spine chain, dedicated pectoral/pelvic/dorsal/anal rays.
if custom:
    bones=[("root",None,[0,0,0])]
    for i,(name,x) in enumerate(zip(("head","spine_1","spine_2","spine_3","spine_4","peduncle","tail"),np.linspace(eye_data[0],XP[-1]-6,7))):
        bones.append((name,i,pixpos(x,(up(x)+dn(x))/2,0).tolist()))
    for name,parent,points,sign in [("pectoral_l",2,pectoral,1),("pectoral_r",2,pectoral,-1),("pelvic_l",3,pelvic,1),("pelvic_r",3,pelvic,-1),("dorsal",3,dorsal,0),("anal",5,anal,0)]:
        x,y=points[0]
        bones.append((name,parent,pixpos(x,y,sign*(tr(x)-tl(x))/2400*(.83 if parent==2 else .18)).tolist()))
elif sardine:
    bones=[("root",None,[0,0,0])]
    for i,(name,x) in enumerate(zip(("head","spine_1","spine_2","spine_3","spine_4","peduncle","tail"),(149,273,468,625,795,949,1010))):
        bones.append((name,i,pixpos(x,(up(x)+dn(x))/2,0).tolist()))
    for name,parent,x,y,width in [("pectoral_l",2,270,290,.046),("pectoral_r",2,270,290,-.046),("pelvic_l",3,524,332,.014),("pelvic_r",3,524,332,-.014),("dorsal",4,580,179,0),("anal",5,815,317,0)]:
        bones.append((name,parent,pixpos(x,y,width).tolist()))
else:
    bones=[("root",None,[0,0,0]),("head",0,[0,.015,.43]),("spine_1",1,[0,.0,.25]),("spine_2",2,[0,.0,.10]),("spine_3",3,[0,.0,-.05]),("spine_4",4,[0,.0,-.20]),("peduncle",5,[0,.0,-.34]),("tail",6,[0,.0,-.36])]
    for n,pa,px,py,x in [("pectoral_l",2,280,365,.050),("pectoral_r",2,280,365,-.050),("pelvic_l",3,565,415,.016),("pelvic_r",3,565,415,-.016),("dorsal",3,545,188,0),("anal",5,803,384,0)]:
      bones.append((n,pa,pixpos(px,py,x).tolist()))
B={n:i for i,(n,p,o) in enumerate(bones)}
ax=np.array([bones[i][2][2] for i in range(1,8)])
def axis_bind(z):
  q=np.searchsorted(-ax,-z); q=int(np.clip(q,1,len(ax)-1));a,b=q,q+1;f=float(np.clip((ax[q-1]-z)/max(1e-8,ax[q-1]-ax[q]),0,1))
  return (a,b,0,0),(1-f,f,0,0)
def norm(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-10)
meshes=[]
# 40 body rings; 24 angular subdivisions with seam duplication. Closed axial endpoint caps.
nx=41;nt=25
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
cen=pv[tri].mean(1);rad=cen.copy();rad[:,2]=0;rad[:,1]-=(mid-(up((627-cen[:,2]*1200))+dn((627-cen[:,2]*1200)))*.5)/1200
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
if custom:
    # Trace the visible spines; a centre fan overlaps on a concave dorsal edge.
    def dorsal_strip(lo,hi,bone):
        vertices=[];uvs=[];indices=[];jo=[];we=[]
        for x in range(lo,hi,4):
            y=float(up(x))
            rows=np.flatnonzero(fg[:int(y),x])
            edge=min(y-1,float(rows[0])) if rows.size else y-1
            k=len(vertices)
            for yy in (y+6,edge):
                v=pixpos(x,yy,0)
                vertices.append(v);uvs.append((x/1254,yy/512))
                ids,w=axis_bind(v[2]);mix=.10 if yy<y else 0.
                jo.append((ids[0],ids[1],bone,0));we.append((w[0]*(1-mix),w[1]*(1-mix),mix,0))
            if k: indices.extend([(k-2,k-1,k),(k,k-1,k+1)])
        v=np.array(vertices);t=np.array(indices,np.uint32)
        meshes.append(('dorsal_strip_'+str(lo),v,t,normals(v,t),np.array(uvs),np.array(jo),np.array(we),1))
    dorsal_strip(dorsal[0][0],max(q[0] for q in dorsal),B['dorsal'])
    for name,points,bind in [('anal',anal,'anal'),('tail_fork',tail,'tail')]:
        x,y=points[0]
        if name=='tail_fork': base=(XP[-1]-5,mid)
        else:
            bx=(x+max(q[0] for q in points))*.5
            base=(bx,up(bx)+4 if name=='dorsal' else dn(bx)-4)
        fin(name,base,points,B[bind])
    if species in ('skipjack','seabass'):
        extra=[(700,112),(739,87),(784,63),(773,106),(803,131)] if species=='skipjack' else [(669,125),(738,81),(804,67),(851,85),(902,166),(844,169)]
        dorsal_strip(extra[0][0],extra[-1][0],B['dorsal'])
    if species=='skipjack':
        for i,x in enumerate(range(841,1001,23)):
            for sign,edge in [(-1,up),(1,dn)]:
                fin('finlet_%s_%s'%(sign,i),(x,edge(x)-sign*3),[(x-10,edge(x-10)),(x+4,edge(x+4)+sign*10),(x+9,edge(x+9))],B['peduncle'])
    for sign,label in [(1,'l'),(-1,'r')]:
        for name,points,spread in [('pectoral',pectoral,dict(seabream=.092,skipjack=.101,seabass=.110,croaker=.11)[species]),('pelvic',pelvic,.034)]:
            bone=B[name+'_'+label]
            fin(name+'_'+label,points[0],points[1:],bone,sign,spread,bones[bone][2][0])
elif sardine:
    fin("dorsal",(584,180),[(535,177),(567,160),(600,132),(629,111),(636,149),(662,185)],B["dorsal"])
    fin("tail_fork",(1010,257),[(1008,227),(1047,222),(1110,196),(1165,172),(1198,166),(1167,203),(1100,258),(1167,318),(1198,358),(1166,351),(1105,323),(1040,296),(1008,287)],B["tail"])
    for side,label in [(1,"l"),(-1,"r")]:
        fin("pectoral_"+label,(270,290),[(275,287),(322,279),(375,275),(402,279),(376,302),(346,314),(301,304)],B["pectoral_"+label],side,.055,side*.046)
        fin("pelvic_"+label,(524,332),[(527,331),(565,337),(582,345),(584,378),(550,360),(525,339)],B["pelvic_"+label],side,.021,side*.014)
    fin("anal",(815,317),[(796,319),(838,352),(859,327),(884,310)],B["anal"])
else:
    fin("dorsal",(603,192),[(535,181),(554,154),(585,124),(625,92),(646,111),(675,144),(704,176),(722,193),(688,201),(655,199)],B["dorsal"])
    fin("tail_fork",(1043,300),[(1035,263),(1083,239),(1138,202),(1195,178),(1226,173),(1204,212),(1163,255),(1131,300),(1160,341),(1205,394),(1227,435),(1192,434),(1136,407),(1080,373),(1035,336)],B["tail"])
    for side,label in [(1,"l"),(-1,"r")]:
     fin("pectoral_"+label,(278,366),[(278,359),(307,350),(347,348),(388,349),(414,358),(405,378),(381,393),(347,399),(315,389),(291,378)],B["pectoral_"+label],side,.045,side*.055)
     fin("pelvic_"+label,(568,418),[(566,413),(594,419),(622,428),(640,452),(642,479),(632,488),(611,473),(590,449),(578,428)],B["pelvic_"+label],side,.024,side*.012)
    fin("anal",(824,380),[(801,380),(822,391),(848,423),(874,407),(916,377),(948,352),(965,344),(929,344),(886,358),(853,369)],B["anal"])
# Small eye lens on either flank with photographic UV from the actual reference eye region.
def eye(side):
  cx,cy=(150,244) if sardine else (125,292)
  c=pixpos(cx,cy,side*(.038 if sardine else .040))
  if custom:
      cx,cy,radius=eye_data
      c=pixpos(cx,cy,side*(tr(cx)-tl(cx))/2400*.94)
  p=[pixpos(cx,cy,float(c[0])+side*.010)];ue=[(cx/1254,cy/512)];t=[]
  # shallow convex disc oriented outward, rim integrated into the photo-baked head.
  for ir in range(1,4):
    r=ir/3
    for k in range(17):
      a=2*math.pi*k/16;px=cx+(radius if custom else 24)*r*math.cos(a);py=cy+(radius if custom else 24)*r*math.sin(a)
      x=float(c[0])+side*(.010*(1-r*r))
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
from fish_gltf import GLB
g=GLB('Sea Ledger independent '+species+' reference loft/skin bake 3');j=g.j
bodytex=g.tx(D+"/"+species+"_skin_bake.jpg","image/jpeg");fintex=g.tx(D+"/"+species+"_fin_bake.jpg","image/jpeg");normaltex=g.tx(D+"/"+species+"_skin_normal.png","image/png")
j["materials"]=[{"name":"Baked European sardine scales" if sardine else (species+" scales" if custom else "Baked Atlantic herring scales"),"pbrMetallicRoughness":{"baseColorTexture":{"index":bodytex},"metallicFactor":0,"roughnessFactor":.37},"normalTexture":{"index":normaltex,"scale":.35}},{"name":"Reference baked fins","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.64}},{"name":"Reference baked glossy eyes","doubleSided":True,"pbrMetallicRoughness":{"baseColorTexture":{"index":fintex},"metallicFactor":0,"roughnessFactor":.12}}]
j["nodes"].append({"name":"zoo_"+species,"children":[1]})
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
j["meshes"].append({"name":species.title()+" skinned batched","primitives":primitives})
j["nodes"].append({"name":species.title()+" mesh","mesh":0,"skin":0});j["nodes"][0]["children"].append(len(j["nodes"])-1)
from swim_motion import add_swim_clips
clips={"Idle":(3.0,2,.10,0,0,True),"Idle_Look":(2.0,1,.12,.10,0,True),"Swim_Slow":(1.2,2,.28,0,0,True),"Swim_Fast":(.8,2,.44,0,0,True),"Swim_Start":(1.0,2,.32,0,0,False),"Swim_Stop":(1.0,2,.26,0,0,False),"Turn_L":(1.2,2,.25,.35,0,False),"Turn_R":(1.2,2,.25,-.35,0,False),"Feed":(1.5,2,.15,0,.10,True),"Alert":(.8,1,.28,0,.07,False),"Flee_Start":(.55,2,.60,.16,0,False),"Surface":(1.2,2,.28,0,-.20,False),"Dive":(1.2,2,.28,0,.20,False)}
if sardine:
    clips["Swim_Slow"]=(1.0,2,.22,0,0,True)
    clips["Swim_Fast"]=(.7,2,.36,0,0,True)
power=1.65 if sardine else 1.4
if custom:
    power=stiff
    clips={name:(round(dur*pace,3),cycles,amp,turn,pitch,loop) for name,(dur,cycles,amp,turn,pitch,loop) in clips.items()}
add_swim_clips(g,j,bones,clips,power)
g.save(D+"/zoo_"+species+"_original.glb")
receipt={"species":"Clupea harengus (Atlantic herring)","sourceReferenceSha256":hashlib.sha256(raw_ref).hexdigest(),"sourceReferenceLibrary":"libfile_0f8b11ed498c8191a09e7739bac8a358","created":"Godot-only independently lofted body, own fin mesh, photographic reference bake and custom swimmer rig/motions","license":"PROJECT_ORIGINAL_ART","aiDisclosure":"Generated reference art; independently written modeling/baking/animation code; Steam AI disclosure required","noRobloxSource":True,"triangles":sum(len(m[2]) for m in meshes),"meshes":1,"materialSurfaces":3,"sourceMeshParts":len(meshes),"bones":len(bones),"clips":list(clips),"bodyTexture":"1024x512 circumferential side/top bake","finTexture":"1024x418 nearest-filled side projection","normalTexture":"512x256 band-limited source scale detail","status":"REVIEW_ONLY"}
if custom or sardine:
    receipt.pop("sourceReferenceLibrary")
    receipt.update(species=species,source="Original generated side, dorsal and front sheet")
receipt["numericRepair"]=mesh_repair_receipt
receipt["motionRecipe"]={"fps":30,"axialStiffnessPower":power,"swimSlowSeconds":clips["Swim_Slow"][0],"swimFastSeconds":clips["Swim_Fast"][0],"source":"own parametric bone rotations; runtime displacement not implied"}
receipt["glbSha256"]=hashlib.sha256(open(D+"/zoo_"+species+"_original.glb","rb").read()).hexdigest();receipt["bytes"]=os.path.getsize(D+"/zoo_"+species+"_original.glb")
json.dump(receipt,open(D+"/"+species+"_receipt.json","w"),indent=2);print(json.dumps(receipt,ensure_ascii=False))
