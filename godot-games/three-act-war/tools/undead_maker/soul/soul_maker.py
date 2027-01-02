"""Soul collector: existing card source, exact 69-joint skeleton/6 source game clips.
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
SRC={'soul.png':'1c8f13d9258fe1673f2799251952dc3a947e83f2','soul_face.png':'d650ca76b72927e4ffcea22917fa50f3fd694bef','soul_lantern.png':'25020b7a7af359c7b01f2287e890e5f5b9bd08af','soul.webp':'1323284fb1dcc043db1e79c09395f684fd6c8548','skeleton_pirate.glb':'2837b320023fc9c7a2a93c872f311fd4d0f5e010','skeleton_pirate_skin.jpg':'1710c638eada4a2d00cbd5f2f13ac77ee8b0e99c','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def source(name):
 b=(R/'input'/name).read_bytes(); assert sha_git(b)==SRC[name],name; return b
def arrimg(name):return np.array(Image.open(io.BytesIO(source(name))).convert('RGB'))
def blend(*pairs):
 ids=[x[0] for x in pairs];w=[max(0.,x[1]) for x in pairs];s=sum(w);return (tuple((ids+[0]*4)[:4]),tuple(([z/s for z in w]+[0.]*4)[:4]))
class Atlas:
 def __init__(self):
  self.art=arrimg('soul.png');self.face=arrimg('soul_face.png');self.lantern=arrimg('soul_lantern.png');self.img=Image.new('RGB',(2048,2048),(50,51,52));self.patches={};self.stats={};self.counts={}
  boxes={
   'hood':[(204,16,369,200),(677,18,852,185),(1166,17,1334,166)],
   'torso':[(221,243,354,358),(733,267,820,358),(1191,294,1309,357)],
   'metal':[(152,192,421,296),(680,182,819,308),(1106,183,1382,300)],
   'robe':[(124,415,446,911),(632,420,850,928),(1087,420,1415,912)],
   'teal':[(171,411,407,897),(635,410,838,916),(1121,410,1397,907)]}
  for i,(kind,crops) in enumerate(boxes.items()):
   # explicit independent chart for each source direction; all interpolation remains inside same semantic patch
   for k,box in enumerate(crops):
    idx=i*3+k;X=(idx%4)*248;Y=(idx//4)*248;self.add(kind+'_'+str(k),self.art,box,(X,Y,240,240),'teal' if kind in ('hood','teal') else 'dark')
  self.add('face_front',self.face,(104,195,433,659),(1010,0,508,508),'none')
  self.add('face_rear',self.face,(1101,195,1436,634),(1530,0,508,508),'none')
  self.add('pirate',arrimg('skeleton_pirate_skin.jpg'),(0,0,1024,1024),(1010,520,508,508),'none')
  for i,(name,box) in enumerate([
   ('lantern_glass',(236,458,391,724)),('lantern_roof',(197,315,431,416)),('lantern_base',(165,744,463,811)),('lantern_side',(711,449,819,731))]):
   X=(i%2)*500;Y=1010+(i//2)*500;self.add(name,self.lantern,box,(X,Y,488,488),'none')
  sw=[('bone',self.face,(245,220,295,271)),('dark',self.face,(275,468,285,483)),('eye',self.face,(184,401,214,435)),('trim',self.art,(208,207,248,243)),('leather',self.art,(239,378,252,400)),('cloth',self.art,(280,311,304,339)),('metal',self.art,(176,211,197,225)),('metal2',self.art,(179,257,197,272)),('teal',self.art,(264,29,293,49)),('gold',self.lantern,(288,148,331,221)),('glass',self.lantern,(275,549,348,617)),('boot',self.art,(186,960,209,979))]
  for i,(name,im,box) in enumerate(sw):
   X=1010+(i%6)*170;Y=1040+(i//6)*170;self.add(name,im,box,(X,Y,156,156),'gold' if name in ('trim','gold') else 'teal' if name=='teal' else 'none')
 def add(self,k,im,box,rect,mode):
  x,y,x1,y1=box;z=im[y:y1,x:x1].copy();f=z.astype(float);r,g,b=f.transpose(2,0,1);l=f.mean(2)
  valid=np.ones(l.shape,bool)
  if mode=='dark':valid=(l<108)&(np.ptp(f,axis=2)<36)&~((g>r+7)&(b>r+7))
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
 m.mark('skull');im=atlas.face;crop=im[195:659,104:434];bg=np.median(im[100:170,30:440].reshape(-1,3),axis=0);mask=np.linalg.norm(crop.astype(float)-bg,axis=2)>20;rows=np.linspace(1,462,29);widths=[]
 for py in rows:
  q=np.flatnonzero(mask[int(py)]);widths.append(((q[0]-165)*.00091 if len(q) else -.007,(q[-1]-165)*.00091 if len(q) else .007))
 widths=np.asarray(widths);widths[:,0]=np.minimum(widths[:,0],-.006);widths[:,1]=np.maximum(widths[:,1],.006)
 front=[];rear=[];N=27;Q=14
 for k,py in enumerate(rows):
  v=py/463;y=1.932-v*.320;L,U=widths[k];xc=(L+U)*.5;w=(U-L)*.5;z0=np.interp(v,[0,.10,.27,.38,.51,.61,.72,.85,1],[.083,.132,.174,.220,.213,.230,.209,.213,.155]);edge=.055-np.interp(v,[0,.5,1],[0,.008,.005]);back=np.interp(v,[0,.22,.50,.75,1],[.068,-.098,-.094,-.050,.069])
  def fz(x):
   z=z0-(z0-edge)*abs((x-xc)/w)**2.15
   for sx in (-.068,.068):
    z-=.049*math.exp(-(((x-sx)/.035)**2+((v-.49)/.095)**2));z+=.022*math.exp(-(((x-sx*1.3)/.035)**2+((v-.61)/.040)**2))
   z-=.022*math.exp(-((x/.022)**2+((v-.60)/.070)**2));z-=.021*math.exp(-((x/.07)**8+((v-.795)/.022)**2));return z
  rr=[]
  for q in range(N):
   x=L+(U-L)*q/(N-1);z=fz(x);dx=.001;dz=(fz(min(U,x+dx))-fz(max(L,x-dx)))/max(1e-7,min(U,x+dx)-max(L,x-dx))
   rr.append(m.vert((x,y,z),(-dz,.05,1),B['head'],'bone',atlas.uv('face_front',(x/.00091+165)/330,v)))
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
def hood(m,B):
 m.mark('hood');k=len(m.f);rows=[];inners=[];fronts=[[],[]]
 # Actual hood: deep open face arch, closed back, thick inside, source gold rim along opening.
 shape=[(1.568,.178,.146,.040,1.12),(1.646,.188,.179,.026,.93),(1.738,.174,.189,.027,.83),(1.832,.153,.190,.029,.65),(1.922,.120,.163,.035,.40),(1.988,.080,.113,.035,.18),(2.033,.050,.065,.027,.08),(2.055,.016,.025,.022,.06)]
 N=24
 for y,rx,rz,zc,opening in shape:
  a=[];b=[]
  for i in range(N+1):
   t=opening+(TAU-2*opening)*i/N;v=np.array([rx*math.sin(t),y,zc+rz*math.cos(t)]);nn=unit((math.sin(t),.12+max(0,y-1.90)*4,math.cos(t)))
   a.append(m.vert(v,nn,B['head'],'teal'));b.append(m.vert(v-nn*.022,-nn,B['head'],'dark'))
   if i in (0,N):fronts[int(i==N)].append(v)
  rows.append(a);inners.append(b)
 for q in range(len(rows)-1):
  for i in range(N):
   m.quad(rows[q][i],rows[q][i+1],rows[q+1][i+1],rows[q+1][i]);m.quad(inners[q][i+1],inners[q][i],inners[q+1][i],inners[q+1][i+1])
  for i in (0,N):m.quad(rows[q][i],inners[q][i],inners[q+1][i],rows[q+1][i])
 for q in (0,-1):
  for i in range(N):m.quad(rows[q][i],inners[q][i],inners[q][i+1],rows[q][i+1])
 m.project(k,'hood')
 for q in fronts:
  strap(m,np.array(q)+[0,0,.007],.016,B['head'],'trim',(0,.1,1),.009)
 # Back edge gold band loops around lowered hood lip, not a front plate.
 path=[(shape[0][1]*math.sin(t),shape[0][0]+.014,shape[0][3]+shape[0][2]*math.cos(t)) for t in np.linspace(shape[0][-1],TAU-shape[0][-1],21)]
 m.tube(path,[.007]*len(path),B['head'],'trim',6)
def torso(m,B,pos):
 m.mark('torso');k=len(m.f)
 def bodyweight(a,t,p):
  y=p[1];return blend((B['pelvis'],max(0,1-(y-.96)/.23)),(B['spine_01'],max(0,1-abs(y-1.11)/.15)),(B['spine_02'],max(0,1-abs(y-1.27)/.15)),(B['spine_03'],max(.01,(y-1.30)/.24)))
 ring_shell(m,[(.965,.135,.107,.002),(1.10,.145,.115,.008),(1.22,.151,.122,.008),(1.38,.182,.135,.015),(1.49,.192,.132,.016),(1.535,.151,.112,.022)],bodyweight,'cloth',24,.010,0,.02)
 m.project(k,'torso')
 # Neck and three scarf folds connect skull and chest, source rear teal mantle.
 m.mark('scarf');k=len(m.f)
 m.tube([(0,1.48,.018),(0,1.54,.026),(0,1.60,.039),(0,1.67,.055)],[.066,.061,.065,.071],[B['spine_03'],B['neck_01'],B['neck_01'],B['head']],'bone',12)
 for k0 in range(3):
  y=1.50+k0*.041;ring_shell(m,[(y-.025,.169-k0*.016,.127-k0*.006,.016),(y+.008,.189-k0*.019,.148-k0*.018,.022),(y+.047,.155-k0*.017,.119-k0*.007,.027)],lambda a,t,p:blend((B['spine_03'],.60),(B['neck_01'],.40)),'teal',22,.010,0,.03)
 m.sculpt_plate([(-.164,1.54,.145),(0,1.452,.176),(.164,1.54,.145),(.125,1.47,.166),(0,1.385,.19),(-.125,1.47,.166)],B['spine_03'],'teal','teal',.014,(0,0,1),.018,.08)
 m.sculpt_plate([(-.18,1.54,-.105),(.18,1.54,-.105),(.145,1.36,-.136),(.09,1.24,-.152),(0,1.19,-.163),(-.08,1.28,-.145),(-.145,1.39,-.138)],B['spine_03'],'teal','teal',.015,(0,0,-1),.025,.08)
 for s in [-1,1]:
  m.sculpt_plate([(s*.12,1.51,.145),(s*.19,1.48,.124),(s*.205,1.35,.138),(s*.178,1.28,.16),(s*.145,1.33,.155),(s*.117,1.41,.155)],B['spine_03'],'teal','teal',.01,(0,0,1),.014,.05)
 # Belt at role-specific high robe waist, buckle follows pelvis/spine blend.
 m.mark('belt');belt=blend((B['pelvis'],.52),(B['spine_01'],.48))
 ring_shell(m,[(1.153,.162,.126,.007),(1.178,.174,.143,.007),(1.231,.174,.143,.007),(1.246,.161,.126,.007)],belt,'leather',24,.019,0,0)
 for y in [1.166,1.238]:m.tube([(0.172*math.sin(t),y,.147*math.cos(t)+.007)for t in np.linspace(0,TAU,21)],[.004]*21,belt,'trim',6)
 m.sculpt_plate([(-.057,1.2,.157),(0,1.258,.160),(.057,1.20,.157),(0,1.141,.16)],belt,'gold','trim',.025,(0,0,1),.019,.14)
 m.sculpt_plate([(-.022,1.2,.183),(0,1.23,.185),(.022,1.20,.183),(0,1.17,.185)],belt,'teal','gold',.009,(0,0,1),.011,.13)
 # Chest clasps and visible draped chain, no floating side plates.
 m.mark('ornaments')
 for s in [-1,1]:
  c=(s*.13,1.46,.161);m.ellipsoid(c,(.027,.028,.014),B['spine_03'],'gold',10,5);torus(m,(s*.13,1.46,.176),(1,0,0),(0,1,0),.022,.022,.004,B['spine_03'],'trim',12,5)
 chain(m,[(-.13,1.436,.177),(-.094,1.38,.193),(0,1.352,.199),(.094,1.38,.193),(.13,1.436,.177)],B['spine_03'],9,.009)
 for s in [-1,1]:
  for depth in (0,1):
   z=.151+depth*.022;chain(m,[(s*.05,1.16,z),(s*.11,1.08-depth*.048,z+.016),(s*.20,.99-depth*.055,z+.014),(s*.234,1.08-depth*.066,z-.025)],belt,7,.008)
def sleeves_boots(m,B,pos):
 for side,s in [('r',-1),('l',1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];C=B['clavicle_'+side];D=unit(E-A);F=unit(H-E)
  m.mark('sleeves');k=len(m.f)
  m.tube([A-D*.027,A+(.12)*(E-A),A+.50*(E-A),A+.85*(E-A),E+F*.038],[.086,.091,.075,.066,.066],[blend((C,.45),(U,.55)),U,U,U,blend((U,.45),(L,.55))],'cloth',14,1.04)
  m.tube([E-D*.035,E,E+.35*(H-E),E+.72*(H-E),H-F*.037],[.067,.069,.065,.056,.046],[blend((U,.5),(L,.5)),L,L,L,L],'cloth',14,1.0);m.project(k,'torso')
  m.mark('shoulders');k=len(m.f)
  # Three curved overlapping shoulder shells, thick outer side and gold edge.
  for j in range(3):
   c=A+D*(.015+j*.069);x,y,z=c;h=.085-j*.014;ext=.105-j*.009
   for fz in [-1,1]:
    m.sculpt_plate([(x-s*.059,y+h,z+fz*.043),(x+s*.031,y+h+.021,z+fz*.061),(x+s*ext,y-.005,z+fz*.087),(x+s*(ext+.027),y-.045,z+fz*.061),(x+s*.032,y-.066,z+fz*.103),(x-s*.048,y-.038,z+fz*.097)],U,'metal','trim',.013,(s*.22,.18,fz),.012,.10)
   m.sculpt_plate([(x+s*ext,y+.028,z-.067),(x+s*ext,y+.028,z+.067),(x+s*(ext+.037),y-.058,z+.072),(x+s*(ext+.037),y-.058,z-.072)],U,'metal2','trim',.013,(s,.18,0),.011,.10)
  m.project(k,'metal')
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
 o,i=ring_shell(m,[(1.194,.161,.128,.008),(1.0,.191,.146,.010),(.76,.223,.162,.012),(.51,.268,.180,.013),(.26,.315,.197,.014),(.180,.333,.206,.012)],skirtweight,'cloth',32,.013,.026,.06)
 m.project(k,'robe')
 # Actual outer teal and dark panels are attached across same waist and over robe, not paper cut-outs.
 m.mark('tabard');k=len(m.f)
 for sign in [1,-1]:
  z=.152*sign
  # long front/back gold-edged tabard oriented with connected robe.
  pp=[(-.061,1.185,z),(.061,1.185,z),(.070,.76,sign*.184),(.082,.35,sign*.218),(0,.155,sign*.229),(-.082,.35,sign*.218),(-.070,.76,sign*.184)]
  # use segmented real cloth layers, no flat giant one-bone plate.
  rows=[];ins=[]
  for y,w,zz in [(1.185,.061,.156),(.98,.063,.165),(.73,.069,.183),(.45,.075,.203),(.30,.065,.223),(.17,.006,.231)]:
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
def hands_lantern(m,j,b,B,pos,atlas):
 m.mark('hands')
 prim=j['meshes'][0]['primitives'][0];at=prim['attributes'];p=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);uv=access(j,b,at['TEXCOORD_0']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,prim['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)]
 handbones={B['hand_l']}|{i for nm,i in B.items() if nm.endswith('_l') and nm.split('_')[0] in ['index','middle','ring','pinky','thumb']};sel=np.isin(dom,list(handbones));fh=f[(sel[f].sum(1)>=2)&(p[f][:,:,2].mean(1)>.23)];cache={}
 for tri in fh:
  rr=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(p[i],n[i],(J[i],W[i]),'bone',atlas.uv('pirate',*uv[i]))
   rr.append(cache[i])
  m.tri(*rr)
 h=pos['hand_r'];index=pos['index_01_r'];pink=pos['pinky_01_r'];axis=unit(pink-index);forward=unit((index+pink)*.5-h);forward=unit(forward-axis*(forward@axis));normal=unit(np.cross(axis,forward));C=(index+pink)*.5+normal*.017
 for d in ['index','middle','ring','pinky']:
  a=pos[d+'_01_r'];g=C+axis*((a-C)@axis);q0=h+(g-h)*.18;q1=g-forward*.023;q2=g+forward*.015-normal*.016;q3=g+forward*.035+normal*.014;q4=g+normal*.034+forward*.006
  m.tube([q0,q1],[.011,.014],B['hand_r'],'bone',7)
  for k,(aa,ee) in enumerate([(q1,q2),(q2,q3),(q3,q4)],1):
   m.tube([aa,ee],[.0115,.010],B[d+'_%02d_r'%k],'bone',7);m.ellipsoid(aa,(.011,.011,.011),B[d+'_%02d_r'%k],'bone',6,4)
 q=[pos['thumb_01_r'],C-axis*.041-normal*.018,C-axis*.019+normal*.021,C-axis*.008+forward*.020+normal*.027]
 for k in range(3):m.tube([q[k],q[k+1]],[.014,.012],B['thumb_%02d_r'%(k+1)],'bone',8)
 # Ring traverses the closed palm: source lantern handle, suspending frame on the
 # existing right-hand joint. Bind direction chosen from actual idle/walk/give source
 # orientation samples rather than arbitrary prop axis. Keep exact original rotations.
 m.mark('lantern');D=unit((-.52,-.79,.12));U=unit(axis-D*(axis@D));V=unit(np.cross(D,U));b0=B['hand_r']
 torus(m,C+D*.040,U,D,.038,.041,.008,b0,'gold',20,6)
 m.tube([C+D*.075,C+D*.088],[.014,.014],b0,'gold',10)
 def world(x,y,z):return C+U*x+D*y+V*z
 # Two connected chain supports; actual lantern source has top ring + side chains.
 for s in [-1,1]:
  chain(m,[world(0,.086,0),world(s*.037,.118,0),world(s*.079,.169,0)],b0,4,.008)
 # Gothic roof hexagon, six pane frame with closed metal rails and foot point.
 def lathe(rows,mat='metal',N=12):
  ring=[]
  for y,rx,rz in rows:
   rr=[]
   for i in range(N):
    t=TAU*i/N;pp=world(rx*math.cos(t),y,rz*math.sin(t));nn=unit(U*math.cos(t)+V*math.sin(t));rr.append(m.vert(pp,nn,b0,mat))
   ring.append(rr)
  for k in range(len(ring)-1):
   for i in range(N):z=(i+1)%N;m.quad(ring[k][i],ring[k][z],ring[k+1][z],ring[k+1][i])
  for k in (0,-1):
   pp=world(0,rows[k][0],0);ct=m.vert(pp,(-D if k==0 else D),b0,mat)
   for i in range(N):m.tri(ct,ring[k][i],ring[k][(i+1)%N])
 lathe([(.095,.013,.013),(.116,.024,.021),(.13,.021,.02),(.145,.040,.032),(.179,.091,.069),(.193,.099,.074)],'metal',12)
 lathe([(.177,.094,.072),(.19,.101,.077),(.201,.086,.064)],'gold',12)
 N=6;top=.201;bottom=.377
 for i in range(N):
  t=TAU*i/N+math.pi/6;t1=TAU*(i+1)/N+math.pi/6;v0=np.array([math.cos(t)*.08,math.sin(t)*.060]);v1=np.array([math.cos(t1)*.08,math.sin(t1)*.060]);normal=unit(U*(v0[0]+v1[0])+V*(v0[1]+v1[1]))
  pts=[world(*[v0[0],top,v0[1]]),world(v1[0],top,v1[1]),world(v1[0],bottom,v1[1]),world(v0[0],bottom,v0[1])]
  rr=[m.vert(p,normal,b0,'glass',atlas.uv('lantern_glass' if i%3==0 else 'lantern_side',*u))for p,u in zip(pts,[(0,0),(1,0),(1,1),(0,1)])];m.quad(*rr)
  m.tube([world(v0[0],top-.005,v0[1]),world(v0[0],bottom+.010,v0[1])],[.009,.009],b0,'gold',8)
  # Ornament arches are geometric seams on the existing cyan panel, with source gold trim.
  mid=(v0+v1)/2
  path=[world(*(lambda z,h:[z[0],h,z[1]])(v0,top+.027)),world(mid[0],top+.010,mid[1]),world(v1[0],top+.027,v1[1])]
  m.tube(path,[.004]*3,b0,'gold',6)
 lathe([(.375,.082,.064),(.389,.095,.071),(.401,.092,.069),(.415,.054,.041),(.438,.035,.028),(.45,.024,.021),(.472,.012,.011),(.493,.0025,.0025)],'metal',12)
 lathe([(.388,.095,.073),(.401,.093,.071)],'gold',12)
 return C,D,len(fh)
def make():
 atlas=Atlas();m=Tagged(atlas);base,raw=read_glb(source('skeleton_pirate.glb'));human,hraw=read_glb(source('human_m.glb'))
 B={base['nodes'][i]['name']:k for k,i in enumerate(base['skins'][0]['joints'])};gp=global_pos(base);pos={base['nodes'][i]['name']:gp[i] for i in base['skins'][0]['joints']}
 skull(m,B,atlas);hood(m,B);torso(m,B,pos);sleeves_boots(m,B,pos);robe(m,B);C,D,lh=hands_lantern(m,base,raw,B,pos,atlas)
 p,n,uv,J,W,f,tags,deg=m.final_arrays();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True);assert len(f)<=16000
 # Build compact file with exact skeleton nodes/skin inverse binds, no unused pirate mesh/images.
 j={k:copy.deepcopy(base[k]) for k in ('asset','scene','scenes','nodes','skins') if k in base};j['nodes']=j['nodes'][:71];j['nodes'][70]['name']='soul_mesh';j['nodes'][70]['mesh']=0;j['nodes'][0]['children']=[1,70];j.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(j,b'');ib=access(base,raw,base['skins'][0]['inverseBindMatrices']);w.j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'soul_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(atlas.bytes()),'mimeType':'image/png','name':'soul_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'soul_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.83,'metallicFactor':.06}}]
 mapping={'idle':'idle_b','walk':'walk','run':'run','attack':'give','hit':'hit','death':'die_back'}
 Tnames={x['name']:i for i,x in enumerate(base['nodes'][:70])};Hnames={x['name']:i for i,x in enumerate(human['nodes'])};assert [base['nodes'][i]['name'] for i in base['skins'][0]['joints']]==[human['nodes'][i]['name'] for i in human['skins'][0]['joints']]
 parents={c:i for i,x in enumerate(base['nodes'][:70]) for c in x.get('children',[]) if c<70};IB=ib.reshape(-1,4,4).transpose(0,2,1);ratio=base['nodes'][Tnames['pelvis']]['translation'][1]/human['nodes'][Hnames['pelvis']]['translation'][1];reports={}
 foot=np.unique(f[tags=='boots']);sole=foot[p[foot,1]<.035];lantern=np.unique(f[tags=='lantern']);hands=np.unique(f[tags=='hands']);robeids=np.unique(f[np.isin(tags,['robe','tabard','hem'])]);bodyids=np.setdiff1d(np.arange(len(p)),lantern);homo=np.c_[p,np.ones(len(p))]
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
  grip0=C;hand_bind=pos['hand_r'];for_samples=np.linspace(0,float(ts[-1]),61)
  for t in for_samples:
   P,g=evalpose(data,float(t));M=g[Tnames['hand_r']]@IB[B['hand_r']];anchor=(M@np.r_[C,1])[:3];lanC=(M@np.r_[C+D*.28,1])[:3];body=P[np.setdiff1d(bodyids,hands)];clear=float(cKDTree(body).query(P[lantern],k=1)[0].min());near=float(cKDTree(P[hands]).query(anchor,k=1)[0])
   rows.append({'time':float(t),'sole_min_mm':float(P[sole,1].min()*1000),'robe_min_mm':float(P[robeids,1].min()*1000),'lantern_min_mm':float(P[lantern,1].min()*1000),'body_lantern_nearest_vertex_mm':clear*1000,'hand_anchor_nearest_vertex_mm':near*1000,'lantern_down_cos':float(np.dot(unit(lanC-anchor),[0,-1,0]))})
  reports[name]={'source_clip':want,'duration':float(ts[-1]),'rotation_keys_exact':count,'pelvis_correction_minmax_mm':[float(delta.min()*1000),float(delta.max()*1000)],'samples':rows,'sole_min_mm':min(q['sole_min_mm'] for q in rows),'robe_min_mm':min(q['robe_min_mm'] for q in rows),'lantern_min_mm':min(q['lantern_min_mm'] for q in rows),'min_body_lantern_nearest_vertex_mm':min(q['body_lantern_nearest_vertex_mm'] for q in rows),'max_hand_anchor_nearest_vertex_mm':max(q['hand_anchor_nearest_vertex_mm'] for q in rows),'lantern_down_cos_min':min(q['lantern_down_cos'] for q in rows)}
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'soul.glb');source_b=(out/'soul.glb').read_bytes();receipt={'source_git':SRC,'sha256':hashlib.sha256(source_b).hexdigest(),'git_blob':sha_git(source_b),'triangle_count':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'degenerate_removed':deg,'uv_cross_patch_triangles_isolated':m.uv_isolated_triangles,'left_hand_source_triangles':lh,'joint_count':69,'source_bone_names':list(B),'source_skin_ib_retained':True,'texture_count':1,'texture_size':[2048,2048],'material_count':1,'source_masks':atlas.stats,'projection_counts':atlas.counts,'motion':reports,'grip_bind_world':C.tolist(),'grip_down_bind':D.tolist(),'measurement_limit':'nearest vertex distance is a contact proxy, not full signed collision detection; exact source right hand rotations retained','review_status':'REVIEW_ONLY_VISUAL_ROLE_CONTACT_CHECK'}
 (out/'soul_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items() if k not in ['motion','source_masks','source_bone_names']},indent=2),flush=True)
 print({k:{z:x for z,x in v.items() if z!='samples'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
