"""Independent source-specific Kyle model review. Existing 75-joint reference unchanged."""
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

SRC={'body_v2.png':'8b7da9c61624e3a7adc2dfd5b3fc6394c9259b67','body_original.png':'7d0f89bd38263c10e1275647022eaa213a0885b0','head.png':'c72ae79a223b76b945dd253cd6cd2d4a2e6bcca4','sword_prop.png':'7fe45b6d822796ae4244b593fd30e960281cd1ad','shield_shield.png':'3a9e83aeabbbecabdc5852e0e87efc57ccee20aa','sword.glb':'22fe89b4076d48dcc45f714741d22c5c2921fbf4','human_m.glb':'8c4c5315a13498b591b8ce2ca5f348bae2566304'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
TAU=math.tau
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(78,62,45));self.charts={}
  body=Image.open(io.BytesIO(src('body_v2.png'))).convert('RGB');side=body;shield=Image.open(io.BytesIO(src('shield_shield.png'))).convert('RGB');sword=Image.open(io.BytesIO(src('sword_prop.png'))).convert('RGB')
  # V2 source true outline and actual asymmetry (larger right pauldron), no fake new art.
  front=[(244,31),(303,20),(334,44),(337,95),(325,135),(363,151),(404,180),(422,230),(427,263),(457,298),(476,312),(494,353),(517,421),(533,475),(522,524),(493,532),(477,497),(480,463),(462,432),(434,397),(416,355),(390,321),(371,319),(366,359),(390,418),(393,482),(407,554),(409,601),(386,614),(386,645),(412,710),(408,802),(405,864),(424,932),(425,949),(359,949),(354,921),(351,875),(345,836),(338,756),(328,710),(313,673),(306,626),(294,516),(287,517),(276,626),(262,674),(247,711),(241,756),(230,838),(224,875),(220,921),(225,948),(156,948),(158,932),(177,865),(176,803),(169,711),(191,650),(184,601),(194,555),(190,483),(209,417),(215,362),(207,324),(186,319),(161,356),(137,397),(106,432),(95,463),(99,497),(79,532),(58,524),(49,475),(62,421),(87,353),(107,312),(126,298),(138,263),(142,230),(143,183),(178,150),(239,135),(247,110)]
  rear=[(x+950,y)for x,y in front]
  sidepoly=[(700,27),(755,18),(800,38),(807,76),(795,111),(810,135),(795,168),(815,207),(825,251),(814,315),(821,355),(836,421),(831,483),(818,516),(836,552),(837,600),(813,625),(789,657),(777,706),(778,785),(773,857),(830,936),(831,948),(673,948),(675,927),(686,866),(674,807),(672,749),(670,707),(678,656),(683,603),(680,550),(681,503),(678,446),(670,393),(638,382),(635,365),(646,309),(656,250),(665,205),(685,156),(701,137),(704,116),(694,91),(694,64)]
  self.add('body0',body,(48,17,535,950),(0,0,550,1024),front)
  self.add('body1',side,(630,16,840,950),(558,0,300,1024),sidepoly)
  self.add('body2',body,(997,17,1490,950),(866,0,550,1024),rear)
  sh=[(372,101),(615,207),(614,410),(602,500),(566,602),(498,717),(373,859),(249,732),(185,625),(136,500),(117,408),(116,209)]
  self.add('shield0',shield,(110,98,621,864),(1424,0,620,760),sh)
  self.add('shield2',shield,(912,98,1410,864),(1424,768,620,760),[(1163,104),(1404,208),(1404,410),(1390,505),(1355,610),(1284,727),(1161,859),(1041,732),(978,630),(936,504),(917,409),(917,208)])
  self.add('sword0',sword,(280,34,506,950),(0,1032,310,1000),[(393,36),(418,97),(440,161),(439,370),(440,547),(445,604),(502,610),(503,648),(485,669),(424,669),(421,855),(437,897),(431,930),(405,949),(381,949),(356,932),(347,899),(363,855),(363,672),(302,669),(283,648),(284,610),(341,604),(347,547),(347,161),(369,97)])
  self.add('sword1',sword,(728,33,808,950),(318,1032,110,1000),[(768,34),(783,160),(783,595),(799,615),(799,664),(792,675),(792,856),(805,897),(802,929),(779,949),(756,949),(731,932),(730,899),(744,855),(744,674),(737,664),(737,615),(751,595),(752,160)])
  j,b=read_glb(src('sword.glb'));q=j['bufferViews'][j['images'][0]['bufferView']];im=Image.open(io.BytesIO(b[q.get('byteOffset',0):q.get('byteOffset',0)+q['byteLength']])).convert('RGB');self.add('base_exact',im,(0,0,im.width,im.height),(436,1032,980,680))
  # Dedicated source cape and sash swatches plus measured gold/silver/navy material samples.
  self.add('cape',body,(1129,173,1360,376),(1424,1540,620,500),[(1192,174),(1210,190),(1212,223),(1244,247),(1278,223),(1284,189),(1295,174),(1359,363),(1327,375),(1280,370),(1244,371),(1197,375),(1130,364)])
  sw=[('gold',body,(272,250,290,272)),('metal',body,(261,226,278,243)),('metal2',body,(191,775,212,806)),('navy',body,(343,469,357,494)),('cloth',body,(170,269,193,288)),('leather',body,(182,914,201,935)),('skin',body,(270,109,286,126)),('dark',shield,(1040,505,1074,566)),('wood',shield,(1027,540,1069,590))]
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
 y=np.interp(p[1],[0,.15,.61,.72,.87,1.05,1.17,1.28,1.43,1.60,1.73,1.85,2.20],[949,850,700,650,600,523,435,390,330,249,180,133,20])
 x=291+435*p[0] if v==0 else 740+420*p[2] if v==1 else 1245-435*p[0]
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
def closed_panel(m,rows,inner):
 for k in range(len(rows)-1):
  for i in range(len(rows[0])-1):
   m.quad(rows[k][i],rows[k][i+1],rows[k+1][i+1],rows[k+1][i]);m.quad(inner[k][i+1],inner[k][i],inner[k+1][i],inner[k+1][i+1])
  for i in (0,-1):m.quad(rows[k][i],inner[k][i],inner[k+1][i],rows[k+1][i])
 for k in (0,-1):
  for i in range(len(rows[0])-1):m.quad(rows[k][i],inner[k][i],inner[k][i+1],rows[k][i+1])
def waist(m,B):
 P=B['pelvis'];S=B['spine_03']
 m.mark('belt');rings(m,[(1.246,.206,.174,.018),(1.275,.212,.184,.018),(1.326,.205,.178,.018)],P,'leather')
 m.mark('buckle');m.panel([(-.048,1.322,.209),(.048,1.322,.209),(.048,1.250,.210),(-.048,1.250,.210)],P,'leather','gold',.014,(0,0,1),.12)
 # Right hip silver layered source panels, left hip royal blue sash: no symmetrical substitute.
 for k in range(3):
  m.mark('hip_armor');wt=blend((P,.82-k*.15),(B['thigh_r'],.18+k*.15));y=1.245-k*.111
  pts=[(-.116,y,.188),(-.205,y+.011,.112),(-.239,y-.075,.04),(-.219,y-.137,.116),(-.124,y-.126,.207)]
  m.sculpt_plate(pts,wt,'metal2','gold',.016,(-.36,.07,1),.014,.10)
 # Front quilted short diamond, follows front cloth chain.
 m.mark('blue_tabard');m.sculpt_plate([(-.085,1.254,.211),(.085,1.254,.211),(.088,1.086,.217),(0,1.033,.213),(-.088,1.086,.217)],blend((P,.75),(B['tab_f_1'],.25)),'navy','gold',.012,(0,0,1),.008,.07)
 # Source left sash long diagonal, 12mm closed volume. Top shares pelvis; lower follows left thigh.
 rows=[];inner=[];ws=[];m.mark('blue_sash')
 for k,(y,x0,x1,z)in enumerate([(1.276,.026,.201,.168),(1.14,.101,.230,.184),(1.005,.125,.254,.163),(.875,.176,.261,.132),(.766,.231,.260,.108)]):
  wt=blend((P,max(.16,1-k*.20)),(B['thigh_l'],min(.84,k*.20)));ws.append(wt);rr=[];ii=[]
  for i in range(9):
   t=i/8;x=x0+(x1-x0)*t;zz=z+.017*math.sin(t*math.pi);yy=y-.07*t
   rr.append(m.vert((x,yy,zz),(0,0,1),wt,'navy'));ii.append(m.vert((x,yy,zz-.012),(0,0,-1),wt,'navy'))
  rows.append(rr);inner.append(ii)
 closed_panel(m,rows,inner);m.mark('sash_trim')
 for i in (0,-1):m.tube([m.p[r[i]]for r in rows],[.0055]*len(rows),ws,'gold',5)
 # Gold hem across short diagonal sash.
 m.tube([m.p[q]for q in rows[-1]],[.005]*len(rows[-1]),ws[-1],'gold',5)
def cape(m,B):
 S=B['spine_03'];P=B['pelvis']
 # Short royal-blue two-panel back cape finishes at belt, not floor; rooted at shoulder.
 for side,sg in [('l',1),('r',-1)]:
  rows=[];inner=[];ws=[];m.mark('waist_cape')
  for k,(y,x0,x1,z)in enumerate([(1.755,.131,.222,-.101),(1.642,.115,.245,-.158),(1.515,.070,.259,-.194),(1.390,.027,.270,-.215),(1.310,.006,.273,-.222)]):
   wt=blend((S,max(.66,1-.08*k)),(B['clavicle_'+side],max(0,.14*(1-k*.3))),(P,max(0,.07*k)));ws.append(wt);rr=[];ii=[]
   for i in range(11):
    t=i/10;x=sg*(x0+(x1-x0)*t);zz=z+.018*math.cos(t*3*math.pi);yy=y+.009*math.cos(t*2*math.pi)
    uv=m.a.pixel('cape',1244-435*x,np.interp(y,[1.31,1.755],[371,176]));rr.append(m.vert((x,yy,zz),(0,0,-1),wt,'navy',uv));ii.append(m.vert((x,yy,zz+.012),(0,0,1),wt,'navy'))
   rows.append(rr);inner.append(ii)
  closed_panel(m,rows,inner);m.mark('cape_hem');m.tube([m.p[q]for q in rows[-1]],[.006]*len(rows[-1]),ws[-1],'gold',5)
 # Distinct right shoulder enlarged source silhouette while left stays compact.
def shoulder_layers(m,B,pos):
 S=B['spine_03']
 for side,sg in [('r',-1),('l',1)]:
  U=B['upperarm_'+side];A=pos['upperarm_'+side];wide=.102 if side=='r' else .071
  for k in range(2):
   y=A[1]+.084-k*.071;c=A+np.array([sg*(.032+k*.014),.03,0])
   wt=blend((U,.72),(B['clavicle_'+side],.28));m.mark('pauldron_overlay')
   for d in [-1,1]:
    points=[(c[0]-sg*.043,y+.066,c[2]+d*.084),(c[0]+sg*wide,y+.060,c[2]+d*.060),(c[0]+sg*(wide+.018),y-.008,c[2]+d*.025),(c[0]+sg*wide,y-.047,c[2]+d*.078),(c[0]-sg*.015,y-.025,c[2]+d*.101)]
    m.sculpt_plate(points,wt,'metal2','gold',.015,(sg*.28,.18,d),.021 if side=='r' else .015,.11)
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
  z=(p-H)@D;u=(p-center)@X;yy=np.interp(z,[lo,-.070,.09,.25,hi],[946,855,670,602,36]);width=np.interp(yy,[36,161,547,610,670,855,949],[2,47,47,112,31,29,2]);return m.a.pixel('sword0',393+np.clip(u/.115,-1,1)*width,yy)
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
    elif tag=='hands':uv=m.a.sample('metal2' if n[2]>=-.2 else 'leather',p);mat='metal2' if n[2]>=-.2 else 'leather'
    elif tag=='boots':uv=m.a.sample('leather',p);mat='leather'
    elif k in (2,41):
     # Bounded broad source shoulder silhouette, exact original weights.
     p[0]+=np.sign(p[0])*(.045 if p[0]<0 else .018)*np.clip((p[1]-1.57)/.12,0,1)*np.clip((abs(p[0])-.14)/.10,0,1)
     # Source arm sleeve/armor semantic boundary, never sample skin/background in navy cloth.
     mat='metal2' if p[1]>1.61 or p[1]<1.48 else 'cloth';uv=body_uv(m.a,vv,p) if mat=='metal2' else m.a.sample('cloth',p)
    elif k==8:mat='cloth';uv=m.a.sample('cloth',p)
    elif k in (5,39):mat='metal2';uv=body_uv(m.a,vv,p) if vv!=1 else m.a.sample('metal2',p)
    elif k in (6,9):mat='metal';uv=body_uv(m.a,vv,p) if vv==0 else m.a.sample('metal2',p)
    else:mat='cloth';uv=m.a.sample('cloth',p)
    cache[key]=m.vert(p,n,(J[ii],W[ii]),mat,uv)
   ids.append(cache[key])
  m.tri(*ids)
 waist(m,B);cape(m,B);shoulder_layers(m,B,pos);grip_l,shield_n,shield_c=shield(m,B,pos,j,b,h,hb,P,F,lf)
 p,n,uv,J,W,f,tags=m.final();print('TRI',len(f),{x:int((tags==x).sum())for x in sorted(set(tags))},flush=True);assert len(f)<=16000,len(f)
 # Single original 75 rig, immutable names/nodes/rest/IBMs; only mesh and new basic clips.
 z={k:copy.deepcopy(j[k])for k in ['asset','scene','scenes','nodes','skins']};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[])
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'kyle_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'kyle_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'kyle_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.08,'roughnessFactor':.72}}]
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
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'kyle.glb');(out/'kyle_source_atlas.png').write_bytes(m.a.bytes());zz,bb=read_glb((out/'kyle.glb').read_bytes());assert zz['nodes']==j['nodes'] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'correction':'Kyle source V2 short waist cape, asymmetric right shoulder and right hip silver / left royal-blue sash; candidate grip shield/sword exact source art, prior source shield-family geometry/contact method. Original 75 donor rig. Review-only.','source_git':SRC,'candidate_sha256':hashlib.sha256((out/'kyle.glb').read_bytes()).hexdigest(),'candidate_git':sha_git((out/'kyle.glb').read_bytes()),'triangles':len(f),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'original_75_nodes_and_inverse_bind_exact':True,'head_placeholder_original_geometry':True,'source_body_v2_approved':True,'atlas':2048,'motion':results,'limitations':'Actual source shield-family 69 rotations transferred to unchanged 75 rig; finger/cloth tracks current same-clip fallback, body-only vertical placement. Existing source head geometry retained as placeholder, exact prior UV downsampled into single atlas; Director owns final face/hair and advanced motions. Clearance metrics nearest/plane proxy, not signed collision.'}
 (out/'kyle_receipt.json').write_text(json.dumps(receipt,indent=2));np.savez_compressed(out/'kyle_regions.npz',p=p,f=f,tags=tags,shield_idx=shield_idx,sword_idx=sword_idx,body_idx=body_idx,plateidx=plateidx,gripidx=gripidx,handl=handl,handr=handr,grip_l=grip_l,shield_n=shield_n,shield_c=shield_c)
if __name__=='__main__':main()
