"""Independent source-specific paladin model review. Existing 75-joint reference unchanged."""
from pathlib import Path
import sys,copy,io,json,math,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation as Rot,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent
sys.path.insert(0,str(R/'references'));sys.path.insert(0,str(R.parent))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
SRC={'paladin.png':'ef0c95f0d847bff77d12a16a7a5046549d814177','paladin_face.png':'f8198a7ac8f474c5e0a63ef4571c076dbc9bcb38','paladin_prop.png':'7e01ff867cdcb7de248cbd7d9e61fb3a09411c12','paladin.webp':'11afe34233696b242f2c9a66501383267b061401','paladin_ear_side.png':'694e922b8fe6eb66e57781a1f852432c50249289','paladin_body_side_clear.png':'943cfa8f506f686927420c51074bcd42c1ad8284','sword.glb':'22fe89b4076d48dcc45f714741d22c5c2921fbf4','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
TAU=math.tau
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(78,62,45));self.charts={}
  body=Image.open(io.BytesIO(src('paladin.png'))).convert('RGB');side=Image.open(io.BytesIO(src('paladin_body_side_clear.png'))).convert('RGB');head=Image.open(io.BytesIO(src('paladin_face.png'))).convert('RGB');prop=Image.open(io.BytesIO(src('paladin_prop.png'))).convert('RGB')
  # Exact source body front/rear and V1 side only (source supplement inferred hidden areas).
  front=[(298,15),(341,29),(361,81),(354,123),(340,151),(397,149),(440,183),(483,267),(466,291),(480,327),(505,357),(532,438),(545,492),(540,553),(504,559),(477,503),(465,458),(441,414),(415,365),(392,394),(418,453),(447,642),(422,677),(431,716),(419,810),(425,908),(443,969),(359,977),(350,932),(338,888),(343,754),(322,710),(302,717),(285,707),(263,741),(266,888),(250,932),(245,974),(163,975),(176,931),(193,908),(185,814),(184,725),(177,676),(160,644),(187,563),(190,489),(205,450),(217,394),(194,361),(166,411),(139,458),(119,503),(92,558),(61,552),(54,508),(60,479),(95,384),(108,340),(132,303),(116,266),(132,210),(184,158),(244,148),(237,114),(235,77),(257,36)]
  rear=[(x+942,y)for x,y in front]
  sidepoly=[(747,15),(790,24),(816,53),(830,93),(813,118),(820,149),(813,162),(839,236),(838,348),(839,390),(841,495),(850,711),(826,711),(787,757),(780,850),(770,900),(852,958),(859,975),(690,976),(682,951),(700,917),(665,815),(671,751),(674,705),(647,688),(650,647),(671,568),(683,493),(689,421),(699,350),(682,285),(657,251),(663,192),(683,151),(682,115),(679,70),(706,34)]
  self.add('body0',body,(50,10,546,980),(0,0,600,1024),front)
  self.add('body1',side,(643,10,862,979),(608,0,320,1024),sidepoly)
  self.add('body2',body,(992,10,1492,980),(936,0,600,1024),rear)
  # Head projection maps true face/ear/body boundary, with separate material swatches.
  hp=[(274,120),(328,130),(362,159),(411,172),(451,217),(487,300),(497,398),(473,471),(469,529),(445,579),(423,635),(426,700),(476,754),(436,798),(373,833),(282,846),(204,832),(127,795),(72,757),(130,694),(131,637),(97,598),(79,533),(51,490),(40,413),(54,335),(88,275),(72,220),(129,194),(194,147)]
  hs=[(784,133),(856,130),(922,156),(964,210),(964,272),(938,311),(979,364),(1012,437),(1008,466),(989,479),(999,511),(1014,550),(1010,608),(971,642),(890,650),(870,681),(851,728),(852,837),(813,843),(722,809),(616,769),(554,753),(610,669),(586,660),(547,620),(534,565),(518,482),(520,402),(533,330),(550,270),(577,219),(641,173),(713,147)]
  hr=[(1273,126),(1330,139),(1383,163),(1423,177),(1465,239),(1494,337),(1499,438),(1484,533),(1462,591),(1438,639),(1428,682),(1479,756),(1419,810),(1344,833),(1275,843),(1194,832),(1123,803),(1081,752),(1124,691),(1125,641),(1093,590),(1063,529),(1049,439),(1064,348),(1096,258),(1138,199),(1204,145)]
  self.add('head0',head,(38,116,501,849),(0,1032,424,680),hp)
  self.add('head1',head,(516,126,1017,849),(432,1032,424,680),hs)
  self.add('head2',head,(1044,122,1503,849),(864,1032,424,680),hr)
  self.add('prop0',prop,(308,26,684,986),(1544,0,500,1024),[(493,27),(526,41),(646,43),(681,98),(680,266),(650,301),(552,305),(554,328),(542,446),(531,523),(527,811),(553,844),(550,921),(496,985),(439,923),(436,846),(462,813),(462,524),(450,445),(438,328),(438,304),(343,304),(309,266),(310,96),(347,44),(465,43)])
  self.add('prop1',prop,(959,26,1165,986),(1296,1032,240,680),[(1060,26),(1084,43),(1143,44),(1154,65),(1155,150),(1164,169),(1155,188),(1154,280),(1141,301),(1105,306),(1106,442),(1091,519),(1093,812),(1115,851),(1110,927),(1062,986),(1011,921),(1007,852),(1029,813),(1030,518),(1017,444),(1019,306),(980,299),(972,280),(973,191),(961,173),(972,149),(974,64),(987,44),(1035,42)])
  # Material-only source patches avoid projecting unrelated background/skin into armor seams.
  sw=[('gold',body,(309,248,322,263)),('metal',body,(311,286,336,306)),('cloth',body,(172,302,192,329)),('navy',body,(289,545,313,566)),('leather',body,(192,950,216,962)),('hair',head,(148,280,178,310)),('beard',head,(189,552,222,580)),('skin',head,(208,427,231,456)),('dark',head,(264,488,276,498)),('eye',head,(199,373,210,386)),('metal2',body,(368,779,384,807)),('glove',body,(79,502,91,524))]
  for i,(k,im,box) in enumerate(sw):self.add(k,im,box,(1544+(i%3)*166,1032+(i//3)*166,160,160))
  # Source original eye detail may use exact prior eye UV, not wrong color, for tiny components.
 def add(self,k,img,box,rect,poly=None):
  a=np.array(img.crop(box));m=np.ones(a.shape[:2],bool)
  if poly:
   im=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(im).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);m=np.array(im);m=binary_erosion(m,iterations=3);assert m.sum()>20,k
   _,i=distance_transform_edt(~m,return_indices=True);a=a[i[0],i[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.BILINEAR),(x,y));self.charts[k]=(box,rect)
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.006,.994))/2048,(y+h*np.clip(v,.006,.994))/2048)
 def pixel(self,k,x,y):
  (a,b,c,d),_=self.charts[k];return self.uv(k,(x-a)/(c-a),(y-b)/(d-b))
 def sample(self,k,p):return self.uv(k,.22+.56*((p[0]*2+p[2])%1),.22+.56*((p[1]*2+p[2])%1))
 def bytes(self):
  b=io.BytesIO();self.img.save(b,format='PNG',optimize=True);return b.getvalue()
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[];self.mats=[]
 def vert(self,p,n,bone,mat='metal',uv=None):
  i=super().vert(p,n,bone,mat,uv);self.mats.append(mat);return i
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def final(self):
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);u=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=np.array(self.f,np.uint32);tags=np.array(self.tags)
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>1e-9);turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags
def view(n):return 1 if abs(n[0])>abs(n[2])*1.1 else (0 if n[2]>=0 else 2)
def body_uv(a,v,p):
 y=np.interp(p[1],[0,.15,.62,.75,1.04,1.16,1.29,1.48,1.65,1.81,1.88,2.2],[974,907,725,675,575,489,413,350,270,170,151,15])
 x=300+420*p[0] if v==0 else 749+425*p[2] if v==1 else 1240-420*p[0]
 return a.pixel('body'+str(v),x,y)
def head_uv(a,v,p):
 y=np.interp(p[1],[1.70,1.82,1.90,1.94,1.98,2.02,2.075,2.14,2.20,2.24],[817,693,641,549,472,383,328,245,145,120])
 x=270+1500*p[0] if v==0 else 750+1550*(p[2]-.035) if v==1 else 1275-1400*p[0]
 return a.pixel('head'+str(v),x,y)
def closed_rings(m,rings,bone,mat,seg=24,project=False):
 rows=[]
 for k,(y,rx,rz,zc) in enumerate(rings):
  row=[]
  for i in range(seg):
   t=TAU*i/seg;nx=math.sin(t);nz=math.cos(t);p=np.array([rx*nx,y,zc+rz*nz]);n=np.array([nx,.06,nz]);w=bone[k] if isinstance(bone,list)else bone
   row.append((p,n,w))
  rows.append(row)
 def face(vs):
  n=np.mean([x[1]for x in vs],0);vv=view(n)
  ids=[m.vert(p,n,b,mat,body_uv(m.a,vv,p)if project else None)for p,n,b in vs];m.tri(*ids)
 for k in range(len(rows)-1):
  for i in range(seg):
   ii=(i+1)%seg;face([rows[k][i],rows[k][ii],rows[k+1][ii]]);face([rows[k][i],rows[k+1][ii],rows[k+1][i]])
 for k in [0,-1]:
  c=(np.mean([x[0]for x in rows[k]],0),np.array([0,-1 if k==0 else 1,0]),rows[k][0][2])
  for i in range(seg):face([c,rows[k][i],rows[k][(i+1)%seg]])
def skirt(m,B):
 # A closed layered 360° cream skirt; blend pelvis and source six cloth bones.
 m.mark('closed_skirt');P=B['pelvis'];rings=[(1.245,.198,.181,.026),(1.12,.230,.194,.024),(1.00,.258,.204,.026),(.87,.263,.191,.025),(.755,.269,.169,.023)]
 # Explicit inside/outside thickness, front and rear cloth-chain region.
 seg=32;rows=[];inner=[]
 for k,(y,rx,rz,zc) in enumerate(rings):
  a=[];b=[]
  for i in range(seg):
   t=TAU*i/seg;nx=math.sin(t);nz=math.cos(t);side='f' if nz>=0 else 'b';C=B[f'tab_{side}_{min(3,max(1,k))}'];T=B['thigh_l' if nx>=0 else 'thigh_r'];w=blend((P,max(.15,1-k*.19)),(C,min(.45,k*.14)),(T,max(0,k*.19-min(.45,k*.14))))
   yy=y+(.038*abs(nx) if k==4 else 0);p=np.array([rx*nx,yy,zc+rz*nz]);n=unit((nx,.07,nz));a.append((p,n,w));b.append((p-n*.012,-n,w))
  rows.append(a);inner.append(b)
 def tri(vs,outer=True):
  v=view(np.mean([r[1]for r in vs],0));ids=[m.vert(p,n,w,'cloth',body_uv(m.a,v,p) if outer else None)for p,n,w in vs];m.tri(*ids)
 for k in range(4):
  for i in range(seg):
   ii=(i+1)%seg;tri([rows[k][i],rows[k][ii],rows[k+1][ii]]);tri([rows[k][i],rows[k+1][ii],rows[k+1][i]])
   tri([inner[k][ii],inner[k][i],inner[k+1][ii]],False);tri([inner[k][i],inner[k+1][i],inner[k+1][ii]],False)
 for k in [0,-1]:
  for i in range(seg):
   ii=(i+1)%seg;tri([rows[k][i],inner[k][i],inner[k][ii]],False);tri([rows[k][i],inner[k][ii],rows[k][ii]],False)
 m.mark('skirt_gold_hem')
 p=[x[0] for x in rows[-1]];w=[x[2]for x in rows[-1]];m.tube(p+[p[0]],[.006]*(seg+1),w+[w[0]],'gold',5)
 # Separate solid navy tabard, tapers to the source central point; gold seams.
 for d,s in [(1,'f'),(-1,'b')]:
  m.mark('navy_tabard')
  ys=[1.24,1.09,.96,.83,.72];xs=[.060,.075,.083,.074,.001];zs=[.216,.226,.224,.200,.181];ws=[blend((P,.9),(B[f'tab_{s}_1'],.1)),blend((P,.4),(B[f'tab_{s}_1'],.6)),B[f'tab_{s}_2'],B[f'tab_{s}_3'],B[f'tab_{s}_3']]
  rr=[];inn=[]
  for k,(y,x,z,w)in enumerate(zip(ys,xs,zs,ws)):
   row=[];ir=[]
   for i in range(5):
    xx=x*(i/2-1);p=(xx,y,d*z+.011);n=(0,0,d);v=0 if d==1 else 2;ux=(300 if d==1 else 1240)+xx*380;uy=np.interp(y,[.72,1.24],[718,412]);row.append(m.vert(p,n,w,'navy',m.a.pixel('body'+str(v),ux,uy)));ir.append(m.vert((xx,y,d*z+.011-d*.009),(0,0,-d),w,'navy'))
   rr.append(row);inn.append(ir)
  for k in range(4):
   for i in range(4):m.quad(rr[k][i],rr[k][i+1],rr[k+1][i+1],rr[k+1][i]);m.quad(inn[k][i+1],inn[k][i],inn[k+1][i],inn[k+1][i+1])
   for i in [0,4]:m.quad(rr[k][i],inn[k][i],inn[k+1][i],rr[k+1][i])
  for k in [0,-1]:
   for i in range(4):m.quad(rr[k][i],inn[k][i],inn[k][i+1],rr[k][i+1])
  m.mark('tabard_trim')
  for i in [0,4]:m.tube([m.p[r[i]] for r in rr],[.006]*len(rr),ws,'gold',5)
def armor(m,B,pos):
 # Rounded flared pauldron shells and attached arm bracers. Full smooth volumes.
 for s,sgn in [('l',1),('r',-1)]:
  A=pos['upperarm_'+s];E=pos['lowerarm_'+s];H=pos['hand_'+s];d=unit(E-A);U=B['upperarm_'+s];C=B['clavicle_'+s]
  for k in range(2):
   m.mark('pauldrons');c=A+d*(.045+k*.095)+np.array([sgn*.035,.035-k*.008,.01]);x,y,z=c
   # Layered ovoid armor with rounded outer edge and complete underside.
   rx=.160-k*.015;ry=.130-k*.013;rz=.157-k*.014
   def uv(p):
    v=0 if p[2]>=z else 2;return body_uv(m.a,v,p)
   m.ellipsoid(c,(rx,ry,rz),U,'metal',16,9,uvfun=uv)
   m.mark('pauldron_edge');pts=[(x+rx*math.sin(t),y-.060-k*.008,z+rz*math.cos(t))for t in np.linspace(0,TAU,13)]
   m.tube(pts,[.009]*len(pts),U,'gold',4)
  m.mark('bracer');F=unit(H-E);m.tube([E+F*.032,E+.34*(H-E),E+.70*(H-E),H-F*.015],[.075,.067,.052,.049],B['lowerarm_'+s],'metal2',14,1.05)
  for t,rr in [(.12,.073),(.89,.053)]:
   c=E+t*(H-E);m.tube([c-F*.007,c+F*.007],[rr,rr],B['lowerarm_'+s],'gold',12,1.08)
  m.mark('tassets')
  for side in [-1,1]:
   z=side*.177+.025;pts=[(sgn*.045,1.25,z),(sgn*.177,1.26,z*.85),(sgn*.246,1.10,z*.80),(sgn*.220,1.065,z),(sgn*.078,1.11,z*1.03)]
   m.sculpt_plate(pts,blend((B['pelvis'],.72),(B['thigh_'+s],.28)),'metal','gold',.018,(sgn*.3,.12,side),.016,.07)
 m.mark('belt');closed_rings(m,[(1.245,.202,.185,.026),(1.285,.204,.184,.026),(1.325,.202,.181,.026)],B['pelvis'],'leather',24)
 m.mark('buckle');m.panel([(-.049,1.32,.221),(.049,1.32,.221),(.049,1.25,.221),(-.049,1.25,.221)],B['pelvis'],'leather','gold',.012,(0,0,1),.12)
 # Existing exact 75-source collar geometry retained; no opaque extra neck cylinder.
def hair(m,B):
 H=B['head'];m.mark('source_hair_qem');d=np.load(R/'hair_decimated.npz');P,N,F=d['p'],d['n'],d['f'];P=P.copy()
 # Small nape extension of existing source sculpted locks, not a new box shell.
 back=(P[:,2]<.025)&(P[:,1]<2.13);P[back,1]-=.025*np.clip((2.13-P[back,1])/.11,0,1)
 ids=[m.vert(p,n,H,'hair')for p,n in zip(P,N)]
 for a,b,c in F:m.tri(ids[a],ids[b],ids[c])
 # Three tapered nape strands, continuous to the underlying approved hair shape.
 m.mark('source_nape_locks')
 for x in [-.067,0,.067]:
  pts=[(x*.72,2.145,-.075),(x*.87,2.121,-.093),(x,2.084,-.106),(x*.96,2.045,-.100),(x*.92,2.008,-.088),(x*.78,1.972,-.068)]
  m.tube(pts,[.016,.019,.021,.018,.011,.0015],H,'hair',6,.80)
def hammer(m,B,P,F,lf,pos):
 # Fictional prop visual only: exact existing right palm grip center and long axis.
 old=P[np.unique(F[lf==0])];center=old.mean(0);_,_,v=np.linalg.svd(old-center,full_matrices=False);D=v[0]*np.sign(v[0,2]);D=unit(D+np.array([-.45,.036,-.019]));H=pos['hand_r'];origin=H+np.clip((center-H)@D,-.04,.04)*D+np.array([0,-.02,.035]);A=unit(np.cross(D,[0,1,0]));Y=unit(np.cross(A,D));hand=B['hand_r']
 def point(z,x=0,y=0):return origin+D*z+A*x+Y*y
 m.mark('hammer_handle');m.tube([point(-.29),point(-.25),point(-.09),point(.09),point(.26),point(.34),point(.38)],[.037,.030,.031,.031,.031,.040,.039],hand,'leather',14)
 for z,r in [(-.29,.047),(-.25,.043),(.29,.043),(.345,.047),(.38,.057)]:
  m.tube([point(z-.018),point(z+.018)],[r,r],hand,'gold',14)
 # Bevel head, source directly mapped onto broad/end faces.
 m.mark('hammer_head');z0=.38;z1=.63;hw=.175;hh=.095
 for axis,sgn in [(0,-1),(0,1),(1,-1),(1,1)]:
  if axis==0:
   pts=[point(z0,sgn*hw,-hh),point(z0,sgn*hw,hh),point(z1,sgn*hw,hh),point(z1,sgn*hw,-hh)];n=sgn*A;chart='prop1'
  else:
   pts=[point(z0,-hw,sgn*hh),point(z0,hw,sgn*hh),point(z1,hw,sgn*hh),point(z1,-hw,sgn*hh)];n=sgn*Y;chart='prop0'
  def uv(p):
   q=p-origin;zz=q@D;xx=q@(Y if axis==0 else A);return m.a.pixel(chart,(1061 if axis==0 else 495)+xx/(hh if axis==0 else hw)*(92 if axis==0 else 165),300-(zz-z0)/(z1-z0)*255)
  # Thin perimeter bevel bands and solid face using exact source atlas.
  p=np.array(pts);c=p.mean(0);inner=c+(p-c)*.90+n*.008
  r=[m.vert(q,n,hand,'metal',uv(q))for q in inner];o=[m.vert(q,n,hand,'gold')for q in pts];m.quad(*r)
  for i in range(4):q=(i+1)%4;m.quad(o[i],o[q],r[q],r[i])
 for z,sgn in [(z0,-1),(z1,1)]:
  ids=[m.vert(point(z,x,y),sgn*D,hand,'gold')for x,y in [(-hw,-hh),(hw,-hh),(hw,hh),(-hw,hh)]];m.quad(*ids)
 return origin,D
def main():
 j,b=read_glb(src('sword.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']}
 assert len(B)==75
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas());cache={}
 keep=set(lf)-{0,7,10,11,13,17,23,24,25,26,28,29,31,34,35,36,37,38,42}
 for i,tri in enumerate(F):
  k=int(lf[i])
  if k not in keep:continue
  vv=view(N[tri].mean(0));ids=[];tag='face' if k in [15,19,20,21,33,40] else 'hair_core' if k==13 else 'hands' if k in (1,45) else 'boots' if k in (3,4,43,44) else 'body';m.mark(tag)
  for ii in tri:
   key=(int(ii),k,vv)
   if key not in cache:
    p=P[ii];n=N[ii]
    if tag=='face':uv=head_uv(m.a,vv,p);mat='skin'
    elif tag=='hair_core':uv=head_uv(m.a,vv,p);mat='hair'
    elif tag=='hands':uv=m.a.sample('glove',p);mat='glove'
    elif tag=='boots':uv=m.a.sample('leather',p);mat='leather'
    elif k in (2,41):mat='cloth';uv=m.a.sample('cloth',p)
    elif k in (5,39):mat='metal2';uv=body_uv(m.a,vv,p)
    elif k==8:mat='cloth';uv=m.a.sample('cloth',p)
    else:mat='metal';uv=body_uv(m.a,vv,p)
    cache[key]=m.vert(p,n,(J[ii],W[ii]),mat,uv)
   ids.append(cache[key])
  m.tri(*ids)
 skirt(m,B);armor(m,B,pos);hair(m,B);origin,D=hammer(m,B,P,F,lf,pos)
 p,n,uv,J,W,f,tags=m.final();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True)
 assert len(f)<=16000,len(f)
 z={k:copy.deepcopy(j[k])for k in ['asset','scene','scenes','nodes','skins']};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'paladin_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'paladin_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'paladin_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.72}}]
 # Exact rest/IBM. New role motion curves use exact original human source heavy family;
 # current 75 rig locomotion lower body retained; upper guard stabilized for walk/run.
 h,hb=read_glb(src('human_m.glb'));hn={q['name']:i for i,q in enumerate(h['nodes'])};nm={q['name']:i for i,q in enumerate(j['nodes'])};jn=j['skins'][0]['joints']
 def get(JJ,BB,name):
  A=next(a for a in JJ['animations']if a['name']==name);D={}
  for c in A['channels']:
   s=A['samplers'][c['sampler']];t=access(JJ,BB,s['input']).ravel();x=access(JJ,BB,s['output']);k=c['target']['path'];D[JJ['nodes'][c['target']['node']]['name'],k]=(t,x,Slerp(t,Rot.from_quat(x))if k=='rotation'and len(t)>1 else None)
  return D,max(float(a[0][-1])for a in D.values())
 def at(d,key,t,x):
  if key not in d:return np.asarray(x,float)
  ts,v,s=d[key];t=np.clip(t,ts[0],ts[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,ts,v[:,k])for k in range(v.shape[1])])
 guard,gd=get(h,hb,'heavy_guard');source_map={'idle':'heavy_guard','walk':'walk','run':'run','attack':'heavy_1','block':'block','hit':'hit','death':'die_back'}
 parent={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 tags=np.asarray(tags);propidx=np.unique(f[np.char.startswith(tags.astype(str),'hammer')]);bodyidx=np.setdiff1d(np.arange(len(p)),propidx);footidx=np.flatnonzero(np.isin(J[:,0],[B['foot_l'],B['foot_r'],B['ball_l'],B['ball_r']]));handr=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_r')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));handr=np.setdiff1d(handr,propidx);handl=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_l')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));grip=propidx[np.abs((p[propidx]-origin)@D)<.12];H=np.c_[p,np.ones(len(p))]
 def deform(qs,trans):
  G={}
  def f0(i):
   if i not in G:
    no=j['nodes'][i];m=np.eye(4);m[:3,:3]=Rot.from_quat(qs.get(i,no.get('rotation',[0,0,0,1]))).as_matrix()*np.array(no.get('scale',[1,1,1]));m[:3,3]=trans.get(i,no.get('translation',[0,0,0]));G[i]=(f0(parent[i])if i in parent else np.eye(4))@m
   return G[i]
  M=np.stack([f0(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],H)[:,:3]
 results={}
 for name,sn in source_map.items():
  d,dur=get(h,hb,sn);base,bd=get(j,b,name);T=np.linspace(0,dur,int(round(dur*30))+1,dtype=np.float32);rot={i:[]for i in jn};pt=[];rows=[]
  for tt in T:
   qs={};trans={}
   for i in jn:
    n0=j['nodes'][i]['name'];default=j['nodes'][i].get('rotation',[0,0,0,1]);upper=any(x in n0 for x in ('arm','hand','clavicle','elbow','wrist','shoulder','forearm'))
    if name in ('walk','run'):
     # Source 75-rig locomotion lower motion; guard upper role (no free-swing hammer).
     qq=at(guard,(n0,'rotation'),.32,default)if upper and (n0,'rotation') in guard else at(base,(n0,'rotation'),float(tt)/dur*bd,default)
    elif name=='block' and upper:
     # Source generic block releases hand by >1m; heavy guard upper fixed while lower block reacts.
     qq=at(guard,(n0,'rotation'),.32,default)if (n0,'rotation')in guard else at(base,(n0,'rotation'),float(tt)/dur*bd,default)
    elif (n0,'rotation')in d:qq=at(d,(n0,'rotation'),tt,default)
    else:qq=at(base,(n0,'rotation'),float(tt)/dur*bd,default)
    qs[i]=qq
   pe=nm['pelvis'];p0=np.array(j['nodes'][pe]['translation']);hp=np.array(h['nodes'][hn['pelvis']]['translation'])
   if name in ('walk','run'):p1=at(base,('pelvis','translation'),float(tt)/dur*bd,p0)
   else:p1=p0+(at(d,('pelvis','translation'),tt,hp)-hp)*1.18
   trans[pe]=p1;pp=deform(qs,trans);dy=.004-pp[bodyidx,1].min();p1[1]+=dy/float(j['nodes'][0].get('scale',[1,1,1])[1]);trans[pe]=p1;pp=deform(qs,trans)
   for i in jn:rot[i].append(qs[i])
   pt.append(p1)
   rows.append({'t':float(tt),'body_min_mm':float(pp[bodyidx,1].min()*1000),'feet_min_mm':float(pp[footidx,1].min()*1000),'prop_min_mm':float(pp[propidx,1].min()*1000),'primary_grip_nearest_mm':float(cKDTree(pp[handr]).query(pp[grip])[0].min()*1000),'offhand_grip_nearest_mm':float(cKDTree(pp[handl]).query(pp[grip])[0].min()*1000),'prop_body_nearest_mm':float(cKDTree(pp[np.setdiff1d(bodyidx,np.r_[handr,handl])]).query(pp[propidx])[0].min()*1000)})
  A={'name':name,'channels':[],'samplers':[]};ti=w.arr(T,'SCALAR',limits=True)
  def ch(i,k,x,typ):
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':i,'path':k}});A['samplers'].append({'input':ti,'output':w.arr(x,typ),'interpolation':'LINEAR'})
  for i in jn:ch(i,'rotation',np.asarray(rot[i],np.float32),'VEC4')
  ch(nm['pelvis'],'translation',np.asarray(pt,np.float32),'VEC3');w.j['animations'].append(A)
  results[name]={'source':sn,'duration':dur,'samples':rows,'min_foot_mm':min(x['feet_min_mm']for x in rows),'min_prop_mm':min(x['prop_min_mm']for x in rows),'max_primary_nearest_mm':max(x['primary_grip_nearest_mm']for x in rows),'max_offhand_nearest_mm':max(x['offhand_grip_nearest_mm']for x in rows)}
  print(name,{k:v for k,v in results[name].items()if k!='samples'},flush=True)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'paladin.glb');(out/'paladin_source_atlas.png').write_bytes(m.a.bytes())
 # Verify old node descriptors and exact inverse bind data independently.
 zz,bb=read_glb((out/'paladin.glb').read_bytes());assert zz['nodes']==j['nodes'] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'correction':'one bounded V2: normalized weld-degenerate filter, exact source hair QEM 1259tri and nape locks, actual gold/hair/leather source swatches, remove opaque added collar while retaining original collar, hammer axis shifted outward around source grip, tabard closer to closed skirt','source_git':SRC,'candidate_sha256':hashlib.sha256((out/'paladin.glb').read_bytes()).hexdigest(),'candidate_git':sha_git((out/'paladin.glb').read_bytes()),'triangles':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'original_75_nodes_and_inverse_bind_exact':True,'atlas':2048,'motion':results,'limitations':'Source heavy rotations transferred; current 75 lower locomotion with heavy guard upper; block uses generic lower + stable guard upper, not exact source-only full-body. Nearest vertex metric proxy not signed clearance. Game review only; no automatic approval.'}
 (out/'paladin_receipt.json').write_text(json.dumps(receipt,indent=2))
if __name__=='__main__':main()
