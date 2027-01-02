"""Audit actual source/V4/V5 foreleg motion at original keys and midpoints.
Torso intersection uses both-direction horizontal ray parity on posed torso
triangles; conservative local occupancy heuristic, not complete collision physics.
"""
from pathlib import Path
import argparse,json,numpy as np
from scipy.spatial.transform import Rotation,Slerp
from mount_maker import read_glb,access
from foreleg_refine import frame_world,tracks_for,deform
ROOT=Path(__file__).resolve().parent
def track_metrics(j,b,a):
 r={};nm={n['name']:i for i,n in enumerate(j['nodes'])}
 for c in a['channels']:
  t=c['target'];name=j['nodes'][t['node']]['name']
  if t['path']!='rotation' or not name.startswith(('hip_','knee_','hock_','hpaw_')):continue
  s=a['samplers'][c['sampler']];q=access(j,b,s['output']).astype(float);q/=np.linalg.norm(q,axis=1,keepdims=True);T=access(j,b,s['input']).ravel()
  ang=np.degrees(2*np.arccos(np.clip(abs((q[1:]*q[:-1]).sum(1)),0,1)));vel=ang/np.diff(T);loop=float(np.degrees(2*np.arccos(np.clip(abs(np.dot(q[0],q[-1])),0,1))))
  r[name]={'max_key_angle_step_deg':float(ang.max()),'max_velocity_deg_s':float(vel.max()),'max_adjacent_speed_change_deg_s':float(abs(np.diff(vel)).max()),'loop_rotation_gap_deg':loop}
 return r
def sample_tracks(j,b,a):
 T=tracks_for(j,b,a);first=a['samplers'][0];keys=access(j,b,first['input']).ravel();times=np.sort(np.r_[keys,(keys[1:]+keys[:-1])/2.]);out={}
 for k,v in T.items():
  if k[1]=='rotation':out[k]=Slerp(keys,Rotation.from_quat(v))(times).as_quat()
  else:out[k]=np.stack([np.interp(times,keys,v[:,i]) for i in range(v.shape[1])],axis=1)
 return times,out
def interior_count(points,tri):
 # Ray X: solve 2D barycentric coordinates in YZ plane, then intersect X.
 A=tri[:,0];B=tri[:,1];C=tri[:,2];v=B[:,1:]-A[:,1:];w=C[:,1:]-A[:,1:];det=v[:,0]*w[:,1]-v[:,1]*w[:,0];valid=abs(det)>1e-10;inside=0
 for p in points:
  d=p[1:]-A[:,1:];s=np.divide(d[:,0]*w[:,1]-d[:,1]*w[:,0],det,out=np.zeros_like(det),where=valid);t=np.divide(v[:,0]*d[:,1]-v[:,1]*d[:,0],det,out=np.zeros_like(det),where=valid)
  good=valid&(s>1e-7)&(t>1e-7)&(s+t<1-1e-7)
  hit=A[good,0]+s[good]*(B[good,0]-A[good,0])+t[good]*(C[good,0]-A[good,0]);hit=np.unique(np.round(hit,6));left=hit[hit<p[0]-.002];right=hit[hit>p[0]+.002]
  if len(left)%2 and len(right)%2:inside+=1
 return inside
def inspect(path):
 j,b=read_glb(path.read_bytes());ids=j['skins'][0]['joints'];p=j['meshes'][0]['primitives'][0];a=p['attributes'];P=access(j,b,a['POSITION']);J=access(j,b,a['JOINTS_0']);W=access(j,b,a['WEIGHTS_0']);F=access(j,b,p['indices']).reshape(-1,3)
 ib=access(j,b,j['skins'][0]['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
 dom=J[np.arange(len(J)),W.argmax(1)];names=[j['nodes'][i]['name'] for i in ids];torso_ids=[k for k,n in enumerate(names) if n in ['pelvis','spine1','spine2','chest','neck1']];pc=P[F].mean(1);sel=(pc[:,1]>.87)&(pc[:,2]<.97)&(pc[:,2]>-.98)&(np.isin(dom[F],torso_ids).sum(1)>=2);TF=F[sel]
 feet={f'{f}_{s}':np.where((P[:,0]*sign>0)&(P[:,2]*zsign>.40)&(P[:,1]<.16))[0]for s,sign in [('l',1),('r',-1)]for f,zsign in [('front',1),('hind',-1)]};allfeet=np.where((P[:,1]<.16)&(abs(P[:,2])>.40))[0]
 needed=np.unique(np.r_[TF.ravel(),allfeet]);remap=np.full(len(P),-1);remap[needed]=np.arange(len(needed));tfi=remap[TF];fi={s:remap[I]for s,I in feet.items()};afi=remap[allfeet]
 out={}
 for motion in ['idle','walk','run']:
  a=next(x for x in j['animations'] if x['name']==motion);times,T=sample_tracks(j,b,a);G=frame_world(j,T,len(times));D=deform(P[needed],J[needed],W[needed],G,ib,ids)
  counts={s:[] for s in feet};mins={s:[]for s in feet}
  for k in range(len(times)):
   tri=D[k,tfi]
   for s,I in fi.items():
    pts=D[k,I];counts[s].append(interior_count(pts,tri));mins[s].append(float(pts[:,1].min()))
  out[motion]={'sample_count_keys_and_midpoints':len(times),'times_s':times.tolist(),'angular':track_metrics(j,b,a),'torso_ray_intersection_vertex_count':counts,'hoof_min_y_m':mins,'global_hoof_min_y_m':D[:,afi,1].min(1).tolist(),'max_inside_vertices_each_side':{s:max(v)for s,v in counts.items()}}
 return out
parser=argparse.ArgumentParser();parser.add_argument('--baseline',type=Path,default=ROOT/'previous/cavalry_mount.glb');args=parser.parse_args()
r={k:inspect(p)for k,p in [('source',ROOT/'input/horse.glb'),('v8',args.baseline),('v9',ROOT/'output/cavalry_mount.glb')]}
for motion in ['idle','walk','run']:
 a=r['v8'][motion];b=r['v9'][motion];b['relative_to_v8']={}
 for s in ['front_l','front_r','hind_l','hind_r']:
  u=np.array(a['hoof_min_y_m'][s]);v=np.array(b['hoof_min_y_m'][s]);st=u<=.025;b['relative_to_v8'][s]={'v8_contact_sample_count':int(st.sum()),'contact_height_difference_max_m':float(abs(v[st]-u[st]).max()) if st.any() else None}
 u=np.array(a['global_hoof_min_y_m']);v=np.array(b['global_hoof_min_y_m']);mask=u<=.015
 b['relative_to_v8']['global_hoof_difference_max_m']=float(max(abs(u-v)))
 b['relative_to_v8']['global_grounded_difference_max_m']=float(max(abs((u-v)[mask]))) if mask.any() else None
 b['relative_to_v8']['new_hover_over_20mm_when_old_under_15mm']=int(((u<=.015)&(v>.020)).sum())
 b['relative_to_v8']['new_penetration_over_10mm_deeper']=int(((v<u-.010)&(v<0)).sum())
(ROOT/'output/v9_allhoof_audit.json').write_text(json.dumps(r,indent=2)+'\n')
print(json.dumps({k:{m:{'max_step':max(z['max_key_angle_step_deg']for z in v['angular'].values()),'max_inside':v['max_inside_vertices_each_side'],'contact':v.get('relative_to_v8')}for m,v in x.items()}for k,x in r.items()}))
