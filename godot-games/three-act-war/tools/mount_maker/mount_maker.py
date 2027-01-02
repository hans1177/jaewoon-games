"""Mount retargeter for exact Sea Ledger horse rig and project-owned concept art.

The original horse animation/skin buffers are preserved; only new render geometry,
UVs and atlas are appended.  Production source-only validation, no game linkage.
Requires Python 3.11+, numpy, scipy, pillow.
"""
from pathlib import Path
import argparse, hashlib, io, json, math, struct, copy
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, binary_fill_holes
from scipy.spatial.transform import Rotation
ROOT=Path(__file__).resolve().parent
TAU=2*math.pi
SOURCE_GIT={
'horse.glb':'b2528b9d8218a2ad1f594d2ba7266f2f7464db33',
'cavalry_horse.png':'8b6a62e4e6b6046d17513d72088f665cb073a1ed',
'knight_horse.png':'0364a4b26fcb3d8e018713dfcb7ac36b6ae4b2d6',
'cavalry_horse_tack.png':'a2a146d24834122a68a1f1512daa75dbb7b7057a',
'knight_horse_tack.png':'79985f5a9d5829143d06fbfaca44823490384fcc'}
def sha_git(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def exact(path):
 b=Path(path).read_bytes()
 if sha_git(b)!=SOURCE_GIT[Path(path).name]:raise ValueError('source drift '+str(path))
 return b
def read_glb(b):
 magic,ver,total=struct.unpack_from('<4sII',b,0)
 assert magic==b'glTF' and ver==2 and len(b)==total
 n,tag=struct.unpack_from('<I4s',b,12);assert tag==b'JSON'
 j=json.loads(b[20:20+n]);s=20+n;length,tag=struct.unpack_from('<I4s',b,s);assert tag==b'BIN\0'
 return j,b[s+8:s+8+length]
COMP={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5122:'<i2',5120:'i1'}
DIM={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def access(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
 dt=np.dtype(COMP[a['componentType']]); nc=DIM[a['type']]
 return np.ndarray((a['count'],nc),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*nc),dt.itemsize)).copy()
def unit(v):
 v=np.array(v,float);return v/max(np.linalg.norm(v),1e-9)
class Writer:
 def __init__(self,raw):
  self.j,self.orig=read_glb(raw);self.buf=bytearray(self.orig[:self.j['buffers'][0]['byteLength']]);self.j=copy.deepcopy(self.j)
 def view(self,data,target=None):
  while len(self.buf)%4:self.buf.append(0)
  i=len(self.j['bufferViews']);v={'buffer':0,'byteOffset':len(self.buf),'byteLength':len(data)}
  if target:v['target']=target
  self.j['bufferViews'].append(v);self.buf.extend(data);return i
 def arr(self,a,typ,ct=5126,target=34962,limits=False):
  a=np.ascontiguousarray(a,dtype=COMP[ct]);view=self.view(a.tobytes(),target);i=len(self.j['accessors'])
  rec={'bufferView':view,'componentType':ct,'count':len(a),'type':typ}
  if limits:rec.update(min=a.reshape(len(a),-1).min(0).tolist(),max=a.reshape(len(a),-1).max(0).tolist())
  self.j['accessors'].append(rec);return i
 def save(self,path):
  self.j['buffers'][0]['byteLength']=len(self.buf);a=json.dumps(self.j,separators=(',',':')).encode();a+=b' '*((-len(a))%4);b=bytes(self.buf)+b'\0'*((-len(self.buf))%4)
  data=struct.pack('<4sII',b'glTF',2,28+len(a)+len(b))+struct.pack('<I4s',len(a),b'JSON')+a+struct.pack('<I4s',len(b),b'BIN\0')+b
  Path(path).write_bytes(data)
class Atlas:
 """Three source projected panels + tack projected panels + exact source swatches.
    Gray plate outside each silhouette is filled by nearest pigment, not used as horse color.
 """
 def __init__(self,src,tack,role):
  self.role=role;self.W=2048;self.H=2048;self.img=Image.new('RGB',(self.W,self.H),(150,145,137))
  self.source=np.asarray(src.convert('RGB'))
  self.tack=np.asarray(tack.convert('RGB'))
  # independently mask view rectangles; shape has strong local contrast in source
  self.crops={'front':(16,54,291,908),'side':(305,54,1225,908),'rear':(1238,54,1514,908)}
  self.panes={'front':(8,8,300,920),'side':(320,8,1000,920),'rear':(1330,8,300,920),
              'tack_side':(8,950,990,920),'tack_front':(1010,950,300,920),'tack_rear':(1320,950,300,920)}
  for k,(X,Y,W,H) in self.panes.items():
   source=self.tack if k.startswith('tack') else self.source;c=self.crops[k.replace('tack_','')]
   x0,y0,x1,y1=c;v=source[y0:y1,x0:x1].copy();base=np.median(v[:,[0,-1]],axis=(0,1))
   # choose pixels that differ from source gray (Euclidean color, actual artwork bounds).
   m=np.linalg.norm(v.astype(float)-base,axis=2)>13
   # Do not fill holes in skeleton artwork: projected open areas should not become gray geometry.
   if self.role=='cavalry':m=binary_fill_holes(m)
   if m.any():
    inds=distance_transform_edt(~m,return_distances=False,return_indices=True);v=v[inds[0],inds[1]]
   self.img.paste(Image.fromarray(v).resize((W,H),Image.Resampling.LANCZOS),(X,Y))
  # sampled swatches from verified art. broad panels are still source-projected.
  swatches={'bone':(self.source,[(1050,174),(918,542),(880,690),(691,423)]),
   'hair':(self.source,[(1039,139),(369,458),(1392,169)]),
   'hoof':(self.source,[(901,873),(441,870),(113,867)]),
   'leather':(self.tack,[(699,306),(754,342),(734,405)]),
   'gold':(self.tack,[(605,324),(738,381),(765,565)]),
   'cloth':(self.tack,[(623,427),(591,448),(808,449)]),
   'eye':(self.source,[(1128,183),(1131,184),(1133,187)]),
   'dark':(self.source,[(1096,195),(1173,281),(160,297)])}
  # deterministic distinct individual swatches, sampled color patches retain source variation.
  self.sw={}
  for i,(k,(image,ps)) in enumerate(swatches.items()):
   patches=[image[y-2:y+3,x-2:x+3] for x,y in ps]
   col=np.median(np.concatenate([p.reshape(-1,3) for p in patches]),axis=0).astype(np.uint8)
   if k=='eye' and role=='knight':
    patch=self.source[171:192,1118:1143]; p=patch.reshape(-1,3); rank=p[:,2].astype(float)+p[:,1]-2*p[:,0];col=p[np.argmax(rank)]
   if k=='gold':
    p=self.tack[340:562,580:850].reshape(-1,3);sel=(p[:,0]>170)&(p[:,1]>110)&(p[:,1]<p[:,0])&(p[:,2]<p[:,1]*.8)
    if sel.sum():col=np.median(p[sel],axis=0).astype(np.uint8)
   if k=='cloth':
    p=self.tack[350:480,570:850].reshape(-1,3);sel=(p[:,2]>p[:,0]*1.25)&(p[:,1]>p[:,0]*1.1)&(p[:,0]<100)
    if sel.sum():col=np.median(p[sel],axis=0).astype(np.uint8)
   if k=='leather':
    p=self.tack[275:348,620:790].reshape(-1,3).astype(float)
    sel=(p.mean(1)>28)&(p.mean(1)<100)
    if sel.sum():col=np.median(p[sel],axis=0).astype(np.uint8)
   if k=='dark':col=np.minimum(col,np.array([55,53,48],np.uint8))
   if k=='hair' and role=='cavalry':col=np.median(self.source[123:144,1023:1050].reshape(-1,3),axis=0).astype(np.uint8)
   # swatch area for UV constant; source art pigments sampled, no external texture.
   X,Y=1650+(i%2)*190,40+(i//2)*190
   self.img.paste(tuple(map(int,col)),(X,Y,X+170,Y+170));self.sw[k]=((X+85)/self.W,(Y+85)/self.H)
 def uv(self,p,chart='side'):
  # exact canonical sheet view boxes and rest pose mapping; y up, horse forward +z
  x,y,z=np.asarray(p);k=chart.replace('tack_','');x0,y0,x1,y1=self.crops[k]
  if k=='side':u=np.interp(z,[-1.300,-.86,-.05,.70,1.10,1.652],[330,468,705,925,1047,1208])
  elif k=='front':u=160+x/0.386*119
  else:u=1380-x/0.386*121
  v=885-y/2.185*805
  X,Y,W,H=self.panes[chart]
  return ((X+np.clip((u-x0)/(x1-x0),.002,.998)*W)/self.W,(Y+np.clip((v-y0)/(y1-y0),.002,.998)*H)/self.H)
 def tack_uv(self,p,chart='tack_side'):
  # Align actual saddle outline with role's side tack image; all tack body UVs source-sampled.
  x,y,z=np.asarray(p)
  if chart=='tack_side':
   u=np.interp(z,[-.48,.02,.55],[575,710,855]);v=np.interp(y,[.79,1.12,1.57,1.81],[590,502,333,265]);x0,y0,x1,y1=self.crops['side'];X,Y,W,H=self.panes[chart]
   return ((X+(u-x0)/(x1-x0)*W)/self.W,(Y+(v-y0)/(y1-y0)*H)/self.H)
  return self.uv(p,chart)
 def bytes(self):
  out=io.BytesIO();self.img.save(out,format='PNG',optimize=True);return out.getvalue()
class Geometry:
 def __init__(self,atlas):
  self.a=atlas;self.p=[];self.n=[];self.uv=[];self.j=[];self.w=[];self.f=[]
 def vert(self,p,n,uv,bone):
  i=len(self.p);self.p.append(p);self.n.append(n);self.uv.append(uv)
  if isinstance(bone,int):self.j.append((bone,0,0,0));self.w.append((1,0,0,0))
  else:self.j.append(bone[0]);self.w.append(bone[1])
  return i
 def triangle(self,a,b,c):self.f.append((a,b,c))
 def quad(self,a,b,c,d):self.f.extend([(a,b,c),(a,c,d)])
 def tube(self,points,radii,bones,color,segments=8,uvfun=None,ellipse=1.0):
  pts=np.asarray(points,float);rings=[]
  for k,p in enumerate(pts):
   t=unit(pts[min(k+1,len(pts)-1)]-pts[max(0,k-1)])
   ref=np.array([1.,0.,0.])
   if abs(np.dot(t,ref))>.95:ref=np.array([0.,1.,0.])
   u=unit(np.cross(t,ref));v=unit(np.cross(t,u));r=radii[k] if hasattr(radii,'__len__') else radii
   ring=[]
   for q in range(segments):
    ang=TAU*q/segments;n=math.cos(ang)*u+math.sin(ang)*v;n=unit(n)
    x=p+r*(math.cos(ang)*u+math.sin(ang)*v*ellipse)
    ring.append(self.vert(x,n,uvfun(x) if uvfun else self.a.sw[color],bones[k] if isinstance(bones,list) else bones))
   rings.append(ring)
  for k in range(len(rings)-1):
   for q in range(segments):self.quad(rings[k][q],rings[k][(q+1)%segments],rings[k+1][(q+1)%segments],rings[k+1][q])
  for k,t in [(0,-1),(-1,1)]:
   center=self.vert(pts[k],unit((pts[1]-pts[0]) if k==0 else (pts[-1]-pts[-2]))*t,self.a.sw[color],bones[k] if isinstance(bones,list) else bones)
   for q in range(segments):self.triangle(center,rings[k][(q+1)%segments],rings[k][q]) if k==0 else self.triangle(center,rings[k][q],rings[k][(q+1)%segments])
 def ellipsoid(self,c,r,bone,color,nu=12,nv=7,uvfun=None):
  c=np.asarray(c);r=np.asarray(r);R=[]
  # poles plus rings (nondegenerate)
  t=self.vert(c+np.array([0,r[1],0]),[0,1,0],uvfun(c+np.array([0,r[1],0])) if uvfun else self.a.sw[color],bone)
  for k in range(1,nv):
   th=math.pi*k/nv;ring=[]
   for q in range(nu):
    ph=TAU*q/nu;u=np.array([math.sin(th)*math.cos(ph),math.cos(th),math.sin(th)*math.sin(ph)]);p=c+r*u
    ring.append(self.vert(p,unit(u/r),uvfun(p) if uvfun else self.a.sw[color],bone))
   R.append(ring)
  b=self.vert(c-np.array([0,r[1],0]),[0,-1,0],uvfun(c-np.array([0,r[1],0])) if uvfun else self.a.sw[color],bone)
  for q in range(nu):
   p=(q+1)%nu;self.triangle(t,R[0][p],R[0][q]);self.triangle(b,R[-1][q],R[-1][p])
   for k in range(len(R)-1):self.quad(R[k][q],R[k][p],R[k+1][p],R[k+1][q])
 def ribbon(self,pts,width,bone,color,norm=[1,0,0]):
  # surface strips: one shared texture swatch, no wall/volumetric inflation.
  rings=[]
  for p in pts:
   p=np.asarray(p);uv=self.a.sw[color];rings.append([self.vert(p-width/2*np.array([0,1,0]),norm,uv,bone),self.vert(p+width/2*np.array([0,1,0]),norm,uv,bone)])
  for i in range(len(rings)-1):self.quad(rings[i][0],rings[i+1][0],rings[i+1][1],rings[i][1])
 def primitive(self,w):
  # Winding robustly oriented against vertex normals.
  f=np.asarray(self.f,np.int64);p=np.asarray(self.p,np.float32);n=np.asarray(self.n,np.float32)
  tri=p[f];gn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);target=n[f].mean(1)
  wrong=(gn*target).sum(1)<0;f[wrong]=f[wrong][:,[0,2,1]]
  attrs={'POSITION':w.arr(p,'VEC3',limits=True),'NORMAL':w.arr(n,'VEC3'),'TEXCOORD_0':w.arr(self.uv,'VEC2'),'JOINTS_0':w.arr(self.j,'VEC4',5123),'WEIGHTS_0':w.arr(self.w,'VEC4')}
  return {'attributes':attrs,'indices':w.arr(f.astype(np.uint32).reshape(-1),'SCALAR',5125,34963),'material':0,'mode':4}
def get_global(j):
 out={}
 def f(i,p):
  n=j['nodes'][i];g=p+np.array(n.get('translation',[0,0,0]),float);out[i]=g
  for child in n.get('children',[]):f(child,g)
 f(j['scenes'][0]['nodes'][0],np.zeros(3));return out
def bone_blend(z):
 # smooth barrel attachment follows spine rigid chain.
 anchors=[(-.57,1),(-.19,2),(.19,3),(.57,4)]
 if z<=anchors[0][0]:return 1
 if z>=anchors[-1][0]:return 4
 for (a,j),(b,k) in zip(anchors,anchors[1:]):
  if a<=z<=b:
   t=(z-a)/(b-a);return ((j,k,0,0),(1-t,t,0,0))
def horse_primitive(w,a,rawp,role,meshname):
 j=w.j;data=w.orig
 at=rawp['attributes'];p=access(j,data,at['POSITION']);n=access(j,data,at['NORMAL'])
 J=access(j,data,at['JOINTS_0']);W=access(j,data,at['WEIGHTS_0'])
 f=access(j,data,rawp['indices']).reshape(-1,3)
 # Original head, ears, tail and hooves from the exact base; open body/legs on undead explicitly replaced.
 if role=='knight' and meshname=='body':
  pc=p[f].mean(1);mask=((pc[:,2]>1.135)&(pc[:,1]>1.40)) | ((pc[:,1]<.15)) | ((pc[:,2]<-.78)&(abs(pc[:,0])<.09)&(pc[:,1]>.54))
  f=f[mask]
 out=Geometry(a);index={}
 for tri in f:
  normal=np.mean(n[tri],axis=0);chart='side'
  if abs(normal[2])>abs(normal[0])*1.22 and abs(normal[2])>.23:
   chart='front' if normal[2]>0 else 'rear'
  ids=[]
  for i in tri:
   key=(int(i),chart)
   if key not in index:
    x,y,z=p[i];uv=a.uv(p[i],chart)
    if meshname=='mouth':uv=a.sw['dark']
    elif y<.135:uv=a.sw['hoof']
    elif z<-.81 and abs(x)<.08 and y>.54:uv=a.sw['hair']
    index[key]=out.vert(p[i],n[i],uv,(J[i],W[i]))
   ids.append(index[key])
  out.triangle(*ids)
 return out.primitive(w),len(f)
def skeletal_geometry(a,g,role):
 out=Geometry(a)
 def bonepos(i):return g[i+1]
 # 8 visible ribs around true open cross sections. Each ring uses original torso-spine weights.
 for k,z in enumerate(np.linspace(-.42,.51,9)):
  center=1.23;rx=.25+.045*math.sin(math.pi*k/8);ry=.30+.04*math.sin(math.pi*k/8)
  th=np.linspace(.18,TAU-.18,18)
  pts=[(rx*math.sin(t),center+ry*math.cos(t),z+.035*math.cos(t)) for t in th]
  out.tube(pts,[.024+.009*math.sin(t)**2 for t in th],[bone_blend(z)]*len(pts),'bone',6)
 # Spine and neck vertebrae with relief collars. Native joint skin names/weights untouched.
 for z in np.linspace(-.69,.64,12):
  y=1.48+max(z-.25,0)*.14
  out.ellipsoid((0,y,z),(.11,.09,.077),bone_blend(z),'bone',9,5)
 for i,count in [(5,3),(6,3)]:
  p=bonepos(i);q=bonepos(i+1)
  for t in np.linspace(0,.8,count):
   x=p*(1-t)+q*t;out.ellipsoid(x,(.10,.105,.10),i,'bone',9,5)
 # Pelvic/scapula plate shapes along exact native limb chain, real open space between legs.
 for s,start in [(1,16),(-1,28)]:
  hip=bonepos(start);knee=bonepos(start+1);hock=bonepos(start+2);paw=bonepos(start+3)
  out.ellipsoid((s*.14,1.38,-.57),(.092,.125,.218),start,'bone',9,5)
  for i,(p,q,r) in enumerate([(hip,knee,.073),(knee,hock,.056),(hock,paw,.042)]):
   jj=start+i;mid=(p+q)/2
   out.tube([p,p*.75+q*.25,mid,p*.25+q*.75,q],[r*1.28,r*.83,r*.72,r*.87,r*1.22],jj,'bone',8)
   out.ellipsoid(q,(r*.93,r*.77,r*.95),jj+1,'dark',8,4)
 for s,start in [(1,21),(-1,33)]:
  scap=bonepos(start);shl=bonepos(start+1);elb=bonepos(start+2);wri=bonepos(start+3);paw=bonepos(start+4)
  out.ellipsoid((s*.18,1.44,.56),(.079,.178,.218),start,'bone',10,6)
  for i,(p,q,r) in enumerate([(scap,shl,.071),(shl,elb,.064),(elb,wri,.049),(wri,paw,.039)]):
   jj=start+i;out.tube([p,p*.75+q*.25,(p+q)/2,p*.25+q*.75,q],[r*1.23,r*.86,r*.74,r*.87,r*1.23],jj,'bone',8)
   if i>0:out.ellipsoid(q,(r*.9,r*.8,r*.9),jj+1,'dark',8,4)
 # Rear tail bone original retained. Eye dots on exact source head form, no silhouette invention.
 for s in [-1,1]:
  out.ellipsoid((s*.136,1.91,1.335),(.023,.028,.037),7,'eye',10,6)
 return out
def tack_geometry(a,role):
 d=Geometry(a)
 # curved navy or teal saddlecloth covering the actual barrel without planar collision.
 # theta is zero on back; both sides drop to side panels. All vertices get native spine weighting.
 R=[];nz=10;nt=12
 for k in range(nz+1):
  z=-.47+1.02*k/nz;row=[]
  for q in range(nt+1):
   theta=-1.55+3.10*q/nt;x=.315*math.sin(theta);y=1.24+.40*math.cos(theta)
   if role=='knight':
    y-=.14*(1-abs(z-.02)/.53)*abs(math.sin(theta))**5
   p=np.array([x,y,z]);norm=unit([math.sin(theta),math.cos(theta),0])
   row.append(d.vert(p,norm,a.tack_uv(p),bone_blend(z)))
  R.append(row)
 for k in range(nz):
  for q in range(nt):d.quad(R[k][q],R[k+1][q],R[k+1][q+1],R[k][q+1])
 # trim around edges from sampled source gold.
 for z in [-.472,.552]:
  theta=np.linspace(-1.55,1.55,13)
  pts=[(.318*math.sin(t),1.24+.404*math.cos(t),z) for t in theta]
  d.tube(pts,.0118,bone_blend(z),'gold',5)
 # A single sculpted, continuous saddle seat with raised pommel/cantle. The
 # outer edge is closed with a second narrow strip; no separate pillow-like pads.
 rz=9;rx=7;top=[];bottom=[]
 for iz in range(rz+1):
  v=iz/rz;z=-.39+.82*v;zshift=(v-.5)*2
  width=.221*(.89+.11*math.cos(math.pi*zshift/2))
  for side in ['top','bottom']:
   row=[]
   for ix in range(rx+1):
    u=-1+2*ix/rx;x=width*u
    y=1.681+.115*(abs(zshift)**3)-.045*u*u
    if side=='bottom':y-=.038
    q=np.array([x,y,z]);n=unit([u*.13,1,0]) if side=='top' else [0,-1,0]
    row.append(d.vert(q,n,a.sw['leather'] if side=='top' else a.sw['dark'],3))
   (top if side=='top' else bottom).append(row)
 for iz in range(rz):
  for ix in range(rx):
   d.quad(top[iz][ix],top[iz+1][ix],top[iz+1][ix+1],top[iz][ix+1])
   # the underside is not visible inside cloth; add only rim walls to close outline
  for ix in [0,rx]:
   d.quad(top[iz][ix],bottom[iz][ix],bottom[iz+1][ix],top[iz+1][ix])
 for iz in [0,rz]:
  for ix in range(rx):
   d.quad(top[iz][ix],top[iz][ix+1],bottom[iz][ix+1],bottom[iz][ix])
 # narrow leather trim along the curved front/rear and continuous sides
 for z in [-.389,.429]:
  v=(z+.39)/.82;w=.221*(.89+.11*math.cos(math.pi*((v-.5)*2)/2))
  pp=[(w*u,1.681+.115*abs((v-.5)*2)**3-.045*u*u,z) for u in np.linspace(-1,1,7)]
  d.tube(pp,.0075,3,'gold',5)
 # separate conforming saddle flaps as rounded polygon panels rather than inflated balls
 for s in [-1,1]:
  center=d.vert((s*.319,1.40,.12),[s,0,0],a.tack_uv((s*.319,1.40,.12)),3)
  outline=[(-.16,1.60),(.04,1.61),(.30,1.58),(.35,1.45),(.29,1.28),(.14,1.22),(-.025,1.25),(-.10,1.36)]
  ring=[]
  for z,y in outline:
   p=np.array([s*.309,y,z]);ring.append(d.vert(p,[s,0,0],a.tack_uv(p),3))
  for k in range(len(ring)):d.triangle(center,ring[k],ring[(k+1)%len(ring)])
 # Stirrups use sampled metal and straps, along source silhouette.
  d.tube([(s*.31,1.51,.11),(s*.345,1.28,.11),(s*.37,1.0,.11)],.017,3,'leather',6)
  pts=[(s*.37,1.00,.11),(s*.37,.94,.045),(s*.37,.875,.02),(s*.37,.86,.20),(s*.37,.94,.185),(s*.37,1.,.11)]
  d.tube(pts,.012,3,'gold',6)
 # bridle across brow and nose, existing skull-mounted, minimal raised strips
 for y,z,rx,ry in [(1.59,1.54,.096,.092),(1.94,1.27,.141,.06)]:
  theta=np.linspace(0,TAU,16)
  pts=[(rx*math.cos(t),y+ry*math.sin(t),z) for t in theta]
  d.tube(pts,.013,7,'leather',5)
 for s in [-1,1]:
  d.tube([(s*.107,1.595,1.535),(s*.134,1.76,1.405),(s*.123,1.935,1.29)],.015,7,'leather',6)
 # One continuous mane strip along sampled dorsal neck silhouette. It is
 # rooted into surface in every section; outer edge is layered/swept, not spikes.
 zvals=np.linspace(.48,1.27,12)
 if role=='cavalry':dorsal=np.interp(zvals,[.4,.55,.7,.85,1.,1.15,1.27],[1.68,1.74,1.82,1.91,2.,2.04,2.015])
 else:dorsal=np.interp(zvals,[.48,.64,.85,1.07,1.27],[1.53,1.58,1.645,1.85,1.96])
 def neck_weight(z):
  if z<.76:return ((4,5,0,0),((.76-z)/.28,1-(.76-z)/.28,0,0))
  if z<1.02:return ((5,6,0,0),((1.02-z)/.26,1-(1.02-z)/.26,0,0))
  if z<1.26:return ((6,7,0,0),((1.26-z)/.24,1-(1.26-z)/.24,0,0))
  return 7
 for sign in [-1,1]:
  rows=[]
  for k,(z,y) in enumerate(zip(zvals,dorsal)):
   row=[];weight=neck_weight(z)
   for q in range(4):
    t=q/3;x=sign*(.016+.106*t);p=np.array([x,y-.03*t-.15*t*t,z-.10*t])
    row.append(d.vert(p,unit([sign*.8,.7,0]),a.sw['hair'],weight))
   rows.append(row)
  for k in range(len(rows)-1):
   for q in range(3):d.quad(rows[k][q],rows[k+1][q],rows[k+1][q+1],rows[k][q+1])
 # Slightly fuller tail with exact native tail-chain weights and source ivory hair.
 d.tube([(0,1.50,-.75),(0,1.32,-.885),(0,1.083,-1.011),(0,.844,-1.14),(0,.653,-1.25),(0,.54,-1.30)],
   [.030,.075,.078,.066,.045,.016],[10,11,12,13,14,14],'hair',8)
 # Reins: art-derived horses have leather line from bit to seat. Blend original
 # head/neck/chest/spine joints across the curve for natural motion.
 for sign in [-1,1]:
  d.tube([(sign*.097,1.595,1.535),(sign*.15,1.36,1.23),(sign*.18,1.35,.95),(sign*.20,1.48,.65),(sign*.16,1.68,.40)],
    .009,[7,6,5,4,3],'leather',5)
 return d
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--input',type=Path,default=ROOT/'input');ap.add_argument('--output',type=Path,default=ROOT/'output');args=ap.parse_args();args.output.mkdir(exist_ok=True,parents=True)
 raw=exact(args.input/'horse.glb')
 base_j,base_b=read_glb(raw);globalpos=get_global(base_j)
 report={}
 for role in ['cavalry','knight']:
  src=Image.open(io.BytesIO(exact(args.input/(role+'_horse.png'))));t=Image.open(io.BytesIO(exact(args.input/(role+'_horse_tack.png'))))
  a=Atlas(src,t,role);w=Writer(raw);j=w.j
  original_tris=0
  # Replace render primitives only, preserve names, original graph/joints/skin/animations.
  for mesh,src_mesh in zip(j['meshes'],base_j['meshes']):
   prim,count=horse_primitive(w,a,src_mesh['primitives'][0],role,mesh['name']);mesh['primitives']=[prim];original_tris+=count
  g=tack_geometry(a,role)
  if role=='knight':
   sk=skeletal_geometry(a,globalpos,role)
   # append exactly one skeletal geometry primitive (same atlas)
   idx=len(j['meshes']);j['meshes'].append({'name':'open_ribs_and_bone_limbs','primitives':[sk.primitive(w)]})
   node=len(j['nodes']);j['nodes'].append({'name':'open_ribs_and_bone_limbs','mesh':idx,'skin':0});j['nodes'][0]['children'].append(node)
  else:sk=None
  idx=len(j['meshes']);j['meshes'].append({'name':'source_tack','primitives':[g.primitive(w)]})
  node=len(j['nodes']);j['nodes'].append({'name':'source_tack','mesh':idx,'skin':0});j['nodes'][0]['children'].append(node)
  # Godot 4.3 treats an empty child of a joint as an EXTRA bone, even if
  # not part of glTF skin.joints. Keep the saddle marker under horse root,
  # animate it from spine2's exact existing source samples instead.
  seat=np.array([0,1.734,.035]);parent=4;local=seat-globalpos[parent]
  marker=len(j['nodes']);j['nodes'].append({'name':'saddle','translation':seat.tolist(),'extras':{'role':'rider_seat','source_bone':'spine2','source_local_offset':local.tolist(),'forward':'+Z','up':'+Y'}});j['nodes'][0]['children'].append(marker)
  for anim,source_anim in zip(j['animations'],base_j['animations']):
   # Source uses shared time accessor for every articulation in each clip.
   times=source_anim['samplers'][0]['input'];count=base_j['accessors'][times]['count']
   tracks={}
   for channel in source_anim['channels']:
    tar=channel['target'];st=source_anim['samplers'][channel['sampler']]
    assert st['input']==times and st.get('interpolation','LINEAR')=='LINEAR'
    tracks[(tar['node'],tar['path'])]=access(base_j,base_b,st['output'])
   q=Rotation.identity(count);tr=np.zeros((count,3),float)
   for index in [1,2,3,4]:
    node=base_j['nodes'][index]
    r=Rotation.from_quat(tracks.get((index,'rotation'),np.tile(node.get('rotation',[0,0,0,1]),(count,1))))
    delta=tracks.get((index,'translation'),np.tile(node.get('translation',[0,0,0]),(count,1)))
    tr+=q.apply(delta);q=q*r
   final=tr+q.apply(np.tile(local,(count,1)));rotation=q.as_quat()
   for k in range(1,count):
    if np.dot(rotation[k-1],rotation[k])<0:rotation[k]*=-1
   for name,values,typ in [('translation',final,'VEC3'),('rotation',rotation,'VEC4')]:
    idx=w.arr(values,typ,target=None);si=len(anim['samplers'])
    anim['samplers'].append({'input':times,'output':idx,'interpolation':'LINEAR'})
    anim['channels'].append({'sampler':si,'target':{'node':marker,'path':name}})
  # ONE embedded atlas and ONE shared material, mesh/anim payload remains in source rig.
  png=a.bytes();v=w.view(png)
  j['images']=[{'name':role+'_source_atlas','mimeType':'image/png','bufferView':v}];j['textures']=[{'source':0,'sampler':0}];j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}]
  j['materials']=[{'name':'source_art_atlas','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.82}}]
  for mesh in j['meshes']:
   for p in mesh['primitives']:p['material']=0
  tri=sum(j['accessors'][p['indices']]['count']//3 for mesh in j['meshes'] for p in mesh['primitives'])
  assert tri<=12000,(role,tri)
  assert j['skins']==base_j['skins']
  assert all(a['channels'][:-2]==b['channels'] and a['samplers'][:-2]==b['samplers'] for a,b in zip(j['animations'],base_j['animations']))
  path=args.output/(role+'_mount.glb');w.save(path)
  report[role]={'triangles':tri,'original_triangles':original_tris,'tack_triangles':len(g.f),'skeleton_body_triangles':len(sk.f) if sk else 0,'atlas_size':[a.W,a.H],'embedded_images':1,'materials':1,'joints':len(j['skins'][0]['joints']),'animations':[x['name'] for x in j['animations']],'saddle_rest_xyz':seat.tolist(),'saddle_parent':'horse','saddle_source_bone':'spine2','saddle_added_channels_per_clip':2,'saddle_source_local_offset':local.tolist(),'git_blob':sha_git(path.read_bytes()),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'bytes':path.stat().st_size}
  print(role,report[role],flush=True)
 (args.output/'build_receipt.json').write_text(json.dumps({'source_git':SOURCE_GIT,'variants':report},indent=2,ensure_ascii=False)+'\n')
if __name__=='__main__':main()
