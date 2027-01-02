"""Death-only cloth settlement shape keys; no source joint or nondeath track changes.
Run on the exact deterministic V5 GLB. Preserve all base vertex and skin buffers.
"""
from death_groups import out as groups
from zombie_maker import *
from scipy.spatial import cKDTree
# Reuse exact emitted GLB evaluator; no mutation from helper prefix.
exec(open(ROOT/'audit_zombie_seams.py').read().split('f=access(j,b,pr')[0])
from pathlib import Path
v5=path.read_bytes();expected='2db29799fb24685148e9a98f5e1902c7f9bb2e1dcd08d0608b63e0d5751e6208'
assert hashlib.sha256(v5).hexdigest()==expected
cloth=np.unique(np.r_[groups['rag_layers'],groups['teal_tabard']])
noncloth=np.setdiff1d(np.arange(len(v)),cloth);solid=np.unique(np.r_[groups['pants'],groups['torso'],groups['belt'],groups['boots']])
a=next(x for x in j['animations'] if x['name']=='death');tr=tracks(a);duration=max(x[0][-1] for x in tr.values())
# Per-pose correction shape keys. Underbody folds settle near the body's lowest actual
# surface, top-side layers are compressed only near the underlying trouser/torso shell.
# Source die_back preserves an arch which leaves heels and back of head above
# the settled torso. Apply only bounded late additive rotations at two thigh
# and neck source joints, derived geometrically from actual body surface.
orig_tr=dict(tr);jidx={nodes[x]['name']:k for k,x in enumerate(sk['joints'])};jn={nodes[x]['name']:x for x in sk['joints']}
G0=poses(orig_tr,duration*.85);P0=deform(G0);target_y=float(P0[groups['torso'],1].min()+.008);angles={}
for name,ids,limit in [('thigh_l',groups['boots'][v[groups['boots'],0]>0],9),('thigh_r',groups['boots'][v[groups['boots'],0]<0],9),('neck_01',groups['hair'],12)]:
 pivot=G0[jidx[name],:3,3];pts=P0[ids]-pivot
 # One degree-scale pitch correction in world coordinates, smallest angle
 # attaining near-contact at the actual heel/back-head contour.
 grid=np.linspace(-limit,limit,int(limit*40)+1);rank=[]
 for deg in grid:
  Y=(Rotation.from_euler('x',deg,degrees=True).apply(pts)+pivot)[:,1].min()
  rank.append((abs(float(Y)-target_y)+abs(deg)*.00012,abs(deg),deg,float(Y)))
 best=min(rank);angles[name]={'world_pitch_deg':float(best[2]),'source_min_mm':float(P0[ids,1].min()*1000),'target_surface_min_mm':float(best[3]*1000)}
# Sample source interpolation exactly and add correction only in settled end.
corrected={}
for name,row in angles.items():
 node=jn[name];par=parents[node];pidx=sk['joints'].index(par);old=orig_tr[node,'rotation'];t=np.unique(np.r_[old[0],np.linspace(0,duration,int(duration*120)+2),duration*np.array([.60,.85,1])]).astype(np.float32);t=np.unique(t);qs=[]
 for tt in t:
  u=np.clip((tt/duration-.60)/.25,0,1);ease=u*u*(3-2*u);P=poses(orig_tr,float(tt))[pidx,:3,:3];P=P/np.linalg.norm(P,axis=0);delta=Rotation.from_euler('x',row['world_pitch_deg']*ease,degrees=True).as_matrix();R=Rotation.from_quat(val(orig_tr,node,'rotation',float(tt),[0,0,0,1])).as_matrix();q=Rotation.from_matrix(P.T@delta@P@R).as_quat();qs.append(q)
 qq=np.asarray(qs,np.float32);corrected[node]=(t,qq);tr[node,'rotation']=(t,qq,Slerp(t,Rotation.from_quat(qq)))
fractions=[.55,.65,.85];deltas=[];targets=[]
for frac in fractions:
 G=poses(tr,float(duration*frac));P=deform(G);Y=float(P[noncloth,1].min());floor_target=Y-.002
 C=P[cloth];dy=np.maximum(0.,floor_target-C[:,1])
 # Compress only protruding outward top-edge cloth if near a solid body surface.
 # Upper contour from 12 local actual body vertices in the projected horizontal plane.
 dist,ind=cKDTree(P[solid][:,[0,2]]).query(C[:,[0,2]],k=12);upper=P[solid[ind],1].max(1)
 near=np.clip((.14-dist[:,0])/.10,0,1)
 top=np.maximum(0,C[:,1]-upper-.028)*near
 dy-=np.minimum(top,.065)
 # Never pull floor-facing folds below the desired plane.
 dy=np.maximum(dy,floor_target-C[:,1]);dy=np.clip(dy,-.065,.160)
 M=G@ib;L=np.einsum('nv,nvij->nij',W[cloth],M[Q[cloth],:3,:3])
 dd=np.zeros_like(v,dtype=np.float32);delta=np.c_[np.zeros(len(dy)),dy,np.zeros(len(dy))];dd[cloth]=np.linalg.solve(L,delta[...,None])[...,0]
 deltas.append(dd);targets.append({'fraction':frac,'torso_min_before_mm':float(P[groups['torso'],1].min()*1000),'cloth_min_before_mm':float(C[:,1].min()*1000),'max_absolute_morph_mm':float(np.linalg.norm(dd,axis=1).max()*1000),'morphed_vertex_count':int(np.count_nonzero(np.linalg.norm(dd,axis=1)>1e-7))})
def weights(t):
 f=t/duration;knots=[0,.40,.55,.65,.85,1];table=np.array([[0,0,0],[0,0,0],[1,0,0],[0,1,0],[0,0,1],[0,0,1]],float);return np.array([np.interp(f,knots,table[:,i])for i in range(3)])
def shaped(G,w):
 P=deform(G);L=np.einsum('nv,nvij->nij',W[cloth],(G@ib)[Q[cloth],:3,:3]);dd=sum(w[k]*deltas[k][cloth] for k in range(3));P[cloth]+=np.einsum('nij,nj->ni',L,dd);return P
wr=Writer(j,b);mp=wr.j['meshes'][0];mp['weights']=[0,0,0];mp['extras']={**mp.get('extras',{}),'targetNames':['death_cloth_impact','death_cloth_settle','death_cloth_rest']};mp['primitives'][0]['targets']=[{'POSITION':wr.arr(dd,'VEC3',target=34962,limits=True)} for dd in deltas]
root=next(i for i,n in enumerate(nodes) if n['name']=='zombie_ground_correction');meshnode=next(i for i,n in enumerate(nodes) if n.get('mesh')==0);z=next(x for x in wr.j['animations'] if x['name']=='death');ci=next(x for x in z['channels'] if x['target']['node']==root and x['target']['path']=='translation');s=z['samplers'][ci['sampler']]
ts=np.unique(np.r_[tr[root,'translation'][0], np.linspace(0,duration,int(duration*120)+2),duration*np.array([.4,.55,.65,.85,1])]).astype(np.float32);ts=np.unique(ts);offset=[];ww=[];rows=[]
for t in ts:
 G=poses(tr,float(t));w=weights(float(t));P=shaped(G,w);old=val(tr,root,'translation',float(t),[0,0,0]);# active morph aware root correction
 shift=.004-float(P[:,1].min());new=old+np.array([0,shift,0]);offset.append(new);ww.append(w);P[:,1]+=shift
 rows.append({'t':float(t),'weight':w.tolist(),'floor_min_mm':float(P[:,1].min()*1000),'torso_min_mm':float(P[groups['torso'],1].min()*1000),'rag_min_mm':float(P[groups['rag_layers'],1].min()*1000),'pants_min_mm':float(P[groups['pants'],1].min()*1000),'boots_min_mm':float(P[groups['boots'],1].min()*1000),'hair_min_mm':float(P[groups['hair'],1].min()*1000),'delta_root_mm':float(shift*1000)})
s['input']=wr.arr(ts,'SCALAR',limits=True);s['output']=wr.arr(np.asarray(offset,np.float32),'VEC3')
for c in z['channels']:
 if c['target']['node'] in corrected and c['target']['path']=='rotation':
  tt,qq=corrected[c['target']['node']];ss=z['samplers'][c['sampler']];ss['input']=wr.arr(tt,'SCALAR',limits=True);ss['output']=wr.arr(qq,'VEC4')
z['channels'].append({'sampler':len(z['samplers']),'target':{'node':meshnode,'path':'weights'}});z['samplers'].append({'input':wr.arr(ts,'SCALAR',limits=True),'output':wr.arr(np.asarray(ww,np.float32).ravel(),'SCALAR'),'interpolation':'LINEAR'})
wr.save(path);raw=path.read_bytes();J,BB=read_glb(raw)
# Byte-exact original animation arrays on all five clips and all death source joint channels.
assert all(x==next(y for y in J['animations'] if y['name']==x['name']) for x in j['animations'] if x['name']!='death')
for c in a['channels']:
 if c['target']['node']==root or (c['target']['node'] in corrected and c['target']['path']=='rotation'):continue
 old=a['samplers'][c['sampler']];new=next(x for x in J['animations'] if x['name']=='death')['samplers'][c['sampler']]
 for k in ['input','output']:assert access(j,b,old[k]).tobytes()==access(J,BB,new[k]).tobytes()
for k,ix in att.items():assert access(j,b,ix).tobytes()==access(J,BB,J['meshes'][0]['primitives'][0]['attributes'][k]).tobytes()
assert access(j,b,pr['indices']).tobytes()==access(J,BB,J['meshes'][0]['primitives'][0]['indices']).tobytes()
# Midpoint between actual emitted keys, exact source motion plus linear shape interpolation.
mins=[];settled=[]
for i in range(len(ts)-1):
 t=float((ts[i]+ts[i+1])/2);P=shaped(poses(tr,t),(np.array(ww[i])+ww[i+1])/2)
 old=val(tr,root,'translation',t,[0,0,0]);P[:,1]+=((np.array(offset[i])+offset[i+1])/2-old)[1];mins.append(float(P[:,1].min()*1000))
 if t>=duration*.75:settled.append(float(P[groups['torso'],1].min()*1000))
r={'previous_sha256':expected,'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw),'selected_cloth_vertices':len(cloth),'morph_targets':targets,'original_base_buffers_exact':True,'all_five_nondeath_animations_exact':True,'death_joint_channels_exact':36,'death_additive_rotation_corrections':angles,'death_parent_ground_only_recalibrated':True,'actual_morph_aware_midpoint_floor_min_mm':min(mins),'settled_torso_max_min_mm':max(settled),'samples':rows}
(ROOT/'output'/'zombie_death_v6_contact.json').write_text(json.dumps(r,indent=2));print({k:v for k,v in r.items() if k!='samples'});print('FINAL',rows[-1])
