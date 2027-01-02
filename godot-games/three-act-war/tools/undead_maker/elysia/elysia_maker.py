"""Elysia female undead queen BODY + source scepter review only. Director owns head."""
from pathlib import Path
import sys,copy,io,json,math,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import binary_erosion,distance_transform_edt
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
from scipy.optimize import minimize
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'));sys.path.insert(0,str(R.parent))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
SRC={'body.png':'b6cdf5b6daeeca31b1ede4f67472791754aaf1ec','head.png':'f766b338597f8ce1e9892dfa9ed8c24e57bc93cb','human_f.glb':'2b7e3ff5c5d743969c423d7745b479117c9f2201'}
TAU=math.tau
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
def blend(*a):
 s=sum(w for i,w in a);return (([i for i,w in a]+[0]*4)[:4],([w/s for i,w in a]+[0.]*4)[:4])
class Atlas:
 def __init__(self):
  self.img=Image.new('RGB',(2048,2048),(35,46,50));self.charts={};self.mask_counts={}
  B=Image.open(io.BytesIO(src('body.png'))).convert('RGB')
  # Source exact solar priest ivory/navy/gold body, blue split coat, no weapon.
  self.add('chest0',B,(219,149,374,403),(0,0,390,610),[(269,151),(322,151),(344,178),(366,207),(359,248),(347,277),(338,323),(352,365),(296,400),(241,366),(254,323),(248,278),(232,247),(225,208),(248,176)])
  self.add('chest2',B,(1164,150,1321,398),(398,0,390,610),[(1207,151),(1280,151),(1303,181),(1316,210),(1300,246),(1284,282),(1280,322),(1297,365),(1243,397),(1189,366),(1205,321),(1201,281),(1183,246),(1168,210),(1182,181)])
  self.add('coat0l',B,(149,383,260,724),(796,0,300,790),[(236,385),(258,389),(245,480),(235,560),(223,640),(210,721),(152,702),(174,610),(194,506),(205,451)])
  self.add('coat0r',B,(329,383,442,724),(1104,0,300,790),[(331,389),(353,385),(383,449),(393,506),(414,610),(439,702),(378,721),(366,640),(355,560),(342,480)])
  self.add('coat2l',B,(1098,376,1210,724),(1412,0,308,790),[(1185,377),(1208,382),(1206,481),(1201,578),(1190,719),(1100,701),(1118,601),(1142,495),(1156,429)])
  self.add('coat2r',B,(1275,376,1389,724),(1728,0,310,790),[(1277,382),(1300,377),(1330,429),(1345,495),(1368,601),(1386,701),(1296,719),(1287,578),(1282,481)])
  self.add('coat_side',B,(654,380,813,722),(0,618,500,500),[(719,380),(804,381),(808,715),(656,707),(673,612),(685,516),(698,453)])
  self.add('shoulder',B,(177,176,254,260),(528,618,260,370),[(207,183),(247,177),(251,196),(241,215),(211,236),(179,257),(190,220)])
  self.add('shoulder_side',B,(699,171,787,260),(796,798,300,340),[(735,173),(767,182),(785,205),(774,231),(739,256),(711,236),(700,207)])
  self.add('bracer',B,(83,332,158,439),(1104,798,300,360),[(135,333),(155,359),(139,382),(112,423),(85,437),(98,414),(116,368)])
  self.add('greave',B,(175,787,239,927),(1412,798,308,460),[(179,790),(235,792),(231,835),(221,876),(221,907),(234,924),(189,926),(180,911),(187,878),(179,837)])
  sw=[('metal',B,(278,237,288,272)),('metal2',B,(249,281,260,305)),('cloth',B,(174,290,187,313)),('teal',B,(196,554,209,569)),('trim',B,(199,789,216,797)),('leather',B,(86,463,99,485)),('pants',B,(257,502,280,531)),('skin',B,(282,103,294,118)),('dark',B,(192,959,213,968)),('boots',B,(190,837,206,859)),('gem',B,(287,194,305,210)),('edge',B,(199,789,216,797)),('eye',B,(274,83,282,88))]
  for i,(k,im,box) in enumerate(sw):self.add(k,im,box,((i%8)*174,1168+(i//8)*172,168,166))
 def add(self,k,im,box,rect,poly=None):
  a=np.array(im.crop(box));mask=np.ones(a.shape[:2],bool)
  if poly:
   p=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(p).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(p),iterations=2)
   # Source sheet neutral background ~174 gray: exclude near-background pixels before inward nearest-fill.
   rgb=a.astype(float);lum=rgb.mean(2);chroma=rgb.max(2)-rgb.min(2);bg=(lum>155)&(lum<190)&(chroma<5);mask &= ~bg
   assert mask.sum()>20,k
   _,q=distance_transform_edt(~mask,return_indices=True);a=a[q[0],q[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.charts[k]=(box,rect);self.mask_counts[k]=int(mask.sum())
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.008,.992))/2048,(y+h*np.clip(v,.008,.992))/2048)
 def pixel(self,k,x,y):
  (a,b,c,d),_=self.charts[k];return self.uv(k,(x-a)/(c-a),(y-b)/(d-b))
 def sample(self,k,p):return self.uv(k,.18+.64*((p[0]*2+p[2])%1),.18+.64*((p[1]*2+p[2])%1))
 def bytes(self):
  out=io.BytesIO();self.img.save(out,format='PNG',optimize=True);return out.getvalue()
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[];self.mats=[]
 def vert(self,p,n,bone,mat='metal',uv=None):i=super().vert(p,n,bone,mat,uv);self.mats.append(mat);return i
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def final(self):
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);u=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=np.array(self.f,np.uint32);tags=np.array(self.tags)
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>1e-9);turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags,int((~ok).sum())
def photo_y(y):return float(np.interp(y,[0,.12,.35,.45,.65,.83,.96,1.05,1.18,1.28,1.36,1.605],[980,910,770,708,622,511,416,350,270,190,145,20]))
def project(m,start,choose):
 # Per-face chart split, exact source pixels inside semantic masks only.
 for fi in range(start,len(m.f)):
  t=m.f[fi];n=np.mean([m.n[q]for q in t],0);c=np.mean([m.p[q]for q in t],0);k,func=choose(n,c)
  if k is None:continue
  m.f[fi]=tuple(m.vert(m.p[q],m.n[q],(m.j[q],m.w[q]),m.mats[q],func(m.p[q]))for q in t)
def torso(m,B):
 P=B['pelvis'];S=B['spine_03'];N=B['neck_01'];m.mark('torso_armor');st=len(m.f)
 # Fitted source side navy panels; fitted ivory front and back with solar embroidery.
 m.loft([(.865,0,.022,.126,.094),(.947,0,.022,.111,.083),(1.025,0,.025,.100,.081),(1.105,0,.022,.127,.116),(1.19,0,.031,.143,.126),(1.265,0,.020,.133,.100),(1.33,0,.005,.080,.076)],S,'metal2',28)
 project(m,st,lambda n,c:('chest0',lambda p:m.a.pixel('chest0',296+600*p[0],photo_y(p[1])))if n[2]>=0 and abs(n[2])>=abs(n[0])*.80 else(('chest2',lambda p:m.a.pixel('chest2',1243-600*p[0],photo_y(p[1])))if n[2]<0 and abs(n[2])>=abs(n[0])*.8 else(None,None)))
 m.mark('collar');m.weighted_collar([(1.29,0,.006,.073,.071,.13,.018),(1.335,0,.002,.060,.063,.42,.017),(1.365,0,.001,.050,.056,.70,.016)],S,N,'metal',20,.008)
 m.mark('collar_trim');m.tube([(.052*math.cos(t),1.364-.016*math.sin(t),.001+.058*math.sin(t))for t in np.linspace(0,TAU,25)],[.004]*25,N,'trim',5)
 # Two narrow gold buckled navy belts, attached to torso/hips.
 for y in [.94,.985]:
  m.mark('waist_root');m.loft([(y-.017,0,.022,.116,.090),(y+.017,0,.022,.116,.090)],blend((P,.45),(S,.55)),'metal2',24)
  m.mark('waist_trim');m.tube([(.118*math.sin(t),y+.014,.022+.093*math.cos(t))for t in np.linspace(0,TAU,25)],[.003]*25,blend((P,.45),(S,.55)),'trim',5)
  for sg in [-1,1]:
   x=sg*.072;z=.091;m.sculpt_plate([(x-.015,y+.013,z),(x+.015,y+.013,z),(x+.015,y-.013,z),(x-.015,y-.013,z)],blend((P,.45),(S,.55)),'trim','trim',.006,(0,0,1),.007,.12)
 # source round blue solar gemstone with shallow gold collar, mounted to chest.
 m.mark('gem');m.ellipsoid((0,1.263,.111),(.030,.032,.012),S,'trim',16,8);m.ellipsoid((0,1.263,.124),(.022,.024,.012),S,'gem',16,8)
def coat(m,B):
 P=B['pelvis'];S=B['spine_03']
 # Two separate 13mm closed wrap coat tails, source open split front/rear,
 # each attached high to torso and weighted into its own thigh. No extra rig.
 for side,sg in [('l',1),('r',-1)]:
  T=B['thigh_'+side];rows=[];inn=[];m.mark('closed_coat')
  for k,(y,rx,rz,z)in enumerate([(1.010,.101,.080,.022),(.930,.134,.104,.021),(.810,.169,.126,.022),(.665,.185,.128,.021),(.535,.203,.120,.018),(.438,.219,.110,.014)]):
   w=blend((S,max(0,1.0-k*.35)),(P,max(.0,min(.65,k*.25))), (T,min(.7,max(0,k-1)*.18)))
   rr=[];ii=[]
   for t in np.linspace(.24,math.pi-.25,13):
    nx=sg*math.sin(t);nz=math.cos(t);yy=y+(.020*abs(nz) if k>=4 else .012*abs(nz));p=np.array([rx*nx,yy,z+rz*nz]);n=unit((nx,.11,nz));rr.append((p,n,w));ii.append((p-n*.013,-n,w))
   rows.append(rr);inn.append(ii)
  def emit(vs,outer=True):
   n=np.mean([x[1]for x in vs],0);c=np.mean([x[0]for x in vs],0);chart=None
   if outer and abs(n[2])>=abs(n[0])*.75:
    v=0 if n[2]>=0 else 2;left=c[0]<0;chart=('coat0l' if left else 'coat0r')if v==0 else ('coat2r'if left else 'coat2l')
   if outer and chart is None:chart='coat_side'
   ids=[]
   for p,n,w in vs:
    uv=None if chart is None else m.a.pixel(chart,(296+720*p[0])if chart.startswith('coat0')else((1243-720*p[0])if chart.startswith('coat2')else(735+500*p[2])),photo_y(p[1]))
    ids.append(m.vert(p,n,w,'teal',uv))
   m.tri(*ids)
  for k in range(5):
   for i in range(12):
    j=i+1;emit([rows[k][i],rows[k][j],rows[k+1][j]]);emit([rows[k][i],rows[k+1][j],rows[k+1][i]]);emit([inn[k][j],inn[k][i],inn[k+1][j]],False);emit([inn[k][i],inn[k+1][i],inn[k+1][j]],False)
   for i in [0,12]:emit([rows[k][i],inn[k][i],inn[k+1][i]],False);emit([rows[k][i],inn[k+1][i],rows[k+1][i]],False)
  for k in [0,-1]:
   for i in range(12):emit([rows[k][i],inn[k][i],inn[k][i+1]],False);emit([rows[k][i],inn[k][i+1],rows[k][i+1]],False)
  m.mark('coat_silver_edges')
  for i in [0,12]:m.tube([r[i][0] for r in rows],[.0045]*len(rows),[r[i][2]for r in rows],'trim',5)
  m.tube([r[0]for r in rows[-1]],[.0045]*13,[r[2]for r in rows[-1]],'trim',5)
 # Source ivory waist point (short; coat remains split; no dark central tasset).
 for d in [1,-1]:
  m.mark('waist_point');ps=[(-.090,.947,d*.090+.023),(.090,.947,d*.090+.023),(.062,.891,d*.104+.022),(0,.851,d*.113+.022),(-.062,.891,d*.104+.022)];wt=blend((P,.45),(S,.55));st=len(m.f);m.sculpt_plate(ps,wt,'metal','trim',.009,(0,0,d),.006,.06)
def limbs(m,B,pos):
 for side,s in [('l',1),('r',-1)]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];T=pos['thigh_'+side];K=pos['calf_'+side];F=pos['foot_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];Th=B['thigh_'+side];Ca=B['calf_'+side];Ft=B['foot_'+side]
  m.mark('sleeves');m.tube([A,A+(E-A)*.45,E],[.063,.052,.043],[U,U,L],'cloth',12,1.04);m.tube([E,E+(H-E)*.50,H],[.046,.039,.027],[L,L,B['hand_'+side]],'cloth',12,1.01)
  m.mark('trousers');m.tube([T,T+(K-T)*.40,T+(K-T)*.78,K],[.084,.073,.054,.048],[Th,Th,Th,Ca],'pants',12,1.0);m.tube([K,K+(F-K)*.42,F],[.047,.055,.032],[Ca,Ca,Ft],'pants',12,1.02)
  # Source ivory shoulder cape: two closed curved flaps anchored to clavicle/upperarm; no balls.
  d=unit(E-A);Cl=B['clavicle_'+side];wt=blend((Cl,.40),(U,.60))
  for zsg in [1,-1]:
   m.mark('shoulders');c=A+np.array([s*.022,.026,.0]);st=len(m.f)
   ps=[(c[0]-s*.049,c[1]+.034,c[2]+zsg*.052),(c[0]+s*.029,c[1]+.057,c[2]+zsg*.042),(c[0]+s*.075,c[1]-.015,c[2]+zsg*.032),(c[0]+s*.071,c[1]-.064,c[2]+zsg*.012),(c[0]+s*.013,c[1]-.044,c[2]+zsg*.076),(c[0]-s*.050,c[1]-.009,c[2]+zsg*.063)]
   m.sculpt_plate(ps,wt,'metal','trim',.011,(s*.24,.20,zsg),.014,.06)
   project(m,st,lambda n,p:('shoulder',lambda q:m.a.pixel('shoulder',215+520*(q[0]-c[0])*s,214-620*(q[1]-c[1])))if n[2]*zsg>.42 else(None,None))
  # shoulder top bridging cape across front/back, closed geometry follows same anchors.
  m.mark('shoulder_edge');m.ellipsoid(A+np.array([s*.026,.05,0]),(.060,.025,.062),wt,'metal',12,6)
  m.mark('bracers');v=unit(H-E);st=len(m.f);m.tube([E+v*.024,E+(H-E)*.40,E+(H-E)*.73,H-v*.012],[.051,.046,.032,.031],L,'metal2',14,1.08)
  project(m,st,lambda n,p:('bracer',lambda q:m.a.pixel('bracer',125+370*(q[2]-E[2]),332+104*np.clip(np.dot(q-E,v)/np.linalg.norm(H-E),0,1)))if n[2]>=0 else(None,None))
  m.mark('bracer_edge')
  for t,rr in [(.12,.050),(.91,.033)]:
   c=E+t*(H-E);m.tube([c-v*.005,c+v*.005],[rr,rr],L,'trim',12)
  # Fitted dark knee-high greaves. Narrow boot soles, toe not a bun.
  m.mark('greaves');st=len(m.f);d=unit(K-F);D=K-F;m.tube([F+D*.05,F+D*.35,F+D*.70,F+D*.91],[.045,.060,.066,.057],Ca,'boots',14,1.02)
  project(m,st,lambda n,p:('greave',lambda q:m.a.pixel('greave',207+520*(q[0]-F[0]),926-139*np.clip(np.dot(q-F,d)/np.linalg.norm(K-F),0,1)))if n[2]>=0 else(None,None))
  m.mark('greave_edge');c=K-d*.018;m.tube([c-d*.004,c+d*.004],[.051,.051],Ca,'trim',12)
  m.mark('boots');x,y,z=F;m.loft([(.004,x,z+.059,.049,.093),(.018,x,z+.060,.052,.098),(.045,x,z+.060,.051,.096),(.079,x,z+.035,.045,.072),(.115,x,z+.005,.034,.043)],Ft,'boots',12)
  m.mark('boot_sole');m.loft([(.003,x,z+.059,.050,.094),(.014,x,z+.060,.053,.100)],Ft,'dark',12)
def get_tracks(j,b,name):
 A=next(a for a in j['animations']if a['name']==name);D={}
 for c in A['channels']:
  s=A['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();x=access(j,b,s['output']);k=c['target']['path'];D[c['target']['node'],k]=(t,x,Slerp(t,Rotation.from_quat(x))if k=='rotation'and len(t)>1 else None)
 return A,D,max(float(a[0][-1])for a in D.values())
def at(d,key,t,x):
 if key not in d:return np.asarray(x,float)
 ts,v,s=d[key];t=np.clip(t,ts[0],ts[-1]);return s([t]).as_quat()[0]if s else np.array([np.interp(t,ts,v[:,k])for k in range(v.shape[1])])
def main():
 j,b=read_glb(src('human_f.glb'));assert len(j['skins'][0]['joints'])==69;B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};gp=global_pos(j);pos={j['nodes'][i]['name']:gp[i]for i in j['skins'][0]['joints']};a=Atlas();m=Tagged(a)
 # Preserve original female hand/wrist mesh positions, normals, weights and source
 # anatomical head placeholder reduced only (no hair/face/coronet generation).
 q=j['meshes'][5]['primitives'][0];at0=q['attributes'];P=access(j,b,at0['POSITION']);N=access(j,b,at0['NORMAL']);J=access(j,b,at0['JOINTS_0']);W=access(j,b,at0['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);dom=J[np.arange(len(J)),W.argmax(1)]
 hj={i for n,i in B.items()if any(k in n for k in ['hand','thumb','index','middle','ring','pinky','wrist_h','forearm_tw'])};sel=F[np.isin(dom[F],list(hj)).any(1)];m.mark('source_hands');cache={}
 for tri in sel:
  ids=[]
  for i in tri:
   if i not in cache:cache[i]=m.vert(P[i],N[i],(J[i],W[i]),'leather')
   ids.append(cache[i])
  m.tri(*ids)
 m.mark('head_placeholder');hd=np.load(R/'input/head_decimated.npz');old=np.load(R/'input/head_native_mesh.npz');near=cKDTree(old['P']).query(hd['P'])[1];ids=[]
 for i,(p,n)in enumerate(zip(hd['P'],hd['N'])):ids.append(m.vert(p,n,(old['J'][near[i]],old['W'][near[i]]),'skin'))
 for x,y,z in hd['F']:m.tri(ids[x],ids[y],ids[z])
 # Original eye shapes, no original or generated hair. Cosmetic head belongs director.
 pr=j['meshes'][6]['primitives'][0];aa=pr['attributes'];p0=access(j,b,aa['POSITION']);n0=access(j,b,aa['NORMAL']);jj=access(j,b,aa['JOINTS_0']);ww=access(j,b,aa['WEIGHTS_0']);ff=access(j,b,pr['indices']).reshape(-1,3);ids=[m.vert(p,n,(q,w),'eye')for p,n,q,w in zip(p0,n0,jj,ww)]
 for x,y,z in ff:m.tri(ids[x],ids[y],ids[z])
 torso(m,B);coat(m,B);limbs(m,B,pos);extra={}
 p,n,uv,J,W,F,tags,bad=m.final();print('TRI',len(F),{x:int((tags==x).sum())for x in sorted(set(tags))},'removed',bad,flush=True);assert len(F)<=16000,len(F)
 # Original 69 rest hierarchy, node descriptors and inverse binds exact. New
 # nonjoint ground parent identity rest; original root children only filtered
 # to remove the unrelated 141 variant mesh objects, no new rig bone.
 nodes=copy.deepcopy(j['nodes'][:70]);nodes[0]['children']=[71];nodes.extend([{'name':'elysia_body','mesh':0,'skin':0},{'name':'elysia_ground_correction','children':[1,70]}]);z={'asset':copy.deepcopy(j['asset']),'scene':0,'scenes':[{'nodes':[0]}],'nodes':nodes,'skins':copy.deepcopy(j['skins']),'buffers':[{'byteLength':0}],'bufferViews':[],'accessors':[],'meshes':[],'images':[],'textures':[],'samplers':[],'materials':[],'animations':[]}
 w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'elysia_mesh','primitives':[{'attributes':attrs,'indices':w.arr(F.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(a.bytes()),'mimeType':'image/png','name':'elysia_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'elysia_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.0,'roughnessFactor':.86}}]
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);P0=np.c_[p,np.ones(len(p))];jn=j['skins'][0]['joints'];parent={c:i for i,no in enumerate(j['nodes'][:70])for c in no.get('children',[])if c<70}
 bodyidx=np.arange(len(p));footidx=np.unique(F[np.isin(tags,['boots','boot_sole'])]);coatidx=np.unique(F[np.isin(tags,['closed_coat','coat_silver_edges'])]);handr=np.unique(F[tags=='source_hands']);handr=handr[p[handr,0]<0]
 def posed(d,t):
  G={}
  def f(i):
   if i not in G:
    no=j['nodes'][i];q=extra.get((i,'rotation'),at(d,(i,'rotation'),t,no.get('rotation',[0,0,0,1])));mm=np.eye(4);mm[:3,:3]=Rotation.from_quat(q).as_matrix()*np.array(no.get('scale',[1,1,1]));mm[:3,3]=at(d,(i,'translation'),t,no.get('translation',[0,0,0]));G[i]=(f(parent[i])if i in parent else np.eye(4))@mm
   return G[i]
  M=np.stack([f(i)for i in jn])@ib;return np.einsum('ni,nijk,nk->nj',W,M[J],P0)[:,:3],M
 source_map={'idle':'idle','walk':'walk','run':'run','attack':'give','hit':'hit','death':'die_back','block':'block'};report={}
 for name,sn in source_map.items():
  A,d,dur=get_tracks(j,b,sn);A=copy.deepcopy(A);A['name']=name;A['samplers']=[];old=next(x for x in j['animations']if x['name']==sn)
  for s in old['samplers']:
   s=copy.deepcopy(s)
   for k in ['input','output']:
    ac=j['accessors'][s[k]];s[k]=w.arr(access(j,b,s[k]),ac['type'],ac['componentType'],limits='min'in ac)
   A['samplers'].append(s)
  T=np.linspace(0,dur,round(dur*30)+1,dtype=np.float32);ti=w.arr(T,'SCALAR',limits=True);rows=[];offset=[]
  for key,q0 in extra.items():
   if key in d:raise ValueError('unexpected source digit channel')
   A['channels'].append({'sampler':len(A['samplers']),'target':{'node':key[0],'path':key[1]}});A['samplers'].append({'input':ti,'output':w.arr(np.tile(q0,(len(T),1)),'VEC4'),'interpolation':'LINEAR'})
  for tt in T:
   pp,M=posed(d,tt);off=.004-float(pp[bodyidx,1].min());offset.append([0,off,0]);pp[:,1]+=off
   rows.append({'t':float(tt),'body_floor_mm':float(pp[bodyidx,1].min()*1000),'feet_floor_mm':float(pp[footidx,1].min()*1000),'coat_floor_mm':float(pp[coatidx,1].min()*1000)})
  A['channels'].append({'sampler':len(A['samplers']),'target':{'node':71,'path':'translation'}});A['samplers'].append({'input':ti,'output':w.arr(np.array(offset,np.float32),'VEC3'),'interpolation':'LINEAR'});w.j['animations'].append(A)
  report[name]={'source':sn,'source_channels':len(old['channels']),'source_keys_exact':True,'added_static_digit_tracks':len(extra),'duration':dur,'samples':rows};print(name,{k:v for k,v in report[name].items()if k!='samples'},flush=True)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'elysia.glb');(out/'elysia_atlas.png').write_bytes(a.bytes());zz,bb=read_glb((out/'elysia.glb').read_bytes());assert zz['nodes'][1:70]==j['nodes'][1:70] and np.array_equal(access(zz,bb,zz['skins'][0]['inverseBindMatrices']),access(j,b,j['skins'][0]['inverseBindMatrices']))
 receipt={'source_git':SRC,'candidate_git':sha_git((out/'elysia.glb').read_bytes()),'candidate_sha256':hashlib.sha256((out/'elysia.glb').read_bytes()).hexdigest(),'triangles':len(F),'groups':{x:int((tags==x).sum())for x in sorted(set(tags))},'removed_degenerate':bad,'original_69_nodes_rest_IBM_exact':True,'source_hand_triangles':int((tags=='source_hands').sum()),'head_placeholder_only':True,'atlas':2048,'semantic_mask_pixels':a.mask_counts,'gear':'unarmed exact approved source, no fabricated staff','motion':report,'limitations':'Female source rig and all exact source curves retained; body-only ground parent added. Attack is source give gesture provisional support only, not a verified heal. Source unarmed body review only; director owns face/hair and final motions.'}
 (out/'elysia_receipt.json').write_text(json.dumps(receipt,indent=2));np.savez_compressed(out/'elysia_regions.npz',p=p,f=F,tags=tags,bodyidx=bodyidx,footidx=footidx,coatidx=coatidx,handr=handr)
if __name__=='__main__':main()
