import sys,pathlib,json,hashlib,math
import numpy as np
from PIL import Image
from scipy.ndimage import label,binary_fill_holes,gaussian_filter1d
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from arap_landmarks import solve
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
source=pathlib.Path(sys.argv[1]);assert sha(source)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
D=json.load(open('../shield-highres-recovery/source-head.json'));P=json.load(open('../shield-highres-recovery/protected-lineage.json'));locks=json.load(open('../shield-highres-recovery/silhouette-locks.json'))
assert sha('../shield-highres-recovery/source-head.json')=='e2f83dcf0760890842497789271068cee59c4206f826560dcac747f0535a67fc'
V=np.asarray(D['vertices'],dtype=float)[:,[0,2,1]]*np.array([1,1,-1]);F=np.asarray(P['full_source_triangles'],dtype=np.int64);assert len(V)==4562 and len(F)==9056
A=np.array(Image.open(source).convert('RGB'));assert A.shape==(724,2172,3)
masks=[]
for i in range(3):
 a=A[:,i*724:(i+1)*724];l,n=label(a.max(2).astype(int)-a.min(2)>22);k=np.argmax(np.bincount(l.ravel())[1:])+1;m=binary_fill_holes(l==k);masks.append(m)
# Calibration from actual detailed source: 5.5 new source pixels per old source pixel.
# New front center381, profile depth origin1120, back center1800, source crown y11.
S=333.;K=5.5;newrow=lambda y:11+(y-11)*K
x=V[:,0]*S;y=610-V[:,1]*S;d=V[:,2]*S
edge=np.unique(np.sort(np.concatenate([F[:,[0,1]],F[:,[1,2]],F[:,[2,0]]]),axis=1),axis=0)
Y=np.arange(11.,122.1,1.);base=[];target=[]
def row_bounds(mask,row,off):
 row=int(round(row));row=max(14,min(row,620));sel=mask[max(0,row-3):min(724,row+4)];_,xx=np.where(sel)
 return np.min(xx)+off,np.max(xx)+off
for yy in Y:
 a=edge[:,0];b=edge[:,1];ok=((y[a]<=yy)&(yy<=y[b])|(y[b]<=yy)&(yy<=y[a]))&(abs(y[a]-y[b])>1e-8);i=a[ok];j=b[ok]
 if len(i):
  t=(yy-y[i])/(y[j]-y[i]);ax=x[i]+(x[j]-x[i])*t;ad=d[i]+(d[j]-d[i])*t;base.append([ax.min(),ax.max(),ad.min(),ad.max()])
 else:
  q=np.argsort(abs(y-yy))[:20];base.append([x[q].min(),x[q].max(),d[q].min(),d[q].max()])
 a,b=row_bounds(masks[0],newrow(yy),0);c,e=row_bounds(masks[1],newrow(yy),724);target.append([(a-381)/K,(b-381)/K,(c-1120)/K,(e-1120)/K])
B=gaussian_filter1d(np.asarray(base),1.5,axis=0,mode='nearest');T=gaussian_filter1d(np.asarray(target),1.5,axis=0,mode='nearest')
bc=np.column_stack([(B[:,0]+B[:,1])/2,(B[:,2]+B[:,3])/2]);br=np.column_stack([(B[:,1]-B[:,0])/2,(B[:,3]-B[:,2])/2])
tc=np.column_stack([(T[:,0]+T[:,1])/2,(T[:,2]+T[:,3])/2]);tr=np.column_stack([(T[:,1]-T[:,0])/2,(T[:,3]-T[:,2])/2])
rat=np.clip(tr/np.maximum(br,2),[.60,.75],[1.50,1.80]);shift=np.clip(tc-bc,[-12,-27],[12,18])
sx=np.interp(y,Y,rat[:,0]);sd=np.interp(y,Y,rat[:,1]);cx=np.interp(y,Y,bc[:,0]);cd=np.interp(y,Y,bc[:,1]);dx=np.interp(y,Y,shift[:,0]);dd=np.interp(y,Y,shift[:,1])
u=np.clip((109-y)/8,0,1);blend=u*u*(3-2*u);xf=x+blend*((x-cx)*(sx-1)+dx);df=d+blend*((d-cd)*(sd-1)+dd)
G=np.column_stack([xf/S,(610-y)/S,df/S]);G[y>=109]=V[y>=109]
# Source components exact: skin and the two actual helper-eye globes.
nc,lab=connected_components(coo_matrix((np.ones(len(edge)),(edge[:,0],edge[:,1])),shape=(len(V),len(V))),directed=False);assert nc==3
body=int(np.argmax(np.bincount(lab)));eyeids=[np.flatnonzero(lab==c) for c in range(nc) if c!=body];eyeids.sort(key=lambda ids:V[ids,0].mean())
eye_centers=[(315,288,1220),(449,288,1220)]
def world(px,py,side=None):
 oldy=11+(py-11)/K
 return np.array([(px-381)/(K*S),(610-oldy)/S,0 if side is None else (side-1120)/(K*S)])
for ids,(px,py,dep) in zip(eyeids,eye_centers):
 center=V[ids].mean(0);G[ids]=V[ids]-center+world(px,py,dep)
# Landmark targets measured on the actual supplement. Select original source anatomical vertex IDs nearest explicit known old feature landmarks.
landmark_defs=[]
for oldcx,newcx,lo,hi in [(311,315,280,346),(339,449,418,486)]:
 landmark_defs += [(f'eye_{oldcx}_inner_outer1',(oldcx-6,58,24),(lo,288,None)),(f'eye_{oldcx}_inner_outer2',(oldcx+6,58,24),(hi,288,None)),(f'eye_{oldcx}_upper',(oldcx,55,25),(newcx,275,None)),(f'eye_{oldcx}_lower',(oldcx,62,25),(newcx,306,None))]
landmark_defs += [('nose_tip',(325,74,34),(382,361,1306)),('mouth_left',(313,87,29),(319,421,None)),('mouth_right',(337,87,29),(447,421,None)),('upper_lip',(325,87,31),(382,409,None)),('lower_lip',(325,90,30),(382,429,None)),('chin',(325,101,28),(382,535,1278)),('right_ear',(288,70,-5),(176,340,1010)),('left_ear',(362,70,-5),(573,340,1010))]
ids=np.flatnonzero(lab==body);oldp=np.column_stack([325+x,y,d]);handles={};records=[]
for name,oldpt,targetpt in landmark_defs:
 k=int(ids[np.argmin(np.sum((oldp[ids]-oldpt)**2,axis=1))]);goal=world(*targetpt)
 if targetpt[2] is None:goal[2]=G[k,2]
 raw=goal-G[k];mag=np.linalg.norm(raw);cap=.004
 if mag>cap:goal=G[k]+raw*cap/mag
 if k in handles:continue
 handles[k]=goal;records.append({'name':name,'source_obj_id':D['source_ids'][k],'target_source_px':list(targetpt),'old_anatomical_xyz_px':oldp[k].tolist(),'raw_target_displacement_m':float(mag),'applied_m':float(np.linalg.norm(goal-G[k]))})
original_handles=handles.copy();hacc=np.zeros_like(G);hweights=np.zeros(len(G))
for k,goal in original_handles.items():
 delta=goal-G[k];di=np.linalg.norm(G-G[k],axis=1);near=(lab==body)&(di<.014)&(y<105)
 ww=np.exp(-(di[near]/.0075)**2);hacc[near]+=ww[:,None]*delta;hweights[near]+=ww
handles={int(i):G[i]+hacc[i]/max(1.,hweights[i]) for i in np.flatnonzero(hweights>.05)}
locked=set(locks['silhouette_local_indices'])|set(locks['crown_local_indices'])|set(np.flatnonzero(y>=108).tolist())
for ids in eyeids:locked.update(ids.tolist())
locked-=set(handles)
uv=np.zeros((len(V),2));jw=np.zeros((len(V),4),np.uint8);w=np.zeros((len(V),4),np.float32);w[:,0]=1
# Exact core ARAP on globally source-matched neutral geometry; eye globes and outer silhouette fixed.
U,receipt=solve(G.astype(np.float64),F,uv,jw,w,handles,sorted(locked),max_iter=45)
# Lower neck attachment unchanged bit-for-bit from exact source.
assert np.array_equal(U[y>=109],V[y>=109])
pathlib.Path('new-fit.json').write_text(json.dumps({'vertices':U.tolist(),'faces':F.tolist(),'component_labels':lab.tolist(),'body_component':body,'eye_components':[int(lab[ids[0]]) for ids in eyeids],'source_ids':D['source_ids'],'source_sha256':sha(source),'geometry_receipt':receipt,'landmarks':records,'source_calibration':{'new_px_per_old_px':K,'front_center':381,'side_origin':1120,'back_center':1800,'crown_y':11}}))
print('FITTED',len(U),len(F),'ARAP',receipt['min_rest_normal_cosine'],receipt['min_area_ratio'],receipt['max_displacement'],'handles',len(handles),'global max',float(np.linalg.norm(U-V,axis=1).max()))

