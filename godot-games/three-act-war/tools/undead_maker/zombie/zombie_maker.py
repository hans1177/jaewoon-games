"""Build existing approved Zombie card as source-specific single-atlas humanoid.
Exact Sea Ledger human rig and arm/hand skin weights; no skeleton-pirate skull or weapon.
"""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
import art_projection
ROOT=Path(__file__).resolve().parent
SOURCES={'zombie.png':'22ebf4317bd4e307ac4b4fbdd1c680f0144b0962','zombie_face.png':'5db6e944fcefa5c0e11a5c31f5ff25b225454a3f','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
MOVES={'idle':'dagger_guard','walk':'walk','run':'run','attack':'dagger_1','hit':'hit','death':'die_back'}
# Exact source runtime: ogre.gd CLAW hides weapon; ogres.json ghoul arms=dagger;
# human.gd FAMILY dagger and attack() choose dagger_1..3. No weapon is exported.
def source(name):
 p=ROOT/'input'/name;raw=p.read_bytes();assert sha_git(raw)==SOURCES[name],name;return raw
class ZAtlas:
 def __init__(self):
  self.art=np.array(Image.open(io.BytesIO(source('zombie.png'))).convert('RGB'));self.face=np.array(Image.open(io.BytesIO(source('zombie_face.png'))).convert('RGB'));self.img=Image.new('RGB',(2048,2048),(90,82,75));self.patches={};self.counts={}
  self.bboxes={'front':(0,0,600,1024),'side':(620,0,920,1024),'rear':(960,0,1536,1024)}
  for view,(x0,y0,x1,y1) in self.bboxes.items():
   a=remove_backdrop(Image.fromarray(self.art[y0:y1,x0:x1]));self.img.paste(a,(x0,y0));self.patches['body_'+view]=(x0,y0,x1-x0,y1-y0)
  self.fboxes={'front':(0,0,505,1024),'side':(505,0,1009,1024),'rear':(1009,0,1536,1024)}
  for i,(view,(x0,y0,x1,y1)) in enumerate(self.fboxes.items()):
   a=remove_backdrop(Image.fromarray(self.face[y0:y1,x0:x1])).resize((500,800),Image.Resampling.LANCZOS);self.img.paste(a,(i*505,1024));self.patches['face_'+view]=(i*505,1024,500,800)
  for i,(name,im,box) in enumerate([('skin',self.face,(218,468,252,507)),('skin_dark',self.face,(177,460,205,490)),('hair',self.face,(1250,300,1270,340)),('hair_dark',self.face,(1172,515,1209,580)),('band',self.face,(237,284,320,321)),('cloth',self.art,(277,440,329,510)),('dark',self.art,(1135,532,1175,585)),('rag',self.art,(208,532,245,565)),('leather',self.art,(254,375,282,389)),('trim',self.art,(288,363,310,369)),('metal',self.art,(186,213,215,230)),('wrap',self.art,(96,398,121,415)),('sole',self.art,(370,964,433,975)),('sleeve_rag',self.art,(394,276,425,309))]):
   x0,y0,x1,y1=box;X=1540+(i%3)*168;Y=12+(i//3)*175;self.img.paste(Image.fromarray(im[y0:y1,x0:x1]).resize((160,160),Image.Resampling.LANCZOS),(X,Y));self.patches[name]=(X,Y,160,160)
 def uv(self,name,u=.5,v=.5):
  x,y,w,h=self.patches[name];return ((x+np.clip(u,.002,.998)*w)/2048,(y+np.clip(v,.002,.998)*h)/2048)
 def sample(self,name,p):return self.uv(name,.18+.64*((p[0]*2.1+p[2]*1.7+.5)%1),.18+.64*((p[1]*1.3+p[2]*.4+.5)%1))
 def pix(self,family,view,x,y):
  box=(self.bboxes if family=='body' else self.fboxes)[view];return self.uv(family+'_'+view,(x-box[0])/(box[2]-box[0]),(y-box[1])/(box[3]-box[1]))
 def bytes(self):
  z=io.BytesIO();self.img.save(z,format='PNG',optimize=True);return z.getvalue()
 # local triangle projection from the actual semantic crop and actual rest bounds.
 def project(self,m,start,region,boxes):
  fs=m.f[start:];ids=np.unique(np.array(fs).ravel());p=np.array([m.p[i] for i in ids]);lo=p.min(0);hi=p.max(0);cache={}
  for fi,tri in enumerate(fs,start):
   n=np.array([m.n[i] for i in tri]).mean(0);view='side' if abs(n[0])>abs(n[2])*1.10 else ('front' if n[2]>=0 else 'rear');box=boxes[view];arr=[]
   for i in tri:
    k=(i,view);v=m.p[i]
    if k not in cache:
     u=(v[2 if view=='side' else 0]-lo[2 if view=='side' else 0])/max(hi[2 if view=='side' else 0]-lo[2 if view=='side' else 0],1e-7);u=1-u if view=='rear' else u
     vv=(hi[1]-v[1])/max(hi[1]-lo[1],1e-7);x=box[0]+(box[2]-box[0])*(.015+.97*u);y=box[1]+(box[3]-box[1])*(.015+.97*vv)
     cache[k]=m.vert(v,m.n[i],(m.j[i],m.w[i]),uv=self.pix('body',view,x,y))
    arr.append(cache[k])
   m.f[fi]=tuple(arr);self.counts[region]=self.counts.get(region,0)+1
def box(fr,si,re):return {'front':fr,'side':si,'rear':re}
def skinbody(m,j,b,a,B,pos):
 # Preserve exact existing humanoid arms and fingers, all source weights and topology.
 p=next(x for x in j['meshes'] if x['name']=='body')['primitives'][0];at=p['attributes'];v=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,p['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)];js=[j['nodes'][i]['name'] for i in j['skins'][0]['joints']];arm=np.array([any(t in js[k] for t in ['upperarm','lowerarm','hand_','index_','pinky_','ring_','middle_','thumb_','clavicle']) for k in dom])
 sel=f[(arm[f].sum(1)>=2)];ids=np.unique(sel.ravel());idx={};m.mark('source_arms_hands')
 for i in ids:
  idx[i]=m.vert(v[i],n[i],(J[i],W[i]),mat='skin')
 for q in sel:m.tri(*(idx[i] for i in q))
 # Existing human body is intentionally cut away under its original clothing;
 # zombie's bare forearms need actual flesh between source hand and sleeve.
 # Continuous tapered skin shells blend at shoulder/elbow/wrist, overlapping the
 # retained source wrist vertices (first 6.77mm past source wrist joint).
 m.mark('flesh_bridges')
 for side in ['l','r']:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];d=E-A;e=H-E
  ub=B['upperarm_'+side];lb=B['lowerarm_'+side];hb=B['hand_'+side];cl=B['clavicle_'+side]
  mix=lambda i,j,t:((i,j,0,0),(1-t,t,0.,0.))
  m.tube([A-d*.16,A+d*.08,A+d*.38,A+d*.72,E,E+d*.12],[.066,.061,.055,.047,.046,.044],[mix(cl,ub,.45),ub,ub,ub,mix(ub,lb,.55),mix(ub,lb,.85)],'skin',12,.86)
  m.tube([E-e*.13,E+e*.06,E+e*.30,E+e*.55,E+e*.82,H+unit(e)*.030],[.046,.049,.044,.038,.033,.034],[mix(ub,lb,.65),lb,lb,lb,mix(lb,hb,.18),hb],'skin',12,.87)
 return len(sel)
def face(m,a,B):
 m.mark('face');front=[];rear=[];R=25;C=26;D=18
 # Source face is long and gaunt: rows measured against approved front + side.
 # Top brow/headband begins y330; jaw/chin ends y646. Skin side silhouette.
 for i in range(R):
  t=i/(R-1);y=1.756-t*.244
  width=np.interp(t,[0,.11,.24,.36,.48,.60,.72,.84,.94,1],[.102,.106,.106,.109,.104,.095,.083,.073,.057,.036]);zbase=np.interp(t,[0,.12,.28,.43,.50,.58,.69,.82,.93,1],[.105,.126,.138,.144,.137,.124,.134,.119,.118,.102]);edge=np.interp(t,[0,.5,1],[.032,.025,.060]);back=np.interp(t,[0,.3,.55,.8,1],[-.083,-.083,-.072,-.025,.062])
  def zf(x):
   u=x/width;z=zbase-(zbase-edge)*abs(u)**2.4
   for sx in [-.052,.052]:
    z-=.038*math.exp(-(((x-sx)/.029)**2+((t-.30)/.090)**2))
    z+=.018*math.exp(-(((x-sx*1.35)/.025)**2+((t-.46)/.08)**2))
    z-=.022*math.exp(-(((x-sx*1.1)/.026)**2+((t-.59)/.13)**2))
   z+=.041*math.exp(-((x/.021)**2+((t-.47)/.11)**2))
   z-=.012*math.exp(-((x/.051)**8+((t-.71)/.019)**2))
   z+=.018*math.exp(-((x/.049)**2+((t-.93)/.095)**2))
   return z
  rr=[]
  for q in range(C):
   xx=-width+2*width*q/(C-1);zz=zf(xx);dx=.001;dz=(zf(min(width,xx+dx))-zf(max(-width,xx-dx)))/max(1e-8,min(width,xx+dx)-max(-width,xx-dx));uv=a.pix('face','front',287+xx/.00080,331+315*t)
   rr.append(m.vert((xx,y,zz),(-dz,.02,1),B['head'],uv=uv))
  front.append(rr)
  rr=[]
  for q in range(D):
   ang=math.pi*q/(D-1);xx=width*math.cos(ang);zz=edge+(back-edge)*math.sin(ang)
   if q in (0,D-1):zz=zf(xx)
   # Head rear lies under fully dimensional source-derived hairstyle.
   uv=a.pix('face','side',790+(zz-.02)*1500,330+315*t)
   rr.append(m.vert((xx,y,zz),(math.cos(ang),0,-math.sin(ang)),B['head'],uv=uv))
  rear.append(rr)
 for i in range(R-1):
  for q in range(C-1):m.quad(front[i][q],front[i][q+1],front[i+1][q+1],front[i+1][q])
  for q in range(D-1):m.quad(rear[i][q],rear[i][q+1],rear[i+1][q+1],rear[i+1][q])
 for i,sg in [(0,1),(-1,-1)]:
  ring=front[i]+rear[i][1:-1];ct=m.vert(np.mean([m.p[k] for k in ring],0)+np.array([0,.004*sg,0]),(0,sg,0),B['head'],'skin')
  for k in range(len(ring)):m.tri(ct,ring[k],ring[(k+1)%len(ring)])
 # Visible neck follows source tapered anatomy, brow/headband/crown covered by hair.
 m.mark('neck')
 # A continuous neck shell overlaps inside head jaw and robe opening. Its top
 # follows the HEAD bone, central section follows NECK, bottom follows SPINE.
 # This removes visible moving seam without lengthening the rig.
 rings=[];nr=16
 for yy,zz,rx,rz,bs,ws in [
  (1.395,.014,.084,.085,[B['spine_03'],B['neck_01'],B['head'],0],[.85,.15,0,0]),
  (1.445,.021,.076,.082,[B['spine_03'],B['neck_01'],B['head'],0],[.35,.65,0,0]),
  (1.492,.027,.061,.069,[B['spine_03'],B['neck_01'],B['head'],0],[0,.90,.10,0]),
  (1.540,.005,.057,.051,[B['spine_03'],B['neck_01'],B['head'],0],[0,.50,.50,0]),
  (1.582,.006,.060,.046,[B['spine_03'],B['neck_01'],B['head'],0],[0,.08,.92,0])]:
  row=[]
  for i in range(nr):
   t=TAU*i/nr;row.append(m.vert((rx*math.cos(t),yy,zz+rz*math.sin(t)),(math.cos(t),0,math.sin(t)),(bs,ws),'skin'))
  rings.append(row)
 for k in range(len(rings)-1):
  for q in range(nr):m.quad(rings[k][q],rings[k][(q+1)%nr],rings[k+1][(q+1)%nr],rings[k+1][q])
 for sg in [-1,1]:
  # Attached ear with exact side art in two relief layers.
  k=len(m.f);m.ellipsoid((sg*.105,1.632,.026),(.026,.058,.033),B['head'],'skin',8,5);m.ellipsoid((sg*.122,1.634,.029),(.013,.041,.022),B['head'],'skin_dark',6,4)
 m.mark('hair')
 # Rounded cap and layered swept source hairstyle instead of an oversized round lump.
 m.loft([(1.566,0,-.042,.091,.068),(1.64,0,-.048,.107,.091),(1.73,0,-.016,.111,.102),(1.79,0,-.010,.092,.082),(1.822,0,-.011,.052,.050),(1.834,0,-.015,.009,.012)],B['head'],'hair_dark',16)
 # Three-dimensional tapered locks follow source swept crown, profile and ragged nape.
 # Individual curved locks use source hair pixel swatches and texture direction.
 for i in range(17):
  t=i/16;ang=math.pi*(.03+.94*t);sg=1 if t>.5 else -1
  x=.127*math.cos(ang);z=-.005+.11*math.sin(ang)
  m.tube([(x*.24-.025,1.868+.016*math.sin(i*1.3),z*.25-.010),(x*.75-.021,1.861-.017*abs(x)/.127,z*.81+.012),(x*1.06-.012,1.791+.013*math.sin(i*1.7),z*1.06+.025),(x*1.18,1.793-.043*(abs(x)/.127)**2,z*1.12+.022)],[.027,.032,.024,.002],B['head'],'hair',7,.78)
 for i in range(14):
  ang=math.pi+math.pi*i/13;xx=.125*math.cos(ang);zz=-.025+.105*math.sin(ang)
  m.tube([(xx*.24-.016,1.859+.012*math.sin(i*1.1),zz*.25),(xx*.89-.012,1.815,zz*.94),(xx*1.06,1.705,zz*1.16),(xx*1.18,1.584-.025*(i%3),zz+.005)],[.027,.032,.024,.002],B['head'],'hair',7,.78)
 for sg in [-1,1]:
  for i in range(3):
   m.tube([(sg*(.072+.015*i),1.813-.015*i,.095),(sg*(.124+.006*i),1.746-.016*i,.083),(sg*(.142+.007*i),1.661-.027*i,.068),(sg*(.132+.016*i),1.573-.018*i,.027)],[.025,.026,.020,.002],B['head'],'hair',7,.78)
 # Distinct teal forehead band wraps entirely and knots behind.
 m.mark('hair')
 for i in range(5):
  x=-.095+i*.032
  m.tube([(x+.055,1.872-.008*i,.036),(x+.022,1.843-.009*i,.091),(x-.018,1.784-.010*i,.135),(x-.047,1.794-.004*i,.150)],[.020,.028,.019,.0015],B['head'],'hair',7,.77)
 m.mark('band');m.loft([(1.714,0,.008,.136,.131),(1.745,0,.009,.139,.132),(1.773,0,.005,.130,.125)],B['head'],'band',16,False)
 m.ellipsoid((0,1.744,-.126),(.033,.031,.023),B['head'],'band',8,4)
 for sg in [-1,1]:m.panel([(sg*.008,1.742,-.143),(sg*.046,1.722,-.150),(sg*.032,1.667,-.160),(sg*.002,1.715,-.143)],B['head'],'band','band',.006,(0,0,-1))
def clothes(m,a,B,pos):
 m.mark('torso');k=len(m.f)
 # Continuous fitted source robe follows waist/shoulder shape, V-neck shown on actual front.
 m.loft([(.955,0,.0,.148,.105),(1.055,0,.002,.151,.106),(1.18,0,.006,.165,.111),(1.30,0,.005,.192,.116),(1.40,0,.005,.211,.109),(1.47,0,.009,.133,.082)],B['spine_03'],'dark',14,False)
 # Actual exposed V triangular chest and thick draped lapels, not flat texture alone.
 m.panel([(-.073,1.465,.094),(.073,1.465,.094),(0,1.295,.139)],B['spine_03'],'skin','skin',.009,(0,0,1),.01)
 for sg in [-1,1]:m.sculpt_plate([(sg*.078,1.474,.100),(sg*.127,1.463,.102),(sg*.087,1.342,.129),(-sg*.065,1.165,.129),(-sg*.094,1.193,.134),(sg*.030,1.346,.140)],B['spine_03'],'dark','rag',.013,(0,0,1),.012,.06)
 a.project(m,k,'torso',box((214,174,389,358),(755,186,827,357),(1130,177,1360,357)))
 # Asymmetric heavy leather cross strap in front/rear, thick worn bronze trim.
 m.mark('straps')
 k=len(m.f);m.panel([(.157,1.45,.117),(.198,1.42,.109),(.114,1.265,.141),(-.113,1.047,.125),(-.148,1.080,.123),(.073,1.305,.135)],B['spine_03'],'leather','trim',.012,(0,0,1),.045);a.project(m,k,'front_strap',box((246,192,375,354),(753,191,828,356),(1185,190,1332,357)))
 for sg in [-1,1]:
  m.panel([(sg*.142,1.457,-.101),(sg*.184,1.425,-.106),(-sg*.112,1.067,-.122),(-sg*.147,1.085,-.118)],B['spine_03'],'leather','trim',.010,(0,0,-1),.04)
 # Waist belt and real diamond buckle.
 m.mark('belt');k=len(m.f);m.loft([(.925,0,0,.167,.125),(.966,0,0,.180,.133),(1.029,0,0,.180,.132),(1.064,0,0,.163,.120)],B['pelvis'],'leather',14,False);a.project(m,k,'belt',box((222,357,376,405),(714,361,831,408),(1156,360,1321,402)))
 m.sculpt_plate([(-.059,.993,.151),(0,1.050,.157),(.059,.993,.151),(0,.936,.157)],B['pelvis'],'leather','trim',.018,(0,0,1),.014,.15)
 for sg in [-1,1]:
  side='l' if sg==1 else 'r';A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];axis=unit(E-A);k=len(m.f);ub=B['upperarm_'+side];lb=B['lowerarm_'+side]
  # Ragged sleeves on both arms; single RIGHT shoulder layered worn plates.
  m.mark('sleeves');c=A+axis*.09;x,y,z=c
  m.tube([A-axis*.025,A+axis*.035,A+axis*.12,A+axis*.17],[.080,.086,.081,.072],ub,'dark',10)
  for facez in [-1,1]:
   m.panel([(x-sg*.079,y+.025,z+facez*.064),(x+sg*.075,y+.022,z+facez*.072),(x+sg*.100,y-.086,z+facez*.078),(x+sg*.052,y-.150,z+facez*.091),(x+sg*.011,y-.102,z+facez*.090),(x-sg*.012,y-.156,z+facez*.081),(x-sg*.075,y-.075,z+facez*.076)],ub,'sleeve_rag','rag',.007,(sg*.26,0,facez))
  if sg<0:a.project(m,k,'sleeves_'+side,box((143,241,230,350),(699,240,790,350),(1302,249,1385,350)))
  if sg<0:
   m.mark('shoulder');k=len(m.f)
   for l in range(3):
    C=A+axis*(.015+l*.071);x,y,z=C
    for q in [-1,1]:
     m.sculpt_plate([(x-sg*.052,y+.060,z+q*.076),(x+sg*.030,y+.105-l*.013,z+q*.076),(x+sg*.143-l*.014*sg,y+.025,z+q*.089),(x+sg*.148-l*.014*sg,y-.044,z+q*.096),(x+sg*.051,y-.060,z+q*.113),(x-sg*.055,y-.035,z+q*.089)],ub,'metal','trim',.014,(sg*.20,.12,q),.014,.08)
   a.project(m,k,'single_plate',box((143,154,266,287),(691,169,831,286),(1259,153,1384,284)))
  # Forearm natural taper & six separate wrap bands, source skin mesh retained.
  m.mark('wrap');k=len(m.f);d=H-E
  for l in range(5):
   C=E+d*(.30+l*.105);m.tube([C-d*.026,C+d*.034],[.048-l*.003,.049-l*.003],lb,'wrap',9)
  a.project(m,k,'wrap_'+side,box((88,357,155,444) if sg<0 else (443,356,510,442),(709,356,778,437),(1022,356,1097,440) if sg>0 else (1382,356,1450,441)))
  # Fitted trouser legs (not bone tubes); upper fabric tied to original leg weights.
  m.mark('pants');th=B['thigh_'+side];cb=B['calf_'+side];fb=B['foot_'+side];K=pos['calf_'+side];F=pos['foot_'+side];T=pos['thigh_'+side];q=K-T;k=len(m.f)
  m.tube([T,T+q*.3,T+q*.6,K+q*.05],[.094,.089,.078,.067],[th,th,th,cb],'dark',10);m.tube([K-q*.03,K+(F-K)*.23,K+(F-K)*.46],[.068,.064,.062],cb,'dark',10);a.project(m,k,'pants_'+side,box((178,592,259,787) if sg<0 else (343,592,424,787),(714,601,803,789),(1106,596,1188,788) if sg>0 else (1304,595,1393,789)))
  # Long rough cloth layers from belt to above boot, straddled panels with jagged hem.
  m.mark('rag_layers');k=len(m.f)
  x=sg*.135
  for layer in range(3):
   Y=.994-layer*.119;z=.138+layer*.013
   for q in [-1,1]:
    m.panel([(x-sg*.060,Y,z*q),(x+sg*.044,Y+.031,z*q),(x+sg*.105,Y-.105,z*q),(x+sg*.136,Y-.261,z*q),(x+sg*.089,Y-.206,z*q),(x+sg*.063,Y-.315,z*q),(x+sg*.025,Y-.239,z*q),(x-sg*.051,Y-.178,z*q)],th,'rag' if layer%2 else 'dark','rag',.007,(sg*.38,0,q),.045)
  a.project(m,k,'rags_'+side,box((159,392,279,741) if sg<0 else (331,392,432,741),(681,406,832,752),(1111,397,1219,742) if sg>0 else (1283,396,1386,742)))
  # Grounded boot shell, cuff, leather straps and shaped sole. Ball joint forefoot
  # geometry weighted to matching source foot so toe flex works.
  m.mark('boots');k=len(m.f);x,y,z=F;d=K-F
  m.tube([F+d*.10,F+d*.27,F+d*.45,F+d*.62],[.065,.070,.078,.080],cb,'leather',12)
  m.loft([(F[1]+.228,x,z,.086,.085),(F[1]+.248,x,z,.096,.096),(F[1]+.293,x,z,.094,.092),(F[1]+.304,x,z,.079,.078)],cb,'leather',12,False)
  for l in range(3):
   c=F+d*(.16+.11*l);m.tube([c-d*.027,c+d*.028],[.073+l*.003,.075+l*.003],cb,'leather',10)
  m.loft([(.006,x,z+.064,.082,.139),(.018,x,z+.064,.084,.141),(.056,x,z+.070,.080,.136),(.093,x,z+.058,.075,.120),(.145,x,z+.021,.057,.076)],fb,'leather',14);a.project(m,k,'boots_'+side,box((148,776,254,978) if sg<0 else (345,777,454,978),(692,775,860,978),(1082,776,1191,978) if sg>0 else (1292,776,1402,978)))
  # Thin cuff and real sole outline remain dark separate material regions in atlas.
  m.loft([(.002,x,z+.068,.085,.144),(.017,x,z+.068,.085,.144)],fb,'sole',14)
 # Shared tall teal torn central panel front/back, pelvis weighted top anchors.
 m.mark('teal_tabard');k=len(m.f)
 for q in [-1,1]:
  z=q*.165
  m.panel([(-.067,.966,z),(.067,.966,z),(.064,.737,z*1.05),(.052,.506,z*1.1),(.018,.570,z*1.12),(.001,.423,z*1.12),(-.022,.516,z*1.13),(-.054,.489,z*1.1),(-.061,.720,z*1.03)],B['pelvis'],'cloth','cloth',.005,(0,0,q),.032)
 a.project(m,k,'teal_tabard',box((271,405,337,747),(675,410,848,750),(1210,407,1280,748)))
def main():
 base,br=read_glb(source('human_m.glb'));a=ZAtlas();m=Mesh(a);gp=global_pos(base);skin=base['skins'][0];B={base['nodes'][i]['name']:k for k,i in enumerate(skin['joints'])};pos={base['nodes'][i]['name']:gp[i] for i in skin['joints']}
 arms=skinbody(m,base,br,a,B,pos);face(m,a,B);clothes(m,a,B,pos);p,n,u,q,wt,f,bad=m.arrays();print('triangles',len(f),m.groups,flush=True);assert len(f)<=16000,len(f)
 # New glTF container references only exact source rig, one atlas and six chosen clips.
 nodes=copy.deepcopy(base['nodes'][:70]);assert len(skin['joints'])==69 and max(skin['joints'])<70
 for z in nodes:
  if 'children' in z:z['children']=[i for i in z['children'] if i<70]
 nodes[0].setdefault('children',[]).append(70);nodes.append({'name':'zombie_mesh','mesh':0,'skin':0})
 j={'asset':{'version':'2.0','generator':'Three Act War source-specific zombie maker'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'meshes':[],'skins':[],'materials':[],'images':[],'textures':[],'samplers':[],'accessors':[],'bufferViews':[],'buffers':[{'byteLength':0}],'animations':[]}
 w=Writer(j,b'');att={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(u,'VEC2',target=34962),'JOINTS_0':w.arr(q,'VEC4',5123,34962),'WEIGHTS_0':w.arr(wt,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'zombie','primitives':[{'attributes':att,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}]
 sk=copy.deepcopy(skin);sk['inverseBindMatrices']=w.arr(access(base,br,skin['inverseBindMatrices']),'MAT4');w.j['skins']=[sk]
 w.j['images']=[{'name':'zombie_source_atlas','bufferView':w.view(a.bytes()),'mimeType':'image/png'}];w.j['textures']=[{'source':0,'sampler':0}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['materials']=[{'name':'zombie_source_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.80}}]
 report={}
 for clip,want in MOVES.items():
  old=next(x for x in base['animations'] if x['name']==want);z={'name':clip,'channels':[],'samplers':[]}
  for c in old['channels']:
   if c['target']['node']>=70:continue
   x=old['samplers'][c['sampler']];tt=access(base,br,x['input']);vv=access(base,br,x['output']);it=w.arr(tt,'SCALAR',limits=True);ov=w.arr(vv,base['accessors'][x['output']]['type'])
   z['channels'].append({'sampler':len(z['samplers']),'target':copy.deepcopy(c['target'])});z['samplers'].append({'input':it,'output':ov,'interpolation':x.get('interpolation','LINEAR')})
  w.j['animations'].append(z);report[clip]={'source':want,'channels':len(z['channels']),'full_track_data_exact':True,'duration':float(max(access(base,br,s['input']).max() for s in old['samplers']))}
 out=ROOT/'output';out.mkdir(exist_ok=True);w.save(out/'zombie.glb');raw=(out/'zombie.glb').read_bytes();receipt={'role':'zombie','source_git':SOURCES,'runtime_claw_mapping':{'ogre.gd':'9717d659a450ef9ba4ddee6327c97e4078a58969','ogres.json':'fb9f6ef5dc45a431d0048e3482bd1c70e39d37b5','human.gd':'24f0ef53c5de14d8a59eaf63a02f47060cc7c48a','explanation':'Existing Sea Ledger ghoul CLAW hides weapons; dagger_1 is actual runtime claw attack rotation source. No weapon geometry, source fingers remain open; no named zombie animation exists.'},'triangles':len(f),'groups':m.groups,'exact_source_arm_hand_triangles':arms,'material_count':1,'atlas':[2048,2048],'joint_count':69,'animations':report,'source_projection_faces':a.counts,'removed_degenerate_triangles':bad,'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw),'review_status':'REVIEW_PENDING_ACTUAL_NATIVE'}
 (out/'zombie_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt['sha256'],receipt['triangles'])
if __name__=='__main__':main()
