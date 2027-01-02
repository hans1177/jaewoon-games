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

SRC={'shield_body.png':'8105d63f528f06727b618bf2714f2cb126232897','shieldman_body_side_clear_v2.png':'b2f6325f715a2e282b69eee89df367c5b7ba2560','shield_prop.png':'bad29bf6e40876836678a6178282ed5821d8508b','shield_shield.png':'3a9e83aeabbbecabdc5852e0e87efc57ccee20aa','shield.webp':'d60a64e5a5f2cf9f599477a5c42a4aff1533aeee','sword.glb':'22fe89b4076d48dcc45f714741d22c5c2921fbf4','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
TAU=math.tau
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(78,62,45));self.charts={}
  body=Image.open(io.BytesIO(src('shield_body.png'))).convert('RGB');side=Image.open(io.BytesIO(src('shieldman_body_side_clear_v2.png'))).convert('RGB');shield=Image.open(io.BytesIO(src('shield_shield.png'))).convert('RGB');sword=Image.open(io.BytesIO(src('shield_prop.png'))).convert('RGB')
  front=[(291,30),(323,37),(346,71),(353,111),(346,143),(337,180),(397,180),(451,213),(480,260),(469,290),(493,328),(480,350),(498,379),(529,403),(551,491),(555,551),(540,608),(518,617),(489,581),(482,541),(486,495),(466,460),(426,406),(403,430),(405,484),(436,561),(426,640),(445,730),(436,810),(443,888),(464,934),(463,950),(357,950),(349,907),(333,880),(327,790),(328,705),(315,660),(297,681),(278,661),(264,705),(263,790),(251,880),(238,906),(234,950),(126,950),(131,920),(148,881),(153,795),(148,729),(161,640),(157,562),(188,481),(193,430),(169,407),(136,459),(107,497),(106,541),(94,581),(77,616),(54,609),(35,553),(39,490),(61,415),(98,378),(105,350),(95,328),(119,289),(112,263),(141,215),(189,180),(242,177),(237,147),(234,108),(241,76),(268,45)]
  rear=[(x+942,y)for x,y in front]
  sidepoly=[(737,30),(776,38),(807,53),(807,87),(808,119),(796,139),(807,163),(807,182),(831,209),(845,260),(853,302),(839,352),(841,401),(845,461),(843,565),(844,668),(816,674),(794,712),(778,778),(783,866),(851,925),(859,949),(670,951),(671,923),(683,880),(665,810),(664,753),(672,683),(640,668),(642,629),(649,571),(654,511),(660,461),(675,401),(671,356),(647,302),(648,255),(658,217),(679,178),(674,139),(667,103),(676,76),(706,43)]
  self.add('body0',body,(30,25,558,953),(0,0,550,1024),front)
  self.add('body1',side,(636,25,862,953),(558,0,300,1024),sidepoly)
  self.add('body2',body,(974,25,1500,955),(866,0,550,1024),rear)
  sh=[(372,101),(615,207),(614,410),(602,500),(566,602),(498,717),(373,859),(249,732),(185,625),(136,500),(117,408),(116,209)]
  self.add('shield0',shield,(110,98,621,864),(1424,0,620,760),sh)
  self.add('shield2',shield,(912,98,1410,864),(1424,768,620,760),[(1163,104),(1404,208),(1404,410),(1390,505),(1355,610),(1284,727),(1161,859),(1041,732),(978,630),(936,504),(917,409),(917,208)])
  self.add('sword0',sword,(416,47,683,900),(0,1032,310,1000),[(545,48),(581,109),(610,179),(598,476),(617,552),(667,556),(681,585),(671,628),(591,634),(588,807),(605,845),(588,888),(554,898),(520,891),(501,847),(516,805),(514,633),(429,627),(418,589),(431,557),(480,551),(494,476),(482,180),(513,106)])
  self.add('sword1',sword,(953,46,1030,901),(318,1032,110,1000),[(993,47),(1007,177),(1010,554),(1028,583),(1024,631),(1016,807),(1028,843),(1011,891),(992,900),(973,891),(957,843),(966,807),(962,634),(956,584),(975,553),(976,176)])
  j,b=read_glb(src('sword.glb'));q=j['bufferViews'][j['images'][0]['bufferView']];im=Image.open(io.BytesIO(b[q.get('byteOffset',0):q.get('byteOffset',0)+q['byteLength']])).convert('RGB')
  self.add('base_exact',im,(0,0,im.width,im.height),(436,1032,980,680))
  sw=[('gold',shield,(348,139,366,158)),('metal',body,(273,382,306,397)),('metal2',body,(188,777,217,816)),('navy',body,(278,525,319,576)),('cloth',body,(180,595,215,626)),('leather',body,(152,914,198,937)),('skin',body,(59,528,78,552)),('dark',shield,(1040,505,1074,566)),('wood',shield,(1027,540,1069,590))]
  for i,(k,im,box)in enumerate(sw):self.add(k,im,box,(436+(i%6)*160,1720+(i//6)*158,154,154))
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
 y=np.interp(p[1],[0,.15,.61,.72,.87,1.05,1.17,1.28,1.43,1.60,1.73,1.85,2.20],[949,884,730,690,640,560,488,425,392,310,245,181,30])
 x=298+435*p[0] if v==0 else 740+420*p[2] if v==1 else 1245-435*p[0]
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
  for k in range(2):
   m.mark('hip_armor');wt=blend((P,.72-k*.12),(B['thigh_'+s],.28+k*.12));y=1.23-k*.142;rx=.218+k*.022;rz=.185+k*.012;rows=[];inner=[]
   # continuous side sector from near front to near back; not 2 disconnected panels
   for q in range(2):
    rr=[];ii=[]
    for i,t in enumerate(np.linspace(.30,math.pi-.26,10)):
     nx=sgn*math.sin(t);nz=math.cos(t);pp=np.array([rx*nx*(1+q*.09),y-q*.122+.023*abs(nz),.018+rz*nz]);nn=unit((nx,.13,nz));vv=view(nn);uv=m.a.sample('metal2',pp);rr.append(m.vert(pp,nn,wt,'metal',uv));ii.append(m.vert(pp-nn*.014,-nn,wt,'metal2'))
    rows.append(rr);inner.append(ii)
   for i in range(9):m.quad(rows[0][i],rows[0][i+1],rows[1][i+1],rows[1][i]);m.quad(inner[0][i+1],inner[0][i],inner[1][i],inner[1][i+1])
   for i in [0,9]:m.quad(rows[0][i],inner[0][i],inner[1][i],rows[1][i])
   for q in [0,1]:
    for i in range(9):m.quad(rows[q][i],inner[q][i],inner[q][i+1],rows[q][i+1])
   m.mark('hip_trim')
   for q in [0,1]:m.tube([m.p[x]for x in rows[q]],[.007]*10,wt,'gold',5)
   for i in [0,9]:m.tube([m.p[rows[q][i]]for q in [0,1]],[.007]*2,wt,'gold',5)
 # Central front/rear cloth thick, each follows its exact original chain, sewn
 # underneath belt at top and no separate floating rear projection.
 for d,s in [(1,'f'),(-1,'b')]:
  m.mark('blue_tabard');ys=[1.263,1.12,.98,.85,.72];xs=[.088,.10,.113,.108,.003];zs=[.205,.212,.218,.201,.185] if d==1 else [.178,.177,.170,.166,.159];ws=[blend((P,.93),(B[f'tab_{s}_1'],.07)),blend((P,.38),(B[f'tab_{s}_1'],.62)),B[f'tab_{s}_2'],B[f'tab_{s}_3'],B[f'tab_{s}_3']]
  rows=[];inn=[]
  for k,(y,x,z,w)in enumerate(zip(ys,xs,zs,ws)):
   row=[];ir=[]
   for i in range(7):
    xx=x*(i/3-1);zz=d*z+.018+d*.012*math.sin(math.pi*i/6);p=(xx,y,zz);n=(0,0,d);v=0 if d==1 else 2;ux=(298 if d==1 else 1245)+(xx if d==1 else -xx)*415;uy=np.interp(y,[.72,1.263],[682,447]);row.append(m.vert(p,n,w,'navy',m.a.pixel('body'+str(v),ux,uy)));ir.append(m.vert((xx,y,zz-d*.011),(0,0,-d),w,'navy'))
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
def shield(m,B,pos,j,b,h,hb,P,F,lf):
 H=B['hand_l'];hand=P[np.unique(F[lf==45])];origin=np.median(hand,axis=0);origin[1]+=.012
 # Compute actual heavy source idle-shield left hand transform on unchanged 75 rig.
 # Place front face outward in source guard, then keep rigid left-hand attachment.
 d,_=motion_tracks(h,hb,'idle_shield');nm={n['name']:i for i,n in enumerate(j['nodes'])};pa={c:i for i,n in enumerate(j['nodes'])for c in n.get('children',[])};G={}
 def fk(i):
  if i not in G:
   n=j['nodes'][i];M=np.eye(4);M[:3,:3]=Rot.from_quat(at(d,(n['name'],'rotation'),.38,n.get('rotation',[0,0,0,1]))).as_matrix()*np.array(n.get('scale',[1,1,1]));M[:3,3]=n.get('translation',[0,0,0]);G[i]=(fk(pa[i])if i in pa else np.eye(4))@M
  return G[i]
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);M=fk(nm['hand_l'])@ib[H];A=M[:3,:3]
 n=unit(np.linalg.inv(A)@np.array([.22,0,1.]));u0=np.linalg.inv(A)@np.array([0,1,0]);up=unit(u0-n*(n@u0));right=unit(np.cross(up,n));basis=np.stack([right,up,n],axis=1)@Rot.from_euler('xy',[20,-10],degrees=True).as_matrix();right,up,n=basis.T;center=origin+n*.096
 # Actual source front/rear silhouette matching pointed base. Convex closed volume
 # with same source art projected across each face and no duplicate panel faces.
 outline=np.array([(372,101),(615,207),(614,410),(602,500),(566,602),(498,717),(373,859),(249,732),(185,625),(136,500),(117,408),(116,209)],float)
 # Shield width .65 in bind (world ~.54), height .95 (world ~.80).
 xy=np.c_[(outline[:,0]-372)/250*.325,(480-outline[:,1])/380*.475]
 def posp(x,y,z):return center+right*x+up*y+n*z
 m.mark('shield_plate');N=len(xy);front=[];rear=[];rim=[]
 for k,(x,y)in enumerate(xy):
  # slightly bent shell, outer edge thinner center rise
  front.append(m.vert(posp(x,y,.018),n,H,'gold',m.a.pixel('shield0',outline[k,0],outline[k,1])))
  rear.append(m.vert(posp(x,y,-.032),-n,H,'gold',m.a.pixel('shield2',1162-(outline[k,0]-372)*.974,outline[k,1])))
 fc=m.vert(posp(0,0,.052),n,H,'navy',m.a.pixel('shield0',372,480));bc=m.vert(posp(0,0,-.022),-n,H,'wood',m.a.pixel('shield2',1162,480))
 for k in range(N):
  i=(k+1)%N;m.tri(fc,front[k],front[i]);m.tri(bc,rear[i],rear[k]);m.quad(*[m.vert(m.p[q],m.n[q],H,'gold')for q in [front[k],rear[k],rear[i],front[i]]])
 # Raised gold outline, central visual sun kept exact texture; boss sculpted.
 m.mark('shield_border')
 pts=[posp(x,y,.020) for x,y in xy];m.tube(pts+[pts[0]],[.016]*(N+1),H,'gold',6)
 m.mark('shield_boss');m.ellipsoid(posp(0,.105,.055),(.06,.06,.028),H,'gold',12,6)
 # Source rear handle follows left palm and shield up direction. Gold ends,
 # leather surface sampled from artwork; no real construction description.
 m.mark('shield_grip');m.tube([origin-up*.085,origin-up*.042,origin+up*.042,origin+up*.085],[.026,.023,.023,.026],H,'leather',12)
 for y in [-.10,.10]:
  m.tube([origin+up*y,origin+up*y+n*.075],[.028,.028],H,'metal2',10)
 print('shield grip origin',origin.tolist(),'outward',n.tolist(),flush=True)
 return origin,n,center
def main():
 j,b=read_glb(src('sword.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U0=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']}
 h,hb=read_glb(src('human_m.glb'));assert len(B)==75
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas());cache={}
 # Keep original source head anatomy and original head UVs completely. Director owns swap.
 headgroups={13,15,19,20,21,23,25,26,28,29,31,33,34,35,36,37,40};keep=set(lf)-{7,10,11,17,24,38,42}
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
    elif tag=='hands':uv=m.a.sample('skin',p);mat='skin'
    elif tag=='boots':uv=m.a.sample('leather',p);mat='leather'
    elif k in (2,41):
     # Bounded broad source shoulder silhouette, exact original weights.
     p[0]+=np.sign(p[0])*.072*np.clip((p[1]-1.57)/.12,0,1)*np.clip((abs(p[0])-.14)/.10,0,1)
     # Source arm sleeve/armor semantic boundary, never sample skin/background in navy cloth.
     mat='metal2' if p[1]>1.61 or p[1]<1.48 else 'cloth';uv=body_uv(m.a,vv,p) if mat=='metal2' else m.a.sample('cloth',p)
    elif k==8:mat='cloth';uv=m.a.sample('cloth',p)
    else:mat='metal';uv=body_uv(m.a,vv,p)
    cache[key]=m.vert(p,n,(J[ii],W[ii]),mat,uv)
   ids.append(cache[key])
  m.tri(*ids)
 waist(m,B);grip_l,shield_n,shield_c=shield(m,B,pos,j,b,h,hb,P,F,lf)
 p,n,uv,J,W,f,tags=m.final();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True);assert len(f)<=16000,len(f)
 # Single original 75 rig, immutable names/nodes/rest/IBMs; only mesh and new basic clips.
 z={k:copy.deepcopy(j[k])for k in ['asset','scene','scenes','nodes','skins']};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'shieldman_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'shieldman_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'shieldman_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.72}}]
 hn={q['name']:i for i,q in enumerate(h['nodes'])};nm={q['name']:i for i,q in enumerate(j['nodes'])};jn=j['skins'][0]['joints'];source_map={'idle':'idle_shield','walk':'walk_shield','run':'run_shield','attack':'shield_1','block':'block_shield','hit':'hit','death':'die_back'};parent={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 tags=np.asarray(tags);shield_idx=np.unique(f[np.char.startswith(tags.astype(str),'shield')]);sword_idx=np.unique(f[tags=='sword']);body_idx=np.setdiff1d(np.arange(len(p)),np.r_[shield_idx,sword_idx]);footidx=np.flatnonzero(np.isin(J[:,0],[B['foot_l'],B['foot_r'],B['ball_l'],B['ball_r']]));gripidx=np.unique(f[tags=='shield_grip']);handl=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_l')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));handl=np.setdiff1d(handl,shield_idx);handr=np.flatnonzero(np.isin(J[:,0],[i for k,i in B.items()if k.endswith('_r')and any(x in k for x in ('hand','index','middle','ring','pinky','thumb'))]));handr=np.setdiff1d(handr,sword_idx);sword_grip=sword_idx[np.abs((p[sword_idx]-H)@D)<.13];H0=np.c_[p,np.ones(len(p))];plateidx=np.unique(f[np.isin(tags,['shield_plate','shield_border','shield_boss'])]);clear_idx=np.setdiff1d(body_idx,np.r_[handl,handr])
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
   rows.append({'t':float(tt),'body_min_mm':float(pp[body_idx,1].min()*1000),'feet_min_mm':float(pp[footidx,1].min()*1000),'shield_min_mm':float(pp[shield_idx,1].min()*1000),'sword_min_mm':float(pp[sword_idx,1].min()*1000),'shield_grip_nearest_mm':float(cKDTree(pp[handl]).query(pp[gripidx])[0].min()*1000),'sword_grip_nearest_mm':float(cKDTree(pp[handr]).query(pp[sword_grip])[0].min()*1000),'shield_body_nearest_mm':float(near.min()*1000),'shield_plane_near_body_vertices':int(in_disc.sum()),'shield_outward_world':outward.tolist()})
  A={'name':name,'channels':[],'samplers':[]};ti=w.arr(T,'SCALAR',limits=True)
  def ch(i,k,x,typ):
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':i,'path':k}});A['samplers'].append({'input':ti,'output':w.arr(x,typ),'interpolation':'LINEAR'})
  for i in jn:ch(i,'rotation',np.asarray(rot[i],np.float32),'VEC4')
  ch(nm['pelvis'],'translation',np.asarray(pt,np.float32),'VEC3');w.j['animations'].append(A)
  results[name]={'source':sn,'duration':dur,'samples':rows,'min_foot_mm':min(x['feet_min_mm']for x in rows),'min_shield_mm':min(x['shield_min_mm']for x in rows),'min_sword_mm':min(x['sword_min_mm']for x in rows),'max_shield_grip_mm':max(x['shield_grip_nearest_mm']for x in rows),'max_sword_grip_mm':max(x['sword_grip_nearest_mm']for x in rows),'min_shield_body_nearest_mm':min(x['shield_body_nearest_mm']for x in rows),'max_plane_proxy_vertices':max(x['shield_plane_near_body_vertices']for x in rows)}
  print(name,{k:v for k,v in results[name].items()if k!='samples'},flush=True)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'shieldman.glb');(out/'shieldman_source_atlas.png').write_bytes(m.a.bytes());zz,bb=read_glb((out/'shieldman.glb').read_bytes());assert zz['nodes']==j['nodes'] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'correction':'one bounded V2: source silver hip semantic patch, gold rim separate charts, closer rear tabard, existing shoulder width +72mm max, sword UV corrected, static shield pitch20/yaw-10/offset96mm measured over 119 source poses. Search counts are conservative body vertex volume proxies, residual HOLD.','source_git':SRC,'candidate_sha256':hashlib.sha256((out/'shieldman.glb').read_bytes()).hexdigest(),'candidate_git':sha_git((out/'shieldman.glb').read_bytes()),'triangles':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'original_75_nodes_and_inverse_bind_exact':True,'head_placeholder_original_geometry':True,'atlas':2048,'motion':results,'limitations':'Actual source shield-family 69 rotations transferred to unchanged 75 rig; finger/cloth tracks current same-clip fallback, body-only vertical placement. Existing source head geometry retained as placeholder, exact prior UV downsampled into single atlas; Director owns final face/hair and advanced motions. Clearance metrics nearest/plane proxy, not signed collision.'}
 (out/'shieldman_receipt.json').write_text(json.dumps(receipt,indent=2));np.savez(out/'shieldman_regions.npz',p=p,f=f,tags=tags,shield_idx=shield_idx,sword_idx=sword_idx,body_idx=body_idx,plateidx=plateidx,gripidx=gripidx,handl=handl,handr=handr,grip_l=grip_l,shield_n=shield_n,shield_c=shield_c)
if __name__=='__main__':main()
