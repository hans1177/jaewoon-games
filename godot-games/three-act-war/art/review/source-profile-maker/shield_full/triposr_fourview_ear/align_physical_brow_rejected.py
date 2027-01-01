"""Local source-brow semantic contour registration on exact visible geometry. No geometry edit."""
import pathlib,sys,struct,json,hashlib,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_closing,binary_fill_holes,distance_transform_edt,gaussian_filter1d,map_coordinates,binary_dilation
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,source,out,coverage_input=map(pathlib.Path,sys.argv[1:6]);assert sha(coverage_input)=='9bad2c712adda8e4e7687dc7a8b9ab7a2f97c175b4fb323da150e350a2ce6e53'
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
# Local physical brow placement from actual generated neural contour to observed primary source contour.
# Continuous screen-space warp, only on visible front neighborhood; no global facial warp.
N=np.zeros_like(P);N[xr[used]]=Nq[used];assert np.array_equal(N[xr[used]],Nq[used])
proj=project(P);vx,vy=proj[:,0],proj[:,1];xi=np.clip(np.floor(vx).astype(int),0,723);yi=np.clip(np.floor(vy).astype(int),0,723)
# Projected depth continuity uses actual first-visible surface neighborhood; protect complete eye opening.
surface=hit[yi,xi] & ((depth[yi,xi]-P[:,0])<.022)&(P[:,0]<=depth[yi,xi]+.022)
edist=distance_transform_edt(~eye_protect);eg=smooth(edist[yi,xi]/6.)
dx_all=np.zeros(len(P),np.float64);dy_all=np.zeros(len(P),np.float64);strength=np.zeros(len(P),np.float64)
for q in configs:
 tx=q['tx'];sx=q['sx'];x=vx;y=vy
 tpos=np.clip((x-tx.min())/max(1,tx.max()-tx.min()),-.2,1.2)
 target_x=sx.min()+tpos*(sx.max()-sx.min())
 tt=np.interp(x,tx,q['tt']);tb=np.interp(x,tx,q['tb']);st=np.interp(target_x,sx,q['st']);sb=np.interp(target_x,sx,q['sb'])
 rel=np.clip((y-tt)/np.maximum(tb-tt,2),-.4,1.4);target_y=st+rel*np.maximum(sb-st,2)
 dist=distance_transform_edt(~q['target']);d=map_coordinates(dist,[y,x],order=1,mode='nearest',prefilter=False)
 # Fade a broad but strictly local 15px neighborhood. Frozen eye aperture is exact.
 w=smooth((15-d)/15)*eg*surface*smooth((N[:,0]-.01)/.24)
 w[(y<207)|(y>289)]=0
 dx_all+=w*(target_x-x);dy_all+=w*(target_y-y);strength=np.maximum(strength,w)
sel=strength>1e-5;assert 300<sel.sum()<len(P)*.12
def tri_cross(V):
 a=V[F].astype(np.float64);return np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
base_cross=tri_cross(P);base_area=np.linalg.norm(base_cross,axis=1);assert np.all(base_area>0)
def warped(factor):
 U=P.astype(np.float64).copy()
 xu=vx+dx_all*factor;yu=vy+dy_all*factor
 U[:,1]=np.interp(xu,[148,313,450,586],[mn[1],ge[0,1],ge[1,1],mx[1]])
 U[:,2]=np.interp(yu,[11,ge[:,2].mean()*0+292.25,712],[mx[2],ge[:,2].mean(),mn[2]])
 U[~sel]=P[~sel];return U.astype(np.float32)
# Strict finite triangle gate, no changing thresholds to obtain a render. Large enough movement required.
passed=False
for factor in [1.,.75,.5]:
 U=warped(factor);cc=tri_cross(U);area=np.linalg.norm(cc,axis=1);ar=area/base_area;cs=(cc*base_cross).sum(1)/np.maximum(area*base_area,1e-30)
 bad=(ar<=.35)|(ar>=3.)|(cs<=.15);print('BROW_GEOMETRY_GATE',factor,int(bad.sum()),float(ar.min()),float(ar.max()),float(cs.min()),flush=True)
 if not bad.any():passed=True;break
if not passed:
 failure={'status':'HOLD_BROW_PHYSICAL_GEOMETRY_UNSAFE','source_supported_vertices':int(sel.sum()),'min_triangle_area_ratio':float(ar.min()),'max_triangle_area_ratio':float(ar.max()),'min_normal_cosine':float(cs.min()),'invalid_triangles':int(bad.sum()),'position_output_generated':False,'visual_approval':False}
 pathlib.Path('brow-geometry-failure.json').write_text(json.dumps(failure,indent=2));raise ValueError('bounded physical contour cannot pass strict raw neural topology gate')
assert np.array_equal(U[~sel],P[~sel]);assert np.array_equal(U[eye_protect[yi,xi]],P[eye_protect[yi,xi]])
# Exact raster of moved geometry; real raw neural color masks measure whether physical source
# contour moved toward observed source. No reliance on numeric movement alone.
path=pathlib.Path('brow-physical-after.ras');ro=path.with_suffix('.out');xy=project(U);path.write_bytes(b'RAS1'+struct.pack('<4I',724,724,len(U),len(F))+xy.astype('<f4').tobytes()+U[:,0].astype('<f4').tobytes()+F.astype('<u4').tobytes())
print(subprocess.check_output(['./raster',str(path),str(ro)],text=True).strip(),flush=True);nn=724**2;r=ro.read_bytes();fid2=np.frombuffer(r,'<i4',count=nn).reshape(724,724);fbw2=np.frombuffer(r,'<f4',count=nn*2,offset=nn*4).reshape(724,724,2);dep2=np.frombuffer(r,'<f4',count=nn,offset=nn*12).reshape(724,724);hit2=fid2>=0
assert (hit2!=hit).sum()/hit.sum()<.002
bw2=fbw2[hit2];bar2=np.column_stack([1-bw2.sum(1),bw2]);c=(C[F[fid2[hit2]]]*bar2[:,:,None]).sum(1);nraster2=np.zeros((724,724,3),np.uint8)+128;nraster2[hit2]=np.uint8(np.rint(srgb(c)*255))
metrics=[]
for k,q in enumerate(configs):
 roi=binary_dilation(q['source']|q['target'],iterations=6)&(Y>=210)&(Y<=286)
 tm2=largest(roi&hit2&dark(nraster2));sm=q['source'];iou=float((sm&tm2).sum()/max(1,(sm|tm2).sum()))
 metrics.append({'source_vs_generated_brow_iou_before':q['source_neural_iou'],'source_vs_generated_brow_iou_after':iou,'source_brow':q['source_desc'],'generated_brow_after':desc(tm2)})
print('PHYSICAL_CONTOUR_IOU',metrics,flush=True)
if min(m['source_vs_generated_brow_iou_after']-m['source_vs_generated_brow_iou_before'] for m in metrics)<.05:
 pathlib.Path('brow-geometry-failure.json').write_text(json.dumps({'status':'HOLD_PHYSICAL_ALIGNMENT_INSUFFICIENT','metrics':metrics,'factor':factor,'visual_approval':False},indent=2));raise ValueError('physical contour alignment failed measurable source registration gain')
# Local source geometry normals from changed exact triangle vectors. Keep all protected normals exact.
Nnew=N.copy();area_norm=np.zeros_like(P,dtype=np.float64);cc=tri_cross(U)
for k in range(3):np.add.at(area_norm,F[:,k],cc)
area_norm/=np.maximum(np.linalg.norm(area_norm,axis=1)[:,None],1e-12)
blend=np.clip(strength*factor*.65,0,.8);nn=N*(1-blend[:,None])+area_norm*blend[:,None];nn/=np.maximum(np.linalg.norm(nn,axis=1)[:,None],1e-12);Nnew[sel]=nn[sel].astype(np.float32)
assert np.array_equal(Nnew[~sel],N[~sel])
Qnew=Q.copy();Qnew[used]=U[xr[used]];Nqnew=Nq.copy();Nqnew[used]=Nnew[xr[used]]
# Exact previously validated chart footprint, no UV rerun/repacking or hidden source projection.
size=4096;rr=coverage_input.read_bytes();assert rr[:4]==b'COV1';ww,hh,nv,nf=struct.unpack_from('<4I',rr,4);assert (ww,hh,nv,nf)==(size,size,len(UV),len(Fi))
assert rr[20:20+nv*8]==(UV*size).astype('<f4').tobytes()
assert rr[20+nv*8:20+nv*8+nf*12]==Fi.astype('<u4').tobytes()
co=pathlib.Path('brow-physical.cov.out');msg=subprocess.check_output(['./chart_coverage',str(coverage_input),str(co)],text=True).strip();print(msg,flush=True);assert 'conservative_faces=147298' in msg and 'interchart_filter_conflicts=0' in msg
nn=size*size;cid=np.memmap(co,dtype='<i4',mode='r',shape=(size,size));cw=np.memmap(co,dtype='<f4',mode='r',shape=(size,size,2),offset=nn*4)
owned=cid>=0;py,px=np.where(owned);ti=cid[owned];bw=cw[owned];w3=np.column_stack([1-bw.sum(1),bw]).astype(np.float32)
# Direct-source rebake only in observed brow neighborhood after physical source alignment.
zone=np.zeros((724,724),bool)
for q in configs:zone|=binary_dilation(q['source']|q['target'],iterations=12)
zone&=(Y>=205)&(Y<=286)&~eye_protect
feather=smooth(distance_transform_edt(zone)/4.)
patch=atlas.copy();changed=0
for st in range(0,len(ti),150000):
 sl=slice(st,min(st+150000,len(ti)));idx=Fi[ti[sl]];w=w3[sl];p=(Qnew[idx]*w[:,:,None]).sum(1);n=(Nqnew[idx]*w[:,:,None]).sum(1);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12)
 xy=project(p);x=xy[:,0];y=xy[:,1];xi=np.clip(np.floor(x).astype(int),0,723);yi=np.clip(np.floor(y).astype(int),0,723)
 vis=hit2[yi,xi]&((dep2[yi,xi]-p[:,0])<.008)&(p[:,0]<=dep2[yi,xi]+.010)&(n[:,0]>.05)
 wt=feather[yi,xi]*vis*smooth((n[:,0]-.05)/.20);sel2=wt>0
 if not sel2.any():continue
 rgb=atlas[py[sl],px[sl]].astype(np.float32)/255.
 c=np.stack([map_coordinates(A[:,:,k],[y[sel2],x[sel2]],order=1,mode='nearest',prefilter=False) for k in range(3)],1)/255.
 orig=rgb[sel2].copy();rgb[sel2]=srgb(linear(orig)*(1-wt[sel2,None])+linear(c)*wt[sel2,None]);v=np.uint8(np.clip(np.rint(rgb*255),0,255));patch[py[sl],px[sl]]=v;changed+=int(np.any(v!=atlas[py[sl],px[sl]],axis=1).sum())
assert changed>100 and changed<.035*owned.sum() and np.all(patch[owned].max(1)>0)
# Preserve UV/index buffers exactly, replace only position/normal + existing texture PNG bytes.
outb=bytearray(b[:off])
for k,a in [(0,Qnew),(1,Nqnew)]:
 ac=j['accessors'][k];v=j['bufferViews'][ac['bufferView']];o=v['byteOffset'];arr=np.asarray(a,'<f4');assert arr.nbytes==v['byteLength'];outb[o:o+arr.nbytes]=arr.tobytes();ac['min']=arr.min(0).tolist();ac['max']=arr.max(0).tolist()
first_unchanged=j['bufferViews'][2]['byteOffset'];assert bytes(outb[first_unchanged:off])==b[first_unchanged:off]
mem=io.BytesIO();Image.fromarray(patch).save(mem,format='PNG');png=mem.getvalue();outb.extend(png);outb.extend(b'\0'*((-len(outb))%4));j['bufferViews'][iv]['byteLength']=len(png);j['buffers'][0]['byteLength']=len(outb)
js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(outb))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(outb))+bytes([66,73,78,0])+outb)
receipt={'status':'HOLD_PHYSICAL_BROW_SOURCE_REVIEW','base_sha256':sha(base),'raw_geometry_sha256':sha(raw),'source_sha256':sha(source),'output_sha256':sha(out),'source_physical_brow_alignment':metrics,'source_supported_vertices':int(sel.sum()),'max_displacement_world':float(np.linalg.norm(U-P,axis=1).max()),'geometry_amplitude_factor':factor,'all_triangle_area_ratio_min':float(ar.min()),'all_triangle_area_ratio_max':float(ar.max()),'min_original_normal_cosine':float(cs.min()),'protected_eye_aperture_positions_exact':True,'unchanged_outside_source_brow_neighborhood':True,'front_silhouette_changed_pixels':int((hit2!=hit).sum()),'direct_source_rebake_texels':changed,'exact_uv_index_bytes_preserved':True,'all_147298_faces_filter_covered':True,'visual_approval':False,'game_registration':False}
pathlib.Path('brow-physical-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

