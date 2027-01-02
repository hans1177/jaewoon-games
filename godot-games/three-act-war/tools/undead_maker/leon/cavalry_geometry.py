"""Independent art-specific human cavalry rider, source horse untouched."""
from undead_maker import *
from scipy.ndimage import binary_erosion,distance_transform_edt
from PIL import Image,ImageDraw
from pathlib import Path
import numpy as np,math,io
C_GIT={'leon.png': 'db9533b7dc46f9392f6064b6b0fe2d7f88611374', 'leon_face.png': '751ef27d75349e7b8dac762ebc37ae8e959a7a41', 'leon_prop.png': '06aae46a330616b8301247d626a71cc79d8afd1d', 'leon.webp': 'fa6cb8b1b2d317f5da79dae9a9c414c0fd6fbfc3', 'leon_body_side_clear_v2.png': '1cb4908bb709b9a15d0edeb29fe16ff7e0a9d5ae', 'cavalry_horse.png': '8b6a62e4e6b6046d17513d72088f665cb073a1ed', 'cavalry_horse_tack.png': 'a2a146d24834122a68a1f1512daa75dbb7b7057a', 'cavalry_mount.glb': '90cba695e488189bb342a8d9aaaf1d7fad91f208', 'human_m.glb': '8c4c5315a13498b591b8ce2ca5f348bae2566304', 'cavalry_learned_case.json': '9c9487c34961298ae07d4e7c3abb8af802884441'}
K_GIT=C_GIT
def kexact(p):
 b=p.read_bytes();assert sha_git(b)==C_GIT[p.name],p.name;return b
class CavalryAtlas:
 def __init__(self,inp):
  self.img=Image.new('RGB',(2048,2048),(36,39,54));self.patches={};self.projector=type('ProjectionReceipt',(),{'counts':{}})()
  B=Image.open(io.BytesIO(kexact(inp/'leon.png'))).convert('RGB');S=Image.open(io.BytesIO(kexact(inp/'leon_body_side_clear_v2.png'))).convert('RGB');H=Image.open(io.BytesIO(kexact(inp/'leon_face.png'))).convert('RGB');P=Image.open(io.BytesIO(kexact(inp/'leon_prop.png'))).convert('RGB')
  self.add('chest_front',B,(204,183,382,380),(0,0,470,520),[(245,186),(274,201),(294,202),(320,202),(343,186),(366,208),(377,265),(360,322),(351,356),(339,375),(294,377),(248,374),(234,345),(218,314),(207,268),(221,214)])
  self.add('chest_rear',B,(1151,180,1338,381),(474,0,470,520),[(1200,181),(1287,181),(1321,204),(1334,261),(1315,320),(1308,357),(1292,375),(1245,379),(1194,374),(1184,345),(1164,316),(1153,260),(1166,206)])
  self.add('chest_side',S,(686,212,811,376),(948,0,390,520),[(730,213),(772,217),(798,243),(810,280),(805,320),(802,354),(779,374),(708,374),(700,350),(692,312),(686,265),(704,239)])
  self.add('lion_front',B,(131,163,243,280),(1342,0,340,350),[(187,167),(216,170),(232,185),(241,205),(231,230),(212,251),(177,271),(144,279),(139,258),(147,245),(134,227),(137,214),(166,181)])
  self.add('lion_side',S,(650,165,775,276),(1686,0,356,350),[(702,168),(731,175),(753,190),(772,212),(767,228),(753,237),(769,249),(746,265),(717,270),(689,274),(670,263),(656,239),(654,207),(665,185)])
  self.add('tabard',B,(183,408,401,573),(0,525,500,400),[(213,414),(272,408),(289,418),(275,572),(184,557),(195,510),(211,473),(229,438),(307,418),(324,408),(372,416),(386,479),(400,557),(315,572)])
  self.add('prop',P,(365,18,664,998),(860,525,430,1160),[(515,18),(551,55),(529,94),(535,201),(572,225),(599,268),(622,246),(660,280),(663,310),(654,335),(628,305),(585,315),(556,348),(555,392),(571,402),(554,432),(549,757),(558,794),(543,866),(516,998),(486,866),(474,795),(483,757),(470,432),(460,402),(475,390),(478,348),(449,315),(402,305),(374,336),(367,310),(370,281),(411,245),(430,270),(463,224),(496,201),(499,95),(480,55)])
  self.add('forearm',B,(75,346,151,455),(1294,525,342,400),[(119,349),(148,368),(134,393),(112,437),(85,453),(76,439),(89,399),(97,368)])
  self.add('greave',B,(188,638,264,895),(1640,525,400,620),[(226,638),(260,672),(251,704),(260,740),(247,788),(244,860),(243,892),(189,888),(194,851),(191,783),(188,737),(201,704),(198,670)])
  sw=[('metal',B,(310,263,331,287)),('metal2',B,(317,330,344,353)),('trim',B,(261,368,276,376)),('cloth',B,(245,489,260,505)),('leather',B,(205,914,227,930)),('bone',B,(274,132,304,146)),('joint',B,(284,141,297,150)),('dark',B,(267,176,279,190)),('eye',B,(271,104,280,109)),('teeth',B,(288,134,304,143)),('limb_bone',B,(310,280,328,300)),('limb_joint',B,(232,374,256,381)),('plume',B,(244,55,260,73)),('wood',P,(505,139,524,166)),('navy',B,(238,464,252,484)),('hair',B,(253,42,282,57)),('belt',B,(240,386,265,406)),('tasset',B,(206,430,227,451))]
  for i,(k,im,box) in enumerate(sw):self.add(k,im,box,((i%6)*140,930+(i//6)*140,136,136))
  self.projector.counts={'source_patch_count':len(self.patches),'front_rear_original':True,'side_clear_v2':True,'face_placeholder_only':True}
 def add(self,k,im,box,rect,poly=None):
  a=np.array(im.crop(box))
  if poly:
   mask=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(mask).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(mask),iterations=2);_,q=distance_transform_edt(~mask,return_indices=True);a=a[q[0],q[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.patches[k]=rect
 def uv(self,k,u=.5,v=.5):
  x,y,w,h=self.patches[k];return ((x+w*np.clip(u,.008,.992))/2048,(y+h*np.clip(v,.008,.992))/2048)
 def sample(self,k,p):return self.uv(k,.24+.52*((p[0]*2+p[2]+.5)%1),.24+.52*((p[1]*1.7+p[2]+.5)%1))
 def bytes(self):
  b=io.BytesIO();self.img.save(b,format='PNG',optimize=True);return b.getvalue()
def rider_model(m,j,b,a,inp):
 B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']};H=B['head'];P=B['pelvis'];S=B['spine_03'];N=B['neck_01']
 # Unmodified source head reduction only, no Leon facial production. Director owns head swap.
 h=np.load(inp/'head_decimated.npz');hp=h['P'];hn=h['N'];hf=h['F'];m.mark('head_placeholder')
 for tri in hf:
  ids=[]
  for i in tri:
   p=hp[i];ids.append(m.vert(p,hn[i],H,'bone' if p[1]<1.66 else 'hair'))
  m.tri(*ids)
 # Source collar and fitted curved breastplate front/back. Closed entire torso, not front/rear paper.
 m.mark('body');m.loft([(1.465,0,.02,.080,.086),(1.522,0,.026,.068,.070),(1.543,0,.032,.065,.065)],N,'navy',12);m.tube([(0,1.534,.027),(0,1.552,.027)],[.068,.067],N,'trim',10)
 start=len(m.f);m.loft([(1.003,0,.007,.148,.108),(1.07,0,.006,.156,.115),(1.17,0,.002,.161,.126),(1.31,0,.005,.204,.143),(1.40,0,.014,.205,.137),(1.47,0,.018,.104,.086)],S,'metal2',12)
 # Chart separate by face normal; source lion and rear steel in same atlas.
 for fi in range(start,len(m.f)):
  tr=m.f[fi];n=np.mean([m.n[i]for i in tr],0);k='chest_side' if abs(n[0])>abs(n[2])*1.35 else ('chest_front' if n[2]>=0 else 'chest_rear');qq=[]
  for i in tr:
   x,y,z=m.p[i];u=.5+(z-.01)/.31 if k=='chest_side' else (.5+x/.43 if k=='chest_front'else .5-x/.43);v=(1.47-y)/.47;qq.append(m.vert(m.p[i],m.n[i],(m.j[i],m.w[i]),'metal2',a.uv(k,u,v)))
  m.f[fi]=tuple(qq)
 m.loft([(.945,0,.012,.154,.109),(.981,0,.012,.165,.124),(1.033,0,.01,.165,.124),(1.05,0,.011,.154,.11)],P,'belt',12)
 m.panel([(-.042,.97,.14),(.042,.97,.14),(.042,1.035,.14),(-.042,1.035,.14)],P,'leather','trim',.009,(0,0,1),.18)
 m.loft([(1.035,0,.005,.158,.113),(1.052,0,.005,.165,.119)],P,'trim',12)
 # Short segmented tabard on separate thighs closed volume, matched source gold edge.
 for sg,side in [(-1,'r'),(1,'l')]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];W=pos['hand_'+side];T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];th=B['thigh_'+side];cb=B['calf_'+side];fb=B['foot_'+side];m.mark('limbs')
  m.tube([A,A+(E-A)*.55,E],[.078,.070,.061],[U,U,L],'navy',8);m.tube([E,E+(W-E)*.45,W],[.064,.055,.038],[L,L,B['hand_'+side]],'navy',8)
  m.tube([T,T+(K-T)*.40,K],[.098,.092,.061],th,'navy',9);m.tube([K,K+(F-K)*.5,F],[.072,.076,.050],cb,'navy',8)
  m.mark('armor')
  d=unit(E-A);m.tube([A-d*.026,A+d*.038,A+d*.100],[.086,.111,.089],U,'metal',8,1.02)
  center=A+np.array([sg*.025,.035,.012]);st=len(m.f)
  m.ellipsoid(center,[.112,.115,.125],U,'metal',8,5)
  muzzle=center+np.array([sg*.072,-.004,.083]);m.ellipsoid(muzzle,[.062,.046,.068],U,'metal',6,4)
  for fi in range(st,len(m.f)):
   tri=m.f[fi];nn=np.mean([m.n[i] for i in tri],0);k='lion_side' if abs(nn[0])>abs(nn[2])*.85 else 'lion_front';qq=[]
   for v in tri:
    pp=m.p[v];u=(.5-sg*(pp[0]-center[0])/.25) if k=='lion_front' else (.5+(pp[2]-center[2])/.27);vv=(center[1]+.12-pp[1])/.24
    qq.append(m.vert(pp,m.n[v],(m.j[v],m.w[v]),'metal',a.uv(k,u,vv)))
   m.f[fi]=tuple(qq)
  V=unit(W-E);st=len(m.f);m.tube([E+V*.075,E+V*.15,W-V*.018],[.070,.059,.045],L,'metal',8)
  for fi in range(st,len(m.f)):
   tri=m.f[fi];qq=[]
   for v in tri:
    pp=m.p[v];qq.append(m.vert(pp,m.n[v],(m.j[v],m.w[v]),'metal',a.uv('forearm',.5+(pp[2]-E[2])/.18,float((pp-E)@V/np.linalg.norm(W-E)))))
   m.f[fi]=tuple(qq)
  for t,r in [(.18,.059),(.82,.043)]:c=E+(W-E)*t;m.tube([c-unit(W-E)*.010,c+unit(W-E)*.010],[r,r],L,'trim',8)
  # Shaped closed greave along lower leg, gold knee/shin edges and leather articulated boot.
  D=K-F;m.tube([F+D*.14,F+D*.38,F+D*.78,F+D*.91],[.058,.075,.078,.069],cb,'metal2',8)
  x,y,z=K;m.panel([(x-.065,y+.022,z+.056),(x,y+.069,z+.06),(x+.065,y+.022,z+.056),(x+.051,y-.047,z+.061),(x,y-.075,z+.075),(x-.051,y-.047,z+.061)],cb,'metal','trim',.012,(0,0,1),.10)
  m.tube([F+D*.12,F+D*.20],[.061,.065],cb,'trim',8);m.tube([F+D*.80,F+D*.85],[.080,.077],cb,'trim',8)
  x,y,z=F;m.loft([(.005,x,z+.067,.069,.114),(.028,x,z+.073,.077,.124),(.070,x,z+.071,.076,.119),(.129,x,z+.02,.051,.068)],fb,'leather',8)
  m.mark('tabard');x=sg*.132
  for d in [-1,1]:
   z=d*.139;pts=[(x-sg*.099,.977,z),(x+sg*.074,.977,z*.81),(x+sg*.124,.757,z*.90),(x-sg*.071,.729,z)]
   k=len(m.f);m.panel(pts,th,'navy','trim',.013,(sg*.22,0,d),.10)
   for fi in range(k,len(m.f)):
    t=m.f[fi];q=[]
    if fi-k<4:
     for i in t:
      p=m.p[i];uu=np.clip(.5+p[0]/.45,.01,.99);vv=np.clip((.977-p[1])/.27,.01,.99);q.append(m.vert(p,m.n[i],(m.j[i],m.w[i]),'navy',a.uv('tabard',uu,vv)))
     m.f[fi]=tuple(q)
  m.panel([(x-sg*.08,.967,.155),(x+sg*.068,.966,.143),(x+sg*.101,.874,.139),(x-sg*.055,.910,.159)],th,'tasset','trim',.016,(sg*.28,0,1),.12)
 # Closed curled distinct gloved fingers, exact source bones (same method as existing knight).
 m.mark('hands');grips={}
 for side in ['l','r']:
  W=pos['hand_'+side];idx=pos['index_01_'+side];pk=pos['pinky_01_'+side];axis=unit(pk-idx);fwd=unit((idx+pk)/2-W);fwd=unit(fwd-axis*(fwd@axis));normal=unit(np.cross(axis,fwd));C=(idx+pk)*.5+normal*.017;grips[side]=(C,axis,fwd,normal)
  m.tube([W-fwd*.020,W+fwd*.022,W+fwd*.055],[.029,.032,.026],[B['lowerarm_'+side],B['hand_'+side],B['hand_'+side]],'metal',8)
  for d in ['index','middle','ring','pinky']:
   aa=pos[d+'_01_'+side];g=C+axis*((aa-C)@axis);m.tube([W+(g-W)*.23,g-fwd*.026,g+fwd*.015-normal*.014,g+fwd*.032+normal*.016,g+normal*.034+fwd*.006],[.012,.014,.011,.010,.010],[B['hand_'+side],B['hand_'+side],B[d+'_01_'+side],B[d+'_02_'+side],B[d+'_03_'+side]],'metal',4)
  aa=pos['thumb_01_'+side];m.tube([aa,C-axis*.040-normal*.016,C-axis*.018+normal*.020,C-axis*.008+fwd*.020+normal*.027],[.014,.013,.012,.010],[B['thumb_01_'+side],B['thumb_01_'+side],B['thumb_02_'+side],B['thumb_03_'+side]],'metal',4)
 # Gold lion sword source silhouette, diamond cross-section, grip centered on actual right hand.
 m.mark('sword');C,A,D,N=grips['r'];up=-A;length=1.24;sc=length/980;x0=516;y0=157
 def Q(x,y,z):return C+up*((y-y0)*sc)+D*((x-x0)*sc)+N*z
 m.tube([Q(516,y,0) for y in [55,100,112,201,214]],[.035,.026,.023,.023,.030],B['hand_r'],'wood',8)
 m.ellipsoid(Q(516,59,0),[.041,.034,.033],B['hand_r'],'trim',6,4)
 for yy in [100,210]:m.tube([Q(516,yy-4,0),Q(516,yy+4,0)],[.031,.031],B['hand_r'],'trim',6)
 blade=[(348,40),(402,56),(438,40),(758,31),(794,42),(868,28),(998,0)];rings=[];bid=B['hand_r']
 for y,width in blade:
  ww=max(width,.8);depth=.012 if y<794 else .010;pts=[Q(516-ww,y,0),Q(516,y,depth),Q(516+ww,y,0),Q(516,y,-depth)];rr=[]
  for p in pts:
   x=float((p-C)@D/sc+x0);yy=float((p-C)@up/sc+y0);rr.append(m.vert(p,unit(p-Q(516,y,0)),bid,'metal',a.uv('prop',(x-365)/299,(yy-18)/980)))
  rings.append(rr)
 for i in range(len(rings)-1):
  for q in range(4):m.quad(rings[i][q],rings[i][(q+1)%4],rings[i+1][(q+1)%4],rings[i+1][q])
 m.quad(*rings[0]);m.quad(*rings[-1])
 outline=[(369,309),(378,281),(411,245),(427,271),(462,264),(470,233),(516,216),(561,233),(570,264),(605,271),(622,245),(657,281),(663,309),(654,335),(628,306),(585,315),(557,348),(516,383),(475,348),(447,315),(401,306),(374,335)]
 m.panel([Q(x,y,0) for x,y in outline],bid,'metal','trim',.029,N,.075,lambda p:a.uv('prop',((p-C)@D/sc+x0-365)/299,((p-C)@up/sc+y0-18)/980))
 return B,pos,grips
