"""Independent Vermos source-specific body review, closed neutral head placeholder only."""
from lich_maker import Tagged,ring_shell,strap,torus,blend
from pathlib import Path
import sys,math,json,copy,io,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
TAU=math.pi*2
SRC={'vermos.png':'11476715e905319474d593ab17812fd65aa29951','vermos_face.png':'c538ae17de05345d8dbe85ea494bb05039c956b0','belt_vial.png':'bb832cf3ed8048c004800e4dd7bf28d883fead5c','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304','necromancer_glb_source.glb':'07479010139e654e4c0de14a7410c7858c1fe7c3'}
def source(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
class Atlas:
 def __init__(self):
  self.art=Image.open(io.BytesIO(source('vermos.png'))).convert('RGB');self.vial=Image.open(io.BytesIO(source('belt_vial.png'))).convert('RGB');self.img=Image.new('RGB',(2048,2048),(40,42,36));self.patches={};self.stats={};self.counts={}
  B=self.art;V=self.vial
  # Exact source semantic material crops. Nearest interior only—never include gray source background.
  sw=[('metal',B,(241,243,342,286),'metal'),('metal2',B,(265,309,320,343),'dark'),('trim',B,(266,374,310,408),'bronze'),('leather',B,(220,381,249,405),'dark'),('cloth',B,(263,488,307,593),'dark'),('olive',B,(164,629,203,686),'olive'),('dark',B,(263,680,282,718),'dark'),('boot',B,(178,934,211,961),'dark'),('scarf',B,(253,186,332,211),'olive'),('glove',B,(44,487,67,514),'dark'),('glass',V,(329,354,508,478),'green'),('vialmetal',V,(357,136,474,175),'bronze'),('vialstrap',V,(288,529,493,592),'dark'),('head',B,(273,49,300,79),'dark'),('steel',B,(155,201,181,222),'metal'),('pants',B,(202,777,231,795),'dark')]
  for i,(n,im,box,mode) in enumerate(sw):self.add(n,im,box,((i%8)*255,1424+(i//8)*307,248,298),mode)
  for i,(box,rect,poly) in enumerate([((130,423,454,784),(0,0,440,1030),[(212,423),(370,423),(403,458),(431,575),(451,711),(448,748),(420,773),(391,759),(361,778),(331,755),(308,765),(290,772),(266,750),(237,775),(211,774),(184,755),(155,765),(132,740),(143,682),(166,560),(193,482)]),((653,421,862,793),(446,0,300,1030),[(720,421),(824,421),(847,473),(853,582),(857,724),(861,773),(843,782),(820,760),(800,778),(770,772),(745,781),(722,769),(696,781),(661,792),(655,741),(667,645),(681,549),(702,468)]),((1087,419,1408,786),(752,0,440,1030),[(1178,419),(1325,419),(1359,470),(1381,574),(1405,714),(1406,747),(1380,767),(1359,779),(1330,767),(1298,780),(1275,760),(1248,782),(1216,767),(1190,780),(1164,766),(1133,776),(1102,750),(1088,716),(1112,571),(1136,472)])]):
   self.add('robe_'+str(i),B,box,rect,'cloth',poly)
  for i,(box,rect) in enumerate([((221,218,359,357),(1198,0,274,560)),((704,191,838,352),(1478,0,274,560)),((1188,211,1311,355),(1758,0,284,560))]):self.add('torso_'+str(i),B,box,rect,'metal')
  self.add('shoulder_0',B,(139,181,214,239),(1198,566,274,420),'metal');self.add('shoulder_1',B,(679,183,773,259),(1478,566,274,420),'metal');self.add('shoulder_2',B,(1135,181,1204,238),(1758,566,284,420),'metal')
  for k in ['metal','olive']: 
   for i in range(3):self.patches[k+'_'+str(i)]=self.patches[k]
 def add(self,k,im,box,rect,mode,poly=None):
  a=np.array(im.crop(box));f=a.astype(float);r,g,b=f.transpose(2,0,1);L=f.mean(2);ch=np.ptp(f,axis=2)
  masks={'dark':(L>=17)&(L<103),'metal':(L>=25)&(L<108)&((ch<38)|((g>r-10)&(g>b+3))),'bronze':(L>=45)&(L<180)&(r>g+4)&(g>b+5),'olive':(L>=28)&(L<91)&(g>b+12)&(r>b+9),'green':(L>=25)&(L<175)&(g>b+24)&(r>b+18),'cloth':(L<110)&(L>10)}
  mask=masks[mode]
  if poly:
   m=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(m).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask &= np.array(m)
  ed=binary_erosion(mask,iterations=2,border_value=0)
  if ed.sum()<12:ed=binary_erosion(mask,iterations=1,border_value=0)
  if ed.sum()<12:ed=mask
  assert ed.sum()>10,(k,mode,ed.sum())
  _,idx=distance_transform_edt(~ed,return_indices=True);a=a[idx[0],idx[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.patches[k]=rect;self.stats[k]={'crop':box,'semantic':mode,'accepted':int(ed.sum()),'total':int(ed.size),'input_rgb_mean':np.round(f[ed].mean(0),2).tolist(),'packed_rgb_mean':np.round(a.mean((0,1)),2).tolist()}
 def uv(self,k,u=.5,v=.5):
  x,y,w,h=self.patches[k];return ((x+np.clip(u,.012,.988)*w)/2048,(y+np.clip(v,.012,.988)*h)/2048)
 def sample(self,k,p):return self.uv(k,.2+.6*((p[0]*2.2+p[2]*1.5+.5)%1),.2+.6*((p[1]*1.4+p[2]*.4+.5)%1))
 def bytes(self):
  z=io.BytesIO();self.img.save(z,format='PNG',optimize=True);return z.getvalue()
def wbody(B,y):
 t=np.clip((y-.94)/.5,0,1)*3;i=min(2,int(t));a=['pelvis','spine_01','spine_02','spine_03'];return blend((B[a[i]],1-(t-i)),(B[a[i+1]],t-i))
def torso(m,B,pos):
 b=B['pelvis'];s=B['spine_03'];head=B['head'];neck=B['neck_01'];W=lambda a,t,p:wbody(B,p[1])
 m.mark('body');start=len(m.p);m.loft([(.89,0,.006,.160,.108),(.98,0,.009,.179,.122),(1.09,0,.010,.181,.129),(1.24,0,.010,.205,.151),(1.39,0,.014,.214,.146),(1.47,0,.016,.155,.103),(1.5,0,.016,.075,.069)],b,'dark',24)
 for i in range(start,len(m.p)):m.j[i],m.w[i]=wbody(B,m.p[i][1])
 m.mark('chest');st=len(m.f);ring_shell(m,[(1.065,.177,.135,.011),(1.14,.191,.147,.012),(1.28,.217,.163,.014),(1.39,.224,.148,.018),(1.46,.154,.098,.016)],W,'metal',28,.015,.0,.018);m.project(st,'torso')
 # Pointed embossed front and back breastplates as curved fitted plates, attached to underlying armor.
 for d in [-1,1]:
  pts=[(-.168,1.395,d*.10),(-.103,1.435,d*.135),(0,1.408,d*.172),(.103,1.435,d*.135),(.168,1.395,d*.10),(.157,1.285,d*.143),(.09,1.261,d*.16),(0,1.221,d*.179),(-.09,1.261,d*.16),(-.157,1.285,d*.143)]
  m.sculpt_plate(pts,s,'metal','trim',.012,(0,0,d),.016,.08)
  pts=[(-.141,1.255,d*.128),(-.081,1.275,d*.155),(0,1.239,d*.169),(.081,1.275,d*.155),(.141,1.255,d*.128),(.12,1.128,d*.142),(0,1.102,d*.152),(-.12,1.128,d*.142)]
  m.sculpt_plate(pts,wbody(B,1.19),'metal2','trim',.010,(0,0,d),.009,.07)
 # Closed neck stem reaches below collar (future director head swap), austere head placeholder not a modeled beak/mask.
 m.mark('neck_anchor');m.tube([(0,1.43,.013),pos['neck_01'],pos['head']+np.array([0,.035,0])],[.069,.066,.071],[s,neck,head],'dark',14)
 m.mark('head_placeholder');m.ellipsoid(pos['head']+np.array([0,.052,-.003]),(.087,.112,.086),head,'head',14,9)
 m.mark('collar');ring_shell(m,[(1.465,.103,.092,.019),(1.50,.096,.087,.020),(1.55,.085,.080,.025)],blend((s,.35),(neck,.65)),'metal2',22,.011)
 # Actual scarf is olive drape around collar and rear, joined to upper torso.
 m.mark('scarf');ring_shell(m,[(1.48,.123,.107,.019),(1.445,.153,.129,.014),(1.41,.196,.147,.013)],s,'scarf',24,.012)
 for d in [-1,1]:
  for k in range(3):
   y=1.445-k*.029;pts=[(-.171,y+.03,d*.094),(-.11,y-.01,d*.132),(0,y-.045,d*.156),(.11,y-.01,d*.132),(.171,y+.03,d*.094)];m.tube(pts,[.024]*5,s,'scarf',8,.86)
 m.mark('straps')
 for sg in [-1,1]:
  for d in [-1,1]:
   pts=[(sg*.11,1.455,d*.091),(sg*.135,1.40,d*.139),(sg*.141,1.31,d*.15),(sg*.148,1.255,d*.13)]
   strap(m,pts,.040,s,'leather',(0,0,d),.009)
 # Broad layered leather belt and buckle with actual source colors.
 m.mark('belt');ba=blend((B['pelvis'],.60),(B['spine_01'],.40));ring_shell(m,[(1.11,.175,.136,.01),(1.08,.190,.146,.01),(1.00,.193,.148,.01),(.975,.182,.139,.01)],ba,'leather',26,.014)
 m.panel([(-.053,1.005,.17),(.053,1.005,.17),(.053,1.071,.17),(-.053,1.071,.17)],ba,'leather','trim',.017,(0,0,1),.15)
 for sg in [-1,1]:
  pts=[(sg*.141,1.05,.133),(sg*.15,.96,.155),(sg*.175,.85,.175),(sg*.19,.72,.18)];strap(m,pts,.038,blend((B['pelvis'],.55),(B['thigh_l'if sg>0 else 'thigh_r'],.45)),'leather',(0,0,1),.012)
 return ba
def limbs(m,B,pos):
 for side,s in [('r',-1),('l',1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];C=B['clavicle_'+side];D=unit(E-A);V=unit(H-E)
  m.mark('sleeves');m.tube([A-D*.04,A+.30*(E-A),A+.68*(E-A),E,E+.25*(H-E),E+.67*(H-E),H],[.073,.084,.080,.063,.064,.051,.038],[blend((C,.3),(U,.7)),U,U,blend((U,.4),(L,.6)),L,L,B['hand_'+side]],'olive',14,1.03)
  # 3 rounded overlapping dome armor sections, source corrosion texture, physically capped each.
  for k in range(3):
   m.mark('shoulder_layers');c=A+D*(.006+k*.056)+np.array([s*.014,.017,0]);rx=.101-k*.010;ry=.076-k*.010;rz=.105-k*.009
   st=len(m.f);m.ellipsoid(c,(rx,ry,rz),U,'metal',14,7);m.project(st,'shoulder')
   m.mark('shoulder_edges');m.tube([(c[0]+rx*math.sin(a),c[1]-.024-k*.002,c[2]+rz*math.cos(a))for a in np.linspace(0,TAU,11)],[.0048]*11,U,'trim',5)
  m.mark('bracers');m.tube([E+V*.028,E+.34*(H-E),E+.70*(H-E),H-V*.016],[.068,.061,.051,.042],L,'metal2',14,1.04)
  for t,r in [(.1,.070),(.86,.045)]:c=E+t*(H-E);m.tube([c-V*.009,c+V*.009],[r,r],L,'leather',12)
  m.mark('wrist_join');m.tube([H-V*.027,H,H+V*.024],[.038,.038,.031],[L,blend((L,.4),(B['hand_'+side],.6)),B['hand_'+side]],'glove',10)
  T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];cb=B['calf_'+side];fb=B['foot_'+side]
  m.mark('legs');m.tube([T,T+.44*(K-T),K,K+.42*(F-K)],[.083,.077,.063,.058],[B['thigh_'+side],B['thigh_'+side],cb,cb],'pants',12)
  m.mark('boots');m.tube([K+.43*(F-K),K+.70*(F-K),F+np.array([0,.03,0]),F],[.067,.064,.060,.054],cb,'boot',14)
  x,y,z=F;m.loft([(.005,x,z+.059,.067,.109),(.018,x,z+.061,.073,.116),(.047,x,z+.057,.072,.112),(.083,x,z+.026,.060,.082),(.126,x,z+.003,.049,.060)],fb,'boot',16)
  m.loft([(.005,x,z+.059,.069,.112),(.019,x,z+.061,.075,.118)],fb,'dark',16)
  for t in [.49,.77]:
   c=K+(F-K)*t;d=unit(F-K);m.tube([c-d*.016,c+d*.016],[.071,.071],cb,'leather',12)
def robe(m,B,ba):
 def sw(a,t,p):
  l=.5+.5*np.tanh(math.sin(a)*2.5);pel=max(.12,1-t*1.1);cal=.17*np.clip((t-.65)/.35,0,1);th=1-pel-cal
  return blend((B['pelvis'],pel),(B['thigh_l'],l*th),(B['thigh_r'],(1-l)*th),(B['calf_l'if l>.5 else 'calf_r'],cal))
 # Closed dark under-robe, rusted olive separate split outer panels with actual source sheet projection.
 m.mark('inner_robe');st=len(m.f);ring_shell(m,[(1.02,.183,.139,.012),(.92,.214,.163,.011),(.81,.239,.179,.011),(.69,.265,.198,.012),(.53,.285,.216,.012),(.43,.294,.219,.013)],sw,'cloth',32,.014,.036,.035)
 m.project(st,'robe')
 m.mark('olive_split')
 # front/back split; four outer pieces connected by belt and thick surface, source olive trim.
 for d in [-1,1]:
  for s in [-1,1]:
   O=[];I=[];L=10
   for k,(y,lo,hi,z) in enumerate([(1.01,.014,.175,.151),(.90,.027,.210,.172),(.78,.045,.237,.193),(.65,.064,.265,.213),(.49,.090,.287,.229),(.43,.104,.278,.230)]):
    row=[];inn=[]
    for q in range(L):
     t=q/(L-1);x=s*(lo+(hi-lo)*t);yy=y+(.052*t if k==5 else 0)+(.014*math.sin(q*2.4) if k>3 else 0);zz=d*(z-.078*t*t);p=np.array([x,yy,zz]);n=unit((s*.35*t,.06,d));aa=math.atan2(x,max(.001,abs(zz)))if d>0 else math.pi-math.atan2(x,max(.001,abs(zz)));bw=sw(aa,k/5,p);mat='trim'if q in (0,L-1) else 'olive';u=.5+x/.63 if d>0 else .5-x/.63;v=(1.02-yy)/.63
     row.append(m.vert(p,n,bw,mat,m.a.sample('olive',p)if mat=='trim' else m.a.uv('robe_'+str(0 if d>0 else 2),u,v)));inn.append(m.vert(p-n*.013,-n,bw,'cloth'))
    O.append(row);I.append(inn)
   for k in range(len(O)-1):
    for q in range(L-1):m.quad(O[k][q],O[k][q+1],O[k+1][q+1],O[k+1][q]);m.quad(I[k][q+1],I[k][q],I[k+1][q],I[k+1][q+1])
    for q in [0,L-1]:m.quad(O[k][q],I[k][q],I[k+1][q],O[k+1][q])
   for k in [0,-1]:
    for q in range(L-1):m.quad(O[k][q],I[k][q],I[k][q+1],O[k][q+1])
 # Short hip apron outer layer above longer robe, connected at belt.
 m.mark('hip_layer')
 for d in [-1,1]:
  for s in [-1,1]:
   pts=[(s*.052,1.015,d*.135),(s*.165,1.015,d*.108),(s*.230,.80,d*.119),(s*.240,.70,d*.137),(s*.125,.741,d*.177),(s*.061,.71,d*.169)]
   m.panel(pts,blend((B['pelvis'],.72),(B['thigh_l'if s>0 else 'thigh_r'],.28)),'olive','trim',.011,(s*.25,0,d),.08)
def vials(m,B,ba):
 for s in [-1,1]:
  x=s*.210;z=.128
  m.mark('sealed_vial');m.loft([(.813,x,z,.042,.035),(.824,x,z,.049,.040),(.91,x,z,.051,.041),(.94,x,z,.043,.034),(.96,x,z,.021,.020),(.995,x,z,.021,.020)],ba,'glass',12)
  for lo,hi,r,mat in [(.805,.826,.050,'vialmetal'),(.989,1.015,.027,'vialmetal'),(.963,.973,.027,'vialmetal'),(.865,.898,.052,'vialstrap')]:
   m.loft([(lo,x,z,r,r*.83),(hi,x,z,r,r*.83)],ba,mat,12)
  # Real holster strap to belt, extends from body behind bottle and wraps cap. No opening/use.
  m.mark('vial_holster');strap(m,[(s*.166,1.067,.115),(s*.193,1.01,.091),(s*.210,.936,.085),(s*.210,.879,.087)],.044,ba,'vialstrap',(0,0,1),.011);m.panel([(x-.037,.869,z+.047),(x+.037,.869,z+.047),(x+.037,.895,z+.047),(x-.037,.895,z+.047)],ba,'vialstrap','vialmetal',.009,(0,0,1),.10)
def make():
 base,raw=read_glb(source('human_m.glb'));source('necromancer_glb_source.glb');source('vermos_face.png');source('belt_vial.png');B={base['nodes'][i]['name']:k for k,i in enumerate(base['skins'][0]['joints'])};gp=global_pos(base);pos={base['nodes'][i]['name']:gp[i]for i in base['skins'][0]['joints']};a=Atlas();m=Tagged(a)
 ba=torso(m,B,pos);limbs(m,B,pos);robe(m,B,ba);vials(m,B,ba)
 q=base['meshes'][5]['primitives'][0];at=q['attributes'];P=access(base,raw,at['POSITION']);N=access(base,raw,at['NORMAL']);J=access(base,raw,at['JOINTS_0']);W=access(base,raw,at['WEIGHTS_0']);F=access(base,raw,q['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)];hj={i for n,i in B.items()if any(k in n for k in ['hand','thumb','index','middle','ring','pinky','wrist_h'])};sel=F[np.isin(dom[F],list(hj)).any(1)]
 m.mark('source_hands');cache={}
 for tri in sel:
  ids=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(P[i],N[i],(J[i],W[i]),'glove')
   ids.append(cache[i])
  m.tri(*ids)
 p,n,uv,J,W,f,tags,deg=m.final_arrays();print('TRI',len(f),{k:int((tags==k).sum())for k in set(tags)},flush=True);assert len(f)<=16000,len(f)
 nodes=copy.deepcopy(base['nodes'][:70]);nodes[0]['children']=[1,70];nodes.append({'name':'vermos_mesh','mesh':0,'skin':0})
 j=dict(asset=copy.deepcopy(base['asset']),scene=0,scenes=[{'nodes':[0]}],nodes=nodes,skins=copy.deepcopy(base['skins']),buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(j,b'');ib=access(base,raw,base['skins'][0]['inverseBindMatrices']);w.j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'vermos_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(a.bytes()),'mimeType':'image/png','name':'vermos_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'vermos_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.85,'metallicFactor':.04}}]
 TN={x['name']:i for i,x in enumerate(base['nodes'][:70])};parents={c:i for i,x in enumerate(base['nodes'][:70])for c in x.get('children',[])if c<70};IB=ib.reshape(-1,4,4).transpose(0,2,1)
 foot=np.unique(f[tags=='boots']);sole=foot[p[foot,1]<.035];robeids=np.unique(f[np.isin(tags,['inner_robe','olive_split','hip_layer'])]);vialids=np.unique(f[np.isin(tags,['sealed_vial','vial_holster'])]);h=np.c_[p,np.ones(len(p))]
 def evaluate(data,t,globals=False):
  tr={}
  for nam,pa,tt,v,sl in data:tr[nam,pa]=(sl(np.clip(t,tt[0],tt[-1])).as_matrix()if sl else Rotation.from_quat(v[0]).as_matrix())if pa=='rotation'else np.array([np.interp(t,tt,v[:,q])for q in range(3)])
  g={}
  for k,x in enumerate(base['nodes'][:70]):
   M=np.eye(4);nam=x['name'];M[:3,:3]=tr.get((nam,'rotation'),Rotation.from_quat(x.get('rotation',[0,0,0,1])).as_matrix());M[:3,3]=tr.get((nam,'translation'),x.get('translation',[0,0,0]));g[k]=g[parents[k]]@M if k in parents else M
  M=np.stack([g[i]for i in base['skins'][0]['joints']])@IB;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];return (pp,g)if globals else pp
 reports={};mapping={'idle':'idle','walk':'walk','run':'run','attack':'taunt','hit':'hit','death':'die_back'}
 for name,sn in mapping.items():
  ac=next(q for q in base['animations']if q['name']==sn);data=[]
  for c in ac['channels']:
   q=ac['samplers'][c['sampler']];tt=access(base,raw,q['input']).ravel();v=access(base,raw,q['output']);nam=base['nodes'][c['target']['node']]['name'];pa=c['target']['path'];assert nam in TN
   data.append([nam,pa,tt,v.astype(np.float32),Slerp(tt,Rotation.from_quat(v))if pa=='rotation'and len(tt)>1 else None])
  pel=next((x for x in data if x[0]=='pelvis'and x[1]=='translation'),None)
  if pel is None:
   ts=np.linspace(0,max(float(x[2][-1])for x in data),int(round(max(float(x[2][-1])for x in data)*60))+1,dtype=np.float32);pel=['pelvis','translation',ts,np.repeat(np.array(base['nodes'][TN['pelvis']]['translation'],np.float32)[None,:],len(ts),axis=0),None];data.append(pel)
  ts=pel[2];pre=np.array([evaluate(data,float(t))[sole,1].min()for t in ts]);delta=.004-pre if name in ['idle','walk','hit','attack'] else np.maximum(0,.004-pre)if name=='run'else np.zeros(len(ts));pel[3][:,1]+=delta.astype(np.float32)
  channels=[];samplers=[]
  for nam,pa,t,v,sl in data:
   samplers.append({'input':w.arr(t,'SCALAR',limits=True),'output':w.arr(v,'VEC4'if pa=='rotation'else 'VEC3'),'interpolation':'LINEAR'});channels.append({'sampler':len(samplers)-1,'target':{'node':TN[nam],'path':pa}})
  w.j['animations'].append({'name':name,'channels':channels,'samplers':samplers})
  T=max(float(t[-1])for _,_,t,_,_ in data);rows=[]
  for t in np.linspace(0,T,61):
   pp,g=evaluate(data,t,True);wr={}
   for side in ['l','r']:
    o=g[TN['lowerarm_'+side]][:3,3];h0=g[TN['hand_'+side]][:3,3];mid=g[TN['middle_01_'+side]][:3,3];wr[side]=float(np.degrees(np.arccos(np.clip(unit(h0-o)@unit(mid-h0),-1,1))))
   rows.append({'time':float(t),'sole_floor_mm':float(pp[sole,1].min()*1000),'robe_floor_mm':float(pp[robeids,1].min()*1000),'vial_floor_mm':float(pp[vialids,1].min()*1000),'body_floor_mm':float(pp[:,1].min()*1000),'wrist_l_deg':wr['l'],'wrist_r_deg':wr['r']})
  reports[name]={'source_clip':sn,'duration':T,'rotation_arrays_exact':True,'source_rotation_channel_count':sum(pa=='rotation'for _,pa,_,_,_ in data),'pelvis_y_delta_minmax_mm':[float(delta.min()*1000),float(delta.max()*1000)],'rows':rows,'min_sole_floor_mm':min(x['sole_floor_mm']for x in rows),'min_robe_floor_mm':min(x['robe_floor_mm']for x in rows),'min_vial_floor_mm':min(x['vial_floor_mm']for x in rows),'max_wrist_l_deg':max(x['wrist_l_deg']for x in rows),'max_wrist_r_deg':max(x['wrist_r_deg']for x in rows)}
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'vermos.glb');rawb=(out/'vermos.glb').read_bytes();receipt={'sources':SRC,'git_blob':sha_git(rawb),'sha256':hashlib.sha256(rawb).hexdigest(),'triangles':len(f),'groups':{str(k):int((tags==k).sum())for k in set(tags)},'bones':69,'atlas':[2048,2048],'head_placeholder':'closed unfeatured neutral head anchor only, director owns plague helmet and eyes','source_hand_triangles':len(sel),'source_rig_skin_IB_exact':True,'degenerate_removed':deg,'uv_cross_chart_isolated':m.uv_isolated_triangles,'source_masks':a.stats,'motion_origin':'human_m exact unarmed idle walk run taunt hit die_back; no handheld weapon, taunt not plague power','motion':reports,'wrist_metric':'angle between elbow→wrist and wrist→middle_01 global positions, nominal neutral <=20 degrees. No source wrist curve change.'}
 (out/'vermos_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items()if k!='motion'},indent=2),flush=True);print({k:{kk:vv for kk,vv in v.items()if kk!='rows'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
