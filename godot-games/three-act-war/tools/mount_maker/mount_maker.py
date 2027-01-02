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
   'dark':(self.source,[(1096,195),(1173,281),(160,297)]),
   'hair_shadow':(self.source,[(359,439),(361,556),(1044,149)]),
   'hair_high':(self.source,[(360,481),(375,654),(1040,132)]),
   'bone_light':(self.source,[(898,494),(880,705),(685,400)]),
   'bone_shadow':(self.source,[(901,533),(876,700),(679,450)]),
   'joint':(self.source,[(441,663),(883,679),(111,724)]),
   'leather_high':(self.tack,[(682,311),(761,330),(734,402)]),
   'hoof_dark':(self.source,[(901,873),(441,870),(113,867)]),
   'leather_dark':(self.tack,[(695,309),(752,322),(734,405)])}
  self.sw={};self.palette={}
  for i,(k,(image,ps)) in enumerate(swatches.items()):
   patches=[image[y-2:y+3,x-2:x+3] for x,y in ps]
   col=np.median(np.concatenate([p.reshape(-1,3) for p in patches]),axis=0).astype(np.uint8)
   # actual source pixels, selected within named source regions by luminance.
   if k in ('hair','hair_shadow','hair_high'):
    # central mane and tail source regions, select three relative pigment bands.
    p=np.concatenate([self.source[115:174,1000:1095].reshape(-1,3),self.source[442:680,350:389].reshape(-1,3)]).astype(float)
    p=p[(p[:,0]>p[:,2]+7)&(p.mean(1)>125)]
    if len(p):
     q={'hair_shadow':18,'hair':48,'hair_high':83}[k];l=np.percentile(p.mean(1),q);col=p[np.argmin(abs(p.mean(1)-l))].astype(np.uint8)
   if k in ('bone_light','bone_shadow','bone') and role=='knight':
    p=np.concatenate([self.source[365:555,622:840].reshape(-1,3),self.source[570:825,875:912].reshape(-1,3)]).astype(float)
    p=p[(p[:,0]>p[:,2]+9)&(p.mean(1)>110)]
    if len(p):
     q={'bone_shadow':20,'bone':52,'bone_light':90}[k];l=np.percentile(p.mean(1),q);col=p[np.argmin(abs(p.mean(1)-l))].astype(np.uint8)
   if k=='eye' and role=='knight':
    patch=self.source[171:192,1118:1143];p=patch.reshape(-1,3);rank=p[:,2].astype(float)+p[:,1]-2*p[:,0];col=p[np.argmax(rank)]
   if k=='gold':
    p=self.tack[340:562,580:850].reshape(-1,3);sel=(p[:,0]>170)&(p[:,1]>110)&(p[:,1]<p[:,0])&(p[:,2]<p[:,1]*.8)
    if sel.sum():col=np.median(p[sel],axis=0).astype(np.uint8)
   if k=='cloth':
    p=self.tack[350:480,570:850].reshape(-1,3);sel=(p[:,2]>p[:,0]*1.25)&(p[:,1]>p[:,0]*1.1)&(p[:,0]<100)
    if sel.sum():col=np.median(p[sel],axis=0).astype(np.uint8)
   if k in ('leather','leather_high','leather_dark'):
    p=self.tack[275:348,620:790].reshape(-1,3).astype(float)
    # saddle side dark leather and raised edge tone; the image background is excluded.
    if role=='cavalry':sel=(p.mean(1)>22)&(p.mean(1)<125)&(p[:,0]>p[:,2]+8)
    else:sel=(p.mean(1)>18)&(p.mean(1)<100)
    p=p[sel]
    if len(p):
     q=10 if k=='leather_dark' else 25 if k=='leather' else 75;l=np.percentile(p.mean(1),q);col=p[np.argmin(abs(p.mean(1)-l))].astype(np.uint8)
   if k=='dark':
    p=self.source[256:306,1155:1202].reshape(-1,3).astype(float);p=p[p.mean(1)<75]
    if len(p):col=p[np.argmin(abs(p.mean(1)-np.percentile(p.mean(1),20)))].astype(np.uint8)
   if k in ('hoof','hoof_dark','joint'):
    if k=='joint':p=np.concatenate([self.source[643:705,407:458].reshape(-1,3),self.source[640:716,874:911].reshape(-1,3)]).astype(float)
    else:p=np.concatenate([self.source[855:883,414:474].reshape(-1,3),self.source[855:883,885:940].reshape(-1,3)]).astype(float)
    p=p[p.mean(1)<150]
    if len(p):
     q={'hoof':55,'hoof_dark':15,'joint':60}[k];l=np.percentile(p.mean(1),q);col=p[np.argmin(abs(p.mean(1)-l))].astype(np.uint8)
   X,Y=1650+(i%2)*190,40+(i//2)*190
   self.img.paste(tuple(map(int,col)),(X,Y,X+170,Y+170));self.sw[k]=((X+85)/self.W,(Y+85)/self.H);self.palette[k]=col.tolist()
  # UV interpolation must remain INSIDE a material tile. Mapping a polygon
  # corner to a distant solid swatch crosses unrelated source images/colours
  # and caused the pale saddle edge / teal hair stripes in the first preview.
  # Re-map family shades into three contiguous source-colour gradient columns.
  for family,keys,index in [('hair',['hair_shadow','hair','hair_high'],1),('leather',['leather_dark','leather','leather_high'],3),('bone',['bone_shadow','bone','bone_light'],0)]:
   X,Y=1650+(index%2)*190,40+(index//2)*190
   c=np.array([self.palette[k] for k in keys],float);t=np.linspace(0,2,170)
   row=np.array([[np.interp(q,[0,1,2],c[:,channel]) for channel in range(3)] for q in t],np.uint8)
   self.img.paste(Image.fromarray(np.repeat(row[None,:,:],170,axis=0)),(X,Y))
   for k,dx in zip(keys,[12,85,157]):self.sw[k]=((X+dx)/self.W,(Y+85)/self.H)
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
 def clump(self,points,widths,bones,colors,normal):
  # layered sculpted pointed lock: a central ridge with two swept side edges.
  # 3 points across each section; tip stays finite (no degenerate triangles).
  pts=np.array(points,float);R=[]
  for k,p in enumerate(pts):
   t=unit(pts[min(k+1,len(pts)-1)]-pts[max(0,k-1)]);n=unit(normal);side=unit(np.cross(t,n))
   if np.linalg.norm(side)<.1:side=np.array([1.,0,0])
   row=[]
   for q in [-1,0,1]:
    u=p+side*widths[k]*q+n*(.25*widths[k] if q==0 else 0)
    co=colors[1] if q==0 else colors[0]
    row.append(self.vert(u,unit(n+side*q*.38),self.a.sw[co],bones[k] if isinstance(bones,list) else bones))
   R.append(row)
  for k in range(len(R)-1):
   for q in range(2):self.quad(R[k][q],R[k+1][q],R[k+1][q+1],R[k][q+1])
 def hair_volume(self,points,widths,bones,segments=6,flatten=.63):
  # Multiple individually tapered locks with fluted cross sections; the
  # contour is not a single cone. Source shades share one contiguous tile.
  pts=np.array(points,float);R=[]
  for k,p in enumerate(pts):
   t=unit(pts[min(k+1,len(pts)-1)]-pts[max(0,k-1)]);u=np.array([1.,0,0]);v=unit(np.cross(t,u))
   if np.linalg.norm(v)<.1:u=np.array([0.,1,0]);v=unit(np.cross(t,u))
   u=unit(np.cross(v,t));row=[]
   for q in range(segments):
    A=TAU*q/segments;r=widths[k]*(1+.07*math.cos(3*A));n=unit(math.cos(A)*u+math.sin(A)*v/flatten)
    xyz=p+r*(math.cos(A)*u+math.sin(A)*v*flatten)
    color='hair_high' if math.cos(A)>.35 else 'hair' if math.cos(A)>-.35 else 'hair_shadow'
    row.append(self.vert(xyz,n,self.a.sw[color],bones[k] if isinstance(bones,list) else bones))
   R.append(row)
  for k in range(len(R)-1):
   for q in range(segments):self.quad(R[k][q],R[k][(q+1)%segments],R[k+1][(q+1)%segments],R[k+1][q])
  for i,end in [(0,-1),(-1,1)]:
   c=self.vert(pts[i],unit((pts[min(1,len(pts)-1)]-pts[0]) if i==0 else (pts[-1]-pts[-2]))*end,self.a.sw['hair'],bones[i] if isinstance(bones,list) else bones)
   for q in range(segments):self.triangle(c,R[i][q],R[i][(q+1)%segments])
 def strap(self,points,width,bones,color,axis=(0,0,1)):
  # Real continuous flat leather belt, width across Z, no round cord.
  pts=np.asarray(points,float);R=[]
  for i,p in enumerate(pts):
   t=unit(pts[min(i+1,len(pts)-1)]-pts[max(0,i-1)]);ax=unit(axis);n=unit(np.cross(t,ax))
   R.append([self.vert(p+ax*width*q/2,n,self.a.sw[color],bones[i] if isinstance(bones,list) else bones) for q in [-1,1]])
  for i in range(len(R)-1):self.quad(R[i][0],R[i+1][0],R[i+1][1],R[i][1])
 def skull_loft(self,sections,bone,color,segments=16):
  # Closed bony cranium and tapering nasal bridge with faceted cheekbone.
  R=[]
  for z,y,rx,ry in sections:
   row=[]
   for q in range(segments):
    t=TAU*q/segments;u=np.array([math.cos(t),math.sin(t),0.])
    p=np.array([rx*u[0],y+ry*u[1],z])
    uv=self.a.sw['bone_light' if u[1]>.4 else color if u[1]>-.6 else 'bone_shadow']
    row.append(self.vert(p,unit([u[0]/rx,u[1]/ry,0]),uv,bone))
   R.append(row)
  for k in range(len(R)-1):
   for q in range(segments):self.quad(R[k][q],R[k][(q+1)%segments],R[k+1][(q+1)%segments],R[k+1][q])
  for k,end in [(0,-1),(-1,1)]:
   z,y,rx,ry=sections[k];center=self.vert((0,y,z),(0,0,end),self.a.sw[color],bone)
   for q in range(segments):self.triangle(center,R[k][q],R[k][(q+1)%segments])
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
def compact_ears(p,n,J,W,f,grid=.012):
 # Source ears are 960 triangles; rigid-bone-aware spatial clustering frees
 # budget for actual mane/strap shapes without changing the ear joints.
 keys=np.c_[np.round(p/grid).astype(int),J[:,0]]
 _,iv=np.unique(keys,axis=0,return_inverse=True);N=int(iv.max()+1)
 pp=np.zeros((N,3));nn=np.zeros((N,3));jj=np.zeros((N,4),J.dtype);ww=np.zeros((N,4),W.dtype);co=np.bincount(iv)
 np.add.at(pp,iv,p);np.add.at(nn,iv,n);pp/=co[:,None];nn=np.array([unit(x) for x in nn]);jj[iv]=J;ww[iv]=W
 F=iv[f];F=F[(F[:,0]!=F[:,1])&(F[:,1]!=F[:,2])&(F[:,2]!=F[:,0])]
 _,pick=np.unique(np.sort(F,axis=1),axis=0,return_index=True);F=F[np.sort(pick)]
 maxdev=float(np.linalg.norm(p-pp[iv],axis=1).max())
 return pp,nn,jj,ww,F,maxdev
def horse_primitive(w,a,rawp,role,meshname):
 j=w.j;data=w.orig
 at=rawp['attributes'];p=access(j,data,at['POSITION']);n=access(j,data,at['NORMAL'])
 J=access(j,data,at['JOINTS_0']);W=access(j,data,at['WEIGHTS_0'])
 f=access(j,data,rawp['indices']).reshape(-1,3);src_count=len(f)
 if meshname=='ears':
  p,n,J,W,f,dev=compact_ears(p,n,J,W,f);a.ear_dev=dev
 if meshname=='body':
  # Remove only old thin tail surface; replacement hair clumps below carry
  # softer weights while every original tail bone and animation curve remains.
  dom=J[np.arange(len(J)),W.argmax(1)];tail=np.isin(dom,[10,11,12,13,14]);f=f[tail[f].sum(1)<2]
  if role=='knight':
   # New articulated skull replaces the source horse flesh head & jaw. Open
   # rib/body geometry is separate; retain only existing grounded hoof meshes.
   pc=p[f].mean(1);f=f[pc[:,1]<.15]
  # Delineate the hoof capsule precisely without altering bottom/ground
  # coordinates. Existing geometry and native paw weights kept, hoof rim
  # pinched at coronet and slightly broadened below for a true shoe-like shape.
  for idx in range(len(p)):
   x,y,z=p[idx]
   if -.001<=y<.145:
    side=1 if x>=0 else -1;cx=.208*side if z<0 else .19*side;cz=-.85 if z<0 else .75
    factor=1+.12*max(0,1-y/.145)
    p[idx,0]=cx+(x-cx)*factor;p[idx,2]=cz+(z-cz)*factor
    if y<.025:p[idx,1]=min(y,.008)
 if meshname=='mouth':
  # Replace horse mouth interior on skull; original inherited degenerate
  # faces also removed from living model. Keep one valid dark interior on knight.
  T=p[f];areas=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1);f=f[areas>1e-9]
  if role=='knight':f=f[:12]
 out=Geometry(a);index={}
 for tri in f:
  normal=np.mean(n[tri],axis=0);chart='side'
  if abs(normal[2])>abs(normal[0])*1.22 and abs(normal[2])>.23:chart='front' if normal[2]>0 else 'rear'
  pc=p[tri].mean(0);region='projected'
  if meshname=='mouth':region='dark'
  elif meshname=='body' and pc[1]<.12:region='hoof_dark'
  elif meshname=='body' and pc[1]<.155:region='hoof'
  elif role=='cavalry' and meshname=='body' and abs(pc[0])>.10:
   # exact reference grey fur at carpal/hock and ankles, with clear band above hoof.
   z,y=pc[2],pc[1]
   targets=[.33,.17] if z<-.42 else [.44,.17] if z>.40 else []
   if any(abs(y-v)<(.055 if v>.2 else .035) for v in targets):region='joint'
  ids=[]
  for i in tri:
   key=(int(i),chart,region)
   if key not in index:
    uv=a.uv(p[i],chart) if region=='projected' else a.sw[region]
    index[key]=out.vert(p[i],n[i],uv,(J[i],W[i]))
   ids.append(index[key])
  out.triangle(*ids)
 return out.primitive(w),len(f)
def skeletal_geometry(a,g,role):
 out=Geometry(a)
 def bonepos(i):return g[i+1]
 # 8 visible ribs around true open cross sections. Each ring uses original torso-spine weights.
 for k,z in enumerate(np.linspace(-.42,.51,9)):
  center=1.24;rx=.27+.075*math.sin(math.pi*k/8);ry=.32+.045*math.sin(math.pi*k/8)
  th=np.linspace(.18,TAU-.18,18)
  pts=[(rx*math.sin(t),center+ry*math.cos(t),z+.075*math.cos(t)+.025*math.sin(t)**2) for t in th]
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
   out.ellipsoid(q,(r*1.11,r*.83,r*1.10),jj+1,'joint',8,5)
 for s,start in [(1,21),(-1,33)]:
  scap=bonepos(start);shl=bonepos(start+1);elb=bonepos(start+2);wri=bonepos(start+3);paw=bonepos(start+4)
  out.ellipsoid((s*.18,1.44,.56),(.079,.178,.218),start,'bone',10,6)
  for i,(p,q,r) in enumerate([(scap,shl,.071),(shl,elb,.064),(elb,wri,.049),(wri,paw,.039)]):
   jj=start+i;out.tube([p,p*.75+q*.25,(p+q)/2,p*.25+q*.75,q],[r*1.23,r*.86,r*.74,r*.87,r*1.23],jj,'bone',8)
   if i>0:out.ellipsoid(q,(r*1.13,r*.85,r*1.11),jj+1,'joint',8,5)
 # Actual elongated skull, not a recolored horse head. Upper cranium/bridge
 # on head, lower jaw on original jaw, cut/recessed cheek and orbital details.
 sections=[(1.105,1.885,.083,.102),(1.18,1.888,.135,.135),(1.255,1.88,.144,.143),
           (1.34,1.84,.132,.134),(1.42,1.765,.103,.116),(1.50,1.683,.077,.092),
           (1.59,1.615,.067,.076),(1.653,1.587,.055,.060)]
 out.skull_loft(sections,7,'bone',16)
 for sign in [-1,1]:
  # eye socket dark recess inside raised cream bony orbital rim, cyan source eye.
  cx=sign*.141;cy=1.914;cz=1.31
  out.ellipsoid((cx,cy,cz),(.024,.062,.066),7,'dark',12,6)
  ring=[]
  for t in np.linspace(0,TAU,12):
   ring.append((sign*(.147-.009*math.cos(t)),cy+.066*math.sin(t),cz+.067*math.cos(t)))
  out.tube(ring[:7],.010,7,'bone_shadow',6)
  out.ellipsoid((sign*.156,cy-.007,cz+.006),(.013,.018,.019),7,'eye',10,5)
  # dark nasal foramina recessed around end of bony muzzle; segmented rim.
  out.ellipsoid((sign*.052,1.596,1.637),(.018,.042,.029),7,'dark',10,5)
  # cheekbone arch creates silhouette relief leading toward jaw hinge.
  out.tube([(sign*.134,1.843,1.28),(sign*.156,1.79,1.34),(sign*.125,1.72,1.43),(sign*.082,1.645,1.57)],
   [.029,.023,.017,.014],7,'bone_light',7)
  # Lower jaw bar deliberately separate from upper muzzle; open mouth slit
  # and rows of ivory teeth between. Actual original jaw bone retained.
  out.tube([(sign*.105,1.77,1.235),(sign*.113,1.68,1.31),(sign*.082,1.57,1.49),(sign*.055,1.528,1.63)],
   [.030,.035,.022,.018],8,'bone',8)
  out.ellipsoid((sign*.103,1.745,1.287),(.036,.060,.047),8,'bone_light',8,5)
  for k in range(5):
   z=1.40+k*.035;y=np.interp(z,[1.40,1.54],[1.674,1.575]);x=sign*np.interp(z,[1.40,1.54],[.093,.063])
   # low-profile bone tooth nodules visible from side.
   out.ellipsoid((x,y,z),(.013,.019,.012),7,'bone_light',6,4)
 return out
class Barrel:
 """Measure real original body cross-sections in rest space. Cross-section
    rays provide close saddlecloth/girth fit across barrel, no floating pad."""
 def __init__(self,p,f):
  self.tri=p[f];self.cache={}
 def section(self,z):
  k=round(float(z),5)
  if k in self.cache:return self.cache[k]
  out=[];T=self.tri
  for tri in T[(T[:,:,2].min(1)<z)&(T[:,:,2].max(1)>z)&(T[:,:,1].min(1)>.67)]:
   ends=[]
   for i in range(3):
    a,b=tri[i],tri[(i+1)%3]
    if (a[2]-z)*(b[2]-z)<0:
     t=(z-a[2])/(b[2]-a[2]);ends.append((a+(b-a)*t)[:2])
   if len(ends)==2:out.append(ends)
  seg=np.array(out,float);self.cache[k]=seg;return seg
 def point(self,z,theta,gap=.012):
  origin=np.array([0.,1.24]);direction=np.array([math.sin(theta),math.cos(theta)])
  S=self.section(z);p=S[:,0]-origin;q=S[:,1]-S[:,0]
  cross=lambda a,b:a[:,0]*b[:,1]-a[:,1]*b[:,0]
  D=np.repeat(direction[None,:],len(S),axis=0);det=cross(D,q);nz=abs(det)>1e-8
  t=np.zeros(len(S));u=np.zeros(len(S));t[nz]=cross(p[nz],q[nz])/det[nz];u[nz]=cross(p[nz],D[nz])/det[nz]
  valid=nz&(t>0)&(u>=-1e-5)&(u<=1+1e-5)
  if not np.any(valid):r=.36
  else:r=max(t[valid])
  P=origin+direction*(r+gap);return np.array([P[0],P[1],z])
 def back_y(self,z,x):
  S=self.section(z);p=S[:,0];q=S[:,1]-p;ok=abs(q[:,0])>1e-7
  t=np.zeros(len(S));t[ok]=(x-p[ok,0])/q[ok,0];ok&=(t>=0)&(t<=1)
  return float(np.max((p[:,1]+t*q[:,1])[ok])) if ok.any() else 1.55
def tack_geometry(a,role,barrel):
 d=Geometry(a)
 # Conforming saddlecloth encloses true sampled torso skin (or outer rib
 # envelope on undead), weighted to existing spine chain, with source motifs.
 R=[];nz=7;nt=10
 for k in range(nz+1):
  z=-.47+1.02*k/nz;row=[]
  for q in range(nt+1):
   th=-1.55+3.10*q/nt;p=barrel.point(z,th,.012 if role=='cavalry' else .004)
   if role=='knight':p[1]-=.10*(1-abs(z-.02)/.53)*abs(math.sin(th))**5
   norm=unit([math.sin(th),math.cos(th),0])
   row.append(d.vert(p,norm,a.tack_uv(p),bone_blend(z)))
  R.append(row)
 for k in range(nz):
  for q in range(nt):d.quad(R[k][q],R[k+1][q],R[k+1][q+1],R[k][q+1])
 for z in [-.473,.553]:
  th=np.linspace(-1.55,1.55,11);pts=[barrel.point(z,t,.023) for t in th]
  d.tube(pts,.008,bone_blend(z),'gold',4)
 # Real closed side walls and seat underside sampled against the actual
 # curved source back; bottom edge sits on blanket, not suspended above it.
 rz=8;rx=6;top=[];bottom=[];maxgap=0
 for iz in range(rz+1):
  v=iz/rz;z=-.39+.82*v;zs=(v-.5)*2;width=.197+.034*abs(zs)+(.011 if zs<0 else 0)
  for side in ['top','bottom']:
   row=[]
   for ix in range(rx+1):
    u=-1+2*ix/rx;x=width*u*(.89 if side=='bottom' else 1);back=barrel.back_y(z,x)
    by=back+.014
    rise=(.108 if zs<0 else .075)*abs(zs)**3.7
    y=max(by+.035,1.684+rise-.047*u**4)
    if side=='bottom':y=by;maxgap=max(maxgap,by-back)
    q=np.array([x,y,z]);n=unit([u*.17,1,0]) if side=='top' else [0,-1,0]
    color='leather_dark' if side=='top' and abs(u)<.85 else 'leather'
    row.append(d.vert(q,n,a.sw[color],3 if side=='top' else bone_blend(z)))
   (top if side=='top' else bottom).append(row)
 def saddle_wall(ids,norm):
  # Two softly rounded bevel strips connect top to fitted underside.
  p=[np.array(d.p[i]) for i in ids];n=np.array(norm,float)
  A=d.vert(p[0],unit(n+[0,.6,0]),a.sw['leather'],(d.j[ids[0]],d.w[ids[0]]))
  B=d.vert(p[1],unit(n-[0,.3,0]),a.sw['leather_dark'],(d.j[ids[1]],d.w[ids[1]]))
  C=d.vert(p[2],unit(n-[0,.3,0]),a.sw['leather_dark'],(d.j[ids[2]],d.w[ids[2]]))
  D=d.vert(p[3],unit(n+[0,.6,0]),a.sw['leather'],(d.j[ids[3]],d.w[ids[3]]))
  E=d.vert((p[0]+p[1])/2+n*.011,n,a.sw['leather'],3)
  F=d.vert((p[2]+p[3])/2+n*.011,n,a.sw['leather'],3)
  d.quad(A,E,F,D);d.quad(E,B,C,F)
 for iz in range(rz):
  for ix in range(rx):
   d.quad(top[iz][ix],top[iz+1][ix],top[iz+1][ix+1],top[iz][ix+1])
  for ix in [0,rx]:
   saddle_wall([top[iz][ix],bottom[iz][ix],bottom[iz+1][ix],top[iz+1][ix]],[-1 if ix==0 else 1,0,0])
 for iz in [0,rz]:
  for ix in range(rx):saddle_wall([top[iz][ix],top[iz][ix+1],bottom[iz][ix+1],bottom[iz][ix]],[0,0,-1 if iz==0 else 1])
 a.saddle_bottom_gap=maxgap
 # front/rear leather welt follows seat rim; restrained antique gold source trim.
 for iz in [0,rz]:
  pts=[np.array(d.p[k])+np.array([0,.004,0]) for k in top[iz]]
  d.tube(pts,.007,3,'leather_high',4)
 # Belly girth: continuous full ellipse touching actual surface across
 # underside; source leather band width visible at both sides and front.
 z=.09;th=np.linspace(-math.pi,math.pi,25)
 pts=[barrel.point(z,t,.024) for t in th]
 d.strap(pts,.09,bone_blend(z),'leather')
 # a narrow secondary dark welt on the visible girth edges
 for dd in [-.045,.045]:
  pts=[barrel.point(z+dd,t,.027) for t in np.linspace(-2.70,2.70,15)]
  d.strap(pts,.007,bone_blend(z+dd),'leather_high')
 for s in [-1,1]:
  center=d.vert((s*.316,1.40,.12),[s,0,0],a.tack_uv((s*.316,1.40,.12)),3)
  outline=[(-.16,1.60),(.04,1.61),(.30,1.58),(.35,1.45),(.29,1.28),(.14,1.22),(-.025,1.25),(-.10,1.36)]
  ring=[]
  for z,y in outline:
   p=np.array([s*.311,y,z]);ring.append(d.vert(p,[s,0,0],a.tack_uv(p),3))
  for k in range(len(ring)):d.triangle(center,ring[k],ring[(k+1)%len(ring)])
  d.strap([(s*.31,1.51,.11),(s*.345,1.28,.11),(s*.37,1.0,.11)],.034,3,'leather')
  pts=[(s*.37,1.00,.11),(s*.37,.94,.045),(s*.37,.875,.02),(s*.37,.86,.20),(s*.37,.94,.185),(s*.37,1.,.11)]
  d.tube(pts,.012,3,'gold',5)
 # nose, forehead and cheek bridle source brown/charcoal.
 for y,z,rx,ry in [(1.59,1.54,.096,.092),(1.94,1.27,.141,.06)]:
  th=np.linspace(0,TAU,13);pts=[(rx*math.cos(t),y+ry*math.sin(t),z) for t in th]
  d.strap(pts,.028,7,'leather')
 for s in [-1,1]:
  d.tube([(s*.107,1.595,1.535),(s*.134,1.76,1.405),(s*.123,1.935,1.29)],.013,7,'leather',5)
 # Source mane broad continuous root, then individually swept tapered locks.
 zvals=np.linspace(.44,1.27,11)
 if role=='cavalry':dorsal=np.interp(zvals,[.4,.55,.7,.85,1.,1.15,1.27],[1.68,1.74,1.82,1.91,2.,2.04,2.015])
 else:dorsal=np.interp(zvals,[.44,.64,.85,1.07,1.27],[1.53,1.58,1.645,1.85,1.96])
 def neck_weight(z):
  if z<.76:
   v=np.clip((.76-z)/.32,0,1);return ((4,5,0,0),(v,1-v,0,0))
  if z<1.02:
   v=(1.02-z)/.26;return ((5,6,0,0),(v,1-v,0,0))
  if z<1.26:
   v=(1.26-z)/.24;return ((6,7,0,0),(v,1-v,0,0))
  return 7
 for sign in [-1,1]:
  rows=[]
  for k,(z,y) in enumerate(zip(zvals,dorsal)):
   row=[];weight=neck_weight(z)
   for q in range(4):
    t=q/3;x=sign*(.014+.155*t);v=np.array([x,y+.012-.08*t-.13*t*t,z-.11*t])
    color='hair_high' if q==1 else 'hair_shadow' if q==3 else 'hair'
    row.append(d.vert(v,unit([sign*.8,.7,0]),a.sw[color],weight))
   rows.append(row)
  for k in range(len(rows)-1):
   for q in range(3):d.quad(rows[k][q],rows[k+1][q],rows[k+1][q+1],rows[k][q+1])
  for k,(z,y) in enumerate(zip(zvals,dorsal)):
   if k in (0,2,5):continue
   w=neck_weight(z);L=.16+.035*math.sin(k*1.2)
   d.hair_volume([(sign*.050,y+.029,z+.035),(sign*.114,y-.046,z-.05),(sign*.166,y-L,z-.13),(sign*.169,y-L-.035,z-.165)],
   [.017,.033,.026,.0035],[w]*4,segments=5,flatten=.38)
 # Crest forelock at head, genuine source hair shape drapes over forehead.
 for sign in [-1,1]:
  for k in range(3):
   x=sign*(.025+.023*k)
   d.clump([(x,2.028,1.225),(x*1.25,2.028,1.30),(x*1.42,1.974,1.39),(x*1.25,1.933-.013*k,1.39)],
    [.019,.028,.026,.0035],7,['hair_shadow','hair_high'],[sign*.6,.5,.6])
 # Tail: 7 organically swept tapered locks, not a single smooth cone. Original
 # run tail bones extend nearly horizontally. Keep their tracks exactly, but
 # new fringe skin blend is increasingly weighted to pelvis (gravity-like)
 # with retained tail-root swing and staggered lock lengths.
 lengths=[1.06,1.04,1.00,.97,.93,.90,.85]
 for k,L in enumerate(lengths):
  phase=(k-3)/3;off=.106*phase
  P=[];W=[];width=[]
  for t in np.linspace(0,1,6):
   x=off*(.42+.58*t)+.022*math.sin(math.pi*t)*phase
   y=1.51-L*(.91*t+.035*t*t);z=-.775-.26*t-.15*t*t-.045*abs(phase)*t
   P.append((x,y,z));width.append(.010+.036*math.sin(math.pi*t)+.020*(1-t) if t<.99 else .003)
   pelvis=min(.74,.15+.59*t);tail2=.12*t;tail1=1-pelvis-tail2
   W.append(((1,10,11,0),(pelvis,tail1,tail2,0)))
  d.hair_volume(P,width,W,segments=5,flatten=.72)
 # Reins two paired leather lines follow exactly original head/neck/spine.
 for sign in [-1,1]:
  d.tube([(sign*.097,1.595,1.535),(sign*.15,1.36,1.23),(sign*.18,1.35,.95),(sign*.20,1.48,.65),(sign*.16,1.68,.40)],
    .009,[7,6,5,4,3],'leather',4)
 return d
def main():
 ap=argparse.ArgumentParser();ap.add_argument('--input',type=Path,default=ROOT/'input');ap.add_argument('--output',type=Path,default=ROOT/'output');args=ap.parse_args();args.output.mkdir(exist_ok=True,parents=True)
 raw=exact(args.input/'horse.glb')
 base_j,base_b=read_glb(raw);globalpos=get_global(base_j)
 body_p=base_j['meshes'][0]['primitives'][0];barrel=Barrel(access(base_j,base_b,body_p['attributes']['POSITION']),access(base_j,base_b,body_p['indices']).reshape(-1,3))
 report={}
 for role in ['cavalry','knight']:
  src=Image.open(io.BytesIO(exact(args.input/(role+'_horse.png'))));t=Image.open(io.BytesIO(exact(args.input/(role+'_horse_tack.png'))))
  a=Atlas(src,t,role);w=Writer(raw);j=w.j
  original_tris=0
  # Replace render primitives only, preserve names, original graph/joints/skin/animations.
  for mesh,src_mesh in zip(j['meshes'],base_j['meshes']):
   prim,count=horse_primitive(w,a,src_mesh['primitives'][0],role,mesh['name']);mesh['primitives']=[prim];original_tris+=count
  g=tack_geometry(a,role,barrel)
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
  j['materials']=[{'name':'source_art_atlas','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.95}}]
  for mesh in j['meshes']:
   for p in mesh['primitives']:p['material']=0
  tri=sum(j['accessors'][p['indices']]['count']//3 for mesh in j['meshes'] for p in mesh['primitives'])
  assert tri<=12000,(role,tri)
  assert j['skins']==base_j['skins']
  assert all(a['channels'][:-2]==b['channels'] and a['samplers'][:-2]==b['samplers'] for a,b in zip(j['animations'],base_j['animations']))
  path=args.output/(role+'_mount.glb');w.save(path)
  report[role]={'triangles':tri,'original_triangles':original_tris,'tack_triangles':len(g.f),'skeleton_body_triangles':len(sk.f) if sk else 0,'atlas_size':[a.W,a.H],'material_source_palette':a.palette,'source_ear_max_cluster_deviation_m':a.ear_dev,'saddle_bottom_gap_m':a.saddle_bottom_gap,'hair_tail_weight_strategy':'tail root + pelvis weighted distal locks; source tail animation channels unchanged','embedded_images':1,'materials':1,'joints':len(j['skins'][0]['joints']),'animations':[x['name'] for x in j['animations']],'saddle_rest_xyz':seat.tolist(),'saddle_parent':'horse','saddle_source_bone':'spine2','saddle_added_channels_per_clip':2,'saddle_source_local_offset':local.tolist(),'git_blob':sha_git(path.read_bytes()),'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'bytes':path.stat().st_size}
  print(role,report[role],flush=True)
 (args.output/'build_receipt.json').write_text(json.dumps({'source_git':SOURCE_GIT,'variants':report},indent=2,ensure_ascii=False)+'\n')
if __name__=='__main__':main()
