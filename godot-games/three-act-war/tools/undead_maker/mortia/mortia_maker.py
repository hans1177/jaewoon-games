"""Mortia female undead queen BODY + source scepter review only. Director owns head."""
from pathlib import Path
import sys,copy,io,json,math,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_erosion,distance_transform_edt
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
from scipy.optimize import minimize
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'));sys.path.insert(0,str(R.parent))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
SRC={'body.png':'f588afc84bf8234bd6f72cda667af12d05578708','head.png':'50ff695d57eb8fb4d811941340e99c499870368b','funerary_scepter.png':'c2d80703b9836d266d21f83614751267041d1465','human_f.glb':'2b7e3ff5c5d743969c423d7745b479117c9f2201'}
TAU=math.tau
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(35,46,50));self.charts={};self.mask_counts={}
  B=Image.open(io.BytesIO(src('body.png'))).convert('RGB');P=Image.open(io.BytesIO(src('funerary_scepter.png'))).convert('RGB')
  # Visible source torso front/rear only; rear upper area hidden by hair uses
  # semantic dark cloth from source, never project hair/background onto armor.
  self.add('chest0',B,(231,144,370,383),(0,0,390,610),[(260,144),(339,144),(362,174),(366,218),(366,250),(355,268),(349,315),(359,352),(303,383),(244,356),(251,313),(239,268),(234,241),(237,190)])
  self.add('chest2',B,(1175,253,1308,374),(398,0,390,470),[(1183,260),(1241,255),(1303,260),(1296,290),(1294,329),(1306,347),(1242,372),(1178,352),(1185,325),(1185,289)])
  self.add('coat0l',B,(157,375,249,742),(796,0,300,790),[(215,376),(247,381),(240,494),(239,642),(225,707),(209,739),(159,691),(176,624),(185,566),(190,533),(186,510),(201,449)])
  self.add('coat0r',B,(351,375,437,743),(1104,0,300,790),[(352,377),(383,377),(398,431),(411,498),(406,532),(416,580),(424,630),(436,690),(416,739),(365,707),(359,642),(357,494)])
  self.add('coat2l',B,(1100,364,1227,744),(1412,0,308,790),[(1162,365),(1224,369),(1221,536),(1216,650),(1225,707),(1172,734),(1152,742),(1103,693),(1124,603),(1135,548),(1139,509),(1153,435)])
  self.add('coat2r',B,(1253,364,1377,744),(1728,0,310,790),[(1258,369),(1318,364),(1331,435),(1346,511),(1349,549),(1360,601),(1375,692),(1328,741),(1304,735),(1255,708),(1260,650)])
  self.add('tab0',B,(270,356,333,511),(0,618,256,390),[(300,357),(332,376),(330,480),(303,510),(272,481),(272,378)])
  self.add('tab2',B,(1209,349,1276,491),(264,618,256,390),[(1243,350),(1274,373),(1274,457),(1242,489),(1210,457),(1211,373)])
  self.add('shoulder',B,(180,168,241,253),(528,478,260,370),[(223,168),(240,174),(238,210),(219,226),(218,247),(184,252),(181,229),(191,195)])
  self.add('shoulder_side',B,(707,162,789,253),(796,798,300,340),[(746,163),(777,172),(788,198),(781,229),(751,252),(721,237),(707,210),(721,182)])
  self.add('bracer',B,(91,318,158,438),(1104,798,300,360),[(142,318),(157,345),(145,367),(123,417),(107,432),(91,437),(96,409),(118,359)])
  self.add('greave',B,(198,757,261,905),(1412,798,308,460),[(230,758),(259,783),(249,827),(245,885),(237,904),(208,897),(203,861),(198,782)])
  self.add('staff0',P,(448,26,575,999),(1728,798,310,1242),[(498,27),(490,60),(453,94),(450,124),(458,159),(478,178),(493,195),(492,224),(497,721),(491,742),(495,906),(485,931),(497,955),(500,973),(512,997),(524,974),(527,955),(539,932),(527,907),(531,742),(525,722),(530,224),(531,195),(548,176),(569,148),(573,122),(566,89),(531,60),(526,27),(516,64),(513,58),(509,65)])
  self.add('staff1',P,(986,26,1064,999),(1412,1266,308,774),[(1019,27),(1037,50),(1058,86),(1060,121),(1050,156),(1037,178),(1039,208),(1036,720),(1044,741),(1040,903),(1054,931),(1039,958),(1037,978),(1025,997),(1014,978),(1011,958),(997,934),(1006,907),(1005,741),(997,721),(1009,209),(1006,178),(987,164),(987,145),(1002,100)])
  sw=[('metal',B,(280,305,298,320)),('metal2',B,(320,302,341,323)),('cloth',B,(175,290,193,323)),('teal',B,(199,548,212,578)),('trim',B,(240,591,246,610)),('leather',B,(85,467,96,480)),('pants',B,(255,553,277,580)),('skin',B,(281,105,292,115)),('dark',B,(213,949,232,961)),('boots',B,(215,905,234,925)),('gem',P,(503,91,522,112)),('gem_teal',P,(507,158,516,168)),('wood',P,(500,350,521,378)),('staffsilver',P,(494,204,528,221)),('edge',B,(224,818,231,834)),('eye',B,(276,79,285,84))]
  for i,(k,im,box) in enumerate(sw):self.add(k,im,box,((i%8)*174,1168+(i//8)*172,168,166))
 def add(self,k,im,box,rect,poly=None):
  a=np.array(im.crop(box));mask=np.ones(a.shape[:2],bool)
  if poly:
   p=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(p).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(p),iterations=2)
   # Source sheet neutral background ~174 gray: exclude near-background pixels before inward nearest-fill.
   rgb=a.astype(float);lum=rgb.mean(2);chroma=rgb.max(2)-rgb.min(2);bg=(lum>155)&(lum<190)&(chroma<7);mask &= ~bg
   assert mask.sum()>20,k
   _,q=distance_transform_edt(~mask,return_indices=True);a=a[q[0],q[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.charts[k]=(box,rect);self.mask_counts[k]=int(mask.sum())
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.008,.992))/2048,(y+h*np.clip(v,.008,.992))/2048)
 def pixel(self,k,x,y):
  (a,b,c,d),_=self.charts[k];return self.uv(k,(x-a)/(c-a),(y-b)/(d-b))
 def sample(self,k,p):return self.uv(k,.18+.64*((p[0]*2+p[2])%1),.18+.64*((p[1]*2+p[2])%1))
 def bytes(self):
  out=io.BytesIO();self.img.save(out,format='PNG',optimize=True);return out.getvalue()
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[];self.mats=[]
 def vert(self,p,n,bone,mat='metal',uv=None):i=super().vert(p,n,bone,mat,uv);self.mats.append(mat);return i
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def final(self):
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);u=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=np.array(self.f,np.uint32);tags=np.array(self.tags)
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>1e-9);turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags,int((~ok).sum())
def photo_y(y):return float(np.interp(y,[0,.12,.35,.45,.65,.83,.96,1.05,1.18,1.28,1.36,1.605],[980,910,770,708,622,511,416,350,270,190,145,20]))
def project(m,start,choose):
 # Per-face chart split, exact source pixels inside semantic masks only.
 for fi in range(start,len(m.f)):
  t=m.f[fi];n=np.mean([m.n[q]for q in t],0);c=np.mean([m.p[q]for q in t],0);k,func=choose(n,c)
  if k is None:continue
  m.f[fi]=tuple(m.vert(m.p[q],m.n[q],(m.j[q],m.w[q]),m.mats[q],func(m.p[q]))for q in t)
def torso(m,B):
 P=B['pelvis'];S=B['spine_03'];N=B['neck_01']
 # fitted closed armor torso. Female source waist/pelvis from exact 69 anchor.
 m.mark('torso_armor');st=len(m.f)
 m.loft([(.865,0,.022,.126,.094),(.947,0,.022,.113,.083),(1.025,0,.025,.103,.083),(1.105,0,.022,.130,.115),(1.19,0,.031,.146,.128),(1.265,0,.020,.136,.100),(1.33,0,.005,.083,.079)],S,'metal',24)
 def chc(n,c):
  if abs(n[0])>abs(n[2])*1.1:return None,None
  if n[2]>=0:return 'chest0',lambda p:m.a.pixel('chest0',300+600*p[0],photo_y(p[1]))
  if c[1]<1.205:return 'chest2',lambda p:m.a.pixel('chest2',1240-600*p[0],photo_y(p[1]))
  return None,None
 project(m,st,chc)
 # fitted neck collar hollow with source silver edge; no added bulky opaque neck.
 m.mark('collar');m.weighted_collar([(1.29,0,.006,.073,.071,.13,.018),(1.335,0,.002,.060,.063,.42,.017),(1.365,0,.001,.050,.056,.70,.016)],S,N,'metal2',20,.008)
 m.mark('collar_trim');pts=[(.052*math.cos(t),1.364-.016*math.sin(t),.001+.058*math.sin(t))for t in np.linspace(0,TAU,25)];m.tube(pts,[.004]*len(pts),N,'trim',5)
 # edge band high waist and small source violet abdominal jewel, physically mounted.
 m.mark('waist_root');m.loft([(.865,0,.023,.129,.100),(.902,0,.023,.132,.106),(.936,0,.023,.124,.099)],P,'metal2',20)
 m.mark('waist_trim');pts=[(.129*math.sin(t),.912,.023+.104*math.cos(t))for t in np.linspace(0,TAU,25)];m.tube(pts,[.005]*len(pts),P,'trim',5)
 # Source front abdominal gemstone low relief—not detached outside torso.
 m.mark('gem');m.sculpt_plate([(0,1.133,.145),(.021,1.107,.151),(0,1.077,.145),(-.021,1.107,.151)],S,'gem','trim',.012,(0,0,1),.010,.12)
def coat(m,B):
 P=B['pelvis'];S=B['spine_03']
 # Two separate 13mm closed wrap coat tails, source open split front/rear,
 # each attached high to torso and weighted into its own thigh. No extra rig.
 for side,sg in [('l',1),('r',-1)]:
  T=B['thigh_'+side];rows=[];inn=[];m.mark('closed_coat')
  for k,(y,rx,rz,z)in enumerate([(1.010,.116,.094,.022),(.930,.138,.111,.021),(.810,.174,.128,.022),(.665,.186,.128,.021),(.535,.207,.117,.018),(.438,.225,.103,.014)]):
   w=blend((S,max(0,.40-k*.10)),(P,max(.18,.60-k*.12)),(T,min(.82,k*.20)))
   rr=[];ii=[]
   for t in np.linspace(.24,math.pi-.25,13):
    nx=sg*math.sin(t);nz=math.cos(t);yy=y+(.065*abs(nz)**1.6 if k>=4 else .018*abs(nz));p=np.array([rx*nx,yy,z+rz*nz]);n=unit((nx,.11,nz));rr.append((p,n,w));ii.append((p-n*.013,-n,w))
   rows.append(rr);inn.append(ii)
  def emit(vs,outer=True):
   n=np.mean([x[1]for x in vs],0);c=np.mean([x[0]for x in vs],0);chart=None
   if outer and abs(n[2])>=abs(n[0])*.75:
    v=0 if n[2]>=0 else 2;left=c[0]<0;chart=('coat0l' if left else 'coat0r')if v==0 else ('coat2r'if left else 'coat2l')
   ids=[]
   for p,n,w in vs:
    uv=None if chart is None else m.a.pixel(chart,(300+600*p[0])if chart.startswith('coat0')else(1240-600*p[0]),photo_y(p[1]))
    ids.append(m.vert(p,n,w,'teal',uv))
   m.tri(*ids)
  for k in range(5):
   for i in range(12):
    j=i+1;emit([rows[k][i],rows[k][j],rows[k+1][j]]);emit([rows[k][i],rows[k+1][j],rows[k+1][i]]);emit([inn[k][j],inn[k][i],inn[k+1][j]],False);emit([inn[k][i],inn[k+1][i],inn[k+1][j]],False)
   for i in [0,12]:emit([rows[k][i],inn[k][i],inn[k+1][i]],False);emit([rows[k][i],inn[k+1][i],rows[k+1][i]],False)
  for k in [0,-1]:
   for i in range(12):emit([rows[k][i],inn[k][i],inn[k][i+1]],False);emit([rows[k][i],inn[k][i+1],rows[k][i+1]],False)
  m.mark('coat_silver_edges')
  for i in [0,12]:m.tube([r[i][0] for r in rows],[.0045]*len(rows),[r[i][2]for r in rows],'trim',5)
  m.tube([r[0]for r in rows[-1]],[.0045]*13,[r[2]for r in rows[-1]],'trim',5)
  # Short fitted dual side hip plate and violet source inset, rigid root follows belt.
  m.mark('hip_armor');pts=[(sg*.048,.968,.126),(sg*.125,.988,.111),(sg*.185,.878,.095),(sg*.162,.843,.117),(sg*.072,.883,.143)]
  wt=blend((P,.7),(S,.30));m.sculpt_plate(pts,wt,'metal','trim',.013,(sg*.28,.11,1),.012,.10)
  m.sculpt_plate([(sg*.105,.944,.139),(sg*.12,.924,.143),(sg*.107,.902,.137),(sg*.092,.923,.143)],wt,'gem','trim',.008,(0,0,1),.006,.14)
 # Short central engraved tabard front/rear (separate from long coat tails)
 for d in [1,-1]:
  m.mark('central_tabard');ps=[(-.048,.974,d*.129+.023),(.048,.974,d*.129+.023),(.047,.844,d*.145+.020),(.038,.786,d*.147+.022),(0,.742,d*.145+.022),(-.038,.786,d*.147+.022),(-.047,.844,d*.145+.020)];z='tab0'if d==1 else 'tab2';bone=blend((P,.85),(S,.15));st=len(m.f);m.sculpt_plate(ps,bone,'metal2','trim',.013,(0,0,d),.009,.08)
  # Source engraving only on front/rear facing tabard surface.
  project(m,st,lambda n,c:(z,lambda p:m.a.pixel(z,(300+600*p[0])if d==1 else(1240-600*p[0]),photo_y(p[1])))if n[2]*d>.7 else(None,None))
def limbs(m,B,pos):
 for side,s in [('l',1),('r',-1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];Th=B['thigh_'+side];Ca=B['calf_'+side];Ft=B['foot_'+side]
  m.mark('sleeves');m.tube([A,A+(E-A)*.45,E],[.063,.052,.043],[U,U,L],'cloth',12,1.04);m.tube([E,E+(H-E)*.50,H],[.046,.039,.027],[L,L,B['hand_'+side]],'cloth',12,1.01)
  m.mark('trousers');m.tube([T,T+(K-T)*.40,T+(K-T)*.78,K],[.084,.073,.054,.048],[Th,Th,Th,Ca],'pants',12,1.0);m.tube([K,K+(F-K)*.42,F],[.047,.055,.032],[Ca,Ca,Ft],'pants',12,1.02)
  # Anatomically compact shoulders matching actual source, two enclosed layers.
  d=unit(E-A)
  for k in [0,1]:
   m.mark('shoulders');c=A+d*(.028+k*.052)+np.array([s*.015,.018-k*.005,.005]);st=len(m.f);m.ellipsoid(c,(.067-k*.009,.061-k*.010,.070-k*.009),U,'metal2',12,7)
   def selector(n,p):
    if abs(n[0])>abs(n[2])*1.1:return 'shoulder_side',lambda q:m.a.pixel('shoulder_side',748+520*(q[2]-c[2]),206-560*(q[1]-c[1]))
    return 'shoulder',lambda q:m.a.pixel('shoulder',211+560*(q[0]-c[0])*s,209-560*(q[1]-c[1]))
   project(m,st,selector)
   m.mark('shoulder_edge');pts=[(c[0]+(.066-k*.009)*math.sin(t),c[1]-.022,c[2]+(.069-k*.009)*math.cos(t))for t in np.linspace(0,TAU,15)];m.tube(pts,[.004]*len(pts),U,'trim',5)
  m.mark('bracers');v=unit(H-E);st=len(m.f);m.tube([E+v*.024,E+(H-E)*.40,E+(H-E)*.73,H-v*.012],[.051,.046,.032,.031],L,'metal',14,1.08)
  project(m,st,lambda n,p:('bracer',lambda q:m.a.pixel('bracer',125+370*(q[2]-E[2]),318+120*np.clip(np.dot(q-E,v)/np.linalg.norm(H-E),0,1)))if n[2]>=0 else(None,None))
  m.mark('bracer_edge')
  for t,rr in [(.12,.050),(.91,.033)]:
   c=E+t*(H-E);m.tube([c-v*.005,c+v*.005],[rr,rr],L,'trim',12)
  # Fitted dark knee-high greaves. Narrow boot soles, toe not a bun.
  m.mark('greaves');st=len(m.f);d=unit(K-F);m.tube([F+d*.13,F+d*.36,F+d*.70,F+d*.91],[.042,.055,.060,.050],Ca,'boots',14,1.02)
  project(m,st,lambda n,p:('greave',lambda q:m.a.pixel('greave',230+520*(q[0]-F[0]),904-147*np.clip(np.dot(q-F,d)/np.linalg.norm(K-F),0,1)))if n[2]>=0 else(None,None))
  m.mark('greave_edge');c=K-d*.018;m.tube([c-d*.004,c+d*.004],[.051,.051],Ca,'trim',12)
  m.mark('boots');x,y,z=F;m.loft([(.004,x,z+.059,.049,.093),(.018,x,z+.060,.052,.098),(.045,x,z+.060,.051,.096),(.079,x,z+.035,.045,.072),(.115,x,z+.005,.034,.043)],Ft,'boots',12)
  m.mark('boot_sole');m.loft([(.003,x,z+.059,.050,.094),(.014,x,z+.060,.053,.100)],Ft,'dark',12)
def get_tracks(j,b,name):
 A=next(a for a in j['animations']if a['name']==name);D={}
 for c in A['channels']:
  s=A['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();x=access(j,b,s['output']);k=c['target']['path'];D[c['target']['node'],k]=(t,x,Slerp(t,Rotation.from_quat(x))if k=='rotation'and len(t)>1 else None)
 return A,D,max(float(a[0][-1])for a in D.values())
def at(d,key,t,x):
 if key not in d:return np.asarray(x,float)
 ts,v,s=d[key];t=np.clip(t,ts[0],ts[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,ts,v[:,k])for k in range(v.shape[1])])
def grip(j,b,B,pos):
 H=pos['hand_r'];K=np.mean([pos[f+'_01_r']for f in ['index','middle','ring','pinky']],0);axis=unit(pos['index_01_r']-pos['pinky_01_r']);v=unit(K-H);n=unit(np.cross(axis,v));cen=K+n*.029-v*.012;rad=.017
 nm={n['name']:i for i,n in enumerate(j['nodes'][:70])};extra={};receipt={}
 for finger in ['index','middle','ring','pinky']:
  pts=np.array([pos[finger+'_%02d_r'%i]for i in range(1,4)]);seg=np.array([pts[1]-pts[0],pts[2]-pts[1],(pts[2]-pts[1])*.83])
  def path(ang):
   pp=[pts[0]];cur=np.eye(3)
   for i in range(3):cur=cur@Rotation.from_rotvec(axis*np.deg2rad(ang[i])).as_matrix();pp.append(pp[-1]+cur@seg[i])
   return np.array(pp)
  def dr(p):
   z=p-cen;return np.linalg.norm(z-(z@axis)[:,None]*axis,axis=1)
  def loss(ang):
   pp=path(ang);s=np.vstack([pp[:-1]*(1-q)+pp[1:]*q for q in np.linspace(.15,1,5)]);d=dr(s);target=rad+.008
   return np.sum(np.maximum(0,target-d)**2*9)+np.sum((dr(pp[1:])-target)**2)+1e-8*np.sum((ang-np.array([35,60,30]))**2)
  res=minimize(loss,[35,60,30],bounds=[(0,75),(0,90),(0,75)],method='Powell');receipt[finger]={'angles_deg':res.x.tolist(),'joint_axis_mm':(dr(path(res.x))*1000).tolist()}
  for i,t in enumerate(res.x,1):extra[(nm[finger+'_%02d_r'%i],'rotation')]=Rotation.from_rotvec(axis*np.deg2rad(t)).as_quat()
 # Resolve actual source idle staff axis facing in world. UP is wrist knuckle axis.
 A,d,dur=get_tracks(j,b,'idle_pole');parent={c:i for i,n in enumerate(j['nodes'][:70])for c in n.get('children',[])if c<70};G={}
 def f(i):
  if i not in G:
   no=j['nodes'][i];m=np.eye(4);m[:3,:3]=Rotation.from_quat(at(d,(i,'rotation'),dur*.4,no.get('rotation',[0,0,0,1]))).as_matrix();m[:3,3]=at(d,(i,'translation'),dur*.4,no.get('translation',[0,0,0]));G[i]=(f(parent[i])if i in parent else np.eye(4))@m
  return G[i]
 rw=f(nm['hand_r'])[:3,:3]
 if (rw@axis)[1]<0:axis=-axis
 fwd=unit(rw.T@np.array([0,0,1.]));fwd=unit(fwd-axis*(fwd@axis));right=unit(np.cross(axis,fwd));return cen,axis,right,fwd,rad,extra,receipt
def staff(m,B,center,axis,right,front,rad):
 # Source visual-only royal scepter: slender teal/silver shaft, two open leaf
 # prongs enclosing violet gemstone, no skull or added aura. Right grip fixed.
 H=B['hand_r'];length=1.23;scale=length/971;Yg=824
 def P(x,y,z=0):return center+right*((x-512)*scale)+axis*((Yg-y)*scale)+front*z
 m.mark('scepter_shaft')
 # Source leather grip lower, silver cap and dark teal shaft. Use exact prop patch along outer cylinder.
 rr=[]
 for y,r in [(996,.004),(981,.013),(955,.025),(923,.026),(907,.020),(900,.017),(746,.017),(729,.024),(713,.019),(240,.018),(224,.027),(203,.027),(188,.021)]:
  row=[]
  for i in range(12):
   t=TAU*i/12;z=math.sin(t)*r;xx=math.cos(t)*r;p=P(512+xx/scale,y,z);n=unit(right*math.cos(t)+front*math.sin(t));k='staff0'if abs(math.sin(t))>=abs(math.cos(t))else'staff1';u=512+xx/scale if k=='staff0' else 1025+z/scale;row.append((p,n,k,u,y))
  rr.append(row)
 for k in range(len(rr)-1):
  for i in range(12):
   q=(i+1)%12
   for vs in [[rr[k][i],rr[k][q],rr[k+1][q]],[rr[k][i],rr[k+1][q],rr[k+1][i]]]:
    key=vs[0][2];ids=[m.vert(p,n,H,'wood',m.a.pixel(key,(512+((p-center)@right)/scale)if key=='staff0'else(1025+((p-center)@front)/scale),y))for p,n,_,u,y in vs];m.tri(*ids)
 for k in [0,-1]:
  c=m.vert(np.mean([x[0]for x in rr[k]],0),-axis if k==0 else axis,H,'staffsilver')
  for i in range(12):a=rr[k][i];b=rr[k][(i+1)%12];m.tri(c,m.vert(a[0],a[1],H,'staffsilver'),m.vert(b[0],b[1],H,'staffsilver'))
 # physically attached collar, two sweeping open leaf prongs with tapered ends
 m.mark('scepter_crown')
 m.tube([P(512,y)for y in [224,205,190,176]],[.032,.032,.029,.023],H,'staffsilver',12)
 for s in [-1,1]:
  # Source outlines: open outer prongs, curved leaf tips. Both rooted at collar.
  for xys,radii in [
   ([(512+s*13,189),(512+s*31,169),(512+s*50,137),(512+s*56,113),(512+s*49,83),(512+s*32,58),(512+s*13,27)],[.016,.025,.023,.020,.015,.012,.002]),
   ([(512+s*17,175),(512+s*40,150),(512+s*50,126),(512+s*39,105),(512+s*28,72)],[.013,.018,.016,.011,.0015])]:
   m.tube([P(x,y)for x,y in xys],radii,H,'staffsilver',8,.76)
 # Violet faceted gem physically seats on a small source mount, no disconnected float.
 m.mark('scepter_gem')
 top=P(512,57);mid=P(512,101);bot=P(512,143);r=.027;ring=[]
 for i in range(8):
  t=TAU*i/8;ring.append(m.vert(mid+right*(math.cos(t)*r)+front*(math.sin(t)*r*.73),unit(right*math.cos(t)+front*math.sin(t)),H,'gem'))
 a=m.vert(top,axis,H,'gem');b=m.vert(bot,-axis,H,'gem')
 for i in range(8):m.tri(a,ring[i],ring[(i+1)%8]);m.tri(b,ring[(i+1)%8],ring[i])
 m.tube([P(512,145),P(512,161),P(512,178)],[.013,.016,.022],H,'staffsilver',9)
 m.mark('scepter_teal_gem');m.ellipsoid(P(512,161,.022),(.010,.018,.009),H,'gem_teal',8,5)
def main():
 j,b=read_glb(src('human_f.glb'));assert len(j['skins'][0]['joints'])==69;B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']};a=Atlas();m=Tagged(a)
 # Preserve original female hand/wrist mesh positions, normals, weights and source
 # anatomical head placeholder reduced only (no hair/face/coronet generation).
 q=j['meshes'][5]['primitives'][0];at0=q['attributes'];P=access(j,b,at0['POSITION']);N=access(j,b,at0['NORMAL']);J=access(j,b,at0['JOINTS_0']);W=access(j,b,at0['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)]
 hj={i for n,i in B.items()if any(k in n for k in ['hand','thumb','index','middle','ring','pinky','wrist_h','forearm_tw'])};sel=F[np.isin(dom[F],list(hj)).any(1)];m.mark('source_hands');cache={}
 for tri in sel:
  ids=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(P[i],N[i],(J[i],W[i]),'leather')
   ids.append(cache[i])
  m.tri(*ids)
 m.mark('head_placeholder');hd=np.load(R/'input/head_decimated.npz');old=np.load(R/'input/head_native_mesh.npz');near=cKDTree(old['P']).query(hd['P'])[1];ids=[]
 for i,(p,n)in enumerate(zip(hd['P'],hd['N'])):ids.append(m.vert(p,n,(old['J'][near[i]],old['W'][near[i]]),'skin'))
 for x,y,z in hd['F']:m.tri(ids[x],ids[y],ids[z])
 # Original eye shapes, no original or generated hair. Cosmetic head belongs director.
 pr=j['meshes'][6]['primitives'][0];aa=pr['attributes'];p0=access(j,b,aa['POSITION']);n0=access(j,b,aa['NORMAL']);jj=access(j,b,aa['JOINTS_0']);ww=access(j,b,aa['WEIGHTS_0']);ff=access(j,b,pr['indices']).reshape(-1,3);ids=[m.vert(p,n,(q,w),'eye')for p,n,q,w in zip(p0,n0,jj,ww)]
 for x,y,z in ff:m.tri(ids[x],ids[y],ids[z])
 torso(m,B);coat(m,B);limbs(m,B,pos);c,axis,right,front,rad,extra,grec=grip(j,b,B,pos);staff(m,B,c,axis,right,front,rad)
 p,n,uv,J,W,F,tags,bad=m.final();print('TRI',len(F),{x:int((tags==x).sum())for x in sorted(set(tags))},'removed',bad,flush=True);assert len(F)<=16000,len(F)
 # Original 69 rest hierarchy, node descriptors and inverse binds exact. New
 # nonjoint ground parent identity rest; original root children only filtered
 # to remove the unrelated 141 variant mesh objects, no new rig bone.
 nodes=copy.deepcopy(j['nodes'][:70]);nodes[0]['children']=[71];nodes.extend([{'name':'mortia_body','mesh':0,'skin':0},{'name':'mortia_ground_correction','children':[1,70]}]);z={'asset':copy.deepcopy(j['asset']),'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'skins':copy.deepcopy(j['skins']),'buffers':[{'byteLength':0}],'bufferViews':[],'accessors':[],'meshes':[],'images':[],'textures':[],'samplers':[],'materials':[],'animations':[]}
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'mortia_mesh','primitives':[{'attributes':attrs,'indices':w.arr(F.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(a.bytes()),'mimeType':'image/png','name':'mortia_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'mortia_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.72}}]
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);P0=np.c_[p,np.ones(len(p))];jn=j['skins'][0]['joints'];parent={c:i for i,no in enumerate(j['nodes'][:70])for c in no.get('children',[])if c<70}
 propidx=np.unique(F[np.char.startswith(tags.astype(str),'scepter')]);bodyidx=np.setdiff1d(np.arange(len(p)),propidx);footidx=np.unique(F[np.isin(tags,['boots','boot_sole'])]);coatidx=np.unique(F[np.isin(tags,['closed_coat','coat_silver_edges'])]);handr=np.unique(F[tags=='source_hands']);handr=handr[p[handr,0]<0];shaft=propidx[np.abs((p[propidx]-c)@axis)<.10]
 def posed(d,t):
  G={}
  def f(i):
   if i not in G:
    no=j['nodes'][i];q=extra.get((i,'rotation'),at(d,(i,'rotation'),t,no.get('rotation',[0,0,0,1])));mm=np.eye(4);mm[:3,:3]=Rotation.from_quat(q).as_matrix()*np.array(no.get('scale',[1,1,1]));mm[:3,3]=at(d,(i,'translation'),t,no.get('translation',[0,0,0]));G[i]=(f(parent[i])if i in parent else np.eye(4))@mm
   return G[i]
  M=np.stack([f(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],P0)[:,:3],M
 source_map={'idle':'idle_pole','walk':'walk_pole','run':'run_pole','attack':'taunt','hit':'hit','death':'die_back'};report={}
 for name,sn in source_map.items():
  A,d,dur=get_tracks(j,b,sn);A=copy.deepcopy(A);A['name']=name;A['samplers']=[];old=next(x for x in j['animations']if x['name']==sn)
  for s in old['samplers']:
   s=copy.deepcopy(s)
   for k in ['input','output']:
    ac=j['accessors'][s[k]];s[k]=w.arr(access(j,b,s[k]),ac['type'],ac['componentType'],limits='min'in ac)
   A['samplers'].append(s)
  T=np.linspace(0,dur,round(dur*30)+1,dtype=np.float32);ti=w.arr(T,'SCALAR',limits=True);rows=[];offset=[]
  for key,q0 in extra.items():
   if key in d:raise ValueError('unexpected source digit channel')
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':key[0],'path':key[1]}});A['samplers'].append({'input':ti,'output':w.arr(np.tile(q0,(len(T),1)),'VEC4'),'interpolation':'LINEAR'})
  for tt in T:
   pp,M=posed(d,tt);off=.004-float(pp[bodyidx,1].min());offset.append([0,off,0]);pp[:,1]+=off
   rows.append({'t':float(tt),'body_floor_mm':float(pp[bodyidx,1].min()*1000),'feet_floor_mm':float(pp[footidx,1].min()*1000),'coat_floor_mm':float(pp[coatidx,1].min()*1000),'scepter_floor_mm':float(pp[propidx,1].min()*1000),'grip_nearest_mm':float(cKDTree(pp[handr]).query(pp[shaft])[0].min()*1000)})
  A['channels'].append({'sampler':len(A['samplers']),'target':{'node':71,'path':'translation'}});A['samplers'].append({'input':ti,'output':w.arr(np.array(offset,np.float32),'VEC3'),'interpolation':'LINEAR'});w.j['animations'].append(A)
  report[name]={'source':sn,'source_channels':len(old['channels']),'source_keys_exact':True,'added_static_digit_tracks':len(extra),'duration':dur,'samples':rows,'floor_min':min(x['scepter_floor_mm']for x in rows),'max_grip_nearest_mm':max(x['grip_nearest_mm']for x in rows)};print(name,{k:v for k,v in report[name].items()if k!='samples'},flush=True)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'mortia.glb');(out/'mortia_atlas.png').write_bytes(a.bytes());zz,bb=read_glb((out/'mortia.glb').read_bytes());assert zz['nodes'][1:70]==j['nodes'][1:70] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'source_git':SRC,'candidate_git':sha_git((out/'mortia.glb').read_bytes()),'candidate_sha256':hashlib.sha256((out/'mortia.glb').read_bytes()).hexdigest(),'triangles':len(F),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'removed_degenerate':bad,'original_69_nodes_rest_IBM_exact':True,'source_hand_triangles':int((tags=='source_hands').sum()),'head_placeholder_only':True,'atlas':2048,'semantic_mask_pixels':a.mask_counts,'grip':{'center':c.tolist(),'axis':axis.tolist(),'finger':grec,'thumb':'source rest unchanged'},'motion':report,'limitations':'Female source rig and actual original source 39 motion curves exact; static bounded fingers and body-only ground parent added. Attack is source taunt gesture only, not a verified death-effect spell. Source body/gear review only; director owns face/hair/coronet and final motions. Nearest grip metric proxy, not signed collision.'}
 (out/'mortia_receipt.json').write_text(json.dumps(receipt,indent=2));np.savez_compressed(out/'mortia_regions.npz',p=p,f=F,tags=tags,bodyidx=bodyidx,propidx=propidx,footidx=footidx,coatidx=coatidx,handr=handr,shaft=shaft)
if __name__=='__main__':main()
