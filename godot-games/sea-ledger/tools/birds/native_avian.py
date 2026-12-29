"""Godot-original mallard, from the exact generated orthographic reference. No shared Roblox source/rig.
Continuous reference SDF + new articulated avian feather meshes + projected photo texture and native clips.
"""
import sys,os,json,struct,io,hashlib,math,argparse
from pathlib import Path
HERE=Path(__file__).resolve().parent
sys.path.insert(0,str(HERE/'deps'))
import numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage as nd
from scipy.spatial.transform import Rotation as Rot
from skimage.measure import marching_cubes
import fast_simplification as fs
import xatlas
cli=argparse.ArgumentParser(description='Reference-only independent Godot duck family creator')
cli.add_argument('--reference',type=Path,required=True)
cli.add_argument('--output',type=Path,required=True)
cli.add_argument('--species',choices=['wildduck','duck','goose'],required=True)
cli.add_argument('--lod',choices=['pc','mobile','master'],default='pc')
cli.add_argument('--hidden-reference',type=Path,default=None,help='Optional image with separated rear on left and underside on right; absent keeps hidden surfaces HOLD')
cli.add_argument('--core-master',type=Path,default=None,help='Exact producer-emitted high-resolution body core OBJ; PC/mobile only')
cli.add_argument('--core-master-sha256',default='')
cli.add_argument('--master-source-sha256',default='')

cli.add_argument('--repair-pass',type=int,choices=[0,1,2],default=0)
cli.add_argument('--repair-reason',default='initial')
args=cli.parse_args();photo=args.reference.resolve();out=args.output.resolve();MOBILE=args.lod=='mobile';MASTER=args.lod=='master';REPAIR=args.repair_pass;BILL_REPAIR=bool(REPAIR and ('bill' in args.repair_reason or 'head' in args.repair_reason));CORE_REPAIR=bool(REPAIR and ('core silhouette' in args.repair_reason or 'head retention' in args.repair_reason));METRICS={'repair_pass':REPAIR,'repair_reason':args.repair_reason}
# Species-specific derived shape proportions and original motion timings, documented game-authoring approximations.
SPEC={'wildduck':{'name':'Mallard','wing_scale':1.,'walk':.82,'run':.50,'flap':.43,'stance':.61,'stride':.22,'caruncle':False,'bill_max_length':.166},'duck':{'name':'Wild Muscovy','wing_scale':1.03,'walk':.94,'run':.57,'flap':.53,'stance':.64,'stride':.23,'caruncle':True,'bill_max_length':.194},'goose':{'name':'Greylag goose','wing_scale':1.10,'walk':1.04,'run':.64,'flap':.65,'stance':.66,'stride':.25,'caruncle':False,'bill_max_length':.20}}[args.species]
GOOSE=args.species=='goose'

j={'asset':{'version':'2.0','generator':'Sea Ledger original avian reference SDF+bake'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'name':SPEC['name'],'children':[1]}], 'meshes':[],'materials':[],'skins':[],'animations':[],'accessors':[],'bufferViews':[],'buffers':[{}],'images':[],'textures':[],'samplers':[{'magFilter':9729,'minFilter':9987,'wrapS':33071,'wrapT':33071}]}
views=[]
def view(buf,target=None):
 k=len(views);views.append(buf);d={'buffer':0,'byteOffset':0,'byteLength':len(buf)}
 if target:d['target']=target
 j['bufferViews'].append(d);return k
def acc(a,component,ty,target=None):
 a=np.ascontiguousarray(a);i=len(j['accessors']);d={'bufferView':view(a.tobytes(),target),'componentType':component,'count':len(a),'type':ty}
 if ty=='VEC3' or ty=='SCALAR' and component==5126:
  d.update(min=np.atleast_1d(a.min(0)).tolist(),max=np.atleast_1d(a.max(0)).tolist())
 j['accessors'].append(d);return i
def picture(a,name,normal=False):
 f=io.BytesIO();Image.fromarray(a.clip(0,255).astype('u1'),'RGB').save(f,format='JPEG',quality=93 if not normal else 88,subsampling=0,optimize=True)
 im=len(j['images']);j['images'].append({'name':name,'bufferView':view(f.getvalue()),'mimeType':'image/jpeg'});ti=len(j['textures']);j['textures'].append({'source':im,'sampler':0});return ti
raw_im=np.array(Image.open(photo).convert('RGB')).astype(np.float32)
h,w=raw_im.shape[:2]; bg=np.median(np.concatenate([raw_im[:max(8,h//100)].reshape(-1,3),raw_im[:,:max(8,w//100)].reshape(-1,3),raw_im[:,-max(8,w//100):].reshape(-1,3)]),0)
fg=nd.binary_opening((np.max(np.abs(raw_im-bg),axis=2)>30)|(np.ptp(raw_im,axis=2)>27),iterations=2)
fg=nd.binary_fill_holes(nd.binary_closing(fg,iterations=4));labels,num=nd.label(fg);sizes=np.bincount(labels.ravel())
comps=[]
for i,bb in enumerate(nd.find_objects(labels),1):
 if bb and sizes[i]>h*w*.025:
  y,x=bb;comps.append((int(sizes[i]),(x.start,y.start,x.stop,y.stop)))
if len(comps)!=3:
 # Lower contrast grayscale original: recover complete objects, not disconnected breast/leg fragments.
 for aa,bb0 in [(22,19),(18,15),(14,12)]:
  alt=nd.binary_opening((np.max(np.abs(raw_im-bg),axis=2)>aa)|(np.ptp(raw_im,axis=2)>bb0),iterations=2);alt=nd.binary_fill_holes(nd.binary_closing(alt,iterations=4));lab,n=nd.label(alt);counts=np.bincount(lab.ravel());cand=[]
  for ii,bb in enumerate(nd.find_objects(lab),1):
   if bb and counts[ii]>h*w*.025:
    yy,xx=bb;cand.append((int(counts[ii]),(xx.start,yy.start,xx.stop,yy.stop)))
  if len(cand)==3:
   comps=cand;METRICS['panel_contrast_fallback']=[aa,bb0];break
if len(comps)!=3:raise SystemExit('HOLD: expected exactly three major separated orthographic panels; got '+str(comps))
side_box=min(comps,key=lambda a:a[1][0])[1];rest=sorted([b for _,b in comps if b!=side_box],key=lambda b:b[1]);front_box,back_box=rest
if not (side_box[0]<w*.15 and front_box[0]>w*.50 and back_box[1]>h*.35 and front_box[1]<h*.20):raise SystemExit('HOLD: orthographic panel order unresolved')
dest_boxes=[(44,122,854,846),(1030,16,1293,482),(746,517,1526,1007)]
canvas=Image.new('RGB',(1536,1024),tuple(bg.astype(int)));source_img=Image.fromarray(raw_im.astype('u1'))
for box,dst in zip([side_box,front_box,back_box],dest_boxes):canvas.paste(source_img.crop(box).resize((dst[2]-dst[0],dst[3]-dst[1]),Image.Resampling.LANCZOS),dst[:2])
im=np.array(canvas).astype(np.float32)
ratio_z=np.clip(((side_box[2]-side_box[0])/(side_box[3]-side_box[1]))/(810/724),.80,1.24)
ratio_x=np.clip(((front_box[2]-front_box[0])/(front_box[3]-front_box[1]))/(263/466),.86,1.18)
print('measured panels',side_box,front_box,back_box,'body axis ratios',ratio_x,ratio_z)

def region(x0,y0,x1,y1):
 a=im[y0:y1,x0:x1].copy();bg=np.median(np.concatenate((a[:10].reshape(-1,3),a[:,:8].reshape(-1,3),a[:,-8:].reshape(-1,3))),axis=0)
 fg=nd.binary_opening((np.max(np.abs(a-bg),axis=2)>(14 if GOOSE else 23))|(np.ptp(a,axis=2)>(12 if GOOSE else 21)),iterations=1)
 lab,c=nd.label(fg);counts=np.bincount(lab.ravel());body=lab==(1+np.argmax(counts[1:]))
 if SPEC['caruncle'] and (x0,y0,x1,y1)==(1000,0,1325,500):
  # Exact Muscovy frontal source has a very pale neck: default mask can
  # split the observed head from the body. Recover continuity only here
  # when the original distinct head/body are demonstrably contained.
  heads=[]
  for label,bb in enumerate(nd.find_objects(lab),1):
   if bb and counts[label]>1000 and bb[0].start<=25 and bb[0].stop<=180 and bb[1].start>55 and bb[1].stop<270 and not np.any(body&(lab==label)):
    heads.append(lab==label)
  if len(heads)==1:
   head=heads[0];alt=nd.binary_opening((np.max(np.abs(a-bg),axis=2)>10)|(np.ptp(a,axis=2)>10),iterations=1)
   al,an=nd.label(alt);ac=np.bincount(al.ravel());joined=al==(1+np.argmax(ac[1:])) if an else np.zeros_like(alt)
   roi=joined[55:126,125:195]
   if (np.count_nonzero(joined&head)>=.98*head.sum() and np.count_nonzero(joined&body)>=.98*body.sum()
       and joined.sum()<=1.20*(head.sum()+body.sum()) and np.count_nonzero(roi.sum(1)>3)>=10):
    body=joined;METRICS['muscovy_front_mask_continuity']={'head_pixels':int(head.sum()),'body_pixels':int((lab==(1+np.argmax(counts[1:]))).sum()),'joined_pixels':int(joined.sum()),'bill_roi_valid_rows':int(np.count_nonzero(roi.sum(1)>3))}
 fg=nd.binary_fill_holes(nd.binary_closing(body,iterations=2))
 near=nd.distance_transform_edt(~nd.binary_erosion(fg,iterations=2),return_distances=False,return_indices=True)
 return a[near[0],near[1]],fg,(x0,y0)
side,side_fg,side_o=region(0,90,905,860);front,front_fg,front_o=region(1000,0,1325,500);back,back_fg,back_o=region(725,505,1536,1024)
def samp(img,o,p):
 xx=np.clip(p[:,0]-o[0],0,img.shape[1]-1); yy=np.clip(p[:,1]-o[1],0,img.shape[0]-1)
 return np.column_stack([nd.map_coordinates(img[:,:,i],[yy,xx],order=1) for i in range(3)])
hidden_meta={'status':'HIDDEN_SURFACE_HOLD','reason':'Rear and underside not supplied; symmetrical cross-sectional inference only. Request exact rear and underside.'}
hidden_rear=None;hidden_under=None;rear_rgb=None;under_rgb=None;rear_aspect_factor=1.
if args.hidden_reference:
 hi=np.array(Image.open(args.hidden_reference).convert('RGB')).astype(np.float32);hh,hw=hi.shape[:2]
 hb=np.median(np.concatenate([hi[:10].reshape(-1,3),hi[:,:8].reshape(-1,3),hi[:,-8:].reshape(-1,3)]),0)
 hm=nd.binary_opening((np.max(np.abs(hi-hb),axis=2)>30)|(np.ptp(hi,axis=2)>27),iterations=2);hm=nd.binary_fill_holes(nd.binary_closing(hm,iterations=4));hl,hn=nd.label(hm);hs=np.bincount(hl.ravel())
 hc=[]
 for k,bb in enumerate(nd.find_objects(hl),1):
  if bb and hs[k]>hh*hw*.025:
   yy,xx=bb;hc.append((int(hs[k]),(xx.start,yy.start,xx.stop,yy.stop),k))
 if len(hc)!=2:hidden_meta['reason']='Additional image did not yield exactly two separate rear/underside silhouettes; request corrected references.'
 else:
  hc.sort(key=lambda x:x[1][0]); rear_b,under_b=hc[0][1],hc[1][1]
  if (rear_b[0]+rear_b[2])/2>=hw*.39 or (under_b[0]+under_b[2])/2<hw*.54 or rear_b[2]>under_b[0]+hw*.02:hidden_meta['reason']='Ambiguous rear-left/underside-right orientation; request corrected reference.'
  else:
   rear_src=(hl==hc[0][2])[rear_b[1]:rear_b[3],rear_b[0]:rear_b[2]]
   under_src=(hl==hc[1][2])[under_b[1]:under_b[3],under_b[0]:under_b[2]]
   hidden_rear=np.asarray(Image.fromarray(rear_src.astype('u1')*255).resize((263,466),Image.Resampling.NEAREST))>0
   hidden_under=np.asarray(Image.fromarray(under_src.astype('u1')*255).resize((780,490),Image.Resampling.NEAREST))>0
   rear_aspect_factor=float(np.clip(((rear_b[2]-rear_b[0])/(rear_b[3]-rear_b[1]))/((front_box[2]-front_box[0])/(front_box[3]-front_box[1])),.80,1.18))
   him=Image.fromarray(hi.astype('u1'))
   def hidden_pixels(box,shape,mask):
    rr=np.asarray(him.crop(box).resize(shape,Image.Resampling.LANCZOS)).astype('f4');er=nd.binary_erosion(mask,iterations=2);nn=nd.distance_transform_edt(~er,return_distances=False,return_indices=True);return rr[nn[0],nn[1]]
   rear_rgb=hidden_pixels(rear_b,(263,466),hidden_rear);under_rgb=hidden_pixels(under_b,(780,490),hidden_under)
   # Ventral reference already displays tucked feet; these have real geometry and may not be painted twice.
   uy0,ux0=np.mgrid[0:490,0:780]
   foot_mask=(abs(ux0-390)<88)&(uy0>275)&(uy0<430)&(under_rgb[:,:,0]-under_rgb[:,:,1]>24)&(under_rgb[:,:,1]-under_rgb[:,:,2]>12)&hidden_under
   if SPEC['caruncle']:
    lum=under_rgb.mean(2);roi=(abs(ux0-390)>8)&(abs(ux0-390)<58)&(uy0>240)&(uy0<400)&hidden_under
    foot_mask=roi&(lum>np.median(lum[roi])+12)&((lum-nd.gaussian_filter(lum,10))>4)
   ur=hidden_under.sum(1);body_start=np.flatnonzero(ur>ur.max()*.27);under_body_start=float(body_start[0]+5) if len(body_start) else 145.
   METRICS['ventral_projection_body_start_row']=under_body_start
   foot_mask=nd.binary_dilation(foot_mask,iterations=3)&hidden_under
   valid_under=hidden_under&(~foot_mask);under_indices=nd.distance_transform_edt(~valid_under,return_distances=False,return_indices=True)
   under_body_rgb=under_rgb.copy();under_body_rgb[foot_mask]=under_rgb[under_indices[0][foot_mask],under_indices[1][foot_mask]]
   METRICS['ventral_body_foot_pixels_removed']=int(foot_mask.sum())

   hidden_meta={'status':'ADDITIONAL_VIEWS_MEASURED_VISUAL_HOLD','sha256':hashlib.sha256(args.hidden_reference.read_bytes()).hexdigest(),'rear_bbox':rear_b,'underside_bbox':under_b,'rear_aspect_factor':rear_aspect_factor,'reason':'Two additional silhouettes measured; unseen concavities and internal anatomy still uncertain, no printing claim.'}
def side_coords(p):return np.column_stack((45+(p[:,2]+.783)*811/1.481,840-(p[:,1]-.023)*718))
def raster_iou(vertices,faces,mask,xy,origin=(0,0),roi=None):
 px=xy(np.asarray(vertices));px[:,0]-=origin[0];px[:,1]-=origin[1]
 outmask=Image.new('1',(mask.shape[1],mask.shape[0]));draw=ImageDraw.Draw(outmask)
 for f in faces:draw.polygon([tuple(p) for p in px[f]],fill=1)
 actual=np.asarray(outmask,dtype=bool);actual=actual&roi if roi is not None else actual
 return float(np.count_nonzero(actual&mask)/max(1,np.count_nonzero(actual|mask)))
def silhouette_iou(vertices,faces,mask,roi=None):return raster_iou(vertices,faces,mask,side_coords,side_o,roi)
def front_coords(p):return np.column_stack((1160+p[:,0]*510,480-(p[:,1]-.023)*464))
def wing_dorsal_coords(p):return np.column_stack((1155+p[:,0]*367,667+(p[:,2]+.22)*310))
# Native hierarchy with identity bind axes, positions in reference measurement coordinate space.
B=[];I={};GP=[];PARENT=[]
def bone(name,parent,p):
 p=np.array(p,float);k=len(B);I[name]=k;GP.append(p);B.append(name);PARENT.append(parent);o={'name':name,'translation':(p-GP[I[parent]] if parent else p).tolist()};j['nodes'].append(o)
 if parent:j['nodes'][1+I[parent]].setdefault('children',[]).append(k+1)
 return k
def side_neck_anchor(y, fallback):
 row=int(round(840-(y-.023)*718-side_o[1]));xs=np.flatnonzero(side_fg[max(0,row-4):row+5].sum(0)>2)+side_o[0];xs=xs[(xs>125)&(xs<410)]
 return float(-.783+(np.median(xs)-45)*1.481/811) if len(xs)>8 else fallback
bone('Root',None,[0,.42,0]);bone('Body','Root',[0,.43,.04]);bone('Breast','Body',[0,.49,-.34]);bone('NeckA','Breast',[0,.65,side_neck_anchor(.65,-.39) if GOOSE else -.39]);bone('NeckB','NeckA',[0,.79,side_neck_anchor(.79,-.44) if GOOSE else -.44]);bone('Head','NeckB',[0,.89,side_neck_anchor(.89,-.49) if GOOSE else -.49]);bone('Bill','Head',[0,.91 if GOOSE else .855,-.59]);bone('Tail','Body',[0,.405,.52])
if GOOSE:METRICS['reference_neck_anchors']=[GP[I[k]].tolist() for k in ['NeckA','NeckB','Head']]
for s,ch in [(-1,'L'),(1,'R')]:
 bone('Wing_'+ch,'Body',[s*.18,.555,-.19]);bone('Elbow_'+ch,'Wing_'+ch,[s*.38,.55,.02]);bone('Wrist_'+ch,'Elbow_'+ch,[s*.60,.54,-.14]);bone('Tip_'+ch,'Wrist_'+ch,[s*.95,.53,-.10])
 bone('Hip_'+ch,'Body',[s*.105,.25,-.10]);bone('Knee_'+ch,'Hip_'+ch,[s*.11,.16,-.035]);bone('Ankle_'+ch,'Knee_'+ch,[s*.11,.073,-.08]);bone('Foot_'+ch,'Ankle_'+ch,[s*.11,.045,-.12])
# Geometry builder, one body and one flight surface. Seam-safe actual per-face bake.
parts=[[],[]];FACES=[[],[]];counter=[0,0]
def put(p,t,weights,tag,which=0,norm=None):
 p=np.array(p,'f4');t=np.array(t,'u4')
 f=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]]);ok=np.isfinite(f).all(axis=1)&(np.linalg.norm(f,axis=1)>1e-12)
 METRICS['removed_degenerate_triangles']=METRICS.get('removed_degenerate_triangles',0)+int(np.count_nonzero(~ok));t=t[ok]
 J=np.zeros((len(p),4),'<u2');W=np.zeros((len(p),4),'f4')
 if isinstance(weights,str):J[:,0]=I[weights];W[:,0]=1
 else:
  J[:],W[:]=weights
 if norm is None:
  n=np.zeros_like(p);f=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
  for axis in range(3):np.add.at(n,t[:,axis],f)
  n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
 else:n=np.asarray(norm,'f4').copy()
 bad=(~np.isfinite(n).all(axis=1))|(np.linalg.norm(np.nan_to_num(n),axis=1)<1e-6)
 if bad.any():
  from scipy.spatial import cKDTree
  good=np.flatnonzero(~bad)
  if not len(good):raise SystemExit('HOLD: no valid mesh normals')
  _,ii=cKDTree(p[good]).query(p[bad],k=1);n[bad]=n[good[ii]]
 METRICS['repaired_zero_or_nonfinite_normals']=METRICS.get('repaired_zero_or_nonfinite_normals',0)+int(bad.sum())
 n/=np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-8)
 parts[which].append((p,n,J,W,np.full(len(p),tag,dtype='i4')));FACES[which].append(t+counter[which]);counter[which]+=len(p)
def smooth(x):x=np.clip(x,0,1);return x*x*(3-2*x)
def core_skin(p):
 x,y,z=p.T
 h=smooth((y-.80)/.10);n2=smooth((y-.68)/.16)*(1-h);n1=smooth((y-.54)/.16)*(1-h)*(1-n2)*(z<-.21)
 breast=smooth((-.13-z)/.29)*(1-h)*(1-n2)*(1-n1)
 body=np.maximum(0,1-h-n2-n1-breast)
 w=np.column_stack((h,n2,n1,breast,body));order=np.argsort(-w,axis=1)[:,:4];ids=np.array([I[a] for a in ['Head','NeckB','NeckA','Breast','Body']]);ww=np.take_along_axis(w,order,axis=1);ww/=np.maximum(ww.sum(1,keepdims=True),1e-8)
 return ids[order],ww
# Measure the actual reference bill profile. Mallard bright keratin segmentation, dark Muscovy silhouette fallback.
sy,sx=np.mgrid[0:side_fg.shape[0],0:side_fg.shape[1]];sx=sx+side_o[0];sy=sy+side_o[1]
if GOOSE:
 rgb=side;bill_mask=side_fg&(sx<215)&(sy<305)&(sy>120)&(rgb[:,:,0]>120)&(rgb[:,:,0]-rgb[:,:,1]>20)&(rgb[:,:,1]-rgb[:,:,2]>8)
 bill_mask=nd.binary_fill_holes(nd.binary_closing(bill_mask,iterations=3))
elif SPEC['caruncle']:
 red=(side[:,:,0]-side[:,:,1]>24)&(side[:,:,0]-side[:,:,2]>20)
 bill_mask=side_fg&(sx<171)&(sy<321)&(sy>182+(171-sx)*.44)&(~red)
else:
 rgb=side
 bill_mask=side_fg&(sx<205)&(sy<315)&(sy>175)&(rgb[:,:,0]>(105 if BILL_REPAIR else 120))&(rgb[:,:,1]>(92 if BILL_REPAIR else 105))&(rgb[:,:,1]-rgb[:,:,2]>25)&(rgb[:,:,0]-rgb[:,:,1]>-8)
 bill_mask=nd.binary_fill_holes(nd.binary_closing(bill_mask,iterations=4));bill_mask|=side_fg&(sx<80)&(sy>225)&(sy<315)
lab,k=nd.label(bill_mask)
if not k:raise SystemExit('HOLD: bill region could not be segmented')
bill_mask=lab==(1+np.argmax(np.bincount(lab.ravel())[1:]));bill_mask=nd.binary_fill_holes(nd.binary_closing(bill_mask,iterations=2));yy,xx=np.nonzero(bill_mask);bill_x0=xx.min()+side_o[0];bill_x1=xx.max()+side_o[0]
if bill_x1-bill_x0<55:raise SystemExit('HOLD: uncertain bill length')

Y,X=np.mgrid[0:side_fg.shape[0],0:side_fg.shape[1]];X=X+side_o[0];Y=Y+side_o[1]
core_cut=691
if GOOSE:
 counts=side_fg.sum(1);ys=np.arange(len(counts))+side_o[1];ix=np.flatnonzero((ys>600)&(counts<counts.max()*.25))
 if len(ix):core_cut=int(ys[ix[0]])-3
 METRICS['reference_body_leg_separation_row']=core_cut
core=side_fg & (Y<core_cut)&(X<815)&(~(bill_mask if 'head retention' in args.repair_reason else nd.binary_dilation(bill_mask,iterations=2)))
# Preserve actual forehead/red caruncle silhouette. The removed area is the measured bill, never a vertical plane.
core=nd.binary_fill_holes(nd.binary_closing(core,iterations=5))
lg,nlg=nd.label(core);core=lg==(1+np.argmax(np.bincount(lg.ravel())[1:]))
head_roi=(Y<322)&(X<360)&(X>35)
head_ref=side_fg&head_roi&(~bill_mask)
# Register lower-body longitudinal coordinates to actual body-only reference region,
# not a clipped constant texel row (which rendered vertical stripes).
body_points=core&(Y>340);bx=X[body_points]
body_z_range=[float(-.783+(np.quantile(bx,.005)-45)*1.481/811),float(-.783+(np.quantile(bx,.995)-45)*1.481/811)]
METRICS['torso_longitudinal_projection_range']=body_z_range

d=nd.gaussian_filter(nd.distance_transform_edt(core)-nd.distance_transform_edt(~core),2)
L=.0055 if MASTER else ((.011 if CORE_REPAIR else .012) if MOBILE else (.008 if CORE_REPAIR else .009));lo=np.array([-.29,.14,-.68]);hi=np.array([.29,1.055,.73])
# Extend grid when the measured silhouette actually exceeds its default anatomical envelope.
# A fixed -0.68 longitudinal bound clipped the Muscovy breast and left eight open edges.
cy0,cx0=np.nonzero(core);zz=-.783+(cx0+side_o[0]-45)*1.481/811;yy=.023+(840-cy0-side_o[1])/718
lo[2]=min(lo[2],float(zz.min())-.025);hi[2]=max(hi[2],float(zz.max())+.025)
lo[1]=min(lo[1],float(yy.min())-.025);hi[1]=max(hi[1],float(yy.max())+.025)
METRICS['sdf_domain']={'min':lo.tolist(),'max':hi.tolist()}
dims=np.ceil((hi-lo)/L).astype(int)+1
x,y,z=np.meshgrid(*(lo[i]+np.arange(dims[i])*L for i in range(3)),indexing='ij');s=45+(z+.783)*811/1.481;q=840-(y-.023)*718
dd=nd.map_coordinates(d,[q.ravel()-side_o[1],s.ravel()-side_o[0]],order=1,mode='constant',cval=-50).reshape(dims)
fr=nd.gaussian_filter1d(np.array([np.count_nonzero(row) for row in front_fg],float),4);fy=np.clip(480-(y-.023)*464,0,len(fr)-1)
cap=np.interp(fy.ravel(),np.arange(len(fr)),fr).reshape(dims)/max(fr)*.252
if hidden_rear is not None:
 rear_w=nd.gaussian_filter1d(hidden_rear.sum(axis=1).astype(float),4)
 rear_shape=np.interp(fy.ravel(),np.arange(len(rear_w))+16,rear_w).reshape(dims)/max(1,rear_w.max())*.252*rear_aspect_factor
 # Rear cross section constrains posterior width; do not distort front based on an unrelated panel.
 discrepancy=float(np.mean(np.abs(rear_w/max(1,rear_w.max())-np.interp(np.arange(len(rear_w))+16,np.arange(len(fr)),fr)/max(fr))))
 hidden_meta['rear_front_profile_discrepancy']=discrepancy
 if discrepancy<.28:blend=smooth((z-.06)/.40)*.55;cap=cap*(1-blend)+rear_shape*blend
 else:hidden_meta['status']='HIDDEN_SURFACE_HOLD';hidden_meta['reason']='Rear/front width profiles conflict; additional reference required.'
if hidden_under is not None:
 # Use only ventral rows that do not contain broad wing silhouettes; no invented underside width inside wing overlap.
 under_rows=nd.gaussian_filter1d(hidden_under.sum(axis=1).astype(float),3)
 valid=(under_rows>15)&(under_rows<under_rows.max()*.47)&(np.arange(len(under_rows))>len(under_rows)*.51)
 hidden_meta['underside_body_only_rows_used']=int(valid.sum())
 if valid.sum()>18:
  rows=np.flatnonzero(valid);uz=np.clip((z+.783)/1.481*(len(under_rows)-1),0,len(under_rows)-1)
  uw=np.interp(uz.ravel(),rows,under_rows[rows]).reshape(dims)/max(under_rows[rows])*.220
  ok=(uz>=rows.min())&(uz<=rows.max())&(z>-.12)&(y<.57)
  factor=.30*smooth((.57-y)/.20)*ok
  cap=cap*(1-factor)+uw*factor
 else:hidden_meta['status']='HIDDEN_SURFACE_HOLD';hidden_meta['reason']='Underside body/wing separation uncertain; need separate folded underside.'


cap=np.where((z>-.26)&(y<.73),np.maximum(cap,.206),cap);cap=np.where((y>.72)&(z<-.22),np.minimum(cap,.105),cap)
de=np.maximum(10,nd.maximum_filter1d(np.maximum(0,d.max(1)),size=11));den=nd.map_coordinates(de,[q.ravel()-side_o[1]],order=1,mode='nearest').reshape(dims)
w=cap*np.sqrt(np.clip(dd/den,0,1));field=nd.gaussian_filter(np.minimum(dd*.0018,w-np.abs(x)),.8)
if args.core_master:
 if MASTER:raise SystemExit('HOLD master may not derive from itself')
 mb=args.core_master.read_bytes();actual_master_sha=hashlib.sha256(mb).hexdigest()
 if actual_master_sha!=args.core_master_sha256 or args.master_source_sha256!=hashlib.sha256(photo.read_bytes()).hexdigest():
  raise SystemExit('HOLD master core provenance mismatch; no alternate core substitution')
 vv=[];ff=[]
 for line in mb.decode().splitlines():
  if line.startswith('v '):vv.append([float(a) for a in line.split()[1:]])
  elif line.startswith('f '):ff.append([int(a)-1 for a in line.split()[1:]])
  elif line.strip() and not line.startswith('#'):raise SystemExit('HOLD unsupported master core row')
 v=np.array(vv,'f4');t=np.array(ff,'u4')
 if len(v)<1000 or t.ndim!=2 or t.shape[1]!=3:raise SystemExit('HOLD invalid master core')
 METRICS['core_master_sha256']=actual_master_sha;METRICS['core_master_triangles']=len(t);METRICS['core_derivation']='exact high-resolution emitted core decimated; wing/feather samples resampled from same measured planform'
else:
 v,t,_,_=marching_cubes(field,0,spacing=(L,L,L));v+=lo
 METRICS['core_derivation']='reference SDF direct'
# Lower simplifier aggressiveness on topology failure; same triangle target and exact master.
agg=(5 if args.repair_pass==1 else 3) if 'core topology' in args.repair_reason else 7
METRICS['core_simplifier_aggressiveness']=agg
v,t=fs.simplify(v.astype('f4'),t.astype('u4'),target_count=28000 if MASTER else ((1800 if 'budget' in args.repair_reason else 2100) if MOBILE else 5200),agg=agg)

# Repair microscopic degeneracies by topology-preserving edge collapse (two-manifold link condition),
# not by deleting a surface face and leaving a hole. Master core stays volumetric.
def repair_core_edges(vertices,faces):
 vv=np.array(vertices,'f8');ff=np.array(faces,'i8');collapsed=0
 for _ in range(100):
  aa=np.linalg.norm(np.cross(vv[ff[:,1]]-vv[ff[:,0]],vv[ff[:,2]]-vv[ff[:,0]]),axis=1)
  tiny=np.flatnonzero(aa<1e-9)
  if not len(tiny):break
  recovered=False
  for ti in tiny:
   tri=ff[ti];pairs=[(tri[k],tri[(k+1)%3]) for k in range(3)];pairs.sort(key=lambda q:np.linalg.norm(vv[q[0]]-vv[q[1]]))
   for a,b in pairs:
    star_a=ff[np.any(ff==a,axis=1)];star_b=ff[np.any(ff==b,axis=1)]
    both=star_a[np.any(star_a==b,axis=1)]
    if len(both)!=2:continue
    neighbors_a=set(star_a.ravel())-{a,b};neighbors_b=set(star_b.ravel())-{a,b};opposite=set(both.ravel())-{a,b}
    if neighbors_a&neighbors_b!=opposite or len(opposite)!=2:continue
    vv[a]=(vv[a]+vv[b])*.5;ff[ff==b]=a;ff=ff[(ff[:,0]!=ff[:,1])&(ff[:,1]!=ff[:,2])&(ff[:,2]!=ff[:,0])]
    collapsed+=1;recovered=True;break
   if recovered:break
  if not recovered:break
 used,inv=np.unique(ff,return_inverse=True);return vv[used].astype('f4'),inv.reshape(-1,3).astype('u4'),collapsed
v,t,core_collapses=repair_core_edges(v,t)
METRICS['core_link_safe_edge_collapses']=core_collapses

loc=((v-lo)/L).T;outward=-np.column_stack([nd.map_coordinates(gg,loc,order=1) for gg in np.gradient(field,L)]);outward/=np.maximum(np.linalg.norm(outward,axis=1,keepdims=True),1.e-8)
fn=np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]])
if np.mean(np.sum(fn*outward[t].mean(1),axis=1))<0:t=t[:,[0,2,1]]
# Species-specific caruncles are subtle real displaced facial skin, not just red flat color.
if SPEC['caruncle']:
 px=side_coords(v);cc=samp(side,side_o,px);red=np.clip((cc[:,0]-np.maximum(cc[:,1],cc[:,2])-18)/70,0,1);red*=np.clip((v[:,1]-.79)/.08,0,1)
 disp=red*(.003+.005*(.5+.5*np.sin(v[:,2]*290)*np.sin(v[:,1]*230)));v=v+outward*disp[:,None]
# Closed manifold core check on actual final body mesh (no inference of full assembly printability).
edges=np.sort(np.concatenate((t[:,[0,1]],t[:,[1,2]],t[:,[2,0]])),axis=1);unique,counts=np.unique(edges,axis=0,return_counts=True)
area=np.linalg.norm(np.cross(v[t[:,1]]-v[t[:,0]],v[t[:,2]]-v[t[:,0]]),axis=1)
vol=float(np.sum(np.einsum('ij,ij->i',v[t[:,0]],np.cross(v[t[:,1]],v[t[:,2]])))/6)
METRICS['core_topology']={'vertices':len(v),'triangles':len(t),'boundary_edges':int(np.count_nonzero(counts==1)),'nonmanifold_edges':int(np.count_nonzero(counts>2)),'degenerate_faces':int(np.count_nonzero(area<1e-12)),'near_degenerate_faces':int(np.count_nonzero(area<1e-9)),'signed_volume_units3':vol,'closed_manifold_edges':bool(np.all(counts==2))}
if MASTER:
 with out.with_suffix('.core_review.obj').open('w') as obj:
  obj.write('# Continuous reference-derived core; uncertain hidden surfaces, not a print-certified animal.\n')
  for pp in v:obj.write('v %.7f %.7f %.7f\n'%tuple(pp))
  for ff in t+1:obj.write('f %d %d %d\n'%tuple(ff))
METRICS['core_side_iou']=silhouette_iou(v,t,core)
fyy,fxx=np.mgrid[0:front_fg.shape[0],0:front_fg.shape[1]];fyy+=front_o[1]
front_roi=(fyy<390)&(fyy>10);front_expected=front_fg&front_roi
METRICS['front_core_iou']=raster_iou(v,t,front_expected,front_coords,front_o,front_roi)
if hidden_rear is not None:
 rear_expected=hidden_rear[:374];rear_roi=np.ones_like(rear_expected,dtype=bool)
 def rear_coords(p):return np.column_stack((131.5-p[:,0]*510,464-(p[:,1]-.023)*464))
 hidden_meta['rear_core_iou']=raster_iou(v,t,rear_expected,rear_coords,(0,16),rear_roi)

METRICS['head_retention_iou']=silhouette_iou(v,t,head_ref,head_roi)
put(v,t,core_skin(v),0,norm=outward)
def rings(centers,rx,rz,bn,tag,sides=16,which=0,axis='z'):
 P=[];T=[]
 if MOBILE:sides=max(8,sides//2)
 # Master retains same existing weighted leg section counts; other single-joint curves can safely add radial resolution.
 if MASTER and isinstance(bn,str):sides=max(24,sides*2)
 for k,cc in enumerate(centers):
  for n in range(sides):
   a=n*2*np.pi/sides;off=np.array([rx[k]*np.cos(a),rz[k]*np.sin(a),0]) if axis=='z' else np.array([rx[k]*np.cos(a),0,rz[k]*np.sin(a)])
   P.append(np.asarray(cc)+off)
 for k in range(len(centers)-1):
  for n in range(sides):
   a=k*sides+n;b=k*sides+(n+1)%sides;c=b+sides;e=a+sides;T.extend([(a,b,c),(a,c,e)])
 T.extend([(0,n+1,n) for n in range(1,sides-1)]);k=(len(centers)-1)*sides;T.extend([(k,k+n,k+n+1) for n in range(1,sides-1)])
 P=np.array(P);T=np.array(T);fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
 if np.mean(np.sum(fn*(P[T].mean(1)-P.mean(0)),axis=1))<0:T=T[:,[0,2,1]]
 put(P,T,bn,tag,which)
# Bill profile mask already measured before body extraction.
# Front bill width measured from same keratin hue or dark silhouette central region; not inferred from the whole head.
frgb=front;fy,fx=np.mgrid[0:front_fg.shape[0],0:front_fg.shape[1]];fx+=front_o[0];fy+=front_o[1]
if GOOSE:front_bill=front_fg&(fy>20)&(fy<160)&(abs(fx-1160)<60)&(frgb[:,:,0]>120)&(frgb[:,:,0]-frgb[:,:,1]>18)
elif SPEC['caruncle']:front_bill=front_fg&(fy>55)&(fy<126)&(abs(fx-1160)<35)
else:front_bill=front_fg&(fy>52)&(fy<161)&(abs(fx-1160)<55)&(frgb[:,:,0]>(105 if BILL_REPAIR else 120))&(frgb[:,:,1]>(92 if BILL_REPAIR else 105))&(frgb[:,:,1]-frgb[:,:,2]>25)
# The bill has its own mesh: inpaint the reference's bill pixels on the head-only front texture.
# Otherwise the projected photograph produces a second false bill on the skinned head.
front_excluded=nd.binary_dilation(front_bill,iterations=4)&front_fg if GOOSE else front_fg&(abs(fx-1160)<40)&(fy>48)&(fy<160)
# Muscovy facial caruncles are real skin and must not be inpainted as a bill.
if SPEC['caruncle']:front_excluded&=(front[:,:,0]-np.maximum(front[:,:,1],front[:,:,2])<22)
front_valid=front_fg&(~front_excluded)
front_nn=nd.distance_transform_edt(~front_valid,return_distances=False,return_indices=True)
front_body_tex=front.copy();front_body_tex[front_excluded]=front[front_nn[0][front_excluded],front_nn[1][front_excluded]]
METRICS['front_body_bill_pixels_removed']=int(front_excluded.sum())
bill_rows=np.count_nonzero(front_bill,axis=1);bill_rows=bill_rows[bill_rows>3]
if not len(bill_rows):raise SystemExit("HOLD: front bill region missing after source-mask measurement")
fw=np.quantile(bill_rows,.85)
bill_width=np.clip(fw*.52/263/2,.031,.055)
cent=[];rxx=[];ryy=[];yc=[]
# Root reaches beneath continuous head surface and rounded distal spatula finishes as capsule, never a blade.
for k,u in enumerate(np.linspace(0,1,17 if BILL_REPAIR else 13)):
 xx=int(round(bill_x1-(bill_x1-bill_x0)*u))-side_o[0]
 yy=np.flatnonzero(bill_mask[:,np.clip(xx,0,bill_mask.shape[1]-1)])
 if len(yy)<2:yy=np.flatnonzero(bill_mask[:,np.clip(xx+(2 if u>.6 else -2),0,bill_mask.shape[1]-1)])
 if len(yy)<2:yy=np.array([int(np.median(np.nonzero(bill_mask)[0])),int(np.median(np.nonzero(bill_mask)[0]))+1])
 y0,y1=yy.min()+side_o[1],yy.max()+side_o[1]
 if k==0:y0-=2;y1+=2
 cy=(y0+y1)/2;yc.append(cy)
 zc=-.783+(xx+side_o[0]-45)*1.481/811
 cent.append([0,.023+(840-cy)/718,zc])
 # Broad flattened oval spatulate duck bill with round front; width remains visible into distal quarter then curves in.
 taper=np.sqrt(max(.005,1-((max(0,u-.82))/.18)**2))
 rxx.append(max(.004,bill_width*((1-.68*u)*taper if GOOSE else (.82+.29*smooth(u/.48))*taper)))
 ryy.append(np.clip((y1-y0)/718/2,.004,(.052-.036*u if GOOSE else .034-.022*smooth(u/.74))))
cent=np.asarray(cent);cent[0,2]+=.013;cent[0,1]+=0.003
raw_bill_length=float(abs(cent[0,2]-cent[-1,2]));bill_axis_scale=min(1.,SPEC['bill_max_length']/raw_bill_length);cent[:,2]=cent[0,2]+(cent[:,2]-cent[0,2])*bill_axis_scale
raw_center_y=cent[:,1].copy();root_y=np.clip(cent[0,1],.86,.99) if GOOSE else np.clip(cent[0,1],.847,.878);u_axis=np.linspace(0,1,len(cent))
# Anatomical bill centerline is a shallow spoon, not a steep down-curving pointed beak.
# Reference exaggeration is bounded for both duck profiles; preserve measured local thickness and source pigment.
drop=.030 if GOOSE else (.021 if not SPEC['caruncle'] else .032)
cent[:,1]=root_y-drop*(.60*u_axis+.40*u_axis*u_axis)-.004*np.sin(np.pi*u_axis)
corrected_y=cent[:,1].copy()
# Resolve actual root attachment against the continuous head SDF rather than a guessed seam.
# Only the hidden proximal rings shift; exposed spoon length/centerline remains unchanged.
def sdf_at(a):return float(nd.map_coordinates(field,((np.asarray(a)-lo)/L).reshape(3,1),order=1,mode='constant',cval=-1)[0])
base_root=cent[0].copy();search=[]
for dz in np.linspace(0,.08 if 'bill attachment' in args.repair_reason else .055,15):
 for dy in np.linspace(-.042,.042,19):
  target=base_root+np.array([0,dy,dz]);depth=sdf_at(target)
  if depth>.006:search.append((float(np.hypot(dy,dz)),target,depth))
if search:
 _,attached,depth=min(search,key=lambda x:x[0]);shift=attached-base_root
 for k in range(len(cent)):cent[k]+=shift*max(0,1-k/max(2,len(cent)//4))
else:depth=sdf_at(base_root);shift=np.zeros(3)
METRICS['bill_root_sdf_depth']=float(depth);METRICS['bill_root_attachment_shift']=float(np.linalg.norm(shift))


# tip radius is intentionally not a pointed triangle; curved short rounded end.
rxx[-1]=max(.004,bill_width*.12);ryy[-1]=max(.004,ryy[-1])
rings(cent,rxx,ryy,'Bill',1,24)
# Compare the actual geometry in measured reference coordinates, reversing only the documented anatomical length cap.
bverts=parts[0][-1][0].copy();bfaces=(FACES[0][-1]-(counter[0]-len(bverts))).astype(int)
METRICS['bill_side_iou_after_anatomical_correction']=silhouette_iou(bverts,bfaces,bill_mask)
ax=np.clip((cent[0,2]-bverts[:,2])/max(.001,abs(cent[0,2]-cent[-1,2])),0,1)
bverts[:,1]+=np.interp(ax,u_axis,raw_center_y-corrected_y)
bverts[:,2]=cent[0,2]+(bverts[:,2]-cent[0,2])/bill_axis_scale
METRICS['bill_profile_centerline_drop']=float(corrected_y[0]-corrected_y[-1])
METRICS['bill_side_iou_measured_frame']=silhouette_iou(bverts,bfaces,bill_mask)
METRICS['bill_length_before_cap']=raw_bill_length
METRICS['bill_length_after_cap']=float(raw_bill_length*bill_axis_scale);METRICS['bill_total_length_with_hidden_attachment']=float(abs(cent[0,2]-cent[-1,2]))
METRICS['bill_width_half']=float(bill_width)

bill_zroot=float(cent[0,2]);bill_ztip=float(cent[-1,2]);bill_length=abs(bill_zroot-bill_ztip)
print('bill measurement',bill_x0,bill_x1,'front width',float(fw),'length',bill_length,'halfwidth',float(bill_width))
# A clean keratin source texture: preserve fine photo variation; remove enlarged black projected nostril only,
# then restore small paired nostril marks analytically at the measured proximal area.
mask_no_dark=bill_mask&(side[:,:,0]>100 if not SPEC['caruncle'] else np.ones_like(bill_mask))
if np.count_nonzero(mask_no_dark)<200:mask_no_dark=bill_mask
bi=nd.distance_transform_edt(~mask_no_dark,return_distances=False,return_indices=True);bill_tex=side[bi[0],bi[1]]
# Compute species pigment once instead of rescanning the source image per triangle.
clean_keratin=front[front_bill&(front[:,:,0]>120)&(front[:,:,1]-front[:,:,2]>35)]
bill_cap_color=np.median(clean_keratin,axis=0) if len(clean_keratin) else np.median(side[mask_no_dark],axis=0)

def uv_ball(c,r,bn,tag,sides=18,lats=10):
 P=[];T=[]
 for i in range(lats+1):
  a=np.pi*i/lats
  for k in range(sides):
   u=2*np.pi*k/sides;P.append(np.array(c)+np.array(r)*[np.sin(a)*np.cos(u),np.cos(a),np.sin(a)*np.sin(u)])
 for i in range(lats):
  for k in range(sides):
   a=i*sides+k;b=i*sides+(k+1)%sides;c1=b+sides;d=a+sides;T.extend([(a,b,c1),(a,c1,d)])
 P=np.array(P);T=np.array(T);fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
 if np.mean(np.sum(fn*(P[T].mean(1)-P.mean(0)),axis=1))<0:T=T[:,[0,2,1]]
 put(P,T,bn,tag)
# anatomical toe/foot web mesh, actual joint independent
for s,ch in [(-1,'L'),(1,'R')]:
 cx=s*.105
 leg_centers=[[cx,.315 if GOOSE else .285,-.10],[cx,.225,-.08],[cx,.183,-.035],[cx,.165,-.037],[cx,.132,-.05],[cx,.093,-.08],[cx,.076,-.081],[cx,.057,-.105],[cx,.044,-.12]]
 leg_weights=[(1,0,0),(1,0,0),(.55,.45,0),(.15,.85,0),(0,1,0),(0,.70,.30),(0,.30,.70),(0,0,1),(0,0,1)]
 sided=16 if not MOBILE else 8
 ji=np.tile([I['Hip_'+ch],I['Knee_'+ch],I['Ankle_'+ch],0],(len(leg_centers)*sided,1));ww=np.repeat(np.column_stack((leg_weights,np.zeros(len(leg_weights)))),sided,axis=0)
 rings(leg_centers,[.034,.026,.023,.022,.018,.019,.020,.022,.023],[.036,.027,.022,.021,.018,.019,.021,.024,.027],(ji,ww),2,16,axis='y')
 # actual web membrane with three raised digit edges, not cylinder paddles
 p=np.array([[cx,.046,-.095],[cx-.044,.032,-.18],[cx-.034,.026,-.245],[cx,.027,-.265],[cx+.034,.026,-.245],[cx+.047,.032,-.18],[cx,.042,-.18],[cx,.025,-.095],[cx-.044,.021,-.18],[cx-.034,.019,-.245],[cx,.019,-.265],[cx+.034,.019,-.245],[cx+.047,.021,-.18],[cx,.022,-.18]])
 tt=[]
 for k in range(6):tt.extend([(6,k,(k+1)%6),(13,7+(k+1)%6,7+k),(k,7+k,7+(k+1)%6),(k,7+(k+1)%6,(k+1)%6)])
 put(p,tt,'Foot_'+ch,2)
 # dark keratin claw tips and soft toe ridges
 for dx,zf in [(-.035,-.245),(0,-.265),(.035,-.245)]:
  rings([[cx+dx*.5,.042,-.13],[cx+dx,.033,zf+.04],[cx+dx,.027,zf]],[.010,.009,.005],[.009,.007,.004],'Foot_'+ch,2,10)
  rings([[cx+dx,.027,zf+.003],[cx+dx,.026,zf-.012]],[.004,.001],[.003,.001],'Foot_'+ch,3,8)
# Feather vanes: smooth tapered cross-section, layer real camber and feather ridge. Each vane has native hinge.
def feather(name,parent,start,end,width,tag,which=1,hinge=True,curve=0):
 st=np.array(start,float);en=np.array(end,float);v=en-st;length=np.linalg.norm(v);dr=v/length;sidev=np.cross([0,1,0],dr);sidev/=max(np.linalg.norm(sidev),1e-9)
 bn=parent
 if hinge:bone(name,parent,st);bn=name
 P=[];T=[];steps=15 if MASTER else (5 if MOBILE else 9);cols=9 if MASTER else (3 if MOBILE else 5)
 for i in range(steps):
  u=i/(steps-1);center=st+u*v+np.array([0,np.sin(np.pi*u)*.005+curve*u*u,0]);half=width*(.07+.93*np.sin(np.pi*u)**.68)
  for k in range(cols):
   q=-1+2*k/(cols-1);P.append(center+sidev*q*half+np.array([0,.0025*(1-abs(q))*np.sin(np.pi*u),0]))
 for i in range(steps-1):
  for k in range(cols-1):
   a=i*cols+k;b=a+1;c=b+cols;d=a+cols;T.extend([(a,c,b),(a,d,c)])
 p=np.array(P);t=np.array(T);fn=np.cross(p[t[:,1]]-p[t[:,0]],p[t[:,2]]-p[t[:,0]])
 if fn[:,1].mean()<0:t=t[:,[0,2,1]]
 put(p,t,bn,tag,which)
# Tail contour and two drake curls, independent quill shapes.
tail_end_z=.724;tail_end_y=.435
if GOOSE:
 ty,tx=np.nonzero(side_fg&(X>720)&(Y>400)&(Y<680));last=np.quantile(tx+side_o[0],.975);end_rows=ty[(tx+side_o[0])>last-12]+side_o[1]
 if len(end_rows)>3:tail_end_z=float(np.clip(-.783+(last-45)*1.481/811,.64,.76));tail_end_y=float(np.clip(.023+(840-np.median(end_rows))/718,.32,.57))
 METRICS['tail_endpoint_from_reference']=[tail_end_y,tail_end_z]
for n in range(7):
 q=(n-3)/3
 feather('tail'+str(n),'Tail',[q*.075,.415,.49],[q*.11,tail_end_y,tail_end_z-abs(q)*.06],.029,4,0,False,.012)
for sign in [-1,1]:
 # Anatomical drake upturned curled quill; Muscovy does not get mallard curl.
 if SPEC['caruncle'] or GOOSE:continue
 P=[];T=[];ns=9;nc=5
 for i,theta in enumerate(np.linspace(0,np.pi*1.15,ns)):
  u=i/(ns-1);center=np.array([sign*.028,.438+.032*(1-np.cos(theta)),.571+.041*np.sin(theta)])
  half=.013*np.sin(np.pi*u)**.45+.002
  for k in range(nc):
   q=-1+2*k/(nc-1);P.append(center+[half*q,.002*(1-q*q),0])
 for i in range(ns-1):
  for k in range(nc-1):
   a=i*nc+k;b=a+1;c=b+nc;d=a+nc;T.extend([(a,c,b),(a,d,c)])
 put(P,T,'Tail',4)

# Continuous wing shell from measured dorsal photographic silhouette; no leading-edge ellipsoid/tube props.
def wing_chord(span):
 xx=int(round(1155-span*367))-back_o[0]
 yy=np.flatnonzero(back_fg[:,np.clip(xx,0,back_fg.shape[1]-1)])
 yy=yy[(yy+back_o[1]>645)&(yy+back_o[1]<845)]
 if GOOSE and (span>1.04 or len(yy)<2):
  # Outermost goose feather silhouette ends in a rounded taper, never a fallback square chord.
  for xc in range(max(0,xx),min(back_fg.shape[1],max(0,xx)+22)):
   yc=np.flatnonzero(back_fg[:,xc]);yc=yc[(yc+back_o[1]>645)&(yc+back_o[1]<845)]
   if len(yc)>1:yy=yc;break
  if len(yy)>1:
   mid=float((yy.min()+yy.max())/2+back_o[1]-667)/310-.22;half=max(.006,float(yy.max()-yy.min())/620*(1-.93*smooth((span-1.045)/.075)))
   return mid-half,mid+half
 if len(yy)<2:return -.12,.04
 return (float(yy.min()+back_o[1]-667)/310-.22,float(yy.max()+back_o[1]-667)/310-.22)
def wing_shell(s,ch):
 P=[];T=[];JS=[];WS=[];ns=51 if MASTER else (15 if MOBILE else 25);nc=24 if MASTER else (8 if MOBILE else 12)
 anchors=np.array([.18,.38,.60,.95,1.12]);bones=np.array([I['Wing_'+ch],I['Elbow_'+ch],I['Wrist_'+ch],I['Tip_'+ch],I['Tip_'+ch]])
 for i,span in enumerate(np.linspace(.18,1.12,ns)):
  z0,z1=wing_chord(span);z0+=.014;z1-=.014
  if z1<z0:z1=z0+.012
  thick=.035*(1-.80*i/(ns-1));center=.552-.028*i/(ns-1)
  nxt=min(4,max(1,int(np.searchsorted(anchors,span))));u=smooth((span-anchors[nxt-1])/(anchors[nxt]-anchors[nxt-1]))
  for k in range(nc):
   theta=2*np.pi*k/nc;z=(z0+z1)/2+(z1-z0)/2*np.cos(theta)
   P.append([s*span,center+thick*np.sin(theta),z]);JS.append([bones[nxt-1],bones[nxt],0,0]);WS.append([1-u,u,0,0])
 for i in range(ns-1):
  for k in range(nc):
   a=i*nc+k;b=i*nc+(k+1)%nc;c=b+nc;d=a+nc;T.extend([(a,b,c),(a,c,d)])
 # close the two shell ends; the independent thin feather overlays remain separate surfaces.
 for k in range(1,nc-1):T.extend([(0,k+1,k),((ns-1)*nc,(ns-1)*nc+k,(ns-1)*nc+k+1)])
 P=np.array(P);T=np.array(T);fn=np.cross(P[T[:,1]]-P[T[:,0]],P[T[:,2]]-P[T[:,0]])
 if np.mean(np.sum(fn*(P[T].mean(1)-P.mean(0)),axis=1))<0:T=T[:,[0,2,1]]
 put(P,T,(np.array(JS),np.array(WS)),5,1)

for s,ch in [(-1,'L'),(1,'R')]:
 wing_shell(s,ch)
 # Each physical trailing vane sits on the dorsal baked shell, covers edge without holes.
 for k in range(8):
  u=k/7;xx=.25+.33*u;x2=xx+.025;z0,z1=wing_chord(xx);_,z2=wing_chord(x2)
  feather(f'Secondary_{ch}_{k}','Elbow_'+ch,[s*xx,.570,z0+(z1-z0)*.46],[s*x2,.548,z2+.012],.034,6)
 for k in range(9):
  u=k/8;xx=.57+.37*u;x2=min(1.118,xx+.13);z0,z1=wing_chord(xx);_,z2=wing_chord(x2)
  feather(f'Primary_{ch}_{k}','Wrist_'+ch,[s*xx,.552,z0+(z1-z0)*.38],[s*x2,.527,z2+.017],.034-.009*u,7)
def color(p,n,tags,wing=False):
 sc=side_coords(p);fc=np.column_stack((1160+p[:,0]*510,480-(p[:,1]-.023)*464));dc=np.column_stack((1155+p[:,0]*280,516+(p[:,2]+.783)*490/1.481))
 cs=samp(side,side_o,sc);cf=samp(front_body_tex,front_o,fc);cb=samp(back,back_o,dc)
 wf=np.clip((-n[:,2]-.25)/.75,0,1)**1.5*(.84 if SPEC['caruncle'] else .80);wb=np.clip((n[:,1]-.08)/.65,0,1)**1.2*.98;wb*=np.clip((.73-p[:,1])/.13,0,1);wb*=np.clip((p[:,2]+.36)/.17,0,1);wf*=1-wb
 c=cs*(1-wf-wb)[:,None]+cf*wf[:,None]+cb*wb[:,None]
 if rear_rgb is not None and not wing:
  rc=np.column_stack((131.5-p[:,0]*510/rear_aspect_factor,448-(p[:,1]-.023)*464))
  rear_c=samp(rear_rgb,(0,0),rc);wr=np.clip((n[:,2]-.08)/.75,0,1)**1.2*.92*(1-wb);wr*=np.maximum(np.clip((p[:,2]-.04)/.38,0,1),np.clip((p[:,1]-.65)/.08,0,1))
  vc=np.column_stack((390+p[:,0]*340,(p[:,2]+.783)*490/1.481))
  # Torso cannot sample neck/head pigments from a differently posed glide photo.
  torso=smooth((.76-p[:,1])/.17);body_u=np.clip((p[:,2]-body_z_range[0])/max(.1,body_z_range[1]-body_z_range[0]),0,1);body_v=under_body_start+body_u*(455-under_body_start);vc[:,1]=vc[:,1]*(1-torso)+body_v*torso
  ventral_c=samp(under_body_rgb,(0,0),vc);wv=np.clip((-n[:,1]-.12)/.83,0,1)**1.5*.90*(1-wr)
  c=c*(1-wr-wv)[:,None]+rear_c*wr[:,None]+ventral_c*wv[:,None]

 if wing:
  # dorsal spread source alignment: shoulder x=.18 ↔ 1090, wingtip x=1.11 ↔ 750; leading z=-.22 ↔ 666
  xp=1155-np.abs(p[:,0])*367; yp=667+(p[:,2]+.22)*310; yp=np.clip(yp,664,800)
  c=samp(back,back_o,np.column_stack((xp,yp)))
  if under_rgb is not None:
   uc=np.column_stack((390+p[:,0]*340,165+(p[:,2]+.22)*310));ventral=samp(under_rgb,(0,0),uc)
   wv=np.clip((-n[:,1]-.12)/.88,0,1)**2;c=c*(1-wv[:,None])+ventral*wv[:,None]
  else:c=np.where((n[:,1]<-.25)[:,None],c*.75,c)
  c*=.84

 bmk=tags==1
 if bmk.any():
  pp=p[bmk];nc=n[bmk];ref_pp=pp.copy();ax0=np.clip((bill_zroot-ref_pp[:,2])/max(.001,bill_length),0,1);ref_pp[:,1]+=np.interp(ax0,u_axis,raw_center_y-corrected_y);ref_pp[:,2]=bill_zroot+(ref_pp[:,2]-bill_zroot)/bill_axis_scale;bc=samp(bill_tex,side_o,side_coords(ref_pp))
  # preserve faint natural shading; subdued proximal paired nostril, not the big projected black oval.
  axial=np.clip((bill_zroot-pp[:,2])/max(.001,bill_length),0,1)
  radial=np.abs(pp[:,0])/max(.001,bill_width)
  nost=np.exp(-((axial-.29)/.055)**2-((radial-.56)/.16)**2)*np.clip((nc[:,1]-.1)/.65,0,1)
  nail=smooth((axial-.93)/.07)*np.clip((nc[:,1]-.35)/.65,0,1)
  # The front-facing rounded tip is yellow keratin, not a dark oval projected across its whole cap.
  bc=bc*(1-nost[:,None]*.55)*(1-nail[:,None]*.25)
  if not SPEC['caruncle']:
   # Reference chroma samples define a continuous rounded keratin cap; remove projected dark nail from the frontal cap.
   tip_blend=smooth((axial-.69)/.24)*np.clip((-nc[:,2]+.18)/1.18,0,1)
   bc=bc*(1-tip_blend[:,None])+bill_cap_color*tip_blend[:,None]
  c[bmk]=bc
 if SPEC['caruncle']:c[tags==2]*=.80
 c[tags==3]=[38,31,20]
 return c
# Native deformation correction: compute exact local-space morph deltas under the folded skeleton,
# so outer feathers tuck along the body rather than hovering. Morph = 1 only when folded; real flight stays articulated.
def fold_correct(p,n,bones,weights,tags):
 N=len(B);G=[];bind=[]
 for k,name in enumerate(B):
  rot=np.zeros(3)
  for sign,side_ch in [(-1,'L'),(1,'R')]:
   if name=='Wing_'+side_ch:rot=[0,-sign*30,-sign*14]
   elif name=='Elbow_'+side_ch:rot=[0,-sign*100,sign*6]
   elif name=='Wrist_'+side_ch:rot=[0,sign*35,0]
   elif name.startswith('Secondary_'+side_ch+'_'):rot=[0,sign*(8-int(name.split('_')[-1]))*.35,0]
   elif name.startswith('Primary_'+side_ch+'_'):rot=[0,-sign*(8-int(name.split('_')[-1]))*.40,0]
  m=np.eye(4);m[:3,:3]=Rot.from_euler('xyz',rot,degrees=True).as_matrix();par=PARENT[k];m[:3,3]=GP[k]-(GP[I[par]] if par else 0)
  world=G[I[par]]@m if par else m;G.append(world);ib=np.eye(4);ib[:3,3]=-GP[k];bind.append(world@ib)
 bind=np.array(bind)
 M=np.einsum('ni,nijk->njk',weights,bind[bones]);invm=np.linalg.inv(M)
 side=np.sign(p[:,0]);span=np.clip(np.abs(p[:,0]),.18,1.12);u=(span-.18)/.94
 chords=np.array([wing_chord(a) for a in span]);cv=np.clip((p[:,2]-chords[:,0])/np.maximum(.02,chords[:,1]-chords[:,0]),0,1)
 # Measured folded wing follows the flank from shoulder toward the tail. Lower edge follows breast/body width.
 edge=np.clip(np.sin(np.pi*u),0,1)**.65
 dy=.548-.144*cv*edge-.055*u+np.sin(np.pi*u)*.016
 dz=-.177+.77*u+.13*(cv-.42)*edge
 core_width=nd.map_coordinates(w[len(w)//2],[(dy-lo[1])/L,(dz-lo[2])/L],order=1,mode='constant',cval=0)
 # outer shell rests against the continuous torso, with just a few millimeters separation at game scale.
 layer=np.clip((p[:,1]-.51)/.065,0,1);feather=(tags>=6).astype(float)
 dx=side*(np.maximum(.075,core_width)+.004+.018*layer*edge+.008*feather*edge+(.004*REPAIR if 'fold' in args.repair_reason else 0))
 dy-=.009*feather;dz+=.019*feather
 desired=np.column_stack((dx,dy,dz))
 sample=nd.map_coordinates(field,((desired-lo)/L).T,order=1,mode='constant',cval=-1.)
 risk=(sample>.003)&(u>.12)
 METRICS['fold_nonroot_penetration_vertices']=int(np.count_nonzero(risk))
 METRICS['fold_nonroot_vertex_count']=int(np.count_nonzero(u>.12))
 METRICS['fold_max_penetration_units']=float(max(0.,sample[u>.12].max()))
 METRICS['fold_span_units']=float(np.ptp(desired[:,0]))
 METRICS['spread_span_units']=float(np.ptp(p[:,0]))
 if not np.all(np.isfinite(desired)):raise SystemExit('HOLD: nonfinite folded target')

 local=np.einsum('nij,nj->ni',invm,np.column_stack((desired,np.ones(len(desired)))))[:,:3]
 # dorsal surfaces become visible outer side when folded; underside remains inward.
 outer=np.sign(n[:,1]+.001);desired_n=np.column_stack((side*outer,.14*(.5-cv),-.10*(u-.5)))
 desired_n/=np.maximum(np.linalg.norm(desired_n,axis=1,keepdims=True),1e-8)
 local_n=np.einsum('nij,nj->ni',invm[:,:3,:3],desired_n);local_n/=np.maximum(np.linalg.norm(local_n,axis=1,keepdims=True),1e-8)
 anti=np.sum(local_n*n,axis=1)<-.97
 if anti.any():
  axis=np.cross(n[anti],[0,0,1]);bad=np.linalg.norm(axis,axis=1)<1e-5;axis[bad]=np.cross(n[anti][bad],[0,1,0]);axis/=np.maximum(np.linalg.norm(axis,axis=1,keepdims=True),1e-8)
  local_n[anti]+=.10*axis;local_n[anti]/=np.maximum(np.linalg.norm(local_n[anti],axis=1,keepdims=True),1e-8)
 METRICS['fold_normal_antipodal_repairs']=int(anti.sum())
 return local-p,local_n-n
def bake(which,size):
 P,N,J,W,tags=[np.concatenate(a) for a in zip(*parts[which])];T=np.concatenate(FACES[which]).astype('u4')
 if which:
  yy,xx=np.mgrid[0:back_fg.shape[0],0:back_fg.shape[1]];xx+=back_o[0];yy+=back_o[1]
  outer=((xx<1090)|(xx>1220))&(yy>645)&(yy<845)
  METRICS['dorsal_outer_wing_iou']=raster_iou(P,T,back_fg&outer,wing_dorsal_coords,back_o,outer)
  if hidden_under is not None:
   # Additional underside silhouette is compared independently, not treated as a color/shape substitute.
   uy,ux=np.mgrid[0:hidden_under.shape[0],0:hidden_under.shape[1]];hu_roi=(abs(ux-390)>75)&(uy>115)&(uy<365)
   def under_coords(p):return np.column_stack((390+p[:,0]*340,165+(p[:,2]+.22)*310))
   hidden_meta['underside_outer_wing_iou']=raster_iou(P,T,hidden_under&hu_roi,under_coords,(0,0),hu_roi)
   if hidden_meta['underside_outer_wing_iou']<.45:hidden_meta['status']='HIDDEN_SURFACE_HOLD';hidden_meta['reason']='Dorsal and ventral wing planforms do not agree sufficiently; additional calibrated view needed.'


 atlas=xatlas.Atlas();atlas.add_mesh(P,T,normals=N);pack=xatlas.PackOptions();pack.resolution=size;pack.padding=6 if 'uv' in args.repair_reason else 4;atlas.generate(pack_options=pack)
 vm,indices,uv=atlas[0];p=P[vm];norm=N[vm];bones=J[vm];weights=W[vm];tag=tags[vm];indices=indices.reshape(-1,3).astype('u4')
 img=np.zeros((size,size,3),np.float32);mask=np.zeros((size,size),bool);overlap=0
 for face in indices:
  u3=uv[face]*size;u3[:,1]=(1-uv[face,1])*size;lo=np.maximum(0,np.floor(u3.min(0)).astype(int));hi=np.minimum(size-1,np.ceil(u3.max(0)).astype(int))
  if np.any(hi<lo):continue
  yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1];q=np.column_stack((xx.ravel()+.5,yy.ravel()+.5));a=u3[0];v0=u3[1]-a;v1=u3[2]-a;den=v0[0]*v1[1]-v0[1]*v1[0]
  if abs(den)<1e-9:continue
  u=((q[:,0]-a[0])*v1[1]-(q[:,1]-a[1])*v1[0])/den;v=(v0[0]*(q[:,1]-a[1])-v0[1]*(q[:,0]-a[0]))/den;ok=(u>=-.001)&(v>=-.001)&(u+v<=1.001)
  if not ok.any():continue
  ww=np.column_stack((1-u[ok]-v[ok],u[ok],v[ok]));pts=ww@p[face];ns=ww@norm[face];ns/=np.maximum(np.linalg.norm(ns,axis=1,keepdims=True),1.e-8);tg=tag[face][ww.argmax(1)]
  x=xx.ravel()[ok];y=yy.ravel()[ok];overlap+=int(np.count_nonzero(mask[y,x]));img[y,x]=color(pts,ns,tg,bool(which));mask[y,x]=True
 METRICS['uv_'+str(which)]={'coverage':float(mask.mean()),'overlap_fraction_of_atlas':overlap/(size*size),'texture_size':size,'padding_filled':True}
 nearest=nd.distance_transform_edt(~mask,return_distances=False,return_indices=True);img=img[nearest[0],nearest[1]]
 detail=img.mean(2)-nd.gaussian_filter(img.mean(2),1.6);gy,gx=np.gradient(nd.gaussian_filter(detail,.6));normal=np.stack([128-gx*.65,128-gy*.65,np.full_like(gx,254)],-1)
 uv[:,1]=1-uv[:,1];scale=np.array([ratio_x,1.,ratio_z]);delta,n_delta=fold_correct(p,norm,bones,weights,tag) if which else (np.zeros_like(p),np.zeros_like(norm));p=p*scale;norm=norm/scale;norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8);at={'POSITION':acc(p.astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(norm.astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':acc(uv.astype('<f4'),5126,'VEC2',34962),'JOINTS_0':acc(bones.astype('<u2'),5123,'VEC4',34962),'WEIGHTS_0':acc(weights.astype('<f4'),5126,'VEC4',34962)}
 idx=acc(indices.astype('<u4').reshape(-1),5125,'SCALAR',34963);ti=picture(img,'Actual reference texture');ni=picture(normal,'Fine feather relief',True)
 mat=len(j['materials']);j['materials'].append({'name':'Reference photograph projection','doubleSided':True,'pbrMetallicRoughness':{'baseColorTexture':{'index':ti},'metallicFactor':0,'roughnessFactor':.89},'normalTexture':{'index':ni,'scale':.36}})
 print('surface',which,'triangles',len(indices),'coverage',mask.mean(),'vertices',len(vm))
 return {'attributes':at,'indices':idx,'material':mat,'mode':4,'targets':[{'POSITION':acc((delta*scale).astype('<f4'),5126,'VEC3',34962),'NORMAL':acc(n_delta.astype('<f4'),5126,'VEC3',34962)}]}
j['meshes']=[{'name':'Original native bird','primitives':[bake(0,2048 if MASTER else 1024),bake(1,2048 if MASTER else (512 if MOBILE else 1024))],'weights':[1.0],'extras':{'targetNames':['FeatherFold']}}]
scale=np.array([ratio_x,1.,ratio_z]);
for k in range(len(B)):j['nodes'][1+k]['translation']=(np.asarray(j['nodes'][1+k]['translation'])*scale).tolist()
ib=np.tile(np.eye(4,dtype='f4'),(len(B),1,1))
for i,p in enumerate(GP):ib[i,3,:3]=-p*scale
j['skins']=[{'name':'Independent avian rig','joints':list(range(1,1+len(B))),'skeleton':1,'inverseBindMatrices':acc(ib.reshape(-1,16),5126,'MAT4')}]
j['nodes'][0]['children'].append(len(j['nodes']));j['nodes'].append({'name':'Native drake mesh','mesh':0,'skin':0})
def offset(kind,u):
 return -.018+.004*np.sin(4*np.pi*u) if kind in ('Walk','Waddle','Run') else 0.
def gait(kind,u,s):
 # Foot world y stays constant during support; swing advances with a smooth lift.
 a=(u+(0. if s<0 else .5))%1.;stance=SPEC['stance'] if kind!='Run' else .53
 stride=SPEC['stride']*(1.07 if kind=='Run' else 1.)
 if REPAIR and 'clip continuity' in args.repair_reason and kind=='Run':stride*=.90
 if a<stance:z=-stride*.5+stride*a/stance;lift=0.
 else:
  k=(a-stance)/(1-stance)
  # C1 trajectory joins the support stride with matching horizontal velocity and zero vertical contact velocity.
  if REPAIR and 'clip continuity' in args.repair_reason:
   m=stride*(1-stance)/stance;z=(2*k**3-3*k**2+1)*stride*.5+(k**3-2*k**2+k)*m+( -2*k**3+3*k**2)*(-stride*.5)+(k**3-k**2)*m
   lift=(.046 if kind!='Run' else .049)*np.sin(np.pi*k)**2
  else:z=stride*.5-stride*smooth(k);lift=(.046 if kind!='Run' else .062)*np.sin(np.pi*k)

 # Analytical two-link sagittal IK; original axes identity, knee bends naturally forward.
 d=.25+offset(kind,u)-(.073+lift);z+=.02
 l1=np.hypot(.09,.065);l2=np.hypot(.087,.045);r=np.clip(np.hypot(d,z),.03,l1+l2-.001)
 a1=np.arctan2(z,d)+np.arccos(np.clip((l1*l1+r*r-l2*l2)/(2*l1*r),-1,1))
 a2=np.arctan2(z-l1*np.sin(a1),d-l1*np.cos(a1))
 hip=np.degrees(np.arctan2(.065,.09)-a1)
 knee=np.degrees(np.arctan2(-.045,.087)-a2)-hip
 return hip,knee,-hip-knee
def pose(kind,u):
 q={name:np.zeros(3) for name in B};phase=2*np.pi*u
 # Native fold curves. Spread pose is rest; idle folds actual wings using the measured independent joints.
 flight=kind in ('Fly_Flap','Fly_Glide','Fly_Takeoff','Fly_Land','Flee_Start')
 spread=1. if flight else 0.
 if kind in ('Fly_Takeoff','Flee_Start'):spread=smooth(u)
 if kind=='Fly_Land':spread=1-smooth(u)
 for s,ch in [(-1,'L'),(1,'R')]:
  q['Wing_'+ch]=np.array([0,-s*30*(1-spread),s*(-14*(1-spread)+8*spread + (42*np.sin(phase) if kind=='Fly_Flap' else 0)*spread)])
  q['Elbow_'+ch]=np.array([0,-s*100*(1-spread),s*(6*(1-spread)-8*spread+ (24*np.sin(phase-.65) if kind=='Fly_Flap' else 0)*spread)])
  q['Wrist_'+ch]=np.array([0,s*35*(1-spread),s*(5*spread+(14*np.sin(phase-1.2) if kind=='Fly_Flap' else 0)*spread)])
  for k in range(8):q[f'Secondary_{ch}_{k}'][1]=s*(8-k)*.35*(1-spread)+s*1.2*np.sin(phase-.9)*spread*(kind=='Fly_Flap')
  for k in range(9):q[f'Primary_{ch}_{k}'][1]=-s*(8-k)*.40*(1-spread)+s*1.8*np.sin(phase-1.4)*spread*(kind=='Fly_Flap')
  if kind in ('Walk','Waddle','Run'):
   hip,knee,ankle=gait(kind,u,s);q['Hip_'+ch][0]=hip;q['Knee_'+ch][0]=knee;q['Ankle_'+ch][0]=ankle
  elif flight:
   q['Hip_'+ch][0]=-(62*spread);q['Knee_'+ch][0]=110*spread;q['Ankle_'+ch][0]=-48*spread
 q['Head'][0]=2*np.sin(phase) if kind in ('Idle','Walk','Waddle') else (24 if kind in ('Peck','Graze') else -6*spread)
 q['NeckA'][0]=3*np.sin(phase-.4) if kind=='Idle' else ((50 if GOOSE else 35)*np.sin(np.pi*u) if kind in ('Peck','Graze') else (-22 if GOOSE else -10)*spread)
 q['NeckB'][0]=(-28 if GOOSE else -20)*np.sin(np.pi*u) if kind in ('Peck','Graze') else (-8*spread if GOOSE else 0)
 q['Head'][1]=12*np.sin(phase) if kind in ('Idle_Look','Alert') else 0
 q['Root'][0]=-11*spread+3*np.sin(phase)*spread*(kind=='Fly_Flap');q['Tail'][0]=2*np.sin(phase)-q['Root'][0]*.35
 if kind=='Death':q['Root'][2]=80*smooth(u);q['Head'][0]=18*smooth(u)
 return q
max_frame_rot=0.;max_loop_rot=0.;worst_motion={}
for kind,dur in [('Idle',2.0),('Idle_Look',1.6),('Walk',SPEC['walk']),('Waddle',SPEC['walk']),('Run',SPEC['run']*(1.12 if REPAIR and 'clip continuity' in args.repair_reason else 1.)),('Peck',1.2),('Graze',1.8),('Alert',1.2),('Fly_Flap',SPEC['flap']),('Fly_Glide',1.4),('Fly_Takeoff',.8),('Fly_Land',.78),('Flee_Start',.65),('Death',.90)]:
 ts=np.linspace(0,dur,round(dur*30)+1).astype('f4');ti=acc(ts,5126,'SCALAR');res={'name':kind,'samplers':[],'channels':[]}
 poses=[pose(kind,float(t/dur)) for t in ts]
 for name in B:
  rr=Rot.from_euler('xyz',np.array([q[name] for q in poses]),degrees=True).as_quat().astype('f4')
  frame_ar=np.degrees(2*np.arccos(np.clip(np.abs(np.sum(rr[1:]*rr[:-1],axis=1)),-1,1)));m0=float(frame_ar.max())
  if m0>max_frame_rot:max_frame_rot=m0;worst_motion={'clip':kind,'joint':name,'frame':int(frame_ar.argmax()),'degrees':m0}
  if kind not in ('Fly_Takeoff','Fly_Land','Flee_Start','Death'):max_loop_rot=max(max_loop_rot,float(np.degrees(2*np.arccos(np.clip(abs(rr[0]@rr[-1]),-1,1)))))
  oi=acc(rr,5126,'VEC4');k=len(res['samplers']);res['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});res['channels'].append({'sampler':k,'target':{'node':1+I[name],'path':'rotation'}})
 root_positions=np.array([GP[0]+[0,offset(kind,float(t/dur)),0] for t in ts],dtype='f4')*np.array([ratio_x,1,ratio_z],dtype='f4')
 oi=acc(root_positions,5126,'VEC3');k=len(res['samplers']);res['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});res['channels'].append({'sampler':k,'target':{'node':1+I['Root'],'path':'translation'}})
 flight_kind=kind in ('Fly_Flap','Fly_Glide','Fly_Takeoff','Fly_Land','Flee_Start')
 morph=np.ones(len(ts),dtype='f4') if not flight_kind else np.zeros(len(ts),dtype='f4')
 if kind in ('Fly_Takeoff','Flee_Start'):morph=1-smooth(ts/dur)
 if kind=='Fly_Land':morph=smooth(ts/dur)
 oi=acc(morph.astype('<f4'),5126,'SCALAR');k=len(res['samplers']);res['samplers'].append({'input':ti,'output':oi,'interpolation':'LINEAR'});res['channels'].append({'sampler':k,'target':{'node':len(j['nodes'])-1,'path':'weights'}})
 j['animations'].append(res)
nb=bytearray()
for k,d in enumerate(j['bufferViews']):
 nb.extend(b'\0'*(-len(nb)%4));d['byteOffset']=len(nb);d['byteLength']=len(views[k]);nb.extend(views[k])
nb.extend(b'\0'*(-len(nb)%4));j['buffers'][0]['byteLength']=len(nb)
s=json.dumps(j,separators=(',',':')).encode();s+=b' '*(-len(s)%4);out.write_bytes(struct.pack('<III',0x46546c67,2,28+len(s)+len(nb))+struct.pack('<II',len(s),0x4e4f534a)+s+struct.pack('<II',len(nb),0x4e4942)+nb)
print('native joints',len(B),'animations',len(j['animations']),'size',out.stat().st_size,'sha',hashlib.sha256(out.read_bytes()).hexdigest())

METRICS['max_adjacent_rotation_deg']=max_frame_rot;METRICS['worst_motion']=worst_motion;METRICS['max_loop_rotation_delta_deg']=max_loop_rot
support=[];swing=[]
for u in np.linspace(0,1,64,endpoint=False):
 h_,k_,a_=gait('Walk',float(u),-1)
 p0=np.array([0,.25+offset('Walk',u),-.10]);r1=Rot.from_euler('x',h_,degrees=True).as_matrix();r2=Rot.from_euler('x',h_+k_,degrees=True).as_matrix()
 ankle=p0+r1@np.array([0,-.09,.065])+r2@np.array([0,-.087,-.045])
 f_y=float(ankle[1]-.028)
 (support if u<SPEC['stance'] else swing).append(f_y)
METRICS['analytic_stance_foot_span']=float(np.ptp(support));METRICS['analytic_swing_lift']=float(max(swing)-max(support))
METRICS['triangles']=sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives'])
issues=[]
if METRICS['core_side_iou']<.83:issues.append('core silhouette')
if METRICS['head_retention_iou']<.84:issues.append('head retention')
if METRICS['bill_side_iou_measured_frame']<.52:issues.append('bill silhouette')
if METRICS['bill_root_sdf_depth']<.004:issues.append('bill attachment')
if METRICS['fold_nonroot_penetration_vertices']>max(3,.008*METRICS['fold_nonroot_vertex_count']):issues.append('fold clearance')
if METRICS['fold_span_units']>.42*METRICS['spread_span_units']:issues.append('fold span')
if max(METRICS['uv_0']['overlap_fraction_of_atlas'],METRICS['uv_1']['overlap_fraction_of_atlas'])>.015:issues.append('uv overlap')
if min(METRICS['uv_0']['coverage'],METRICS['uv_1']['coverage'])<.32:issues.append('uv coverage')
if METRICS['triangles']>(65000 if MASTER else (6000 if MOBILE else 15000)):issues.append('triangle budget')
if not METRICS['core_topology']['closed_manifold_edges'] or METRICS['core_topology']['degenerate_faces'] or METRICS['core_topology']['near_degenerate_faces']:issues.append('core topology')
if METRICS['front_core_iou']<.50:issues.append('front silhouette')
if METRICS.get('dorsal_outer_wing_iou',1)<.55:issues.append('dorsal silhouette')
if METRICS['analytic_stance_foot_span']>.025 or METRICS['analytic_swing_lift']<.025:issues.append('foot contact')
if max_frame_rot>45 or max_loop_rot>5:issues.append('clip continuity')
receipt={'status':'BUILD_UNREVIEWED_HOLD','species':args.species,'lod':args.lod,'source_reference_sha256':hashlib.sha256(photo.read_bytes()).hexdigest(),'producer_sha256':hashlib.sha256(Path(__file__).read_bytes()).hexdigest(),'source_geometry':'independent SDF and reference contour; no external model or motion','panels':{'side':side_box,'front':front_box,'dorsal':back_box},'shape_ratio':{'lateral':float(ratio_x),'length':float(ratio_z)},'bill_measurement':{'side_bounds':[int(bill_x0),int(bill_x1)],'front_width_px':float(fw),'length_units':bill_length,'halfwidth_units':float(bill_width),'source_mask':'keratin hue or documented dark silhouette fallback'},'triangles':sum(j['accessors'][p['indices']]['count']//3 for m in j['meshes'] for p in m['primitives']),'joints':len(B),'clips':[a['name'] for a in j['animations']],'bytes':out.stat().st_size,'sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'quality_metrics':METRICS,'hidden_surface_review':hidden_meta,'assembly_printability':'NOT_ASSESSED: articulated feathers are separate thin surfaces; core topology alone does not certify printing','measured_retry_reasons':issues,'approval':'none; requires native and visual evidence','failure_retry':'If panel count/order invalid, generate new exact side/front/dorsal separated reference. If folded/flight contours or contact fail, hold and revise geometry or motion.'}
out.with_suffix('.receipt.json').write_text(json.dumps(receipt,indent=2))
print('MEASURED_QA',json.dumps(METRICS),'retry_reasons',issues)
