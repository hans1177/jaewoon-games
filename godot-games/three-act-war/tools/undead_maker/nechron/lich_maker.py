"""Lich: existing card source, exact 69-joint skeleton/6 source game clips.
Source-specific review only. Helpers are read-only sibling undead_maker code.
"""
from pathlib import Path
import sys, math, json, hashlib, copy, io, struct
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, binary_erosion
from scipy.spatial.transform import Rotation,Slerp
R=Path(__file__).resolve().parent
sys.path.insert(0,str(R/'references'));sys.path.insert(0,str(R.parent))
from undead_maker import Mesh, Writer, read_glb, access, unit, global_pos, sha_git
TAU=2*math.pi
SRC={'lich.png':'6a931d15eb3f0deb06fb6884e7105755d8b70bb2','lich_face.png':'6033edf59a00caa3b4764bfd4f2197ae716ab4f7','lich.webp':'a946b48d45b7f51da962db636cd16bcfbd0bdf07','skeleton_pirate.glb':'2837b320023fc9c7a2a93c872f311fd4d0f5e010','skeleton_pirate_skin.jpg':'1710c638eada4a2d00cbd5f2f13ac77ee8b0e99c','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def source(name):
 b=(R/'input'/name).read_bytes(); assert sha_git(b)==SRC[name],name; return b
def arrimg(name):return np.array(Image.open(io.BytesIO(source(name))).convert('RGB'))
def blend(*pairs):
 ids=[x[0] for x in pairs];w=[max(0.,x[1]) for x in pairs];s=sum(w);return (tuple((ids+[0]*4)[:4]),tuple(([z/s for z in w]+[0.]*4)[:4]))
class Atlas:
 def __init__(self):
  self.art=arrimg('lich.png');self.face=arrimg('lich_face.png');self.img=Image.new('RGB',(2048,2048),(50,51,52));self.patches={};self.stats={};self.counts={}
  boxes={
   'hood':[(209,77,260,171),(678,90,753,240),(1175,90,1298,275)],
   'torso':[(203,245,238,328),(709,265,744,327),(1230,285,1280,315)],
   'metal':[(176,192,215,207),(725,194,772,212),(1143,196,1180,210)],
   'robe':[(197,489,232,534),(747,559,785,590),(1153,521,1191,559)],
   'teal':[(273,448,302,500),(676,426,695,504),(1240,449,1270,513)]}
  for i,(kind,crops) in enumerate(boxes.items()):
   for k,box in enumerate(crops):
    idx=i*3+k;X=(idx%4)*248;Y=(idx//4)*248;self.add(kind+'_'+str(k),self.art,box,(X,Y,240,240),'teal' if kind=='teal' else 'dark' if kind in ('metal','robe','torso') else 'none')
  self.add('face_front',self.face,(173,310,361,565),(1010,0,508,508),'none')
  self.add('face_rear',self.face,(727,241,847,436),(1530,0,508,508),'none')
  self.add('pirate',arrimg('skeleton_pirate_skin.jpg'),(0,0,1024,1024),(1010,520,508,508),'none')
  self.add('hair',self.face,(1130,410,1244,594),(0,1020,490,490),'none')
  self.add('crystal',self.face,(246,182,282,229),(500,1020,490,490),'none')
  sw=[('bone',self.face,(213,566,243,611)),('dark',self.face,(257,424,264,450)),('eye',self.face,(204,388,225,406)),('trim',self.art,(221,340,229,350)),('leather',self.art,(249,327,273,341)),('cloth',self.art,(218,468,242,516)),('metal',self.art,(177,188,205,207)),('metal2',self.art,(182,244,207,260)),('teal',self.art,(277,456,305,504)),('gold',self.art,(277,346,284,365)),('glass',self.face,(244,185,279,219)),('boot',self.art,(205,785,221,801))]
  for i,(name,im,box) in enumerate(sw):
   X=1010+(i%6)*170;Y=1040+(i//6)*170;self.add(name,im,box,(X,Y,156,156),'none')
 def add(self,k,im,box,rect,mode):
  x,y,x1,y1=box;z=im[y:y1,x:x1].copy();f=z.astype(float);r,g,b=f.transpose(2,0,1);l=f.mean(2)
  valid=np.ones(l.shape,bool)
  if mode=='dark':valid=(l<100)&(l>20)&(np.ptp(f,axis=2)<36)&~((g>r+7)&(b>r+7))
  elif mode=='teal':valid=(l<102)&(g>r+5)&(b>r+5)
  elif mode=='gold':valid=(l>65)&(l<222)&(r>g+6)&(g>b+7)
  if mode!='none':
   interior=binary_erosion(valid,iterations=2,border_value=0)
   if interior.sum()<32:interior=binary_erosion(valid,iterations=1,border_value=0)
   assert interior.sum()>20,(k,int(interior.sum()))
   _,ii=distance_transform_edt(~interior,return_indices=True);z=z[ii[0],ii[1]];self.stats[k]={'crop':box,'semantic':mode,'interior_pixels':int(interior.sum()),'total':int(interior.size)}
  X,Y,W,H=rect;self.img.paste(Image.fromarray(z).resize((W,H),Image.Resampling.BILINEAR),(X,Y));self.patches[k]=rect
 def uv(self,k,u=.5,v=.5):
  x,y,w,h=self.patches[k];return ((x+np.clip(u,.015,.985)*w)/2048,(y+np.clip(v,.015,.985)*h)/2048)
 def sample(self,k,p):return self.uv(k,.2+.6*((p[0]*2.2+p[2]*1.5+.5)%1),.2+.6*((p[1]*1.4+p[2]*.4+.5)%1))
 def bytes(self):
  z=io.BytesIO();self.img.save(z,format='PNG',optimize=True);return z.getvalue()
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[];self.mats=[]
 def vert(self,p,n,bone,mat='bone',uv=None):q=super().vert(p,n,bone,mat,uv);self.mats.append(mat);return q
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def project(self,start,kind):
  ids=np.unique(np.array(self.f[start:]).ravel());pp=np.array([self.p[i] for i in ids]);lo=pp.min(0);hi=pp.max(0);cache={}
  for ii in range(start,len(self.f)):
   tri=self.f[ii]
   if any(self.mats[q] in ('trim','gold','eye','glass','bone','dark') for q in tri):continue
   nn=np.mean([self.n[q] for q in tri],0);view=1 if abs(nn[0])>abs(nn[2])*1.15 else (0 if nn[2]>=0 else 2);key=kind+'_'+str(view);new=[]
   for q in tri:
    if (q,view) not in cache:
     p=self.p[q];axis=2 if view==1 else 0;u=(p[axis]-lo[axis])/max(hi[axis]-lo[axis],1e-7);u=1-u if view==2 else u;v=(hi[1]-p[1])/max(hi[1]-lo[1],1e-7)
     cache[q,view]=self.vert(p,self.n[q],(self.j[q],self.w[q]),self.mats[q],self.a.uv(key,u,v))
    new.append(cache[q,view])
   self.f[ii]=tuple(new);self.a.counts[key]=self.a.counts.get(key,0)+1
 def isolate_uv(self):
  # A single triangle must never interpolate between distant packed atlas charts.
  rect=list(self.a.patches.items());cache={};count=0
  def key(q):
   u,v=np.array(self.uv[q])*2048
   return next((k for k,(x,y,w,h) in rect if x<=u<x+w and y<=v<y+h),None)
  for i,tri in enumerate(self.f):
   ks=[key(q) for q in tri];assert all(ks),(i,ks)
   if len(set(ks))==1:continue
   count+=1;target=max(set(ks),key=lambda x:(ks.count(x),x in ('trim','gold'),x));tx,ty,tw,th=self.a.patches[target];new=[]
   for q,k in zip(tri,ks):
    if k==target:new.append(q);continue
    if (q,target) not in cache:
     x,y,w,h=self.a.patches[k];u,v=np.array(self.uv[q])*2048;uv=self.a.uv(target,(u-x)/w,(v-y)/h);cache[q,target]=self.vert(self.p[q],self.n[q],(self.j[q],self.w[q]),self.mats[q],uv)
    new.append(cache[q,target])
   self.f[i]=tuple(new)
  self.uv_isolated_triangles=count
 def final_arrays(self):
  self.isolate_uv()
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);f=np.array(self.f,np.uint32);t=np.array(self.tags)
  tri=p[f];gn=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);good=np.linalg.norm(gn,axis=1)>1e-10;bad=(gn*n[f].mean(1)).sum(1)<0;f[bad]=f[bad][:,[0,2,1]]
  f=f[good];t=t[good];uv=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32)
  # Same weld scale as official checker, remove only collapsed near-zero faces.
  _,rem=np.unique((p/max(np.ptp(p,axis=0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=rem.ravel()[f];keep=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2]);f=f[keep];t=t[keep];used=np.unique(f.ravel());mapping=np.zeros(len(p),np.uint32);mapping[used]=np.arange(len(used))
  return p[used],n[used],uv[used],J[used],W[used],mapping[f],t,int((~good).sum()+(~keep).sum())
def ring_shell(m,rings,bone,mat='cloth',segments=28,thick=.009,jag=0,fold=0):
 outer=[];inner=[]
 for k,(y,rx,rz,zc) in enumerate(rings):
  row=[];inrow=[]
  for i in range(segments):
   ang=TAU*i/segments;x=math.sin(ang);z=math.cos(ang);f=k/(len(rings)-1);dy=jag*f**3*(math.sin(i*2.41)+.4*math.sin(i*1.17));rad=1+fold*f*math.cos(ang*7)
   p=np.array([rx*x*rad,y+dy,zc+rz*z*rad]);n=unit((x,.12,z));b=bone(ang,f,p) if callable(bone) else bone
   row.append(m.vert(p,n,b,mat));inrow.append(m.vert(p-n*thick,-n,b,mat))
  outer.append(row);inner.append(inrow)
 for k in range(len(rings)-1):
  for i in range(segments):
   j=(i+1)%segments;m.quad(outer[k][i],outer[k][j],outer[k+1][j],outer[k+1][i]);m.quad(inner[k][j],inner[k][i],inner[k+1][i],inner[k+1][j])
 for k in (0,-1):
  for i in range(segments):
   j=(i+1)%segments;m.quad(outer[k][i],inner[k][i],inner[k][j],outer[k][j])
 return outer,inner
def strap(m,points,width,b,mat='trim',n=(0,0,1),thick=.004):
 # closed rounded ribbon; triangle strips stay continuous
 P=np.array(points);N=np.array(n);o=[];inn=[]
 for k,p in enumerate(P):
  axis=unit(P[min(k+1,len(P)-1)]-P[max(k-1,0)]);w=unit(np.cross(N,axis))*width/2;nn=unit(N)
  o.append([m.vert(p-w,nn,b,mat),m.vert(p+w,nn,b,mat)]);inn.append([m.vert(p-w-nn*thick,-nn,b,mat),m.vert(p+w-nn*thick,-nn,b,mat)])
 for k in range(len(P)-1):
  m.quad(*o[k],*o[k+1][::-1]);m.quad(*inn[k][::-1],*inn[k+1])
  for s in (0,1):m.quad(o[k][s],inn[k][s],inn[k+1][s],o[k+1][s])
 for k in (0,-1):m.quad(o[k][0],o[k][1],inn[k][1],inn[k][0])
def torus(m,c,a,b,ra,rb,r,bone,mat='gold',segments=12,cross=6):
 c=np.array(c);a=unit(a);b=unit(b-a*(a@b));nn=unit(np.cross(a,b));rings=[]
 for i in range(segments):
  q=TAU*i/segments;rad=unit(a*math.cos(q)+b*math.sin(q));p=c+a*ra*math.cos(q)+b*rb*math.sin(q);row=[]
  for k in range(cross):
   t=TAU*k/cross;v=math.cos(t)*rad+math.sin(t)*nn;row.append(m.vert(p+v*r,v,bone,mat))
  rings.append(row)
 for i in range(segments):
  for k in range(cross):m.quad(rings[i][k],rings[(i+1)%segments][k],rings[(i+1)%segments][(k+1)%cross],rings[i][(k+1)%cross])
def chain(m,points,bone,links=7,r=.007):
 P=np.array(points);leng=np.cumsum(np.r_[0,np.linalg.norm(np.diff(P,axis=0),axis=1)]);T=np.linspace(0,leng[-1],links);coords=np.array([np.interp(T,leng,P[:,k]) for k in range(3)]).T
 for i,c in enumerate(coords):
  axis=unit(coords[min(i+1,links-1)]-coords[max(0,i-1)]);a=unit(np.cross(axis,(0,0,1)));a=a if i%2==0 else unit(np.cross(axis,a));torus(m,c,axis,a,leng[-1]/max(links-1,1)*.58,r*1.15,r*.44,bone,'gold',7,3)
def skull(m,B,atlas):
 # Canonical shared skull face projection, same shape basis as accepted skeleton source
 # with curved recessed sockets; no pirate hat, no separate glowing spheres.
 m.mark('skull');im=atlas.face;rows=np.linspace(0,254,29)
 # Actual forehead-to-jaw width profile from source crop. Hair is modeled separately.
 widths=np.array([[-.064,.064],[-.102,.102],[-.116,.116],[-.124,.124],[-.116,.116],[-.100,.100],[-.095,.095],[-.078,.078],[-.060,.060]]) 
 widths=np.array([np.interp(np.linspace(0,1,29),np.linspace(0,1,len(widths)),widths[:,i])for i in (0,1)]).T
 front=[];rear=[];N=23;Q=12
 for k,py in enumerate(rows):
  v=py/254;y=1.932-v*.320;L,U=widths[k];xc=(L+U)*.5;w=(U-L)*.5;z0=np.interp(v,[0,.10,.27,.38,.51,.61,.72,.85,1],[.083,.132,.174,.220,.213,.230,.209,.213,.155]);edge=.055-np.interp(v,[0,.5,1],[0,.008,.005]);back=np.interp(v,[0,.22,.50,.75,1],[.068,-.098,-.094,-.050,.069])
  def fz(x):
   z=z0-(z0-edge)*abs((x-xc)/w)**2.15
   for sx in (-.068,.068):
    z-=.049*math.exp(-(((x-sx)/.035)**2+((v-.49)/.095)**2));z+=.022*math.exp(-(((x-sx*1.3)/.035)**2+((v-.61)/.040)**2))
   z-=.022*math.exp(-((x/.022)**2+((v-.60)/.070)**2));z-=.021*math.exp(-((x/.07)**8+((v-.795)/.022)**2));return z
  rr=[]
  for q in range(N):
   x=L+(U-L)*q/(N-1);z=fz(x);dx=.001;dz=(fz(min(U,x+dx))-fz(max(L,x-dx)))/max(1e-7,min(U,x+dx)-max(L,x-dx))
   rr.append(m.vert((x,y,z),(-dz,.05,1),B['head'],'bone',atlas.uv('face_front',(x/.248+.5),v)))
  front.append(rr);rr=[]
  for q in range(Q):
   t=math.pi*q/(Q-1);x=xc+w*math.cos(t);z=edge+(back-edge)*math.sin(t)
   if q in (0,Q-1):z=fz(x)
   rr.append(m.vert((x,y,z),(math.cos(t),.06,-math.sin(t)),B['head'],'bone',atlas.uv('face_rear',.5-x/.326,v)))
  rear.append(rr)
 for k in range(len(rows)-1):
  for q in range(N-1):m.quad(front[k][q],front[k][q+1],front[k+1][q+1],front[k+1][q])
  for q in range(Q-1):m.quad(rear[k][q],rear[k][q+1],rear[k+1][q+1],rear[k+1][q])
 for k,v in ((0,1),(-1,-1)):
  ring=front[k]+rear[k][1:-1];c=m.vert(np.mean([m.p[x] for x in ring],0)+np.array([0,.004*v,0]),(0,v,0),B['head'],'bone')
  for q in range(len(ring)):m.tri(c,ring[q],ring[(q+1)%len(ring)])
def hair_crown(m,B,atlas):
 m.mark('hair')
 # Continuous swept-section locks with longitudinal texture and tapered curled ends.
 def lock(points,widths,depths,weights):
  points=np.array(points);rings=[];N=10
  for k,c in enumerate(points):
   t=unit(points[min(k+1,len(points)-1)]-points[max(0,k-1)]);a=unit(np.cross(t,(0,0,1)));d=unit(np.cross(a,t));row=[]
   for i in range(N):
    z=TAU*i/N;n=unit(a*math.cos(z)+d*math.sin(z));v=c+a*widths[k]*math.cos(z)+d*depths[k]*math.sin(z)
    row.append(m.vert(v,n,weights[k],'hair',atlas.uv('hair',i/N,k/(len(points)-1))))
   rings.append(row)
  for k in range(len(rings)-1):
   for i in range(N):j=(i+1)%N;m.quad(rings[k][i],rings[k][j],rings[k+1][j],rings[k+1][i])
  for k in (0,-1):
   c=m.vert(points[k],unit(points[k]-points[1 if k==0 else -2]),weights[k],'hair')
   for i in range(N):m.tri(c,rings[k][i],rings[k][(i+1)%N])
 head=B['head'];neck=B['neck_01'];sp=B['spine_03'];headwt=lambda t:blend((head,max(.25,1-t*.95)),(neck,.25*t),(sp,.50*t))
 # Solid scalp volume; white locks overlap it with separate curl silhouettes, not a cuboid.
 m.ellipsoid((0,1.858,-.018),(.141,.128,.115),head,'hair',24,12)
 for s in (-1,1):
  for i in range(4):
   x=.067+i*.021;z=.090-i*.051;yend=1.445-i*.022
   points=[(s*x,1.949,.027),(s*(x+.045),1.872,z),(s*(x+.072),1.772,z+.004),(s*(x+.052),1.664,z+.023),(s*(x+.096),1.569,z+.015),(s*(x+.080),yend+.04,z+.019),(s*(x+.112),yend,z+.035)]
   lock(points,[.033,.040,.045,.042,.035,.020,.002],[.023,.028,.031,.030,.024,.015,.002],[headwt(t)for t in np.linspace(0,1,7)])
 for i in range(9):
  q=(i-4)/4;x=q*.105;z=-.082-.04*(1-abs(q));length=.60-.14*abs(q);wave=.025*math.sin(i*2.1)
  pts=[(x*.63,1.96,z*.77),(x,1.87,z-.019),(x+wave,1.76,z-.047),(x-wave*.8,1.66,z-.061),(x+wave*1.4,1.55,z-.072),(x-wave,1.96-length+.052,z-.086),(x+wave*.7,1.96-length,z-.051)]
  lock(pts,[.032,.040,.043,.041,.037,.026,.002],[.024,.027,.029,.030,.025,.017,.002],[headwt(t)for t in np.linspace(0,1,7)])
 m.mark('crown')
 ring_shell(m,[(1.925,.147,.125,.007),(1.949,.147,.125,.007),(1.966,.137,.116,.007)],head,'metal2',24,.012)
 for y,rx,rz in [(1.926,.148,.126),(1.961,.141,.119)]:
  m.tube([(rx*math.sin(t),y,.007+rz*math.cos(t))for t in np.linspace(0,TAU,25)],[.005]*25,head,'trim',5)
 # Five distinct angular cyan crystals as body/face sheets, no VFX geometry.
 for t,h in [(-1.38,.115),(-.71,.170),(0,.236),(.71,.170),(1.38,.115)]:
  c=np.array([.143*math.sin(t),1.965,.007+.119*math.cos(t)]);d=unit((.23*math.sin(t),1,.065*math.cos(t)));a=unit(np.cross(d,(0,0,1)));b=unit(np.cross(a,d));base=c;mid=c+d*h*.48;top=c+d*h;rad=.027 if abs(t)<.8 else .021
  rr=[m.vert(mid+(a*math.cos(q)+b*math.sin(q))*rad,a*math.cos(q)+b*math.sin(q),head,'crystal',atlas.uv('crystal',i/4,.48))for i,q in enumerate(np.arange(4)*TAU/4)]
  lo=m.vert(base,-d,head,'crystal',atlas.uv('crystal',.5,1));hi=m.vert(top,d,head,'crystal',atlas.uv('crystal',.5,0))
  for i in range(4):m.tri(lo,rr[i],rr[(i+1)%4]);m.tri(hi,rr[(i+1)%4],rr[i])
  m.sculpt_plate([(c[0]-.019,1.951,c[2]+.008),(c[0],1.985,c[2]+.009),(c[0]+.019,1.951,c[2]+.008),(c[0],1.923,c[2]+.01)],head,'gold','trim',.009,(0,.06,1),.008,.11)
def torso(m,B,pos):
 m.mark('ribs')
 m.tube([(0,.938,0),(0,1.013,.005),(0,1.10,.005)],[.075,.059,.042],[B['pelvis'],B['pelvis'],B['spine_01']],'bone',12)
 def spineweight(y):
  return blend((B['pelvis'],max(.001,1-(y-.95)/.25)),(B['spine_01'],max(.001,1-abs(y-1.10)/.16)),(B['spine_02'],max(.001,1-abs(y-1.27)/.19)),(B['spine_03'],max(.001,(y-1.22)/.23)))
 # Source chest is a naked rib basket; leave front rib openings void rather than cloth sheet.
 for i in range(7):
  y=1.07+i*.064;m.ellipsoid((0,y,.005),(.039,.027,.035),spineweight(y),'bone',8,4)
 for i in range(6):
  y=1.48-i*.058;rx=[.126,.150,.164,.157,.139,.106][i];rz=.108*(1-i*.045)
  for s in (-1,1):
   t=np.linspace(0,math.pi*.88,8);pts=[(s*rx*math.sin(a),y-.033*math.sin(a)-.016*a,.006+rz*math.cos(a))for a in t]
   m.tube(pts,[.0165-.0007*i]*len(pts),spineweight(y),'bone',7,.83)
 m.tube([(0,1.45,.115),(0,1.34,.128),(0,1.23,.099)],[.023,.020,.011],B['spine_03'],'bone',9)
 m.tube([(0,1.48,.018),(0,1.55,.025),(0,1.62,.042),(0,1.68,.055)],[.051,.046,.048,.060],[B['spine_03'],B['neck_01'],B['neck_01'],B['head']],'bone',10)
 for y in [1.55,1.59,1.63,1.669]:m.ellipsoid((0,y,.04),(.052,.025,.042),B['neck_01'],'bone',8,4)
 # Outer mantle edge anchored around back shoulders, open rib front.
 m.mark('mantle')
 for s in (-1,1):
  m.sculpt_plate([(s*.092,1.536,.085),(s*.18,1.50,.145),(s*.24,1.31,.107),(s*.198,1.225,.08),(s*.155,1.30,.059),(s*.122,1.43,.081)],B['spine_03'],'teal','cloth',.012,(s*.35,.05,1),.020,.04)
 m.sculpt_plate([(-.175,1.53,-.10),(.175,1.53,-.10),(.173,1.20,-.13),(.127,1.04,-.151),(0,1.07,-.160),(-.127,1.04,-.151),(-.173,1.2,-.13)],B['spine_03'],'cloth','teal',.012,(0,0,-1),.028,.06)
 # Belt at role-specific high robe waist, buckle follows pelvis/spine blend.
 m.mark('belt');belt=blend((B['pelvis'],.52),(B['spine_01'],.48))
 ring_shell(m,[(1.153,.162,.126,.007),(1.178,.174,.143,.007),(1.231,.174,.143,.007),(1.246,.161,.126,.007)],belt,'leather',24,.019,0,0)
 for y in [1.166,1.238]:m.tube([(0.172*math.sin(t),y,.147*math.cos(t)+.007)for t in np.linspace(0,TAU,21)],[.004]*21,belt,'trim',6)
 m.sculpt_plate([(-.057,1.2,.157),(0,1.258,.160),(.057,1.20,.157),(0,1.141,.16)],belt,'gold','trim',.025,(0,0,1),.019,.14)
 m.sculpt_plate([(-.022,1.2,.183),(0,1.23,.185),(.022,1.20,.183),(0,1.17,.185)],belt,'teal','gold',.009,(0,0,1),.011,.13)
 # Chest clasps and visible draped chain, no floating side plates.
 m.mark('ornaments')
 for s in [-1,1]:
  c=(s*.13,1.46,.161);m.ellipsoid(c,(.027,.028,.014),B['spine_03'],'gold',8,4);torus(m,(s*.13,1.46,.176),(1,0,0),(0,1,0),.022,.022,.004,B['spine_03'],'trim',8,4)
 chain(m,[(-.13,1.436,.177),(-.094,1.38,.193),(0,1.352,.199),(.094,1.38,.193),(.13,1.436,.177)],B['spine_03'],6,.009)
 for s in [-1,1]:
  for depth in (0,):
   z=.151+depth*.022;chain(m,[(s*.05,1.16,z),(s*.11,1.08-depth*.048,z+.016),(s*.20,.99-depth*.055,z+.014),(s*.234,1.08-depth*.066,z-.025)],belt,5,.008)
def sleeves_boots(m,B,pos):
 for side,s in [('r',-1),('l',1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];C=B['clavicle_'+side];D=unit(E-A);F=unit(H-E)
  m.mark('sleeves');k=len(m.f)
  m.tube([A-D*.027,A+(.12)*(E-A),A+.50*(E-A),A+.85*(E-A),E+F*.038],[.040,.042,.032,.031,.033],[blend((C,.45),(U,.55)),U,U,U,blend((U,.45),(L,.55))],'bone',12,1.04)
  m.tube([E-D*.035,E,E+.35*(H-E),E+.72*(H-E),H-F*.037],[.034,.036,.031,.028,.027],[blend((U,.5),(L,.5)),L,L,L,L],'bone',12,1.0)
  m.mark('shoulders');k=len(m.f)
  # Three curved overlapping shoulder shells, thick outer side and gold edge.
  for j in range(2):
   c=A+D*(.015+j*.069);x,y,z=c;h=.085-j*.014;ext=.105-j*.009
   for fz in [-1,1]:
    m.sculpt_plate([(x-s*.059,y+h,z+fz*.043),(x+s*.031,y+h+.021,z+fz*.061),(x+s*ext,y-.005,z+fz*.087),(x+s*(ext+.027),y-.045,z+fz*.061),(x+s*.032,y-.066,z+fz*.103),(x-s*.048,y-.038,z+fz*.097)],U,'metal','trim',.013,(s*.22,.18,fz),.012,.10)
   m.sculpt_plate([(x+s*ext,y+.028,z-.067),(x+s*ext,y+.028,z+.067),(x+s*(ext+.037),y-.058,z+.072),(x+s*(ext+.037),y-.058,z-.072)],U,'metal2','trim',.013,(s,.18,0),.011,.10)
  m.project(k,'metal')
  m.mark('cape_sleeve')
  for front in (-1,1):
   for k0 in range(3):
    xx=s*(.19+.044*k0);zz=front*(.085+.018*k0);yy=1.43-.05*k0
    m.sculpt_plate([(xx-s*.047,yy,zz),(xx+s*.10,yy-.09,zz),(xx+s*.14,1.05-k0*.07,zz-.02*front),(xx+s*.13,.79-k0*.06,zz-.035*front),(xx+s*.075,.88-k0*.05,zz),(xx+s*.044,.72-k0*.04,zz+.018*front),(xx+s*.008,1.08,zz)],blend((U,.75),(C,.25)),'cloth' if k0==0 else 'teal','cloth',.010,(s*.20,.02,front),.019,.07)
  m.mark('wrist_bridge')
  m.tube([H-F*.039,H,H+F*.037,H+F*.070],[.028,.031,.032,.031],[L,blend((L,.45),(B['hand_'+side],.55)),B['hand_'+side],B['hand_'+side]],'bone',10)
  m.mark('bracers');k=len(m.f)
  m.tube([E+F*.078*0.65,E+.38*(H-E),E+.74*(H-E),H-F*.027],[.068,.062,.053,.062],L,'metal',14,1.04)
  for t in (.24,.89):
   c=E+t*(H-E);m.tube([c-F*.008,c+F*.008],[.071 if t<.4 else .062]*2,L,'trim',14,1.0)
  m.project(k,'metal')
  T=pos['thigh_'+side];K=pos['calf_'+side];Ft=pos['foot_'+side]
  m.mark('legs')
  m.tube([T,T+.45*(K-T),K,K+.38*(Ft-K)],[.082,.079,.066,.062],[B['thigh_'+side],B['thigh_'+side],B['calf_'+side],B['calf_'+side]],'cloth',14)
  m.mark('boots');x,y,z=Ft
  m.tube([K+.52*(Ft-K),K+.74*(Ft-K),Ft+np.array([0,.035,0]),Ft],[.067,.073,.077,.072],B['calf_'+side],'boot',14)
  m.loft([(.007,x,z+.072,.074,.131),(.022,x,z+.072,.082,.138),(.047,x,z+.072,.083,.139),(.081,x,z+.06,.078,.127),(.12,x,z+.04,.064,.092),(.156,x,z+.014,.059,.069)],B['foot_'+side],'boot',18)
  for y0,rx,rz in [(.014,.083,.137),(.035,.084,.138)]:
   m.loft([(y0-.004,x,z+.072,rx,rz),(y0+.004,x,z+.072,rx,rz)],B['foot_'+side],'trim',18,False)
  m.sculpt_plate([(x-.063,.065,z+.17),(x,.091,z+.194),(x+.063,.065,z+.17),(x+.053,.118,z+.08),(x-.053,.118,z+.08)],B['foot_'+side],'boot','trim',.008,(0,.6,1),.012,.12)
def robe(m,B):
 m.mark('robe');k=len(m.f)
 def skirtweight(a,t,p):
  # Opposite thigh blended at front/rear. Outer cloth and inner thickness share weights.
  x=math.sin(a);l=.5+.5*np.tanh(x*2.5);pel=max(.20,1-t*1.12);cal=.37*np.clip((t-.55)/.45,0,1);th=1-pel-cal
  return blend((B['pelvis'],pel),(B['thigh_l'],l*th),(B['thigh_r'],(1-l)*th),(B['calf_l' if l>.5 else 'calf_r'],cal))
 # Full connected lower robe, dark outer shell then torn teal middle and dark top wrap.
 o,i=ring_shell(m,[(1.194,.161,.128,.008),(1.0,.191,.146,.010),(.76,.223,.162,.012),(.58,.258,.179,.013),(.39,.287,.188,.014),(.31,.286,.181,.012)],skirtweight,'cloth',32,.013,.026,.06)
 m.project(k,'robe')
 # Actual outer teal and dark panels are attached across same waist and over robe, not paper cut-outs.
 m.mark('tabard');k=len(m.f)
 for sign in [1,-1]:
  z=.152*sign
  # long front/back gold-edged tabard oriented with connected robe.
  pp=[(-.061,1.185,z),(.061,1.185,z),(.070,.76,sign*.184),(.082,.35,sign*.218),(0,.155,sign*.229),(-.082,.35,sign*.218),(-.070,.76,sign*.184)]
  # use segmented real cloth layers, no flat giant one-bone plate.
  rows=[];ins=[]
  for y,w,zz in [(1.185,.061,.156),(.98,.063,.165),(.73,.069,.183),(.45,.075,.203),(.38,.065,.223),(.19,.006,.231)]:
   row=[];inrow=[];t=(1.185-y)/1.02
   for q in range(7):
    x=(-1+q/3)*w;n=(0,.06,sign);p=(x,y,zz*sign+(1-(x/w if w else 0)**2)*.008*sign);b=skirtweight(math.atan2(x,max(.001,zz))*sign if sign==1 else math.pi-math.atan2(x,max(.001,zz)),t,p);mat='trim' if q in (0,6) else 'teal'
    row.append(m.vert(p,n,b,mat));inrow.append(m.vert(np.array(p)-np.array([0,0,.009*sign]),(0,0,-sign),b,'cloth'))
   rows.append(row);ins.append(inrow)
  for i2 in range(len(rows)-1):
   for j in range(6):m.quad(rows[i2][j],rows[i2][j+1],rows[i2+1][j+1],rows[i2+1][j]);m.quad(ins[i2][j+1],ins[i2][j],ins[i2+1][j],ins[i2+1][j+1])
   for j in [0,6]:m.quad(rows[i2][j],ins[i2][j],ins[i2+1][j],rows[i2+1][j])
  for i2 in [0,-1]:
   for j in range(6):m.quad(rows[i2][j],ins[i2][j],ins[i2][j+1],rows[i2][j+1])
  # large source torn lateral cloth ends under chain, arcuate volume not free patch.
  for s in [-1,1]:
   pts=[(s*.070,1.19,sign*.146),(s*.166,1.174,sign*.119),(s*.231,.94,sign*.14),(s*.268,.66,sign*.164),(s*.274,.51,sign*.165),(s*.232,.57,sign*.195),(s*.204,.47,sign*.207),(s*.164,.64,sign*.211),(s*.126,.61,sign*.21),(s*.099,.79,sign*.19)]
   # separate points with blended side thigh from source mantle.
   b=blend((B['pelvis'],.40),(B['thigh_l' if s>0 else 'thigh_r'],.60))
   m.sculpt_plate(pts,b,'teal','teal',.012,(s*.35,.02,sign),.022,.06)
 m.project(k,'teal')
 # Gold lower rim follows exact connected outer skirt geometry, with same weights.
 m.mark('hem')
 edge=o[-1]+[o[-1][0]]
 m.tube([m.p[q]+np.array([0,.003,0]) for q in edge],[.0045]*len(edge),[(m.j[q],m.w[q]) for q in edge],'trim',5)
def hands(m,j,b,B,pos,atlas):
 m.mark('hands')
 prim=j['meshes'][0]['primitives'][0];at=prim['attributes'];p=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);uv=access(j,b,at['TEXCOORD_0']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,prim['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)]
 handbones={B['hand_l'],B['hand_r']}|{i for nm,i in B.items() if nm.split('_')[0] in ['index','middle','ring','pinky','thumb']};sel=np.isin(dom,list(handbones));fh=f[(sel[f].sum(1)>=2)&(p[f][:,:,2].mean(1)>.194)];cache={}
 for tri in fh:
  rr=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(p[i],n[i],(J[i],W[i]),'bone',atlas.uv('pirate',*uv[i]))
   rr.append(cache[i])
  m.tri(*rr)
 return len(fh)
def make():
 atlas=Atlas();m=Tagged(atlas);base,raw=read_glb(source('skeleton_pirate.glb'));human,hraw=read_glb(source('human_m.glb'))
 B={base['nodes'][i]['name']:k for k,i in enumerate(base['skins'][0]['joints'])};gp=global_pos(base);pos={base['nodes'][i]['name']:gp[i] for i in base['skins'][0]['joints']}
 skull(m,B,atlas);hair_crown(m,B,atlas);torso(m,B,pos);sleeves_boots(m,B,pos);robe(m,B);lh=hands(m,base,raw,B,pos,atlas)
 p,n,uv,J,W,f,tags,deg=m.final_arrays();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True);assert len(f)<=16000
 # Build compact file with exact skeleton nodes/skin inverse binds, no unused pirate mesh/images.
 j={k:copy.deepcopy(base[k]) for k in ('asset','scene','scenes','nodes','skins') if k in base};j['nodes']=j['nodes'][:71];j['nodes'][70]['name']='lich_mesh';j['nodes'][70]['mesh']=0;j['nodes'][0]['children']=[1,70];j.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(j,b'');ib=access(base,raw,base['skins'][0]['inverseBindMatrices']);w.j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'lich_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(atlas.bytes()),'mimeType':'image/png','name':'lich_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'lich_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.83,'metallicFactor':.06}}]
 mapping={'idle':'idle','walk':'walk','run':'run','attack':'taunt','hit':'hit','death':'die_back'}
 Tnames={x['name']:i for i,x in enumerate(base['nodes'][:70])};Hnames={x['name']:i for i,x in enumerate(human['nodes'])};assert [base['nodes'][i]['name'] for i in base['skins'][0]['joints']]==[human['nodes'][i]['name'] for i in human['skins'][0]['joints']]
 parents={c:i for i,x in enumerate(base['nodes'][:70]) for c in x.get('children',[]) if c<70};IB=ib.reshape(-1,4,4).transpose(0,2,1);ratio=base['nodes'][Tnames['pelvis']]['translation'][1]/human['nodes'][Hnames['pelvis']]['translation'][1];reports={}
 foot=np.unique(f[tags=='boots']);sole=foot[p[foot,1]<.035];handids=np.unique(f[tags=='hands']);robeids=np.unique(f[np.isin(tags,['robe','tabard','hem','cape_sleeve'])]);homo=np.c_[p,np.ones(len(p))]
 def evalpose(data,t):
  tr={}
  for nam,pa,tt,v in data:
   if pa=='rotation':tr[nam,pa]=(Rotation.from_quat(v[0]) if len(tt)==1 else Slerp(tt,Rotation.from_quat(v))(np.clip(t,tt[0],tt[-1]))).as_matrix()
   else:tr[nam,pa]=np.array([np.interp(t,tt,v[:,q]) for q in range(3)])
  g={}
  for k,x in enumerate(base['nodes'][:70]):
   a=np.eye(4);nam=x.get('name');a[:3,:3]=tr.get((nam,'rotation'),np.eye(3));a[:3,3]=tr.get((nam,'translation'),x.get('translation',[0,0,0]));g[k]=g[parents[k]]@a if k in parents else a
  M=np.stack([g[i] for i in base['skins'][0]['joints']])@IB
  P=np.einsum('nk,nkij,nj->ni',W,M[J],homo)[:,:3]
  return P,g
 for name,want in mapping.items():
  a=next(x for x in human['animations'] if x['name']==want);data=[];count=0
  for c in a['channels']:
   z=a['samplers'][c['sampler']];t=access(human,hraw,z['input']).ravel();v=access(human,hraw,z['output']);nam=human['nodes'][c['target']['node']]['name'];pa=c['target']['path'];assert nam in Tnames
   if pa=='translation':
    assert nam=='pelvis';v=(np.array(base['nodes'][Tnames[nam]]['translation'])+(v-np.array(human['nodes'][Hnames[nam]]['translation']))*ratio).astype(np.float32)
   else:count+=len(t)
   data.append([nam,pa,t,v])
  pel=next(x for x in data if x[0]=='pelvis' and x[1]=='translation');ts=pel[2];pre=[]
  for t in ts:
   P,g=evalpose(data,float(t));pre.append(P[sole,1].min())
  pre=np.array(pre)
  # pelvis correction only, retain all source quaternion keys. Death settles to actual
  # body floor without claiming impossible feet planted during falling.
  if name in ['idle','walk','attack','hit']:delta=.004-pre
  elif name=='run':delta=np.maximum(0,.004-pre)
  else:
   delta=np.array([max(0.,.004-evalpose(data,float(t))[0][:,1].min()) for t in ts])
  pel[3][:,1]+=delta.astype(np.float32)
  channels=[];samplers=[]
  for nam,pa,t,v in data:
   ii=w.arr(t,'SCALAR',limits=True);oo=w.arr(v,'VEC4' if pa=='rotation' else 'VEC3');samplers.append({'input':ii,'output':oo,'interpolation':'LINEAR'});channels.append({'sampler':len(samplers)-1,'target':{'node':Tnames[nam],'path':pa}})
  w.j['animations'].append({'name':name,'samplers':samplers,'channels':channels})
  from scipy.spatial import cKDTree
  rows=[]
  # Contact observations even when geometry passes structural checks; selected lantern tips
  # may approach cloth on exact source walking. Do not present as full collision proof.
  # Stable sole heel/forefoot vertices on each foot, 120Hz in-place contact. +Z is forward.
  tsamp=np.linspace(0,float(ts[-1]),max(2,int(float(ts[-1])*120)+1));feet={};positions={}
  for s in (-1,1):
   ix=sole[p[sole,0]*s>0];z=p[ix,2];heel=ix[np.argmin(z)];toe=ix[np.argmax(z)];feet[str(s)]=(ix,heel,toe);positions[str(s)]=[]
  for t in tsamp:
   P,g=evalpose(data,float(t))
   rows.append({'time':float(t),'sole_min_mm':float(P[sole,1].min()*1000),'robe_min_mm':float(P[robeids,1].min()*1000),'body_min_mm':float(P[:,1].min()*1000)})
   if name in ['walk','run']:
    for s,(ix,heel,toe) in feet.items():positions[s].append([float(P[ix,1].min()),float(P[heel,2]),float(P[toe,2])])
  profile={}
  if name in ['walk','run']:
   for s,pts in positions.items():
    x=np.array(pts);mask=x[:,0]<min(.024,x[:,0].min()+.020);vel=np.gradient(x[:,1:],tsamp,axis=0);intervals=[];cut=np.flatnonzero(np.diff(np.r_[False,mask,False])) 
    for st,en in cut.reshape(-1,2):
     vv=vel[st:en];intervals.append({'time':[float(tsamp[st]),float(tsamp[en-1])],'heel_median_backwards_mps':float(-np.median(vv[:,0])),'toe_median_backwards_mps':float(-np.median(vv[:,1])),'heel_max_backwards_mps':float(-vv[:,0].min()),'toe_max_backwards_mps':float(-vv[:,1].min()),'both_stationary_fraction':float(np.mean(np.max(np.abs(vv),axis=1)<.05))})
    profile[s]=intervals
  reports[name]={'source_clip':want,'duration':float(ts[-1]),'rotation_keys_exact':count,'pelvis_correction_minmax_mm':[float(delta.min()*1000),float(delta.max()*1000)],'samples':rows,'sole_min_mm':min(q['sole_min_mm'] for q in rows),'robe_min_mm':min(q['robe_min_mm'] for q in rows),'contact_profile':profile}
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'lich.glb');source_b=(out/'lich.glb').read_bytes();receipt={'source_git':SRC,'sha256':hashlib.sha256(source_b).hexdigest(),'git_blob':sha_git(source_b),'triangle_count':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'degenerate_removed':deg,'uv_cross_patch_triangles_isolated':m.uv_isolated_triangles,'both_hands_source_triangles':lh,'joint_count':69,'source_bone_names':list(B),'source_skin_ib_retained':True,'texture_count':1,'texture_size':[2048,2048],'material_count':1,'source_masks':atlas.stats,'projection_counts':atlas.counts,'motion':reports,'measurement_limit':'in-place +Z forward; sole contact within 20mm of measured floor, stable heel/toe velocity, exact source taunt gesture not magic cast','review_status':'REVIEW_ONLY_VISUAL_ROLE_CONTACT_CHECK'}
 (out/'lich_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items() if k not in ['motion','source_masks','source_bone_names']},indent=2),flush=True)
 print({k:{z:x for z,x in v.items() if z!='samples'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
