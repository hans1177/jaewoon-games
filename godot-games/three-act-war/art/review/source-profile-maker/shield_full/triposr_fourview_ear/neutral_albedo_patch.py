"""Source-conditioned neutral material supplement, actual geometry unchanged.
Review-only. CLI: base raw primary output validated.cov supplement exact-coverage.out.
"""
import pathlib,sys,struct,json,hashlib,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_closing,binary_fill_holes,distance_transform_edt,gaussian_filter1d,map_coordinates,binary_dilation
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,source,out,coverage_input,supp=map(pathlib.Path,sys.argv[1:7]);assert sha(supp)=='9044801aef18f38fbfcb2c577b62f520a3959159b2974102aeb13c007c1d98eb';assert sha(coverage_input)=='9bad2c712adda8e4e7687dc7a8b9ab7a2f97c175b4fb323da150e350a2ce6e53'
assert sha(base)=='0c5865b0112ec3b1fa98d1bc72f3dcea120d6dc35024f2bd1902da4414a099ce'
assert sha(raw)=='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
assert sha(source)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert not out.exists()
def glb(p):
 r=p.read_bytes();ln,_=struct.unpack_from('<II',r,12);j=json.loads(r[20:20+ln]);n,k=struct.unpack_from('<II',r,20+ln);assert k==0x004e4942;return j,r[28+ln:28+ln+n]
def acc(j,b,k):
 a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];dt={5121:'u1',5125:'<u4',5126:'<f4'}[a['componentType']];d={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*d,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,d)
j,b=glb(base);rj,rb=glb(raw);Q=acc(j,b,0);Nq=acc(j,b,1);UV=acc(j,b,2);Fi=acc(j,b,3).reshape(-1,3)
P0=acc(rj,rb,1);F=acc(rj,rb,0).reshape(-1,3);C=acc(rj,rb,2)[:,:3].astype(np.float32)/255
xr=np.full(len(Q),-1,np.int32);xr[Fi.ravel()]=F.ravel();used=xr>=0;P=P0.copy();P[xr[used]]=Q[used]
assert len(F)==147298 and np.array_equal(P[F],Q[Fi])
iv=j['images'][0]['bufferView'];bv=j['bufferViews'][iv];off=bv['byteOffset'];atlas=np.array(Image.open(io.BytesIO(b[off:off+bv['byteLength']])).convert('RGB'));assert atlas.shape==(4096,4096,3)
A=np.array(Image.open(source).convert('RGB'))[:,:724];Y,X=np.mgrid[:724,:724]
def poly(pts):
 im=Image.new('1',(724,724));ImageDraw.Draw(im).polygon(pts,fill=1);return np.array(im,dtype=bool)
def largest(m):
 l,_=label(binary_closing(m,iterations=1));cnt=np.bincount(l.ravel());cnt[0]=0;return binary_fill_holes(l==cnt.argmax())
def smooth(t):t=np.clip(t,0,1);return t*t*(3-2*t)
def srgb(v):v=np.clip(v,0,1);return np.where(v<=.0031308,v*12.92,1.055*v**(1/2.4)-.055)
def linear(v):v=np.clip(v,0,1);return np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
mn=P0.min(0);mx=P0.max(0);ge=np.array([[.2583197355270386,-.07847058773040771,.09894120693206787],[.25539636611938477,.11941182613372803,.09894120693206787]])
def project(p):return np.column_stack([np.interp(p[:,1],[mn[1],ge[0,1],ge[1,1],mx[1]],[148,313,450,586]),np.interp(p[:,2],[mn[2],ge[:,2].mean(),mx[2]],[712,292.25,11])])
def raster_front():
 xy=project(P);path=pathlib.Path('brow-visible.ras');o=path.with_suffix('.out');path.write_bytes(b'RAS1'+struct.pack('<4I',724,724,len(P),len(F))+xy.astype('<f4').tobytes()+P[:,0].astype('<f4').tobytes()+F.astype('<u4').tobytes())
 print(subprocess.check_output(['./raster',str(path),str(o)],text=True).strip(),flush=True);nn=724**2;r=o.read_bytes()
 return np.frombuffer(r,'<i4',count=nn).reshape(724,724),np.frombuffer(r,'<f4',count=nn*2,offset=nn*4).reshape(724,724,2),np.frombuffer(r,'<f4',count=nn,offset=nn*12).reshape(724,724)
fid,fbw,depth=raster_front();hit=fid>=0;bw=fbw[hit];bar=np.column_stack([1-bw.sum(1),bw]);rawcol=(C[F[fid[hit]]]*bar[:,:,None]).sum(1);nraster=np.zeros((724,724,3),np.uint8)+128;nraster[hit]=np.uint8(np.rint(srgb(rawcol)*255))
def source_albedo(im):
 uv=(UV[Fi[fid[hit]]]*bar[:,:,None]).sum(1)*4096-.5;co=np.stack([map_coordinates(im[:,:,k],[uv[:,1],uv[:,0]],order=1,mode='nearest',prefilter=False) for k in range(3)],1);e=np.zeros((724,724,3),np.uint8)+128;e[hit]=np.uint8(np.clip(np.rint(co),0,255));return e
before=source_albedo(atlas);Image.fromarray(before).save('brow-albedo-before.png')
source_polys=[[(249,260),(250,243),(260,228),(278,219),(294,226),(318,238),(340,250),(354,250),(364,247),(370,263),(365,279),(346,281),(321,274),(290,266),(264,261)],[(397,247),(408,250),(424,247),(446,235),(471,224),(489,219),(506,231),(515,248),(513,260),(494,261),(473,266),(445,274),(422,281),(403,278),(397,263)]]
eye_masks=[poly([(276,287),(287,278),(305,274),(324,276),(339,283),(349,293),(338,303),(316,307),(295,304),(282,299)]),poly([(414,288),(426,278),(449,274),(470,278),(484,286),(489,295),(478,303),(459,307),(438,304),(422,299)])]
eye_protect=binary_dilation(eye_masks[0]|eye_masks[1],iterations=2)
# Each 2D mask is actual observed source/visible raw neural geometry. No artificial eyebrow shape.
def dark(img):
 q=img.astype(int);return (q[:,:,0]<163)&(q[:,:,0]>q[:,:,1]+6)&(q[:,:,1]>q[:,:,2]+1)
def desc(m):
 y,x=np.where(m);return {'count':len(x),'bounds':[int(x.min()),int(y.min()),int(x.max()),int(y.max())],'center':[float(x.mean()),float(y.mean())]}
def column_band(m):
 xx=np.flatnonzero(m.any(0));top=[];bottom=[]
 for x in xx:
  y=np.flatnonzero(m[:,x]);top.append(y.min());bottom.append(y.max())
 t=np.arange(xx.min(),xx.max()+1);return t,gaussian_filter1d(np.interp(t,xx,top),1.25),gaussian_filter1d(np.interp(t,xx,bottom),1.25)
configs=[]
z=A.astype(int)
for k,(x0,x1) in enumerate([(250,379),(388,515)]):
 sm=largest(poly(source_polys[k])&(z[:,:,0]<165)&(z[:,:,0]>z[:,:,1]+7)&(z[:,:,1]>z[:,:,2]+2))
 tm=largest((X>=x0)&(X<=x1)&(Y>=226)&(Y<=282)&hit&dark(nraster))
 assert 2000<tm.sum()<6000 and 2500<sm.sum()<6000
 # Actual raw neural brow is smaller/lower than source. Register color to generated feature,
 # rather than paint the broader source contour across forehead/eyelid.
 tx,tt,tb=column_band(tm);sx,st,sb=column_band(sm)
 sd=distance_transform_edt(tm)-distance_transform_edt(~tm)
 union=(sm|tm);region=binary_dilation(union,iterations=6)&(Y>=210)&(Y<=286)&~(eye_protect&~tm)
 # Source observed warm skin next to same brow, excludes source eye and all dark brow/hair.
 source_skin=(z[:,:,0]>155)&(z[:,:,0]>z[:,:,1]+12)&(z[:,:,0]>z[:,:,2]+20)&~sm&~eye_protect
 source_skin&=(X>=sx.min()-16)&(X<=sx.max()+16)&(Y>=206)&(Y<=281)
 assert source_skin.sum()>500
 _,si=distance_transform_edt(~source_skin,return_indices=True);_,bi=distance_transform_edt(~sm,return_indices=True)
 configs.append({'source':sm,'target':tm,'tx':tx,'tt':tt,'tb':tb,'sx':sx,'st':st,'sb':sb,'sd':sd,'region':region,'source_skin':source_skin,'si':si,'bi':bi,'source_desc':desc(sm),'target_desc':desc(tm),'source_neural_iou':float((sm&tm).sum()/(sm|tm).sum())})

from scipy.spatial import Delaunay
S=np.array(Image.open(supp).convert('RGB'));assert S.shape==(1254,1254,3)
# Landmarks manually identified on the two actual front references; no hidden features.
# Ordered left/right iris, eye corners, brow outline, nose, mouth, forehead/hairline and jaw.
land=[
((313,292),(545,501)),((450,292),(775,501)),((278,291),(480,510)),((347,295),(600,520)),((419,295),(725,520)),((486,291),(841,510)),
((250,259),(435,450)),((278,222),(480,385)),((345,263),(601,460)),((365,273),(628,478)),((362,251),(633,430)),
((401,273),(699,478)),((405,251),(694,430)),((420,263),(718,460)),((488,222),(840,385)),((512,259),(882,450)),
((384,375),(664,657)),((343,360),(592,633)),((425,360),(735,633)),((317,424),(554,735)),((384,418),(663,723)),((449,424),(778,735)),
((253,232),(435,403)),((291,165),(499,286)),((382,181),(662,317)),((456,157),(798,270)),((508,229),(877,395)),
((239,374),(409,654)),((522,374),(901,654)),((239,479),(408,828)),((384,539),(664,934)),((526,479),(909,828)),
((200,293),(335,500)),((552,293),(965,500)),((219,419),(380,714)),((545,419),(931,714)),
((225,600),(389,1005)),((385,648),(665,1124)),((548,600),(949,1005)),
((147,245),(253,423)),((586,245),(1010,423)),((385,11),(664,17)),((170,636),(291,1102)),((586,636),(1018,1102)),((380,712),(661,1236))]
T=np.array([a for a,b in land],np.float64);U=np.array([b for a,b in land],np.float64);tri=Delaunay(T);triangles=tri.simplices
def sign(p):
 a=p[triangles];return np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
ratio=sign(U)/sign(T);assert np.all(ratio>0),ratio
points=np.column_stack([X.ravel()+.5,Y.ravel()+.5]);si=tri.find_simplex(points);sel=si>=0;tr=tri.transform[si[sel]];bar1=np.einsum('nij,nj->ni',tr[:,:2],points[sel]-tr[:,2]);wa=np.column_stack([bar1,1-bar1.sum(1)]);p1=(U[triangles[si[sel]]]*wa[:,:,None]).sum(1);aligned=np.zeros((724*724,3),np.uint8)+128;aligned[sel]=np.uint8(np.rint(np.stack([map_coordinates(S[:,:,k],[p1[:,1],p1[:,0]],order=1,mode='nearest',prefilter=False) for k in range(3)],1)));aligned=aligned.reshape(724,724,3);valid=sel.reshape(724,724)
Image.fromarray(aligned).save('neutral-aligned-reference.png')
# Gate exact original eyebrow contour class and preserve original eye aperture pixels.
metrics=[]
for i,q in enumerate(configs):
 source=q['source'];bounds=binary_dilation(source,iterations=6)&~eye_protect;sm2=largest(bounds&dark(aligned)&valid);iou=(source&sm2).sum()/max(1,(source|sm2).sum());metrics.append(float(iou))
print('BROW_SEMANTIC_IOU',metrics,'LOCAL_RATIO_RANGE',float(ratio.min()),float(ratio.max()),flush=True)
assert min(metrics)>=.72, 'supplement contour identity insufficient'
# Measure central foreground skin color from matching original and supplemental points; this is color normalization, not fabricated albedo.
skin=valid&hit&poly([(266,192),(300,181),(378,200),(456,180),(495,203),(492,218),(406,235),(382,238),(350,236),(270,216)])
# Include cheek anchors only where both sources are observed skin.
skin|=valid&hit&(poly([(263,311),(300,316),(331,328),(328,363),(278,390),(256,355)])|poly([(436,328),(462,315),(501,311),(511,355),(489,390),(438,363)]))
skin&=(A[:,:,0]>165)&(aligned[:,:,0]>165)&(A[:,:,0]>A[:,:,1]+15)&(aligned[:,:,0]>aligned[:,:,1]+15)
assert skin.sum()>2000
shift=np.median(linear(A[skin]/255.)-linear(aligned[skin]/255.),axis=0);print('skin linear color shift',shift,'sample count',skin.sum(),flush=True)
# Transfer only source-supported front central feature material. A broad skin boundary fades outside eyebrows; no eye, lip, nostril or hidden geometry.
zone=poly([(258,196),(295,180),(380,193),(459,175),(502,194),(514,254),(508,311),(520,371),(500,421),(472,450),(384,470),(299,450),(257,421),(241,369),(253,310),(245,254)])&valid&hit
# Strictly exclude iris/eye lids, nose nostrils, lip opening; preserve all original texture bytes there.
protect=binary_dilation(eye_protect,iterations=3)|poly([(342,355),(351,370),(368,382),(385,386),(405,382),(425,370),(427,355),(404,355),(384,360),(365,355)])|poly([(309,407),(332,401),(383,400),(438,401),(456,408),(454,432),(383,439),(309,432)])
zone&=~protect
brow_union=configs[0]['source']|configs[1]['source']; d_brow=distance_transform_edt(~brow_union); zone&=d_brow<32.; feather=smooth(np.minimum(distance_transform_edt(zone)/17.,(32.-d_brow)/25.))
# Fully replace inside aligned source brow contour to avoid blending two eyebrow color edges; only the adjacent skin is feathered.
for q in configs:
 bzone=binary_dilation(q['source'],iterations=3)&zone;feather[bzone]=1.
# Respect conservative chart-owned texel identity from prior verified coverage.
size=4096;rr=coverage_input.read_bytes();ww,hh,nv,nf=struct.unpack_from('<4I',rr,4);assert (ww,hh,nv,nf)==(size,size,len(UV),len(Fi));assert rr[20:20+nv*8]==(UV*size).astype('<f4').tobytes();assert rr[20+nv*8:20+nv*8+nf*12]==Fi.astype('<u4').tobytes()
co=pathlib.Path(sys.argv[7]) if len(sys.argv)>7 else coverage_input.with_suffix('.out');assert sha(co)=='78578ce492b833d9ca2e6f0e9eeeb6b6508bddfdd6b66ea142c5c8a4c21ee8ec';nn=size*size;cid=np.memmap(co,dtype='<i4',mode='r',shape=(size,size));cw=np.memmap(co,dtype='<f4',mode='r',shape=(size,size,2),offset=nn*4);owned=cid>=0;py,px=np.where(owned);ti=cid[owned];bw=cw[owned];w3=np.column_stack([1-bw.sum(1),bw]).astype(np.float32)
patch=atlas.copy();changed=0
for st in range(0,len(ti),150000):
 sl=slice(st,min(st+150000,len(ti)));idx=Fi[ti[sl]];w=w3[sl];p=(Q[idx]*w[:,:,None]).sum(1);n=(Nq[idx]*w[:,:,None]).sum(1);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12);xy=project(p);x=xy[:,0];y=xy[:,1];xi=np.clip(np.floor(x).astype(int),0,723);yi=np.clip(np.floor(y).astype(int),0,723)
 vis=hit[yi,xi]&(np.abs(depth[yi,xi]-p[:,0])<.008)&(n[:,0]>.05);wt=feather[yi,xi]*vis*smooth((n[:,0]-.05)/.20);sel2=wt>0
 if not sel2.any():continue
 rgb=atlas[py[sl],px[sl]].astype(np.float32)/255.;c=np.stack([map_coordinates(aligned[:,:,k],[y[sel2],x[sel2]],order=1,mode='nearest',prefilter=False) for k in range(3)],1)/255.
 # Normalize skin only, never alter dark brow color.
 c2=linear(c);norm_weight=smooth((c[:,0]-.45)/.17);c2=np.clip(c2+norm_weight[:,None]*shift[None,:],0,1);rgb[sel2]=srgb(linear(rgb[sel2])*(1-wt[sel2,None])+c2*wt[sel2,None]);v=np.uint8(np.clip(np.rint(rgb*255),0,255));patch[py[sl],px[sl]]=v;changed+=int(np.any(v!=atlas[py[sl],px[sl]],axis=1).sum())
assert changed>1000 and changed<.15*owned.sum() and np.all(patch[owned].max(1)>0)
# actual unlit front projection before/after plus protected source region exactness
after=source_albedo(patch);Image.fromarray(after).save('neutral-actual-albedo-after.png');Image.fromarray(before).save('neutral-actual-albedo-before.png');err=np.abs(after.astype(int)-before.astype(int));print('protected eye max delta',int(err[eye_protect&hit].max()),'changed texels',changed,flush=True);assert err[eye_protect&hit].max()<=2
# Write only image buffer; all geometry UV normals/index bytes exact.
mem=io.BytesIO();Image.fromarray(patch).save(mem,format='PNG');png=mem.getvalue();outb=bytearray(b[:off]);outb.extend(png);outb.extend(b'\0'*((-len(outb))%4));j['bufferViews'][iv]['byteLength']=len(png);j['buffers'][0]['byteLength']=len(outb);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(outb))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(outb))+bytes([66,73,78,0])+outb)
receipt={'status':'HOLD_SOURCE_SUPPLEMENT_MATERIAL_REVIEW','base_sha256':sha(base),'raw_geometry_sha256':sha(raw),'source_sha256':sha(pathlib.Path(sys.argv[3])),'supplement_sha256':sha(supp),'output_sha256':sha(out),'landmarks':land,'brow_semantic_iou':metrics,'affine_area_ratio_min':float(ratio.min()),'affine_area_ratio_max':float(ratio.max()),'skin_shift_linear':shift.tolist(),'source_skin_sample_pixels':int(skin.sum()),'changed_atlas_texels':changed,'geometry_uv_indices_normals_unchanged':True,'protected_eye_max_byte_delta':int(err[eye_protect&hit].max()),'all_147298_faces_filter_covered':True,'visual_approval':False,'game_registration':False,'supplement_not_measured_physical_albedo':True};pathlib.Path('neutral-material-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
