"""Review-only source-derived Triwar bones character. No runtime edits.
Base skeleton, inverse binds and exact human_m motion curves are retained.
Pirate-clothed body is replaced with open anatomy/armor on the same rig.
"""
from pathlib import Path
import argparse, struct, json, hashlib, copy, math, io
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt
from scipy.spatial.transform import Rotation, Slerp
from art_projection import VIEW_BOX, REGION_BOX, SurfaceProjector, remove_backdrop
from repair_config import LIMB_PROFILE, CERVICAL_RADII, CERVICAL_RINGS, COLLAR_RINGS, COLLAR_THICKNESS, SHOULDER_BRIDGE_THICKNESS, SHOULDER_INNER_CROWN, SHOULDER_MEDIAL_SHIFT, SHOULDER_MEDIAL_FADE
ROOT=Path(__file__).resolve().parent
TAU=2*math.pi
GIT={'skeleton_pirate.glb':'2837b320023fc9c7a2a93c872f311fd4d0f5e010','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304','bones.png':'e8a4186e60679aa345d52f0bcb34b31f04e7cd8e','bones_face.png':'d650ca76b72927e4ffcea22917fa50f3fd694bef','skeleton_pirate_skin.jpg':'1710c638eada4a2d00cbd5f2f13ac77ee8b0e99c'}
CT={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1',5122:'<i2',5120:'i1'}
DIM={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}
def sha_git(b):return hashlib.sha1(b'blob '+str(len(b)).encode()+b'\0'+b).hexdigest()
def exact(p):
 b=p.read_bytes();assert sha_git(b)==GIT[p.name],p.name;return b
def read_glb(b):
 n,tag=struct.unpack_from('<I4s',b,12);assert tag==b'JSON';j=json.loads(b[20:20+n]);s=20+n;l,tag=struct.unpack_from('<I4s',b,s);assert tag==b'BIN\0';return j,b[s+8:s+8+l]
def access(j,b,i):
 a=j['accessors'][i];v=j['bufferViews'][a['bufferView']];dt=np.dtype(CT[a['componentType']]);d=DIM[a['type']]
 return np.ndarray((a['count'],d),dtype=dt,buffer=b,offset=v.get('byteOffset',0)+a.get('byteOffset',0),strides=(v.get('byteStride',dt.itemsize*d),dt.itemsize)).copy()
def unit(v):
 v=np.array(v,float);return v/max(np.linalg.norm(v),1e-10)
class Writer:
 def __init__(self,j,raw):
  self.j=copy.deepcopy(j);self.buf=bytearray(raw[:j['buffers'][0]['byteLength']])
 def view(self,data,target=None):
  while len(self.buf)%4:self.buf.append(0)
  i=len(self.j['bufferViews']);r={'buffer':0,'byteOffset':len(self.buf),'byteLength':len(data)}
  if target:r['target']=target
  self.j['bufferViews'].append(r);self.buf.extend(data);return i
 def arr(self,a,typ,ct=5126,target=None,limits=False):
  a=np.ascontiguousarray(a,dtype=CT[ct]);v=self.view(a.tobytes(),target);i=len(self.j['accessors']);d={'bufferView':v,'componentType':ct,'count':len(a),'type':typ}
  if limits:d.update(min=a.reshape(len(a),-1).min(0).tolist(),max=a.reshape(len(a),-1).max(0).tolist())
  self.j['accessors'].append(d);return i
 def save(self,path):
  self.j['buffers'][0]['byteLength']=len(self.buf);a=json.dumps(self.j,separators=(',',':')).encode();a+=b' '*((-len(a))%4);b=bytes(self.buf)+b'\0'*((-len(self.buf))%4)
  out=struct.pack('<4sII',b'glTF',2,28+len(a)+len(b))+struct.pack('<I4s',len(a),b'JSON')+a+struct.pack('<I4s',len(b),b'BIN\0')+b;path.write_bytes(out)
def global_pos(j):
 out={}
 def f(i,g):
  node=j['nodes'][i];g=g+np.array(node.get('translation',[0,0,0]));out[i]=g
  for k in node.get('children',[]):f(k,g)
 f(j['scenes'][0]['nodes'][0],np.zeros(3));return out
class Atlas:
 def __init__(self,art,face,pirate):
  self.art=np.array(art.convert('RGB'));self.face=np.array(face.convert('RGB'));self.pirate=pirate.convert('RGB');self.img=Image.new('RGB',(2048,2048),(88,80,72));self.patches={}
  # Preserve full exact three source views in a single atlas. Fill backdrop pixels from
  # nearest source foreground only, to avoid gray bleed on imperfect silhouette registration.
  self.projections={}
  for view,rect in [('front',(8,8,568,824)),('side',(584,8,340,824)),('rear',(932,8,576,824))]:
   crop=Image.fromarray(self.art[VIEW_BOX[view][1]:VIEW_BOX[view][3],VIEW_BOX[view][0]:VIEW_BOX[view][2]])
   X,Y,W,H=rect;self.img.paste(remove_backdrop(crop).resize((W,H),Image.Resampling.LANCZOS),(X,Y));self.patches['source_'+view]=rect
  for name,src,box,rect in [
   ('face_front',self.face,(104,195,433,659),(1516,8,524,412)),('face_rear',self.face,(1101,195,1436,634),(1516,428,524,404)),
   ('metal',self.art,(333,276,350,293),(8,844,148,148)),('metal2',self.art,(169,230,191,245),(164,844,148,148)),
   ('trim',self.art,(195,243,213,252),(320,844,148,148)),('cloth',self.art,(294,482,315,538),(476,844,148,148)),
   ('leather',self.art,(267,391,286,407),(632,844,148,148)),('bone',self.face,(245,220,295,271),(788,844,148,148)),
   ('joint',self.face,(259,674,286,703),(944,844,148,148)),('dark',self.face,(275,468,285,483),(1100,844,148,148)),
   ('eye',self.face,(184,401,214,435),(1256,844,148,148)),('teeth',self.face,(242,535,261,557),(1412,844,148,148)),
   ('limb_bone',self.art,(431,322,439,333),(1568,844,148,148)),('limb_joint',self.art,(136,368,146,380),(1724,844,148,148)),
   ('pirate',np.array(self.pirate),(0,0,1024,1024),(8,1004,1024,1024)),('sword',self.art,(121,850,650,1010),(1040,1004,1000,308))]:
   x0,y0,x1,y1=box;X,Y,W,H=rect;v=src[y0:y1,x0:x1];self.img.paste(Image.fromarray(v).resize((W,H),Image.Resampling.LANCZOS),(X,Y));self.patches[name]=rect
  self.projector=SurfaceProjector(self)
 def uv(self,name,u=.5,v=.5):
  X,Y,W,H=self.patches[name];return ((X+np.clip(u,.01,.99)*W)/2048,(Y+np.clip(v,.01,.99)*H)/2048)
 def sample(self,name,p):
  # Repeat the actual material swatch within each geometric surface without seams from the source layout.
  p=np.asarray(p);return self.uv(name,.16+.68*((p[0]*2.1+p[2]*1.6+.5)%1),.16+.68*((p[1]*1.4+p[2]*.45+.5)%1))
 def bytes(self):
  out=io.BytesIO();self.img.save(out,format='PNG',optimize=True);return out.getvalue()
class Mesh:
 def __init__(self,a):
  self.a=a;self.p=[];self.n=[];self.uv=[];self.j=[];self.w=[];self.f=[];self.groups={};self.category='body';self.repair_regions={}
 def mark(self,cat):self.category=cat
 def proj(self,start,region):self.a.projector.apply(self,start,region)
 def region(self,name,start):self.repair_regions[name]=[int(start),int(len(self.f))]
 def vert(self,p,n,bone,mat='bone',uv=None):
  i=len(self.p);self.p.append(np.array(p));self.n.append(unit(n));self.uv.append(self.a.sample(mat,p) if uv is None else uv)
  if isinstance(bone,tuple):self.j.append(bone[0]);self.w.append(bone[1])
  else:self.j.append((int(bone),0,0,0));self.w.append((1.,0.,0.,0.))
  return i
 def tri(self,*v):self.f.append(v);self.groups[self.category]=self.groups.get(self.category,0)+1
 def quad(self,a,b,c,d):self.tri(a,b,c);self.tri(a,c,d)
 def tube(self,points,radii,bone,mat='bone',segments=8,ellipse=1.0):
  pts=np.asarray(points,float);rings=[]
  for k,p in enumerate(pts):
   t=unit(pts[min(k+1,len(pts)-1)]-pts[max(0,k-1)]);ref=np.array([1.,0,0])
   if abs(t@ref)>.94:ref=np.array([0.,0,1.])
   u=unit(np.cross(t,ref));v=unit(np.cross(t,u));r=radii[k] if hasattr(radii,'__len__') else radii;j=bone[k] if isinstance(bone,list) else bone
   rings.append([self.vert(p+r*(math.cos(TAU*q/segments)*u+math.sin(TAU*q/segments)*v*ellipse),math.cos(TAU*q/segments)*u+math.sin(TAU*q/segments)*v,j,mat) for q in range(segments)])
  for k in range(len(rings)-1):
   for q in range(segments):s=(q+1)%segments;self.quad(rings[k][q],rings[k][s],rings[k+1][s],rings[k+1][q])
  for k,t in [(0,-1),(-1,1)]:
   center=self.vert(pts[k],unit((pts[1]-pts[0]) if k==0 else (pts[-1]-pts[-2]))*t,bone[k] if isinstance(bone,list) else bone,mat)
   for q in range(segments):self.tri(center,rings[k][q],rings[k][(q+1)%segments])
 def ellipsoid(self,c,r,bone,mat='bone',nu=10,nv=6,uvfun=None):
  c=np.array(c);r=np.array(r);ids=[]
  top=self.vert(c+(0,r[1],0),(0,1,0),bone,mat,uvfun(c+(0,r[1],0)) if uvfun else None)
  for k in range(1,nv):
   t=math.pi*k/nv;ring=[]
   for q in range(nu):
    phi=TAU*q/nu;u=np.array([math.sin(t)*math.cos(phi),math.cos(t),math.sin(t)*math.sin(phi)]);p=c+r*u
    ring.append(self.vert(p,u/r,bone,mat,uvfun(p) if uvfun else None))
   ids.append(ring)
  bot=self.vert(c-(0,r[1],0),(0,-1,0),bone,mat,uvfun(c-(0,r[1],0)) if uvfun else None)
  for q in range(nu):
   s=(q+1)%nu;self.tri(top,ids[0][s],ids[0][q]);self.tri(bot,ids[-1][q],ids[-1][s])
   for k in range(len(ids)-1):self.quad(ids[k][q],ids[k][s],ids[k+1][s],ids[k+1][q])
 def loft(self,rings,bone,mat='metal',segments=12,cap=True):
  # (y,center_x,center_z,radius_x,radius_z); facet-like armor with smooth silhouette.
  idx=[]
  for y,x,z,rx,rz in rings:
   rr=[]
   for q in range(segments):
    ang=TAU*q/segments;u=np.array([math.cos(ang),0,math.sin(ang)]);p=(x+u[0]*rx,y,z+u[2]*rz)
    rr.append(self.vert(p,u/(np.array([rx,1,rz])+1e-7),bone,mat))
   idx.append(rr)
  for k in range(len(idx)-1):
   for q in range(segments):s=(q+1)%segments;self.quad(idx[k][q],idx[k][s],idx[k+1][s],idx[k+1][q])
  if cap:
   for k in (0,-1):
    y,x,z,rx,rz=rings[k];ct=self.vert((x,y,z),(0,-1 if k==0 else 1,0),bone,mat)
    for q in range(segments):self.tri(ct,idx[k][q],idx[k][(q+1)%segments])
 def weighted_collar(self,rings,spine,neck,mat='cloth',segments=16,thick=.009):
  outer=[];inner=[]
  for y,x,z,rx,rz,nw,slope in rings:
   b=((spine,neck,0,0),(1-nw,nw,0.,0.));rr=[];qq=[]
   for i in range(segments):
    ang=TAU*i/segments;nx=math.cos(ang);nz=math.sin(ang);ny=-slope*nz
    q=np.array([x+rx*nx,y+ny,z+rz*nz]);n=unit((nx,.06,nz))
    rr.append(self.vert(q,n,b,mat));qq.append(self.vert(q-n*thick,-n,b,mat))
   outer.append(rr);inner.append(qq)
  for k in range(len(rings)-1):
   for i in range(segments):
    q=(i+1)%segments;self.quad(outer[k][i],outer[k][q],outer[k+1][q],outer[k+1][i]);self.quad(inner[k][q],inner[k][i],inner[k+1][i],inner[k+1][q])
  for k in (0,-1):
   for i in range(segments):
    q=(i+1)%segments;self.quad(outer[k][i],inner[k][i],inner[k][q],outer[k][q])
 def compress_medial_shoulder(self,start,anchor,sign,side):
  # Bounded linear fade chosen by actual source-motion crossing search.
  # All outer silhouette vertices at d>=+fade are unchanged.
  delta=SHOULDER_MEDIAL_SHIFT[side];fade=SHOULDER_MEDIAL_FADE
  if delta==0:return
  ids=np.unique(np.asarray(self.f[start:],dtype=np.int64).ravel())
  for i in ids:
   p=self.p[i].copy();d=(p[0]-anchor[0])*sign;w=float(np.clip((fade-d)/(2*fade),0,1));p[0]+=sign*w*delta;self.p[i]=p
   if -fade<d<fade:
    n=self.n[i].copy();n[0]/=(1-delta/(2*fade));self.n[i]=unit(n)
 def shoulder_medial_bridge(self,c,sign,bone,mat='metal2'):
  # Closed bevel cap joins front/back flared pauldron edges' medial side while
  # remaining outside the upper-arm aperture. No duplicate copies of plate polygons.
  x,y,z=c
  rim=[(x-sign*.069,y+.079,z+.078),(x-sign*.059,y+.084,z),(x-sign*.069,y+.079,z-.078),
       (x-sign*.045,y-.041,z-.120),(x-sign*.038,y-.028,z),(x-sign*.045,y-.041,z+.120)]
  self.sculpt_plate(rim,bone,mat,'trim',SHOULDER_BRIDGE_THICKNESS,(-sign,.15,0),SHOULDER_INNER_CROWN,.11)
 def panel(self,outer,bone,mat='metal',border='trim',thick=.015,normal=(0,0,1),bevel=.08,uv_override=None):
  # Solid low-poly beveled plate. Center fan + narrow bevel band; no opaque body fill.
  o=np.asarray(outer,float);c=o.mean(0);n=unit(normal);inner=c+(o-c)*(1-bevel)+n*thick*.52;back=o-n*thick*.72
  ids=[self.vert(x,n,bone,mat,uv_override(x) if uv_override else None) for x in inner];ct=self.vert(c+n*thick*.6,n,bone,mat,uv_override(c) if uv_override else None)
  N=len(o)
  for i in range(N):self.tri(ct,ids[i],ids[(i+1)%N])
  for i in range(N):
   k=(i+1)%N;a=self.vert(inner[i],n,bone,border);b=self.vert(inner[k],n,bone,border);d=self.vert(o[i],unit(o[i]-c+n*.6),bone,border);e=self.vert(o[k],unit(o[k]-c+n*.6),bone,border);self.quad(a,b,e,d)
   a=self.vert(o[i],unit(o[i]-c),bone,mat);b=self.vert(o[k],unit(o[k]-c),bone,mat);d=self.vert(back[i],unit(o[i]-c),bone,mat);e=self.vert(back[k],unit(o[k]-c),bone,mat);self.quad(a,b,e,d)
  bc=self.vert(back.mean(0),-n,bone,mat)
  backids=[self.vert(x,-n,bone,mat) for x in back]
  for i in range(N):self.tri(bc,backids[i],backids[(i+1)%N])
 def sculpt_plate(self,outer,bone,mat='metal',border='trim',thick=.025,normal=(0,0,1),crown=.03,bevel=.09,chart=None):
  o=np.asarray(outer,float);c=o.mean(0);n=unit(normal);N=len(o)
  # A three-stage convex crown, bevel and real closed plate backing. No flat central fan.
  u=np.cross(n,(0,1,0));u=unit(u if np.linalg.norm(u)>1e-6 else (1,0,0));v=unit(np.cross(u,n))
  co=np.column_stack([(o-c)@u,(o-c)@v]);lo=co.min(0);hi=co.max(0)
  def uv(x):
   a=(np.array([(x-c)@u,(x-c)@v])-lo)/np.maximum(hi-lo,1e-5)
   return None
  rings=[]
  for scale,height,material in [(.59,crown*.80,mat),(1-bevel,crown*.27,mat),(1.,0,border),(1.,-thick,mat)]:
   ids=[]
   for x in o:
    q=c+(x-c)*scale+n*height
    rad=unit((x-c)-(x-c)@n*n)
    nr=unit(n+rad*(.12 if scale<.4 else .42 if scale<.8 else .72 if scale<.99 else 1.35))
    if height<0:nr=unit(rad-.45*n)
    ids.append(self.vert(q,nr,bone,material,uv(q) if height>0 else None))
   rings.append(ids)
  ct=self.vert(c+n*crown*1.05,n,bone,mat,uv(c))
  for i in range(N):self.tri(ct,rings[0][i],rings[0][(i+1)%N])
  for k in range(len(rings)-1):
   for i in range(N):q=(i+1)%N;self.quad(rings[k][i],rings[k][q],rings[k+1][q],rings[k+1][i])
  bc=self.vert(c-n*thick,-n,bone,mat)
  for i in range(N):self.tri(bc,rings[-1][(i+1)%N],rings[-1][i])
 def arrays(self):
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);f=np.array(self.f,np.uint32)
  tri=p[f];gn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);good=np.linalg.norm(gn,axis=1)>1e-10;wrong=(gn*n[f].mean(1)).sum(1)<0;f[wrong]=f[wrong][:,[0,2,1]]
  uv=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=f[good]
  used=np.unique(f.ravel());remap=np.zeros(len(p),np.uint32);remap[used]=np.arange(len(used),dtype=np.uint32)
  return p[used],n[used],uv[used],J[used],W[used],remap[f],int((~good).sum())
def skeleton_model(m,j,b,atlas):
 names={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i] for i in j['skins'][0]['joints']};B=names
 # Source left hand retains exact selected source geometry and weights. Skull is reconstructed below.
 prim=j['meshes'][0]['primitives'][0];at=prim['attributes'];p=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);uv=access(j,b,at['TEXCOORD_0']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,prim['indices']).reshape(-1,3);facep=p[f];dom=J[np.arange(len(J)),W.argmax(1)]
 head_idx=B['head']; selhead=(facep[:,:,1].mean(1)>1.635)&(facep[:,:,1].mean(1)<1.842)&((dom[f]==head_idx).sum(1)>=2)
 # source skull proportions adapted at head anchor, as concept has a larger head than the Mare pirate.
 headcenter=np.array([0.,1.737,.07]);headscale=np.array([1.33,1.23,1.18])
 def skull_uv(v,chart):
  x,y,z=v;u=(x+.163)/.326 if chart=='face_front' else ((.163-x)/.326 if chart=='face_rear' else (z+.07)/.30)
  # source original lower face approximately y=1.64..1.84, use art skull jaw through brow.
  vy=(1.845-y)/.21;return atlas.uv(chart,u,vy)
 # The source pirate hat ridge and jaw remesh overlap its face. Replace only the visible
 # skull shell using the exact approved tri-view skull, keeping the exact source rig.
 m.mark('head');headtri=0
 im=atlas.face
 # Detect silhouette using background sampled from outside the three face views.
 crop=im[195:659,104:434];bg=np.median(im[100:170,30:440].reshape(-1,3),axis=0)
 mask=np.linalg.norm(crop.astype(float)-bg,axis=2)>20
 rows=np.linspace(1,462,32); widths=[]
 for py in rows:
  q=np.flatnonzero(mask[int(py)])
  widths.append((max(.007,(q[0]-165)*.00096) if len(q) and q[0]>165 else ((q[0]-165)*.00096 if len(q) else -.007),((q[-1]-165)*.00096 if len(q) else .007)))
 # Robust smooth silhouette: original artwork's forehead, cheek and jaw widths.
 widths=np.asarray(widths); widths[:,0]=np.minimum(widths[:,0],-.006);widths[:,1]=np.maximum(widths[:,1],.006)
 front=[];rear=[];N=29;R=15
 for k,py in enumerate(rows):
  v=py/463;yy=1.945-v*.332;left,right=widths[k];xc=(left+right)*.5;w=(right-left)*.5
  # Depth profile follows artist's side view. Sculpt socket, cheek, nasal and jaw relief
  # directly in mesh; no separately projected giant spheres or pirate hat remain.
  z0=np.interp(v,[0,.10,.27,.38,.51,.61,.72,.85,1],[.083,.132,.174,.220,.213,.230,.209,.213,.155])
  edge=.055-np.interp(v,[0,.5,1],[0,.008,.005]);back=np.interp(v,[0,.22,.50,.75,1],[.068,-.098,-.094,-.050,.069])
  rr=[]
  def frontz(x):
   ratio=(x-xc)/w;z=z0-(z0-edge)*abs(ratio)**2.15
   for sx in (-.071,.071):
    z-=.049*math.exp(-(((x-sx)/.037)**2+((v-.49)/.095)**2))
    z+=.024*math.exp(-(((x-sx*1.30)/.035)**2+((v-.61)/.040)**2))
   z-=.022*math.exp(-((x/.022)**2+((v-.60)/.070)**2))
   z-=.021*math.exp(-((x/.071)**8+((v-.795)/.022)**2))
   z-=.026*math.exp(-(((abs(x)-.100)/.022)**2+((v-.75)/.10)**2))
   return z
  for q in range(N):
   x=left+(right-left)*q/(N-1);z=frontz(x)
   dx=.001;dz=(frontz(min(right,x+dx))-frontz(max(left,x-dx)))/max(1e-7,min(right,x+dx)-max(left,x-dx));norm=(-dz,.05,1.)
   # exact canonical face pixel footprint; art's cyan eyes remain recessed.
   u=(x/.00096+165)/330
   rr.append(m.vert((x,yy,z),norm,B['head'],uv=atlas.uv('face_front',u,v)))
  front.append(rr);rr=[]
  for q in range(R):
   ang=math.pi*q/(R-1);x=xc+w*math.cos(ang);z=edge+(back-edge)*math.sin(ang)
   if q==0:z=frontz(right)
   if q==R-1:z=frontz(left)
   # back hemisphere texture is exact rear artwork. The lateral cheeks use profile chart via
   # a separate chart only on the interior rear half, not a smeared front/seam blend.
   u=.5-x/.326
   rr.append(m.vert((x,yy,z),(math.cos(ang),.06,-math.sin(ang)),B['head'],uv=atlas.uv('face_rear',u,v)))
  rear.append(rr)
 for k in range(len(rows)-1):
  for q in range(N-1):m.quad(front[k][q],front[k][q+1],front[k+1][q+1],front[k+1][q])
  for q in range(R-1):m.quad(rear[k][q],rear[k][q+1],rear[k+1][q+1],rear[k+1][q])
 # cap tiny top and chin cross sections (helmet and jaw hide the seam).
 for k,v in ((0,1),(-1,-1)):
  ring=front[k]+rear[k][1:-1];ct=m.vert(np.mean([m.p[i] for i in ring],axis=0)+np.array([0,.004*v,0]),(0,v,0),B['head'],'bone')
  for q in range(len(ring)):m.tri(ct,ring[q],ring[(q+1)%len(ring)])
 # Approved bone_head_lite's visual hull has duplicated eyes; retain original relief skull.
 # The source armor cap silhouette is instead rebuilt with actual front/profile/rear projected art.
 m.mark('armor');k=len(m.f)
 m.loft([(1.806,0,.035,.190,.183),(1.858,0,.035,.181,.170),(1.918,0,.032,.152,.142),(1.970,0,.021,.105,.110),(2.005,0,.003,.049,.064),(2.034,0,-.008,.009,.017)],B['head'],'metal',24)
 m.proj(k,'helmet')
 # Helmet brow: distinct down-pointed centre, raised angular ridges and flared visible lip.
 k=len(m.f)
 m.sculpt_plate([(-.186,1.822,.159),(-.115,1.890,.196),(0,1.845,.239),(.115,1.890,.196),(.186,1.822,.159),(.101,1.829,.216),(0,1.798,.252),(-.101,1.829,.216)],B['head'],'metal2','trim',.018,(0,.18,1),.015,.12)
 m.proj(k,'brim')
 for sign in (-1,1):
  k=len(m.f)
  # Extended cheek guards follow exact source narrow outward flare, not a rounded ball.
  m.sculpt_plate([(sign*.174,1.837,.122),(sign*.188,1.805,.010),(sign*.183,1.742,-.071),(sign*.200,1.671,-.055),(sign*.143,1.666,.085),(sign*.135,1.736,.143)],B['head'],'metal2','trim',.016,(sign,.05,.18),.010,.10)
  m.proj(k,'cheek')
 # Separate rear flared nape lip surrounds skull base behind the jaw (doesn't block neck).
 k=len(m.f)
 m.sculpt_plate([(-.176,1.82,-.102),(-.159,1.752,-.139),(-.196,1.700,-.160),(0,1.690,-.178),(.196,1.700,-.160),(.159,1.752,-.139),(.176,1.82,-.102)],B['head'],'metal2','trim',.016,(0,.02,-1),.024,.11)
 m.proj(k,'brim')
 # Continuous connected crest, embedded into exact helmet loft radii. Each section has
 # left/right feet inside the cap and raised ridgeline; no disconnected panel gaps.
 k=len(m.f)
 path=[(1.815,.216,.022,.018),(1.858,.205,.027,.024),(1.918,.174,.029,.026),(1.970,.131,.026,.026),(2.005,.067,.021,.023),(2.034,-.008,.017,.019),(2.005,-.061,.015,.020),(1.970,-.089,.013,.016),(1.918,-.110,.010,.012)]
 rings=[]
 for y,z,w,h in path:
  crest_n=unit((0,max(0.,y-1.825),z-.035));P=np.array([0,y,z]);left=P+(-w,0,0)-crest_n*.011;right=P+(w,0,0)-crest_n*.011;ridge=P+crest_n*h;under=P-crest_n*.023
  rings.append([m.vert(left,unit(crest_n+(-.7,0,0)),B['head'],'metal2'),m.vert(ridge,crest_n,B['head'],'trim'),m.vert(right,unit(crest_n+(.7,0,0)),B['head'],'metal2'),m.vert(under,-crest_n,B['head'],'metal2')])
 for i in range(len(rings)-1):
  for q in range(4):
   v=(q+1)%4;m.quad(rings[i][q],rings[i][v],rings[i+1][v],rings[i+1][q])
 m.quad(*rings[0]);m.quad(*rings[-1])
 m.proj(k,'crest')
 # Bony neck vertebrae, thoracic rib cage and open waist.
 m.mark('body')
 for yy,rx in [(1.06,.043),(1.12,.047),(1.18,.047),(1.24,.052),(1.30,.055),(1.38,.057),(1.46,.055)]:
  bond=B['spine_01'] if yy<1.16 else B['spine_02'] if yy<1.24 else B['spine_03'] if yy<1.52 else B['neck_01']
  m.ellipsoid((0,yy,-.029),(rx,.037,.044),bond,'joint',10,5)
 # Continuous cervical column joins the collar to posterior skull base with blended skin weights.
 # The old separated spherical vertebra created an obvious silhouette gap in side/45 views.
 def neckblend(neck,head):
  return ((B['spine_03'],B['neck_01'],B['head'],0),(max(0.,1-neck-head),neck,head,0))
 neck_start=len(m.f)
 m.tube(CERVICAL_RINGS,CERVICAL_RADII,
 [neckblend(.1,0),neckblend(.55,0),neckblend(.9,0),neckblend(1,0),neckblend(.78,.22),neckblend(.35,.65),neckblend(0,1)],'bone',14)
 for yy,zz in [(1.54,-.002),(1.583,.015),(1.621,.034)]:
  m.tube([(0,yy-.013,zz),(0,yy,zz),(0,yy+.013,zz+.006)],[.050,.056,.050],neckblend(.85,.08),'bone',12,1.12)
 m.region('cervical_bone',neck_start)
 # Open paired ribs; these are discrete bones, not a solid torso.
 for k,(yy,width) in enumerate([(1.24,.147),(1.29,.167),(1.34,.179),(1.39,.170),(1.44,.153)]):
  for s in (-1,1):
   pts=[(s*.019,yy,-.048),(s*width*.67,yy-.014,-.097),(s*width,yy-.029,-.04),(s*width*.94,yy-.051,.063),(s*width*.55,yy-.074,.112),(s*.025,yy-.08,.117)]
   m.tube(pts,[.015,.017,.017,.017,.016,.012],B['spine_03'],'bone',7)
 # pelvis half plates and spine central opening.
 for s in (-1,1):
  m.ellipsoid((s*.086,1.005,-.006),(.074,.068,.064),B['pelvis'],'bone',10,6)
  m.tube([(s*.049,.974,-.046),(s*.096,.927,-.032),(s*.082,.900,.033),(s*.025,.927,.058)],[.025,.025,.022,.021],B['pelvis'],'bone',8)
  side='l' if s==1 else 'r'
  # anatomical limbs follow existing joint locations; enlarged joint caps on exposed ends.
  for start,end,bone in [('upperarm','lowerarm','upperarm'),('lowerarm','hand','lowerarm'),('thigh','calf','thigh'),('calf','foot','calf')]:
   r1,r2,mid=LIMB_PROFILE[bone];limb_start=len(m.f)
   a=pos[start+'_'+side];e=pos[end+'_'+side];axis=e-a; k=B[bone+'_'+side]
   m.tube([a,a+axis*.16,a+axis*.50,a+axis*.84,e],[r1,r1*.82,min(r1,r2)*mid,r2*.9,r2],k,'limb_bone' if bone!='calf' else 'bone',9)
   m.region('shaft_'+bone+'_'+side,limb_start);joint_start=len(m.f)
   m.ellipsoid(a,(r1*1.10,r1*1.00,r1*1.00),k,'limb_joint' if bone!='calf' else 'joint',9,5)
   m.region('joint_'+bone+'_'+side,joint_start)
  # clavicle, small paired forearm bones and joints.
  shoulder=pos['upperarm_'+side];m.tube([(s*.026,1.513,.034),(s*.105,1.515,.032),shoulder], [.028,.022,.028],B['spine_03'],'bone',8)
 # Main chest/neck armor: shaped with source pointed front and back, open lower sides.
 m.mark('armor');chest_start=len(m.f)
 for s in (1,-1):
  z=.138 if s==1 else -.121
  norm=(0,0,s);plate=[(-.216,1.499,z*.69),(-.132,1.516,z),(0,1.460,z*1.13),(.132,1.516,z),(.216,1.499,z*.69),(.183,1.342,z*.80),(0,1.215,z*1.15),(-.183,1.342,z*.80)]
  m.sculpt_plate(plate,B['spine_03'],'metal','trim',.026,norm,.041,.09,'chest_art' if s==1 else None)
  # center ridge and rivets
  m.sculpt_plate([(-.012,1.46,z*1.42),(0,1.285,z*1.42),(.012,1.46,z*1.42),(0,1.49,z*1.42)],B['spine_03'],'metal2','trim',.008,norm,.008,.04)
  for x in (-.112,.112):m.ellipsoid((x,1.416,z*1.07),(.014,.014,.009),B['spine_03'],'trim',8,5)
 # separate lower breastplate accent leaves ribs & waist gaps.
 for s in (1,-1):
  z=.129*s;m.sculpt_plate([(-.092,1.282,z),(.092,1.282,z),(.061,1.179,z*1.03),(0,1.115,z*1.10),(-.061,1.179,z*1.03)],B['spine_03'],'metal2','trim',.021,(0,0,s),.017,.10)
 m.proj(chest_start,'chest')
 # teal scarf from original characteristic; ring avoids covering entire neck.
 scarf_start=len(m.f)
 m.weighted_collar(COLLAR_RINGS,B['spine_03'],B['neck_01'],'cloth',16,COLLAR_THICKNESS)
 m.region('scarf_collar',scarf_start)
 m.sculpt_plate([(-.144,1.537,.113),(0,1.495,.183),(.144,1.537,.113),(.063,1.455,.193),(0,1.415,.193),(-.047,1.464,.187)],B['spine_03'],'cloth','cloth',.009,(0,0,1),.019,.06,'cloth_art')
 m.panel([(-.114,1.535,-.099),(.114,1.535,-.099),(.10,1.467,-.111),(0,1.438,-.123),(-.078,1.48,-.111)],B['spine_03'],'cloth','cloth',.012,(0,0,-1))
 m.proj(scarf_start,'scarf')
 # Belt, buckle and asymmetric layered tassets with open gap through pelvic bones.
 belt_start=len(m.f)
 m.loft([(0.932,0,.006,.168,.113),(0.976,0,.006,.186,.133),(1.063,0,.006,.181,.133),(1.094,0,.006,.170,.113)],B['pelvis'],'leather',18,False)
 m.proj(belt_start,'belt');buckle_start=len(m.f)
 m.sculpt_plate([(-.079,1.015,.158),(0,1.092,.158),(.079,1.015,.158),(0,.938,.158)],B['pelvis'],'metal','trim',.024,(0,0,1),.014,.25)
 m.proj(buckle_start,'buckle')
 for s in (-1,1):
  side='l' if s==1 else 'r';thigh=B['thigh_'+side]
  tasset_start=len(m.f)
  for k in range(3):
   y=1.032-k*.103;xx=s*(.156+.012*k)
   for front in (1,-1):
    z=front*(.115+k*.008);m.sculpt_plate([(xx-s*.064,y,z),(xx+s*.052,y+.024,z*.78),(xx+s*.102,y-.127,z*.85),(xx+s*.036,y-.167,z),(xx-s*.057,y-.141,z*1.07)],thigh,'metal2' if k else 'metal','trim',.022,(s*.45,0,front),.007,.08,'tasset_art' if front==1 else None)
   # outer lateral continuation hugs same thigh bone and gives side profile thickness.
   m.sculpt_plate([(xx+s*.058,y+.018,-.088),(xx+s*.070,y+.025,.085),(xx+s*.104,y-.143,.097),(xx+s*.102,y-.151,-.086)],thigh,'metal2','trim',.018,(s,0,0),.006,.08)
  m.proj(tasset_start,'tasset');shoulder_start=len(m.f)
  # Rounded proximal shell plus two individually flared articulated overlapping lamellae.
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];axis=unit(E-A);sidebone=B['upperarm_'+side]
  m.tube([A-axis*.028,A+axis*.005,A+axis*.060,A+axis*.111],[.074,.098,.105,.076],sidebone,'metal',12,1.04)
  c=A+axis*.018;x,y,z=c
  for fz in (-1,1):
   # source outer silhouette is high pointed shoulder, long falling edge and flared lower lip.
   for k in range(2):
    q=axis*(k*.095);cx=x+q[0];cy=y+q[1];cz=z+q[2];h=.132-k*.032
    outline=[(cx-s*.072,cy+.087-k*.022,cz+fz*.082),(cx+s*.024,cy+h,cz+fz*.076),(cx+s*.130,cy+.028,cz+fz*.084),(cx+s*.174,cy-.058,cz+fz*.092),(cx+s*.067,cy-.075,cz+fz*.133),(cx-s*.048,cy-.042,cz+fz*.134)]
    m.sculpt_plate(outline,sidebone,'metal' if k==0 else 'metal2','trim',.020,(s*.20,.16,fz),.018,.12,'shoulder_art' if fz==1 else None)
  # Outer pauldron shell visible in profile, formed over upper arm rather than flat side box.
  m.sculpt_plate([(x+s*.092,y+.083,z-.091),(x+s*.117,y+.082,z+.087),(x+s*.165,y-.075,z+.115),(x+s*.170,y-.104,z-.108)],sidebone,'metal2','trim',.020,(s,.1,0),.014,.12)
  for q in (.03,.118):
   c=A+axis*q;m.ellipsoid((c[0]+s*.073,c[1]+.013,c[2]+.105),(.013,.013,.009),sidebone,'trim',8,5)
  cap_start=len(m.f);m.shoulder_medial_bridge(A+axis*.018,s,sidebone);m.region('shoulder_medial_'+side,cap_start)
  m.region('shoulder_'+side,shoulder_start)
  m.compress_medial_shoulder(shoulder_start,A,s,side)
  m.proj(shoulder_start,'shoulder');bracer_start=len(m.f)
  # arm wraps around existing forearm direction. Dark bracer beneath angular raised plate.
  E=pos['lowerarm_'+side];H=pos['hand_'+side];q=H-E;lb=B['lowerarm_'+side]
  m.tube([E+q*.16,E+q*.25,E+q*.75,E+q*.84],[.060,.064,.048,.052],lb,'metal2',10,1.0)
  for t in (.20,.76):
   c=E+q*t;axis=unit(q);m.tube([c-axis*.014,c+axis*.014],[.066 if t<.4 else .055]*2,lb,'trim',10)
  c=E+q*.49;x,y,z=c
  m.panel([(x-s*.055,y+.07,z+.060),(x+s*.047,y+.053,z+.057),(x+s*.060,y-.053,z+.060),(x-s*.025,y-.08,z+.072)],lb,'metal','trim',.020,(0,0,1))
  m.proj(bracer_start,'bracer')
  # shin and boot armor, separate calf and foot rig regions.
  K=pos['calf_'+side];F=pos['foot_'+side];D=K-F;cb=B['calf_'+side];fb=B['foot_'+side]
  # 1 knee: full convex diamond plate in front, joint cuff in back; both anchored calf.
  knee_start=len(m.f);x,y,z=K
  m.sculpt_plate([(x-.107,y+.035,z+.060),(x,y+.103,z+.073),(x+.107,y+.035,z+.060),(x+.074,y-.048,z+.095),(x,y-.102,z+.115),(x-.074,y-.048,z+.095)],cb,'metal','trim',.023,(0,0,1),.021,.10)
  m.sculpt_plate([(x-.093,y+.024,z-.056),(x+.093,y+.024,z-.056),(x+.073,y-.067,z-.071),(x-.073,y-.067,z-.071)],cb,'metal2','trim',.016,(0,0,-1),.012,.12)
  m.proj(knee_start,'knee')
  # 2 shin: tapered shaped steel greave with pronounced longitudinal ridges, not plain cylinder.
  shin_start=len(m.f)
  c=F+D*.49;x,y,z=c
  m.tube([F+D*.17,F+D*.31,F+D*.64,F+D*.81],[.061,.077,.083,.074],cb,'metal2',12)
  for fz in (-1,1):
   m.sculpt_plate([(x-.073,y+.126,z+fz*.053),(x+.073,y+.126,z+fz*.053),(x+.065,y-.060,z+fz*.070),(x,y-.107,z+fz*.095),(x-.065,y-.060,z+fz*.070)],cb,'metal2','trim',.018,(0,0,fz),.019,.10)
  m.proj(shin_start,'shin')
  # 3 ankle: separate broad flare, upper overlap at shin; axis follows existing calf.
  ankle_start=len(m.f);A=F+D*.18;u=A[0];v=A[1];w=A[2]
  m.loft([(v-.053,u,w,.086,.090),(v-.032,u,w,.120,.115),(v+.017,u,w,.111,.103),(v+.061,u,w,.072,.076)],cb,'metal2',16)
  m.sculpt_plate([(u-.101,v-.028,w+.074),(u,v+.029,w+.103),(u+.101,v-.028,w+.074),(u+.094,v-.063,w+.088),(u,v-.043,w+.117),(u-.094,v-.063,w+.088)],cb,'metal','trim',.014,(0,.2,1),.012,.09)
  m.proj(ankle_start,'ankle')
  # 4 instep: shoe shell, recognisable raised toe/instep plates and distinct low sole.
  boot_start=len(m.f);x,y,z=F
  m.loft([(.006,x,z+.083,.101,.144),(.022,x,z+.083,.114,.155),(.051,x,z+.085,.114,.154),(.078,x,z+.082,.110,.146),(.112,x,z+.050,.093,.120),(.158,x,z+.022,.081,.090)],fb,'metal2',20)
  m.loft([(.008,x,z+.083,.110,.151),(.029,x,z+.083,.114,.155)],fb,'metal2',20,False)
  m.sculpt_plate([(x-.089,.060,z+.196),(x,.094,z+.239),(x+.089,.060,z+.196),(x+.077,.112,z+.117),(x,.151,z+.105),(x-.077,.112,z+.117)],fb,'metal','trim',.014,(0,.5,1),.016,.10)
  m.sculpt_plate([(x-.088,.096,z+.091),(x,.148,z+.135),(x+.088,.096,z+.091),(x+.077,.146,z+.054),(x,.174,z+.050),(x-.077,.146,z+.054)],fb,'metal2','trim',.012,(0,.65,1),.012,.10)
  m.proj(boot_start,'boot')
 # Teal torn cloth panel: geometric outline copied concept drape (no blocking rib gap).
 cloth_start=len(m.f)
 for s in (1,-1):
  z=s*.152
  m.sculpt_plate([(-.090,1.004,z),(.09,1.004,z),(.098,.835,z*1.08),(.085,.677,z*1.1),(.023,.706,z*1.12),(-.012,.514,z*1.12),(-.041,.684,z*1.12),(-.095,.733,z*1.06)],B['pelvis'],'cloth','cloth',.006,(0,0,s),.018,.03,'cloth_art')
 m.proj(cloth_start,'cloth')
 # Left hand retains source geometry and skin weights, excluding clothing.
 m.mark('hands')
 hand_bones={B['hand_l']}|{i for nm,i in B.items() if nm.endswith('_l') and nm.split('_')[0] in ['index','middle','ring','pinky','thumb']}
 sh=np.array([int(t) in hand_bones for t in dom]);fhand=f[(sh[f].sum(1)>=2)&(p[f][:,:,2].mean(1)>.23)]
 cache={}
 for tri in fhand:
  ids=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(p[i],n[i],(J[i],W[i]),'bone',atlas.uv('pirate',*uv[i]))
   ids.append(cache[i])
  m.tri(*ids)
 # Right hand: anatomically curved bone fingers around the same art's fictional sword handle.
 # This is bind-pose grip mesh; source motions do not animate individual fingers.
 hand=pos['hand_r'];idx=pos['index_01_r'];pk=pos['pinky_01_r'];axis=unit(pk-idx);forward=unit((idx+pk)*.5-hand);forward=unit(forward-axis*(forward@axis));normal=unit(np.cross(axis,forward));center=(idx+pk)*.5+normal*.017
 # Palm has open metacarpal gaps, each finger chain uses original joint labels.
 for d in ['index','middle','ring','pinky']:
  a=pos[d+'_01_r'];off=(a-center)@axis;g=center+axis*off
  p0=hand+(g-hand)*.18;p1=g-forward*.026;p2=g+forward*.016-normal*.016;p3=g+forward*.035+normal*.014;p4=g+normal*.036+forward*.006
  m.tube([p0,p1],[.011,.014],B['hand_r'],'bone',7)
  for k,(aa,ee) in enumerate([(p1,p2),(p2,p3),(p3,p4)],1):
   m.tube([aa,ee],[.0115,.010],B[d+'_%02d_r'%k],'bone',7);m.ellipsoid(aa,(.011,.011,.011),B[d+'_%02d_r'%k],'joint',6,4)
 # thumb wraps crosswise on opposite edge.
 a=pos['thumb_01_r'];q=[a,center-axis*.041-normal*.018,center-axis*.019+normal*.021,center-axis*.008+forward*.020+normal*.027]
 for k in range(3):m.tube([q[k],q[k+1]],[.014,.012],B['thumb_%02d_r'%(k+1)],'bone',8)
 # The prop is a direct stylized projection of the existing sword illustration; no external design.
 m.mark('prop'); # use handed bone for all prop vertices, grip matches center.
 # sword blade along axis toward thumb/index direction (negative axis); make art-coordinate projection.
 D=-axis;U=forward;N=normal;C=center; scale=.70/529
 # source art endpoints as proportions, preserve recognizable hilt, guard and broad blade silhouette.
 outline=[(121,933),(143,897),(176,905),(181,922),(270,918),(272,868),(289,851),(307,870),(310,893),(342,899),(499,900),(542,908),(597,919),(649,932),(598,949),(540,963),(343,971),(315,960),(307,1002),(289,1010),(272,991),(270,955),(180,955),(168,969),(141,962)]
 # midpoint grip art x220; y935. Build planar colored art, shape rendered for fantasy game use only.
 P=[C+D*((x-220)*scale)+U*((935-y)*scale) for x,y in outline]
 uvm=lambda p:atlas.uv('sword',((p-C)@D/scale+220-121)/529,(935-(p-C)@U/scale-850)/160)
 m.panel(P,B['hand_r'],'metal','trim',.018,N,.035,uv_override=uvm)
 return names,pos,head_idx,headtri,len(fhand)
def do_motion(writer,src,sraw,base,pos,mesh_arrays):
 # True source rotations and scale-adjusted pelvis; source/target rest rotations identity.
 target=writer.j; tgt_names={n['name']:i for i,n in enumerate(target['nodes']) if 'name'in n};src_names={n['name']:i for i,n in enumerate(src['nodes']) if 'name'in n}
 joints=base['skins'][0]['joints'];source_joint_names=[src['nodes'][i]['name'] for i in src['skins'][0]['joints']]
 assert [base['nodes'][i]['name'] for i in joints]==source_joint_names
 assert all('rotation' not in target['nodes'][i] and 'rotation' not in src['nodes'][src_names[target['nodes'][i]['name']]] for i in joints)
 # Use pelvis-to-ground height ratio for translation scale. Rebase only pelvis; retain all source rotation samples.
 ratio=target['nodes'][tgt_names['pelvis']]['translation'][1]/src['nodes'][src_names['pelvis']]['translation'][1]
 oldpel=np.array(src['nodes'][src_names['pelvis']]['translation']);newpel=np.array(target['nodes'][tgt_names['pelvis']]['translation'])
 p,n,uv,J,W,f,_=mesh_arrays;bind=access(base,writer.buf,base['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 footids=np.where(p[:,1]<.16)[0];allreports={};animations=[]
 nodes=target['nodes'];parents={}
 for i,node in enumerate(nodes):
  for kid in node.get('children',[]):parents[kid]=i
 def eval_floor(ts,tracks):
  trans={}
  for nam,(x,v,path) in tracks.items():
   if path=='rotation':trans[(nam,path)]=Slerp(x,Rotation.from_quat(v))(np.clip(ts,x[0],x[-1])).as_matrix() if len(x)>1 else np.repeat(Rotation.from_quat(v).as_matrix(),len(ts),axis=0)
   else:trans[(nam,path)]=np.array([np.interp(ts,x,v[:,q]) for q in range(3)]).T
  floor=[]
  for i in range(len(ts)):
   glob={}
   for k,node in enumerate(nodes[:70]):
    a=np.eye(4);nam=node.get('name');a[:3,:3]=trans[(nam,'rotation')][i] if (nam,'rotation') in trans else np.eye(3);a[:3,3]=trans[(nam,'translation')][i] if (nam,'translation') in trans else node.get('translation',[0,0,0]);glob[k]=(glob[parents[k]]@a if k in parents else a)
   M=np.stack([glob[k]@bind[q] for q,k in enumerate(joints)]);v=np.concatenate([p[footids],np.ones((len(footids),1))],1)
   q=np.einsum('vjik,vk->vji',M[J[footids]],v);skin=(q*W[footids,:,None]).sum(1);floor.append(skin[:,1].min())
  return np.array(floor)
 for name,want in [('idle','idle_blade'),('walk','walk_blade'),('run','run_blade'),('attack','slash1')]:
  a=next(x for x in src['animations'] if x['name']==want);channels=[];samplers=[];tracks={};data=[]
  for c in a['channels']:
   node=src['nodes'][c['target']['node']]['name'];path=c['target']['path'];s=a['samplers'][c['sampler']];t=access(src,sraw,s['input']).reshape(-1);v=access(src,sraw,s['output']);assert path=='rotation' or (node=='pelvis' and path=='translation')
   if path=='translation':v=(newpel+(v-oldpel)*ratio).astype(np.float32)
   tracks[node+':'+path]=(t,v,path) # map normalized below
   data.append([node,path,t,v,s.get('interpolation','LINEAR')])
  tr={(k.split(':')[0]):v for k,v in tracks.items()}; tr={} # preserve both pelvis tracks via explicit key below
  # transform evaluator uses rotation and translation keys separately, use node:path tuple mapping
  # copy function adapted for duplicate pelvis entries:
  def floor_at(ts):
   interp={}
   for node,path,t,v,_ in data:
    if path=='rotation':
     interp[node,path]=Slerp(t,Rotation.from_quat(v))(np.clip(ts,t[0],t[-1])).as_matrix() if len(t)>1 else np.repeat(Rotation.from_quat(v).as_matrix(),len(ts),axis=0)
    else:interp[node,path]=np.array([np.interp(ts,t,v[:,q]) for q in range(3)]).T
   vals=[]
   for i in range(len(ts)):
    glob={}
    for k,node in enumerate(nodes[:70]):
     a=np.eye(4);nam=node.get('name');a[:3,:3]=interp[nam,'rotation'][i] if (nam,'rotation') in interp else np.eye(3);a[:3,3]=interp[nam,'translation'][i] if (nam,'translation') in interp else node.get('translation',[0,0,0]);glob[k]=(glob[parents[k]]@a if k in parents else a)
    M=np.stack([glob[k]@bind[q] for q,k in enumerate(joints)]);v=np.concatenate([p[footids],np.ones((len(footids),1))],1)
    q=np.einsum('vjik,vk->vji',M[J[footids]],v);skin=(q*W[footids,:,None]).sum(1);vals.append(skin[:,1].min())
   return np.array(vals)
  pel=next(x for x in data if x[0]=='pelvis' and x[1]=='translation');pt=pel[2];before=floor_at(pt)
  # pelvis-only floor correction. For run preserve positive airborne phases; remove sustained baseline error.
  if name in ('idle','walk','attack'):delta=.004-before
  else:delta=np.maximum(0,.004-before) # do not pull planted/airborne run down.
  pel[3][:,1]+=delta.astype(np.float32)
  after=floor_at(pt);test_times=np.linspace(0,max(pt),max(40,2*len(pt)));fine=floor_at(test_times)
  for node,path,t,v,ip in data:
   i=writer.arr(t,'SCALAR',limits=True);o=writer.arr(v,'VEC4' if path=='rotation' else 'VEC3');samplers.append({'input':i,'output':o,'interpolation':ip});channels.append({'sampler':len(samplers)-1,'target':{'node':tgt_names[node],'path':path}})
  animations.append({'name':name,'samplers':samplers,'channels':channels})
  allreports[name]={'source_clip':want,'source_channels':len(data),'rotation_keys_unchanged':sum(len(d[2]) for d in data if d[1]=='rotation'),'duration':float(max(pt)),'pelvis_height_ratio':float(ratio),'pelvis_ground_delta_min_max':list(map(float,[delta.min(),delta.max()])),'source_scaled_floor_min_max':list(map(float,[before.min(),before.max()])),'final_key_floor_min_max':list(map(float,[after.min(),after.max()])),'dense_floor_min_max':list(map(float,[fine.min(),fine.max()]))}
 target['animations']=animations;return allreports
def main():
 parser=argparse.ArgumentParser();parser.add_argument('--input',default=str(ROOT/'input'));parser.add_argument('--output',default=str(ROOT/'output'));parser.add_argument('--diagnostic-unshifted',action='store_true');args=parser.parse_args();inp=Path(args.input);out=Path(args.output);out.mkdir(parents=True,exist_ok=True)
 if args.diagnostic_unshifted:SHOULDER_MEDIAL_SHIFT.update({'l':0.,'r':0.})
 raw=exact(inp/'skeleton_pirate.glb');base,b=read_glb(raw);src,sraw=read_glb(exact(inp/'human_m.glb'))
 atlas=Atlas(Image.open(io.BytesIO(exact(inp/'bones.png'))),Image.open(io.BytesIO(exact(inp/'bones_face.png'))),Image.open(io.BytesIO(exact(inp/'skeleton_pirate_skin.jpg'))))
 m=Mesh(atlas);names,pos,head,headtri,handtri=skeleton_model(m,base,b,atlas);arrays=m.arrays();p,n,uv,J,W,f,zero=arrays
 print('build',m.groups,'total',len(f),'removed-degenerate',zero,'source head',headtri,'hand',handtri,flush=True)
 assert len(f)<=15000
 w=Writer(base,b);attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'bones_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.reshape(-1),'SCALAR',5125,34963),'material':0,'mode':4}]}]
 w.j['nodes'][70]['name']='bones_mesh';w.j['nodes'][70]['mesh']=0;w.j['nodes'][0]['children']=[1,70];w.j['nodes']=w.j['nodes'][:71]
 image=w.view(atlas.bytes());w.j['images']=[{'bufferView':image,'mimeType':'image/png','name':'bones_atlas_2048'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'bones_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.74,'metallicFactor':.18}}]
 report=do_motion(w,src,sraw,base,pos,arrays);w.save(out/'bones.glb');d={'source_git':GIT,'source_joint_names':list(names),'joint_count':len(names),'triangle_count':len(f),'triangles_before_degenerate_drop':m.groups,'removed_degenerate':zero,'source_head_triangles_retained':headtri,'head_method':'exact bones_face artwork projected to recessed curved shell; source pirate hat/skull overlap removed; skeleton rest transforms retained','source_hand_triangles_retained':handtri,'texture_count':1,'texture_size':[2048,2048],'material_count':1,'weight_max_error':float(np.max(np.abs(W.sum(1)-1))),'motion':report,'sha256':hashlib.sha256((out/'bones.glb').read_bytes()).hexdigest(),'git_blob':sha_git((out/'bones.glb').read_bytes()),'repair_regions_face_ranges':m.repair_regions,'projection_faces':atlas.projector.counts,'projection_crop_stats':atlas.projector.crop_stats,'head_lite_evaluation':'exact Git34733201f25ffec970df262211544ddd104edc93 480f source hull inspected; duplicate eye textures and planar jaw rejected; helmet source silhouette rebuilt on retained sculpted skull','review_status':'TECHNICAL_CANDIDATE_VISUAL_HOLD'}
 (out/'bones_receipt.json').write_text(json.dumps(d,indent=2));print(json.dumps(d,indent=2))
if __name__=='__main__':main()

