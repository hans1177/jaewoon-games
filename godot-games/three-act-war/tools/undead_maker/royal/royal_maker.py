"""Royal guard source-specific review only. Exact main sword base 75-joint rig, seven source motion clips."""
from pathlib import Path
import sys,math,copy,json,io,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
TAU=2*math.pi
SRC={'royal.png':'fa7867181b2293962de682b5245163aefefc359d','royal_face.png':'af81e68677e61f926fc74303af5a74ebfbae9816','royal_prop.png':'513fafdc3126839afa470b9253473648d028033f','royal.webp':'0755f995eab01c30a08bcc476eb97d1a4129455b','sword.glb':'e2f6678bc5007ac97078266ba2866148eb87f632'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.body=Image.open(io.BytesIO(src('royal.png'))).convert('RGB');self.head=Image.open(io.BytesIO(src('royal_face.png'))).convert('RGB');self.prop=Image.open(io.BytesIO(src('royal_prop.png'))).convert('RGB');self.img=Image.new('RGB',(2048,2048),(45,48,61));self.charts={}
  # Shape-specific explicit source masks: exact pixels preserved inside silhouette; nearest interior only for projection beyond source shell.
  self.add('head_0',self.head,(114,374,416,760),(0,0,506,506),[(135,514),(154,447),(194,405),(264,376),(334,405),(377,458),(394,513),(411,530),(411,582),(382,609),(386,680),(265,758),(139,681),(144,606),(118,585),(116,538)])
  self.add('head_1',self.head,(646,378,970,761),(512,0,506,506),[(650,534),(681,461),(733,408),(810,384),(879,394),(921,435),(953,500),(968,546),(958,682),(941,756),(651,679),(657,585)])
  self.add('head_2',self.head,(1116,373,1424,726),(1024,0,506,506),[(1142,515),(1153,459),(1196,405),(1276,377),(1340,400),(1393,453),(1401,515),(1421,532),(1421,591),(1394,615),(1394,697),(1278,723),(1146,700),(1147,610),(1118,592),(1119,535)])
  self.add('plume',self.head,(645,211,765,393),(1536,0,506,506),None,mode='navy')
  front=[(285,15),(306,15),(321,74),(335,101),(341,172),(354,189),(397,202),(447,249),(461,347),(498,446),(514,535),(499,568),(460,569),(437,474),(408,400),(401,517),(409,651),(388,697),(400,764),(390,917),(414,951),(410,965),(345,966),(323,942),(322,853),(307,701),(294,658),(279,700),(264,851),(263,943),(249,965),(183,966),(181,950),(199,919),(191,761),(202,697),(182,652),(192,520),(186,405),(161,475),(133,564),(92,568),(79,536),(90,475),(110,403),(127,341),(147,246),(179,202),(235,188),(247,172),(246,101),(262,74),(269,25)]
  side=[(675,58),(707,25),(747,23),(777,53),(782,82),(805,98),(819,152),(811,185),(797,213),(827,251),(841,336),(834,405),(844,528),(837,656),(827,693),(807,727),(784,883),(801,927),(841,947),(843,965),(700,966),(694,946),(706,913),(710,747),(699,698),(685,656),(687,516),(698,451),(689,372),(667,284),(680,222),(715,180),(713,133),(702,116),(690,138),(670,162)]
  rear=[(x+944,y)for x,y in front]
  self.add('body_0',self.body,(70,8,516,969),(0,512,506,1022),front)
  self.add('body_1',self.body,(652,8,850,969),(512,512,506,1022),side)
  self.add('body_2',self.body,(1014,8,1468,969),(1024,512,506,1022),rear)
  self.add('prop',self.prop,(386,21,705,997),(1536,512,506,1022),[(546,23),(574,49),(579,69),(566,87),(570,212),(582,234),(673,239),(703,266),(681,299),(605,281),(587,329),(577,827),(547,995),(515,827),(506,330),(490,280),(418,298),(388,268),(412,239),(511,234),(525,211),(525,87),(512,69),(518,45)])
  sw=[('gold',self.head,(259,545,273,576)),('metal',self.head,(168,630,196,652)),('metal2',self.body,(218,765,239,796)),('navy',self.body,(235,533,253,554)),('dark',self.head,(179,554,222,568)),('leather',self.body,(215,930,239,947)),('trim',self.head,(259,545,273,576)),('cloth',self.body,(238,544,252,568)),('bone',self.body,(219,764,239,795)),('eye',self.head,(179,554,222,568))]
  j,b=read_glb(src('sword.glb'));q=j['bufferViews'][j['images'][0]['bufferView']];im=Image.open(io.BytesIO(b[q['byteOffset']:q['byteOffset']+q['byteLength']])).convert('RGB')
  self.add('base_exact',im,(0,0,im.width,im.height),(0,1540,760,502))
  for i,(k,im,box) in enumerate(sw):self.add(k,im,box,(770+(i%5)*254,1540+(i//5)*250,245,245))
 def add(self,k,img,bbox,rect,polygon=None,mode=None):
  im=np.array(img.crop(bbox));mask=np.ones(im.shape[:2],bool)
  if polygon:
   a=Image.new('1',(im.shape[1],im.shape[0]));ImageDraw.Draw(a).polygon([(x-bbox[0],y-bbox[1])for x,y in polygon],fill=1);mask=np.array(a)
  if mode=='navy':
   z=im.astype(float);mask=(z[:,:,2]>z[:,:,0]+6)&(z.mean(2)<100)
  if polygon or mode:
   mask=binary_erosion(mask,iterations=2);assert mask.sum()>20,k
   _,i=distance_transform_edt(~mask,return_indices=True);im=im[i[0],i[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(im).resize((w,h),Image.Resampling.BILINEAR),(x,y));self.charts[k]=(bbox,rect)
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.005,.995))/2048,(y+h*np.clip(v,.005,.995))/2048)
 def pixel(self,k,x,y):
  (x0,y0,x1,y1),_=self.charts[k];return self.uv(k,(x-x0)/(x1-x0),(y-y0)/(y1-y0))
 def sample(self,k,p):
  return self.uv(k,.25+.5*((p[0]*2+p[2]+.5)%1),.25+.5*((p[1]*1.7+p[2]+.5)%1))
 def bytes(self):
  b=io.BytesIO();self.img.save(b,format='PNG',optimize=True);return b.getvalue()
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[];self.mats=[]
 def vert(self,p,n,bone,mat='bone',uv=None):i=super().vert(p,n,bone,mat,uv);self.mats.append(mat);return i
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def final(self):
  # UV interpolation must stay on a single packed source chart per triangle.
  rect=[(k,r)for k,(_,r)in self.a.charts.items()];cache={}
  def key(i):
   u,v=np.array(self.uv[i])*2048;return next(k for k,(x,y,w,h)in rect if x<=u<x+w and y<=v<y+h)
  for i,q in enumerate(self.f):
   keys=[key(v)for v in q]
   if len(set(keys))==1:continue
   k=max(set(keys),key=lambda k:(keys.count(k),k));new=[]
   for ii,kk in zip(q,keys):
    if kk==k:new.append(ii);continue
    if (ii,k)not in cache:
     _,(x,y,w,h)=self.a.charts[kk];u,v=np.array(self.uv[ii])*2048;cache[ii,k]=self.vert(self.p[ii],self.n[ii],(self.j[ii],self.w[ii]),self.mats[ii],self.a.uv(k,(u-x)/w,(v-y)/h))
    new.append(cache[ii,k])
   self.f[i]=tuple(new)
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);u=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=np.array(self.f,np.uint32);tags=np.array(self.tags)
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>1e-10);turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags
def bview(n):return 1 if abs(n[0])>abs(n[2])*1.04 else (0 if n[2]>=0 else 2)
def body_uv(a,v,p):
 yy=np.interp(p[1],[0,.10,.35,.61,.85,1.05,1.20,1.31,1.47,1.66,1.77,1.89,2.19],[965,918,820,700,625,507,425,383,330,240,197,178,79])
 xx=294+340*p[0] if v==0 else 744+380*p[2] if v==1 else 1238-340*p[0]
 return a.pixel('body_'+str(v),xx,yy)
def shell(m,rings,b,mat,seg=32,closed=True):
 q=[]
 for y,rx,rz,zc in rings:
  row=[]
  for i in range(seg):
   t=TAU*i/seg;p=(rx*math.sin(t),y,zc+rz*math.cos(t));n=unit((math.sin(t),.10,math.cos(t)));row.append(m.vert(p,n,b,mat))
  q.append(row)
 for k in range(len(q)-1):
  for i in range(seg):j=(i+1)%seg;m.quad(q[k][i],q[k][j],q[k+1][j],q[k+1][i])
 if closed:
  for k in [0,-1]:
   c=m.vert(np.mean([m.p[x]for x in q[k]],0),(0,-1 if k==0 else 1,0),b,mat)
   for i in range(seg):m.tri(c,q[k][i],q[k][(i+1)%seg])
 return q
def helmet(m,B):
 H=B['head'];m.mark('helmet')
 # Real enclosed rounded helmet, lower pointed visor jaw, recess at slit. No visible or generated face geometry.
 rings=[(1.825,.105,.119,.019),(1.878,.133,.145,.027),(1.942,.144,.155,.027),(1.985,.146,.151,.024),(2.008,.143,.150,.024),(2.035,.148,.153,.025),(2.070,.143,.145,.023),(2.113,.121,.123,.017),(2.154,.081,.086,.011),(2.184,.025,.031,.010)]
 N=40;q=[]
 for k,(y,rx,rz,zc)in enumerate(rings):
  row=[]
  for i in range(N):
   t=TAU*i/N;c=math.cos(t);ss=math.sin(t);yf=y-(.035*max(0,c)**4 if k==0 else .008*max(0,c)**3 if k==1 else 0);z=zc+rz*c
   # front slit slightly inset, side hinges independent
   if k in (3,4):z-=.011*max(0,c)
   row.append((np.array([rx*ss,yf,z]),unit((ss,.22 if k>6 else 0,c))))
  q.append(row)
 def uv(v,p):
  vv=np.clip((2.184-p[1])/(2.184-1.79),0,1)
  if v==0:return m.a.pixel('head_0',265+p[0]/.148*128,381+vv*376)
  if v==1:return m.a.pixel('head_1',807+p[2]/.175*149,381+vv*376)
  return m.a.pixel('head_2',1275-p[0]/.148*137,378+vv*345)
 for k in range(len(q)-1):
  for i in range(N):
   ii=(i+1)%N;pts=[q[k][i],q[k][ii],q[k+1][ii],q[k+1][i]];v=bview(np.mean([n for p,n in pts],0));ids=[m.vert(p,n,H,'metal',uv(v,p))for p,n in pts];m.quad(*ids)
 for k in [0,-1]:
  c=m.vert(np.mean([p for p,n in q[k]],0),(0,-1 if k==0 else 1,0),H,'metal')
  for i in range(N):
   p,n=q[k][i];p2,n2=q[k][(i+1)%N];m.tri(c,m.vert(p,n,H,'metal'),m.vert(p2,n2,H,'metal'))
 # Closed central rounded gold ridge; front and back source center line, broad visor rim follows curved shell.
 m.mark('helmet_trim')
 m.tube([(0,y-.032 if i==0 else y,zc+rz+.008)for i,(y,rx,rz,zc)in enumerate(rings)],[.010]*len(rings),H,'gold',8,.55)
 m.tube([(0,y,zc-rz-.003)for y,rx,rz,zc in rings],[.009]*len(rings),H,'gold',7,.55)
 for k in [0,3,5]:
  y,rx,rz,zc=rings[k];path=[(rx*math.sin(t),y-(.035*max(0,math.cos(t))**4 if k==0 else 0),zc+rz*math.cos(t))for t in np.linspace(0,TAU,41)]
  m.tube(path,[.007 if k==0 else .006]*len(path),H,'gold',5)
 for s in [-1,1]:
  # actual gold hinge disc on each side
  m.ellipsoid((s*.147,1.997,.027),(.016,.043,.040),H,'gold',12,6)
  m.ellipsoid((s*.162,1.997,.027),(.010,.027,.027),H,'metal2',10,5)
  m.ellipsoid((s*.170,1.997,.027),(.006,.014,.014),H,'gold',8,4)
 # Source navy plume mount on top, connected backward sweeping layered curved locks.
 m.mark('plume');shell(m,[(2.167,.032,.031,.015),(2.190,.033,.032,.015),(2.231,.025,.028,.015),(2.246,.031,.030,.015)],H,'gold',16)
 for i in range(15):
  x=(i-7)*.011;edge=abs(i-7)/7;off=.018*math.sin(i*1.9);L=.215+.075*(1-edge)+.021*math.sin(i*2.4);top=2.466-.060*edge+.012*math.sin(i*1.4)
  pts=[(x*.28,2.239,.012),(x*.60,2.30,.007),(x*.88,top-.038,-.045),(x,top,-.108+off),(x*1.04,top-.025,-.176+off),(x*1.01,2.30-.045*edge,-L*.84+off),(x*.92,2.22-.023*edge,-L+off),(x*.76,2.15-.061*(1-edge)+.022*math.sin(i*2.1),-L*.98+off)]
  m.tube(pts,[.014,.025,.036,.038,.036,.029,.014,.0015],H,'plume',9,1.08)
def armor(m,B,pos):
 # Three overlapping shoulder plates with actual source directional ornate patterns. Curve follows shoulder joint.
 for side,s in [('r',-1),('l',1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];D=unit(E-A);U=B['upperarm_'+side];C=B['clavicle_'+side]
  for j in range(3):
   m.mark('shoulder_layers');c=A+D*(.028+j*.081);x,y,z=c
   # Front/rear rounded plate silhouette upper and lower layers. Full actual shell volumes not flat art.
   for k in [-1,1]:
    pts=[(x-s*.062,y+.091-j*.006,z+k*.076),(x+s*.039,y+.096-j*.008,z+k*.072),(x+s*.116-j*s*.006,y+.045,z+k*.093),(x+s*.129-j*s*.006,y-.047,z+k*.067),(x+s*.036,y-.074,z+k*.115),(x-s*.064,y-.035,z+k*.092)]
    start=len(m.f);m.sculpt_plate(pts,U,'metal','gold',.019,(s*.18,.20,k),.020,.09)
    for fi in range(start,len(m.f)):
     tri=m.f[fi];keys=[m.mats[q]for q in tri]
     if all(k0=='metal'for k0 in keys):
      v=0 if k==1 else 2;new=[m.vert(m.p[q],m.n[q],(m.j[q],m.w[q]),'metal',body_uv(m.a,v,m.p[q]))for q in tri];m.f[fi]=tuple(new)
   m.sculpt_plate([(x+s*.104,y+.045,z-.076),(x+s*.104,y+.045,z+.076),(x+s*.142,y-.044,z+.075),(x+s*.142,y-.044,z-.075)],U,'metal2','gold',.014,(s,.12,0),.010,.10)
  # Source curved metal bracer over both forearms; right existing base bracer remains underneath.
  H=pos['hand_'+side];L=B['lowerarm_'+side];F=unit(H-E)
  m.mark('gauntlet_cuff');m.tube([E+F*.031,E+.36*(H-E),E+.73*(H-E),H-F*.018],[.071,.063,.052,.050],L,'metal2',14,1.05)
  for t,r in [(.13,.072),(.92,.052)]:
   c=E+t*(H-E);m.tube([c-F*.009,c+F*.009],[r,r],L,'gold',14,1.07)
 # Source hip tassets and full two-panel tabard front/back, connected thick panels.
 for side,s in [('r',-1),('l',1)]:
  T=B['thigh_'+side];P=B['pelvis'];wt=blend((P,.64),(T,.36))
  for d in [-1,1]:
   m.mark('tassets')
   for k in range(2):
    y=1.225-k*.145;z=d*(.172+.012*k)
    pts=[(s*.042,y+.035,z),(s*.162,y+.045,z*.88),(s*(.224+.018*k),y-.10,z*.72),(s*.209,y-.15,z*.88),(s*.084,y-.105,z*1.08)]
    m.sculpt_plate(pts,wt,'metal2','gold',.019,(s*.38,.12,d),.028,.05)
   m.mark('tabard_long')
   rows=[];ins=[]
   for i,(y,x1,x2,z) in enumerate([(1.258,.015,.174,.164),(1.12,.021,.185,.192),(.99,.027,.207,.170),(.85,.031,.225,.153),(.745,.044,.233,.136)]):
    z*=d;row=[];inn=[];t=i/4;w=blend((P,max(.15,1-t*.85)),(T,min(.85,t*.85)))
    for k in range(9):
     x=s*(x1+(x2-x1)*k/8);pp=(x,y+((k/8-.5)*.024 if i==4 else 0),z+d*.017*math.sin(math.pi*k/8));n=(0,.08,d);mat='navy';xx=(294+s*(13+96*k/8))if d==1 else (1238-s*(13+96*k/8));uv=m.a.pixel('body_'+str(0 if d==1 else 2),xx,420+i*57)
     row.append(m.vert(pp,n,w,mat,uv));inn.append(m.vert((x,pp[1],pp[2]-d*.009),(0,0,-d),w,'navy'))
    rows.append(row);ins.append(inn)
   for i in range(4):
    for k in range(8):m.quad(rows[i][k],rows[i][k+1],rows[i+1][k+1],rows[i+1][k]);m.quad(ins[i][k+1],ins[i][k],ins[i+1][k],ins[i+1][k+1])
    for k in [0,8]:m.quad(rows[i][k],ins[i][k],ins[i+1][k],rows[i+1][k])
   for i in [0,-1]:
    for k in range(8):m.quad(rows[i][k],ins[i][k],ins[i][k+1],rows[i][k+1])
   # Continuous thin source gold edging, sewn directly to panel boundary.
   for k in [0,8]:
    path=[m.p[row[k]]+np.array([0,.0,d*.003])for row in rows];m.tube(path,[.005]*len(path),[(m.j[row[k]],m.w[row[k]])for row in rows],'gold',5)
   path=[m.p[q]+np.array([0,0,d*.003])for q in rows[-1]];m.tube(path,[.005]*len(path),[(m.j[q],m.w[q])for q in rows[-1]],'gold',5)
def make():
 j,b=read_glb(src('sword.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U0=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']}
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas());keep={0,1,2,3,4,5,6,8,9,10,11,12,14,16,18,22,27,30,32,39,41,43,44,45}
 prop=P[np.unique(F[lf==0])];center=prop.mean(0);_,_,vt=np.linalg.svd(prop-center,full_matrices=False);D=vt[0]*np.sign(vt[0,2]);X=vt[1];axis=(prop-center)@D;cross=(prop-center)@X
 # Preserve existing grip/weapon source geometry & weights; map exact original royal sword art along real sword axis and proportion.
 def prop_uv(p):
  t=float((p-center)@D);u=float((p-center)@X);yy=np.interp(t,[-.394,-.338,-.148,-.113,-.027,.065,.43,.615],[24,86,213,242,295,337,810,995]);wx=np.interp(t,[-.394,-.338,-.148,-.113,-.027,.065,.43,.615],[.050,.027,.026,.120,.116,.050,.054,.003]);sx=np.interp(yy,[24,86,213,242,268,295,337,810,995],[2,22,21,129,153,131,39,29,2]);return m.a.pixel('prop',546+np.clip(u/max(.003,wx),-.96,.96)*sx,yy)
 cache={}
 for i,tri in enumerate(F):
  k=int(lf[i])
  if k not in keep:continue
  group='sword' if k==0 else 'hands' if k in (1,45)else 'boots' if k in (3,4,43,44)else 'base_body';m.mark(group);v=bview(N[tri].mean(0));new=[]
  for ii in tri:
   key=(int(ii),k,v)
   if key not in cache:
    p=P[ii];mat='metal2' if k in (1,45) else 'leather' if k in (3,4,43,44) else 'navy';uv=prop_uv(p) if k==0 else m.a.sample('metal2',p) if k in (1,45) else body_uv(m.a,v,p) if k in (6,9) else m.a.uv('base_exact',*U0[ii]);cache[key]=m.vert(p,N[ii],(J[ii],W[ii]),mat,uv)
   new.append(cache[key])
  m.tri(*new)
 helmet(m,B);armor(m,B,pos);p,n,uv,J,W,f,tags=m.final();assert len(f)<=16000;print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True)
 # New packed single-material mesh; original rig and source clip keys copied exact.
 z={k:copy.deepcopy(j[k])for k in ('asset','scene','scenes','nodes','skins')};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'royal_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'royal_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'royal_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.07,'roughnessFactor':.72}}]
 names=['idle','walk','run','attack','block','hit','death']; animdata={}
 for a0 in j['animations']:
  if a0['name']not in names:continue
  a=copy.deepcopy(a0);sam=[];data=[]
  for s in a0['samplers']:
   q=copy.deepcopy(s)
   for key in ['input','output']:
    old=j['accessors'][s[key]];q[key]=w.arr(access(j,b,s[key]),old['type'],old['componentType'],limits='min'in old)
   sam.append(q)
  a['samplers']=sam;w.j['animations'].append(a)
  for c in a0['channels']:
   s=a0['samplers'][c['sampler']];ts=access(j,b,s['input']).ravel();v=access(j,b,s['output']);data.append((c['target']['node'],c['target']['path'],ts,v))
  animdata[a0['name']]=data
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'royal.glb')
 receipt={'source_git':SRC,'sha256':hashlib.sha256((out/'royal.glb').read_bytes()).hexdigest(),'git_blob':sha_git((out/'royal.glb').read_bytes()),'triangle_count':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'source_rig_nodes':75,'height_to_helmet_without_plume':2.184/(2.184-1.79),'one_atlas_2048':True,'source_sword_geometry_and_weights_preserved':True,'source_motion_names':names,'review_only':True}
 # Actual skin sample 61 times per clip, exact scale channels incl source hand scaling; no runtime or motion rewrite.
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);parents={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])};h=np.c_[p,np.ones(len(p))];boot=np.unique(f[tags=='boots']);sole=boot[p[boot,1]<.03];sid=np.unique(f[tags=='sword']);hands=np.unique(f[tags=='hands']);rh=hands[p[hands,0]<0];grip=sid[((p[sid]-center)@D>-.32)&((p[sid]-center)@D<-.16)];other=np.setdiff1d(np.arange(len(p)),np.r_[sid,hands]);reports={}
 for name,data in animdata.items():
  tracks=[]
  for node,pa,ts,v in data:
   tracks.append((node,pa,ts,v,Slerp(ts,Rotation.from_quat(v))if pa=='rotation' and len(ts)>1 else None))
  T=max(float(t[-1])for nd,k,t,x,s in tracks);rows=[]
  for t in np.linspace(0,T,61):
   tr={}
   for nd,k,ts,v,s in tracks:
    tr[nd,k]=(s(np.clip(t,ts[0],ts[-1])).as_matrix() if s else Rotation.from_quat(v[0]).as_matrix())if k=='rotation' else np.array([np.interp(t,ts,v[:,q])for q in range(3)])
   G={}
   for i,node in enumerate(j['nodes']):
    M=np.eye(4);M[:3,:3]=tr.get((i,'rotation'),Rotation.from_quat(node.get('rotation',[0,0,0,1])).as_matrix())*tr.get((i,'scale'),node.get('scale',[1,1,1]));M[:3,3]=tr.get((i,'translation'),node.get('translation',[0,0,0]));G[i]=G[parents[i]]@M if i in parents else M
   M=np.stack([G[i]for i in j['skins'][0]['joints']])@ib;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];rows.append({'t':float(t),'sole_floor_mm':float(pp[sole,1].min()*1000),'body_floor_mm':float(pp[other,1].min()*1000),'sword_floor_mm':float(pp[sid,1].min()*1000),'grip_to_hand_vertex_mm':float(cKDTree(pp[rh]).query(pp[grip])[0].min()*1000),'sword_to_body_vertex_mm':float(cKDTree(pp[other]).query(pp[sid])[0].min()*1000)})
  reports[name]={'duration':T,'samples':rows,'sole_floor_min_mm':min(x['sole_floor_mm']for x in rows),'minimum_sword_body_vertex_mm':min(x['sword_to_body_vertex_mm']for x in rows),'max_grip_hand_vertex_mm':max(x['grip_to_hand_vertex_mm']for x in rows)}
 receipt['motion']=reports;receipt['measurement_limit']='nearest vertex distance is proxy, not signed collision; original sword geometry/hand vertex weights and exact source motions retained; root scale source preserved';(out/'royal_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items()if k!='motion'},indent=2),flush=True)
if __name__=='__main__':make()
