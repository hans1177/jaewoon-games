"""Exact non-coplanar triangle intersection screening for visual plate and body.
No gameplay simulation, all source motions preserved and samples explicitly bounded."""
from pathlib import Path
import sys,json,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
from glbcheck import trs
from scipy.spatial import cKDTree
R=Path(__file__).resolve().parent;SAMPLES=int(sys.argv[1]) if len(sys.argv)>1 else 81
J,b=read_glb((R/'output/bone_shield.glb').read_bytes());rec=json.loads((R/'output/bone_shield_receipt.json').read_text());pr=J['meshes'][0]['primitives'][0];attrs=pr['attributes'];P=access(J,b,attrs['POSITION']);W=access(J,b,attrs['WEIGHTS_0']);j=access(J,b,attrs['JOINTS_0']);F=access(J,b,pr['indices']).reshape(-1,3)
B=J['skins'][0]['joints'];bn={J['nodes'][k]['name']:i for i,k in enumerate(B)};ns={n['name']:i for i,n in enumerate(J['nodes'])};par={k:i for i,n in enumerate(J['nodes']) for k in n.get('children',[])};ib=access(J,b,J['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);dom=j[np.arange(len(j)),W.argmax(1)]
s=J['meshes'][1]['primitives'][0];SP=access(J,b,s['attributes']['POSITION']);SF=access(J,b,s['indices']).reshape(-1,3);end=rec['shield_face_ranges_before_filter'][1];assert end<len(SF);disc=SP[SF[:end]];band=SP[SF[end:]]
forearm=F[np.sum(dom[F]==bn['lowerarm_l'],axis=1)>=2]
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
report={}
for ani in J['animations']:
 tracks={}
 for c in ani['channels']:
  n=J['nodes'][c['target']['node']]['name'];s=ani['samplers'][c['sampler']];tracks[n,c['target']['path']]=(access(J,b,s['input']).ravel(),access(J,b,s['output']))
 def interp(k,t,default):
  if k not in tracks:return np.asarray(default,float)
  ts,v=tracks[k];t=np.clip(t,ts[0],ts[-1]);return Slerp(ts,Rotation.from_quat(v))([t]).as_quat()[0] if k[1]=='rotation' else np.array([np.interp(t,ts,v[:,q]) for q in range(v.shape[1])])
 def mat(n,t):
  nd=J['nodes'][ns[n]];return trs(nd,interp((n,'translation'),t,nd.get('translation',[0,0,0])),interp((n,'rotation'),t,nd.get('rotation',[0,0,0,1])),interp((n,'scale'),t,nd.get('scale',[1,1,1])))
 dur=max(t[-1] for t,v in tracks.values());rows=[]
 for t in np.linspace(0,dur,SAMPLES):
  glob={}
  for i,n in enumerate(J['nodes'][:70]):
   q=mat(n['name'],t);glob[i]=glob[par[i]]@q if i in par else q
  M=np.stack([glob[k] for k in B])@ib;v=(np.einsum('vjik,vk->vji',M[j],np.c_[P,np.ones(len(P))])*W[:,:,None]).sum(1)[:,:3]
  q=(np.c_[v,np.ones(len(v))]@np.linalg.inv(mat('shield_plate',t)).T)[:,:3]
  a=crosses(q[F],disc);z=crosses(q[forearm],band)
  # Sampling for band/forearm near contact if not intersecting.
  d=float(cKDTree(q[np.unique(forearm)]).query(band.reshape(-1,3))[0].min()*1000)
  rows.append({'time':float(t),'disc_body_pair_intersections':a,'forearm_band_intended_pair_intersections':z,'forearm_band_nearest_vertex_mm':d})
 report[ani['name']]={'samples':len(rows),'disc_body_intersection_frames':sum(x['disc_body_pair_intersections']>0 for x in rows),'peak_disc_body_pair_intersections':max(x['disc_body_pair_intersections'] for x in rows),'forearm_band_contact_frames':sum(x['forearm_band_intended_pair_intersections']>0 for x in rows),'forearm_band_nearest_vertex_max_mm':max(x['forearm_band_nearest_vertex_mm'] for x in rows),'intersecting_frames':[x for x in rows if x['disc_body_pair_intersections']>0]}
res={'glb_sha256':rec['sha256'],'disc_triangle_count':end,'actual_non_coplanar_edge_triangle_intersections':report,'limitation':f'{SAMPLES} exact source-pose times per clip; coplanar overlap and unsampled phases not certified; forearm band crossings are intentional mounting contact, disc crossings are undesired.'}
(R/('output/bone_shield_collision_audit.json' if SAMPLES==81 else f'output/bone_shield_collision_audit_{SAMPLES}.json')).write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
