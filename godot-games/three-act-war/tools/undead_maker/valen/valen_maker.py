"""Independent Valen body/gear review. Exact 75-joint reference unchanged. No new head or sword."""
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

SRC={'body.png':'cb406a5eeaa3f398571989163e43be82b7a612a2','head.png':'24aa4a23c364dcdefc47ef42f61affa649e77c5b','tower_shield.png':'9b74862cb5be19d774e377d928173887584186a7','sword.glb':'22fe89b4076d48dcc45f714741d22c5c2921fbf4','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
TAU=math.tau
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(60,57,51));self.charts={}
  body=Image.open(io.BytesIO(src('body.png'))).convert('RGB');shield=Image.open(io.BytesIO(src('tower_shield.png'))).convert('RGB')
  # semantic body charts from exact source: front / side / rear chest with margin inside cloth/armor
  self.add('body0',body,(44,120,561,971),(0,0,555,1000),[(269,124),(338,127),(356,147),(429,144),(473,232),(485,310),(527,328),(543,425),(550,475),(552,530),(526,542),(505,500),(499,452),(469,407),(444,372),(402,315),(384,348),(390,389),(427,494),(433,551),(438,633),(414,659),(417,747),(427,834),(422,900),(444,954),(443,970),(373,970),(364,924),(344,899),(339,767),(342,685),(308,643),(273,684),(267,761),(250,896),(240,931),(239,969),(170,969),(178,917),(191,888),(182,770),(183,668),(169,634),(177,552),(191,491),(220,392),(224,349),(208,317),(170,371),(152,406),(111,446),(106,490),(92,531),(69,542),(48,516),(55,449),(78,405),(88,329),(131,300),(137,232),(179,151),(253,141)])
  self.add('body1',body,(651,119,849,972),(563,0,300,1000),[(707,126),(769,124),(802,149),(823,188),(834,239),(833,307),(818,346),(819,401),(835,452),(841,505),(842,650),(821,653),(797,685),(783,748),(772,829),(762,898),(836,938),(836,965),(684,966),(680,940),(692,891),(678,839),(675,752),(690,701),(706,653),(654,646),(671,557),(679,481),(696,432),(696,365),(687,310),(668,266),(659,218),(682,155)])
  self.add('body2',body,(975,120,1489,971),(871,0,555,1000),[(1196,124),(1264,121),(1284,143),(1361,146),(1411,228),(1417,300),(1460,330),(1477,429),(1485,482),(1484,531),(1460,543),(1440,510),(1434,453),(1408,400),(1374,370),(1332,314),(1316,348),(1329,390),(1360,500),(1370,638),(1347,662),(1340,756),(1360,891),(1371,941),(1373,965),(1302,969),(1290,923),(1281,886),(1280,765),(1268,675),(1234,652),(1201,677),(1191,766),(1185,888),(1175,922),(1168,969),(1097,968),(1099,944),(1111,889),(1104,763),(1107,665),(1101,635),(1109,553),(1132,468),(1148,387),(1157,349),(1140,312),(1106,372),(1075,400),(1037,453),(1035,499),(1015,533),(991,542),(979,513),(981,450),(1004,398),(1019,329),(1064,295),(1074,231),(1118,149),(1188,144)])
  outline=[(331,23),(405,32),(479,59),(536,108),(542,263),(527,320),(511,568),(491,754),(475,880),(426,929),(331,993),(237,934),(181,885),(164,764),(148,576),(136,326),(120,263),(125,110),(183,63),(257,33)]
  self.add('shield0',shield,(119,21,544,996),(1435,0,609,1000),outline)
  self.add('shield2',shield,(988,21,1417,996),(1435,1010,609,1034),[(1202+(x-331),y) for x,y in outline])
  j,b=read_glb(src('sword.glb'));q=j['bufferViews'][j['images'][0]['bufferView']];im=Image.open(io.BytesIO(b[q.get('byteOffset',0):q.get('byteOffset',0)+q['byteLength']])).convert('RGB')
  self.add('base_exact',im,(0,0,im.width,im.height),(0,1010,750,760))
  sw=[('gold',body,(284,179,297,187)),('metal',body,(296,254,314,288)),('metal2',body,(211,814,225,846)),('navy',body,(286,468,310,501)),('cloth',body,(150,300,174,323)),('leather',body,(237,372,265,388)),('skin',body,(291,90,310,113)),('dark',shield,(1190,774,1216,806)),('wood',shield,(1160,347,1190,372)),('mantle',body,(205,154,230,166))]
  for i,(k,im,box)in enumerate(sw):self.add(k,im,box,(762+(i%4)*162,1010+(i//4)*172,154,164))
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
 y=np.interp(p[1],[0,.15,.61,.72,.87,1.05,1.17,1.28,1.43,1.60,1.73,1.85,2.20],[970,905,700,650,591,530,470,415,356,295,220,152,30])
 x=305+435*p[0] if v==0 else 745+420*p[2] if v==1 else 1234-435*p[0]
 return a.pixel('body'+str(v),x,y)
def rings(m,rings,b,mat,seg=24):
 rows=[]
 for y,rx,rz,z in rings:
  row=[]
  for i in range(seg):
   t=TAU*i/seg;p=(rx*math.sin(t),y,z+rz*math.cos(t));n=(math.sin(t),.05,math.cos(t));row.append(m.vert(p,n,b,mat))
  rows.append(row)
 for k in range(len(rows)-1):
  for i in range(seg):ii=(i+1)%seg;m.quad(rows[k][i],rows[k][ii],rows[k+1][ii],rows[k+1][i])
 for k in [0,-1]:
  c=m.vert(np.mean([m.p[x]for x in rows[k]],0),(0,-1 if k==0 else 1,0),b,mat)
  for i in range(seg):m.tri(c,rows[k][i],rows[k][(i+1)%seg])
def waist(m,B):
 P=B['pelvis']
 # Belt fully wraps torso; reference silver side plates are separate layered solid
 # pieces, anchored to pelvis and thigh, rear blue cloth remains attached.
 m.mark('belt');rings(m,[(1.246,.213,.185,.018),(1.275,.214,.187,.018),(1.326,.205,.180,.018)],P,'leather')
 m.mark('buckle');m.panel([(-.048,1.322,.209),(.048,1.322,.209),(.048,1.250,.210),(-.048,1.250,.210)],P,'leather','gold',.014,(0,0,1),.12)
 for s,sgn in [('l',1),('r',-1)]:
  for k in range(3):
   m.mark('hip_armor');wt=blend((P,.72-k*.12),(B['thigh_'+s],.28+k*.12));y=1.23-k*.117;rx=.218+k*.023;rz=.185+k*.011;rows=[];inner=[]
   # continuous side sector from near front to near back; not 2 disconnected panels
   for q in range(2):
    rr=[];ii=[]
    for i,t in enumerate(np.linspace(.30,math.pi-.26,10)):
     nx=sgn*math.sin(t);nz=math.cos(t);pp=np.array([rx*nx*(1+q*.09),y-q*.122+.023*abs(nz),.018+rz*nz]);nn=unit((nx,.13,nz));vv=view(nn);uv=m.a.sample('metal',pp);rr.append(m.vert(pp,nn,wt,'metal',uv));ii.append(m.vert(pp-nn*.014,-nn,wt,'metal2'))
    rows.append(rr);inner.append(ii)
   for i in range(9):m.quad(rows[0][i],rows[0][i+1],rows[1][i+1],rows[1][i]);m.quad(inner[0][i+1],inner[0][i],inner[1][i],inner[1][i+1])
   for i in [0,9]:m.quad(rows[0][i],inner[0][i],inner[1][i],rows[1][i])
   for q in [0,1]:
    for i in range(9):m.quad(rows[q][i],inner[q][i],inner[q][i+1],rows[q][i+1])
   m.mark('hip_trim')
   for q in [0]:m.tube([m.p[x]for x in rows[q][::2]],[.006]*5,wt,'gold',4)
 # Central front/rear cloth thick, each follows its exact original chain, sewn
 # underneath belt at top and no separate floating rear projection.
 for d,s in [(1,'f'),(-1,'b')]:
  m.mark('blue_tabard');ys=[1.263,1.12,.98,.85,.72];xs=[.088,.10,.113,.108,.003];zs=[.205,.212,.218,.201,.185] if d==1 else [.178,.177,.170,.166,.159];ws=[blend((P,.93),(B[f'tab_{s}_1'],.07)),blend((P,.38),(B[f'tab_{s}_1'],.62)),B[f'tab_{s}_2'],B[f'tab_{s}_3'],B[f'tab_{s}_3']]
  rows=[];inn=[]
  for k,(y,x,z,w)in enumerate(zip(ys,xs,zs,ws)):
   row=[];ir=[]
   for i in range(7):
    xx=x*(i/3-1);zz=d*z+.018+d*.012*math.sin(math.pi*i/6);p=(xx,y,zz);n=(0,0,d);v=0 if d==1 else 2;ux=(305 if d==1 else 1234)+(xx if d==1 else -xx)*415;uy=np.interp(y,[.72,1.263],[650,400]);row.append(m.vert(p,n,w,'navy',m.a.pixel('body'+str(v),ux,uy)));ir.append(m.vert((xx,y,zz-d*.011),(0,0,-d),w,'navy'))
   rows.append(row);inn.append(ir)
  for k in range(4):
   for i in range(6):m.quad(rows[k][i],rows[k][i+1],rows[k+1][i+1],rows[k+1][i]);m.quad(inn[k][i+1],inn[k][i],inn[k+1][i],inn[k+1][i+1])
   for i in [0,6]:m.quad(rows[k][i],inn[k][i],inn[k+1][i],rows[k+1][i])
  for k in [0,-1]:
   for i in range(6):m.quad(rows[k][i],inn[k][i],inn[k][i+1],rows[k][i+1])
  m.mark('tabard_trim')
  for i in [0,6]:m.tube([m.p[r[i]]for r in rows],[.007]*len(rows),ws,'gold',5)
def motion_tracks(j,b,name):
 A=next(a for a in j['animations']if a['name']==name);D={}
 for c in A['channels']:
  s=A['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();x=access(j,b,s['output']);k=c['target']['path'];D[j['nodes'][c['target']['node']]['name'],k]=(t,x,Slerp(t,Rot.from_quat(x))if k=='rotation'and len(t)>1 else None)
 return D,max(float(a[0][-1])for a in D.values())
def at(d,key,t,x):
 if key not in d:return np.asarray(x,float)
 ts,v,s=d[key];t=np.clip(t,ts[0],ts[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,ts,v[:,k])for k in range(v.shape[1])])
def mantle(m,B,pos):
 # Blue shoulder drape, gold circular clasps from exact front source. Closed sewn panels
 # anchored to clavicles and upper chest. No invented full back cape.
 S=B['spine_03']
 for side,sg in [('l',1),('r',-1)]:
  C=B['clavicle_'+side];U=B['upperarm_'+side];wt=blend((C,.65),(S,.35))
  m.mark('cobalt_mantle')
  ps=[(sg*.063,1.835,.012),(sg*.15,1.85,.024),(sg*.28,1.80,.03),(sg*.28,1.71,.15),(sg*.146,1.67,.19),(sg*.10,1.785,.18)]
  m.sculpt_plate(ps,wt,'mantle','navy',.018,(sg*.12,.35,1),.018,.035)
  ps2=[(sg*.065,1.835,-.015),(sg*.15,1.85,-.026),(sg*.28,1.80,-.035),(sg*.28,1.71,-.14),(sg*.14,1.66,-.155),(sg*.10,1.78,-.13)]
  m.sculpt_plate(ps2,wt,'mantle','navy',.017,(sg*.12,.35,-1),.018,.035)
  m.mark('mantle_clasps');m.ellipsoid((sg*.154,1.755,.196),(.043,.043,.018),wt,'gold',14,7)
  # Raised ornamental hip tasset / shoulder layer distinct from reused sword base.
  m.mark('shoulder_armor');c=pos['upperarm_'+side]
  for k in range(2):
   y=1.73-k*.08
   ps=[(sg*.16,y+.063,.12),(sg*.25,y+.072,.13),(sg*.36,y+.002,.104),(sg*.37,y-.057,.095),(sg*.23,y-.035,.170),(sg*.16,y-.021,.145)]
   m.sculpt_plate(ps,blend((C,.35),(U,.65)),'metal','gold',.018,(sg*.20,.25,1),.022,.08)
def shield(m,B,pos,j,b,h,hb,P,F,lf):
 H=B['hand_l'];hand=P[np.unique(F[lf==45])];origin=np.median(hand,axis=0);origin[1]+=.012
 d,_=motion_tracks(h,hb,'idle_shield');nm={n['name']:i for i,n in enumerate(j['nodes'])};pa={c:i for i,n in enumerate(j['nodes'])for c in n.get('children',[])};G={}
 def fk(i):
  if i not in G:
   no=j['nodes'][i];M=np.eye(4);M[:3,:3]=Rot.from_quat(at(d,(no['name'],'rotation'),.38,no.get('rotation',[0,0,0,1]))).as_matrix()*np.array(no.get('scale',[1,1,1]));M[:3,3]=no.get('translation',[0,0,0]);G[i]=(fk(pa[i])if i in pa else np.eye(4))@M
  return G[i]
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);M=fk(nm['hand_l'])@ib[H];A=M[:3,:3]
 n=unit(np.linalg.inv(A)@np.array([.22,0,1.]));u0=np.linalg.inv(A)@np.array([0,1,0]);up=unit(u0-n*(n@u0));right=unit(np.cross(up,n));basis=np.stack([right,up,n],axis=1)@Rot.from_euler('xy',[20,-10],degrees=True).as_matrix();right,up,n=basis.T
 # Long shield: top handle from rear source. Preserve exact source visual proportions,
 # not a real-world design. Contact/overlap proof is separate.
 center=origin+n*.13-up*.18
 outline=np.array([(331,23),(405,32),(479,59),(536,108),(542,263),(527,320),(511,568),(491,754),(475,880),(426,929),(331,993),(237,934),(181,885),(164,764),(148,576),(136,326),(120,263),(125,110),(183,63),(257,33)],float)
 xy=np.c_[(outline[:,0]-331)/211*.30,(508-outline[:,1])/485*.69]
 def posp(x,y,z):return center+right*x+up*y+n*z
 m.mark('shield_plate');N=len(xy);front=[];rear=[]
 for k,(x,y) in enumerate(xy):
  front.append(m.vert(posp(x,y,.025),n,H,'gold',m.a.pixel('shield0',*outline[k])))
  rear.append(m.vert(posp(x,y,-.035),-n,H,'dark',m.a.pixel('shield2',1202-(outline[k,0]-331),outline[k,1])))
 fc=m.vert(posp(0,0,.075),n,H,'navy',m.a.pixel('shield0',331,508));bc=m.vert(posp(0,0,-.055),-n,H,'dark',m.a.pixel('shield2',1202,508))
 for k in range(N):
  i=(k+1)%N;m.tri(fc,front[k],front[i]);m.tri(bc,rear[i],rear[k]);m.quad(*[m.vert(m.p[q],m.n[q],H,'gold')for q in [front[k],rear[k],rear[i],front[i]]])
 m.mark('shield_border');pts=[posp(x,y,.025)for x,y in xy];m.tube(pts+[pts[0]],[.012]*(N+1),H,'gold',6)
 # Horizontal rear handle and below it broad closed strap, exact depicted configuration.
 m.mark('shield_grip');m.tube([origin-right*.12,origin-right*.055,origin+right*.055,origin+right*.12],[.021,.022,.022,.021],H,'wood',12)
 for sg in [-1,1]:m.tube([origin+right*sg*.12,origin+right*sg*.12+n*.10],[.020,.020],H,'metal2',8)
 m.mark('shield_strap')
 c=origin-up*.32;points=[c+right*(-.13)+n*.08,c+right*(-.10)-n*.025,c-n*.06,c+right*.10-n*.025,c+right*.13+n*.08]
 # ribbon, closed representation of source strap with gold buckle detail. One rigid attachment;
 # separate forearm fit remains a HOLD.
 for q in range(len(points)-1):
  p0,p1=points[q:q+2];m.sculpt_plate([p0+up*.052,p1+up*.052,p1-up*.052,p0-up*.052],H,'wood','leather',.012,-n,.005,.01)
 m.mark('shield_strap_buckle');m.ellipsoid(c-n*.074,(.035,.020,.016),H,'gold',10,6)
 return origin,n,center
def main():
 j,b=read_glb(src('sword.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U0=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']}
 h,hb=read_glb(src('human_m.glb'));assert len(B)==75
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas());cache={}
 # Keep original source head anatomy and original head UVs completely. Director owns swap.
 headgroups={13,15,19,20,21,23,25,26,28,29,31,33,34,35,36,37,40};keep=set(lf)-{0,7,10,11,17,24,38,42}
 old=P[np.unique(F[lf==0])];center=old.mean(0);_,_,v=np.linalg.svd(old-center,full_matrices=False);D=v[0]*np.sign(v[0,2]);X=v[1];H=pos['hand_r'];projection=(old-H)@D;lo,hi=projection.min(),projection.max()
 def sword_uv(p,n):
  z=(p-H)@D;u=(p-center)@X;yy=np.interp(z,[lo,-.070,.09,.25,hi],[899,805,632,553,49]);width=np.interp(yy,[49,180,550,595,633,800,900],[2,60,65,128,41,34,2]);return m.a.pixel('sword0',548+np.clip(u/.115,-1,1)*width,yy)
 for i,tri in enumerate(F):
  k=int(lf[i])
  if k not in keep:continue
  vv=view(N[tri].mean(0));ids=[];tag='sword' if k==0 else 'placeholder_head' if k in headgroups else 'hands' if k in (1,45) else 'boots' if k in (3,4,43,44) else 'body';m.mark(tag)
  for ii in tri:
   key=(int(ii),k,vv)
   if key not in cache:
    p=P[ii].copy();n=N[ii]
    if tag=='placeholder_head':uv=m.a.uv('base_exact',*U0[ii]);mat='skin'
    elif tag=='sword':
     uv=sword_uv(p,n);mat='metal';z=(p-H)@D
     # Short source blade silhouette only, preserve original right-hand grip.
     if z>.25:p-=D*(z-.25)*.20
    elif tag=='hands':uv=m.a.sample('metal2',p);mat='metal2'
    elif tag=='boots':uv=m.a.sample('metal2',p);mat='metal2'
    elif k in (2,41):
     # Bounded broad source shoulder silhouette, exact original weights.
     p[0]+=np.sign(p[0])*.092*np.clip((p[1]-1.57)/.12,0,1)*np.clip((abs(p[0])-.14)/.10,0,1)
     # Source arm sleeve/armor semantic boundary, never sample skin/background in navy cloth.
     mat='metal2' if p[1]>1.61 or p[1]<1.48 else 'cloth';uv=body_uv(m.a,vv,p) if mat=='metal2' else m.a.sample('cloth',p)
    elif k==8:mat='cloth';uv=m.a.sample('cloth',p)
    else:mat='metal';uv=body_uv(m.a,vv,p)
    cache[key]=m.vert(p,n,(J[ii],W[ii]),mat,uv)
   ids.append(cache[key])
  m.tri(*ids)
 waist(m,B);mantle(m,B,pos);grip_l,shield_n,shield_c=shield(m,B,pos,j,b,h,hb,P,F,lf)
 p,n,uv,J,W,f,tags=m.final();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True);assert len(f)<=16000,len(f)
 # Single original 75 rig, immutable names/nodes/rest/IBMs; only mesh and new basic clips.
 z={k:copy.deepcopy(j[k])for k in ['asset','scene','scenes','nodes','skins']};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'valen_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'valen_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'valen_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.72}}]
 hn={q['name']:i for i,q in enumerate(h['nodes'])};nm={q['name']:i for i,q in enumerate(j['nodes'])};jn=j['skins'][0]['joints'];source_map={'idle':'idle_shield','walk':'walk_shield','run':'run_shield','attack':'shield_1','block':'block_shield','hit':'hit','death':'die_back'};parent={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 tags=np.asarray(tags);shield_idx=np.unique(f[np.char.startswith(tags.astype(str),'shield')]);sword_idx=np.unique(f[tags=='sword']);body_idx=np.setdiff1d(np.arange(len(p)),np.r_[shield_idx,sword_idx]);footidx=np.flatnonzero(np.isin(J[:,0],[B['foot_l'],B['foot_r'],B['ball_l'],B['ball_r']]));gripidx=np.unique(f[tags=='shield_grip']);handl=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_l')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));handl=np.setdiff1d(handl,shield_idx);handr=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_r')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));handr=np.setdiff1d(handr,sword_idx);sword_grip=sword_idx;H0=np.c_[p,np.ones(len(p))];plateidx=np.unique(f[np.isin(tags,['shield_plate','shield_border','shield_boss'])]);clear_idx=np.setdiff1d(body_idx,np.r_[handl,handr])
 def deform(qs,trans):
  G={}
  def f0(i):
   if i not in G:
    no=j['nodes'][i];m=np.eye(4);m[:3,:3]=Rot.from_quat(qs.get(i,no.get('rotation',[0,0,0,1]))).as_matrix()*np.array(no.get('scale',[1,1,1]));m[:3,3]=trans.get(i,no.get('translation',[0,0,0]));G[i]=(f0(parent[i])if i in parent else np.eye(4))@m
   return G[i]
  M=np.stack([f0(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],H0)[:,:3],M
 results={}
 for name,sn in source_map.items():
  d,dur=motion_tracks(h,hb,sn);base,bd=motion_tracks(j,b,name);T=np.linspace(0,dur,int(round(dur*30))+1,dtype=np.float32);rot={i:[]for i in jn};pt=[];rows=[]
  for tt in T:
   qs={};trans={}
   for i in jn:
    n0=j['nodes'][i]['name'];default=j['nodes'][i].get('rotation',[0,0,0,1])
    # Exact source rotations where source 69 has that track. Current 75 rig
    # finger/garment channels retain original same-role fallback by clip phase.
    if (n0,'rotation')in d:qq=at(d,(n0,'rotation'),tt,default)
    else:qq=at(base,(n0,'rotation'),float(tt)/dur*bd,default)
    qs[i]=qq
   pe=nm['pelvis'];p0=np.array(j['nodes'][pe]['translation']);hp=np.array(h['nodes'][hn['pelvis']]['translation']);p1=p0+(at(d,('pelvis','translation'),tt,hp)-hp)*1.18
   trans[pe]=p1;pp,_=deform(qs,trans);dy=.004-pp[body_idx,1].min();p1[1]+=dy/float(j['nodes'][0].get('scale',[1,1,1])[1]);trans[pe]=p1;pp,M=deform(qs,trans)
   for i in jn:rot[i].append(qs[i])
   pt.append(p1);mat=M[B['hand_l']];outward=unit(mat[:3,:3]@shield_n);c=(mat@np.r_[shield_c,1])[:3];g0=(mat@np.r_[grip_l,1])[:3]
   # Exact nearest-vertex proxies and shield front-plane signed side of nearby body
   # vertices; no claim that nearest distance alone proves no intersection.
   near=cKDTree(pp[clear_idx]).query(pp[plateidx])[0];delta=pp[clear_idx]-c;plane=delta@outward;rad=np.linalg.norm(delta-plane[:,None]*outward,axis=1);in_disc=(rad<.28)&(np.abs(plane)<.028)
   rows.append({'t':float(tt),'body_min_mm':float(pp[body_idx,1].min()*1000),'feet_min_mm':float(pp[footidx,1].min()*1000),'shield_min_mm':float(pp[shield_idx,1].min()*1000),'sword_min_mm':None,'shield_grip_nearest_mm':float(cKDTree(pp[handl]).query(pp[gripidx])[0].min()*1000),'sword_grip_nearest_mm':None,'shield_body_nearest_mm':float(near.min()*1000),'shield_plane_near_body_vertices':int(in_disc.sum()),'shield_outward_world':outward.tolist()})
  A={'name':name,'channels':[],'samplers':[]};ti=w.arr(T,'SCALAR',limits=True)
  def ch(i,k,x,typ):
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':i,'path':k}});A['samplers'].append({'input':ti,'output':w.arr(x,typ),'interpolation':'LINEAR'})
  for i in jn:ch(i,'rotation',np.asarray(rot[i],np.float32),'VEC4')
  ch(nm['pelvis'],'translation',np.asarray(pt,np.float32),'VEC3');w.j['animations'].append(A)
  results[name]={'source':sn,'duration':dur,'samples':rows,'min_foot_mm':min(x['feet_min_mm']for x in rows),'min_shield_mm':min(x['shield_min_mm']for x in rows),'min_sword_mm':None,'max_shield_grip_mm':max(x['shield_grip_nearest_mm']for x in rows),'max_sword_grip_mm':None,'min_shield_body_nearest_mm':min(x['shield_body_nearest_mm']for x in rows),'max_plane_proxy_vertices':max(x['shield_plane_near_body_vertices']for x in rows)}
  print(name,{k:v for k,v in results[name].items()if k!='samples'},flush=True)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'valen.glb');(out/'valen_source_atlas.png').write_bytes(m.a.bytes());zz,bb=read_glb((out/'valen.glb').read_bytes());assert zz['nodes']==j['nodes'] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'correction':'V1 Valen source-specific dark ribbed cuirass, cobalt mantle, three layered hip plates, tall tower shield with horizontal grip and strap; original head placeholder. No sword art approved.','source_git':SRC,'candidate_sha256':hashlib.sha256((out/'valen.glb').read_bytes()).hexdigest(),'candidate_git':sha_git((out/'valen.glb').read_bytes()),'triangles':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'original_75_nodes_and_inverse_bind_exact':True,'head_placeholder_original_geometry':True,'atlas':2048,'motion':results,'limitations':'Actual source shield-family 69 rotations transferred to unchanged 75 rig; finger/cloth tracks current same-clip fallback, body-only vertical placement. Existing source head geometry retained as placeholder, exact prior UV downsampled into single atlas; Director owns final face/hair and advanced motions. Clearance metrics nearest/plane proxy, not signed collision.'}
 (out/'valen_receipt.json').write_text(json.dumps(receipt,indent=2));np.savez(out/'valen_regions.npz',p=p,f=f,tags=tags,shield_idx=shield_idx,sword_idx=sword_idx,body_idx=body_idx,plateidx=plateidx,gripidx=gripidx,handl=handl,handr=handr,grip_l=grip_l,shield_n=shield_n,shield_c=shield_c)
if __name__=='__main__':main()

