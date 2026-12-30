#!/usr/bin/env python3
"""Original Sea Ledger helmeted guineafowl pilot. No external 3D geometry or motion.
SDF smooth-union body and original feather/bill/leg geometry; masked photo projection
from the generated three-view reference, independent avian skeleton and authored FK/IK.
"""
import sys,io,json,struct,hashlib,math
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent/'deps'))
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial.transform import Rotation as R,Slerp
from skimage.measure import marching_cubes
import fast_simplification as fs
from PIL import Image

V=lambda *x:np.array(x,dtype=float)
def unit(v):return v/np.maximum(np.linalg.norm(v,axis=-1,keepdims=True),1e-12)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def align(a,b):
 a,b=unit(a),unit(b);cross=np.cross(a,b);dot=np.clip(a@b,-1,1);n=np.linalg.norm(cross)
 if n<1e-9:
  if dot>0:return np.eye(3)
  k=unit(np.cross(a,V(1,0,0) if abs(a[0])<.8 else V(0,1,0)));return R.from_rotvec(k*np.pi).as_matrix()
 return R.from_rotvec(cross/n*np.arctan2(n,dot)).as_matrix()
def rot(axis,angle):return R.from_rotvec(unit(np.array(axis,float))*angle).as_matrix()
def rx(d):return rot([1,0,0],np.deg2rad(d))
def ry(d):return rot([0,1,0],np.deg2rad(d))
def rz(d):return rot([0,0,1],np.deg2rad(d))

# +Z forward, +Y up, +X left side. Anatomical landmarks are derived from the generated side/front/dorsal sheet.
J={};P={}
def joint(name,parent,p):J[name]=np.array(p,float);P[name]=parent
joint('root',None,(0,0,0));joint('pelvis','root',(0,.275,-.03))
joint('chest','pelvis',(0,.323,.09));joint('neck_base','chest',(0,.373,.150))
joint('neck_mid','neck_base',(0,.462,.184));joint('head','neck_mid',(0,.538,.213))
joint('beak','head',(0,.535,.249));joint('tail','pelvis',(0,.238,-.183))
for label,s in [('L',1),('R',-1)]:
 joint('wing_shoulder_'+label,'chest',(s*.109,.339,.079))
 joint('wing_elbow_'+label,'wing_shoulder_'+label,(s*.223,.338,.028))
 joint('wing_wrist_'+label,'wing_elbow_'+label,(s*.336,.332,-.010))
 joint('wing_tip_'+label,'wing_wrist_'+label,(s*.459,.317,-.047))
 joint('thigh_'+label,'pelvis',(s*.061,.242,-.029))
 joint('knee_'+label,'thigh_'+label,(s*.064,.170,.019))
 joint('hock_'+label,'knee_'+label,(s*.069,.105,-.030))
 joint('foot_'+label,'hock_'+label,(s*.069,.018,.009))
 for toe,(dx,dz,l) in enumerate([(-.027,.047,.06),(0,.066,.069),(.027,.047,.06),(.012,-.027,.030)]):
  p=J['foot_'+label]+V(s*dx*.17,-.007,dz*.04);q=p+V(s*dx*.57,-.006,dz*.57);end=p+V(s*dx,-.012,dz)
  joint(f'toe{toe+1}_a_{label}','foot_'+label,p)
  joint(f'toe{toe+1}_b_{label}',f'toe{toe+1}_a_{label}',q)
NAMES=list(J);JI={n:i for i,n in enumerate(NAMES)}

# Reference-specific masked bake, source is independently generated, not copied art.
im=np.asarray(Image.open('reference.png').convert('RGB'),float)/255
plumage=im[255:430,220:390].copy()
H,W=im.shape[:2];assert (W,H)==(2172,724)
views=[(0,640),(650,1128),(1140,2172)]
filled=[];masks=[]
for a,b in views:
 crop=im[:,a:b];bg=np.median(crop[:,:9],axis=(0,1));spread=crop.max(2)-crop.min(2);delta=np.max(np.abs(crop-bg),axis=2)
 mask=(delta>.085)|(spread>.085)
 mask[:,0:4]=False;mask[:,-4:]=False
 mask=ndi.binary_closing(mask,iterations=2)
 # remove tiny loose fragments but keep all substantial toe/feather parts
 lab,n=ndi.label(mask);counts=np.bincount(lab.ravel());counts[0]=0;mask=np.isin(lab,np.flatnonzero(counts>90))
 mask=ndi.binary_fill_holes(mask)
 inner=ndi.binary_erosion(mask,iterations=2)
 nearest=ndi.distance_transform_edt(~inner,return_distances=False,return_indices=True)
 filled.append(crop[nearest[0],nearest[1]]);masks.append(mask)
def sample(view,x,y):
 a,b=views[view];x=np.clip(x-a,0,b-a-1.001);y=np.clip(y,0,H-1.001)
 x0=x.astype(int);y0=y.astype(int);fx=x-x0;fy=y-y0
 img=filled[view]
 return ((1-fx)*(1-fy))[:,None]*img[y0,x0]+(fx*(1-fy))[:,None]*img[y0,x0+1]+((1-fx)*fy)[:,None]*img[y0+1,x0]+(fx*fy)[:,None]*img[y0+1,x0+1]
def tile(a,b):
 h,w=plumage.shape[:2]
 # reference flank crop mirrored across tile borders, no background or synthetic dots.
 x=np.abs((a/.00091+w*.5)%(2*(w-1))-(w-1));y=np.abs((b/.00091+h*.5)%(2*(h-1))-(h-1))
 ix=x.astype(int);iy=y.astype(int);ix=np.minimum(ix,w-2);iy=np.minimum(iy,h-2);fx=x-ix;fy=y-iy
 return ((1-fx)*(1-fy))[:,None]*plumage[iy,ix]+(fx*(1-fy))[:,None]*plumage[iy,ix+1]+((1-fx)*fy)[:,None]*plumage[iy+1,ix]+(fx*fy)[:,None]*plumage[iy+1,ix+1]
def photo(p,n,category):
 x,y,z=p.T
 # reference matrices determined by actual panel margins/landmarks
 side=sample(0,340-z/.00091,695-y/.00091)
 front=sample(1,889+x/.00091,695-y/.00091)
 dorsal=sample(2,1657+x/.00091,350-z/.00074)
 ax=np.abs(n[:,0]);az=np.maximum(n[:,2],0);ay=np.maximum(n[:,1],0)
 w=np.c_[ax**2+.12,az**2+.02,ay**2*.75+.01]
 # head and exposed legs are supported by the side and frontal photograph, not mismatched overhead pixels.
 w[:,2]*=1-smooth((y-.42)/.1)
 w[:,2]*=smooth((y-.12)/.10)
 w/=w.sum(1,keepdims=True)
 col=side*w[:,0,None]+front*w[:,1,None]+dorsal*w[:,2,None]
 # exact feather texture sampled from dorsal photo for independent articulated wing plates
 wing=(category==1)
 if np.any(wing):
  # Root coverts use the actual spotted flank instead of nearest-mask streaks;
  # outer vanes retain the independent dorsal photographic feather structure.
  a=smooth((np.abs(x[wing])-.14)/.17)
  d=sample(2,1657+x[wing]/.0010,310-z[wing]/.00091)
  cov=tile(z[wing],np.abs(x[wing])*.8)
  col[wing]=cov*(1-a[:,None])+d*a[:,None]
 # use actual continuous reference speckles across rounded torso, not projecting unrelated face pixels.
 body=(category==0)&(y>.155)&(y<.442)&(z<.180)
 if np.any(body):
  # A continuous body by normal-dominant actual image panel, no triple overlay.
  ww=np.abs(n[body])**8+.0001;ww/=ww.sum(1,keepdims=True)
  pat=tile(z[body],y[body])*ww[:,0,None]+tile(x[body],z[body])*ww[:,1,None]+tile(x[body],y[body])*ww[:,2,None]
  blend=(1-smooth((y[body]-.395)/.047))*smooth((y[body]-.15)/.035)
  col[body]=col[body]*(1-blend[:,None])+pat*blend[:,None]
 # narrow neck remains dark as actual photo.
 neck=(category==0)&(y>.395)&(y<.48)
 col[neck]*=.88
 # source scale patch applied to lower legs, no mismapped torso/face.
 leg=(category==0)&(y<.155)
 if np.any(leg):
  col[leg]=.55*side[leg]+.45*front[leg]
  band=.91+.09*np.cos(y[leg]/.0034*2*np.pi)
  col[leg]*=band[:,None]
 tail=(category==2);col[tail]=.72*side[tail]+.28*dorsal[tail]
 # warm horn, beak and wattle geometry have their own natural material (not copied from backdrop)
 return np.clip(col,0,1)

# GLB model components
parts=[]
def vnorm(P,T):
 n=np.zeros_like(P);c=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
 for k in range(3):np.add.at(n,T[:,k],c)
 return unit(n)
def mesh(name,p,t,weights,cat=0,mat='photo',normal=None):
 p=np.asarray(p,float);t=np.asarray(t,np.int32)
 area=np.linalg.norm(np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]),axis=1)
 t=t[area>1e-10]
 if isinstance(weights,str):
  ids=np.full((len(p),4),JI[weights],np.uint16);w=np.zeros((len(p),4));w[:,0]=1
 else:ids,w=weights
 n=vnorm(p,t) if normal is None else np.asarray(normal,float)
 bad=np.linalg.norm(n,axis=1)<.1;n[bad]=V(0,1,0)
 parts.append((name,p,t,n,ids,w,cat,mat))
def body_weights(p):
 y,z=p[:,1],p[:,2];scores=np.zeros((len(p),len(NAMES)))
 # continuous body/neck transitions; direct joints are age/species-specific.
 a=smooth((z+.11)/.27);neck=smooth((y-.345)/.09)*smooth((z-.085)/.085);head=smooth((y-.475)/.05)
 scores[:,JI['pelvis']]=(1-a)*(1-neck)
 scores[:,JI['chest']]=a*(1-neck)
 nblend=smooth((y-.395)/.095)
 scores[:,JI['neck_base']]=neck*(1-head)*(1-nblend)
 scores[:,JI['neck_mid']]=neck*(1-head)*nblend
 scores[:,JI['head']]=neck*head
 ix=np.argsort(scores,axis=1)[:,-4:][:,::-1];w=np.take_along_axis(scores,ix,axis=1);w/=np.maximum(w.sum(1,keepdims=True),1e-9)
 return ix.astype(np.uint16),w
def smooth_min(a,b,k):
 h=np.maximum(k-np.abs(a-b),0)/k
 return np.minimum(a,b)-h*h*k*.25
def ellipsoid_field(grid,center,radii,angle=0):
 p=grid-np.array(center);p=p@rx(angle)
 r=np.array(radii);q=p/r
 # approximate Euclidean distance correct near surface; Claude technique smooth union
 return (np.linalg.norm(q,axis=-1)-1)*min(r)
def capsule_field(grid,a,b,ra,rb):
 a,b=np.array(a),np.array(b);d=b-a;t=np.clip(np.sum((grid-a)*d,axis=-1)/(d@d),0,1)
 return np.linalg.norm(grid-(a+t[...,None]*d),axis=-1)-(ra+(rb-ra)*t)
def create_body(lod):
 step=.0038 if not lod else .0052
 lo=V(-.175,.105,-.242);hi=V(.175,.605,.271)
 xyz=[np.arange(a,b+step,step) for a,b in zip(lo,hi)]
 grid=np.stack(np.meshgrid(*xyz,indexing='ij'),-1)
 d=ellipsoid_field(grid,(0,.286,-.030),(.143,.146,.205),-9)
 d=smooth_min(d,ellipsoid_field(grid,(0,.326,.105),(.113,.123,.102),-14),.022)
 d=smooth_min(d,ellipsoid_field(grid,(0,.251,-.144),(.108,.108,.093),18),.019)
 d=smooth_min(d,capsule_field(grid,(0,.368,.137),(0,.470,.181),.054,.030),.018)
 d=smooth_min(d,capsule_field(grid,(0,.466,.181),(0,.524,.215),.031,.027),.014)
 d=smooth_min(d,ellipsoid_field(grid,(0,.537,.215),(.034,.043,.043),-8),.011)
 p,t,_,_=marching_cubes(d,level=0,spacing=(step,)*3,gradient_direction='ascent');p+=lo
 # orient normals outward using nearest field direction approximated by overall surface sign (marching cube orientation).
 n=vnorm(p,t)
 if np.mean(np.sum((p-V(0,.3,0))*n,axis=1))<0:t=t[:,::-1]
 p,t=fs.simplify(p,t,target_count=1600 if lod else 3000)
 mesh('SDF spotted body and neck',p,t,body_weights(p),0,'photo')
def ellipsoid(name,c,r,weight,mat='photo',nr=20,ns=12,angles=None,cat=0):
 c=np.array(c);r=np.array(r);p=[]
 for j in range(1,ns):
  theta=np.pi*j/ns
  for k in range(nr):
   a=2*np.pi*k/nr;p.append(c+r*V(np.sin(theta)*np.cos(a),np.cos(theta),np.sin(theta)*np.sin(a)))
 top=len(p);p.append(c+V(0,r[1],0));bot=len(p);p.append(c-V(0,r[1],0));t=[]
 for j in range(ns-2):
  for k in range(nr):
   a=j*nr+k;b=j*nr+(k+1)%nr;c0=(j+1)*nr+k;d=(j+1)*nr+(k+1)%nr;t.extend([(a,c0,b),(b,c0,d)])
 for k in range(nr):
  t.append((top,k,(k+1)%nr));a=(ns-2)*nr+k;b=(ns-2)*nr+(k+1)%nr;t.append((bot,b,a))
 p=np.array(p);t=np.array(t)
 if angles is not None:p=c+(p-c)@angles.T
 # ensure outward orientation
 if np.mean(np.sum((p-c)*vnorm(p,t),axis=1))<0:t=t[:,::-1]
 mesh(name,p,t,weight,cat,mat)
def tube(name,a,b,ra,rb,weight,mat='photo',nr=12,segments=5,cat=0):
 a,b=np.array(a),np.array(b);d=unit(b-a);u=unit(np.cross(d,V(0,0,1) if abs(d[2])<.9 else V(0,1,0)));v=np.cross(d,u);p=[];t=[]
 for j in range(segments+1):
  f=j/segments;c=a+(b-a)*f;rad=ra*(1-f)+rb*f
  for k in range(nr):
   th=2*np.pi*k/nr;p.append(c+rad*(u*np.cos(th)+v*np.sin(th)))
 for j in range(segments):
  for k in range(nr):
   aa=j*nr+k;bb=j*nr+(k+1)%nr;cc=(j+1)*nr+k;dd=(j+1)*nr+(k+1)%nr;t.extend([(aa,bb,cc),(bb,dd,cc)])
 pp=len(p);p.append(a);qq=len(p);p.append(b)
 for k in range(nr):t.append((pp,(k+1)%nr,k));t.append((qq,segments*nr+k,segments*nr+(k+1)%nr))
 p=np.array(p);t=np.array(t)
 if np.mean(np.sum((p-(a+b)/2)*vnorm(p,t),axis=1))<0:t=t[:,::-1]
 mesh(name,p,t,weight,cat,mat)
def feather(name,a,b,width,bone,cat,lod,arch=.012,twist=0):
 a,b=np.array(a),np.array(b);d=unit(b-a);cross=unit(np.cross(V(0,1,0),d));up=unit(np.cross(d,cross));p=[];t=[]
 seg=4 if lod else 7
 for j in range(seg+1):
  q=j/seg;center=a+(b-a)*q+V(0,arch*np.sin(np.pi*q),0)
  # tapered base and rounded tip; layered 3D vane, not billboard
  w=width*(.14+.86*np.sin(np.pi*(.03+.94*q**.68))**.40) if j<seg else width*.46
  for k in [-1,0,1]:
   p.append(center+cross*w*k*(1+twist*q)+up*(.004*(1-abs(k))*np.sin(np.pi*q)))
 for j in range(seg):
  for k in range(2):i=j*3+k;t.extend([(i,i+3,i+1),(i+1,i+3,i+4)])
 p=np.array(p);t=np.array(t)
 if vnorm(p,t)[:,1].mean()<0:t=t[:,::-1]
 mesh(name,p,t,bone,cat,'photo')
def build_wings(lod):
 for lab,s in [('L',1),('R',-1)]:
  def v(x,y,z):return V(x*s,y,z)
  # continuous overlapping root-to-hand wing surface, weighted smoothly between articulated segments.
  span=11 if lod else 16;chord=4 if lod else 6
  pp=[];tt=[];ji=[];ww=[]
  for j in range(span+1):
   f=j/span;x=.075+.370*f
   leading=.103+.020*np.sin(np.pi*f)-.046*f*f
   trailing=-.095-.060*np.sin(np.pi*f)-.006*f
   if f>.84:
    blend=smooth((f-.84)/.16);mid=(leading+trailing)/2;leading=(1-blend)*leading+blend*(mid+.018);trailing=(1-blend)*trailing+blend*(mid-.018)
   for k in range(chord+1):
    q=k/chord;z=leading+(trailing-leading)*q;y=.342-.029*f*f+.007*np.sin(np.pi*q)
    pp.append(v(x,y,z))
    if x<.18:bone1,bone2='wing_shoulder_'+lab,'wing_elbow_'+lab;a=0.
    elif x<.30:bone1,bone2='wing_shoulder_'+lab,'wing_elbow_'+lab;a=smooth((x-.18)/.12)
    elif x<.40:bone1,bone2='wing_elbow_'+lab,'wing_wrist_'+lab;a=smooth((x-.30)/.10)
    else:bone1,bone2='wing_wrist_'+lab,'wing_tip_'+lab;a=smooth((x-.40)/.045)
    ji.append([JI[bone1],JI[bone2],JI[bone2],JI[bone2]]);ww.append([1-a,a,0,0])
  for j in range(span):
   for k in range(chord):
    i=j*(chord+1)+k;n=i+chord+1;tt.extend([(i,n,i+1),(i+1,n,n+1)])
  pp=np.array(pp);tt=np.array(tt);nn=vnorm(pp,tt)
  if nn[:,1].mean()<0:tt=tt[:,::-1]
  mesh(lab+' continuous wing contour',pp,tt,(np.array(ji,np.uint16),np.array(ww)),1,'photo')
  # secondary flight feathers, rooted close to forearm with overlapping broad vanes
  for i,x in enumerate(np.linspace(.125,.324,10 if lod else 14)):
   f=i/(9 if lod else 13);a=v(x,.338-.006*f,.065-.055*f);b=v(x+.035+.020*f,.322-.012*f,-.112-.047*f)
   bn='wing_shoulder_'+lab if x<.218 else 'wing_elbow_'+lab
   feather(f'{lab} secondary {i+1}',a,b,.0165,bn,1,lod,.007)
  # hand primaries fan around rounded distal edge (no flat toy-like rectangular wing)
  for i in range(10):
   f=i/9;a=v(.290+.045*f,.333,.018-.042*f)
   b=v(.431+.055*np.sin(np.pi*f*.88)-.070*f,.314,-.005-.171*f)
   feather(f'{lab} primary {i+1}',a,b,.018 if i<6 else .020,'wing_wrist_'+lab if i<8 else 'wing_tip_'+lab,1,lod,.010)
  # upper compound coverts: layered feather groups, smaller at shoulder and wrist
  for row in range(2 if not lod else 1):
   for i,x in enumerate(np.linspace(.108,.365,7 if lod else 12)):
    f=(x-.128)/.237;a=v(x,.351-row*.008-.012*f,.098-row*.027-.060*f);b=v(x+.040,.346-row*.008-.017*f,.018-row*.040-.050*f)
    bn='wing_shoulder_'+lab if x<.218 else ('wing_elbow_'+lab if x<.33 else 'wing_wrist_'+lab)
    feather(f'{lab} covert {row}-{i}',a,b,.017 if row==0 else .019,bn,1,lod,.004)
def build_tail(lod):
 for i,k in enumerate(np.linspace(-1,1,7 if lod else 9)):
  a=V(k*.042,.253,-.170);b=V(k*.060,.111+.015*abs(k),-.260+.018*abs(k))
  feather(f'tail feather {i+1}',a,b,.0195,'tail',2,lod,.005)
def build_head(lod):
 nr=10 if lod else 14
 # single rounded casque, not stacked spheres: smooth union and original photo mask.
 step=.0019 if lod else .0016;lo=V(-.027,.552,.151);hi=V(.027,.620,.223)
 xyz=[np.arange(a,b+step,step) for a,b in zip(lo,hi)];grid=np.stack(np.meshgrid(*xyz,indexing='ij'),-1)
 d=ellipsoid_field(grid,(0,.573,.195),(.020,.019,.026),-8)
 d=smooth_min(d,ellipsoid_field(grid,(0,.590,.183),(.017,.024,.021),-22),.006)
 p,t,_,_=marching_cubes(d,0,spacing=(step,)*3,gradient_direction='ascent');p+=lo
 if np.mean(np.sum((p-V(0,.582,.19))*vnorm(p,t),axis=1))<0:t=t[:,::-1]
 p,t=fs.simplify(p,t,target_count=150 if lod else 260)
 mesh('single curved natural casque',p,t,'head',3,'photo')
 # short curved bill with separated but closed lower mandible, not elongated generic beak
 tube('upper bill',(0,.541,.244),(0,.535,.284),.020,.0035,'beak','bill',nr,5)
 ellipsoid('lower bill',(0,.529,.261),(.015,.006,.019),'beak','bill',nr,8,rx(8))
 for lab,s in [('L',1),('R',-1)]:
  ellipsoid(f'{lab} fleshy red wattle',(s*.031,.516,.233),(.010,.018,.011),'head','wattle',nr,6 if lod else 8,rz(s*12))
  ellipsoid(f'{lab} dark eye socket',(s*.029,.548,.229),(.010,.012,.012),'head','eyebrow',nr,5 if lod else 7)
  ellipsoid(f'{lab} eye iris',(s*.036,.550,.230),(.006,.008,.008),'head','iris',nr,5 if lod else 7)
  ellipsoid(f'{lab} glossy pupil',(s*.040,.550,.232),(.004,.0055,.0055),'head','eye',nr,5 if lod else 7)
  ellipsoid(f'{lab} nostril',(s*.014,.544,.262),(.003,.0023,.0033),'beak','eye',10,6)
def build_legs(lod):
 nr=6 if lod else 10
 for lab,s in [('L',1),('R',-1)]:
  for a,b,ra,rb in [('thigh','knee',.020,.012),('knee','hock',.012,.009),('hock','foot',.009,.008)]:
   tube(f'{lab} {a} natural scale',J[a+'_'+lab],J[b+'_'+lab],ra,rb,a+'_'+lab,'photo',nr,3 if lod else 4)
  ellipsoid(f'{lab} tarsal foot',J['foot_'+lab]+V(0,-.006,.003),(.012,.010,.014),'foot_'+lab,'photo',nr,5 if lod else 7)
  for i,(dx,dz,l) in enumerate([(-.027,.047,.06),(0,.066,.069),(.027,.047,.06),(.012,-.027,.030)],1):
   a=J[f'toe{i}_a_{lab}'];b=J[f'toe{i}_b_{lab}'];end=a+V(s*dx,-.004,dz)
   tube(f'{lab} toe{i} base',a,b,.006,.0045,f'toe{i}_a_{lab}','photo',nr,2 if lod else 3)
   tube(f'{lab} toe{i} tip',b,end,.0048,.0025,f'toe{i}_b_{lab}','photo',nr,2 if lod else 3)
   tip=end+unit(end-b)*.010;tip[1]=max(.002,tip[1]-.003)
   tube(f'{lab} toe{i} horn claw',end,tip,.0027,.0006,f'toe{i}_b_{lab}','claw',nr,2 if lod else 3)

class GLB:
 def __init__(self):
  self.j={'asset':{'version':'2.0','generator':'Sea Ledger original native Numida meleagris SDF/photobake'},'scene':0,'scenes':[{'nodes':[0]}],
  'nodes':[{'name':'Numida_meleagris','children':[1]}],'bufferViews':[],'accessors':[],'meshes':[],'materials':[],'images':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}],'skins':[],'animations':[]}
  self.b=bytearray()
 def view(self,raw,target=None):
  off=len(self.b);self.b.extend(raw);self.b.extend(bytes((-len(self.b))%4));i=len(self.j['bufferViews']);d={'buffer':0,'byteOffset':off,'byteLength':len(raw)}
  if target:d['target']=target
  self.j['bufferViews'].append(d);return i
 def acc(self,v,t,c,target=None,bounds=False):
  dt={5126:'<f4',5125:'<u4',5123:'<u2'}[c];v=np.asarray(v,dtype=dt);d={'bufferView':self.view(v.tobytes(),target),'componentType':c,'count':len(v),'type':t}
  if bounds:d.update(min=v.reshape(len(v),-1).min(0).tolist(),max=v.reshape(len(v),-1).max(0).tolist())
  i=len(self.j['accessors']);self.j['accessors'].append(d);return i
 def tex(self,im,name):
  buf=io.BytesIO();im.save(buf,'JPEG',quality=94,subsampling=0);self.j['images'].append({'name':name,'mimeType':'image/jpeg','bufferView':self.view(buf.getvalue())});self.j['textures'].append({'source':len(self.j['images'])-1,'sampler':0});return len(self.j['textures'])-1
 def save(self,name):
  self.j['buffers']=[{'byteLength':len(self.b)}];raw=json.dumps(self.j,separators=(',',':')).encode();raw+=b' '*((-len(raw))%4)
  out=struct.pack('<4sII',b'glTF',2,12+8+len(raw)+8+len(self.b))+struct.pack('<I4s',len(raw),b'JSON')+raw+struct.pack('<I4s',len(self.b),b'BIN\0')+self.b
  Path(name).write_bytes(out);return hashlib.sha256(out).hexdigest(),len(out)

def bake_photo(photoparts,lod):
 # One compact UV cell per triangle, reference mask-baked with nearest foreground padding.
 P=[];T=[];N=[];I=[];W=[];C=[];names=[];off=0
 for name,p,t,n,ids,w,c,_ in photoparts:
  P.append(p);T.append(t+off);N.append(n);I.append(ids);W.append(w);C.extend([c]*len(t));off+=len(p);names.append(name)
 P=np.concatenate(P);N=np.concatenate(N);I=np.concatenate(I);W=np.concatenate(W);T=np.concatenate(T);C=np.array(C)
 atlas_size=1536 if lod else 2048;grid=int(np.ceil(np.sqrt(len(T))));cell=atlas_size//grid;assert cell>=9
 img=np.zeros((atlas_size,atlas_size,3),np.uint8);img[:]=[45,40,38];uv=np.empty((len(T),3,2),float)
 # clamped barycentric per cell; padding pixels extrapolate nearest valid point, limiting seam bleed
 yy,xx=np.mgrid[0:cell,0:cell];u=np.clip((xx-1)/(cell-3),0,1);v=np.clip((yy-1)/(cell-3),0,1)
 f=np.maximum(1,u+v);u/=f;v/=f;bary=np.stack([1-u-v,u,v],-1).reshape(-1,3)
 for start in range(0,len(T),96):
  ii=np.arange(start,min(start+96,len(T)));tris=T[ii];pp=np.einsum('ab,nbc->nac',bary,P[tris]);nn=unit(np.einsum('ab,nbc->nac',bary,N[tris]))
  col=photo(pp.reshape(-1,3),nn.reshape(-1,3),np.repeat(C[ii],len(bary))).reshape(len(ii),cell,cell,3)
  for j,k in enumerate(ii):
   x=(k%grid)*cell;y=(k//grid)*cell;img[y:y+cell,x:x+cell]=(col[j]*255).astype(np.uint8)
   uv[k]=np.array([[x+1.5,y+1.5],[x+cell-1.5,y+1.5],[x+1.5,y+cell-1.5]])/atlas_size
 # Duplicate vertices by triangle for atlas coordinates; preserve precomputed smooth normal and weights
 return P[T].reshape(-1,3),N[T].reshape(-1,3),I[T].reshape(-1,4),W[T].reshape(-1,4),uv.reshape(-1,2),np.arange(len(T)*3,dtype=np.uint32),Image.fromarray(img),len(T)

# Entirely authored bird locomotion. Closed wing orientation computed from anatomical segment directions.
def fold_global(label,s):
 # Measured fit of ACTUAL weighted wing samples to body envelope (V2 residual 3.1227
 # to V3 residual .4625, mobile mesh), preserving exact bone lengths.
 # Right side mirrored by reflection, no negative runtime scale.
 names=[f'wing_{n}_{label}' for n in ('shoulder','elbow','wrist','tip')]
 fitted=np.array([[.3590726265,.6771008868,-.4356312322],[-1.1240835931,-1.9488005777,-1.5473939034],[.7084180496,.2032598303,-1.1004134553],[-1.5218124313,1.6311487121,.6156544688]])
 rr=R.from_rotvec(fitted).as_matrix();m=np.diag([-1,1,1])
 return {n:(q if s>0 else m@q@m) for n,q in zip(names,rr)}
FOLD={**fold_global('L',1),**fold_global('R',-1)}
def closed_local(name):
 parent=P[name];return FOLD[parent].T@FOLD[name] if parent in FOLD else FOLD[name]
def lerprot(a,b,t):
 return (R.from_matrix(a)*R.from_rotvec((R.from_matrix(a).inv()*R.from_matrix(b)).as_rotvec()*t)).as_matrix()
def fabrik(start,goal,points):
 p=np.array(points,float);p[0]=start
 lengths=np.linalg.norm(np.diff(p,axis=0),axis=1)
 # use exact rig segment lengths, preserve naturally bent knee/hock initialization.
 for i in range(15):
  p[-1]=goal
  for k in range(len(p)-2,-1,-1):p[k]=p[k+1]+unit(p[k]-p[k+1])*lengths[k]
  p[0]=start
  for k in range(1,len(p)):p[k]=p[k-1]+unit(p[k]-p[k-1])*lengths[k-1]
 return p
def pose(label,t,duration):
 phase=t/duration;cycle=2*np.pi*phase; local={n:np.eye(3) for n in NAMES};pel=J['pelvis'].copy();bob=0;pitch=0;spread=0;flap=0;flight=0;stride=0;death_roll=0
 if label in ('Idle','Idle_Look','Alert','Peck','Graze','Wing_Fold'):
  bob=.002*np.sin(cycle)
  if label=='Idle_Look':local['head']=ry(13*np.sin(cycle))
  if label=='Alert':local['neck_mid']=rx(-8*np.sin(np.pi*phase)**2);local['head']=ry(10*np.sin(cycle))
  if label in ('Peck','Graze'):
   a=np.sin(np.pi*phase)**2;pitch=12*a
   local['neck_base']=rx(53*a);local['neck_mid']=rx(45*a);local['head']=rx(-12*a)
   bob=-.015*a
  if label=='Wing_Fold':spread=1-smooth(phase)
 elif label in ('Walk','Run','Flee_Start'):
  stride=.120 if label=='Walk' else .185
  if label=='Flee_Start':stride*=smooth(phase)
  bob=.004*np.cos(2*cycle);pitch=3 if label=='Walk' else 8
  local['neck_mid']=rx(5*np.sin(2*cycle));local['head']=rx(-5*np.sin(2*cycle))
  if label=='Flee_Start':spread=.25*np.sin(np.pi*phase)**2
 elif label in ('Fly_Flap','Fly_Glide','Fly_Takeoff','Fly_Land'):
  spread=1;flight=1
  if label=='Fly_Flap':flap=43*np.sin(cycle)
  if label=='Fly_Glide':flap=4*np.sin(cycle)
  if label=='Fly_Takeoff':spread=smooth(phase*2.3);flight=smooth(phase);flap=43*np.sin(cycle*2)*spread;bob=.085*flight
  if label=='Fly_Land':spread=1-smooth((phase-.53)/.47);flight=1-smooth(phase);flap=27*np.sin(cycle*2)*spread;bob=.07*flight
  pitch=5*flight;local['tail']=rx(-7*flight)
 elif label=='Death':
  a=smooth(phase);pitch=7*a;death_roll=72*a;pel[1]-=.105*a
 pel[1]+=bob;local['pelvis']=rz(death_roll)@rx(pitch)
 # open/folded wings blend locally; independent shoulder/elbow/wrist/tip articulation
 for lab,s in [('L',1),('R',-1)]:
  for k,name in enumerate(('shoulder','elbow','wrist','tip')):
   n=f'wing_{name}_{lab}'
   openpose=rz(s*flap*(1 if k==0 else (.20 if k==1 else .11 if k==2 else .07)))@ry(s*(3 if k==1 else 0)*np.sin(cycle))
   local[n]=lerprot(closed_local(n),openpose,spread)
 # FK pelvis parent; derive leg motion with exact lengths and two-foot planted gait.
 rp=local['root'];pr=rp@local['pelvis'];pel_world=rp@pel
 for lab,s in [('L',1),('R',-1)]:
  ns=[f'{n}_{lab}' for n in ('thigh','knee','hock','foot')]
  rest=np.array([J[n] for n in ns]);start=pel_world+pr@(rest[0]-J['pelvis'])
  ph=(phase+(0 if lab=='L' else .5))%1
  stance=.60 if label=='Walk' else .52
  if stride:
   if ph<stance:z=stride*(.5-ph/stance);lift=0
   else:
    q=(ph-stance)/(1-stance);z=stride*(-.5+smooth(q));lift=(.035 if label=='Walk' else .060)*np.sin(np.pi*q)
  else:z=0;lift=0
  goal=rest[-1]+V(0,lift,z)
  if flight:goal=goal*(1-flight)+V(s*.070,.174,-.065)*flight
  if label=='Death':goal=rest[-1]+V(s*.010,.035*smooth(phase),-.014*smooth(phase))
  pts0=np.array([start+pr@(q-rest[0]) for q in rest]);pts=fabrik(start,goal,pts0)
  parent_r=pr
  for i in range(3):
   name=ns[i];target=align(rest[i+1]-rest[i],pts[i+1]-pts[i])
   local[name]=parent_r.T@target;parent_r=target
  foot_r=rx(-20*flight+(14*np.sin(2*np.pi*ph) if stride and ph>stance else 0))
  if label=='Death':foot_r=rz(death_roll*.5)@foot_r
  local[ns[3]]=parent_r.T@foot_r
  for i in range(1,5):
   curl=(18*flight if i<4 else -9*flight)+(8*np.sin(np.pi*(ph-stance)/(1-stance)) if stride and ph>stance else 0)
   local[f'toe{i}_a_{lab}']=rx(curl);local[f'toe{i}_b_{lab}']=rx(curl*.5)
 return local,pel
CLIPS={'Idle':2.4,'Idle_Look':2.8,'Walk':.70,'Run':.46,'Peck':1.3,'Graze':1.7,'Alert':1.2,'Wing_Fold':.8,
'Fly_Flap':.48,'Fly_Glide':1.5,'Fly_Takeoff':1.0,'Fly_Land':1.1,'Flee_Start':.85,'Death':1.15}

def rig_glb(g):
 for n in NAMES:
  nd={'name':n,'translation':(J[n]-(J[P[n]] if P[n] else 0)).tolist()}
  kids=[JI[k]+1 for k in NAMES if P[k]==n]
  if kids:nd['children']=kids
  g.j['nodes'].append(nd)
 ib=np.tile(np.eye(4),(len(NAMES),1,1));ib[:,3,:3]=-np.array([J[n] for n in NAMES])
 g.j['skins']=[{'joints':list(range(1,len(NAMES)+1)),'skeleton':1,'inverseBindMatrices':g.acc(ib.reshape(-1,16),'MAT4',5126)}]
def collect(g,lod):
 phot=[p for p in parts if p[-1]=='photo'];p,n,ids,w,uv,t,im,ntri=bake_photo(phot,lod)
 tex=g.tex(im,'three-view masked feathers and scales');im.save('atlas_v3_mobile.jpg' if lod else 'atlas_v3.jpg',quality=92,subsampling=0)
 g.j['materials'].append({'name':'Masked photographic spotted feather/scale atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':tex},'roughnessFactor':.88,'metallicFactor':0},'doubleSided':True})
 color={'horn':(.38,.29,.19,1),'bill':(.44,.39,.28,1),'wattle':(.52,.055,.035,1),'eyebrow':(.032,.030,.028,1),'iris':(.21,.12,.055,1),'eye':(.008,.009,.010,1),'claw':(.36,.29,.19,1)}
 mati={'photo':0}
 for nm,c in color.items():
  mati[nm]=len(g.j['materials']);g.j['materials'].append({'name':nm,'pbrMetallicRoughness':{'baseColorFactor':c,'roughnessFactor':.26 if nm=='eye' else .72,'metallicFactor':0},'doubleSided':True})
 def add(nm,p,n,ids,w,t,m,uv=None):
  attrs={'POSITION':g.acc(p,'VEC3',5126,34962,True),'NORMAL':g.acc(n,'VEC3',5126,34962),'JOINTS_0':g.acc(ids,'VEC4',5123,34962),'WEIGHTS_0':g.acc(w,'VEC4',5126,34962)}
  if uv is not None:attrs['TEXCOORD_0']=g.acc(uv,'VEC2',5126,34962)
  pr={'attributes':attrs,'indices':g.acc(t.reshape(-1,1),'SCALAR',5125,34963),'material':m}
  g.j['meshes'].append({'name':nm,'primitives':[pr]});g.j['nodes'].append({'name':nm,'mesh':len(g.j['meshes'])-1,'skin':0});g.j['nodes'][0]['children'].append(len(g.j['nodes'])-1)
 add('Articulated feather body wings tail and legs',p,n,ids,w,t,0,uv)
 for nm,p,t,n,ids,w,cat,mat in parts:
  if mat=='photo':continue
  add(nm,p,n,ids,w,t,mati[mat]);ntri+=len(t)
 return ntri
def build_anim(g):
 stats={}
 for label,dur in CLIPS.items():
  count=max(8,int(dur*30)+1);ts=np.linspace(0,dur,count,dtype=np.float32)
  rr={n:[] for n in NAMES};pp=[];foot_errors=[]
  for t in ts:
   l,p=pose(label,float(t),dur);pp.append(p-J['root'])
   for n in NAMES:rr[n].append(R.from_matrix(l[n]).as_quat())
  ti=g.acc(ts.reshape(-1,1),'SCALAR',5126,bounds=True)
  an={'name':label,'samplers':[],'channels':[]}
  for n in NAMES:
   q=np.asarray(rr[n]);q[1:]*=np.where(np.sum(q[1:]*q[:-1],axis=1)<0,-1,1)[:,None]
   # deterministic continuity after sign changes
   for i in range(1,len(q)):
    if q[i]@q[i-1]<0:q[i]*=-1
   assert np.isfinite(q).all();vi=g.acc(q,'VEC4',5126)
   an['samplers'].append({'input':ti,'output':vi,'interpolation':'LINEAR'});an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':JI[n]+1,'path':'rotation'}})
  vi=g.acc(pp,'VEC3',5126);an['samplers'].append({'input':ti,'output':vi,'interpolation':'LINEAR'});an['channels'].append({'sampler':len(an['samplers'])-1,'target':{'node':JI['pelvis']+1,'path':'translation'}})
  g.j['animations'].append(an);stats[label]={'duration':dur,'frames':count}
 return stats
def build(lod):
 parts.clear();create_body(lod);build_head(lod);build_legs(lod);build_wings(lod);build_tail(lod)
 g=GLB();rig_glb(g);tri=collect(g,lod);clips=build_anim(g)
 name='guineafowl_v3_mobile.glb' if lod else 'guineafowl_v3.glb'
 sha,size=g.save(name)
 return {'file':name,'triangles':tri,'bytes':size,'sha256':sha,'bones':len(NAMES),'clips':clips}
if __name__=='__main__':
 report={'species':'Numida meleagris','reference':'ImageGen original 3-view photo-style reference', 'reference_sha256':hashlib.sha256(Path('reference.png').read_bytes()).hexdigest(),'source':'independent Godot-native SDF smooth union + masked photo bake and authored rig/motions; no other GLB or external motion used','full':build(False),'mobile':build(True),'status':'REVIEW_HOLD'}
 Path('receipt_v3.json').write_text(json.dumps(report,indent=2));print(json.dumps(report,indent=2))
