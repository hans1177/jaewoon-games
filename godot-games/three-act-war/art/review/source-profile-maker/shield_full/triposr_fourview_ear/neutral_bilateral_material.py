"""Conservative chart-owned texture footprint repair on exact visible-source face, review only."""
import sys,pathlib,struct,json,hashlib,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion,distance_transform_edt,map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,primary,opposite,supp,cov,coverage_file,out=map(pathlib.Path,sys.argv[1:9]);assert sha(supp)=='39f119d1961cde584f9c24c909e821ebe6641d6988c5febbb32029ddaeb12762';assert sha(cov)=='9bad2c712adda8e4e7687dc7a8b9ab7a2f97c175b4fb323da150e350a2ce6e53';assert sha(coverage_file)=='78578ce492b833d9ca2e6f0e9eeeb6b6508bddfdd6b66ea142c5c8a4c21ee8ec'
assert sha(base)=='75e89974bb35508240930b1388c6def89e50955ebe8af44305b4b95cb33911b8'
assert sha(raw)=='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
assert sha(primary)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert sha(opposite)=='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
assert not out.exists()
def glb(p):
 b=p.read_bytes();l,_=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+l]);n,k=struct.unpack_from('<II',b,20+l);assert k==0x004e4942;return j,b[28+l:28+l+n]
def acc(j,b,k):
 a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];dt={5121:'u1',5125:'<u4',5126:'<f4'}[a['componentType']];d={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*d,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,d)
j,b=glb(base);rj,rb=glb(raw);Q=acc(j,b,0);Nq=acc(j,b,1);UV=acc(j,b,2);Fi=acc(j,b,3).reshape(-1,3)
P0=acc(rj,rb,1);F=acc(rj,rb,0).reshape(-1,3);C=acc(rj,rb,2)[:,:3].astype(np.float32)/255
xref=np.full(len(Q),-1,np.int32);xref[Fi.ravel()]=F.ravel();used=xref>=0
P=P0.copy();P[xref[used]]=Q[used];N=np.zeros_like(P0);N[xref[used]]=Nq[used];assert np.array_equal(P[F],Q[Fi]) and np.array_equal(N[xref[used]],Nq[used])
assert len(F)==147298

iv=j['bufferViews'][j['images'][0]['bufferView']];off=iv['byteOffset'];atlas=np.array(Image.open(io.BytesIO(b[off:off+iv['byteLength']])).convert('RGB'));assert atlas.shape==(4096,4096,3)
def raster(tag,xy,z,f,w,h):
 p=pathlib.Path(tag+'.ras');o=p.with_suffix('.out');p.write_bytes(b'RAS1'+struct.pack('<4I',w,h,len(xy),len(f))+np.asarray(xy,'<f4').tobytes()+np.asarray(z,'<f4').tobytes()+np.asarray(f,'<u4').tobytes());msg=subprocess.check_output(['./raster',str(p),str(o)],text=True).strip();print(msg,flush=True);nb=w*h
 return np.memmap(o,dtype='<i4',mode='r',shape=(h,w),offset=0),np.memmap(o,dtype='<f4',mode='r',shape=(h,w,2),offset=nb*4),np.memmap(o,dtype='<f4',mode='r',shape=(h,w),offset=nb*12),int(msg.split('overlapping_hits=')[1])
A=np.array(Image.open(primary).convert('RGB'));B=np.array(Image.open(opposite).convert('RGB'));views=[]
def poly(shape,pts):
 h,w=shape;im=Image.new('1',(w,h));ImageDraw.Draw(im).polygon(pts,fill=1);return np.array(im,dtype=bool)
for k in range(4):
 a=A[:,k*724:(k+1)*724] if k<3 else B;h,w=a.shape[:2];z=a.astype(np.int16);gray=(z.max(2)-z.min(2)<18)&(z.mean(2)>100)&(z.mean(2)<200)
 l,_=label(gray);edge=set(np.r_[l[0],l[-1],l[:,0],l[:,-1]])-{0};m=binary_fill_holes(~np.isin(l,list(edge)));l,_=label(m);cnt=np.bincount(l.ravel());cnt[0]=0;m=l==cnt.argmax();yy,xx=np.where(m);bb=[xx.min(),yy.min(),xx.max(),yy.max()]
 valid=binary_erosion(m,iterations=2)
 if k==1:
  valid&=~poly((h,w),[(434,202),(560,204),(567,310),(449,318),(424,280)])
  valid&=~poly((h,w),[(496,398),(577,398),(573,440),(495,440)])
 if k==3:
  valid&=~poly((h,w),[(320,340),(498,340),(513,485),(375,500),(324,457)])
  valid&=~poly((h,w),[(297,624),(395,623),(410,680),(296,688)])
 views.append({'rgb':a,'mask':m,'valid':valid,'bounds':bb,'width':w,'height':h})
ge=np.array([[.2583197355270386,-.07847058773040771,.09894120693206787],[.25539636611938477,.11941182613372803,.09894120693206787]])
xeye=ge[:,0].mean();zeye=ge[:,2].mean();mn=P0.min(0);mx=P0.max(0);dirs=np.array([[1,0,0],[0,-1,0],[-1,0,0],[0,1,0]],np.float32)
def project(pos,k):
 bb=views[k]['bounds'];v=np.interp(pos[:,2],[mn[2],zeye,mx[2]],[bb[3],292.25,bb[1]])
 if k==0:u=np.interp(pos[:,1],[mn[1],ge[0,1],ge[1,1],mx[1]],[bb[0],313,450,bb[2]]);d=pos[:,0]
 elif k==1:u=np.interp(pos[:,0],[mn[0],xeye,mx[0]],[bb[0],496,bb[2]]);d=-pos[:,1]
 elif k==2:u=np.interp(-pos[:,1],[-mx[1],-mn[1]],[bb[0],bb[2]]);d=-pos[:,0]
 else:
  u=np.interp(-pos[:,0],[-mx[0],-xeye,-.011703312397,-mn[0]],[bb[0],407,712,bb[2]])
  v=np.interp(pos[:,2],[mn[2],.023882389069,zeye,mx[2]],[bb[3],524,457,bb[1]]);d=pos[:,1]
 return np.column_stack([u,v]),d
for k,v in enumerate(views):
 xy,z=project(P,k);rid,_,dep,_=raster('source-coverage-'+str(k),xy,z,F,v['width'],v['height']);v['hit']=rid>=0;v['depth']=dep
def srgb(v):v=np.clip(v,0,1);return np.where(v<=.0031308,v*12.92,1.055*v**(1/2.4)-.055)
def linear(v):v=np.clip(v,0,1);return np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)

from scipy.spatial import Delaunay
from scipy.ndimage import binary_dilation,binary_closing
S=np.array(Image.open(supp).convert('RGB'));assert S.shape==(887,1774,3)
# Landmarks are explicit measured correspondence on each ORIGINAL side and reduced-light panel. New source is material-only, never geometry.
land1=[((60,245),(85,316)),((125,137),(150,185)),((380,15),(461,28)),((560,103),(690,142)),((398,169),(497,220)),((440,182),(553,242)),((440,249),(550,326)),((480,213),(590,282)),((549,263),(677,347)),((497,287),(618,367)),((469,286),(580,365)),((503,302),(624,387)),((584,359),(720,450)),((521,357),(644,448)),((548,380),(674,476)),((509,421),(634,526)),((559,411),(689,513)),((559,435),(690,535)),((568,502),(703,621)),((462,539),(579,662)),((329,404),(421,508)),((331,318),(428,397)),((284,269),(368,347)),((247,324),(319,423)),((282,395),(364,499)),((300,337),(399,420)),((320,364),(410,466)),((346,359),(442,457)),((387,358),(491,457)),((379,274),(483,353)),((237,430),(309,540)),((156,496),(213,619)),((145,565),(196,707)),((432,648),(550,793)),((110,635),(154,789)),((457,712),(585,866)),((80,339),(105,428)),((170,194),(220,249))]
# Opposite target coordinates are the original full-resolution left-facing image; supplemental right-panel x LOCAL (minus887).
land3=[((309,173),(208,170)),((605,14),(451,19)),((1044,404),(804,335)),((386,299),(267,245)),((527,250),(379,216)),((325,406),(220,333)),((431,347),(309,286)),((489,399),(353,327)),((340,433),(232,356)),((406,454),(282,371)),((456,449),(324,365)),((408,477),(290,389)),((271,566),(176,450)),((367,565),(255,448)),((321,598),(202,477)),((305,637),(205,512)),((384,655),(263,527)),((303,675),(204,538)),((289,774),(194,621)),((432,829),(310,658)),((650,604),(486,506)),((651,483),(479,397)),((716,422),(542,347)),((783,492),(589,421)),((758,578),(574,498)),((706,512),(520,420)),((674,574),(501,465)),((638,569),(469,456)),((569,565),(412,455)),((581,479),(419,351)),((764,620),(586,540)),((898,775),(682,627)),((915,880),(699,707)),((480,1018),(320,794)),((434,1126),(307,861)),((978,999),(746,789)),((1011,545),(780,440)),((915,212),(712,182))]
def smooth(t):t=np.clip(t,0,1);return t*t*(3-2*t)
def semantics(a):
 z=a.astype(int);skin=(z[:,:,0]>132)&(z[:,:,0]>z[:,:,1]+14)&(z[:,:,0]>z[:,:,2]+23);hair=(z[:,:,0]<135)&(z[:,:,0]>z[:,:,1]+7)&(z[:,:,1]>z[:,:,2]+1);return skin,hair
def align(k,land,new):
 v=views[k];h,w=v['height'],v['width'];Y,X=np.mgrid[:h,:w];T=np.array([a for a,b in land],np.float64);U=np.array([b for a,b in land],np.float64);tri=Delaunay(T);faces=tri.simplices
 def cross(p):
  a=p[faces];x=a[:,1]-a[:,0];y=a[:,2]-a[:,0];return x[:,0]*y[:,1]-x[:,1]*y[:,0]
 ratio=cross(U)/cross(T);print('affine ratio',k,ratio.min(),ratio.max(),flush=True);assert (ratio>0).all(),'source landmark fold'
 points=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);si=tri.find_simplex(points);ok=si>=0;tr=tri.transform[si[ok]];b1=np.einsum('nij,nj->ni',tr[:,:2],points[ok]-tr[:,2]);bw=np.column_stack([b1,1-b1.sum(1)]);xy=(U[faces[si[ok]]]*bw[:,:,None]).sum(1);a=np.zeros((h*w,3),np.uint8)+128;a[ok]=np.uint8(np.clip(np.rint(np.stack([map_coordinates(new[:,:,c],[xy[:,1],xy[:,0]],order=1,mode='nearest',prefilter=False) for c in range(3)],1)),0,255));a=a.reshape(h,w,3);ok=ok.reshape(h,w);Image.fromarray(a).save('side-aligned-'+str(k)+'.png');
 skin0,hair0=semantics(v['rgb']);skin1,hair1=semantics(a);zone=ok&v['mask']&v['hit'];iou=(skin0&skin1&zone).sum()/max(1,((skin0|skin1)&zone).sum());print('registered skin semantic IoU',k,iou,flush=True);assert iou>=.75
 # Correct only same-class visible source skin. Avoid source hair/ear edge overpaint; exclude exact eye/lips/nose.
 if k==1:
  protect=poly((h,w),[(432,197),(560,197),(570,316),(454,323),(427,277)])|poly((h,w),[(506,339),(589,340),(596,389),(554,394),(510,385)])|poly((h,w),[(503,396),(578,397),(578,440),(500,441)])
 else:
  protect=poly((h,w),[(310,337),(501,337),(513,486),(375,500),(310,458)])|poly((h,w),[(262,540),(380,540),(390,607),(309,616),(260,598)])|poly((h,w),[(293,623),(395,623),(410,680),(296,688)])
 zone&=skin0&skin1&~protect
 # Match color in reliably same material pixels excluding strong original scene shadows; broad feather avoids hard patch border.
 reliable=zone&(distance_transform_edt(zone)>8)&(v['rgb'][:,:,0]>165)&(a[:,:,0]>165);assert reliable.sum()>2500
 shift=np.median(linear(v['rgb'][reliable]/255.)-linear(a[reliable]/255.),axis=0);print('side skin sample',k,reliable.sum(),shift,flush=True);
 feather=smooth(distance_transform_edt(zone)/(10 if k==1 else 18));v.update(aligned=a,feather=feather,skin_iou=float(iou),shift=shift,landmarks=land,ratio=[float(ratio.min()),float(ratio.max())]);return v
align(1,land1,S[:,:887]);align(3,land3,S[:,887:]);
# Exact 4096 authored chart ownership. Preserve UV/geometry/index/normals and raw input bytes.
rr=cov.read_bytes();size=4096;ww,hh,nv,nf=struct.unpack_from('<4I',rr,4);assert (ww,hh,nv,nf)==(size,size,len(UV),len(Fi));assert rr[20:20+nv*8]==(UV*size).astype('<f4').tobytes();assert rr[20+nv*8:20+nv*8+nf*12]==Fi.astype('<u4').tobytes();nn=size*size;cid=np.memmap(coverage_file,dtype='<i4',mode='r',shape=(size,size));cw=np.memmap(coverage_file,dtype='<f4',mode='r',shape=(size,size,2),offset=nn*4);owned=cid>=0;py,px=np.where(owned);ti=cid[owned];bw=cw[owned];w3=np.column_stack([1-bw.sum(1),bw]).astype(np.float32);patch=atlas.copy();changed=0;support=[0,0]
# Lock every bilinear atlas sample actually used by central front projection, independent of surface normal.
xy0,z0=project(P,0);rid0,rw0,dep0,_=raster('front-protect',xy0,z0,F,724,724);Y0,X0=np.mgrid[:724,:724];hit0=(rid0>=0)&(X0>=248)&(X0<516)&(Y0>=210)&(Y0<319);bb=rw0[hit0];bb=np.column_stack([1-bb.sum(1),bb]);puv=(UV[Fi[rid0[hit0]]]*bb[:,:,None]).sum(1)*4096-.5;pi=np.floor(puv).astype(int);locked=np.zeros((4096,4096),bool)
for dx,dy in [(0,0),(0,1),(1,0),(1,1)]:locked[np.clip(pi[:,1]+dy,0,4095),np.clip(pi[:,0]+dx,0,4095)]=True
print('exact central front bilinear texels locked',int(locked.sum()),flush=True)
for st in range(0,len(ti),150000):
 sl=slice(st,min(st+150000,len(ti)));idx=Fi[ti[sl]];w=w3[sl];p=(Q[idx]*w[:,:,None]).sum(1);n=(Nq[idx]*w[:,:,None]).sum(1);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12);rgb=atlas[py[sl],px[sl]].astype(np.float32)/255.;orig=rgb.copy();
 # Exact protected frontal feature region, including brow and iris, even where side normals are visible.
 xy0,z0=project(p,0);xx0,yy0=xy0[:,0],xy0[:,1];protect0=(xx0>247)&(xx0<516)&(yy0>210)&(yy0<318)&(n[:,0]>.3)
 for h,k in enumerate([1,3]):
  v=views[k];xy,z=project(p,k);x,y=xy[:,0],xy[:,1];xi=np.clip(np.floor(x).astype(int),0,v['width']-1);yi=np.clip(np.floor(y).astype(int),0,v['height']-1);nd=n@dirs[k];vis=v['hit'][yi,xi]&(np.abs(v['depth'][yi,xi]-z)<.008)&~protect0;wt=v['feather'][yi,xi]*vis*smooth((nd-.22)/.52)*smooth((.80-n[:,0])/.45);q=wt>0
  if q.any():
   c=np.stack([map_coordinates(v['aligned'][:,:,i],[y[q],x[q]],order=1,mode='nearest',prefilter=False) for i in range(3)],1)/255.;lc=np.clip(linear(c)+v['shift'][None,:],0,1);rgb[q]=srgb(linear(rgb[q])*(1-wt[q,None])+lc*wt[q,None]);support[h]+=int(q.sum())
 val=np.uint8(np.clip(np.rint(rgb*255),0,255));lk=locked[py[sl],px[sl]];val[lk]=atlas[py[sl],px[sl]][lk];patch[py[sl],px[sl]]=val;changed+=int(np.any(val!=atlas[py[sl],px[sl]],axis=1).sum())
print('side supported',support,'changed',changed,flush=True);assert min(support)>5000 and changed<.5*owned.sum() and np.all(patch[owned].max(1)>0)
def actual_albedo(k,im):
 v=views[k];h,w=v['height'],v['width'];xy,z=project(P,k);rid,rw,dep,_=raster('albedo-side-'+str(k),xy,z,F,w,h);hit=rid>=0;bw=rw[hit];bar=np.column_stack([1-bw.sum(1),bw]);uv=(UV[Fi[rid[hit]]]*bar[:,:,None]).sum(1)*4096-.5;col=np.stack([map_coordinates(im[:,:,i],[uv[:,1],uv[:,0]],order=1,mode='nearest',prefilter=False) for i in range(3)],1);a=np.zeros((h,w,3),np.uint8)+128;a[hit]=np.uint8(np.clip(np.rint(col),0,255));return a
for k in [0,1,3]:
 before=actual_albedo(k,atlas);after=actual_albedo(k,patch);Image.fromarray(before).save('side-before-'+str(k)+'.png');Image.fromarray(after).save('side-after-'+str(k)+'.png')
 if k==0:
  central=np.abs(after.astype(int)-before.astype(int))[210:319,248:516];maxchange=int(central.max());print('central face protected max delta',maxchange,flush=True);assert maxchange==0
mem=io.BytesIO();Image.fromarray(patch).save(mem,format='PNG');png=mem.getvalue();outb=bytearray(b[:off]);outb.extend(png);outb.extend(b'\0'*((-len(outb))%4));j['bufferViews'][j['images'][0]['bufferView']]['byteLength']=len(png);j['buffers'][0]['byteLength']=len(outb);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(outb))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(outb))+bytes([66,73,78,0])+outb)
receipt={'status':'HOLD_SOURCE_BILATERAL_MATERIAL_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'primary_sha256':sha(primary),'opposite_sha256':sha(opposite),'supplement_sha256':sha(supp),'side_semantic_iou':[views[k]['skin_iou'] for k in [1,3]],'side_affine_area_ratio':[views[k]['ratio'] for k in [1,3]],'side_landmarks':[land1,land3],'source_color_linear_shift':[views[k]['shift'].tolist() for k in [1,3]],'changed_atlas_texels':changed,'side_visible_supported_texels':support,'geometry_uv_index_normals_exact':True,'frontal_feature_protection_max_delta':maxchange,'no_hidden_source_projection':True,'visual_approval':False,'game_registration':False};pathlib.Path('neutral-side-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
