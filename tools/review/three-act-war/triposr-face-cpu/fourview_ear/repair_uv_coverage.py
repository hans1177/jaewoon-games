"""Conservative chart-owned texture footprint repair on exact visible-source face, review only."""
import sys,pathlib,struct,json,hashlib,io,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion,distance_transform_edt,map_coordinates
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,primary,opposite,out=map(pathlib.Path,sys.argv[1:6])
assert sha(base)=='6e8290d0981003072d38993a43c8cd97203dc1202f9a18b458fa12ffa63224e1'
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
xref=np.full(len(Q),-1,np.int32);xref[Fi.ravel()]=F.ravel();assert np.all(xref>=0)
P=np.zeros_like(P0);P[xref]=Q;N=np.zeros_like(P0);N[xref]=Nq;assert np.array_equal(P[xref],Q) and np.array_equal(N[xref],Nq)
assert len(F)==147298
e=np.unique(np.sort(np.concatenate([Fi[:,[0,1]],Fi[:,[1,2]],Fi[:,[2,0]]]),axis=1),axis=0)
nc,chart=connected_components(coo_matrix((np.ones(len(e)),(e[:,0],e[:,1])),shape=(len(Q),len(Q))),directed=False)
assert np.all(chart[Fi]==chart[Fi][:,:1]);fc=chart[Fi[:,0]]
iv=j['bufferViews'][j['images'][0]['bufferView']];Aold=np.array(Image.open(io.BytesIO(b[iv['byteOffset']:iv['byteOffset']+iv['byteLength']])).convert('RGB'));assert Aold.shape==(2048,2048,3)
def raster(tag,xy,z,f,w,h):
 p=pathlib.Path(tag+'.ras');o=p.with_suffix('.out');p.write_bytes(b'RAS1'+struct.pack('<4I',w,h,len(xy),len(f))+np.asarray(xy,'<f4').tobytes()+np.asarray(z,'<f4').tobytes()+np.asarray(f,'<u4').tobytes());msg=subprocess.check_output(['./raster',str(p),str(o)],text=True).strip();print(msg,flush=True);nb=w*h
 return np.memmap(o,dtype='<i4',mode='r',shape=(h,w),offset=0),np.memmap(o,dtype='<f4',mode='r',shape=(h,w,2),offset=nb*4),np.memmap(o,dtype='<f4',mode='r',shape=(h,w),offset=nb*12),int(msg.split('overlapping_hits=')[1])
filter_checks={}
def coverage(tag,uv,f,chart_ids,size):
 p=pathlib.Path(tag+'.cov');o=p.with_suffix('.out');p.write_bytes(b'COV1'+struct.pack('<4I',size,size,len(uv),len(f))+(uv*size).astype('<f4').tobytes()+f.astype('<u4').tobytes()+chart_ids.astype('<u4').tobytes());msg=subprocess.check_output(['./chart_coverage',str(p),str(o)],text=True).strip();print(msg,flush=True)
 fields={x.split('=')[0]:int(x.split('=')[1]) for x in msg.split() if '=' in x}
 assert fields['conservative_faces']==len(f),'incomplete exact bilinear face footprint HOLD';filter_checks[tag]=fields
 nn=size*size;return np.memmap(o,dtype='<i4',mode='r',shape=(size,size)),np.memmap(o,dtype='<f4',mode='r',shape=(size,size,2),offset=nn*4),int(msg.split('interchart_filter_conflicts=')[1]),pathlib.Path(str(o)+'.conflicts')
# Exact 2048 standard raster interior/nearest-4px old chart ownership.
oldid,_,_,overlap=raster('old-atlas',UV*2048,np.zeros(len(UV)),Fi,2048,2048);assert overlap==0
oldfilled=oldid>=0;oldcounts=np.bincount(oldid[oldfilled],minlength=len(F));oldcharts=np.bincount(fc[oldid[oldfilled]],minlength=nc)
old_owner=np.full((2048,2048),-1,np.int32);old_owner[oldfilled]=fc[oldid[oldfilled]]
od,oi=distance_transform_edt(~oldfilled,return_indices=True);old_owner=old_owner[oi[0],oi[1]];oldvalid=(od<=4)&(Aold.max(2)>0)
# 4096 exact bilinear footprint. If different charts would share a sample, move only those exact
# original UV faces to independently empty 16x16 tiles, preserving every triangle position/normal.
size=4096;id0,bw0,conflicts,pairs=coverage('coverage4096-initial',UV,Fi,fc,size)
assert conflicts>0
affected=np.unique(np.loadtxt(pairs,dtype=np.int64));assert 0<len(affected)<100
Unew=UV.copy();Fnew=Fi.copy();Qnew=Q.copy();NNnew=Nq.copy();fcnew=fc.copy()
free=id0<0;tiles=[]
for y in range(0,size-16,16):
 for x in range(0,size-16,16):
  if free[y:y+16,x:x+16].all():tiles.append((x,y))
  if len(tiles)>=len(affected):break
 if len(tiles)>=len(affected):break
assert len(tiles)==len(affected)
for a,(x,y) in zip(affected,tiles):
 # Preserve triangle UV internal shape/texel scale. A dedicated new chart receives exact vertex duplicates.
 tri=UV[Fi[a]]*size;rel=tri-tri.min(0);assert rel.max()<10
 uv=(rel+np.array([x+3,y+3]))/size;off=len(Unew)
 Unew=np.concatenate([Unew,uv.astype('<f4')]);Qnew=np.concatenate([Qnew,Q[Fi[a]]]);NNnew=np.concatenate([NNnew,Nq[Fi[a]]]);Fnew[a]=[off,off+1,off+2];fcnew[a]=nc+int(np.where(affected==a)[0][0])
assert np.array_equal(Qnew[Fnew],Q[Fi]) and np.array_equal(NNnew[Fnew],Nq[Fi])
cid,cw,conflicts_after,_=coverage('coverage4096-final',Unew,Fnew,fcnew,size)
assert conflicts_after==0,'remaining cross-chart filter footprint HOLD'
owned=cid>=0;target_y,target_x=np.where(owned);tri_ids=cid[owned];weight=cw[owned];bary=np.column_stack([1-weight.sum(1),weight]).astype(np.float32)
# Real source views for only newly unrepresented old atlas texels. Source is never projected hidden.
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
def source_fallback(pos,norm,neural):
 weights=[];colors=[]
 for k,v in enumerate(views):
  xy,z=project(pos,k);xi=np.clip(np.floor(xy[:,0]).astype(int),0,v['width']-1);yi=np.clip(np.floor(xy[:,1]).astype(int),0,v['height']-1)
  vis=v['hit'][yi,xi]&v['valid'][yi,xi]&((v['depth'][yi,xi]-z)<.008)&(z<=v['depth'][yi,xi]+.010)
  w=np.clip((norm@dirs[k]-.08)/.72,0,1)**3*vis;weights.append(w)
  col=np.stack([map_coordinates(v['rgb'][:,:,c],[xy[:,1],xy[:,0]],order=1,mode='nearest',prefilter=False) for c in range(3)],1)/255.;colors.append(col)
 ww=np.column_stack(weights);best=np.argmax(ww,axis=1);bestw=ww.max(1);col=np.stack(colors,axis=1)[np.arange(len(pos)),best]
 sup=bestw>0;result=srgb(neural);result[sup]=col[sup]
 return result,sup
atlas=np.zeros((size,size,3),np.uint8);old_reuse=0;fallback_source=0;fallback_neural=0
# Existing exact color sampled only from old same-chart validated texels. New UV face relocation
# maps through original per-face UV triangle lineage, not new atlas coordinates.
for st in range(0,len(tri_ids),150000):
 sl=slice(st,min(st+150000,len(tri_ids)));ti=tri_ids[sl];bw=bary[sl];vi=Fi[ti];ov=(UV[vi]*bw[:,:,None]).sum(1);xx=ov[:,0]*2048-.5;yy=ov[:,1]*2048-.5;ix=np.floor(xx).astype(int);iy=np.floor(yy).astype(int);fx=xx-ix;fy=yy-iy;chart_old=fc[ti]
 col=np.zeros((len(ti),3),np.float32);den=np.zeros(len(ti),np.float32)
 for dx,dy,w in [(0,0,(1-fx)*(1-fy)),(1,0,fx*(1-fy)),(0,1,(1-fx)*fy),(1,1,fx*fy)]:
  xi=np.clip(ix+dx,0,2047);yi=np.clip(iy+dy,0,2047);ok=oldvalid[yi,xi]&(old_owner[yi,xi]==chart_old)
  wt=(w*ok).astype(np.float32);col+=Aold[yi,xi].astype(np.float32)/255*wt[:,None];den+=wt
 have=den>1e-8;col[have]/=den[have,None];old_reuse+=int(have.sum())
 if (~have).any():
  k=~have;tri=F[ti[k]];bwk=bw[k];pos=(P[tri]*bwk[:,:,None]).sum(1);norm=(N[tri]*bwk[:,:,None]).sum(1);norm/=np.maximum(np.linalg.norm(norm,axis=1)[:,None],1e-12);neural=(C[tri]*bwk[:,:,None]).sum(1)
  val,sup=source_fallback(pos,norm,neural);col[k]=val;fallback_source+=int(sup.sum());fallback_neural+=int((~sup).sum())
 atlas[target_y[sl],target_x[sl]]=np.uint8(np.clip(np.rint(col*255),0,255))
assert old_reuse+fallback_source+fallback_neural==owned.sum()
owned_black=int(np.sum(owned&(atlas.max(2)==0)));assert owned_black==0,'owned filter texel black'
# Actual final GLB same original geometric triangle positions/normals, only authored UV seam relocation
# and 4096 chart-owned atlas. No cross-chart bilinear footprint collision, no black unowned sample.
Image.fromarray(atlas).save('coverage_atlas.png');buf=bytearray();bv=[];accs=[]
def append(data,target=None):
 while len(buf)%4:buf.append(0)
 o=len(buf);buf.extend(data);d={'buffer':0,'byteOffset':o,'byteLength':len(data)}
 if target:d['target']=target
 bv.append(d);return len(bv)-1
def attribute(a,typ,ct,target):
 v=append(a.tobytes(),target);d={'bufferView':v,'componentType':ct,'count':len(a),'type':typ}
 if typ in ('VEC3','SCALAR'):d['min']=np.atleast_1d(a.min(0)).tolist();d['max']=np.atleast_1d(a.max(0)).tolist()
 accs.append(d);return len(accs)-1
pa=attribute(Qnew.astype('<f4'),'VEC3',5126,34962);na=attribute(NNnew.astype('<f4'),'VEC3',5126,34962);ta=attribute(Unew.astype('<f4'),'VEC2',5126,34962);ia=attribute(Fnew.ravel().astype('<u4'),'SCALAR',5125,34963)
iv=append(pathlib.Path('coverage_atlas.png').read_bytes());j['accessors']=accs;j['bufferViews']=bv;j['images'][0]['bufferView']=iv
while len(buf)%4:buf.append(0)
j['buffers'][0]['byteLength']=len(buf);js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(buf))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(buf))+bytes([66,73,78,0])+buf)
receipt={'status':'HOLD_UV_COVERAGE_VISUAL_REVIEW','base_sha256':sha(base),'output_sha256':sha(out),'geometry_source_sha256':sha(raw),'primary_source_sha256':sha(primary),'opposite_source_sha256':sha(opposite),'original_triangles':len(F),'exact_geometric_triangle_positions_normals_preserved':True,'atlas_size':[size,size],'old_no_pixel_center_faces':int((oldcounts==0).sum()),'old_empty_uv_charts':int((oldcharts==0).sum()),'old_uv_charts':nc,'strict_bilinear_interchart_conflicts_before':conflicts,'relocated_exact_conflict_face_ids':affected.tolist(),'strict_bilinear_interchart_conflicts_after':conflicts_after,'all_faces_conservative_filter_covered':True,'exact_filter_coverage_checks':filter_checks,'owned_filter_texels':int(owned.sum()),'owned_black_texels':owned_black,'old_chart_owned_texture_reused_texels':old_reuse,'actual_source_visible_fallback_texels':fallback_source,'raw_neural_fallback_texels':fallback_neural,'linear_filter_review_only_no_mipmap':True,'hidden_source_not_projected':True,'visual_approval':False,'game_registration':False}
pathlib.Path('coverage-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

