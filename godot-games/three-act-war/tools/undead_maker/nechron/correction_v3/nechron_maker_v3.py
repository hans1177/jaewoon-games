"""Nechron body and optional existing exact staff candidate. Source skeletal 69 rig; no final head or summon magic."""
from lich_maker import Tagged,ring_shell,strap,torus,chain,hands,blend
from pathlib import Path
import sys,math,json,copy,io,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree,ConvexHull
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
TAU=math.pi*2
SRC={'nechron.png':'0064d8dbea5c792d503ec8852048e67853368d74','nechron_face.png':'2d82775d33d53f7ea5dea71bfe09313ea8a5a3b8','staff.png':'28f710f18e3f20d2402a9c06532c0fc6b337be5f','skeleton_pirate.glb':'2837b320023fc9c7a2a93c872f311fd4d0f5e010','skeleton_pirate_skin.jpg':'1710c638eada4a2d00cbd5f2f13ac77ee8b0e99c','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304','lich_source.glb':'420a039f49153e4c02be0a60b5a375f8934b44c1','necromancer_glb_source.glb':'07479010139e654e4c0de14a7410c7858c1fe7c3','bones_approved.glb':'bc1746f15abbbb84d510747a5c7c6e9bb1abfe98'}
def source(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
def atlas_image(j,b):
 q=j['bufferViews'][j['images'][0]['bufferView']];return Image.open(io.BytesIO(b[q.get('byteOffset',0):q.get('byteOffset',0)+q['byteLength']])).convert('RGB')
class Atlas:
 def __init__(self,l,lb,d,db,sk,sb):
  self.art=Image.open(io.BytesIO(source('nechron.png'))).convert('RGB');self.face=Image.open(io.BytesIO(source('nechron_face.png'))).convert('RGB');self.img=Image.new('RGB',(2048,2048),(43,44,43));self.patches={};self.stats={};self.counts={}
  B=self.art
  # Exact source skull placeholder chart and existing staff UV chart are separately packed; donor geometry retained.
  # Approved bare skull exact topology/UV source. Only bone palette calibrated to exact Nechron forehead.
  skimg=atlas_image(sk,sb);crop=np.array(skimg.crop((864,0,2048,956))).astype(float);f=np.array(self.face.crop((154,220,220,270))).astype(float);target=f.mean((0,1));don=np.array(skimg.crop((1580,30,1705,100))).astype(float);q=(don[...,0]>don[...,1]+4)&(don[...,1]>don[...,2]+5)&(don.mean(2)>100);ref=don[q].mean(0);coef=np.clip(target/ref,.80,1.12);mask=(crop[...,0]>crop[...,1]+4)&(crop[...,1]>crop[...,2]+5)&(crop.mean(2)>85);crop[mask]*=coef
  # Blend direct source rear bone detail into the existing clean donor rear chart, not triangle-partition UVs.
  qr=np.array(self.face.crop((1111,198,1458,558))).astype(float);r,g,b=qr.transpose(2,0,1);valid=(qr.mean(2)>85)&(r>g+5)&(g>b+5);valid=binary_erosion(valid,iterations=1);_,ix=distance_transform_edt(~valid,return_indices=True);qr=qr[ix[0],ix[1]];overlay=np.array(Image.fromarray(np.uint8(qr)).resize((520,388),Image.Resampling.BILINEAR)).astype(float)
  region=crop[428:816,652:1172];dr,dg,db0=region.transpose(2,0,1);bone=(region.mean(2)>85)&(dr>dg+4)&(dg>db0+5);yy,xx=np.mgrid[0:388,0:520];fade=np.minimum(np.minimum(xx,519-xx),np.minimum(yy,387-yy));alpha=(np.clip(fade/38,0,1)*bone*.42)[...,None];region[:]=region*(1-alpha)+overlay*alpha
  self.img.paste(Image.fromarray(np.uint8(np.clip(crop,0,255))).resize((1040,512),Image.Resampling.BILINEAR),(0,0));self.patches['skull_donor']=(0,0,1040,512);self.stats['skull_donor']={'approved_source':'bones component71','target_forehead_rgb':target.tolist(),'donor_reference_rgb':ref.tolist(),'bone_only_scale':coef.tolist(),'bone_pixels':int(mask.sum())}
  self.semantic('skull_rear',self.face,(1111,198,1458,558),(1644,926,398,236),'bone')
  self.semantic('steel_plate',B,(155,177,211,236),(1644,1168,126,120),'blacksteel')
  self.semantic('steel_dark',B,(75,348,113,412),(1776,1168,126,120),'blacksteel')
  self.semantic('steel_trim',B,(157,204,208,242),(1908,1168,134,120),'bronze')
  self.semantic('crown_black',self.face,(102,352,140,375),(1644,1294,126,122),'blacksteel')
  self.semantic('crown_trim',self.face,(160,337,198,365),(1776,1294,126,122),'bronze')
  self.semantic('crown_gem',self.face,(227,289,285,370),(1908,1294,134,122),'gem')
  self.add('staff_donor',atlas_image(d,db),(108,686,1944,1750),(1046,0,996,512))
  self.add('robe_0',B,(140,394,429,845),(0,518,400,900),[(210,395),(357,394),(390,449),(398,511),(408,598),(425,682),(421,775),(399,838),(366,794),(337,774),(312,799),(288,824),(266,777),(244,793),(218,827),(176,841),(171,793),(144,775),(154,684),(170,602),(180,517),(190,451)])
  self.add('robe_1',B,(638,392,851,832),(406,518,300,900),[(719,394),(811,395),(831,430),(840,496),(832,593),(849,705),(833,819),(811,802),(791,822),(774,791),(743,812),(729,779),(704,822),(661,831),(639,824),(657,731),(674,630),(684,551),(698,464)])
  self.add('robe_2',B,(1111,395,1398,842),(712,518,400,900),[(1182,395),(1316,395),(1340,451),(1352,514),(1365,600),(1391,680),(1394,773),(1374,814),(1350,785),(1324,827),(1284,787),(1250,837),(1219,788),(1182,827),(1155,788),(1134,813),(1113,775),(1127,680),(1141,600),(1152,514),(1165,449)])
  # Exact dark/teal source lapel and armor semantic interior (separate source patches).
  self.add('torso_0',B,(207,185,361,361),(1118,518,298,402),[(235,186),(337,186),(357,220),(355,282),(349,354),(219,354),(211,289),(209,221)])
  self.add('torso_1',B,(699,188,817,360),(1422,518,298,402),[(726,188),(779,191),(808,220),(816,275),(811,356),(709,356),(704,280),(701,222)])
  self.add('torso_2',B,(1168,183,1329,356),(1726,518,316,402),[(1193,183),(1301,183),(1327,222),(1323,277),(1315,355),(1179,355),(1170,275),(1168,220)])
  self.add('pirate',Image.open(io.BytesIO(source('skeleton_pirate_skin.jpg'))).convert('RGB'),(0,0,1024,1024),(1118,926,520,492))
  # Source semantic swatches: all crops strictly inside a material, no source background.
  sw=[('bone',B,(263,254,273,261)),('dark',B,(205,276,221,300)),('eye',B,(277,74,283,81)),('trim',B,(288,369,296,379)),('leather',B,(230,370,246,379)),('cloth',B,(168,693,182,718)),('metal',B,(180,201,195,214)),('metal2',B,(84,381,95,394)),('teal',B,(238,525,256,549)),('gold',B,(288,364,298,375)),('glass',B,(281,465,289,479)),('boot',B,(202,926,218,940)),('bronze',B,(278,435,285,447)),('scarft',B,(268,178,289,210)),('black',B,(229,697,243,726)),('teeth',B,(282,101,292,110))]
  for i,(k,im,box) in enumerate(sw):
   x=(i%8)*255;y=1424+(i//8)*307;self.add(k,im,box,(x,y,248,298))
  # Material charts used by the old plate helper: source dark metal and teal semantic swatches per view.
  for k in ['metal','teal']:
   for v in range(3):self.patches[k+'_'+str(v)]=self.patches[k]
 def semantic(self,k,im,box,rect,mode):
  a=np.array(im.crop(box)).astype(float);r,g,b=a.transpose(2,0,1);L=a.mean(2);ch=np.ptp(a,axis=2)
  mask={'blacksteel':(L>16)&(L<83)&(ch<30),'bronze':(L>55)&(L<185)&(r>g+4)&(g>b+5),'bone':(L>85)&(r>g+5)&(g>b+5),'gem':(g>r+22)&(b>r+23)&(L>35)}[mode];ed=binary_erosion(mask,iterations=1,border_value=0)
  if ed.sum()<20:ed=mask
  assert ed.sum()>20,(k,int(ed.sum()))
  _,idx=distance_transform_edt(~ed,return_indices=True);z=a[idx[0],idx[1]];x,y,w,h=rect;self.img.paste(Image.fromarray(np.uint8(z)).resize((w,h),Image.Resampling.BILINEAR),(x,y));self.patches[k]=rect;self.stats[k]={'source_crop':box,'semantic':mode,'interior_pixels':int(ed.sum()),'input_rgb_mean':a[ed].mean(0).tolist(),'packed_rgb_mean':z.mean((0,1)).tolist()}
 def add(self,k,im,box,rect,poly=None):
  a=np.array(im.crop(box))
  if poly:
   m=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(m).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(m),iterations=2);mask &= ~((a.mean(2)>135)&(a.max(2).astype(int)-a.min(2).astype(int)<14)) if k.startswith('robe_') else True;_,idx=distance_transform_edt(~mask,return_indices=True);a=a[idx[0],idx[1]];self.stats[k]={'source_crop':box,'semantic_mask_interior_pixels':int(mask.sum())}
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.BILINEAR),(x,y));self.patches[k]=rect
 def uv(self,k,u=.5,v=.5):
  x,y,w,h=self.patches[k];return ((x+np.clip(u,.008,.992)*w)/2048,(y+np.clip(v,.008,.992)*h)/2048)
 def sample(self,k,p):return self.uv(k,.2+.6*((p[0]*2.2+p[2]*1.5+.5)%1),.2+.6*((p[1]*1.4+p[2]*.4+.5)%1))
 def bytes(self):
  z=io.BytesIO();self.img.save(z,format='PNG',optimize=True);return z.getvalue()
def components(j,b):
 q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);_,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);return P,N,U,J,W,F,l[g[:,0]]
def donor_parts(m,l,lb,d,db,B,pos,sk,sb):
 # Approved bones component71 is unhelmeted anatomical skull. Scale only X/Y to prior
 # Nechron envelope, retain rig/weights; direct source rear cranium and gold bone palette.
 P,N,U,J,W,F,c=components(sk,sb);assert int((c==71).sum())==2688
 vip=np.unique(F[c==71]);headp=P[vip].copy();center=np.array([0,1.6097,.047]);scale=np.array([.795,.970,1.0]);headp=(headp-center)*scale+center
 m.mark('skull_nechron');cache={}
 for tri in F[c==71]:
  nn=N[tri].mean(0);rear=False;q=[]
  for i in tri:
   key=(int(i),rear)
   if key not in cache:
    pp=(P[i]-center)*scale+center;normal=unit(N[i]/scale)
    if rear:
     u=.5-pp[0]/.248;v=(1.938-pp[1])/.213;uv=m.a.uv('skull_rear',u,v);mat='skull_rear'
    else:uv=m.a.uv('skull_donor',(U[i,0]*2048-864)/1184,U[i,1]*2048/956);mat='skull_donor'
    cache[key]=m.vert(pp,normal,(J[i],W[i]),mat,uv)
   q.append(cache[key])
  m.tri(*q)
 # Crown physically fitted to transformed skull convex envelope, black pointed circlet
 # and narrow source bronze edging. Circlet rises/shrinks continuously around cranium.
 hull=ConvexHull(headp);eq=hull.equations;zc=.058
 def radius(a,y):
  o=np.array([0,y,zc]);d=np.array([math.sin(a),0,math.cos(a)]);den=eq[:,:3]@d;num=-(eq[:,:3]@o+eq[:,3]);ok=den>1e-7;return float(np.min(num[ok]/den[ok]))
 def cp(a,y,d):r=radius(a,y)+d;return np.array([r*math.sin(a),y,zc+r*math.cos(a)])
 H=B['head'];S=64;lo=[];hi=[];lin=[];hin=[];q0=[];q1=[];q2=[];q3=[];mo=[[],[]];mi=[[],[]];m.mark('crown')
 for i in range(S):
  a=TAU*i/S;wave=(.5+.5*math.cos(a*8))**3.2;bottom=1.806+.009*math.cos(a*8);top=1.849+.056*wave
  n=np.array([math.sin(a),.06,math.cos(a)]);lo.append(m.vert(cp(a,bottom,.009),n,H,'crown_black'));hi.append(m.vert(cp(a,top,.010),n,H,'crown_black'));lin.append(m.vert(cp(a,bottom,-.006),-n,H,'crown_black'));hin.append(m.vert(cp(a,top,-.005),-n,H,'crown_black'))
  for k,f in enumerate([1/3,2/3]):
   yy=bottom+(top-bottom)*f;mo[k].append(m.vert(cp(a,yy,.0115),n,H,'crown_black'));mi[k].append(m.vert(cp(a,yy,-.006),-n,H,'crown_black'))
  q0.append(m.vert(cp(a,bottom+.001,.0105),n,H,'crown_trim'));q1.append(m.vert(cp(a,bottom+.004,.011),n,H,'crown_trim'));q2.append(m.vert(cp(a,top-.004,.011),n,H,'crown_trim'));q3.append(m.vert(cp(a,top-.001,.0105),n,H,'crown_trim'))
 for i in range(S):
  k=(i+1)%S;oo=[lo,*mo,hi];inn=[lin,*mi,hin];
  for r in range(3):m.quad(oo[r][i],oo[r][k],oo[r+1][k],oo[r+1][i]);m.quad(inn[r][k],inn[r][i],inn[r+1][i],inn[r+1][k])
  m.quad(lo[i],lin[i],lin[k],lo[k]);m.quad(hi[k],hin[k],hin[i],hi[i]);m.quad(q0[i],q0[k],q1[k],q1[i]);m.quad(q2[i],q2[k],q3[k],q3[i])
 # Central pointed diamond plate and teal faceted source gem, seated in front band.
 m.mark('crown_gem');pts=[(0,1.918,.0),(.046,1.85,.0),(0,1.783,.0),(-.046,1.85,.0)]
 def frontpos(x,y,offset):
  a=math.asin(np.clip(x/max(radius(0,y),.08),-.75,.75));v=cp(a,y,offset);v[0]=x;return v
 outer=[frontpos(x,y,.014)for x,y,_ in pts];inner=[frontpos(x*.76,1.85+(y-1.85)*.77,.020)for x,y,_ in pts];back=[frontpos(x,y,-.008)for x,y,_ in pts];o=[m.vert(v,(0,.03,1),H,'crown_trim')for v in outer];ii=[m.vert(v,(0,.03,1),H,'crown_black')for v in inner];bb=[m.vert(v,(0,0,-1),H,'crown_black')for v in back]
 for i in range(4):
  k=(i+1)%4;m.quad(o[i],o[k],ii[k],ii[i]);m.quad(bb[i],bb[k],o[k],o[i])
 m.quad(bb[0],bb[1],bb[2],bb[3]);gpts=[frontpos(x*.57,1.85+(y-1.85)*.58,.027)for x,y,_ in pts]
 gg=[m.vert(v,(0,0,1),H,'crown_gem',m.a.uv('crown_gem',.5+v[0]/.080,.5-(v[1]-1.85)/.095))for v in gpts];gc=m.vert(frontpos(0,1.85,.048),(0,0,1),H,'crown_gem',m.a.uv('crown_gem',.5,.5))
 for i in range(4):
  k=(i+1)%4;m.quad(ii[i],ii[k],gg[k],gg[i]);m.tri(gg[i],gg[k],gc)
 # Reuse all 30 exact existing staff components, rigid hand_r (geometry translated only), no extra invented prop.
 P,N,U,J,W,F,c=components(d,db);names=[d['nodes'][i]['name']for i in d['skins'][0]['joints']];sel=[]
 for k in np.unique(c):
  ix=np.unique(F[c==k]);dom=names[int(np.bincount(J[ix].ravel(),W[ix].ravel()).argmax())]
  if dom=='hand_r'and k!=7:sel.append(k)
 ff=F[np.isin(c,sel)];ix=np.unique(ff);assert len(ff)==1544 and np.unique(J[ix][W[ix]>0]).tolist()==[B['hand_r']]
 gp=global_pos(d);old=gp[d['skins'][0]['joints'][B['hand_r']]];delta=pos['hand_r']-old
 m.mark('staff');cache={}
 for tri in ff:
  q=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(P[i]+delta,N[i],B['hand_r'],'staff_donor',m.a.uv('staff_donor',(U[i,0]*2048-108)/1836,(U[i,1]*2048-686)/1064))
   q.append(cache[i])
  m.tri(*q)
 shaft=P[np.unique(F[c==2])]+delta;center=shaft.mean(0);_,_,vt=np.linalg.svd(shaft-center,full_matrices=False);axis=vt[0];grip=center+axis*np.dot(pos['hand_r']-center,axis)
 return grip,axis,delta,len(ff),len(sel)
def torso(m,B,pos):
 m.mark('ribs')
 def spineweight(y):return blend((B['pelvis'],max(.001,1-(y-.95)/.25)),(B['spine_01'],max(.001,1-abs(y-1.10)/.16)),(B['spine_02'],max(.001,1-abs(y-1.27)/.19)),(B['spine_03'],max(.001,(y-1.22)/.23)))
 m.tube([(0,.938,0),(0,1.013,.005),(0,1.10,.005)],[.075,.059,.042],[B['pelvis'],B['pelvis'],B['spine_01']],'bone',12)
 for i in range(8):
  y=1.04+i*.060;m.ellipsoid((0,y,.005),(.040,.028,.036),spineweight(y),'bone',8,4)
 for i in range(6):
  y=1.48-i*.058;rx=[.126,.150,.164,.157,.139,.106][i];rz=.108*(1-i*.045)
  for s in [-1,1]:
   t=np.linspace(0,math.pi*.88,8);pts=[(s*rx*math.sin(a),y-.033*math.sin(a)-.016*a,.006+rz*math.cos(a))for a in t];m.tube(pts,[.0165-.0007*i]*len(pts),spineweight(y),'bone',7,.83)
 m.tube([(0,1.105,-.048),(0,1.19,-.058),(0,1.27,-.069),(0,1.35,-.079),(0,1.44,-.084)],[.043,.047,.050,.050,.043],[spineweight(y) for y in (1.105,1.19,1.27,1.35,1.44)],'bone',10)
 m.tube([(0,1.45,.115),(0,1.34,.128),(0,1.23,.099)],[.023,.020,.014],B['spine_03'],'bone',9)
 m.tube([(0,1.46,.018),(0,1.55,.025),(0,1.62,.042),(0,1.69,.055)],[.047,.043,.047,.057],[B['spine_03'],B['neck_01'],B['neck_01'],B['head']],'bone',12)
 for y in [1.50,1.545,1.59,1.635,1.675]:m.ellipsoid((0,y,.038),(.052,.026,.043),B['neck_01'],'bone',8,4)
 # Fitted coat side/rear shell open on rib-facing front. Closure is physical, not a painted torso plane.
 m.mark('coat');rings=[(1.13,.170,.126,.004),(1.23,.172,.134,.005),(1.36,.194,.147,.005),(1.48,.206,.134,.010),(1.56,.154,.099,.016)]
 O=[];I=[];N=22
 for k,(y,rx,rz,zc) in enumerate(rings):
  oo=[];ii=[];gap=.52 if k<3 else .43
  for i in range(N+1):
   t=gap+(TAU-2*gap)*i/N;p=np.array([rx*math.sin(t),y,zc+rz*math.cos(t)]);n=unit((math.sin(t),.08,math.cos(t)));ba=spineweight(y);oo.append(m.vert(p,n,ba,'cloth'));ii.append(m.vert(p-n*.012,-n,ba,'cloth'))
  O.append(oo);I.append(ii)
 for k in range(len(rings)-1):
  for i in range(N):m.quad(O[k][i],O[k][i+1],O[k+1][i+1],O[k+1][i]);m.quad(I[k][i+1],I[k][i],I[k+1][i],I[k+1][i+1])
  for i in [0,N]:m.quad(O[k][i],I[k][i],I[k+1][i],O[k+1][i])
 for k in [0,-1]:
  for i in range(N):m.quad(O[k][i],I[k][i],I[k][i+1],O[k][i+1])
 # Distinct teal long lapels gold bordered; source rib aperture remains broad and real.
 m.mark('lapels')
 for s in [-1,1]:
  pts=[(s*.094,1.54,.084),(s*.15,1.50,.14),(s*.181,1.42,.135),(s*.180,1.29,.12),(s*.136,1.15,.128),(s*.092,1.19,.143),(s*.111,1.32,.157),(s*.094,1.43,.136)]
  m.sculpt_plate(pts,B['spine_03'],'teal','trim',.008,(s*.25,.02,1),.010,.10)
 # High back collar flares around skeletal neck with open front, and scarf drape with real surface thickness.
 m.mark('scarf');m.weighted_collar([(1.51,0,.011,.154,.108,0,.035),(1.58,0,.012,.110,.091,.25,.013),(1.64,0,.014,.105,.083,.5,.008)],B['spine_03'],B['neck_01'],'black',18,.012)
 for k in range(3):
  y=1.48-k*.035;pts=[(-.125,y+.066-k*.005,.091),(-.082,y+.018,.132),(0,y-.027,.146+k*.010),(.082,y+.018,.132),(.125,y+.066-k*.005,.091)];m.tube(pts,[.018]*len(pts),B['spine_03'],'scarft',8,.48)
 for k in range(3):
  y=1.49-k*.039;pts=[(-.137,y+.048,-.086),(-.07,y-.010,-.136),(0,y-.076,-.154),(.07,y-.01,-.136),(.137,y+.048,-.086)];m.tube(pts,[.020]*len(pts),B['spine_03'],'scarft',8,.52)
 # Belt secured to pelvis blend with 3 talisman pendants, each one closed geometric container.
 m.mark('belt');belt=blend((B['pelvis'],.62),(B['spine_01'],.38));ring_shell(m,[(1.14,.166,.131,.010),(1.16,.180,.145,.010),(1.225,.18,.145,.010),(1.244,.165,.131,.010)],belt,'leather',24,.013)
 m.panel([(-.043,1.166,.161),(.043,1.166,.161),(.043,1.217,.161),(-.043,1.217,.161)],belt,'leather','bronze',.011,(0,0,1),.17)
 m.mark('talismans')
 for x in [-.059,.014,.084]:
  z=.162 if abs(x)<.05 else .155;torus(m,(x,1.132,z),(1,0,0),(0,1,0),.011,.024,.004,belt,'bronze',10,5)
  m.tube([(x,1.117,z),(x,1.095,z),(x,1.08,z)],[.009,.010,.015],belt,'bronze',8)
  m.loft([(1.079,x,z,.025,.020),(1.055,x,z,.027,.023),(.958,x,z,.027,.024),(.946,x,z,.017,.015)],belt,'metal2',8)
  for yy in [1.066,.955]:m.loft([(yy-.005,x,z,.028,.025),(yy+.005,x,z,.028,.025)],belt,'bronze',8,False)
  for dx in [-.020,.020]:m.tube([(x+dx,1.064,z+.020),(x-dx,.956,z+.020)],[.0035,.0035],belt,'trim',4)
def sleeves_boots(m,B,pos):
 for side,s in [('r',-1),('l',1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];C=B['clavicle_'+side];D=unit(E-A);V=unit(H-E)
  m.mark('sleeve');m.tube([A-D*.023,A+.14*(E-A),A+.48*(E-A),A+.82*(E-A),E,E+.30*(H-E),E+.66*(H-E),H-V*.018],[.065,.073,.062,.052,.049,.052,.042,.034],[blend((C,.35),(U,.65)),U,U,U,blend((U,.4),(L,.6)),L,L,L],'dark',14,1.04)
  m.mark('shoulders')
  for k in range(3):
   c=A+D*(.012+k*.062);x,y,z=c;h=.088-k*.014;ext=.115-k*.011
   for d in [-1,1]:
    pts=[(x-s*.05,y+h,z+d*.050),(x+s*.032,y+h+.018,z+d*.066),(x+s*ext,y-.005,z+d*.085),(x+s*(ext+.029),y-.045,z+d*.063),(x+s*.029,y-.068,z+d*.105),(x-s*.047,y-.035,z+d*.092)]
    m.panel(pts,U,'steel_plate','steel_trim',.016,(s*.20,.13,d),.12)
   m.tube([c-D*.022,c+D*.025,c+D*.047],[.084,.101,.088],U,'steel_dark',10)
  # short teal sleeve layer under pauldrons, source mantle ends before forearm
  m.mark('shoulder_cloth')
  for d in [-1,1]:
   x,y,z=A+D*.13;pts=[(x-s*.068,y+.081,z+d*.080),(x+s*.065,y+.075,z+d*.079),(x+s*.110,y-.15,z+d*.093),(x+s*.028,y-.189,z+d*.110),(x-s*.067,y-.111,z+d*.088)]
   m.panel(pts,U,'teal','trim',.010,(s*.18,.02,d),.10)
  m.mark('bracers');m.tube([E+V*.034,E+.35*(H-E),E+.73*(H-E),H-V*.018],[.059,.062,.051,.046],L,'steel_dark',12)
  for t,r in [(.15,.064),(.87,.047)]:c=E+t*(H-E);m.tube([c-V*.006,c+V*.006],[r,r],L,'steel_trim',12)
  m.mark('wrist_bridge');m.tube([H-V*.026,H,H+V*.045],[.030,.032,.031],[L,blend((L,.4),(B['hand_'+side],.6)),B['hand_'+side]],'bone',10)
  T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];cb=B['calf_'+side];fb=B['foot_'+side];m.mark('legs');m.tube([T,T+.48*(K-T),K,K+.43*(F-K)],[.085,.084,.067,.064],[B['thigh_'+side],B['thigh_'+side],cb,cb],'cloth',12)
  m.mark('boots');m.tube([K+.52*(F-K),K+.75*(F-K),F+np.array([0,.032,0]),F],[.070,.072,.069,.066],cb,'boot',14)
  x,y,z=F;m.loft([(.007,x,z+.072,.073,.129),(.024,x,z+.073,.082,.137),(.060,x,z+.065,.080,.134),(.105,x,z+.03,.067,.093),(.151,x,z+.012,.059,.069)],fb,'boot',16)
  for y,r in [(.020,.082),(.039,.082)]:m.loft([(y-.004,x,z+.072,r,.137),(y+.004,x,z+.072,r,.137)],fb,'trim',14,False)
  for t in [.57,.77]:
   c=K+(F-K)*t;D2=unit(F-K);m.tube([c-D2*.009,c+D2*.009],[.075,.075],cb,'leather',12)
  m.panel([(x-.053,.08,z+.17),(x,.10,z+.191),(x+.053,.08,z+.17),(x+.042,.124,z+.081),(x-.042,.124,z+.081)],fb,'boot','trim',.009,(0,.6,1),.12)
def robe(m,B):
 def sw(a,t,p):
  s=math.sin(a);l=.5+.5*np.tanh(s*2.5);pel=max(.14,1-t*1.1);cal=.25*np.clip((t-.55)/.45,0,1);th=1-pel-cal;return blend((B['pelvis'],pel),(B['thigh_l'],l*th),(B['thigh_r'],(1-l)*th),(B['calf_l'if l>.5 else 'calf_r'],cal))
 m.mark('robe');k=len(m.f);outer,inner=ring_shell(m,[(1.192,.173,.139,.008),(1.03,.208,.162,.010),(.85,.240,.187,.012),(.67,.267,.210,.013),(.49,.292,.229,.014),(.32,.305,.229,.012)],sw,'cloth',32,.013,.043,.05)
 m.project(k,'robe')
 # Three source teal long panels: two front separate split coat tails and one rear central
 # full thickness, sewn at belt and follows thigh/cloth weights.
 m.mark('tabard')
 for sign,s in [(1,-1),(1,1),(-1,0)]:
  O=[];I=[];L=10
  for i,(y,xc,width,z) in enumerate([(1.19,s*.085,.058,.156),(1.04,s*.101,.066,.179),(.84,s*.132,.077,.205),(.63,s*.155,.074,.228),(.46,s*.175,.055,.238),(.315,s*.191,.013,.243)]):
   if sign==-1:xc=0;width=[.064,.074,.084,.093,.076,.012][i];y-=.025*i/5;z-=.036*(1-i/5)
   row=[];inn=[]
   for q in range(L):
    t=q/(L-1);x=xc+(2*t-1)*width;p=np.array([x,y+.012*(math.sin(q*2.17))*(i/5)**3,sign*(z+.010*math.sin(math.pi*t))]);n=(0,.06,sign);ba=sw(math.atan2(x,max(.001,z))if sign==1 else math.pi-math.atan2(x,max(.001,z)),i/5,p);mat='trim' if q in [0,L-1] else 'teal'
    # direct source region UV using whole robe front/rear and normalized full length.
    u=np.clip(.5+x/.63,.01,.99)if sign==1 else np.clip(.5-x/.63,.01,.99);v=np.clip((1.19-y)/.90,0,1);uv=m.a.uv('robe_'+str(0 if sign==1 else 2),u,v)
    row.append(m.vert(p,n,ba,mat,m.a.sample('trim',p)if mat=='trim' else uv));inn.append(m.vert(p-np.array([0,0,.013*sign]),(0,0,-sign),ba,'cloth'))
   O.append(row);I.append(inn)
  for k in range(len(O)-1):
   for q in range(L-1):m.quad(O[k][q],O[k][q+1],O[k+1][q+1],O[k+1][q]);m.quad(I[k][q+1],I[k][q],I[k+1][q],I[k+1][q+1])
   for q in [0,L-1]:m.quad(O[k][q],I[k][q],I[k+1][q],O[k+1][q])
  for k in [0,-1]:
   for q in range(L-1):m.quad(O[k][q],I[k][q],I[k][q+1],O[k][q+1])
 # Dark pointed side overpanels from waist, layered garment structure and source edge.
 for s in [-1,1]:
  for d in [-1,1]:
   ba=blend((B['pelvis'],.53),(B['thigh_l'if s>0 else 'thigh_r'],.47));m.panel([(s*.135,1.18,d*(.10 if d<0 else .13)),(s*.195,1.14,d*(.085 if d<0 else .12)),(s*.255,.91,d*.16),(s*.23,.78,d*.177),(s*.19,.83,d*.19),(s*.156,.99,d*.165)],ba,'cloth','trim',.010,(s*.30,0,d),.08)
def make():
 base,raw=read_glb(source('skeleton_pirate.glb'));sk,sb=read_glb(source('bones_approved.glb'));l,lb=read_glb(source('lich_source.glb'));d,db=read_glb(source('necromancer_glb_source.glb'));source('nechron_face.png');source('staff.png');source('human_m.glb')
 B={base['nodes'][i]['name']:k for k,i in enumerate(base['skins'][0]['joints'])};gp=global_pos(base);pos={base['nodes'][i]['name']:gp[i]for i in base['skins'][0]['joints']};atlas=Atlas(l,lb,d,db,sk,sb);m=Tagged(atlas)
 grip,axis,shift,stafftris,parts=donor_parts(m,l,lb,d,db,B,pos,sk,sb);torso(m,B,pos);sleeves_boots(m,B,pos);robe(m,B);lh=hands(m,base,raw,B,pos,atlas)
 p,n,uv,J,W,f,tags,deg=m.final_arrays();print('TRI',len(f),{k:int((tags==k).sum())for k in set(tags)},flush=True);assert len(f)<=16000
 j={k:copy.deepcopy(base[k])for k in ('asset','scene','scenes','nodes','skins')if k in base};j['nodes']=j['nodes'][:71];j['nodes'][70]['name']='nechron_mesh';j['nodes'][70]['mesh']=0;j['nodes'][0]['children']=[1,70];j.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(j,b'');ib=access(base,raw,base['skins'][0]['inverseBindMatrices']);w.j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'nechron_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(atlas.bytes()),'mimeType':'image/png','name':'nechron_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'nechron_single_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'roughnessFactor':.83,'metallicFactor':.05}}]
 TN={x['name']:i for i,x in enumerate(base['nodes'][:70])};DN={x['name']:i for i,x in enumerate(d['nodes'])};parents={c:i for i,x in enumerate(base['nodes'][:70])for c in x.get('children',[])if c<70};IB=ib.reshape(-1,4,4).transpose(0,2,1);ratio=base['nodes'][TN['pelvis']]['translation'][1]/d['nodes'][DN['pelvis']]['translation'][1]
 foot=np.unique(f[tags=='boots']);sole=foot[p[foot,1]<.035];handids=np.unique(f[tags=='hands']);rh=handids[p[handids,0]<0];robeids=np.unique(f[np.isin(tags,['robe','tabard','shoulder_cloth'])]);staffids=np.unique(f[tags=='staff']);grips=staffids[np.abs((p[staffids]-grip)@axis)<.17];a0=unit(np.cross(axis,(0,1,0)));b0=unit(np.cross(axis,a0));grip_probes=np.array([grip+axis*t+.022*(a0*math.cos(q)+b0*math.sin(q)) for t in np.linspace(-.105,.105,21) for q in np.linspace(0,TAU,12,endpoint=False)]);body=np.setdiff1d(np.arange(len(p)),np.r_[staffids,handids]);h=np.c_[p,np.ones(len(p))];reports={}
 def evaluate(data,t,probe=False):
  tr={}
  for nam,pa,tt,v,sl in data:tr[nam,pa]=(sl(np.clip(t,tt[0],tt[-1])).as_matrix()if sl else Rotation.from_quat(v[0]).as_matrix())if pa=='rotation'else np.array([np.interp(t,tt,v[:,q])for q in range(3)])
  g={}
  for k,x in enumerate(base['nodes'][:70]):
   M=np.eye(4);nam=x['name'];M[:3,:3]=tr.get((nam,'rotation'),np.eye(3));M[:3,3]=tr.get((nam,'translation'),x.get('translation',[0,0,0]));g[k]=g[parents[k]]@M if k in parents else M
  M=np.stack([g[i]for i in base['skins'][0]['joints']])@IB;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];return (pp,(np.c_[grip_probes,np.ones(len(grip_probes))]@M[B['hand_r']].T)[:,:3])if probe else pp
 for ac in d['animations']:
  name=ac['name'];data=[];root=None
  for c in ac['channels']:
   q=ac['samplers'][c['sampler']];tt=access(d,db,q['input']).ravel();v=access(d,db,q['output']);nam=d['nodes'][c['target']['node']]['name'];pa=c['target']['path']
   if nam=='ground_root':root=(tt,v);continue
   if nam not in TN:continue
   if pa=='translation':v=np.asarray(base['nodes'][TN[nam]]['translation'])+(v-np.asarray(d['nodes'][DN[nam]]['translation']))*ratio
   data.append([nam,pa,tt,v.astype(np.float32),Slerp(tt,Rotation.from_quat(v))if pa=='rotation'and len(tt)>1 else None])
  pel=next(x for x in data if x[0]=='pelvis'and x[1]=='translation');ts=pel[2]
  if root is not None:
   for z in range(3):pel[3][:,z]+=np.interp(ts,root[0],root[1][:,z])*ratio
  # Exact source rotation arrays, localized pelvis-Y only grounding by actual sole during basic pose.
  pre=np.array([evaluate(data,float(t))[sole,1].min()for t in ts]);delta=.004-pre if name in ['idle','walk','hit','attack'] else np.maximum(0,.004-pre)if name=='run'else np.zeros(len(ts));pel[3][:,1]+=delta.astype(np.float32)
  channels=[];samplers=[]
  for nam,pa,t,v,sl in data:
   samplers.append({'input':w.arr(t,'SCALAR',limits=True),'output':w.arr(v,'VEC4'if pa=='rotation'else 'VEC3'),'interpolation':'LINEAR'});channels.append({'sampler':len(samplers)-1,'target':{'node':TN[nam],'path':pa}})
  w.j['animations'].append({'name':name,'channels':channels,'samplers':samplers})
  T=max(float(t[-1])for _,_,t,_,_ in data);rows=[]
  for t in np.linspace(0,T,61):
   pp,gp=evaluate(data,t,True);rows.append({'time':float(t),'sole_floor_mm':float(pp[sole,1].min()*1000),'robe_floor_mm':float(pp[robeids,1].min()*1000),'staff_floor_mm':float(pp[staffids,1].min()*1000),'body_floor_mm':float(pp[body,1].min()*1000),'staff_body_nearest_mm':float(cKDTree(pp[body]).query(pp[staffids])[0].min()*1000),'grip_hand_nearest_mm':float(cKDTree(pp[rh]).query(gp)[0].min()*1000)})
  reports[name]={'source_clip':name,'duration':T,'source_rotation_channel_count':sum(pa=='rotation'for _,pa,_,_,_ in data),'pelvis_y_delta_minmax_mm':[float(delta.min()*1000),float(delta.max()*1000)],'rows':rows,'min_sole_floor_mm':min(x['sole_floor_mm']for x in rows),'min_robe_floor_mm':min(x['robe_floor_mm']for x in rows),'min_staff_floor_mm':min(x['staff_floor_mm']for x in rows),'max_grip_nearest_mm':max(x['grip_hand_nearest_mm']for x in rows)}
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'nechron.glb');rawb=(out/'nechron.glb').read_bytes();receipt={'sources':SRC,'git_blob':sha_git(rawb),'sha256':hashlib.sha256(rawb).hexdigest(),'triangles':len(f),'groups':{k:int((tags==k).sum())for k in set(tags)},'bones':69,'atlas':[2048,2048],'source_skull_nechron_triangles':2688,'head_source_note':'approved bones anatomical skull scaled to prior Nechron envelope; exact Nechron source yellow bone color, direct rear art, fitted black spiked bronze circlet and teal diamond','source_hand_triangles':lh,'staff_optional_candidate':'body reference unarmed; exact existing necromancer staff 30 components translated hand rest only; director role decision','staff_donor_triangles':stafftris,'staff_components':parts,'staff_rest_shift':shift.tolist(),'source_rig_skin_IB_exact':True,'degenerate_removed':deg,'uv_cross_chart_isolated':m.uv_isolated_triangles,'source_masks':atlas.stats,'motion_origin':'main approved Necromancer staff pose donor, exact local rotations, pelvis relative rest and Y grounding, source taunt attack not actual summon','motion':reports,'measurement_limit':'Nearest vertex/probe proxy not signed collision; right grip uses 12×21 approximate shaft surface probes because exact donor shaft lacks intermediate grip vertices; body and robe contacts separate.'}
 (out/'nechron_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items()if k!='motion'},indent=2),flush=True);print({k:{kk:vv for kk,vv in v.items()if kk!='rows'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
