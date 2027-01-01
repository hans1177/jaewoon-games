import sys,pathlib,json,hashlib
import numpy as np
from scipy.sparse import coo_matrix
from arap_landmarks import solve
from PIL import Image
from scipy.ndimage import label,binary_fill_holes,binary_closing,map_coordinates
sha=lambda p:hashlib.sha256(pathlib.Path(p).read_bytes()).hexdigest()
old,source,targetdir,out=map(pathlib.Path,sys.argv[1:5])
assert sha(source)=='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
assert not out.exists()
D=json.loads(old.read_text());P=np.array(D['vertices']);F=np.array(D['faces'],dtype=np.int64);ids=np.array(D['source_ids']);lab=np.array(D['component_labels']);body=D['body_component'];S=1831.5
assert len(P)==4562 and len(F)==9056
def screen(a):return np.column_stack([381+a[:,0]*S,11+(610-333*a[:,1]-11)*5.5,1120+a[:,2]*S])
q=screen(P);targets={};lidrows={};lidset=set();eye_receipts={}
target_shas={'right':'58faf2c199272bfd87478ea122cdaa4b4b8669505be0d75f777c5471527b2b15','left':'e38cb77fd888de3d0d944efe6f3511bf3ca4076b0397fa7c840d8368f08205c2'}
for s,cx in [('right',315),('left',449)]:
 path=targetdir/f'eye-{s}-closure.target';assert sha(path)==target_shas[s]
 t={int(v[0]):np.array(list(map(float,v[1:4]))) for line in path.read_text().splitlines() if (v:=line.split()) and v[0].isdigit()}
 ix=np.array([i for i,k in enumerate(ids) if k in t and lab[i]==body]);assert len(ix)==115
 lidset.update(ix.tolist())
 # Exact source eyelid closure displacement magnitude identifies upper margin, not arbitrary spatial point.
 weights=np.array([np.clip(abs(t[ids[i]][1])/.102,0,1) for i in ix]);strong=weights>.60
 assert strong.sum()>=10
 # Front source upper margin near iris center y274-278. Original exact source IDs strongest edge are y~260.
 base=float(np.median(q[ix[strong],1]));desired=275.;delta_px=float(np.clip(desired-base,0,15))
 for i,w in zip(ix,weights):
  if w<.015:continue
  goal=P[i].copy();goal[1]-=delta_px*w/S;goal[2]-=.0035*w;targets[int(i)]=goal
 lidrows[s]={'exact_source_ids':ids[ix].tolist(),'strong_edge_ids':ids[ix[strong]].tolist(),'old_strong_edge_median_px':base,'source_upper_margin_px':desired,'applied_median_target_max_px':delta_px}
# Continuous source-lid deformation; exact target IDs influence adjacent skin smoothly.
raw_lids=targets.copy();acc=np.zeros_like(P);weight_sum=np.zeros(len(P))
for i,goal in raw_lids.items():
 delta=goal-P[i];dist=np.linalg.norm(P-P[i],axis=1);near=(lab==body)&(dist<.014)&(q[:,1]>210)&(q[:,1]<355)
 ww=np.exp(-(dist[near]/.006)**2);acc[near]+=ww[:,None]*delta;weight_sum[near]+=ww
targets={int(i):P[i]+acc[i]/max(1.,weight_sum[i])*.70 for i in np.flatnonzero(weight_sum>.05)}
# Actual source profile visible iris/sclera anterior envelope measured x1231, not center.
for c in D['eye_components']:
 ix=np.flatnonzero(lab==c);assert len(ix)==72
 oldmax=float(q[ix,2].max());depth=(1231-oldmax)/S;assert -.012<depth<0
 for i in ix: goal=P[i].copy();goal[2]+=depth;targets[int(i)]=goal
 eye_receipts[str(c)]={'before_anterior_source_x':oldmax,'target_anterior_source_x':1231,'recession_m':depth}
# Preserve skin outside source eye feature region, exact scalp/jaw/neck and all unrelated components.
dist=np.minimum(np.linalg.norm(P-P[lab==D['eye_components'][0]].mean(0),axis=1),np.linalg.norm(P-P[lab==D['eye_components'][1]].mean(0),axis=1))
locked=[int(i) for i in np.flatnonzero((lab==body)&((dist>.043)|(q[:,1]>355)|(q[:,1]<210))) if i not in targets]
uv=np.zeros((len(P),2));jw=np.zeros((len(P),4),np.uint8);w=np.zeros((len(P),4),np.float32);w[:,0]=1
U,r=solve(P,F,uv,jw,w,targets,locked,max_iter=45)
newq=screen(U)
for v in lidrows.values():
 ix=np.flatnonzero(np.isin(ids,v['strong_edge_ids']));v['after_strong_edge_median_px']=float(np.median(newq[ix,1]))
for c in D['eye_components']:eye_receipts[str(c)]['after_anterior_source_x']=float(newq[lab==c,2].max())
# Exact source labels on anatomical rings plus source visible hair surface masks, no invented hair depths.
A=np.array(Image.open(source).convert('RGB'));Y,X=np.mgrid[:724,:724];masks=[]
for k in range(3):
 a=A[:,k*724:(k+1)*724];R,G,B=a[:,:,0].astype(int),a[:,:,1].astype(int),a[:,:,2].astype(int);l,n=label(a.max(2).astype(int)-a.min(2)>22);fg=binary_fill_holes(l==np.argmax(np.bincount(l.ravel())[1:])+1)
 dark=(R<172)&(R>G+8)&(G>B+4)
 area=((Y<210)|(((X<248)|(X>514))&(Y<410))) if k==0 else (((X<434)|(Y<185))&(Y<510)) if k==1 else Y<512
 masks.append((binary_fill_holes(binary_closing(dark&fg&area,iterations=2))&fg&area).astype(float))
tri=U[F];cent=tri.mean(1);n=np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]);n/=np.maximum(np.linalg.norm(n,axis=1)[:,None],1e-12);s=screen(cent);px=[s[:,0],s[:,2]-724,1800-1448-S*cent[:,0]];ww=np.column_stack([np.maximum(n[:,2],0)**4,np.abs(n[:,0])**4,np.maximum(-n[:,2],0)**4]);ww/=np.maximum(ww.sum(1)[:,None],1e-8)
hp=sum(map_coordinates(m,[s[:,1],px[k]],order=1,mode='nearest',prefilter=False)*ww[:,k] for k,m in enumerate(masks))
parts=np.full(len(F),'skin',dtype='<U24');parts[(hp>.75)&(lab[F[:,0]]==body)]='source_visible_hair';parts[np.any(np.isin(F,list(lidset)),axis=1)]='source_eyelid_topology'
for c in D['eye_components']:parts[lab[F[:,0]]==c]='eye_globe_'+str(c)
partition={k:np.flatnonzero(parts==k).tolist() for k in sorted(set(parts.tolist()))};assert sum(map(len,partition.values()))==len(F)
receipt={'status':'HOLD_STRUCTURAL_EYELID_REVIEW','source_sha256':sha(source),'input_fit_sha256':sha(old),'lid_source_membership':lidrows,'eyes':eye_receipts,'geometry':r,'source_feature_partition':{k:len(v) for k,v in partition.items()},'hair_depth_unresolved':True,'visual_approval':False,'game_registration':False}
D['vertices']=U.tolist();D['geometry_receipt']=r;D['structural_receipt']=receipt
out.write_text(json.dumps(D));out.with_name('source-feature-partition.json').write_text(json.dumps(partition));out.with_name('structural-eyelid-receipt.json').write_text(json.dumps(receipt,indent=2))
print(json.dumps({k:v for k,v in receipt.items() if k!='lid_source_membership'},indent=2))
for s,v in lidrows.items(): print(s,v['old_strong_edge_median_px'],v['after_strong_edge_median_px'],v['source_upper_margin_px'])

