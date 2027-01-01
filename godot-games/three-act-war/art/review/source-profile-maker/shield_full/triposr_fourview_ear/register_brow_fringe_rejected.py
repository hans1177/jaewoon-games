"""Local source-brow semantic contour registration on exact visible geometry. No geometry edit."""
import pathlib,sys,struct,json,hashlib,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_closing,binary_fill_holes,distance_transform_edt,gaussian_filter1d,gaussian_filter,map_coordinates,binary_dilation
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
 # Measure actual surrounding existing albedo skin against adjacent observed source skin.
 # The residual field is only a bounded low-frequency skin palette calibration; not a blur of brow.
 direct_skin=A[si[0],si[1]].astype(np.float32)/255.
 ring=binary_dilation(union,iterations=13)&~binary_dilation(union,iterations=3)&source_skin&~eye_protect
 oldskin=before.astype(np.float32)/255.;ring&=(oldskin[:,:,0]>.63)&(oldskin[:,:,0]>oldskin[:,:,1]+.04)
 den=gaussian_filter(ring.astype(np.float32),6)
 palette=np.stack([gaussian_filter((oldskin[:,:,i]-direct_skin[:,:,i])*ring,6)/np.maximum(den,.02) for i in range(3)],2)
 palette=np.clip(palette,-.10,.10)
 print('SKIN_RING_OBSERVED',k,int(ring.sum()),flush=True)
 configs.append({'source':sm,'target':tm,'tx':tx,'tt':tt,'tb':tb,'sx':sx,'st':st,'sb':sb,'sd':sd,'region':region,'source_skin':source_skin,'si':si,'bi':bi,'direct_skin':direct_skin,'palette':palette,'source_desc':desc(sm),'target_desc':desc(tm),'source_neural_iou':float((sm&tm).sum()/(sm|tm).sum())})
# Exact validated previous authored chart labels must be reused (connectivity alone can split
# an originally shared chart into disconnected parts and falsely flag 14 filter conflicts).
size=4096;rr=coverage_input.read_bytes();assert rr[:4]==b'COV1'
ww,hh,nv,nf=struct.unpack_from('<4I',rr,4);assert (ww,hh,nv,nf)==(size,size,len(UV),len(Fi))
assert rr[20:20+nv*8]==(UV*size).astype('<f4').tobytes()
assert rr[20+nv*8:20+nv*8+nf*12]==Fi.astype('<u4').tobytes()
co=pathlib.Path('brow-patch.out');msg=subprocess.check_output(['./chart_coverage',str(coverage_input),str(co)],text=True).strip();print(msg,flush=True)
assert 'conservative_faces=147298' in msg and 'interchart_filter_conflicts=0' in msg
nn=size*size;cid=np.memmap(co,dtype='<i4',mode='r',shape=(size,size));cw=np.memmap(co,dtype='<f4',mode='r',shape=(size,size,2),offset=nn*4)
owned=cid>=0;py,px=np.where(owned);tri=cid[owned];w=cw[owned];bar3=np.column_stack([1-w.sum(1),w]).astype(np.float32)
# Only select texels whose actual surface projects into measured brow union; everything else exact.
patch=atlas.copy();changed_total=0;source_brow_count=0;source_skin_count=0
for st in range(0,len(tri),150000):
 sl=slice(st,min(st+150000,len(tri)));idx=Fi[tri[sl]];w=bar3[sl];pos=(Q[idx]*w[:,:,None]).sum(1);normal=(Nq[idx]*w[:,:,None]).sum(1);normal/=np.maximum(np.linalg.norm(normal,axis=1)[:,None],1e-12);xy=project(pos);x=xy[:,0];y=xy[:,1]
 xi=np.clip(np.floor(x).astype(int),0,723);yi=np.clip(np.floor(y).astype(int),0,723);vis=hit[yi,xi]&((depth[yi,xi]-pos[:,0])<.008)&(pos[:,0]<=depth[yi,xi]+.010)&(normal[:,0]>.05)
 rgb=atlas[py[sl],px[sl]].astype(np.float32)/255.;orig=rgb.copy()
 for q in configs:
  ok=vis&q['region'][yi,xi];ii=np.flatnonzero(ok)
  if not len(ii):continue
  xx=x[ii];yy=y[ii];tx=q['tx'];sx=q['sx'];tpos=np.clip((xx-tx.min())/max(1,tx.max()-tx.min()),-0.2,1.2);ssx=sx.min()+tpos*(sx.max()-sx.min())
  tt=np.interp(xx,tx,q['tt']);tb=np.interp(xx,tx,q['tb']);stp=np.interp(ssx,sx,q['st']);sbp=np.interp(ssx,sx,q['sb'])
  rel=(yy-tt)/np.maximum(tb-tt,2);ssy=stp+rel*np.maximum(sbp-stp,2)
  sx_i=np.clip(np.rint(ssx).astype(int),0,723);sy_i=np.clip(np.rint(ssy).astype(int),0,723)
  # Actual source pixels within observed brow and observed warm skin respectively.
  by=q['bi'][0,sy_i,sx_i];bx=q['bi'][1,sy_i,sx_i];ky=q['si'][0,sy_i,sx_i];kx=q['si'][1,sy_i,sx_i]
  # Interior brow uses true source detail when correspondence inside actual source mask; no fake sharp line.
  ib=q['source'][sy_i,sx_i];raw_sample=np.stack([map_coordinates(A[:,:,c],[ssy,ssx],order=1,mode='nearest',prefilter=False) for c in range(3)],1)/255.;bp=raw_sample.copy();bp[~ib]=A[by[~ib],bx[~ib]]/255.
  # Outside true generated brow, use actual directly corresponding adjacent source skin,
  # with source-observed existing boundary palette. Never repaint already clean skin broadly.
  skin=np.stack([map_coordinates(q['direct_skin'][:,:,c],[yy,xx],order=1,mode='nearest',prefilter=False) for c in range(3)],1)
  adjust=np.stack([map_coordinates(q['palette'][:,:,c],[yy,xx],order=1,mode='nearest',prefilter=False) for c in range(3)],1)
  skin=np.clip(skin+adjust,0,1)
  signed=map_coordinates(q['sd'],[yy,xx],order=1,mode='nearest',prefilter=False)
  brow_alpha=smooth((signed+.75)/1.5)
  target=srgb(linear(bp)*brow_alpha[:,None]+linear(skin)*(1-brow_alpha[:,None]))
  # Restrict source registration to source/target contour union with gentle 3px outer transition.
  boundary=distance_transform_edt(q['region']);wgt=smooth(boundary[yi[ii],xi[ii]]/4)*smooth((normal[ii,0]-.05)/.21)
  # Outside generated contour, clear only actual dark source contamination; existing clean
  # forehead/eyelid skin is not re-colored. This avoids a broad orange fringe.
  old=rgb[ii];dark_conf=smooth((skin[:,0]-old[:,0]-.055)/.12)*smooth((.73-old[:,0])/.12)
  wgt*=brow_alpha+(1-brow_alpha)*dark_conf
  rgb[ii]=srgb(linear(rgb[ii])*(1-wgt[:,None])+linear(target)*wgt[:,None])
  source_brow_count+=int(np.sum((brow_alpha>.95)&(wgt>.2)));source_skin_count+=int(np.sum((brow_alpha<.05)&(wgt>.2)))
 vals=np.uint8(np.clip(np.rint(rgb*255),0,255));patch[py[sl],px[sl]]=vals;changed_total+=int(np.any(vals!=np.uint8(np.rint(orig*255)),axis=1).sum())
assert 100<changed_total<.035*owned.sum()
assert int(np.sum(owned&(patch.max(2)==0)))==0
after=source_albedo(patch);Image.fromarray(after).save('brow-albedo-after.png')
metrics=[]
for q in configs:
 zone=q['region']&~eye_protect;tm=q['target']&zone
 bd=dark(before)&zone;ad=dark(after)&zone
 metrics.append({'source_brow':q['source_desc'],'generated_brow':q['target_desc'],'source_vs_generated_before_iou':q['source_neural_iou'],'albedo_dark_outside_generated_brow_before':int((bd&~tm).sum()),'albedo_dark_outside_generated_brow_after':int((ad&~tm).sum()),'albedo_brow_target_iou_before':float((bd&tm).sum()/max(1,(bd|tm).sum())),'albedo_brow_target_iou_after':float((ad&tm).sum()/max(1,(ad|tm).sum()))})
# Source geometry UV normals indices preserved exactly. Only existing PNG replaced.
mem=io.BytesIO();Image.fromarray(patch).save(mem,format='PNG');png=mem.getvalue();newb=bytearray(b[:off]);newb.extend(png);newb.extend(b'\0'*((-len(newb))%4));assert bytes(newb[:off])==b[:off]
j['bufferViews'][iv]['byteLength']=len(png);j['buffers'][0]['byteLength']=len(newb);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(newb))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(newb))+bytes([66,73,78,0])+newb)
receipt={'status':'HOLD_BROW_SEMANTIC_SOURCE_REVIEW','base_sha256':sha(base),'raw_geometry_sha256':sha(raw),'source_sha256':sha(source),'output_sha256':sha(out),'actual_source_neural_brow_contour_metrics':metrics,'changed_owned_atlas_texels':changed_total,'source_brow_texels':source_brow_count,'source_adjacent_skin_texels':source_skin_count,'all_147298_faces_filter_covered':True,'validated_coverage_input_sha256':sha(coverage_input),'geometry_uv_normal_index_prefix_exact':True,'eye_opening_guard':True,'source_visible_pixels_only':True,'observed_skin_ring_palette_and_dark_only_fringe':True,'no_fake_blur_or_sharp_line':True,'visual_approval':False,'game_registration':False}
pathlib.Path('brow-contour-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

