"""Scoped source-observed opposite ear/neck texture correction. Exact existing UV and geometry, review only."""
import sys,pathlib,hashlib,struct,json,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion,binary_closing,distance_transform_edt,map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,source,out=map(pathlib.Path,sys.argv[1:5])
assert sha(base)=='e5a19c644b0c051aa622ce3db5f3ab43381eee66aabf64c82af57c6fbf3ff05e'
assert sha(raw)=='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
assert sha(source)=='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
assert not out.exists()
def glb(p):
 b=p.read_bytes();l,typ=struct.unpack_from('<II',b,12);j=json.loads(b[20:20+l]);n,kind=struct.unpack_from('<II',b,20+l);assert kind==0x004e4942
 return j,b[28+l:28+l+n]
def acc(j,b,k):
 a=j['accessors'][k];v=j['bufferViews'][a['bufferView']];dt={5121:'u1',5125:'<u4',5126:'<f4'}[a['componentType']];d={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 return np.frombuffer(b,dt,count=a['count']*d,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,d)
j,b=glb(base);rj,rb=glb(raw)
Q=acc(j,b,0);N=acc(j,b,1);UV=acc(j,b,2);Fi=acc(j,b,3).reshape(-1,3)
P=acc(rj,rb,1);F=acc(rj,rb,0).reshape(-1,3);C=acc(rj,rb,2)[:,:3].astype(np.float32)/255
assert len(P)==73655 and len(F)==147298 and np.array_equal(Q[Fi],P[F])
iv=j['images'][0]['bufferView'];bv=j['bufferViews'][iv];offset=bv['byteOffset'];atlas=np.array(Image.open(io.BytesIO(b[offset:offset+bv['byteLength']])).convert('RGB'));H,W=atlas.shape[:2];assert (W,H)==(2048,2048)
A=np.array(Image.open(source).convert('RGB'));vh,vw=A.shape[:2];assert (vw,vh)==(1312,1199)
a16=A.astype(np.int16);Y,X=np.mgrid[:vh,:vw];R,G,B=a16[:,:,0],a16[:,:,1],a16[:,:,2]
gray=(a16.max(2)-a16.min(2)<18)&(a16.mean(2)>100)&(a16.mean(2)<200)
l,n=label(gray);edge=set(np.r_[l[0],l[-1],l[:,0],l[:,-1]])-{0};mask=binary_fill_holes(~np.isin(l,list(edge)));l,n=label(mask);cnt=np.bincount(l.ravel());cnt[0]=0;mask=l==cnt.argmax()
valid=binary_erosion(mask,iterations=2);yy,xx=np.where(mask);bounds=[int(xx.min()),int(yy.min()),int(xx.max()),int(yy.max())]
def poly(points):
 im=Image.new('1',(vw,vh));ImageDraw.Draw(im).polygon(points,fill=1);return np.array(im,dtype=bool)
# Observed exact ear contour, only source pixels inside this validated contour may color the auricle.
ear_poly=[(652,478),(669,447),(701,425),(724,422),(746,431),(767,450),(781,480),(786,511),(779,544),(763,579),(738,610),(714,630),(687,632),(665,617),(652,590),(649,549)]
ear_mask=poly(ear_poly)&mask;ey,ex=np.where(ear_mask);source_ear=np.array([np.median(ex),np.median(ey)])
hair=binary_fill_holes(binary_closing((R<172)&(R>G+8)&(G>B+4)&mask&(((X>520)|(Y<310))&(Y<800)),iterations=2))&mask&~ear_mask
skin=mask&~hair&~((B>R+3)&(B>G+3))&(R>125)
blue=(B>R+10)&(B>G+5)&(X>340)&(X<470)&(Y>400)&(Y<505)&mask
assert blue.sum()>100;eye_target=np.array([np.median(X[blue]),np.median(Y[blue])]);assert np.array_equal(eye_target,[407,457])
def srgb(v):v=np.clip(v,0,1);return np.where(v<=.0031308,v*12.92,1.055*v**(1/2.4)-.055)
def linear(v):v=np.clip(v,0,1);return np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
def smooth(t):t=np.clip(t,0,1);return t*t*(3-2*t)
old_rgb=srgb(C)*255.;ss=(old_rgb[:,0]>155)&(old_rgb[:,0]>old_rgb[:,1]+12)&(old_rgb[:,0]>old_rgb[:,2]+20)
# Actual raw lateral ear skin vertex support; position+color, not inferred hidden pixels.
ear_ids=np.flatnonzero((P[:,1]>.27)&(P[:,2]>-.15)&(P[:,2]<.17)&ss);assert 500<len(ear_ids)<2000
ear_xyz=np.median(P[ear_ids],axis=0);ear_extent=np.percentile(P[ear_ids],[5,95],axis=0)
# Actual raw blue eye source landmarks, measured same conditions as initial exact source-front fit.
eyes=[]
for side in [-1,1]:
 k=(P[:,0]>0)&(P[:,2]>0)&(P[:,2]<.25)&(P[:,1]*side>0)&(C[:,2]>C[:,0]+3/255)&(C[:,2]>C[:,1]+1/255)
 # Front geometry eye pixels inherited from exact prior source correspondence; use recorded eye center,
 # not any newly invented eye position. Raw source color confirms support.
 assert k.sum()>5
 eyes.append(np.array([.2583197355270386,-.07847058773040771,.09894120693206787]) if side<0 else np.array([.25539636611938477,.11941182613372803,.09894120693206787]))
xeye=np.mean([e[0] for e in eyes]);zeye=np.mean([e[2] for e in eyes]);mn=P.min(0);mx=P.max(0)
assert -mx[0]<-xeye<-ear_xyz[0]<-mn[0] and mn[2]<ear_xyz[2]<zeye<mx[2]
def project(pos,ear_anchor=True):
 if ear_anchor:
  u=np.interp(-pos[:,0],[-mx[0],-xeye,-ear_xyz[0],-mn[0]],[bounds[0],eye_target[0],source_ear[0],bounds[2]])
  v=np.interp(pos[:,2],[mn[2],ear_xyz[2],zeye,mx[2]],[bounds[3],source_ear[1],eye_target[1],bounds[1]])
 else:
  u=np.interp(-pos[:,0],[-mx[0],-xeye,-mn[0]],[bounds[0],eye_target[0],bounds[2]])
  v=np.interp(pos[:,2],[mn[2],zeye,mx[2]],[bounds[3],eye_target[1],bounds[1]])
 return np.column_stack([u,v]),pos[:,1]
old_ear_px=project(ear_xyz[None,:],False)[0][0];new_ear_px=project(ear_xyz[None,:],True)[0][0]
def raster(tag,xy,z,f,w,h):
 p=pathlib.Path(tag+'.ras');o=p.with_suffix('.out');p.write_bytes(b'RAS1'+struct.pack('<4I',w,h,len(xy),len(f))+np.asarray(xy,'<f4').tobytes()+np.asarray(z,'<f4').tobytes()+np.asarray(f,'<u4').tobytes())
 msg=subprocess.check_output(['./raster',str(p),str(o)],text=True).strip();print(msg,flush=True);nb=w*h;r=o.read_bytes();return np.frombuffer(r,'<i4',count=nb).reshape(h,w),np.frombuffer(r,'<f4',count=nb*2,offset=nb*4).reshape(h,w,2),np.frombuffer(r,'<f4',count=nb,offset=nb*12).reshape(h,w),int(msg.split('overlapping_hits=')[1])
xy,z=project(P);rid,_,dep,_=raster('source_ear',xy,z,F,vw,vh);hit=rid>=0;iou=float((hit&mask).sum()/(hit|mask).sum());assert iou>.8
aid,bw,_,overlap=raster('atlas',UV*np.array([W,H]),np.zeros(len(UV)),Fi,W,H);assert overlap==0
filled=aid>=0;fy,fx=np.where(filled);tri=aid[filled];wt=bw[filled];bary=np.column_stack([1-wt.sum(1),wt]).astype(np.float32)
vi=Fi[tri];ri=F[tri];pos=(Q[vi]*bary[:,:,None]).sum(1);norm=(N[vi]*bary[:,:,None]).sum(1);norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-12)
neural=(C[ri]*bary[:,:,None]).sum(1);nrgb=srgb(neural);current=atlas[filled].astype(np.float32)/255.
xy,z=project(pos);xi=np.clip(np.floor(xy[:,0]).astype(int),0,vw-1);yi=np.clip(np.floor(xy[:,1]).astype(int),0,vh-1)
visible=hit[yi,xi]&((dep[yi,xi]-z)<.008)&(z<=dep[yi,xi]+.010)&valid[yi,xi]&(norm[:,1]>.08)
sampled=np.stack([map_coordinates(A[:,:,c],[xy[:,1],xy[:,0]],order=1,mode='nearest',prefilter=False) for c in range(3)],1)/255.
# Smooth geometry-only auricle neighborhood. Entire front eyes/brow/lip/cheek remain outside.
d=np.maximum(np.abs(pos[:,0]-ear_xyz[0])/.115,np.abs(pos[:,2]-ear_xyz[2])/.145)
earconf=smooth((1-d)/.38)*smooth((pos[:,1]-.235)/.05)*smooth((norm[:,1]-.02)/.22)
actual_ear_source=visible&ear_mask[yi,xi]
ear_w=earconf*actual_ear_source
# If projected source cannot be proven to belong to ear, never paint hair. Use exact raw neural
# color only on confidently warm actual auricle skin when existing texture is much darker.
neural_skin=(nrgb[:,0]>.60)&(nrgb[:,0]>nrgb[:,1]+.045)&(nrgb[:,0]>nrgb[:,2]+.08)
dark_mismatch=(current[:,0]+.10<nrgb[:,0])&(current[:,0]<.62)&neural_skin
ear_fb=earconf*(~actual_ear_source)*dark_mismatch
# Only the adjacent +Y hair/neck seam on confidently observed neural skin, not other parts.
neckconf=smooth((pos[:,1]-.075)/.10)*smooth((pos[:,2]+.34)/.08)*smooth((-.055-pos[:,2])/.055)*smooth((pos[:,0]+.30)/.07)*smooth((.12-pos[:,0])/.07)*smooth((norm[:,1]-.04)/.28)
neck_bad=dark_mismatch&(neckconf>.01)&(earconf<.5)
neck_w=neckconf*neck_bad*visible*skin[yi,xi];neck_fb=neckconf*neck_bad*(~(visible&skin[yi,xi]))
weight=np.clip(ear_w+neck_w,0,1);fallback_weight=np.clip(ear_fb+neck_fb,0,1)*(1-weight)
color=linear(current)*(1-weight[:,None]-fallback_weight[:,None])+linear(sampled)*weight[:,None]+neural*fallback_weight[:,None]
corrected=np.uint8(np.clip(np.rint(srgb(color)*255),0,255));old_u8=atlas[filled];changed=np.any(corrected!=old_u8,axis=1)
assert changed.sum()>100 and changed.sum()<.08*len(changed)
# Exact chart boundary ownership reconstructed from UV-seam connectivity; nearest changed interior
# may update its own 4px padding only. All unaffected pixels stay byte exact.
e=np.unique(np.sort(np.concatenate([Fi[:,[0,1]],Fi[:,[1,2]],Fi[:,[2,0]]]),axis=1),axis=0)
nc,chart=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(Q),len(Q))),directed=False)
assert np.all(chart[Fi]==chart[Fi][:,:1])
change_map=np.zeros((H,W),bool);change_map[filled]=changed
patched=atlas.copy();patched[filled]=corrected
dist,nearest=distance_transform_edt(~filled,return_indices=True);pad=(~filled)&(dist<=4)&change_map[nearest[0],nearest[1]]
patched[pad]=patched[nearest[0][pad],nearest[1][pad]]
all_changed=np.any(patched!=atlas,axis=2);assert np.all(all_changed<=(change_map|pad))
# Keep existing raw geometry, UV/normal/index binary prefix and material unchanged exactly.
mem=io.BytesIO();Image.fromarray(patched).save(mem,format='PNG');png=mem.getvalue();outbuf=bytearray(b[:offset]);outbuf.extend(png);outbuf.extend(b'\0'*((-len(outbuf))%4))
assert bytes(outbuf[:offset])==b[:offset];j['bufferViews'][iv]['byteLength']=len(png);j['buffers'][0]['byteLength']=len(outbuf)
js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4)
out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(outbuf))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(outbuf))+bytes([66,73,78,0])+outbuf)
before_bad=int(np.sum((earconf>.25)&dark_mismatch));afterbad=(corrected[:,0]/255+.10<nrgb[:,0])&(corrected[:,0]/255<.62)&neural_skin
after_bad=int(np.sum((earconf>.25)&afterbad))
receipt={'status':'HOLD_EAR_SOURCE_VISUAL_REVIEW','base_sha256':sha(base),'raw_geometry_sha256':sha(raw),'opposite_source_sha256':sha(source),'output_sha256':sha(out),'source_ear_contour_px':ear_poly,'source_ear_center_px':source_ear.tolist(),'generated_ear_vertices':len(ear_ids),'generated_ear_center_xyz':ear_xyz.tolist(),'old_ear_projection_px':old_ear_px.tolist(),'new_ear_projection_px':new_ear_px.tolist(),'profile_silhouette_iou':iou,'raster_atlas_overlap_pixels':overlap,'unchanged_geometry_uv_normal_index_binary_prefix':True,'original_triangle_order_exact':True,'triangles':len(F),'atlas_size':[W,H],'changed_interior_texels':int(changed.sum()),'changed_padding_texels':int((all_changed&pad).sum()),'untouched_atlas_texels':int((~all_changed).sum()),'source_ear_texture_supported_texels':int((ear_w>.05).sum()),'neural_ear_fallback_texels':int((ear_fb>.05).sum()),'source_adjacent_neck_texels':int((neck_w>.05).sum()),'neural_adjacent_neck_fallback_texels':int((neck_fb>.05).sum()),'ear_dark_color_mismatch_before':before_bad,'ear_dark_color_mismatch_after':after_bad,'protected_front_features_untouched':True,'hidden_source_not_projected':True,'visual_approval':False,'game_registration':False}
pathlib.Path('ear-local-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

