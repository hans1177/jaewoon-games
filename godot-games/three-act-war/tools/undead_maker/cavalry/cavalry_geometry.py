"""Independent art-specific human cavalry rider, source horse untouched."""
from undead_maker import *
from scipy.ndimage import binary_erosion,distance_transform_edt
from PIL import Image,ImageDraw
from pathlib import Path
import numpy as np,math,io
C_GIT={'cavalry.png':'bc71f850566a33e2546d03920d246d18b193b000','cavalry_face.png':'18e1cad1ee37e0c060634c0f0423960cef5e7f59','cavalry_prop.png':'750c978ab9efa9560757ca4aa402cb515aac6d49','cavalry.webp':'e25302270a748b10be319db3f2f43c6359b74572','cavalry_horse.png':'8b6a62e4e6b6046d17513d72088f665cb073a1ed','cavalry_horse_tack.png':'a2a146d24834122a68a1f1512daa75dbb7b7057a','cavalry_mount.glb':'90cba695e488189bb342a8d9aaaf1d7fad91f208','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
K_GIT=C_GIT
def kexact(p):
 b=p.read_bytes();assert sha_git(b)==C_GIT[p.name],p.name;return b
class CavalryAtlas:
 def __init__(self,inp):
  self.img=Image.new('RGB',(2048,2048),(36,39,54));self.patches={};self.projector=type('ProjectionReceipt',(),{'counts':{}})()
  B=Image.open(io.BytesIO(kexact(inp/'cavalry.png'))).convert('RGB');H=Image.open(io.BytesIO(kexact(inp/'cavalry_face.png'))).convert('RGB');P=Image.open(io.BytesIO(kexact(inp/'cavalry_prop.png'))).convert('RGB')
  # Explicit face interior masks exclude all background and hair: same-semantic edge fill only.
  self.add('face_front',H,(112,295,445,817),(0,0,490,620),[(147,342),(213,301),(347,294),(403,338),(420,432),(433,454),(420,520),(391,557),(389,674),(443,740),(409,778),(341,809),(260,816),(182,802),(117,759),(152,677),(154,553),(130,521),(115,454),(142,428)])
  self.add('face_side',H,(565,298,998,819),(496,0,490,620),[(786,341),(873,306),(921,329),(942,379),(953,416),(954,451),(985,479),(990,501),(967,520),(968,549),(954,579),(953,623),(912,646),(849,648),(837,700),(828,747),(840,814),(700,791),(575,743),(613,681),(629,603),(626,542),(648,460),(685,425),(716,475),(760,495),(788,455)])
  self.add('helmet_front',B,(231,48,346,153),(992,0,340,430),[(286,51),(305,63),(325,80),(337,108),(343,129),(333,150),(247,150),(235,137),(235,113),(246,83),(266,63)])
  self.add('helmet_side',B,(686,49,821,164),(1338,0,340,430),[(730,56),(768,52),(793,65),(808,88),(819,106),(806,127),(765,142),(720,160),(691,151),(690,122),(698,91)])
  self.add('chest_front',B,(218,204,365,385),(0,626,490,680),[(242,206),(343,207),(361,235),(361,286),(345,339),(346,366),(294,383),(237,367),(232,331),(218,288),(223,241)])
  self.add('chest_rear',B,(1165,209,1320,384),(496,626,490,680),[(1196,209),(1299,212),(1318,245),(1318,287),(1299,341),(1299,366),(1244,382),(1183,366),(1180,335),(1166,288),(1174,240)])
  self.add('tabard',B,(195,418,389,552),(992,436,490,580),[(231,419),(280,420),(286,522),(269,549),(196,525),(211,475),(228,430),(308,420),(348,419),(369,480),(388,524),(315,549),(298,521)])
  self.add('prop',P,(495,17,557,986),(1488,436,300,1000),[(525,17),(555,168),(538,181),(533,205),(544,219),(538,232),(538,305),(538,769),(544,790),(539,801),(539,943),(548,972),(537,985),(513,985),(506,972),(516,943),(514,800),(509,788),(514,772),(514,305),(513,233),(508,220),(520,205),(516,181),(495,168)])
  sw=[('metal',B,(181,235,202,258)),('metal2',B,(217,775,232,815)),('trim',B,(286,370,304,378)),('cloth',B,(135,322,158,353)),('leather',B,(97,477,118,492)),('bone',H,(180,450,205,481)),('joint',H,(184,453,205,481)),('dark',B,(253,109,263,119)),('eye',H,(209,407,228,425)),('teeth',H,(190,450,220,480)),('limb_bone',B,(138,323,160,360)),('limb_joint',B,(140,325,162,360)),('plume',B,(257,27,280,45)),('wood',P,(518,327,535,426)),('navy',B,(218,471,240,496)),('hair',H,(700,235,740,261))]
  for i,(k,im,box) in enumerate(sw):x=(i%6)*337;y=1438+(i//6)*202;self.add(k,im,box,(x,y,330,196))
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
 # Anatomical human source head, Blender collapse reduction preserving source silhouette. Use source face skin-only projection.
 h=np.load(inp/'head_decimated.npz');hp=h['P'].copy();hn=h['N'];hf=h['F'];hc=pos['head'];hp=hc+(hp-hc)*np.array([1.18,1.13,1.12]);m.mark('face')
 for tri in hf:
  nn=hn[tri].mean(0);front=nn[2]>.32 and abs(nn[0])<nn[2]*1.5;side=abs(nn[0])>.45 or nn[2]>.05;ids=[]
  for i in tri:
   p=hp[i];x,y,z=h['P'][i];v=np.interp(y,[1.493,1.53,1.57,1.601,1.637,1.665,1.748],[.69,.59,.47,.37,.24,.14,.01]);u=np.clip(.5+x/.183,.04,.96)
   if front:uv=a.uv('face_front',u,v)
   elif side:uv=a.uv('face_side',np.clip((z+.055)/.24,.05,.95),v)
   else:uv=a.sample('hair' if 'hair'in a.patches else 'bone',p)
   ids.append(m.vert(p,hn[i],H,'bone',uv))
  m.tri(*ids)
 # Original young cavalry shell rounded steel dome, source gold visor, emblem and distinct white plume.
 m.mark('helmet');helmet_start=len(m.p);rings=[(1.653,0,.050,.114,.137),(1.673,0,.050,.122,.147),(1.700,0,.047,.108,.126),(1.739,0,.040,.102,.103),(1.775,0,.037,.076,.080),(1.800,0,.032,.034,.039),(1.810,0,.03,.008,.009)]
 start=len(m.f);m.loft(rings,H,'metal',12,True)
 for fi in range(start,len(m.f)):
  tri=m.f[fi];n=np.mean([m.n[i]for i in tri],0);k='helmet_front' if n[2]>=abs(n[0])*.7 else 'helmet_side';q=[]
  for i in tri:
   x,y,z=m.p[i];uv=a.uv(k,.5+x/.26 if k=='helmet_front' else .5+(z-.04)/.30,(1.812-y)/.17);q.append(m.vert(m.p[i],m.n[i],(m.j[i],m.w[i]),'metal',uv))
  m.f[fi]=tuple(q)
 m.loft([(1.636,0,.057,.118,.143),(1.646,0,.057,.128,.161),(1.658,0,.05,.118,.143)],H,'trim',12)
 m.tube([(0,1.792,.035),(0,1.835,.027)],[.025,.026],H,'trim',10)
 for i in range(5):
  x=(i-2)*.020;z=-.018+math.sin(i*2)*.013;path=[(x*.35,1.831,.027),(x*.8,1.864,.020),(x,1.91,-.018+z),(x,1.89,-.083+z),(x*.85,1.83,-.121+z),(x*.6,1.795,-.141+z)]
  m.tube(path,[.018,.025,.027,.026,.017,.002],H,'plume',5,.85)
 for i in range(helmet_start,len(m.p)):m.p[i]=np.asarray(m.p[i])+np.array([0,.030,0])
 # Source collar and fitted curved breastplate front/back. Closed entire torso, not front/rear paper.
 m.mark('body');m.loft([(1.465,0,.02,.080,.086),(1.522,0,.026,.068,.070),(1.543,0,.032,.065,.065)],N,'navy',12);m.tube([(0,1.534,.027),(0,1.552,.027)],[.068,.067],N,'trim',10)
 start=len(m.f);m.loft([(1.003,0,.007,.148,.108),(1.07,0,.006,.156,.115),(1.17,0,.002,.161,.126),(1.31,0,.005,.204,.143),(1.40,0,.014,.205,.137),(1.47,0,.018,.104,.086)],S,'metal2',12)
 # Chart separate by face normal; source lion and rear steel in same atlas.
 for fi in range(start,len(m.f)):
  tr=m.f[fi];n=np.mean([m.n[i]for i in tr],0);k='chest_front' if n[2]>=0 else 'chest_rear';qq=[]
  for i in tr:
   x,y,z=m.p[i];u=.5+x/.43 if k=='chest_front'else .5-x/.43;v=(1.47-y)/.47;qq.append(m.vert(m.p[i],m.n[i],(m.j[i],m.w[i]),'metal2',a.uv(k,u,v)))
  m.f[fi]=tuple(qq)
 m.loft([(.945,0,.012,.154,.109),(.981,0,.012,.165,.124),(1.033,0,.01,.165,.124),(1.05,0,.011,.154,.11)],P,'leather',12)
 m.panel([(-.042,.97,.14),(.042,.97,.14),(.042,1.035,.14),(-.042,1.035,.14)],P,'leather','trim',.009,(0,0,1),.18)
 m.loft([(1.035,0,.005,.158,.113),(1.052,0,.005,.165,.119)],P,'trim',12)
 # Short segmented tabard on separate thighs closed volume, matched source gold edge.
 for sg,side in [(-1,'r'),(1,'l')]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];W=pos['hand_'+side];T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];th=B['thigh_'+side];cb=B['calf_'+side];fb=B['foot_'+side];m.mark('limbs')
  m.tube([A,A+(E-A)*.55,E],[.078,.070,.061],[U,U,L],'navy',8);m.tube([E,E+(W-E)*.45,W],[.064,.055,.038],[L,L,B['hand_'+side]],'navy',8)
  m.tube([T,T+(K-T)*.40,K],[.098,.092,.061],th,'navy',9);m.tube([K,K+(F-K)*.5,F],[.072,.076,.050],cb,'navy',8)
  m.mark('armor')
  d=unit(E-A);m.tube([A-d*.029,A+d*.032,A+d*.095],[.084,.107,.090],U,'metal',8,1.02);m.tube([A+d*.078,A+d*.099],[.091,.093],U,'trim',8)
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
 # Closed curled distinct gloved fingers, exact source bones (same method as existing knight).
 m.mark('hands');grips={}
 for side in ['l','r']:
  W=pos['hand_'+side];idx=pos['index_01_'+side];pk=pos['pinky_01_'+side];axis=unit(pk-idx);fwd=unit((idx+pk)/2-W);fwd=unit(fwd-axis*(fwd@axis));normal=unit(np.cross(axis,fwd));C=(idx+pk)*.5+normal*.017;grips[side]=(C,axis,fwd,normal)
  m.tube([W-fwd*.020,W+fwd*.022,W+fwd*.055],[.029,.032,.026],[B['lowerarm_'+side],B['hand_'+side],B['hand_'+side]],'leather',8)
  for d in ['index','middle','ring','pinky']:
   aa=pos[d+'_01_'+side];g=C+axis*((aa-C)@axis);m.tube([W+(g-W)*.23,g-fwd*.026,g+fwd*.015-normal*.014,g+fwd*.032+normal*.016,g+normal*.034+fwd*.006],[.012,.014,.011,.010,.010],[B['hand_'+side],B['hand_'+side],B[d+'_01_'+side],B[d+'_02_'+side],B[d+'_03_'+side]],'leather',4)
  aa=pos['thumb_01_'+side];m.tube([aa,C-axis*.040-normal*.016,C-axis*.018+normal*.020,C-axis*.008+fwd*.020+normal*.027],[.014,.013,.012,.010],[B['thumb_01_'+side],B['thumb_01_'+side],B['thumb_02_'+side],B['thumb_03_'+side]],'leather',4)
 m.mark('lance');C,A,D,N=grips['r'];up=-A;length=1.66;sc=length/969;x0=525;y0=858
 # Exact lance silhouette; solid round wooden shaft and distinct pointed steel head.
 def Q(x,y,z):return C+up*((y0-y)*sc)+D*((x-x0)*sc)+N*z
 m.tube([Q(525,y,0)for y in [978,945,858,773,303,230,205]],[.021,.024,.022,.024,.022,.025,.021],B['hand_r'],'wood',8)
 for y in [947,914,794,304,254,220]:m.tube([Q(525,y-6,0),Q(525,y+6,0)],[.029,.029],B['hand_r'],'trim',8)
 for y in [830,894]:m.tube([Q(525,y-27,0),Q(525,y+27,0)],[.024,.024],B['hand_r'],'navy',8)
 pts=[Q(x,y,0)for x,y in [(525,17),(555,168),(539,180),(532,205),(518,205),(511,180),(495,168)]];m.panel(pts,B['hand_r'],'metal','trim',.011,N,.10,lambda p:a.uv('prop',((p-C)@D/sc+x0-495)/62,(y0-(p-C)@up/sc-17)/969))
 return B,pos,grips
