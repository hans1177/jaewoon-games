"""Independent priest body/equipment review only. Female archer 75 core rig, pole motion retarget."""
from pathlib import Path
import sys,math,json,copy,io,hashlib
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import distance_transform_edt,binary_erosion
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial.transform import Rotation,Slerp
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R/'references'))
from undead_maker import Mesh,Writer,read_glb,access,unit,global_pos,sha_git
SRC={'priest.png':'81db8679dbff3e1af3e8b9789f74885083b58636','priest_face.png':'c02cdfa6611d0ec42cc093cb0be89ccc99cce72f','priest.webp':'6206986c484e37b0eabfc9affbbe7f51020a6e3f','priest_body_clear_collar.png':'6189c9df5e2c30a13fb73ecb1e41e7bde6e26299','priest_body_side_clear_v2.png':'4f34ca8997c46812822b5e9157a32121bf060978','priest_head_clear_neck.png':'af985cfcd7578ff4001fbc30673a6de6b3e1af34','priest_staff.png':'f1190921c20379b8c14ecf1e0ace440d95decc09','archer.glb':'2bcc656079847ee0f6f33d212360e6318431d838','spear.glb':'b40676112887d1eb881668ca331fb411ec9a3b33'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
def blend(*q):
 q=[(j,w)for j,w in q if w>1e-7];q=sorted(q,key=lambda x:-x[1])[:4];s=sum(w for j,w in q);return ([j for j,w in q]+[0]*4)[:4],([w/s for j,w in q]+[0.]*4)[:4]
class Atlas:
 def __init__(self,j,b):
  self.img=Image.new('RGB',(2048,2048),(44,44,58));self.charts={}
  B=Image.open(io.BytesIO(src('priest_body_side_clear_v2.png'))).convert('RGB');P=Image.open(io.BytesIO(src('priest_staff.png'))).convert('RGB')
  # Separate approved torso and skirt view masks. No source background can interpolate across a packed chart.
  self.add('torso0',B,(218,202,372,382),(0,0,488,510),[(240,206),(265,203),(328,203),(352,207),(370,228),(366,258),(356,293),(348,345),(350,381),(241,381),(242,344),(230,290),(220,259),(220,233)])
  self.add('torso1',B,(700,203,825,385),(494,0,368,510),[(727,206),(770,207),(791,226),(819,252),(822,270),(807,290),(806,337),(808,380),(727,380),(723,330),(713,279),(702,250),(703,225)])
  self.add('torso2',B,(1164,204,1318,383),(868,0,488,510),[(1185,209),(1212,205),(1270,206),(1295,208),(1316,234),(1313,258),(1301,293),(1291,346),(1293,380),(1180,380),(1183,345),(1174,294),(1165,259),(1165,234)])
  self.add('skirt0',B,(173,390,418,729),(0,516,488,770),[(240,391),(351,391),(367,429),(384,489),(397,584),(415,709),(365,727),(315,719),(296,536),(275,719),(225,727),(174,710),(191,588),(205,489),(224,429)])
  self.add('skirt1',B,(661,390,837,729),(494,516,368,770),[(723,392),(805,392),(811,445),(817,547),(825,661),(835,716),(807,727),(661,711),(674,604),(681,527),(697,454)])
  self.add('skirt2',B,(1117,390,1363,729),(868,516,488,770),[(1183,392),(1297,392),(1313,430),(1327,489),(1342,585),(1361,710),(1311,727),(1167,727),(1118,710),(1133,587),(1148,490),(1166,430)])
  # Exact source staff gold and pearl swatches, white sleeves sourced separately from interior.
  self.add('gold',P,(510,520,528,601),(1362,0,337,248));self.add('pearl',P,(508,160,531,181),(1705,0,337,248));self.add('cream',B,(159,362,177,390),(1362,254,337,248));self.add('navy',B,(197,512,217,541),(1705,254,337,248));self.add('leather',B,(241,377,270,391),(1362,508,337,248));self.add('boot',B,(222,857,245,886),(1705,508,337,248));self.add('bone',B,(102,491,116,514),(1362,762,337,248));self.add('staffnavy',P,(509,390,530,449),(1705,762,337,248));self.add('trim',P,(510,515,528,550),(1362,1016,337,264))
  q=j['bufferViews'][j['images'][0]['bufferView']];base=Image.open(io.BytesIO(b[q['byteOffset']:q['byteOffset']+q['byteLength']])).convert('RGB');self.add('base',base,(0,0,*base.size),(0,1292,2048,754))
 def add(self,k,img,box,rect,poly=None):
  a=np.array(img.crop(box))
  if poly:
   m=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(m).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(m),iterations=2);_,i=distance_transform_edt(~mask,return_indices=True);a=a[i[0],i[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.charts[k]=(box,rect)
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.008,.992))/2048,(y+h*np.clip(v,.008,.992))/2048)
 def pixel(self,k,x,y):
  (a,b,c,d),_=self.charts[k];return self.uv(k,(x-a)/(c-a),(y-b)/(d-b))
 def sample(self,k,p):return self.uv(k,.25+.5*((p[0]*2+p[2]+.5)%1),.25+.5*((p[1]*1.7+p[2]+.5)%1))
 def bytes(self):
  b=io.BytesIO();self.img.save(b,format='PNG',optimize=True);return b.getvalue()
def pose_data(j,b,a):
 out=[]
 for c in a['channels']:
  s=a['samplers'][c['sampler']];t=access(j,b,s['input']).ravel();v=access(j,b,s['output']);pa=c['target']['path'];out.append((c['target']['node'],pa,t,v,Slerp(t,Rotation.from_quat(v))if pa=='rotation' and len(t)>1 else None))
 return out
def mats(j,tracks,t):
 tr={}
 for nd,pa,x,v,s in tracks:tr[nd,pa]=(s(np.clip(t,x[0],x[-1])).as_matrix()if s else Rotation.from_quat(v[0]).as_matrix())if pa=='rotation' else np.array([np.interp(t,x,v[:,k])for k in range(3)])
 G={};parents={c:i for i,x in enumerate(j['nodes'])for c in x.get('children',[])}
 for i,n in enumerate(j['nodes']):
  M=np.eye(4);M[:3,:3]=tr.get((i,'rotation'),Rotation.from_quat(n.get('rotation',[0,0,0,1])).as_matrix())*tr.get((i,'scale'),n.get('scale',[1,1,1]));M[:3,3]=tr.get((i,'translation'),n.get('translation',[0,0,0]));G[i]=G[parents[i]]@M if i in parents else M
 return np.stack([G[i]for i in j['skins'][0]['joints']])
class Tagged(Mesh):
 def __init__(self,a):super().__init__(a);self.tags=[]
 def tri(self,*v):super().tri(*v);self.tags.append(self.category)
 def final(self):
  p=np.array(self.p,np.float32);n=np.array(self.n,np.float32);u=np.array(self.uv,np.float32);J=np.array(self.j,np.uint16);W=np.array(self.w,np.float32);f=np.array(self.f,np.uint32);tags=np.array(self.tags)
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>np.where(np.isin(tags,['head_placeholder','hands','pants','boots']),1e-10,2e-8));turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags
def view(n):return 1 if abs(n[0])>abs(n[2])*1.18 else 0 if n[2]>=0 else 2
def make():
 a,ab=read_glb(src('archer.glb'));s,sb=read_glb(src('spear.glb'));q=a['meshes'][0]['primitives'][0];at=q['attributes'];P0=access(a,ab,at['POSITION']);N0=access(a,ab,at['NORMAL']);U0=access(a,ab,at['TEXCOORD_0']);J0=access(a,ab,at['JOINTS_0']);W0=access(a,ab,at['WEIGHTS_0']);F0=access(a,ab,q['indices']).reshape(-1,3);B={a['nodes'][i]['name']:k for k,i in enumerate(a['skins'][0]['joints'][:75])};gp=global_pos(a);pos={a['nodes'][i]['name']:gp[i]for i in a['skins'][0]['joints'][:75]};ib=access(a,ab,a['skins'][0]['inverseBindMatrices'])[:75];m=Tagged(Atlas(a,ab))
 # Archived bow-only joints removed; first 75 rig names/rest/translations exact. Preserve actual female head, hand, boots and pants source geometry/weights.
 j=copy.deepcopy(a);j['skins'][0]['joints']=j['skins'][0]['joints'][:75]
 for n in j['nodes']:
  if 'children'in n:n['children']=[c for c in n['children']if c not in (76,77)]
 j['nodes'][76]={'name':'unused_source_bow_removed_0'};j['nodes'][77]={'name':'unused_source_bow_removed_1'}
 _,wd=np.unique((P0*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F0];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 kept={0,66,4,57,3,56,5,54,7,58,12,59,8,25,29,36,45,27,53}
 # Exact placeholders head/hair and original female hand geometry; no new head art or replacement.
 cache={}
 for i,tri in enumerate(F0):
  k=int(lf[i]);dom=J0[tri][np.arange(3),W0[tri].argmax(1)]
  head=(P0[tri,1].min()>1.71 and all(x==B['head']for x in dom))
  if k not in kept and not head:continue
  if np.any((J0[tri]>=75)&(W0[tri]>0)):continue
  group='head_placeholder'if (head or k in [25,29,36,45,27,53]) else 'hands' if k in [0,66]else 'pants' if k==8 else 'boots'
  m.mark(group);new=[]
  for ii in tri:
   key=int(ii)
   if key not in cache:
    uv=m.a.uv('base',*U0[ii]) if group in ['head_placeholder','hands'] else m.a.sample('navy' if group=='pants' else 'boot',P0[ii]);cache[key]=m.vert(P0[ii],N0[ii],(J0[ii].clip(0,74),W0[ii]),'base',uv)
   new.append(cache[key])
  m.tri(*new)
 # Female fitted torso, cream central front/rear, side navy/gold boundary projected per actual region.
 m.mark('torso');rings=[(1.175,.135,.106,.018),(1.235,.143,.115,.020),(1.31,.141,.113,.024),(1.39,.154,.129,.028),(1.49,.181,.157,.036),(1.57,.187,.155,.035),(1.635,.166,.127,.024),(1.698,.092,.082,.022)]
 rows=[];Ns=28
 for k,(y,rx,rz,zc) in enumerate(rings):
  t=k/(len(rings)-1);ba=blend((B['pelvis'],max(0,1-k/2)),(B['spine_01'],max(0,1-abs(k-2)/2)),(B['spine_02'],max(0,1-abs(k-4)/2)),(B['spine_03'],max(0,(k-4)/3)))
  row=[]
  for i in range(Ns):
   ang=2*math.pi*i/Ns;pt=np.array([rx*math.sin(ang),y,zc+rz*math.cos(ang)]);row.append((pt,unit((math.sin(ang),.055,math.cos(ang))),ba))
  rows.append(row)
 def torso_uv(p,v):
  y=np.interp(p[1],[1.175,1.235,1.31,1.39,1.49,1.57,1.635,1.698],[382,361,334,300,264,236,218,204]);x=296+p[0]*405 if v==0 else 752+p[2]*376 if v==1 else 1240-p[0]*405;return m.a.pixel('torso'+str(v),x,y)
 for k in range(len(rows)-1):
  for i in range(Ns):
   q=[rows[k][i],rows[k][(i+1)%Ns],rows[k+1][(i+1)%Ns],rows[k+1][i]];v=view(np.mean([n for p,n,ba in q],0));m.quad(*[m.vert(p,n,ba,'cream',torso_uv(p,v))for p,n,ba in q])
 # Actual collar opening: closed thick collar wall, no cap filling neck opening; exposed neck extends below collar.
 m.mark('neck');m.tube([(0,1.646,.023),(0,1.695,.022),(0,1.748,.016),(0,1.793,.014)],[.057,.052,.051,.054],[B['spine_03'],B['neck_01'],B['neck_01'],B['head']],'bone',20,.90)
 m.mark('collar');m.weighted_collar([(1.674,0,.022,.085,.079,0.,.008),(1.713,0,.019,.071,.070,.55,.004),(1.755,0,.016,.065,.064,1.,.002)],B['spine_03'],B['neck_01'],'navy',24,.010)
 for yy,rx,rz in [(1.676,.085,.079),(1.755,.065,.064)]:
  rr=[(rx*math.sin(t),yy,.018+rz*math.cos(t))for t in np.linspace(0,2*math.pi,37)];m.tube(rr,[.0048]*len(rr),B['neck_01'],'gold',5)
 # White source sleeves connected continuous tapered rings with graded elbow/wrist weights, navy/gold cuffs.
 for sg,side in [(-1,'r'),(1,'l')]:
  A=pos['upperarm_'+side];E=pos['lowerarm_'+side];H=pos['hand_'+side];U=B['upperarm_'+side];L=B['lowerarm_'+side];HB=B['hand_'+side];m.mark('sleeve')
  pts=[A-(E-A)*.08,A+(E-A)*.15,A+(E-A)*.45,A+(E-A)*.77,E,E+(H-E)*.22,E+(H-E)*.48,E+(H-E)*.70,E+(H-E)*.90,H]
  m.tube(pts,[.080,.092,.079,.063,.060,.063,.055,.045,.040,.037],[U,U,U,blend((U,.75),(L,.25)),blend((U,.45),(L,.55)),L,L,L,blend((L,.8),(HB,.2)),HB],'cream',16,1.02)
  m.mark('cuff');D=unit(H-E);m.tube([H-D*.075,H-D*.015],[.044,.043],L,'navy',20)
  for t in [.074,.016]:pt=H-D*t;m.tube([pt-D*.005,pt+D*.005],[.046,.046],L,'gold',16)
 # Belt with actual solid buckle and smooth ring.
 m.mark('belt');m.loft([(1.202,0,.021,.146,.118),(1.218,0,.021,.153,.122),(1.256,0,.021,.153,.122),(1.270,0,.021,.146,.118)],B['pelvis'],'leather',24)
 m.panel([(-.041,1.213,.151),(.041,1.213,.151),(.041,1.261,.151),(-.041,1.261,.151)],B['pelvis'],'leather','gold',.009,(0,0,1),.2)
 # 360-degree thick skirt with connected front/rear side seam; slit only below 0.98.
 m.mark('skirt');sk=[(1.24,.146,.120,.017,0),(1.17,.163,.132,.017,0),(1.08,.197,.158,.016,0),(1.00,.224,.179,.016,0),(.94,.243,.208,.018,.012),(.85,.265,.225,.018,.047),(.74,.281,.231,.018,.087),(.63,.300,.238,.018,.125),(.52,.310,.246,.018,.158)]
 N=28;outer=[];inner=[]
 for k,(y,rx,rz,zc,gap) in enumerate(sk):
  t=k/(len(sk)-1);rows2=[[],[]]
  for i in range(N+1):
   ang=gap+(2*math.pi-2*gap)*i/N;nx=math.sin(ang);nz=math.cos(ang);sg='l'if nx>=0 else 'r';tab='tab_f_3'if nz>=0 else 'tab_b_3';ba=blend((B['pelvis'],1-t),(B['thigh_'+sg],t*.62),(B['calf_'+sg],t*.16),(B[tab],t*.22));x=rx*nx;z=zc+rz*nz;pp=np.array([x,y+.012*math.cos(ang*3)*t,z]);n=unit((nx,.08,nz))
   rows2[0].append((pp,n,ba));rows2[1].append((pp-n*.013,-n,ba))
  outer.append(rows2[0]);inner.append(rows2[1])
 def su(p,v):
  y=np.interp(p[1],[.50,.63,.74,.85,.94,1.0,1.08,1.17,1.24],[727,670,612,548,500,464,425,402,391]);x=296+p[0]*380 if v==0 else 751+p[2]*320 if v==1 else 1240-p[0]*380
  return m.a.pixel('skirt'+str(v),x,y)
 for k in range(len(sk)-1):
  for i in range(N):
   q=[outer[k][i],outer[k][i+1],outer[k+1][i+1],outer[k+1][i]];v=view(np.mean([n for p,n,ba in q],0));m.quad(*[m.vert(p,n,ba,'navy',su(p,v))for p,n,ba in q]);q=[inner[k][i+1],inner[k][i],inner[k+1][i],inner[k+1][i+1]];m.quad(*[m.vert(p,n,ba,'navy')for p,n,ba in q])
  if k>=3:
   for i in [0,N]:
    q=[outer[k][i],inner[k][i],inner[k+1][i],outer[k+1][i]];m.quad(*[m.vert(p,n,ba,'gold')for p,n,ba in q])
 for k in [0,len(sk)-1]:
  for i in range(N):
   q=[outer[k][i],outer[k][i+1],inner[k][i+1],inner[k][i]];m.quad(*[m.vert(p,n,ba,'gold' if k else 'navy')for p,n,ba in q])
 # Source gold edges at hem and true slit, narrow 3D cord follows identical skin weights.
 hem=outer[-1];m.tube([p for p,n,ba in hem],[.005]*len(hem),[ba for p,n,ba in hem],'gold',5)
 for i in [0,N]:
  ss=[outer[k][i]for k in range(3,len(sk))];m.tube([p for p,n,ba in ss],[.0048]*len(ss),[ba for p,n,ba in ss],'gold',5)
 # Source pole rotation keys unchanged, translation retarget only pelvis. Source female core rest identity.
 names=['idle','walk','run','attack','block','hit','death'];tracks={};motion=[]
 ratio=a['nodes'][2]['translation'][1]/s['nodes'][2]['translation'][1]
 for am in s['animations']:
  if am['name']not in names:continue
  data=[]
  for nd,pa,t,v,sl in pose_data(s,sb,am):
   if nd>75:continue
   if pa=='translation':v=(v-np.asarray(s['nodes'][nd].get('translation',[0,0,0])))*ratio+np.asarray(a['nodes'][nd].get('translation',[0,0,0]))
   data.append((nd,pa,t,v,Slerp(t,Rotation.from_quat(v))if pa=='rotation'and len(t)>1 else None))
  tracks[am['name']]=data
 # Staff attaches to actual right-grip center; upright source-pole idle basis. Gold shaft, open solar ring, 12 rays, pearl.
 H=B['hand_r'];IB=ib.reshape(-1,4,4).transpose(0,2,1);M=mats(j,tracks['idle'],0)@IB;A=M[H,:3,:3];D=unit(np.linalg.inv(A)@np.array([0,1,0]));X=unit(np.linalg.inv(A)@np.array([1,0,0]));Z=unit(np.cross(X,D));X=unit(np.cross(D,Z))
 C=(pos['index_01_r']+pos['pinky_01_r'])*.5;ax=unit(pos['pinky_01_r']-pos['index_01_r']);fw=unit(C-pos['hand_r']);fw=unit(fw-ax*(fw@ax));C=C+unit(np.cross(ax,fw))*.010
 def Q(x,y,z):return C+X*x+D*y+Z*z
 m.mark('staff');bottom=-.64;center=1.04;radius=.157;top=1.30;levels=np.linspace(bottom,center-radius,23);m.tube([Q(0,y,0)for y in levels],[.022]*len(levels),H,'gold',12)
 for y,r in [(bottom,.030),(bottom+.10,.031),(-.16,.026),(.25,.025),(.52,.028),(.76,.038),(.85,.027)]:m.tube([Q(0,y-.022,0),Q(0,y+.022,0)],[r,r],H,'gold',12)
 m.tube([Q(0,-.09,0),Q(0,.14,0)],[.024,.024],H,'staffnavy',14)
 ring=[Q(radius*math.sin(t),center+radius*math.cos(t),0)for t in np.linspace(0,2*math.pi,37)];m.tube(ring,[.018]*len(ring),H,'gold',7)
 for i in range(12):
  t=i*math.pi/6;u=X*math.sin(t)+D*math.cos(t);ctr=Q(0,center,0);end=ctr+u*(.255 if i%3==0 else .204);start=ctr+u*.14;m.tube([start,start+u*.032,end],[.019,.021,.0018],H,'gold',6,.7)
 for i in range(4):
  t=i*math.pi/2;u=X*math.sin(t)+D*math.cos(t);ctr=Q(0,center,0);m.tube([ctr,ctr+u*.12,ctr+u*.15],[.025,.016,.008],H,'gold',6)
 m.ellipsoid(Q(0,center,0),(.049,.049,.049),H,'pearl',12,8)
 p,n,uv,J,W,f,tags=m.final();assert len(f)<=16000,len(f);assert J.max()<75
 print('TRI',len(f),{k:int((tags==k).sum())for k in set(tags)},flush=True)
 z={k:copy.deepcopy(j[k])for k in ('asset','scene','scenes','nodes','skins')};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[]);w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(ib,'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'priest_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'priest_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'priest_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.0,'roughnessFactor':.78}}]
 for name,tr in tracks.items():
  am={'name':name,'channels':[],'samplers':[]}
  for nd,pa,t,v,sl in tr:
   typ='VEC4'if pa=='rotation'else 'VEC3';am['samplers'].append({'input':w.arr(t,'SCALAR',limits=True),'output':w.arr(v,typ),'interpolation':'LINEAR'});am['channels'].append({'sampler':len(am['samplers'])-1,'target':{'node':nd,'path':pa}})
  w.j['animations'].append(am)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'priest.glb');raw=(out/'priest.glb').read_bytes();receipt={'source_git':SRC,'blob':sha_git(raw),'sha256':hashlib.sha256(raw).hexdigest(),'triangles':len(f),'groups':{k:int((tags==k).sum())for k in set(tags)},'bones':75,'atlas':[2048,2048],'female_source_archer_75_core_IBM_exact':True,'excluded_source_bow_only_joints':['bow_str','bow_arrow'],'head_placeholder':'existing female archer head mesh and original atlas; no new head, no long ponytail','skirt':'360 degree thick closed shell, front slit starts 0.94m and extends to hem, 13mm cloth thickness, graded pelvis thigh calf and tabard weights','collar':'open 10mm collar wall, neck extends to 1.646m below collar','motion_origin':'source main spear core rotations exact; translation relative rest scaled by female pelvis height ratio; no advanced magic gesture','pelvis_translation_ratio':ratio,'source_clip_names':names,'grip_rest':C.tolist()}
 h=np.c_[p,np.ones(len(p))];boots=np.unique(f[tags=='boots']);sole=boots[p[boots,1]<.025];staff=np.unique(f[tags=='staff']);hands=np.unique(f[tags=='hands']);rh=hands[p[hands,0]<0];skirt=np.unique(f[tags=='skirt']);pants=np.unique(f[tags=='pants']);body=np.setdiff1d(np.arange(len(p)),np.r_[staff,hands]);gripidx=staff[np.abs((p[staff]-C)@D)<.14];reports={}
 for name,tr in tracks.items():
  T=max(float(t[-1])for _,_,t,_,_ in tr);rows=[]
  for t in np.linspace(0,T,61):
   M=mats(j,tr,t)@IB;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];rows.append({'time':float(t),'sole_floor_mm':float(pp[sole,1].min()*1000),'staff_floor_mm':float(pp[staff,1].min()*1000),'skirt_floor_mm':float(pp[skirt,1].min()*1000),'skirt_pants_nearest_mm':float(cKDTree(pp[pants]).query(pp[skirt])[0].min()*1000),'staff_body_nearest_mm':float(cKDTree(pp[body]).query(pp[staff])[0].min()*1000),'grip_hand_nearest_mm':float(cKDTree(pp[rh]).query(pp[gripidx])[0].min()*1000)})
  reports[name]={'duration':T,'rows':rows,'min_sole_floor_mm':min(x['sole_floor_mm']for x in rows),'min_staff_floor_mm':min(x['staff_floor_mm']for x in rows),'min_skirt_floor_mm':min(x['skirt_floor_mm']for x in rows),'min_staff_body_nearest_mm':min(x['staff_body_nearest_mm']for x in rows),'max_grip_nearest_mm':max(x['grip_hand_nearest_mm']for x in rows)}
 receipt['motion']=reports;receipt['measurement_limit']='nearest vertex distance proxy, not signed collision';(out/'priest_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items()if k!='motion'},indent=2),flush=True);print({k:{kk:vv for kk,vv in v.items()if kk!='rows'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
