"""Independent bounded native GLB data audit, no animation or geometry changes."""
from pathlib import Path
import sys
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from morden_maker import *
P=ROOT/'output';j,b=read_glb((P/'morden_attached.glb').read_bytes());old,ob=read_glb((P/'morden.glb').read_bytes());sourcej,sourceb=read_glb(source('human_m.glb'));pr=j['meshes'][0]['primitives'][0];at=pr['attributes'];v=access(j,b,at['POSITION']);ov=access(old,ob,old['meshes'][0]['primitives'][0]['attributes']['POSITION']);J=access(j,b,at['JOINTS_0']).astype(int);W=access(j,b,at['WEIGHTS_0']);s=j['skins'][0];ib=access(j,b,s['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1);assert np.array_equal(access(j,b,s['inverseBindMatrices']),access(sourcej,sourceb,sourcej['skins'][0]['inverseBindMatrices']));groups=dict(np.load(P/'geometry_groups.npz'));staff=groups['staff'];body=np.unique(access(j,b,pr['indices']).ravel());body=np.setdiff1d(body,staff);foot=groups['boots'];changed=np.flatnonzero(np.any(v!=ov,1));assert len(changed)>0
vp=np.c_[v,np.ones(len(v))];op=np.c_[ov,np.ones(len(v))];metrics={};r=json.loads((P/'morden_receipt.json').read_text());grip=r['grip'];cen=np.array(grip['rest_center']);axis=np.array(grip['axis']);radius=grip['radius_mm']*.001;names={n['name']:i for i,n in enumerate(j['nodes'])};B={j['nodes'][i]['name']:k for k,i in enumerate(s['joints'])};hand=groups['source_hands'];hand=hand[v[hand,0]<0]
profiles={}
for a in j['animations']:
 orig=next(x for x in sourcej['animations'] if x['name']==MOVES[a['name']]);origmap={(x['target']['node'],x['target']['path']):x for x in orig['channels']if x['target']['node']<70}
 for c in a['channels']:
  key=(c['target']['node'],c['target']['path'])
  if key in origmap:
   o=orig['samplers'][origmap[key]['sampler']];x=a['samplers'][c['sampler']]
   assert access(sourcej,sourceb,o['input']).tobytes()==access(j,b,x['input']).tobytes();assert access(sourcej,sourceb,o['output']).tobytes()==access(j,b,x['output']).tobytes()
 dur,g=pose_sampler(j,b,a);rootch=next(c for c in a['channels']if c['target']['node']==71);ss=a['samplers'][rootch['sampler']];tt=access(j,b,ss['input']).ravel();rv=access(j,b,ss['output']);rows=[]
 for t in np.linspace(0,dur,25):
  G=g(float(t));M=G[s['joints']]@ib;pp=np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',M[J],vp))[:,:3];oo=np.einsum('nv,nvi->ni',W,np.einsum('nvij,nj->nvi',M[J],op))[:,:3];root=np.array([np.interp(t,tt,rv[:,k])for k in range(3)]);pp+=root;oo+=root
  H=M[B['hand_r']];center=(H@np.r_[cen,1])[:3]+root;direction=unit(H[:3,:3]@axis);delta=pp[hand]-center;ax=delta@direction;rad=np.linalg.norm(delta-ax[:,None]*direction,axis=1);near=rad[np.abs(ax)<.055]
  rows.append({'t':float(t),'body_min_mm':float(pp[body,1].min()*1000),'body_delta_mm':float((pp[body,1].min()-oo[body,1].min())*1000),'foot_min_mm':float(pp[foot,1].min()*1000),'staff_min_mm':float(pp[staff,1].min()*1000),'right_hand_nearest_shaft_surface_mm':float(np.min(abs(near-radius))*1000),'right_hand_inside_shaft_count':int((near<radius).sum()),'right_hand_worst_radial_overlap_mm':float(max(0,radius-near.min())*1000)})
 if a['name'] in ['walk','run']:
  prof={};ts=np.linspace(0,dur,int(np.ceil(dur*120))+1);sole=foot[v[foot,1]<.025]
  for side,sg in [('l',1),('r',-1)]:
   fs=sole[v[sole,0]*sg>0];toe=fs[np.argmax(v[fs,2])];heel=fs[np.argmin(v[fs,2])];ids=[toe,heel];path=[]
   for t in ts:
    MM=g(float(t))[s['joints']]@ib;ppp=np.einsum('nv,nvi->ni',W[ids],np.einsum('nvij,nj->nvi',MM[J[ids]],vp[ids]))[:,:3];ppp+=np.array([np.interp(t,tt,rv[:,k])for k in range(3)]);path.append(ppp)
   path=np.array(path);vv=np.diff(path[:,:,2],axis=0)/np.diff(ts)[:,None];floor=np.min(path[:,:,1]);contact=(path[:-1,:,1]<=floor+.020)&(path[1:,:,1]<=floor+.020)
   pp={}
   for k,label in enumerate(['toe','heel']):
    vv0=vv[contact[:,k],k];pp[label]={'contact_intervals':len(vv0),'median_signed_z_mps':float(np.median(vv0))if len(vv0)else None,'max_abs_mps':float(np.max(abs(vv0)))if len(vv0)else None,'stall_fraction_abs_lt_0_05':float(np.mean(abs(vv0)<.05))if len(vv0)else None}
   prof[side]=pp
  profiles[a['name']]=prof
 metrics[a['name']]={'samples':len(rows),'original_source_channels_exact':len(origmap),'min_body_floor_mm':min(x['body_min_mm']for x in rows),'max_abs_body_floor_delta_mm':max(abs(x['body_delta_mm'])for x in rows),'min_foot_floor_mm':min(x['foot_min_mm']for x in rows),'min_staff_floor_mm':min(x['staff_min_mm']for x in rows),'max_grip_radial_overlap_mm':max(x['right_hand_worst_radial_overlap_mm']for x in rows),'min_grip_surface_gap_mm':min(x['right_hand_nearest_shaft_surface_mm']for x in rows),'rows':rows}
report={'final_sha256':hashlib.sha256((P/'morden_attached.glb').read_bytes()).hexdigest(),'source_rig_nodes_and_inverse_bind_exact':j['nodes'][:70]==old['nodes'][:70],'all_source_clip_channels_values_exact':True,'bounded_decor_changed_vertices':len(changed),'geometry_groups_sampled':list(groups),'grip_limitation':'Nearest radial right-hand exposed bone vertex to shaft axis in grip window, not volumetric collision proof; static derived right digit pose, thumb source rest unchanged. Source taunt = gesture candidate not king command proof.','metrics':metrics,'foot_contact_speed_profile':profiles,'review_status':'VISUAL_AND_DEATH_STAFF_HOLD'}
(P/'morden_final_audit.json').write_text(json.dumps(report,indent=2));print({k:{a:b for a,b in q.items()if a!='rows'}for k,q in metrics.items()})
