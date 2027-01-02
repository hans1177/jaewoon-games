"""Source-specific existing ghoul card: approved art, actual original Sea Ledger ghoul rig/claws."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
ROOT=Path(__file__).resolve().parent
SOURCES={'ghoul.png':'09f18cb2f80b6c8bf02a4a2bab967f64d1c7d5c0','ghoul_face.png':'0df0fd0e72c1e5072144ec4f119d3dff31b9cc07','ghoul.webp':'3be26645524306d12f457dcfed731401aef604c1','ghoul.glb':'f5e0c88234cebe8598d809aed2bd5ab1b8dbafc9','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
MOVES={'idle':'dagger_guard','walk':'walk','run':'run','attack':'dagger_2','hit':'hit','death':'die_back'}
def source(name):
 raw=(ROOT/'input'/name).read_bytes();assert sha_git(raw)==SOURCES[name],name;return raw
class GAtlas:
 def __init__(self):
  self.art=np.array(Image.open(io.BytesIO(source('ghoul.png'))).convert('RGB'));self.face=np.array(Image.open(io.BytesIO(source('ghoul_face.png'))).convert('RGB'));self.img=Image.new('RGB',(2048,2048),(91,80,83));self.patches={};self.counts={}
  self.bboxes={'front':(0,0,600,1024),'side':(620,0,920,1024),'rear':(960,0,1536,1024)}
  for view,(x0,y0,x1,y1) in self.bboxes.items():
   a=remove_backdrop(Image.fromarray(self.art[y0:y1,x0:x1]));self.img.paste(a,(x0,y0));self.patches['body_'+view]=(x0,y0,x1-x0,y1-y0)
  self.fboxes={'front':(0,0,505,1024),'side':(505,0,1009,1024),'rear':(1009,0,1536,1024)}
  for i,(view,(x0,y0,x1,y1)) in enumerate(self.fboxes.items()):
   a=remove_backdrop(Image.fromarray(self.face[y0:y1,x0:x1])).resize((500,800),Image.Resampling.LANCZOS);self.img.paste(a,(i*505,1024));self.patches['face_'+view]=(i*505,1024,500,800)
  for i,(name,im,box) in enumerate([('skin',self.art,(451,367,466,391)),('skin_dark',self.face,(260,683,288,719)),('hair',self.face,(1179,362,1205,413)),('hair_dark',self.face,(1286,465,1308,515)),('teal',self.art,(302,192,334,217)),('teal_dark',self.art,(284,456,313,499)),('dark',self.art,(271,279,304,308)),('rag',self.art,(222,467,249,497)),('belt',self.art,(325,363,342,374)),('trim',self.art,(292,359,302,366)),('claw',self.art,(68,600,85,614)),('teeth',self.face,(254,533,278,544)),('mouth',self.face,(280,557,293,569)),('ear',self.face,(444,407,469,431)),('eye',self.face,(211,414,228,433)),('nail',self.art,(200,918,216,926))]):
   x0,y0,x1,y1=box;X=1540+(i%3)*168;Y=12+(i//3)*175;self.img.paste(Image.fromarray(im[y0:y1,x0:x1]).resize((160,160),Image.Resampling.LANCZOS),(X,Y));self.patches[name]=(X,Y,160,160)
 def uv(self,name,u=.5,v=.5):
  x,y,w,h=self.patches[name];return ((x+np.clip(u,.002,.998)*w)/2048,(y+np.clip(v,.002,.998)*h)/2048)
 def sample(self,name,p):return self.uv(name,.18+.64*((p[0]*2.1+p[2]*1.7+.5)%1),.18+.64*((p[1]*1.3+p[2]*.4+.5)%1))
 def pix(self,family,view,x,y):
  box=(self.bboxes if family=='body' else self.fboxes)[view];return self.uv(family+'_'+view,(x-box[0])/(box[2]-box[0]),(y-box[1])/(box[3]-box[1]))
 def bytes(self):
  z=io.BytesIO();self.img.save(z,format='PNG',optimize=True);return z.getvalue()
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
def source_arms(m,j,b,a,B,pos):
 # Actual source Ghoul anatomy and hooked claws, not human hand or zombie proxy.
 names=[j['nodes'][i]['name'] for i in j['skins'][0]['joints']];report={}
 for md in j['meshes']:
  p=md['primitives'][0];at=p['attributes'];v=access(j,b,at['POSITION']);n=access(j,b,at['NORMAL']);J=access(j,b,at['JOINTS_0']);W=access(j,b,at['WEIGHTS_0']);f=access(j,b,p['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)]
  arm=np.array([any(t in names[k] for t in ['hand_','index_','pinky_','ring_','middle_','thumb_']) for k in dom]);sel=f[arm[f].sum(1)>=2];ids=np.unique(sel.ravel());idx={};m.mark('source_claws' if md['name']=='bits' else 'source_arms_hands')
  for i in ids:idx[i]=m.vert(v[i],n[i],(J[i],W[i]),mat='claw' if md['name']=='bits' else 'skin')
  for q in sel:m.tri(*(idx[i] for i in q))
  report[md['name']]={'triangles':len(sel),'vertices':len(ids)}
 # Original source body contains robe-derived cutouts along the arms. Keep exact
 # native distal hand and hook-claw triangles; rebuild uncovered flesh continuously
 # over the actual original Ghoul arm joints, including a 50mm overlapping wrist.
 m.mark('bare_arm_flesh')
 for s in ['l','r']:
  A=pos['upperarm_'+s];E=pos['lowerarm_'+s];H=pos['hand_'+s];d=E-A;e=H-E;u=B['upperarm_'+s];l=B['lowerarm_'+s];h=B['hand_'+s];cl=B['clavicle_'+s];mix=lambda a,b,t:((a,b,0,0),(1-t,t,0.,0.))
  m.tube([A-d*.17,A+d*.05,A+d*.25,A+d*.55,A+d*.83,E,E+d*.10],[.071,.068,.065,.055,.046,.045,.049],[mix(cl,u,.5),u,u,u,u,mix(u,l,.45),mix(u,l,.75)],'skin',18,.82)
  m.tube([E-e*.12,E+e*.06,E+e*.22,E+e*.43,E+e*.68,E+e*.89,H+unit(e)*.065],[.049,.052,.064,.053,.040,.032,.037],[mix(u,l,.70),l,l,l,l,mix(l,h,.35),h],'skin',18,.82)
  # Distinct bony elbow bulge and two foreground forearm muscle ridges.
  m.ellipsoid(E+np.array([0,0,.019]),(.040,.041,.039),l,'skin',10,5)
 return report
def build_face(m,a,B):
 m.mark('face');F=[];R=[];RR=29;CC=27;DD=18
 # Exact approved front landmarks: bald high forehead, cyan eyes, recessed nasal
 # sockets, skull-cheek relief, tooth row and angular pointed chin. 3D depth from side.
 for i in range(RR):
  t=i/(RR-1);y=2.115-t*.334;w=np.interp(t,[0,.08,.22,.39,.49,.58,.67,.77,.88,.96,1],[.074,.102,.119,.126,.128,.119,.102,.096,.083,.060,.035])
  z0=np.interp(t,[0,.12,.28,.40,.53,.60,.67,.78,.87,.96,1],[.132,.185,.215,.220,.217,.214,.232,.225,.217,.204,.190]);edge=np.interp(t,[0,.5,1],[.024,.026,.073]);back=np.interp(t,[0,.27,.55,.8,1],[-.048,-.083,-.071,-.005,.070])
  def zf(x):
   u=x/w;z=z0-(z0-edge)*abs(u)**2.25
   for sx in [-.062,.062]:
    z-=.048*math.exp(-(((x-sx)/.032)**2+((t-.55)/.075)**2))
    z+=.020*math.exp(-(((x-sx*1.33)/.024)**2+((t-.63)/.057)**2))
    z+=.014*math.exp(-(((x-sx*.80)/.035)**2+((t-.46)/.048)**2))
    z-=.025*math.exp(-(((x-sx*1.17)/.027)**2+((t-.72)/.06)**2))
   z+=.023*math.exp(-((x/.021)**2+((t-.65)/.065)**2))
   for sx in [-.013,.013]:z-=.019*math.exp(-(((x-sx)/.010)**2+((t-.67)/.03)**2))
   z-=.021*math.exp(-((x/.063)**8+((t-.83)/.050)**2))
   return z
  row=[];rear=[]
  for q in range(CC):
   x=-w+2*w*q/(CC-1);z=zf(x);dx=.001;dz=(zf(min(w,x+dx))-zf(max(-w,x-dx)))/max(1e-8,min(w,x+dx)-max(-w,x-dx));uv=a.pix('face','front',286+x/.00105,188+438*t);row.append(m.vert((x,y,z),(-dz,.01,1),B['head'],uv=uv))
  for q in range(DD):
   ang=math.pi*q/(DD-1);x=w*math.cos(ang);z=edge+(back-edge)*math.sin(ang)
   if q in (0,DD-1):z=zf(x)
   uv=a.pix('face','side',835+(z-.02)*780,188+438*t);rear.append(m.vert((x,y,z),(math.cos(ang),0,-math.sin(ang)),B['head'],uv=uv))
  F.append(row);R.append(rear)
 for i in range(RR-1):
  for q in range(CC-1):m.quad(F[i][q],F[i][q+1],F[i+1][q+1],F[i+1][q])
  for q in range(DD-1):m.quad(R[i][q],R[i][q+1],R[i+1][q+1],R[i+1][q])
 for i,sg in [(0,1),(-1,-1)]:
  ring=F[i]+R[i][1:-1];ct=m.vert(np.mean([m.p[k] for k in ring],0)+np.array([0,.004*sg,0]),(0,sg,0),B['head'],'skin')
  for k in range(len(ring)):m.tri(ct,ring[k],ring[(k+1)%len(ring)])
 # Real tooth relief follows visible source tooth band; no gore, external props, or generic smile.
 m.mark('teeth')
 for row in [0,1]:
  for i in range(10):
   x=(i-4.5)*.0125;y=1.843-row*.018+.004*abs(x)/.06;z=.225-.022*(abs(x)/.063)**1.6
   m.ellipsoid((x,y,z),(.0066,.0094,.0075),B['head'],'teeth',6,3)
 # Ears taper to source characteristic lateral points.
 m.mark('ears')
 for s in [-1,1]:
  m.sculpt_plate([(s*.103,1.955,.040),(s*.175,1.982,.024),(s*.217,1.999,.005),(s*.188,1.942,.031),(s*.120,1.888,.042)],B['head'],'ear','skin_dark',.008,(s*.4,0,1),.012,.06)
  m.panel([(s*.122,1.952,.054),(s*.188,1.986,.023),(s*.153,1.927,.054),(s*.125,1.917,.058)],B['head'],'skin_dark','ear',.004,(s*.4,0,1))
 # Continuous actual long neck, upper rings safely behind jaw.
 m.mark('neck');rings=[]
 for yy,zz,rx,rz,weights in [(1.51,.005,.089,.086,[.85,.15,0,0]),(1.60,.016,.070,.071,[.35,.65,0,0]),(1.70,.026,.060,.061,[0,.8,.2,0]),(1.79,.025,.058,.058,[0,.45,.55,0]),(1.85,.025,.061,.055,[0,.08,.92,0])]:
  rings.append([m.vert((rx*math.cos(TAU*q/16),yy,zz+rz*math.sin(TAU*q/16)),(math.cos(TAU*q/16),0,math.sin(TAU*q/16)),([B['spine_03'],B['neck_01'],B['head'],0],weights),'skin_dark') for q in range(16)])
 for i in range(len(rings)-1):
  for k in range(16):m.quad(rings[i][k],rings[i][(k+1)%16],rings[i+1][(k+1)%16],rings[i+1][k])
 # Long layered dark hair, behind sides only so the bald forehead remains visible.
 m.mark('hair');m.loft([(1.73,0,-.064,.105,.045),(1.83,0,-.057,.122,.071),(1.96,0,-.046,.133,.086),(2.055,0,-.026,.108,.081),(2.11,0,-.018,.061,.066),(2.133,0,-.015,.012,.016)],B['head'],'hair_dark',18,False)
 for i in range(19):
  ang=math.pi+math.pi*i/18;xx=.131*math.cos(ang);zz=-.053+.090*math.sin(ang);end=1.61+.07*abs(math.cos(ang))+.037*math.sin(i*1.7)
  m.tube([(xx*.18,2.134+.012*math.sin(i*.8),zz*.15),(xx*.83,2.099,zz*.80),(xx*1.09,2.008,zz*1.08),(xx*1.12,1.855,zz*1.15),(xx*1.04,end,zz*1.16)],[.020,.029,.025,.019,.0015],B['head'],'hair',7,.65)
 for s in [-1,1]:
  for i in range(5):
   x=s*(.094+.012*i);front=.105-.021*i
   m.tube([(x*.38,2.137-.012*i,.020),(x*.95,2.078-.010*i,front*.65),(x*1.13,1.985,front),(x*1.12,1.825-.012*i,front*.90),(x*1.02,1.625+.023*i,front*.65)],[.018,.025,.023,.019,.001],B['head'],'hair',7,.65)
 # Tapered crown tuft characteristic to approved head.
 for s in [-1,1]:
  m.tube([(s*.018,2.127,-.013),(s*.044,2.151,-.024),(s*.075,2.160,-.046),(s*.105,2.143,-.068)],[.012,.014,.009,.001],B['head'],'hair',6,.65)
def legs(m,a,B,pos):
 for s in ['l','r']:
  m.mark('bare_legs');th=B['thigh_'+s];cb=B['calf_'+s];fb=B['foot_'+s];bb=B['ball_'+s];T=pos['thigh_'+s];K=pos['calf_'+s];F=pos['foot_'+s];d=K-T;e=F-K;q=1 if s=='l' else -1;k=len(m.f)
  blend=lambda a,b,t:((a,b,0,0),(1-t,t,0.,0.))
  # Muscular exposed thighs, bony patella, high bulged calves, slender ankles.
  m.tube([T-d*.09,T+d*.10,T+d*.33,T+d*.61,K-d*.09,K+e*.045],[.079,.084,.079,.072,.065,.067],[th,th,th,th,blend(th,cb,.35),blend(th,cb,.70)],'skin',16,.88)
  m.ellipsoid(K+np.array([0,.0,.032]),(.054,.059,.037),cb,'skin',10,6)
  m.tube([K-e*.07,K+e*.09,K+e*.30,K+e*.53,K+e*.74,K+e*.94,F+e*.02],[.063,.073,.089,.076,.050,.052,.052],[blend(th,cb,.62),cb,cb,cb,cb,blend(cb,fb,.45),fb],'skin',16,.86)
  a.project(m,k,'leg_'+s,box((349,580,410,884) if q>0 else (199,581,267,884),(701,588,770,881),(1128,583,1196,884) if q>0 else (1269,583,1337,884)))
  m.mark('bare_feet');k=len(m.f);x,y,z=F
  m.loft([(.005,x,z+.067,.080,.129),(.025,x,z+.075,.083,.134),(.060,x,z+.063,.077,.118),(.105,x,z+.045,.060,.087),(.151,x,z+.002,.047,.054)],fb,'skin',16)
  # Five individual rounded toe tips, weighted to existing ball joint, not shoes.
  for i in range(5):
   tx=x+q*(i-1.9)*.027;rad=.018 if i<2 else .0148;tz=z+.177-(i*.011 if i>0 else 0)
   m.ellipsoid((tx,.026,tz),(rad,.022,.035-i*.002),bb,'skin',10,6)
   m.ellipsoid((tx,.038,tz+.021),(rad*.68,.0045,.012),bb,'nail',7,3)
  a.project(m,k,'feet_'+s,box((365,853,443,938) if q>0 else (165,851,244,938),(669,848,842,937),(1091,853,1175,938) if q>0 else (1293,853,1372,938)))
def clothes(m,a,B,pos):
 m.mark('torso');k=len(m.f);rings=[]
 for y,z,rx,rz,bb in [(1.01,0,.141,.111,B['pelvis']),(1.12,0,.145,.113,B['spine_01']),(1.25,.006,.160,.121,B['spine_02']),(1.38,.014,.190,.129,B['spine_03']),(1.50,.009,.224,.119,B['spine_03']),(1.57,.004,.140,.094,B['spine_03'])]:
  rings.append([m.vert((rx*math.cos(TAU*q/16),y,z+rz*math.sin(TAU*q/16)),(math.cos(TAU*q/16),0,math.sin(TAU*q/16)),bb,'dark') for q in range(16)])
 for i in range(len(rings)-1):
  for q in range(16):m.quad(rings[i][q],rings[i][(q+1)%16],rings[i+1][(q+1)%16],rings[i+1][q])
 a.project(m,k,'dark_tunic',box((237,220,376,361),(757,231,813,359),(1168,247,1312,361)))
 # Actual wrap seams and source dark lapels, no armor or weapon.
 m.mark('wrap_tunic');k=len(m.f)
 m.panel([(.155,1.51,.128),(.198,1.475,.128),(.094,1.343,.15),(-.077,1.21,.147),(-.131,1.24,.141),(.035,1.38,.151)],B['spine_03'],'dark','rag',.010,(0,0,1),.025)
 m.panel([(-.14,1.32,.13),(-.113,1.27,.144),(.115,1.151,.126),(.14,1.20,.136)],B['spine_02'],'dark','dark',.007,(0,0,1),.02)
 a.project(m,k,'wrap_tunic',box((254,240,366,353),(750,242,811,353),(1176,241,1296,352)))
 # Source ragged teal cowl, layered broad drape across shoulders and rear cape.
 m.mark('cowl');k=len(m.f)
 m.weighted_collar([(1.49,0,.005,.224,.141,.0,.035),(1.56,0,.010,.193,.129,.15,.045),(1.64,0,.012,.127,.108,.65,.025),(1.675,0,.016,.108,.092,.85,.00)],B['spine_03'],B['neck_01'],'teal',18,.014)
 for s in [-1,1]:
  side='l' if s==1 else 'r';ub=B['upperarm_'+side]
  for fr in [-1,1]:
   # Clavicle-bound cloth that hangs over the shoulder yet follows actual upperarm.
   z=.132*fr
   m.sculpt_plate([(s*.065,1.62,z),(s*.192,1.64,z*.86),(s*.266,1.57,z*.77),(s*.302,1.465,z*.88),(s*.238,1.501,z*1.06),(s*.245,1.403,z*1.13),(s*.174,1.475,z*1.10),(s*.122,1.388,z*1.12),(s*.068,1.505,z*1.10)],ub,'teal','teal_dark',.010,(s*.26,.1,fr),.017,.08)
  m.panel([(s*.119,1.58,.143),(s*.011,1.49,.168),(-s*.071,1.42,.163),(-s*.033,1.34,.165),(s*.077,1.41,.164),(s*.155,1.53,.15)],B['spine_03'],'teal','teal_dark',.009,(0,0,1),.045)
 # Rear central jagged cowl hangs lower like the approved back view.
 m.panel([(-.179,1.57,-.147),(0,1.51,-.177),(.179,1.57,-.147),(.147,1.37,-.158),(.102,1.41,-.171),(.069,1.28,-.168),(0,1.365,-.174),(-.052,1.249,-.168),(-.095,1.407,-.169),(-.145,1.347,-.157)],B['spine_03'],'teal','teal_dark',.009,(0,0,-1),.04)
 a.project(m,k,'teal_cowl',box((177,159,426,334),(655,158,831,365),(1111,160,1364,366)))
 m.mark('belt');k=len(m.f)
 m.loft([(.955,0,.002,.145,.111),(.974,0,.003,.158,.125),(1.034,0,.003,.158,.125),(1.050,0,.001,.147,.114)],B['pelvis'],'belt',16,False);a.project(m,k,'belt',box((253,355,364,383),(742,350,818,387),(1175,354,1285,380)))
 m.panel([(-.047,1.045,.142),(.047,1.045,.142),(.047,.970,.148),(-.047,.970,.148)],B['pelvis'],'trim','belt',.015,(0,0,1),.10)
 m.panel([(-.026,1.027,.161),(.028,1.027,.161),(.028,.985,.161),(-.026,.985,.161)],B['pelvis'],'belt','belt',.009,(0,0,1))
 for s in [-1,1]:
  side='l' if s==1 else 'r';th=B['thigh_'+side];m.mark('rag_layers');k=len(m.f);x=s*.106
  for layer in range(2):
   Y=.996-layer*.125;z=.125+layer*.016
   for fr in [-1,1]:
    m.panel([(x-s*.052,Y,z*fr),(x+s*.064,Y+.016,z*fr),(x+s*.131,Y-.115,z*fr),(x+s*.140,Y-.277,z*fr),(x+s*.092,Y-.226,z*fr),(x+s*.066,Y-.338,z*fr),(x+s*.025,Y-.263,z*fr),(x-s*.047,Y-.173,z*fr)],th,'dark','rag',.006,(s*.38,0,fr),.035)
  a.project(m,k,'rags_'+side,box((211,381,282,613) if s<0 else (337,381,411,613),(693,384,811,619),(1142,381,1210,613) if s>0 else (1285,380,1361,614)))
 m.mark('teal_tabard');k=len(m.f)
 for fr in [-1,1]:
  z=.147*fr
  m.panel([(-.061,.988,z),(.061,.988,z),(.065,.763,z*1.035),(.054,.549,z*1.055),(.024,.611,z*1.06),(0,.402,z*1.055),(-.026,.503,z*1.07),(-.047,.513,z*1.04),(-.058,.731,z*1.03)],B['pelvis'],'teal_dark','teal',.004,(0,0,fr),.025)
 a.project(m,k,'teal_tabard',box((278,384,352,710),(670,382,831,714),(1188,380,1286,719)))
def checker_degenerate_mask(p,f):
 # Same normalized weld resolution as exact main glbcheck.py.
 _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f]
 return (g[:,0]==g[:,1])|(g[:,1]==g[:,2])|(g[:,0]==g[:,2])
def main():
 base,br=read_glb(source('ghoul.glb'));human,hr=read_glb(source('human_m.glb'));source('ghoul.webp');a=GAtlas();m=Mesh(a);skin=base['skins'][0];gp=global_pos(base);B={base['nodes'][i]['name']:k for k,i in enumerate(skin['joints'])};pos={base['nodes'][i]['name']:gp[i] for i in skin['joints']}
 report=source_arms(m,base,br,a,B,pos);build_face(m,a,B);legs(m,a,B,pos);clothes(m,a,B,pos);p,n,u,q,wt,f,bad=m.arrays();dg=checker_degenerate_mask(p,f);assert not dg[:1046].any() and not dg[1746:].any();report['bits']['checker_weld_degenerate_faces_removed']=int(dg.sum());f=f[~dg];bad+=int(dg.sum());print('triangles',len(f),m.groups,flush=True);assert len(f)<=16000
 nodes=copy.deepcopy(base['nodes'][:70]);assert len(skin['joints'])==69 and max(skin['joints'])<70
 for z in nodes:
  if 'children'in z:z['children']=[i for i in z['children'] if i<70]
 nodes[0].setdefault('children',[]).append(70);nodes.append({'name':'ghoul_mesh','mesh':0,'skin':0})
 j={'asset':{'version':'2.0','generator':'Three Act War source-specific ghoul maker'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'meshes':[],'skins':[],'materials':[],'images':[],'textures':[],'samplers':[],'accessors':[],'bufferViews':[],'buffers':[{'byteLength':0}],'animations':[]}
 w=Writer(j,b'');att={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(u,'VEC2',target=34962),'JOINTS_0':w.arr(q,'VEC4',5123,34962),'WEIGHTS_0':w.arr(wt,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'ghoul','primitives':[{'attributes':att,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];sk=copy.deepcopy(skin);sk['inverseBindMatrices']=w.arr(access(base,br,skin['inverseBindMatrices']),'MAT4');w.j['skins']=[sk]
 w.j['images']=[{'name':'ghoul_source_atlas','bufferView':w.view(a.bytes()),'mimeType':'image/png'}];w.j['textures']=[{'source':0,'sampler':0}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['materials']=[{'name':'ghoul_source_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.02,'roughnessFactor':.82}}]
 bn={z['name']:i for i,z in enumerate(base['nodes'])};hn={z['name']:i for i,z in enumerate(human['nodes'])};assert [base['nodes'][i]['name'] for i in skin['joints']]==[human['nodes'][i]['name'] for i in human['skins'][0]['joints']]
 rec={}
 for clip,want in MOVES.items():
  old=next(a for a in human['animations'] if a['name']==want);an={'name':clip,'channels':[],'samplers':[]};rot=0;trans=0
  for c in old['channels']:
   name=human['nodes'][c['target']['node']]['name'];i=bn.get(name,999)
   if i>=70:continue
   k=c['target']['path'];smp=old['samplers'][c['sampler']];tt=access(human,hr,smp['input']);vv=access(human,hr,smp['output'])
   if k=='translation':
    assert name=='pelvis';src=np.array(human['nodes'][hn[name]]['translation']);dst=np.array(base['nodes'][i]['translation']);vv=dst+(vv-src)*1.066;trans+=1
   elif k=='rotation':rot+=1
   it=w.arr(tt,'SCALAR',limits=True);ov=w.arr(vv,human['accessors'][smp['output']]['type']);an['channels'].append({'sampler':len(an['samplers']),'target':{'node':i,'path':k}});an['samplers'].append({'input':it,'output':ov,'interpolation':smp.get('interpolation','LINEAR')})
  w.j['animations'].append(an);rec[clip]={'source':want,'rotation_channels_exact':rot,'pelvis_translation_channels_retargeted':trans,'source_motion_scale':1.066,'duration':float(max(access(human,hr,z['input']).max() for z in old['samplers']))}
 out=ROOT/'output';out.mkdir(exist_ok=True);w.save(out/'ghoul.glb');raw=(out/'ghoul.glb').read_bytes()
 receipt={'role':'ghoul','source_git':SOURCES,'proof_id':{'design':'5f1e3f5de5962b6683240f51d33f5746f1ed234e','cards_gd':'bb0c8751915473bd96043a9bcb5fe7751a0db022','body_manifest':'7f643cd7b22a70cfe03755b22ead4d5863066eb5','face_manifest':'4e3de48ccfde8aad11aa096a11168a0064ae88ad'},'source_runtime':{'ogre_gd':'9717d659a450ef9ba4ddee6327c97e4078a58969','ogres_json':'fb9f6ef5dc45a431d0048e3482bd1c70e39d37b5','human_gd':'24f0ef53c5de14d8a59eaf63a02f47060cc7c48a','description':'actual ghoul CLAW hides weapons, uses arms=dagger, dagger_guard and dagger_2 (distinct zombie dagger_1). Existing ghoul motion_scale=1.066.'},'triangles':len(f),'groups':m.groups,'original_ghoul_arm_and_claw_topology':report,'material_count':1,'atlas':[2048,2048],'joint_count':69,'animations':rec,'source_projection_faces':a.counts,'removed_degenerate_triangles':bad,'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw),'review_status':'NATIVE_AND_VISUAL_REVIEW_PENDING'}
 (out/'ghoul_receipt.json').write_text(json.dumps(receipt,indent=2));print(receipt['sha256'],receipt['triangles'])
if __name__=='__main__':main()
