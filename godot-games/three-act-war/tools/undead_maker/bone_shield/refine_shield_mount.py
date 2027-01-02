"""One final equipment-only micro adjustment of measured residual triangle crossings.
Exact source 69-bone motion unchanged; no mechanics or game/runtime edits."""
from pathlib import Path
import sys,json,hashlib,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from glbcheck import trs
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent
orig=Path(sys.argv[1]) if len(sys.argv)>1 else R/'output/bone_shield.glb'
dest=Path(sys.argv[2]) if len(sys.argv)>2 else R/'output/bone_shield_refined.glb'
raw=orig.read_bytes();assert sha_git(raw)=='96420d6818afcc485e6152de21bc11509407dcf7'
J,b=read_glb(raw);rec=json.loads((R/'output/bone_shield_receipt.json').read_text());pr=J['meshes'][0]['primitives'][0];attrs=pr['attributes'];P=access(J,b,attrs['POSITION']);W=access(J,b,attrs['WEIGHTS_0']);j=access(J,b,attrs['JOINTS_0']);F=access(J,b,pr['indices']).reshape(-1,3)
B=J['skins'][0]['joints'];bn={J['nodes'][k]['name']:i for i,k in enumerate(B)};ns={n['name']:i for i,n in enumerate(J['nodes'])};par={k:i for i,n in enumerate(J['nodes']) for k in n.get('children',[])};ib=access(J,b,J['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);dom=j[np.arange(len(j)),W.argmax(1)]
s=J['meshes'][1]['primitives'][0];SP=access(J,b,s['attributes']['POSITION']);SF=access(J,b,s['indices']).reshape(-1,3);end=rec['shield_face_ranges_before_filter'][1];disc=SP[SF[:end]];band=SP[SF[end:]]
forearm=F[np.sum(dom[F]==bn['lowerarm_l'],axis=1)>=2]
frame=rec['shield_frame_m'];C,X,Y,Z=map(np.asarray,[frame['center'],frame['x'],frame['y'],frame['outward']]);offset=rec['shield_fit']['selected_offset_m'];O=C-Z*offset
G=np.array(rec['grip_center_rest_m']);base,_=read_glb((R/'input/skeleton_pirate.glb').read_bytes());pos=global_pos(base);nm={n['name']:i for i,n in enumerate(base['nodes'])};A=unit(pos[nm['pinky_01_l']]-pos[nm['index_01_l']])
def crosses(A,B):
 # Broad-phase discard body triangles outside entire shield geometry bbox.
 blo=B.min((0,1));bhi=B.max((0,1));lo=A.min(1);hi=A.max(1);keep=np.all((lo<=bhi+1e-8)&(hi>=blo-1e-8),1);A=A[keep];lo=lo[keep];hi=hi[keep]
 if not len(A):return 0
 bl=B.min(1);bh=B.max(1);ix,iy=np.where(np.all((lo[:,None,:]<=bh[None,:,:]+1e-8)&(hi[:,None,:]>=bl[None,:,:]-1e-8),2))
 if not len(ix):return 0
 a=A[ix];b=B[iy]
 def direct(x,y):
  hit=np.zeros(len(x),bool);e1=y[:,1]-y[:,0];e2=y[:,2]-y[:,0]
  for q in range(3):
   start=x[:,q];d=x[:,(q+1)%3]-start;h=np.cross(d,e2);det=np.einsum('ij,ij->i',e1,h);ok=np.abs(det)>1e-12;inv=np.zeros_like(det);inv[ok]=1/det[ok];sv=start-y[:,0];u=inv*np.einsum('ij,ij->i',sv,h);r=np.cross(sv,e1);vv=inv*np.einsum('ij,ij->i',d,r);t=inv*np.einsum('ij,ij->i',e2,r);hit|=ok&(u>=-1e-7)&(vv>=-1e-7)&(u+vv<=1+1e-7)&(t>=-1e-7)&(t<=1+1e-7)
  return hit
 return int((direct(a,b)|direct(b,a)).sum())
w=Writer(J,b);report={}
states=np.array([(r,p,t) for r in [0,.006,.012,.018] for p,t in [(0,0),(-7,0),(7,0),(-12,0),(12,0),(0,-7),(0,7),(0,-12),(0,12)]],float);state0=0
for ai,ani in enumerate(J['animations']):
 if ani['name'] not in ['block','attack']:continue
 tracks={}
 for c in ani['channels']:
  n=J['nodes'][c['target']['node']]['name'];s=ani['samplers'][c['sampler']];tracks[n,c['target']['path']]=(access(J,b,s['input']).ravel(),access(J,b,s['output']))
 def interp(k,t,default):
  if k not in tracks:return np.asarray(default,float)
  ts,v=tracks[k];t=np.clip(t,ts[0],ts[-1]);return Slerp(ts,Rotation.from_quat(v))([t]).as_quat()[0] if k[1]=='rotation' else np.array([np.interp(t,ts,v[:,q]) for q in range(v.shape[1])])
 def mat(n,t):
  nd=J['nodes'][ns[n]];return trs(nd,interp((n,'translation'),t,nd.get('translation',[0,0,0])),interp((n,'rotation'),t,nd.get('rotation',[0,0,0,1])),interp((n,'scale'),t,nd.get('scale',[1,1,1])))
 def pose(t):
  glob={}
  for i,n in enumerate(J['nodes'][:70]):
   q=mat(n['name'],t);glob[i]=glob[par[i]]@q if i in par else q
  M=np.stack([glob[k] for k in B])@ib;return M
 def skin(M):return (np.einsum('vjik,vk->vji',M[j],np.c_[P,np.ones(len(P))])*W[:,:,None]).sum(1)[:,:3]
 def mod(S,M,state):
  rr,pp,tt=state;rot=Rotation.from_rotvec(S[:3,:3]@X*np.deg2rad(pp))*Rotation.from_rotvec(S[:3,:3]@Y*np.deg2rad(tt));Rr=rot.as_matrix();anchor=(M[bn['lowerarm_l']]@np.r_[O,1])[:3]
  T=S.copy();T[:3,:3]=Rr@S[:3,:3];T[:3,3]=anchor+Rr@(S[:3,3]-anchor)+S[:3,:3]@Z*rr;return T
 def collision(v,T):
  q=(np.c_[v,np.ones(len(v))]@np.linalg.inv(T).T)[:,:3];cross=crosses(q[F],disc);support=crosses(q[forearm],band);return cross,support
 dur=max(t[-1] for t,v in tracks.values());ts=np.linspace(0,dur,81);Ms=[pose(t) for t in ts];V=[skin(M) for M in Ms];Sh=[mat('shield_plate',t) for t in ts];initial=[collision(v,S) for v,S in zip(V,Sh)];bad=np.flatnonzero([z[0]>0 for z in initial]);window={k for i in bad for k in range(max(0,i-3),min(len(ts),i+4))}
 cost=np.full((len(ts),len(states)),1e8);cross=np.full(cost.shape,-1);support=np.full(cost.shape,-1)
 for k,(M,v,S) in enumerate(zip(Ms,V,Sh)):
  opts=range(len(states)) if k in window else [0]
  for l in opts:
   state=states[l];c,z=initial[k] if l==0 else collision(v,mod(S,M,state));cross[k,l]=c;support[k,l]=z;cost[k,l]=c*800+(500 if not z else 0)+state[0]*1800+abs(state[1])*.09+abs(state[2])*.09
 d=states[None,:,:]-states[:,None,:];trans=(d[:,:,0]*1000)**2*.035+(d[:,:,1]**2+d[:,:,2]**2)*.06
 dp=cost[0];hist=[]
 for k in range(1,len(ts)):
  v=dp[:,None]+trans;ii=v.argmin(0);hist.append(ii);dp=cost[k]+v[ii,np.arange(len(states))]
 idx=int(dp.argmin());path=[idx]
 for ii in reversed(hist):idx=int(ii[idx]);path.append(idx)
 path=np.asarray(path[::-1]);chosen=states[path];cc=cross[np.arange(len(ts)),path];ss=support[np.arange(len(ts)),path];report[ani['name']]={'original_intersection_frames':int(len(bad)),'refined_control_intersection_frames':int((cc>0).sum()),'refined_peak_pairs':int(cc.max()),'support_contact_frames':int((ss>0).sum()),'max_radial_shift_mm':float(chosen[:,0].max()*1000),'pitch_range_deg':list(map(float,[chosen[:,1].min(),chosen[:,1].max()])),'twist_range_deg':list(map(float,[chosen[:,2].min(),chosen[:,2].max()]))}
 # Retain original equipment trajectories away from failed intervals; add audited source times
 # and all existing dense visual keys. Recalculate both flexible straps from actual hand anchor.
 time=np.unique(np.r_[ts,tracks['shield_plate','translation'][0]]).astype(np.float32);params=np.array([np.interp(time,ts,chosen[:,k]) for k in range(3)]).T
 data={k:{q:[] for q in ['translation','rotation','scale']} for k in ['shield_plate','shield_grip_strap_a','shield_grip_strap_b']}
 for t,st in zip(time,params):
  M=pose(t);T=mod(mat('shield_plate',t),M,st);data['shield_plate']['translation'].append(T[:3,3]);data['shield_plate']['rotation'].append(Rotation.from_matrix(T[:3,:3]).as_quat());data['shield_plate']['scale'].append([1,1,1])
  for k,sign in [('shield_grip_strap_a',1),('shield_grip_strap_b',-1)]:
   a=(M[bn['hand_l']]@np.r_[G+A*sign*.041,1])[:3];rear=C+X*sign*.064+Y*.13-Z*.009;bp=(T@np.r_[rear,1])[:3];d=bp-a;rot,_=Rotation.align_vectors([unit(d)],[[0,1,0]]);data[k]['translation'].append(a);data[k]['rotation'].append(rot.as_quat());data[k]['scale'].append([.22,np.linalg.norm(d),.22])
 for c in w.j['animations'][ai]['channels']:
  n=J['nodes'][c['target']['node']]['name'];k=c['target']['path']
  if n not in data:continue
  s=w.j['animations'][ai]['samplers'][c['sampler']];s['input']=w.arr(time,'SCALAR',limits=True);s['output']=w.arr(data[n][k],'VEC4' if k=='rotation' else 'VEC3');s['interpolation']='LINEAR'
 print(ani['name'],report[ani['name']],flush=True)
w.save(dest);new=dest.read_bytes();report['base_git']=sha_git(raw);report['result_git']=sha_git(new);report['result_sha256']=hashlib.sha256(new).hexdigest();(dest.parent/'shield_mount_refinement.json').write_text(json.dumps(report,indent=2));print(report,flush=True)
