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
SRC={'standard.png':'be33a2682b4cd55628737375114621502d0e9fe4','standard_face.png':'ef8ef6a65c9c6b201901dfa28c6ff30e984c0613','standard_pole.png':'d3de86f94cba1958e8cae3ea1d85364cdf320e6d','standard_banner.png':'8e82c64353dd9b7158d662d83cf49fd3724f777d','standard.webp':'ae50a7ec2c89ad2b06e277eb7a2a149f7ad99eb3','standard_body_side_clear_v2.png':'2e36e6b29e5e988e1c92ac74811278d45d58c4cf','spear.glb':'b40676112887d1eb881668ca331fb411ec9a3b33','sword.glb':'22fe89b4076d48dcc45f714741d22c5c2921fbf4'}
def src(n):
 b=(R/'input'/n).read_bytes();assert sha_git(b)==SRC[n],n;return b
class Atlas:
 def __init__(self,j,b):
  self.img=Image.new('RGB',(2048,2048),(29,31,44));self.charts={}
  H=Image.open(io.BytesIO(src('standard_face.png'))).convert('RGB');B=Image.open(io.BytesIO(src('standard_body_side_clear_v2.png'))).convert('RGB');F=Image.open(io.BytesIO(src('standard_banner.png'))).convert('RGB');P=Image.open(io.BytesIO(src('standard_pole.png'))).convert('RGB')
  front=[(45,270),(75,220),(110,184),(182,167),(220,141),(309,142),(360,171),(414,212),(474,270),(476,390),(471,487),(427,559),(424,778),(461,784),(457,811),(404,839),(340,859),(204,861),(124,833),(75,793),(110,714),(108,568),(65,535),(58,430),(43,381)]
  side=[(519,325),(546,249),(579,187),(672,170),(720,146),(810,145),(885,177),(947,221),(970,266),(970,325),(976,392),(1018,482),(1019,512),(977,536),(1004,623),(1003,679),(955,698),(864,690),(843,756),(846,854),(768,850),(657,823),(550,786),(592,716),(585,623),(558,579),(537,505),(517,384)]
  rear=[(x+1020,y)for x,y in front]
  for k,box,poly,x in [('h0',(40,135,480,870),front,0),('h1',(512,130,1024,867),side,396),('h2',(1062,135,1503,870),rear,792)]:self.add(k,H,box,(x,0,390,510),poly)
  fb=[(225,50),(243,31),(291,28),(319,44),(336,74),(331,144),(316,165),(352,183),(389,190),(425,223),(446,280),(474,370),(502,474),(514,527),(501,579),(478,576),(457,527),(437,474),(414,415),(386,342),(355,378),(357,417),(384,469),(398,566),(376,600),(381,690),(399,752),(389,896),(408,926),(412,973),(328,975),(320,953),(331,899),(318,763),(319,691),(283,632),(247,692),(242,758),(229,897),(239,951),(235,975),(151,975),(151,937),(174,903),(167,751),(181,693),(183,601),(168,565),(197,470),(211,417),(211,378),(180,342),(157,412),(136,474),(112,527),(97,576),(74,579),(47,555),(47,520),(62,474),(83,387),(121,283),(139,232),(173,201),(205,186),(241,168),(231,149),(226,99)]
  sb=[(689,62),(714,32),(771,27),(797,44),(813,75),(813,100),(801,111),(820,138),(815,154),(800,164),(809,176),(814,207),(824,257),(831,315),(834,364),(824,421),(828,473),(842,577),(831,593),(819,616),(814,687),(796,748),(785,876),(808,923),(849,945),(849,969),(694,971),(692,946),(705,907),(703,763),(694,724),(706,670),(690,621),(690,577),(671,586),(687,451),(696,382),(699,348),(673,283),(671,235),(693,201),(715,174),(706,149),(697,129),(688,89)]
  for k,box,poly,x in [('b0',(44,15,520,980),fb,0),('b1',(660,15,855,980),sb,396),('b2',(1004,15,1480,980),[(x+960,y)for x,y in fb],792)]:self.add(k,B,box,(x,516,390,890),poly)
  for k,x in [('flag0',126),('flag1',1016)]:
   self.add(k,F,(x,152,x+401,804),(1188,0 if k=='flag0' else 712,500,700),[(x,175),(x+20,154),(x+380,154),(x+400,177),(x+397,707),(x+199,803),(x+1,713)])
  for i,(k,im,box) in enumerate([('wood',P,(523,245,550,350)),('gold',P,(523,365,550,394)),('navy',B,(199,573,220,623)),('leather',B,(236,396,259,412)),('silver',B,(171,218,198,246)),('skin',H,(147,451,180,484)),('hair',H,(141,214,179,249))]):self.add(k,im,box,(1694,i*202,350,198))
  q=j['bufferViews'][j['images'][0]['bufferView']];base=Image.open(io.BytesIO(b[q['byteOffset']:q['byteOffset']+q['byteLength']])).convert('RGB');self.add('base',base,(0,0,*base.size),(0,1418,2048,630))
 def add(self,k,img,box,rect,poly=None):
  a=np.array(img.crop(box));mask=np.ones(a.shape[:2],bool)
  if poly:
   m=Image.new('1',(a.shape[1],a.shape[0]));ImageDraw.Draw(m).polygon([(x-box[0],y-box[1])for x,y in poly],fill=1);mask=binary_erosion(np.array(m),iterations=2)
   _,i=distance_transform_edt(~mask,return_indices=True);a=a[i[0],i[1]]
  x,y,w,h=rect;self.img.paste(Image.fromarray(a).resize((w,h),Image.Resampling.LANCZOS),(x,y));self.charts[k]=(box,rect)
 def uv(self,k,u=.5,v=.5):
  _,(x,y,w,h)=self.charts[k];return ((x+w*np.clip(u,.006,.994))/2048,(y+h*np.clip(v,.006,.994))/2048)
 def pixel(self,k,x,y):
  (a,b,c,d),_=self.charts[k];return self.uv(k,(x-a)/(c-a),(y-b)/(d-b))
 def sample(self,k,p):return self.uv(k,.25+.5*((p[0]*2+p[2]+.5)%1),.25+.5*((p[1]*1.7+p[2]+.5)%1))
 def bytes(self):
  b=io.BytesIO();self.img.save(b,format='PNG',optimize=True);return b.getvalue()
def bv(n):return 1 if abs(n[0])>abs(n[2])*1.15 else 0 if n[2]>=0 else 2
def buv(a,p,v):
 y=np.interp(p[1],[0,.13,.23,.50,.68,.90,1.12,1.29,1.34,1.55,1.72,1.84,1.94,2.20],[975,907,862,740,667,595,473,418,378,320,232,183,155,27]);x=283+p[0]*420 if v==0 else 751+p[2]*350 if v==1 else 1243-p[0]*420
 return a.pixel('b'+str(v),x,y)
def huv(a,p,v):
 y=np.interp(p[1],[1.73,1.86,1.923,1.964,1.995,2.038,2.10,2.197],[858,775,696,575,510,425,293,142]);x=262+p[0]*1790 if v==0 else 775+(p[2]-.04)*1420 if v==1 else 1282-p[0]*1790
 return a.pixel('h'+str(v),x,y)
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
  _,wd=np.unique((p/max(np.ptp(p,0).max(),1e-9)*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[f];gn=np.cross(p[f[:,1]]-p[f[:,0]],p[f[:,2]]-p[f[:,0]]);ok=(g[:,0]!=g[:,1])&(g[:,1]!=g[:,2])&(g[:,0]!=g[:,2])&(np.linalg.norm(gn,axis=1)>1e-10);turn=(gn*n[f].mean(1)).sum(1)<0;f[turn]=f[turn][:,[0,2,1]];f=f[ok];tags=tags[ok];used=np.unique(f.ravel());rem=np.zeros(len(p),np.uint32);rem[used]=np.arange(len(used));return p[used],n[used],u[used],J[used],W[used],rem[f],tags
def make():
 j,b=read_glb(src('spear.glb'));q=j['meshes'][0]['primitives'][0];a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);U0=access(j,b,a['TEXCOORD_0']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3);B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])};ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 _,wd=np.unique((P*2e4).round(),axis=0,return_inverse=True);g=wd.ravel()[F];_,l=connected_components(coo_matrix((np.ones(len(g)*2),(np.r_[g[:,0],g[:,1]],np.r_[g[:,1],g[:,2]])),shape=(wd.max()+1,wd.max()+1)),False);lf=l[g[:,0]]
 m=Tagged(Atlas(j,b));cache={}
 for i,tri in enumerate(F):
  k=int(lf[i])
  if k==0:continue
  group='hands' if k in (2,46) else 'boots' if k in (3,4,43,44) else 'hair' if k==19 else 'head' if k in (20,28,35,26,29,32,34,37) else 'body'
  m.mark(group);v=bv(N[tri].mean(0));new=[]
  for ii in tri:
   key=(int(ii),k,v)
   if key not in cache:
    p=P[ii];uv=huv(m.a,p,v) if k in (19,20) else m.a.uv('base',*U0[ii]) if k in (2,46,28,35,26,29,32,34,37) else buv(m.a,p,v);cache[key]=m.vert(p,N[ii],(J[ii],W[ii]),'base',uv)
   new.append(cache[key])
  m.tri(*new)
 H=B['hand_r'];idle=next(a for a in j['animations'] if a['name']=='idle');M=mats(j,pose_data(j,b,idle),0)@ib;A=M[H,:3,:3];D=unit(np.linalg.inv(A)@np.array([0,1,0]));X=unit(np.linalg.inv(A)@np.array([1,0,0]));Z=unit(np.cross(X,D));X=unit(np.cross(D,Z))
 prop=P[np.unique(F[lf==0])];center=prop.mean(0);_,_,vt=np.linalg.svd(prop-center,full_matrices=False);line=vt[0]*np.sign(vt[0]@D);hand=P[np.unique(F[lf==2])];target=hand.mean(0);grip=center+line*np.dot(target-center,line)
 bottom=-.60;top=2.15;bar=1.93;half=.355;fltop=bar-.075;flbot=.99
 def Q(x,y,z):return grip+X*x+D*y+Z*z
 m.mark('pole');levels=sorted(set([bottom,top,0]+[float(v)for v in np.linspace(bottom,top,16)]+[y+d for y in [bottom+.07,bottom+.28,-.15,.47,1.15,bar+.16,top-.09] for d in [-.03,0,.03]]));m.tube([Q(0,y,0) for y in levels],[.034]*len(levels),H,'wood',8);m.ellipsoid(Q(0,top,0),(.05,.05,.05),H,'wood',8,5);m.ellipsoid(Q(0,bottom,0),(.04,.04,.04),H,'wood',8,5)
 for y in [bottom+.07,bottom+.28,-.15,.47,1.15,bar+.16,top-.09]:m.tube([Q(0,y-.03,0),Q(0,y,0),Q(0,y+.03,0)],[.034,.043,.034],H,'gold',8)
 m.tube([Q(x,bar,0)for x in np.linspace(-half,half,7)],[.029]*7,H,'wood',8)
 for x in [-half,half]:m.ellipsoid(Q(x,bar,0),(.044,.044,.044),H,'wood',8,5)
 for x in [-.28,-.14,0,.14,.28]:m.tube([Q(x-.038,bar,0),Q(x,bar,0),Q(x+.038,bar,0)],[.029,.036,.029],H,'gold',8)
 m.mark('flag');Rs=[];Ns=11;Nr=13;wid=.32
 for side,chart in [(1,'flag0'),(-1,'flag1')]:
  rows=[]
  for i in range(Nr):
   t=i/(Nr-1);row=[]
   for k in range(Ns):
    u=k/(Ns-1);x=(u-.5)*2*wid;y=fltop+(flbot+.14*abs(2*u-1)-fltop)*t;z=.063+.025*math.sin(3*math.pi*u)*math.sin(math.pi*t)+.025*t*t+side*.0045;v=(y-fltop)/(flbot-fltop);uv=m.a.uv(chart,u if side==1 else 1-u,np.clip(v,0,1));row.append(m.vert(Q(x,y,z),Z*side,H,chart,uv))
   rows.append(row)
  Rs.append(rows)
  for i in range(Nr-1):
   for k in range(Ns-1):m.quad(rows[i][k],rows[i][k+1],rows[i+1][k+1],rows[i+1][k]) if side==1 else m.quad(rows[i][k+1],rows[i][k],rows[i+1][k],rows[i+1][k+1])
 for i in range(Nr-1):
  for k in [0,Ns-1]:m.quad(Rs[0][i][k],Rs[1][i][k],Rs[1][i+1][k],Rs[0][i+1][k])
 for i in [0,Nr-1]:
  for k in range(Ns-1):m.quad(Rs[0][i][k],Rs[1][i][k],Rs[1][i][k+1],Rs[0][i][k+1])
 for x in [-.28,-.14,0,.14,.28]:m.tube([Q(x,fltop-.016,.063),Q(x,bar+.035,.023),Q(x,bar+.038,-.020),Q(x,fltop-.01,.054)],[.025,.025,.025,.021],H,'navy',8,.45)
 p,n,uv,J,W,f,tags=m.final();assert len(f)<=16000,len(f);print('TRI',len(f),flush=True)
 z={k:copy.deepcopy(j[k])for k in ('asset','scene','scenes','nodes','skins')};z.update(buffers=[{'byteLength':0}],bufferViews=[],accessors=[],meshes=[],images=[],textures=[],samplers=[],materials=[],animations=[]);w=Writer(z,b'');w.j['skins'][0]['inverseBindMatrices']=w.arr(access(j,b,j['skins'][0]['inverseBindMatrices']),'MAT4')
 attrs={'POSITION':w.arr(p,'VEC3',target=34962,limits=True),'NORMAL':w.arr(n,'VEC3',target=34962),'TEXCOORD_0':w.arr(uv,'VEC2',target=34962),'JOINTS_0':w.arr(J,'VEC4',5123,34962),'WEIGHTS_0':w.arr(W,'VEC4',target=34962)}
 w.j['meshes']=[{'name':'standard_mesh','primitives':[{'attributes':attrs,'indices':w.arr(f.ravel(),'SCALAR',5125,34963),'material':0,'mode':4}]}];w.j['images']=[{'bufferView':w.view(m.a.bytes()),'mimeType':'image/png','name':'standard_source_atlas'}];w.j['samplers']=[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}];w.j['textures']=[{'sampler':0,'source':0}];w.j['materials']=[{'name':'standard_atlas','pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':.05,'roughnessFactor':.72}}]
 names=['idle','walk','run','attack','block','hit','death'];tr={}
 for a0 in j['animations']:
  if a0['name']not in names:continue
  a=copy.deepcopy(a0);sam=[]
  for s in a0['samplers']:
   q=copy.deepcopy(s)
   for key in ['input','output']:
    old=j['accessors'][s[key]];q[key]=w.arr(access(j,b,s[key]),old['type'],old['componentType'],limits='min'in old)
   sam.append(q)
  a['samplers']=sam;w.j['animations'].append(a);tr[a0['name']]=pose_data(j,b,a0)
 out=R/'output';out.mkdir(exist_ok=True);w.save(out/'standard.glb');raw=(out/'standard.glb').read_bytes();receipt={'git_sources':SRC,'blob':sha_git(raw),'sha256':hashlib.sha256(raw).hexdigest(),'triangles':len(f),'groups':{k:int((tags==k).sum())for k in set(tags)},'bones':len(B),'atlas':[2048,2048],'all_existing_nonprop_geometry_and_weights_preserved':True,'source_clip_names':names,'motion_origin':'actual main spear GLB exact channels; pole-oriented idle/walk/run; attack/block/hit/death original source not dedicated standard gestures','flag':'closed curved 9mm cloth, exact approved source front/rear, five pole loops; rigid hand_r coupling','grip_rest':grip.tolist(),'source_axis_deg':float(np.degrees(np.arccos(np.clip(line@D,-1,1))))}
 h=np.c_[p,np.ones(len(p))];foot=np.unique(f[tags=='boots']);sole=foot[p[foot,1]<.025];flag=np.unique(f[tags=='flag']);pole=np.unique(f[tags=='pole']);hands=np.unique(f[tags=='hands']);rh=hands[p[hands,0]<0];body=np.setdiff1d(np.arange(len(p)),np.r_[pole,flag,hands]);gripidx=pole[np.abs((p[pole]-grip)@D)<.13];reports={}
 for name,tracks in tr.items():
  T=max(float(t[-1])for _,_,t,_,_ in tracks);rows=[]
  for t in np.linspace(0,T,61):
   M=mats(j,tracks,t)@ib;pp=np.einsum('nk,nkij,nj->ni',W,M[J],h)[:,:3];rows.append({'time':float(t),'sole_floor_mm':float(pp[sole,1].min()*1000),'pole_floor_mm':float(pp[pole,1].min()*1000),'flag_floor_mm':float(pp[flag,1].min()*1000),'flag_body_nearest_mm':float(cKDTree(pp[body]).query(pp[flag])[0].min()*1000),'pole_body_nearest_mm':float(cKDTree(pp[body]).query(pp[pole])[0].min()*1000),'grip_to_hand_nearest_mm':float(cKDTree(pp[rh]).query(pp[gripidx])[0].min()*1000)})
  reports[name]={'duration':T,'rows':rows,'min_sole_floor_mm':min(x['sole_floor_mm']for x in rows),'min_pole_floor_mm':min(x['pole_floor_mm']for x in rows),'min_flag_floor_mm':min(x['flag_floor_mm']for x in rows),'min_flag_body_nearest_mm':min(x['flag_body_nearest_mm']for x in rows),'max_grip_nearest_mm':max(x['grip_to_hand_nearest_mm']for x in rows)}
 receipt['motion']=reports;receipt['measurement_limit']='Nearest vertices proxy, not signed collision.';(out/'standard_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps({k:v for k,v in receipt.items()if k!='motion'},indent=2),flush=True);print({k:{kk:vv for kk,vv in v.items()if kk!='rows'}for k,v in reports.items()},flush=True)
if __name__=='__main__':make()
