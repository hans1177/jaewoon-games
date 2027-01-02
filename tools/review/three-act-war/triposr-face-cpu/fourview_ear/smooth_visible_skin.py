"""Bounded source-visible skin-only surface smoothing. Hair/feature/UV/atlas untouched."""
import sys,pathlib,hashlib,struct,json,subprocess
import numpy as np
from PIL import Image,ImageDraw
from scipy.ndimage import label,binary_fill_holes,binary_erosion,distance_transform_edt
from scipy.sparse import coo_matrix
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
base,raw,primary,opposite,out=map(pathlib.Path,sys.argv[1:6])
assert sha(base)=='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342'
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
P=acc(rj,rb,1);F=acc(rj,rb,0).reshape(-1,3);C=acc(rj,rb,2)[:,:3].astype(np.float32)/255
assert len(P)==73655 and len(F)==147298 and np.array_equal(Q[Fi],P[F])
xref=np.full(len(Q),-1,np.int32);xref[Fi.ravel()]=F.ravel();assert np.all(xref>=0) and np.array_equal(P[xref],Q)
N=np.zeros_like(P);N[xref]=Nq;assert np.array_equal(N[xref],Nq)
def smooth(t):t=np.clip(t,0,1);return t*t*(3-2*t)
def srgb(v):v=np.clip(v,0,1);return np.where(v<=.0031308,v*12.92,1.055*v**(1/2.4)-.055)
def poly(shape,points):
 h,w=shape;im=Image.new('1',(w,h));ImageDraw.Draw(im).polygon(points,fill=1);return np.array(im,dtype=bool)
A=np.array(Image.open(primary).convert('RGB'))[:,:724];B=np.array(Image.open(opposite).convert('RGB'));assert A.shape==(724,724,3) and B.shape==(1199,1312,3)
views=[]
for k,img in enumerate([A,B]):
 H,W=img.shape[:2];v=img.astype(np.int16);gray=(v.max(2)-v.min(2)<18)&(v.mean(2)>100)&(v.mean(2)<200);l,_=label(gray);edge=set(np.r_[l[0],l[-1],l[:,0],l[:,-1]])-{0};m=binary_fill_holes(~np.isin(l,list(edge)));l,_=label(m);cnt=np.bincount(l.ravel());cnt[0]=0;m=l==cnt.argmax()
 y,x=np.where(m);bounds=[int(x.min()),int(y.min()),int(x.max()),int(y.max())]
 # Source anatomy explicitly restricts smoothable skin. These polygons are measured on actual source,
 # excluding hair, brows, eyes, nose, lips, chin/jaw contour and auricle.
 polys=[[(285,186),(346,178),(381,195),(433,176),(482,187),(478,216),(287,216)],
 [(250,323),(279,315),(311,322),(337,344),(337,379),(321,400),(287,419),(260,408)],
 [(425,345),(453,322),(483,314),(513,325),(505,406),(477,419),(444,400),(427,379)],
 [(305,451),(382,448),(459,451),(465,484),(444,506),(382,510),(321,505),(300,482)]] if k==0 else [[(456,503),(525,478),(565,503),(585,556),(599,601),(576,666),(538,711),(481,731),(433,707),(417,674),(438,624),(450,566)]]
 roi=np.zeros((H,W),bool)
 for pp in polys:roi|=poly((H,W),pp)
 skin=(v[:,:,0]>145)&(v[:,:,0]>v[:,:,1]+10)&(v[:,:,0]>v[:,:,2]+18)
 roi&=m&skin;dist=distance_transform_edt(roi);feather=smooth(dist/(11 if k==0 else 18))
 views.append((img,m,bounds,feather))
# Actual exact source-front eye correspondence from prior recovered source proof.
ge=np.array([[.2583197355270386,-.07847058773040771,.09894120693206787],[.25539636611938477,.11941182613372803,.09894120693206787]])
xeye=ge[:,0].mean();zeye=ge[:,2].mean();mn=P.min(0);mx=P.max(0)
def project(V,k):
 bb=views[k][2]
 if k==0:
  u=np.interp(V[:,1],[mn[1],ge[0,1],ge[1,1],mx[1]],[bb[0],313,450,bb[2]])
  y=np.interp(V[:,2],[mn[2],zeye,mx[2]],[bb[3],292.25,bb[1]]);d=V[:,0]
 else:
  # Ear-anchored actual opposite profile, exact previously measured source correspondences.
  u=np.interp(-V[:,0],[-mx[0],-xeye,-.011703312397,-mn[0]],[bb[0],407,712,bb[2]])
  y=np.interp(V[:,2],[mn[2],.023882389069,zeye,mx[2]],[bb[3],524,457,bb[1]]);d=V[:,1]
 return np.column_stack([u,y]),d
def raster(tag,V,k):
 img=views[k][0];h,w=img.shape[:2];xy,z=project(V,k);p=pathlib.Path(tag+'.ras');o=p.with_suffix('.out');p.write_bytes(b'RAS1'+struct.pack('<4I',w,h,len(V),len(F))+np.asarray(xy,'<f4').tobytes()+np.asarray(z,'<f4').tobytes()+F.astype('<u4').tobytes())
 msg=subprocess.check_output(['./raster',str(p),str(o)],text=True).strip();print(msg,flush=True);nb=w*h;r=o.read_bytes();return np.frombuffer(r,'<i4',count=nb).reshape(h,w)>=0,np.frombuffer(r,'<f4',count=nb,offset=nb*12).reshape(h,w)
Wgt=np.zeros(len(P),np.float32);source_hits=[]
for k,(img,mask,bb,feather) in enumerate(views):
 hit,depth=raster('skin-source-base-'+str(k),P,k);source_hits.append(hit)
 xy,z=project(P,k);h,w=img.shape[:2];xi=np.clip(np.floor(xy[:,0]).astype(int),0,w-1);yi=np.clip(np.floor(xy[:,1]).astype(int),0,h-1)
 visible=hit[yi,xi]&((depth[yi,xi]-z)<.008)&(z<=depth[yi,xi]+.010)
 strength=feather[yi,xi]*visible*smooth((N[:,k]-.05)/.35)
 Wgt=np.maximum(Wgt,strength)
# Raw neural skin evidence; forbid unrelated ears/negative-view surfaces.
cr=srgb(C)*255;neural_skin=(cr[:,0]>150)&(cr[:,0]>cr[:,1]+10)&(cr[:,0]>cr[:,2]+18)
Wgt*=neural_skin;Wgt[P[:,1]>.235]=0;Wgt[P[:,1]<-.235]=0
# Exact silhouette extrema freeze, in 0.015-unit z bins and both primary profile/front horizontal axes.
bins=np.floor((P[:,2]-mn[2])/.015).astype(int);lock=np.zeros(len(P),bool)
for z in np.unique(bins):
 ii=np.flatnonzero(bins==z);p=P[ii]
 for ax in [0,1]:
  lock[ii[(p[:,ax]<p[:,ax].min()+.0035)|(p[:,ax]>p[:,ax].max()-.0035)]]=True
Wgt[lock]=0;Wgt[Wgt<.01]=0
sel=Wgt>0;assert 300<sel.sum()<len(P)*.20
# Exact source edge graph; bilateral weights protect meaningful curvature and color boundaries.
e=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),axis=1),axis=0)
dot=np.sum(N[e[:,0]]*N[e[:,1]],axis=1);cd=np.linalg.norm(C[e[:,0]]-C[e[:,1]],axis=1);ed=np.linalg.norm(P[e[:,0]]-P[e[:,1]],axis=1)
ew=np.exp(-((1-dot)/.12)**2-(cd/.12)**2)*np.minimum(.004/np.maximum(ed,.0005),3)
adj=coo_matrix((np.r_[ew,ew],(np.r_[e[:,0],e[:,1]],np.r_[e[:,1],e[:,0]])),shape=(len(P),len(P))).tocsr();deg=np.asarray(adj.sum(1)).ravel()
def avg(V):return (adj@V)/np.maximum(deg[:,None],1e-12)
def tri_norm(V):a=V[F].astype(np.float64);return np.cross(a[:,1]-a[:,0],a[:,2]-a[:,0])
base_cross=tri_norm(P);base_area=np.linalg.norm(base_cross,axis=1);assert np.all(base_area>0)
# The independently generated mesh contains near-degenerate/sliver faces. Freeze their exact
# vertices and one-ring neighbors before trying a bounded geometry correction, rather than relaxing gates.
T=P[F].astype(float);edge2=np.sum((T[:,1]-T[:,0])**2,axis=1)+np.sum((T[:,2]-T[:,1])**2,axis=1)+np.sum((T[:,0]-T[:,2])**2,axis=1)
quality=2*np.sqrt(3)*base_area/np.maximum(edge2,1e-30)
fragile=np.unique(F[(base_area<1e-8)|(quality<.025)].ravel());fr=np.zeros(len(P),bool);fr[fragile]=True;near=np.unique(e[np.any(fr[e],axis=1)].ravel());fr[near]=True
Wgt[fr]=0;sel=Wgt>0;assert 100<sel.sum()<len(P)*.20
print('FRAGILE_LOCKS',int(fr.sum()),'supported_skin',int(sel.sum()),flush=True)
U=P.astype(np.float64).copy()
for _ in range(7):
 delta=np.sum((avg(U)-U)*N,axis=1);step=np.clip(delta,-.00055,.00055)*Wgt*.72
 U+=step[:,None]*N
 disp=U-P;length=np.linalg.norm(disp,axis=1);U=P+disp*np.minimum(1,.0023/np.maximum(length,1e-12))[:,None]
U[~sel]=P[~sel]
# Conservative amplitude backtracking is a real geometry gate, not a relaxed threshold.
for factor in [1.,.5,.25,.125]:
 q=(P+(U-P)*factor).astype(np.float32);q[~sel]=P[~sel];cross=tri_norm(q);ar=np.linalg.norm(cross,axis=1)/base_area;cos=np.sum(cross*base_cross,axis=1)/np.maximum(np.linalg.norm(cross,axis=1)*base_area,1e-30)
 print('GEOMETRY_GATE',factor,float(ar.min()),float(ar.max()),float(cos.min()),int(np.sum((ar<=.35)|(ar>=3.)|(cos<=.15))),flush=True)
 if np.all(ar>.35) and np.all(ar<3.) and np.all(cos>.15):U=q;break
else:
 # Preserve positions byte exact if actual triangulation forbids even bounded local movement.
 U=P.copy();factor=0.;ar=np.ones(len(F));cos=np.ones(len(F));print('GEOMETRY_HOLD_NORMALS_ONLY',flush=True)
assert np.array_equal(U[~sel],P[~sel])
# Shading normal refinement only inside the same selected skin; actual feature normals remain exact.
M=N.copy()
for _ in range(6):
 v=.40*M+.60*avg(M);v/=np.maximum(np.linalg.norm(v,axis=1)[:,None],1e-12)
 M=(N*(1-Wgt[:,None])+(v*Wgt[:,None]));M/=np.maximum(np.linalg.norm(M,axis=1)[:,None],1e-12);M[~sel]=N[~sel]
M=M.astype(np.float32);assert np.array_equal(M[~sel],N[~sel])
def residual(V):return float(np.sqrt(np.mean(np.sum((avg(V)[sel]-V[sel])*N[sel],axis=1)**2)))
def normvariation(V):
 ee=e[sel[e].all(1)];return float(np.mean(1-np.sum(V[ee[:,0]]*V[ee[:,1]],axis=1)))
# Real same raster silhouette after; no source contour drift.
sils=[]
for k in range(2):
 h,d=raster('skin-source-after-'+str(k),U,k);before=source_hits[k];diffpx=int((h!=before).sum());ratio=diffpx/max(1,int(before.sum()));assert ratio<.002
 sils.append({'view':k,'silhouette_changed_pixels':diffpx,'ratio':ratio})
# Exact GLB output: patch only POSITION and NORMAL accessor bytes, preserve UV, indices and PNG.
outb=bytearray(b)
for k,a in [(0,U[xref]),(1,M[xref])]:
 ac=j['accessors'][k];v=j['bufferViews'][ac['bufferView']];off=v['byteOffset'];arr=np.asarray(a,'<f4');assert arr.nbytes==v['byteLength'];outb[off:off+arr.nbytes]=arr.tobytes();ac['min']=arr.min(0).tolist();ac['max']=arr.max(0).tolist()
first_unchanged=j['bufferViews'][2]['byteOffset'];assert bytes(outb[first_unchanged:])==b[first_unchanged:]
js=json.dumps(j,separators=(',',':')).encode();js+=b' '*((-len(js))%4);out.write_bytes(b'glTF'+struct.pack('<II',2,12+8+len(js)+8+len(outb))+struct.pack('<I',len(js))+b'JSON'+js+struct.pack('<I',len(outb))+bytes([66,73,78,0])+outb)
receipt={'status':'HOLD_SKIN_SURFACE_VISUAL_REVIEW','base_sha256':sha(base),'raw_geometry_sha256':sha(raw),'primary_source_sha256':sha(primary),'opposite_source_sha256':sha(opposite),'output_sha256':sha(out),'source_skin_vertices_supported':int(sel.sum()),'unchanged_vertices':int((~sel).sum()),'actual_changed_position_vertices':int(np.any(U!=P,axis=1).sum()),'actual_changed_normal_vertices':int(np.any(M!=N,axis=1).sum()),'max_displacement_world':float(np.linalg.norm(U-P,axis=1).max()),'geometry_amplitude_factor':factor,'minimum_triangle_area_ratio':float(ar.min()),'max_triangle_area_ratio':float(ar.max()),'minimum_original_normal_cosine':float(cos.min()),'local_normal_laplacian_rms_before':residual(P),'local_normal_laplacian_rms_after':residual(U),'neighbor_normal_variation_before':normvariation(N),'neighbor_normal_variation_after':normvariation(M),'silhouette_locks':int(lock.sum()),'fragile_topology_vertex_locks':int(fr.sum()),'geometry_position_stage_status':'PASS_LOCAL_GEOMETRY' if factor>0 else 'HOLD_POSITION_NORMALS_ONLY','actual_source_silhouette_gate':sils,'protected_hair_eyes_lips_brows_jaw_ears_source_roi_excluded':True,'original_uv_index_texture_bytes_exact':True,'triangles':len(F),'visual_approval':False,'game_registration':False}
pathlib.Path('skin-surface-receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))

