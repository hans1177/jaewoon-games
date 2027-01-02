"""Three Act War existing necromancer source-specific review asset. No active maker changes."""
import sys
from pathlib import Path
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.spatial.transform import Rotation,Slerp
from scipy.optimize import minimize
ROOT=Path(__file__).resolve().parent
SOURCES={'necromancer.png':'db4d42c5f217ac04ab4d660c686ea72150c60dd0','necromancer_face.png':'3bcbae163b4e6fc4569b769ea5152e16e6305f91','staff.png':'28f710f18e3f20d2402a9c06532c0fc6b337be5f','necromancer.webp':'9b9d40b08efbe0e1ed6597b52e78df80607ddfc9','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
MOVES={'idle':'idle_pole','walk':'walk_pole','run':'run_pole','attack':'taunt','hit':'hit','death':'die_back'}
def source(name):
 p=ROOT/'input'/name
 if name=='human_m.glb' and not p.exists():p=ROOT.parent/'soul-work/input/human_m.glb'
 raw=p.read_bytes();assert sha_git(raw)==SOURCES[name],name;return raw
class AtlasN:
 def __init__(self):
  self.body=np.array(Image.open(io.BytesIO(source('necromancer.png'))).convert('RGB'))
  self.face=np.array(Image.open(io.BytesIO(source('necromancer_face.png'))).convert('RGB'))
  self.staff=np.array(Image.open(io.BytesIO(source('staff.png'))).convert('RGB'))
  self.img=Image.new('RGB',(2048,2048),(45,43,42));self.patch={};self.occ=np.zeros((8,8),bool);self.info={};self.counts={}
  # Exact artwork crops, each color region isolated; no cross-atlas UV triangles.
  self.add('face_front',self.face,(140,320,411,654),(2,2),'face')
  self.add('face_side',self.face,(749,315,1028,658),(2,2),'face')
  self.add('staff_front',self.staff,(410,19,634,1003),(1,3),'staff')
  self.add('staff_side',self.staff,(928,19,1090,1002),(1,3),'staff')
  for name,boxes in {
   'robe':[(116,421,451,900),(639,422,881,890),(1098,423,1418,883)],
   'torso':[(181,178,390,357),(692,178,819,362),(1123,188,1396,356)],
   'sleeve':[(82,310,212,596),(684,322,797,597),(1055,307,1199,594)],
   'shoulder':[(139,215,248,327),(676,225,805,327),(1120,218,1238,327)],
   'belt':[(217,339,358,427),(760,343,846,425),(1196,344,1320,423)],
   'boot':[(148,847,251,999),(708,844,868,999),(1121,849,1211,999)]
  }.items():
   for side,box0 in zip(('front','side','rear'),boxes):
    self.add(name+'_'+side,self.body,box0,(1,2) if name=='robe' else (1,1),'cloth' if name in ['robe','torso','sleeve'] else name)
  for name,im,box0,kind in [
   ('skin',self.face,(220,492,255,525),'skin'),('skin_dark',self.face,(190,528,218,564),'skin'),
   ('hair',self.face,(1181,483,1228,620),'hair'),('hair_dark',self.face,(1282,666,1306,763),'hair'),
   ('trim',self.body,(177,697,195,736),'gold'),('metal',self.body,(155,248,190,267),'cloth'),
   ('leather',self.body,(238,385,258,402),'cloth'),('dark',self.body,(265,690,290,733),'cloth'),
   ('teal',self.body,(334,560,348,632),'cloth'),('gem',self.body,(278,376,290,398),'gem'),
   ('sole',self.body,(166,984,210,994),'cloth'),('bone',self.staff,(498,89,516,118),'skin'),
   ('socket',self.staff,(503,127,517,142),'gem'),('staff_wood',self.staff,(509,427,532,790),'cloth'),
   ('staff_gold',self.staff,(495,400,539,422),'gold')]:
   self.add(name,im,box0,(1,1),kind,margin=1)
 def add(self,name,im,box0,cells,kind='cloth',margin=2):
  w,h=cells
  for y in range(9-h):
   for x in range(9-w):
    if not self.occ[y:y+h,x:x+w].any():break
   else:continue
   break
  else:raise RuntimeError('atlas full '+name)
  self.occ[y:y+h,x:x+w]=1; xx,yy=x*256+4,y*256+4;W,H=w*256-8,h*256-8
  x0,y0,x1,y1=box0;rgb=im[y0:y1,x0:x1].copy();v=rgb.astype(float);r,g,b=v.transpose(2,0,1);lum=v.mean(2)
  # Explicit semantic mask. Face crop includes dark eyebrow and teal eye detail; backdrop neutral gray.
  bg=np.median(im[:,0:30,:].astype(float),axis=1)[y0:y1];diff=np.linalg.norm(v-bg[:,None,:],axis=2)
  if kind=='hair':valid=(lum<113)&(diff>14)
  elif kind=='gold':valid=(r>g+3)&(g>b+2)&(diff>12)
  elif kind=='skin':valid=(r>g-4)&(r>b-7)&(lum>74)&(diff>10)
  elif kind=='face':valid=(diff>12)&((r>g-8)|(g>r+5)|(lum<90))
  elif kind=='gem':valid=(g>r+7)&(b>r+3)
  elif kind=='staff':valid=(diff>16)&((lum<123)|(r>g+6)|(g>r+7))
  elif kind=='boot':valid=(diff>18)&(lum<145)
  else:valid=(diff>18)&((lum<128)|(r>g+7)|(g>r+5))&~((r>147)&(g>113)&(b>103)&(r>g+8)&(g>b+2))
  inside=binary_erosion(valid,iterations=margin,border_value=0);used=margin
  if inside.sum()<max(6,valid.size*.015):inside=binary_erosion(valid,iterations=1,border_value=0);used=1
  if inside.sum()<6:inside=valid;used=0
  if inside.sum()<6:raise RuntimeError('source mask empty '+name)
  _,ii=distance_transform_edt(~inside,return_indices=True);rgb[~inside]=rgb[ii[0][~inside],ii[1][~inside]];self.img.paste(Image.fromarray(rgb).resize((W,H),Image.Resampling.BILINEAR),(xx,yy));self.patch[name]=(xx,yy,W,H)
  self.info[name]={'source_crop':box0,'atlas_rect':[xx,yy,xx+W,yy+H],'eligible':int(valid.sum()),'interior':int(inside.sum()),'margin':used,'kind':kind,'substituted':int((~inside).sum())}
 def uv(self,name,u=.5,v=.5):
  x,y,w,h=self.patch[name];return ((x+np.clip(u,.002,.998)*w)/2048,(y+np.clip(v,.002,.998)*h)/2048)
 def sample(self,name,p):return self.uv(name,.18+.64*((p[0]*2.1+p[2]*1.7+.5)%1),.18+.64*((p[1]*1.3+p[2]*.4+.5)%1))
 def bytes(self):
  out=io.BytesIO();self.img.save(out,format='PNG',optimize=True);return out.getvalue()
 def project(self,m,start,region,prefix):
  fs=m.f[start:];ids=np.unique(np.array(fs).ravel());vs=np.array([m.p[i]for i in ids]);lo=vs.min(0);hi=vs.max(0);cache={}
  for k,tri in enumerate(fs,start):
   n=np.mean([m.n[i]for i in tri],0);view='side' if abs(n[0])>abs(n[2])*1.10 else ('front' if n[2]>=0 else 'rear');name=prefix+'_'+view;arr=[]
   for i in tri:
    key=(i,view)
    if key not in cache:
     p=m.p[i];axis=2 if view=='side' else 0;u=(p[axis]-lo[axis])/max(hi[axis]-lo[axis],1e-6);u=1-u if view=='rear' else u;v=(hi[1]-p[1])/max(hi[1]-lo[1],1e-6)
     cache[key]=m.vert(p,m.n[i],(m.j[i],m.w[i]),uv=self.uv(name,.025+.95*u,.025+.95*v))
    arr.append(cache[key])
   m.f[k]=tuple(arr);self.counts[region]=self.counts.get(region,0)+1
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[]
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
def mix(B,a,b,t):return ([B[a],B[b],0,0],[1-t,t,0,0])
def shell(m,rings,N,mat,th=.009,caps=True):
 # rings: y, x,z,rx,rz,weight, fold amp. Closed inner and outer volume, joined hems.
 outer=[];inner=[]
 for y,x,z,rx,rz,bone,fold in rings:
  a=[];b=[]
  for q in range(N):
   t=TAU*q/N;nx=math.cos(t);nz=math.sin(t);r=1+fold*math.cos(7*t);p=np.array([x+rx*nx*r,y,z+rz*nz*r]);n=unit((nx,.08,nz))
   a.append(m.vert(p,n,bone,mat));b.append(m.vert(p-n*th,-n,bone,mat))
  outer.append(a);inner.append(b)
 for k in range(len(rings)-1):
  for q in range(N):
   s=(q+1)%N;m.quad(outer[k][q],outer[k][s],outer[k+1][s],outer[k+1][q]);m.quad(inner[k][s],inner[k][q],inner[k+1][q],inner[k+1][s])
 if caps:
  for k in [0,-1]:
   for q in range(N):s=(q+1)%N;m.quad(outer[k][q],inner[k][q],inner[k][s],outer[k][s])
 return outer
def arms(m,j,b,a,B,P):
 p=next(x for x in j['meshes']if x['name']=='body')['primitives'][0];at=p['attributes'];v=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,p['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)];names=[j['nodes'][i]['name']for i in j['skins'][0]['joints']]
 # retain exact original hands and distal forearm only; retain source fingers and weights.
 hand=np.array([any(t in names[k]for t in ['hand_','index_','pinky_','ring_','middle_','thumb_'])for k in dom]);sel=f[hand[f].sum(1)>=2];ids=np.unique(sel);idx={};m.mark('source_hands')
 for i in ids:idx[i]=m.vert(v[i],n[i],(J[i],W[i]),'skin')
 for q in sel:m.tri(*(idx[i]for i in q))
 for side in ['r','l']:
  m.mark('wrist_flesh');E=P['lowerarm_'+side];H=P['hand_'+side];d=H-E
  m.tube([E+d*.42,E+d*.71,H-unit(d)*.016,H+unit(d)*.096],[.048,.040,.032,.031],[B['lowerarm_'+side],B['lowerarm_'+side],mix(B,'lowerarm_'+side,'hand_'+side,.5),B['hand_'+side]],'skin',12,.88)
 return len(sel)
def face(m,a,B,P):
 m.mark('face');front=[];rear=[];R=21;C=22;D=14
 # Human angular undead, source forehead apex around y325 and chin y647; not skull.
 for i in range(R):
  t=i/(R-1);y=1.757-t*.250
  width=np.interp(t,[0,.1,.24,.36,.48,.60,.72,.84,.94,1],[.081,.094,.103,.105,.100,.096,.086,.075,.056,.035]);zbase=np.interp(t,[0,.12,.28,.43,.50,.58,.69,.82,.93,1],[.100,.125,.137,.145,.140,.126,.132,.121,.117,.105]);edge=np.interp(t,[0,.5,1],[.024,.023,.049]);back=np.interp(t,[0,.3,.55,.8,1],[-.076,-.084,-.071,-.035,.040])
  def zf(x):
   z=zbase-(zbase-edge)*abs(x/width)**2.4
   for sx in [-.052,.052]:
    z-=.035*math.exp(-(((x-sx)/.032)**2+((t-.36)/.074)**2))
    z+=.019*math.exp(-(((x-sx*1.35)/.025)**2+((t-.49)/.09)**2))
    z-=.018*math.exp(-(((x-sx*1.10)/.030)**2+((t-.64)/.12)**2))
   z+=.046*math.exp(-((x/.020)**2+((t-.58)/.11)**2))
   z-=.009*math.exp(-((x/.052)**8+((t-.77)/.018)**2));z+=.012*math.exp(-((x/.05)**2+((t-.92)/.08)**2));return z
  rr=[]
  for q in range(C):
   x=-width+2*width*q/(C-1);z=zf(x);dx=.001;dz=(zf(min(width,x+dx))-zf(max(-width,x-dx)))/max(1e-8,min(width,x+dx)-max(-width,x-dx));px=273+x/.00087;py=331+317*t
   rr.append(m.vert((x,y,z),(-dz,.015,1),B['head'],uv=a.uv('face_front',(px-140)/271,(py-320)/334)))
  front.append(rr);rr=[]
  for q in range(D):
   ang=math.pi*q/(D-1);x=width*math.cos(ang);z=edge+(back-edge)*math.sin(ang)
   if q in (0,D-1):z=zf(x)
   px=805+(z+.045)*910;py=330+313*t
   rr.append(m.vert((x,y,z),(math.cos(ang),0,-math.sin(ang)),B['head'],uv=a.uv('face_side',(px-749)/279,(py-315)/343)))
  rear.append(rr)
 for i in range(R-1):
  for q in range(C-1):m.quad(front[i][q],front[i][q+1],front[i+1][q+1],front[i+1][q])
  for q in range(D-1):m.quad(rear[i][q],rear[i][q+1],rear[i+1][q+1],rear[i+1][q])
 for i,s in [(0,1),(-1,-1)]:
  ring=front[i]+rear[i][1:-1];ct=m.vert(np.mean([m.p[k]for k in ring],0)+np.array([0,.004*s,0]),(0,s,0),B['head'],'skin')
  for k in range(len(ring)):m.tri(ct,ring[k],ring[(k+1)%len(ring)])
 m.mark('neck');shell(m,[(1.40,0,.015,.081,.073,mix(B,'spine_03','neck_01',.18),0),(1.48,0,.014,.066,.064,mix(B,'spine_03','neck_01',.75),0),(1.54,0,.018,.056,.053,mix(B,'neck_01','head',.55),0),(1.59,0,.020,.057,.050,B['head'],0)],12,'skin',.005)
 for sg in [-1,1]:
  m.ellipsoid((sg*.104,1.633,.019),(.022,.046,.031),B['head'],'skin',8,5)
 # Neck collar opening/ear covered by actual side hair volume.
 m.mark('hair');m.loft([(1.58,0,-.042,.080,.070),(1.64,0,-.032,.103,.095),(1.71,0,-.015,.109,.105),(1.76,0,-.015,.097,.090),(1.80,0,-.014,.047,.057),(1.815,0,-.014,.006,.007)],B['head'],'hair_dark',12)
 # Layered swept taper locks, front V-part and long back fan, source black silhouette.
 for i in range(9):
  t=i/8;ang=math.pi*(.04+.92*t);x=.112*math.cos(ang);z=.005+.105*math.sin(ang)
  m.tube([(x*.1,1.822,z*.25),(x*.68,1.796,z*.75),(x*1.05,1.751,z*1.02),(x*1.22,1.690-.025*abs(x)/.112,z*.94)],[.020,.029,.024,.0025],B['head'],'hair',5,.72)
 for i in range(8):
  ang=math.pi+math.pi*i/7;x=.104*math.cos(ang);z=-.036+.092*math.sin(ang);end=1.14+.17*abs(x)/.104+.035*math.cos(i*1.7)
  m.tube([(x*.22,1.818,-.04),(x*.85,1.745,z*.75),(x*1.05,1.585,z+.005),(x*1.06,1.39,z-.018),(x*.85,end,z-.015)],[.019,.031,.034,.028,.003],[B['head'],B['head'],mix(B,'head','spine_03',.12),mix(B,'head','spine_03',.62),B['spine_03']],'hair',7,.67)
 for sg in [-1,1]:
  for k in range(2):
   x=sg*(.078+.014*k);m.tube([(sg*.037,1.79,.082),(x,1.746,.120),(x*1.28,1.681,.101),(x*1.27,1.54-.045*k,.063),(x*1.20,1.48-.05*k,.030)],[.022,.025,.025,.019,.0028],B['head'],'hair',6,.68)
 # Source top knot with actual bronze ring and crossed hair pins. Pins are decorative, not weapon.
 m.mark('topknot');m.ellipsoid((0,1.873,-.026),(.066,.081,.068),B['head'],'hair',14,7)
 m.loft([(1.802,0,-.024,.050,.050),(1.812,0,-.024,.058,.057),(1.846,0,-.024,.058,.057),(1.854,0,-.024,.050,.05)],B['head'],'trim',12,False)
 for t in [-1,1]:
  m.tube([(-.17,1.838+.027*t,-.035-.009*t),(0,1.837,-.024),(.17,1.838-.027*t,-.035+.009*t)],[.007,.008,.007],B['head'],'trim',6)
def sleeves(m,a,B,P):
 for side in ['l','r']:
  sg=1 if side=='l'else -1;A=P['upperarm_'+side];E=P['lowerarm_'+side];H=P['hand_'+side];D=E-A;F=H-E
  u=B['upperarm_'+side];lo=B['lowerarm_'+side];hb=B['hand_'+side]
  m.mark('sleeve');k=len(m.f);N=14
  # Separate tubular bell sleeve: continuous, inner wall, broad lower hanging edge.
  pts=[A-D*.07,A+D*.25,A+D*.66,E,E+F*.48,H+F*.04];rs=[.076,.087,.092,.105,.126,.144];hs=[.066,.075,.085,.101,.145,.164];bones=[u,u,u,mix(B,'upperarm_'+side,'lowerarm_'+side,.65),lo,mix(B,'lowerarm_'+side,'hand_'+side,.22)]
  O=[];I=[]
  for r,c in enumerate(pts):
   t=unit(pts[min(r+1,len(pts)-1)]-pts[max(0,r-1)]);z=unit(np.cross(t,(0,1,0)));down=unit(np.cross(z,t));down=down if down[1]<0 else -down;z=unit(np.cross(t,down));oo=[];ii=[]
   for q in range(N):
    ang=TAU*q/N;co=math.cos(ang);si=math.sin(ang);p=c+rs[r]*co*z+hs[r]*si*down
    # source cuff flares down below wrist, but arm socket opening remains visible.
    if r>=4:p=p+down*.039*max(0.,si)*(r-3)
    n=unit(co*z+si*down);oo.append(m.vert(p,n,bones[r],'teal'));ii.append(m.vert(p-n*.009,-n,bones[r],'dark'))
   O.append(oo);I.append(ii)
  for r in range(len(pts)-1):
   for q in range(N):s=(q+1)%N;m.quad(O[r][q],O[r][s],O[r+1][s],O[r+1][q]);m.quad(I[r][s],I[r][q],I[r+1][q],I[r+1][s])
  for r in [0,-1]:
   for q in range(N):s=(q+1)%N;m.quad(O[r][q],I[r][q],I[r][s],O[r][s])
  a.project(m,k,'sleeve_'+side,'sleeve')
  # Elbow flange hem rim source gold, actual attached continuous tube on wrist.
  m.mark('cuff_trim');r=-1
  for q in range(N):
   s=(q+1)%N;vs=[m.p[i]for i in [O[r][q],O[r][s]]];ts=unit(F);ids=[m.vert(v-ts*.009,m.n[O[r][q]],bones[r],'trim')for v in vs]+[m.vert(v+ts*.006,m.n[O[r][q]],bones[r],'trim')for v in vs[::-1]];m.quad(*ids)
  # broad layered double shoulders with convex caps and attached sides.
  m.mark('shoulder');k=len(m.f)
  for layer in [0,1]:
   c=A+unit(D)*(.02+layer*.075);x,y,z=c;w=sg*(.13 if layer==0 else .115);high=.072-layer*.018
   for q in [-1,1]:
    m.sculpt_plate([(x-sg*.082,y+high,z+q*.065),(x+sg*.026,y+high+.015,z+q*.09),(x+w,y+.025,z+q*.10),(x+w*1.1,y-.040,z+q*.11),(x+sg*.040,y-.066,z+q*.122),(x-sg*.055,y-.037,z+q*.091)],mix(B,'spine_03','upperarm_'+side,.48 if layer==0 else .78),'metal','trim',.016,(sg*.16,.22,q),.015,.08)
  a.project(m,k,'shoulder_'+side,'shoulder')
  # close visible upper arm shoulder cap bridge to torso.
  m.mark('shoulder_crown');m.ellipsoid(A+np.array([sg*.04,.039,0]),(.094,.048,.089),mix(B,'spine_03','upperarm_'+side,.52),'metal',10,5)
  for q in [-1,1]:m.ellipsoid((A[0]-sg*.048,A[1]+.015,A[2]+q*.125),(.027,.027,.009),mix(B,'spine_03','upperarm_'+side,.42),'trim',7,4)
def robe(m,a,B,P):
 m.mark('torso');k=len(m.f)
 # Fitted torso extends to neck, high waist visual belt source fraction.
 rings=[]
 for y,x,z,rx,rz,wt,fold in [(1.025,0,.008,.157,.118,B['pelvis'],.018),(1.105,0,.012,.153,.112,mix(B,'pelvis','spine_01',.5),.012),(1.205,0,.006,.166,.112,mix(B,'spine_02','spine_03',.4),.012),(1.315,0,.008,.200,.117,B['spine_03'],.018),(1.415,0,.007,.218,.110,B['spine_03'],.015),(1.47,0,.006,.107,.080,mix(B,'spine_03','neck_01',.18),0)]:
  rings.append((y,x,z,rx,rz,wt,fold))
 shell(m,rings,16,'teal',.008);a.project(m,k,'torso','torso')
 m.mark('collar');m.weighted_collar([(1.43,0,.007,.098,.079,.20,.018),(1.49,0,.015,.086,.069,.48,.026),(1.54,0,.017,.079,.062,.78,.038)],B['spine_03'],B['neck_01'],'teal',14,.009)
 # crossed gold-piped lapels and diamond central gem
 m.mark('lapels')
 for sg in [-1,1]:
  m.panel([(sg*.084,1.492,.083),(sg*.119,1.455,.105),(sg*.060,1.338,.139),(-sg*.104,1.128,.124),(-sg*.136,1.15,.125),(-sg*.033,1.322,.146)],B['spine_03'],'teal','trim',.010,(0,0,1),.065)
 m.mark('belt');k=len(m.f)
 shell(m,[(1.061,0,.007,.169,.126,mix(B,'pelvis','spine_01',.32),0),(1.087,0,.010,.177,.135,mix(B,'pelvis','spine_01',.42),0),(1.152,0,.009,.178,.134,mix(B,'spine_01','spine_02',.58),0),(1.18,0,.009,.164,.123,mix(B,'spine_01','spine_02',.68),0)],16,'leather',.012);a.project(m,k,'belt','belt')
 m.sculpt_plate([(-.068,1.12,.149),(0,1.193,.156),(.068,1.12,.149),(0,1.047,.156)],mix(B,'spine_01','spine_02',.52),'trim','trim',.025,(0,0,1),.013,.11)
 m.sculpt_plate([(-.029,1.12,.177),(0,1.16,.177),(.029,1.12,.177),(0,1.08,.177)],mix(B,'spine_01','spine_02',.52),'gem','trim',.014,(0,0,1),.008,.06)
 # Continuous 360-degree robe inner shell, thigh-weighted lower panels with gradual pelvis transition.
 m.mark('robe_lower');k=len(m.f);N=24
 O=[];I=[]
 for ri,(y,rx,rz,blend) in enumerate([(1.09,.157,.114,0),(.92,.173,.135,.10),(.74,.212,.155,.40),(.54,.247,.178,.68),(.34,.285,.202,.83),(.21,.304,.217,.80)]):
  oo=[];ii=[]
  for q in range(N):
   t=TAU*q/N;f=1+.055*math.cos(8*t);x=rx*math.cos(t)*f;z=rz*math.sin(t)*f+.008;yy=y+(.021*math.cos(4*t) if ri==5 else 0);p=np.array([x,yy,z]);n=unit((math.cos(t),.10,math.sin(t)));side='l' if x>=0 else 'r';b=mix(B,'pelvis','thigh_'+side,blend)
   oo.append(m.vert(p,n,b,'teal'));ii.append(m.vert(p-n*.011,-n,b,'dark'))
  O.append(oo);I.append(ii)
 for ri in range(len(O)-1):
  for q in range(N):s=(q+1)%N;m.quad(O[ri][q],O[ri][s],O[ri+1][s],O[ri+1][q]);m.quad(I[ri][s],I[ri][q],I[ri+1][q],I[ri+1][s])
 for ri in [0,-1]:
  for q in range(N):s=(q+1)%N;m.quad(O[ri][q],I[ri][q],I[ri][s],O[ri][s])
 a.project(m,k,'robe_lower','robe')
 # Outer draped skirt fronts and side hems still volume-bearing, not floating paper.
 m.mark('robe_overlay');k=len(m.f)
 # outer layer closed but shorter, seam visible and weighted to same lower-body.
 O2=shell(m,[(1.087,0,.008,.170,.123,mix(B,'pelvis','spine_01',.22),.018),(.84,0,.010,.200,.151,B['pelvis'],.04),(.62,0,.009,.260,.191,B['pelvis'],.045),(.42,0,.010,.298,.220,B['pelvis'],.055)],20,'teal',.010)
 # assign thigh blend progressively to lower shell with sign, keeps volume + joints.
 for ids in O2:
  for i in ids:
   y=m.p[i][1];side='l'if m.p[i][0]>=0 else 'r';t=float(np.clip((1.045-y)*1.22,0,.75));m.j[i],m.w[i]=mix(B,'pelvis','thigh_'+side,t)
 # project full shell outer/inner consistent; inner vertices get same sign weights.
 ids=np.unique(np.array(m.f[k:]).ravel())
 for i in ids:
  y=m.p[i][1];side='l'if m.p[i][0]>=0 else 'r';t=float(np.clip((1.045-y)*1.22,0,.75));m.j[i],m.w[i]=mix(B,'pelvis','thigh_'+side,t)
 a.project(m,k,'robe_overlay','robe')
 # Signature thin gold embroidered front panels. Continuous solid curved panels follow shell.
 m.mark('robe_trim')
 for sg in [-1,1]:
  # border runs down along source front skirt panels with bevel, linked to thigh.
  side='l'if sg>0 else 'r';lines=[(sg*.085,1.10,.137),(sg*.104,.92,.161),(sg*.138,.73,.184),(sg*.170,.55,.217),(sg*.202,.37,.236)]
  weights=[mix(B,'pelvis','thigh_'+side,t)for t in [0,.14,.4,.57,.73]]
  m.tube(lines,[.010,.012,.013,.014,.013],weights,'trim',6,.6)
  # gold chain sloping around hips, source links as closed ring pair. Lightweight.
  for q in range(4):
   t=q/3;x=sg*(.097+.102*t);y=1.074-.166*t+.027*math.sin(math.pi*t);z=.144+.020*t;b=mix(B,'pelvis','thigh_'+side,t*.35)
   # toroidal chain in front; consecutive alternating orientation
   r0=.013;r1=.004;verts=[]
   for ai in range(6):
    th=TAU*ai/6;row=[]
    for c in range(4):
     v=TAU*c/4;n=np.array([math.cos(th)*math.cos(v),math.sin(th)*math.cos(v),math.sin(v)]);p=np.array([x,y,z])+np.array([math.cos(th)*r0,math.sin(th)*r0*1.45,0])+n*r1;row.append(m.vert(p,n,b,'trim'))
    verts.append(row)
   for ai in range(6):
    for c in range(4):m.quad(verts[ai][c],verts[(ai+1)%6][c],verts[(ai+1)%6][(c+1)%4],verts[ai][(c+1)%4])
 # long tapered pants/boots under robe, avoid giant protruding shoes.
 for side in ['r','l']:
  T=P['thigh_'+side];K=P['calf_'+side];F=P['foot_'+side];x,y,z=F;b=B['foot_'+side];c=B['calf_'+side];th=B['thigh_'+side]
  m.mark('pants');m.tube([T,T+(K-T)*.45,K,K+(F-K)*.65],[.078,.073,.062,.057],[th,th,c,c],'dark',12)
  m.mark('boots');k=len(m.f)
  m.tube([F,F+(K-F)*.20,F+(K-F)*.44],[.062,.070,.068],c,'leather',12)
  m.loft([(.004,x,z+.055,.073,.127),(.028,x,z+.055,.074,.127),(.070,x,z+.054,.069,.116),(.110,x,z+.039,.060,.095),(.153,x,z+.004,.052,.065)],b,'leather',10)
  m.loft([(.004,x,z+.055,.076,.130),(.018,x,z+.055,.076,.130)],b,'sole',10)
  m.loft([(F[1]+.10,x,z,.071,.069),(F[1]+.14,x,z,.079,.077),(F[1]+.17,x,z,.070,.070)],c,'trim',10,False)
  a.project(m,k,'boot_'+side,'boot')
def pose_sampler(j,b,A):
 nd=j['nodes'];parents={c:i for i,n in enumerate(nd)for c in n.get('children',[])};tracks={};d=max(access(j,b,s['input']).max()for s in A['samplers'])
 for c in A['channels']:
  i=c['target']['node'];path=c['target']['path']
  if i>=70:continue
  s=A['samplers'][c['sampler']];tt=access(j,b,s['input']).ravel();vv=access(j,b,s['output']);tracks[i,path]=(tt,vv,Slerp(tt,Rotation.from_quat(vv)) if path=='rotation'and len(tt)>1 else None)
 def get(t,extra=None):
  out={}
  def local(i,path,d0):
   if extra and (i,path)in extra:return extra[i,path]
   if (i,path)not in tracks:return nd[i].get(path,d0)
   tt,vv,sp=tracks[i,path];z=float(np.clip(t,tt[0],tt[-1]))
   return sp(z).as_quat()if sp else (vv[0]if len(tt)==1 else np.array([np.interp(z,tt,vv[:,k])for k in range(vv.shape[1])]))
  def g(i):
   if i not in out:
    T=np.eye(4);T[:3,:3]=Rotation.from_quat(local(i,'rotation',[0,0,0,1])).as_matrix()*np.asarray(local(i,'scale',[1,1,1]));T[:3,3]=local(i,'translation',[0,0,0]);out[i]=g(parents[i])@T if i in parents else T
   return out[i]
  return np.array([g(i)for i in range(70)])
 return float(d),get
def grip(j,b,B,P):
 H=P['hand_r'];K=np.mean([P[f+'_01_r']for f in ['index','middle','ring','pinky']],0);axis=unit(P['index_01_r']-P['pinky_01_r']);v=unit(K-H);n=unit(np.cross(axis,v));cen=K+n*.035-v*.015;rad=.021
 names={n['name']:i for i,n in enumerate(j['nodes'][:70])};extra={};receipt={}
 # Existing hand joint channels untouched. Add bounded static right digit curl around physical shaft.
 for finger in ['index','middle','ring','pinky']:
  pts=np.array([P[finger+'_%02d_r'%i]for i in range(1,4)]);seg=np.array([pts[1]-pts[0],pts[2]-pts[1],(pts[2]-pts[1])*.83])
  def path(ang):
   pp=[pts[0]];cur=np.eye(3)
   for i in range(3):cur=cur@Rotation.from_rotvec(axis*np.deg2rad(ang[i])).as_matrix();pp.append(pp[-1]+cur@seg[i])
   return np.array(pp)
  def dr(p):
   z=p-cen;return np.linalg.norm(z-(z@axis)[:,None]*axis,axis=1)
  def loss(ang):
   pp=path(ang);s=np.vstack([pp[:-1]*(1-q)+pp[1:]*q for q in np.linspace(.15,1,5)]);d=dr(s);target=rad+.009
   return np.sum(np.maximum(0,target-d)**2*9)+np.sum((dr(pp[1:])-target)**2)+1e-8*np.sum((ang-np.array([35,60,30]))**2)
  res=minimize(loss,[35,60,30],bounds=[(0,80),(0,95),(0,80)],method='Powell')
  receipt[finger]={'angles_deg':res.x.tolist(),'joint_center_axis_dist_mm':(dr(path(res.x))*1000).tolist()}
  for i,t in enumerate(res.x,1):extra[(names[finger+'_%02d_r'%i],'rotation')]=Rotation.from_rotvec(axis*np.deg2rad(t)).as_quat()
 # Thumb source pose is kept unchanged; report grip as candidate, visual check needed.
 A=next(x for x in j['animations']if x['name']=='idle_pole');d,g=pose_sampler(j,b,A);R=g(d*.4)[names['hand_r'],:3,:3];fwd=R.T@np.array([0,0,1.]);fwd=unit(fwd-axis*(fwd@axis));right=unit(np.cross(axis,fwd))
 return cen,axis,right,fwd,rad,extra,receipt
def staff(m,a,B,c,axis,xdir,zdir,r):
 start=len(m.p);m.mark('staff');bone=B['hand_r']
 # Local staff length 1.79m; source 2-view horned ivory skull, teal eyes, bronze vine.
 # Grip centered y=0. Actual shaft radius at grip 21mm; no offhand attachment.
 m.loft([(-.86,0,0,.013,.013),(-.78,0,0,.023,.023),(-.73,0,0,.022,.022),(.55,0,0,.022,.022),(.60,0,0,.027,.027)],bone,'staff_wood',10)
 for y in [-.72,-.69,.525,.555]:m.loft([(y-.008,0,0,.026,.026),(y+.008,0,0,.028,.028)],bone,'staff_gold',10)
 # bottom bronze diamond cage and gem
 m.sculpt_plate([(-.036,-.80,.017),(0,-.86,.016),(.036,-.80,.017),(0,-.73,.015)],bone,'staff_gold','trim',.017,(0,0,1),.008,.07)
 m.sculpt_plate([(-.012,-.80,.034),(0,-.823,.034),(.012,-.80,.034),(0,-.774,.034)],bone,'gem','trim',.006,(0,0,1),.003,.04)
 # curved bronze winding vine around upper shaft, source front/side silhouette.
 for off in [0,math.pi]:
  pts=[]
  for k in range(9):
   t=k/8;ang=off+t*math.pi*2.55;pts.append((.031*math.cos(ang),.255+.345*t,.031*math.sin(ang)))
  m.tube(pts,[.009]*9,bone,'staff_gold',5,.75)
 # Distinct ivory skull volume and facial plates. Eye sockets separate relief; no VFX.
 m.ellipsoid((0,.718,.005),(.082,.094,.061),bone,'bone',14,8)
 m.sculpt_plate([(-.063,.707,.044),(-.046,.759,.062),(0,.778,.068),(.046,.759,.062),(.063,.707,.044),(.039,.657,.055),(0,.638,.067),(-.039,.657,.055)],bone,'bone','bone',.015,(0,0,1),.012,.09)
 for sg in [-1,1]:
  m.ellipsoid((sg*.037,.723,.066),(.025,.023,.009),bone,'dark',8,5);m.ellipsoid((sg*.037,.723,.075),(.015,.015,.009),bone,'gem',8,5)
  m.tube([(sg*.052,.773,-.004),(sg*.083,.812,-.006),(sg*.091,.852,-.010),(sg*.072,.895,.001),(sg*.047,.909,.004)],[.023,.022,.018,.012,.002],bone,'staff_gold',6,.77)
  m.tube([(sg*.053,.690,-.006),(sg*.087,.722,-.020),(sg*.112,.760,-.021),(sg*.114,.808,-.011)],[.017,.016,.010,.002],bone,'staff_gold',6,.74)
  m.tube([(sg*.062,.665,-.004),(sg*.092,.676,-.016),(sg*.115,.710,-.018),(sg*.125,.747,-.014)],[.012,.014,.009,.002],bone,'staff_gold',6,.74)
  m.tube([(sg*.037,.661,.036),(sg*.035,.628,.039),(sg*.030,.604,.046)],[.010,.008,.002],bone,'bone',5)
 m.sculpt_plate([(-.014,.705,.076),(0,.689,.083),(.014,.705,.076),(0,.718,.081)],bone,'dark','dark',.004,(0,0,1),.002,.05)
 for i in range(6):
  x=-.028+i*.011
  m.ellipsoid((x,.661,.071),(.005,.015,.007),bone,'bone',5,3)
 # Source shaft pattern from own staff front/side patches. Keep skull eyes/horns explicit material.
 ids=np.unique(np.array(m.f[len(m.f)-1:]).ravel()) # transform all added staff vertices, no body.
 M=np.stack([xdir,axis,zdir],axis=1)
 for i in range(start,len(m.p)):
  p=m.p[i].copy();n0=m.n[i].copy()
  if -.70<p[1]<.25 and .012<np.linalg.norm(p[[0,2]])<.028:
   name='staff_front'if abs(n0[2])>=abs(n0[0])else 'staff_side';u=.5+(p[0] if name=='staff_front'else p[2])/.40;v=(.91-p[1])/1.77;m.uv[i]=a.uv(name,np.clip(u,.02,.98),np.clip(v,.02,.98))
  m.p[i]=c+M@p;m.n[i]=M@n0
def main():
 base,raw=read_glb(source('human_m.glb'));s=base['skins'][0];gp=global_pos(base);B={base['nodes'][i]['name']:k for k,i in enumerate(s['joints'])};P={base['nodes'][i]['name']:gp[i]for i in s['joints']};a=AtlasN();m=Tagged(a)
 hands=arms(m,base,raw,a,B,P);face(m,a,B,P);robe(m,a,B,P);sleeves(m,a,B,P);c,axis,xx,zz,r,extra,grec=grip(base,raw,B,P);staff(m,a,B,c,axis,xx,zz,r)
 p,n,u,J,W,f,bad=m.arrays();rawf=np.array(m.f);good=np.linalg.norm(np.cross(np.array(m.p)[rawf[:,1]]-np.array(m.p)[rawf[:,0]],np.array(m.p)[rawf[:,2]]-np.array(m.p)[rawf[:,0]]),axis=1)>1e-10;assert len(f)==int(good.sum());tags=np.array(m.tags)[good];assert len(f)<=16000,(len(f),m.groups)
 print('TRIS',len(f),m.groups,flush=True)
 nodes=copy.deepcopy(base['nodes'][:70]);assert len(s['joints'])==69
 for z in nodes:
  if 'children'in z:z['children']=[i for i in z['children']if i<70]
 nodes[0].setdefault('children',[]).append(70);nodes.append({'name':'necromancer_mesh','mesh':0,'skin':0});nodes.append({'name':'ground_root','children':[0]})
 jj={'asset':{'version':'2.0','generator':'Three Act War independent source-specific necromancer candidate'},'scene':0,'scenes':[{'nodes':[71]}],'nodes':nodes,'meshes':[],'skins':[],'materials':[],'images':[],'textures':[],'samplers':[],'accessors':[],'bufferViews':[],'buffers':[{'byteLength':0}],'animations':[]};w=Writer(jj,b'')
 att={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(u,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'necromancer','primitives':[{'attributes':att,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}]
 sk=copy.deepcopy(s);sk['inverseBindMatrices']=w.arr(access(base,raw,s['inverseBindMatrices']),'MAT4');w.j['skins']=[sk];w.j['images']=[{'name':'necromancer_source_atlas','bufferView':w.view(a.bytes()),'mimeType':'image/png'}];w.j['textures']=[{'source':0,'sampler':0}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['materials']=[{'name':'necromancer_source_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.07,'roughnessFactor':.84}}]
 report={};ib=access(base,raw,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);vp=np.c_[p,np.ones(len(p))];body=np.unique(f[tags!='staff']);staffids=np.unique(f[tags=='staff']);feet=np.unique(f[tags=='boots']);contact={}
 for clip,want in MOVES.items():
  A=next(x for x in base['animations']if x['name']==want);dur,g=pose_sampler(base,raw,A);z={'name':clip,'channels':[],'samplers':[]}
  for ch in A['channels']:
   if ch['target']['node']>=70:continue
   sm=A['samplers'][ch['sampler']];tt=access(base,raw,sm['input']);vv=access(base,raw,sm['output']);z['channels'].append({'sampler':len(z['samplers']),'target':copy.deepcopy(ch['target'])});z['samplers'].append({'input':w.arr(tt,'SCALAR',limits=True),'output':w.arr(vv,base['accessors'][sm['output']]['type']),'interpolation':sm.get('interpolation','LINEAR')})
  original=len(z['channels'])
  for (i,path),q in extra.items():
   assert not any(x['target']=={'node':i,'path':path}for x in z['channels'])
   z['channels'].append({'sampler':len(z['samplers']),'target':{'node':i,'path':path}});z['samplers'].append({'input':w.arr(np.array([0,dur],np.float32),'SCALAR',limits=True),'output':w.arr(np.tile(q,(2,1)).astype(np.float32),'VEC4'),'interpolation':'LINEAR'})
  # Ground root only: no source animation data rewritten. Sample actual body incl robe/boots.
  ts=np.unique(np.r_[np.linspace(0,dur,121),*[access(base,raw,sm['input']).ravel()for sm in A['samplers']]]).astype(np.float32)
  offsets=[];rows=[]
  for t in ts:
   M=g(float(t),extra)[s['joints']]@ib;posed=np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',M[J],vp))[:,:3];offset=.004-float(posed[body,1].min());offsets.append([0,offset,0]);rows.append({'body_floor_mm':float((posed[body,1].min()+offset)*1000),'foot_floor_mm':float((posed[feet,1].min()+offset)*1000),'staff_floor_mm':float((posed[staffids,1].min()+offset)*1000),'root_offset_mm':float(offset*1000)})
  z['channels'].append({'sampler':len(z['samplers']),'target':{'node':71,'path':'translation'}});z['samplers'].append({'input':w.arr(ts,'SCALAR',limits=True),'output':w.arr(np.array(offsets,np.float32),'VEC3'),'interpolation':'LINEAR'})
  w.j['animations'].append(z);report[clip]={'source':want,'full_source_tracks_exact':True,'source_channels':original,'additional_static_right_digit_channels':len(extra),'ground_parent_channel':1,'duration':dur,'semantics':'source taunt gesture, review candidate, not authored necromancy raise' if clip=='attack' else 'source staff-compatible locomotion or original hit/death'}
  contact[clip]={k:{'min':min(x[k]for x in rows),'max':max(x[k]for x in rows)}for k in rows[0]};contact[clip]['samples']=len(ts)
 out=ROOT/'output';out.mkdir(exist_ok=True);w.save(out/'necromancer.glb');r0=(out/'necromancer.glb').read_bytes();np.savez_compressed(out/'geometry_groups.npz',**{k:np.unique(f[tags==k])for k in sorted(set(tags))})
 receipt={'role':'necromancer','existing_card_id':'necromancer','source_git':SOURCES,'triangles':len(f),'groups':m.groups,'exact_source_hand_triangles':hands,'joint_count':69,'atlas':[2048,2048],'materials':1,'source_masks':a.info,'source_projection_faces':a.counts,'animations':report,'grip':{'rest_center':c.tolist(),'axis':axis.tolist(),'radius_mm':r*1000,'right_digit_derived':grec,'thumb':'source rest unchanged; visual contact review required'},'contact':contact,'removed_degenerate':bad,'sha256':hashlib.sha256(r0).hexdigest(),'git_blob':sha_git(r0),'status':'MODEL_REVIEW_PENDING_NATIVE_AND_VISUAL'}
 (out/'necromancer_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt['sha256'],receipt['git_blob'],len(f),flush=True)
if __name__=='__main__':main()
