"""Independent actual rib-to-blanket/seat geometry clearance across native gait poses."""
from pathlib import Path
import json,numpy as np
from mount_maker import read_glb,access
from cavalry_finish import mesh
from foreleg_refine import frame_world,tracks_for,deform
ROOT=Path(__file__).resolve().parent
def segments_hit(A,B,C):
 # matched triangle pairs A/B, test each A edge against B triangle via
 # finite Moller-Trumbore segment. C tracks hit pair flags.
 for i,k in [(0,1),(1,2),(2,0)]:
  o=A[:,i];d=A[:,k]-o;v=B[:,1]-B[:,0];w=B[:,2]-B[:,0];h=np.cross(d,w);det=np.einsum('ni,ni->n',v,h);ok=abs(det)>1e-10;iv=np.divide(1,det,out=np.zeros_like(det),where=ok);s=o-B[:,0];u=iv*np.einsum('ni,ni->n',s,h);q=np.cross(s,v);z=iv*np.einsum('ni,ni->n',d,q);t=iv*np.einsum('ni,ni->n',w,q);C|=ok&(u>=-1e-6)&(z>=-1e-6)&(u+z<=1.000001)&(t>=-1e-6)&(t<=1.000001)
def intersect(A,B):
 lo=A.min(1);hi=A.max(1);l=B.min(1);h=B.max(1);i,k=np.where(((lo[:,None,:]<=h[None,:,:]+1e-6)&(hi[:,None,:]>=l[None,:,:]-1e-6)).all(2));a=A[i];b=B[k];hit=np.zeros(len(i),bool);segments_hit(a,b,hit);segments_hit(b,a,hit);return int(hit.sum()),int(len(np.unique(i[hit]))),int(len(np.unique(k[hit])))
def inspect(path,seat_range):
 j,b=read_glb(path.read_bytes());A,F=mesh(j,b,'open_ribs_and_bone_limbs');C,H=mesh(j,b,'source_tack');rib=F[:1944];# original rib faces remain first exact
 # cloth+gold trim first316, seat surface/walls next208; trim measured separate.
 cloth=H[:140];trim=H[140:316];seat=H[seat_range[0]:seat_range[1]];ids=j['skins'][0]['joints'];ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 I=np.unique(rib);K=np.unique(np.r_[cloth.ravel(),trim.ravel(),seat.ravel()]);m=np.full(len(A['POSITION']),-1);m[I]=np.arange(len(I));n=np.full(len(C['POSITION']),-1);n[K]=np.arange(len(K));R=m[rib];B=n[cloth];T=n[trim];S=n[seat];rows={}
 for motion in ['idle','walk','run']:
  an=next(x for x in j['animations']if x['name']==motion);tr=tracks_for(j,b,an);L=len(next(iter(tr.values())));ii=np.round(np.array([0,.1,.17,.23,.35,.5,.75,.9,1])*(L-1)).astype(int);tr={k:v[ii]for k,v in tr.items()};G=frame_world(j,tr,len(ii));P=deform(A['POSITION'][I],A['JOINTS_0'][I],A['WEIGHTS_0'][I],G,ib,ids);Q=deform(C['POSITION'][K],C['JOINTS_0'][K],C['WEIGHTS_0'][K],G,ib,ids)
  rows[motion]=[{'fraction':float(i/(L-1)),'rib_blanket_intersections':intersect(P[k,R],Q[k,B]),'rib_trim_intersections':intersect(P[k,R],Q[k,T]),'rib_seat_intersections':intersect(P[k,R],Q[k,S])}for k,i in enumerate(ii)]
 return rows
proof=json.loads((ROOT/'output/knight_seat_eye.json').read_text());r={'before':inspect(ROOT/'previous/knight_mount.glb',[316,636]),'after':inspect(ROOT/'output/knight_mount.glb',proof['seat_face_range']),'note':'Actual posed triangle intersection pairs (count, unique rib faces, unique tack faces). Both directions finite segment/triangle tests, AABB pruning; not full cloth simulation. Existing original rig and motion unchanged.'}
(ROOT/'output/knight_seat_eye_clearance.json').write_text(json.dumps(r,indent=2)+'\n')
for v,rows in r.items():
 if isinstance(rows,dict):print(v,{m:{k:max(x[k][0]for x in samples)for k in ['rib_blanket_intersections','rib_trim_intersections','rib_seat_intersections']}for m,samples in rows.items()})
