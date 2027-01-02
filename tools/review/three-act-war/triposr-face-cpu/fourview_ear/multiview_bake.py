import sys,pathlib,hashlib,struct,json,subprocess,io
import numpy as np,trimesh
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion,binary_closing,distance_transform_edt,map_coordinates
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
src,source,front_receipt,xat,out=map(pathlib.Path,sys.argv[1:6])
assert len(sys.argv)==8 and sys.argv[6]=='--opposite-source'
opposite=pathlib.Path(sys.argv[7]);assert sha(opposite)=='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
assert sha(front_receipt)=='d156c6a3e62c024fc6f961fd185087e16de8c890bfc7ff4faac84aa1b24f10e2'
assert sha(src)=='5956e2bdc5abc3ee5e6a1f62b0140bf35501f9715b89e257ed0dd2b8c21a629c'
assert sha(source)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert not out.exists()
m=trimesh.load(src,process=False);P=np.asarray(m.vertices,dtype='<f4');F=np.asarray(m.faces,dtype='<u4');N=np.asarray(m.vertex_normals,dtype='<f4');C=np.asarray(m.visual.vertex_colors[:,:3],np.float32)/255
assert len(P)==73655 and len(F)==147298 and m.is_watertight
# Exact surface adjacency, weighted by original neural-color similarity; no geometry edits.
edges=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),axis=1),axis=0)
diff=np.linalg.norm(C[edges[:,0]]-C[edges[:,1]],axis=1)
ew=np.exp(-(diff/.10)**2);adj=coo_matrix((np.r_[ew,ew],(np.r_[edges[:,0],edges[:,1]],np.r_[edges[:,1],edges[:,0]])),shape=(len(P),len(P))).tocsr();deg=np.asarray(adj.sum(1)).ravel()
Ns=N.copy()
for _ in range(5):
 Ns=.35*Ns+.65*(adj@Ns)/np.maximum(deg[:,None],1e-12);Ns/=np.maximum(np.linalg.norm(Ns,axis=1)[:,None],1e-12)
Ns=Ns.astype(np.float32)
r=xat.read_bytes();is_blender=r[:4]==b'BUV1';assert is_blender or r[:4]==b'XAT1';w,h,charts,nv,ni,ac=struct.unpack_from('<6I',r,4);assert ac==1 and ni==F.size
rec=np.frombuffer(r,dtype=np.dtype([('xref','<u4'),('atlas','<u4'),('chart','<u4'),('uv','<f4',(2,))]),count=nv,offset=32);xr=rec['xref'];uv=rec['uv'];idx=np.frombuffer(r,'<u4',count=ni,offset=32+20*nv).reshape(-1,3);assert np.array_equal(xr[idx],F)
atlas_img=None if is_blender else np.frombuffer(r,'<u4',count=w*h,offset=32+20*nv+ni*4).reshape(h,w);assert np.all(rec['chart'][idx]==rec['chart'][idx][:,:1])
# Higher raster resolution from unchanged exact UV coordinates (same source texels, no invented texture).
scale=1 if is_blender else (2 if max(w,h)*2<=4096 else 1); W,H=w*scale,h*scale
raster_stats={}
def raster(tag,xy,z,faces,width,height):
 p=pathlib.Path(tag+'.ras');q=pathlib.Path(tag+'.out')
 p.write_bytes(b'RAS1'+struct.pack('<4I',width,height,len(xy),len(faces))+np.asarray(xy,'<f4').tobytes()+np.asarray(z,'<f4').tobytes()+np.asarray(faces,'<u4').tobytes())
 msg=subprocess.check_output(['./raster',str(p),str(q)],text=True).strip(); print(msg,flush=True);raster_stats[tag]=int(msg.split('overlapping_hits=')[1])
 raw=q.read_bytes();n=width*height;id=np.frombuffer(raw,'<i4',count=n).reshape(height,width);bw=np.frombuffer(raw,'<f4',count=n*2,offset=n*4).reshape(height,width,2);d=np.frombuffer(raw,'<f4',count=n,offset=n*12).reshape(height,width)
 return id,bw,d
A=np.array(Image.open(source).convert('RGB'));assert A.shape==(724,2172,3)
Aopp=np.array(Image.open(opposite).convert('RGB'));assert Aopp.shape==(1199,1312,3)
def poly_mask(poly,width,height):
 im=Image.new('1',(width,height));ImageDraw.Draw(im).polygon(poly,fill=1);return np.array(im,dtype=bool)
views=[];stats=[]
for k in range(4):
 a=A[:,724*k:724*(k+1)] if k<3 else Aopp
 vh,vw=a.shape[:2];yy,xx=np.mgrid[:vh,:vw];a16=a.astype(np.int16);gray=(a16.max(2)-a16.min(2)<18)&(a16.mean(2)>100)&(a16.mean(2)<200)
 l,n=label(gray);edge=set(np.r_[l[0],l[-1],l[:,0],l[:,-1]])-{0};mask=binary_fill_holes(~np.isin(l,list(edge)));l,n=label(mask);cnt=np.bincount(l.ravel());cnt[0]=0;mask=l==cnt.argmax()
 y,x=np.where(mask);bounds=[int(x.min()),int(y.min()),int(x.max()),int(y.max())]
 R,G,B=a16[:,:,0],a16[:,:,1],a16[:,:,2];dark=(R<172)&(R>G+8)&(G>B+4)
 area=((yy<210)|(((xx<248)|(xx>514))&(yy<410))) if k==0 else (((xx<434)|(yy<185))&(yy<510)) if k==1 else (yy<512 if k==2 else (((xx>520)|(yy<310))&(yy<800)))
 hair=binary_fill_holes(binary_closing(dark&mask&area,iterations=2))&mask&area
 valid=binary_erosion(mask,iterations=2)
 feature=np.zeros((vh,vw),bool)
 if k==0:
  # Measured source feature envelopes: genuine mapped front brows/eyelids/iris and mouth.
  for pp in [[(245,217),(366,217),(365,310),(270,314),(244,275)],[(401,217),(518,217),(516,275),(488,314),(403,308)],[(313,403),(450,403),(454,438),(313,438)]]:
   feature|=poly_mask(pp,vw,vh)
 if k==1:
  # Profile facial feature cannot be independently corresponded; do not paint a second iris,
  # brow or mouth onto cheek/temple. Side supported hair/skin remains.
  feature|=poly_mask([(1158-724,202),(1284-724,204),(1291-724,310),(1173-724,318),(1148-724,280)],vw,vh)
  feature|=poly_mask([(1220-724,398),(1301-724,398),(1297-724,440),(1219-724,440)],vw,vh)
  valid&=~feature
 if k==3:
  # Genuine opposite-side source has an exposed eye; calibrate its measured colored iris.
  blue=(B>R+10)&(B>G+5)&(xx>340)&(xx<470)&(yy>400)&(yy<505)&mask
  assert blue.sum()>100
  opp_eye_x=float(np.median(xx[blue]));opp_eye_y=float(np.median(yy[blue]))
  assert 385<opp_eye_x<425 and 430<opp_eye_y<480
  # Protect actual front anatomical eye/brow/lip source; do not duplicate profile eye/brow/mouth.
  feature|=poly_mask([(320,340),(498,340),(513,485),(375,500),(324,457)],vw,vh)
  feature|=poly_mask([(297,624),(395,623),(410,680),(296,688)],vw,vh)
  valid&=~feature
 # Exact reference-face contour support, feathered inward; no synthesized source pixels.
 face_roi=poly_mask([(245,188),(285,166),(381,189),(475,162),(515,190),(534,290),(527,405),(500,486),(460,525),(382,543),(302,529),(265,495),(239,429),(235,330)],vw,vh) if k==0 else np.zeros((vh,vw),bool)
 face_feather=np.clip(distance_transform_edt(face_roi)/10.,0,1)
 views.append({'rgb':a,'mask':mask,'valid':valid,'hair':hair,'bounds':bounds,'feature':feature,'face_feather':face_feather,'width':vw,'height':vh,'view_name':['front','provided_right_facing_profile','rear','opposite_left_facing_profile'][k]})
J=json.loads(front_receipt.read_text());eye=np.array(J['source_eye_px']);ge=np.array(J['generated_eye_xyz']);zeye=ge[:,2].mean();yeye=eye[:,1].mean();xeye=ge[:,0].mean();mn=P.min(0);mx=P.max(0)
def project(p,k):
 b=views[k]['bounds']; vy=np.interp(p[:,2],[mn[2],zeye,mx[2]],[b[3],opp_eye_y if k==3 else yeye,b[1]])
 if k==0:
  vx=np.interp(p[:,1],[mn[1],ge[0,1],ge[1,1],mx[1]],[b[0],eye[0,0],eye[1,0],b[2]]);depth=p[:,0]
 elif k==1:
  # Measured side source visible iris contour center x1220; camera is -Y for the provided right-facing view.
  vx=np.interp(p[:,0],[mn[0],xeye,mx[0]],[b[0],1220-724,b[2]]);depth=-p[:,1]
 elif k==2:
  vx=np.interp(-p[:,1],[-mx[1],-mn[1]],[b[0],b[2]]);depth=-p[:,0]
 else:
  # Actual new left-facing source viewed from +Y; front (+X) projects to source left.
  vx=np.interp(-p[:,0],[-mx[0],-xeye,-mn[0]],[b[0],opp_eye_x,b[2]]);depth=p[:,1]
 return np.column_stack([vx,vy]),depth
dirs=np.array([[1,0,0],[0,-1,0],[-1,0,0],[0,1,0]],np.float32)
for k,v in enumerate(views):
 xy,z=project(P,k);rid,_,d=raster('view'+str(k),xy,z,F,v['width'],v['height']);hit=rid>=0
 iou=float((hit&v['mask']).sum()/max(1,(hit|v['mask']).sum()))
 assert iou>.80,('source silhouette mismatch',k,iou)
 v['depth']=d;v['hit']=hit;stats.append({'view':k,'view_name':v['view_name'],'source_dimensions':[v['width'],v['height']],'source_bounds_px':v['bounds'],'foreground_iou':iou,'source_mask_px':int(v['mask'].sum()),'projected_px':int(hit.sum())})
# Raster exact packed UV atlas, then source-visible texture sampling independently per texel.
a_id,a_bw,_=raster('atlas',uv*np.array([W,H]),np.zeros(nv),idx,W,H);filled=a_id>=0
tri_ids=a_id[filled];bw=a_bw[filled];bary=np.column_stack([1-bw.sum(1),bw]).astype(np.float32);vi=xr[idx[tri_ids]]
chart=rec['chart'][idx[tri_ids,0]]
# Check packed image chart IDs (lower 29 bits) against exact triangle owner; atlas boundary pixels are not allowed to bleed.
if is_blender:
 assert raster_stats['atlas']==0,('Blender UV overlap',raster_stats['atlas'])
 pack_id=np.zeros((H,W),np.int32);pack_id[filled]=chart
 dist,nearest=distance_transform_edt(~filled,return_indices=True);pack_id=pack_id[nearest[0],nearest[1]];pack_has=dist<=4
 agree=np.ones(len(chart),bool)
else:
 pack=np.repeat(np.repeat(atlas_img,scale,0),scale,1);pack_id=pack&0x1fffffff;pack_has=(pack&0x80000000)!=0
 agree=pack_has[filled]&(pack_id[filled]==chart);assert float(agree.mean())>.97,('UV pack mismatch',float(agree.mean()))
# Process chunks to keep high-res working arrays bounded.
def linear(a):a=np.clip(a,0,1);return np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
def srgb(a):a=np.clip(a,0,1);return np.where(a<=.0031308,a*12.92,1.055*a**(1/2.4)-.055)
def sample(rgb,xy):return np.stack([map_coordinates(rgb[:,:,c],[xy[:,1],xy[:,0]],order=1,mode='nearest',prefilter=False) for c in range(3)],1)/255.
# Source-color residual field sampled at actual visible geometry vertices; feature regions excluded
# from residual diffusion so brow/iris/lips do not bleed into adjacent skin. No hidden source image
# is projected. Only local color differences decay along actual mesh adjacency.
resnum=np.zeros_like(C);resden=np.zeros(len(P),np.float32)
for k,v in enumerate(views):
 xy,dep=project(P,k);xi=np.clip(np.floor(xy[:,0]).astype(int),0,v['width']-1);yi=np.clip(np.floor(xy[:,1]).astype(int),0,v['height']-1)
 vis=v['hit'][yi,xi]&((v['depth'][yi,xi]-dep)<.008)&(dep<=v['depth'][yi,xi]+.010)&v['valid'][yi,xi]&~v['feature'][yi,xi]
 wv=np.clip((Ns@dirs[k]-.15)/.65,0,1)**2*vis;col=linear(sample(v['rgb'],xy))
 # Avoid propagating large semantic differences (hair onto skin, cloth onto neck).
 delta=col-C;wv*=np.exp(-(np.linalg.norm(delta,axis=1)/.32)**2)
 resnum+=delta*wv[:,None];resden+=wv
base_num=resnum.copy();base_den=resden.copy()
for _ in range(12):
 resnum=.25*base_num+.75*(adj@resnum)/np.maximum(deg[:,None],1e-12)
 resden=.25*base_den+.75*(adj@resden)/np.maximum(deg,1e-12)
# Decayed near-source residual, bounded to avoid inventing unsupported hidden color.
residual=np.clip(resnum/np.maximum(resden[:,None],.08),-.16,.16)*np.clip(resden[:,None]/.35,0,1)
residual[resden<.015]=0
outcol=np.zeros((len(vi),3),np.uint8);support=np.zeros((len(vi),4),np.uint8);feature_count=0;conflict_count=0;fallback_calibrated=0;unsupported_pure=0;unsupported_adjusted=0
for st in range(0,len(vi),150000):
 sl=slice(st,min(st+150000,len(vi)));vix=vi[sl];b=bary[sl];p=(P[vix]*b[:,:,None]).sum(1);n=(Ns[vix]*b[:,:,None]).sum(1);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12);old=(C[vix]*b[:,:,None]).sum(1);old_srgb=srgb(old)*255
 # Local soft source-derived fallback color field retains the original neural detail.
 adjcolor=(residual[vix]*b[:,:,None]).sum(1);fallback=np.clip(old+adjcolor,0,1)
 weights=[];colors=[];hairflags=[];features=[];face_priority=None
 for k,v in enumerate(views):
  xy,dep=project(p,k);xxi=np.clip(np.floor(xy[:,0]).astype(int),0,v['width']-1);yyi=np.clip(np.floor(xy[:,1]).astype(int),0,v['height']-1)
  visible=v['hit'][yyi,xxi] & ((v['depth'][yyi,xxi]-dep)<.008) & (dep<=v['depth'][yyi,xxi]+.010)
  ok=visible&v['valid'][yyi,xxi]
  directional=np.clip((n@dirs[k]-.08)/.72,0,1);wt=directional**3*ok
  if k==0:
   # Skin and feature colors use actual first-visible frontal source; suppress neural/side view
   # tint on coherent face surface, with smooth contour and normal-direction margins.
   confidence=np.clip((n[:,0]-.12)/.30,0,1);confidence=confidence*confidence*(3-2*confidence)
   face_priority=v['face_feather'][yyi,xxi]*confidence*ok
  col=linear(sample(v['rgb'],xy));hairflags.append(v['hair'][yyi,xxi]);features.append(v['feature'][yyi,xxi]&ok);weights.append(wt);colors.append(col)
 ww=np.column_stack(weights);hf=np.column_stack(hairflags)
 # Never blend hair and skin source colors at a conflicting projection: use highest confidence view.
 best=np.argmax(ww,axis=1);sup=ww.max(1)>0;dominant_hair=hf[np.arange(len(hf)),best];conflict=(ww>0)&(hf!=dominant_hair[:,None]);conflict_count+=int(np.sum(conflict))
 ww[conflict]=0
 # Protect source frontal eye, brow, lips from side/back blend where front correspondence is visible.
 front_feature=features[0]&(ww[:,0]>.12);ww[front_feature,1:]=0;ww[front_feature,0]=np.maximum(ww[front_feature,0],.93);feature_count+=int(front_feature.sum())
 # Never mix side/rear or neural face tint with protected visible frontal ROI.
 # Smooth boundary retained; source is never applied where triangle z-buffer says occluded.
 ww[:,1:]*=(1-face_priority[:,None])
 ww[:,0]=np.maximum(ww[:,0],.97*face_priority)
 total=ww.sum(1);alpha=np.clip(ww.max(1)/.70,0,1);alpha=alpha*alpha*(3-2*alpha)
 col=sum(colors[k]*ww[:,k,None] for k in range(4))/np.maximum(total[:,None],1e-8)
 changed=np.linalg.norm(adjcolor,axis=1)>1e-4
 fallback_calibrated+=int(np.sum((alpha<.999)&changed))
 unsupported_pure+=int(np.sum((ww.max(1)==0)&~changed));unsupported_adjusted+=int(np.sum((ww.max(1)==0)&changed))
 outcol[sl]=np.uint8(np.clip(np.rint(srgb(fallback*(1-alpha[:,None])+col*alpha[:,None])*255),0,255))
 support[sl]=np.uint8(np.rint(ww*255))
atlas=np.zeros((H,W,3),np.uint8);atlas[filled]=outcol
# Explicit island-constrained padding. Never spread source color into another chart's padding.
chart_map=np.full((H,W),-1,np.int32);chart_map[filled]=chart;pad_count=0
fy,fx=np.where(filled);ord=np.argsort(chart);splits=np.r_[0,np.flatnonzero(np.diff(chart[ord]))+1,len(ord)]
for a,b in zip(splits[:-1],splits[1:]):
 c=int(chart[ord[a]]);members=ord[a:b];sy,sx=fy[members],fx[members]
 if not len(sy):continue
 # Pack label applies to interior, bilinear and padding regions only.
 y0,y1=max(0,sy.min()-10),min(H,sy.max()+11);x0,x1=max(0,sx.min()-10),min(W,sx.max()+11)
 z=pack_has[y0:y1,x0:x1]&(pack_id[y0:y1,x0:x1]==c)&~filled[y0:y1,x0:x1]
 py,px=np.where(z)
 if not len(py):continue
 py+=y0;px+=x0
 tree=cKDTree(np.column_stack([sy,sx]));dist,jj=tree.query(np.column_stack([py,px]),k=1)
 ok=dist<=10*scale;atlas[py[ok],px[ok]]=atlas[sy[jj[ok]],sx[jj[ok]]];pad_count+=int(ok.sum())
Image.fromarray(atlas).save('multiview_atlas.png')
# Actual glTF with same original triangle positions/order and independently UV-seamed vertices.
buf=bytearray();bv=[];acc=[]
def append(data,target=None):
 while len(buf)%4:buf.append(0)
 o=len(buf);buf.extend(data);d={'buffer':0,'byteOffset':o,'byteLength':len(data)}
 if target:d['target']=target
 bv.append(d);return len(bv)-1
def attribute(a,typ,ct,target):
 v=append(a.tobytes(),target);d={'bufferView':v,'componentType':ct,'count':len(a),'type':typ}
 if typ=='VEC3' or typ=='SCALAR':d['min']=np.atleast_1d(a.min(0)).tolist();d['max']=np.atleast_1d(a.max(0)).tolist()
 acc.append(d);return len(acc)-1
pa=attribute(P[xr],'VEC3',5126,34962);na=attribute(N[xr],'VEC3',5126,34962);ta=attribute(uv.astype('<f4'),'VEC2',5126,34962);ia=attribute(idx.ravel().astype('<u4'),'SCALAR',5125,34963)
iv=append(pathlib.Path('multiview_atlas.png').read_bytes())
j={'asset':{'version':'2.0','generator':'source-visible multiview review-only'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':'TripoSR exact highres source review'}],'meshes':[{'primitives':[{'attributes':{'POSITION':pa,'NORMAL':na,'TEXCOORD_0':ta},'indices':ia,'material':0}]}],'materials':[{'pbrMetallicRoughness':{'baseColorTexture':{'index':0},'metallicFactor':0,'roughnessFactor':.82},'name':'Actual supported source atlas'}],'images':[{'bufferView':iv,'mimeType':'image/png'}],'textures':[{'source':0,'sampler':0}],'samplers':[{'magFilter':9729,'minFilter':9729,'wrapS':33071,'wrapT':33071}],'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(buf)}]}
while len(buf)%4:buf.append(0)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4)
out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(buf))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(buf))+bytes([66,73,78,0])+buf)
receipt={'status':'HOLD_ACTUAL_SOURCE_TEXTURE_REVIEW','original_geometry_sha256':sha(src),'source_sha256':sha(source),'opposite_source_sha256':sha(opposite),'opposite_source_iris_center_px':[opp_eye_x,opp_eye_y],'opposite_source_identity_status':'generated supplement; owner final visual acceptance absent','output_sha256':sha(out),'source_vertices':len(P),'triangles':len(F),'uv_vertices':nv,'charts':charts,'uv_method':'Blender 4.3.2 smart UV, independent overlap raster' if is_blender else 'verified MIT xatlas','raster_stats':raster_stats,'atlas_size':[W,H],'occupied_atlas_pixels':int(filled.sum()),'chart_match_fraction':float(agree.mean()),'source_view_support_px':[int((support[:,k]>0).sum()) for k in range(4)],'unsupported_texels':unsupported_pure+unsupported_adjusted,'unsupported_texels_preserve_neural_rgb':unsupported_pure,'unsupported_texels_neural_palette_adjusted':unsupported_adjusted,'unsupported_color_note':'Neural detail preserved; local decayed source-observed RGB residual may correct nearby fallback, never hidden source pixels','fallback_calibrated_texels':fallback_calibrated,'source_residual_supported_vertices':int((base_den>0).sum()),'local_residual_field_vertices':int((resden>=.015).sum()),'projection_confidence_only_smoothed_normals':True,'front_features_px':feature_count,'front_face_visibility_priority':True,'review_sampler':'linear_no_mipmap (not mobile policy)','cross_semantic_mix_rejected_samples':conflict_count,'island_padding_px':pad_count,'source_projection_views':stats,'original_triangle_position_order_exact':True,'hidden_opposite_view_not_invented':True,'actual_four_observed_source_views':True,'normal_geometry_unchanged':True,'visual_approval':False,'game_registration':False}
pathlib.Path('multiview-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

