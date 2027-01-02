"""V3 contact-only candidate. Preserve V2 base arrays and four unaffected source clips."""
from ghoul_maker import *
from scipy.spatial import cKDTree
# V2 exact independent group audit and skin evaluator, not V3-derived group labels.
exec(open(ROOT/'audit_ghoul.py').read().split('# Actual emitted skin sampling')[0])
ns={};exec(open(ROOT/'ghoul_ground.py').read().split('wr=Writer(j,b)')[0],ns)
poses,deform,tracks,val,ib,parents,Q,W=map(ns.get,['poses','deform','tracks','val','ib','parents','Q','W'])
src=P/'ghoul.glb';expected='94e8cf238cf4a9aeb6d4be0c6b633778e1e0d815012acb68fb331bd9752d0fed';assert hashlib.sha256(src.read_bytes()).hexdigest()==expected
nodeid={n['name']:i for i,n in enumerate(j['nodes'])};root=nodeid['ghoul_ground_correction'];meshnode=nodeid['ghoul_mesh'];ji={j['nodes'][k]['name']:i for i,k in enumerate(s['joints'])};boneidx={k:i for i,k in enumerate(s['joints'])}
allverts=np.arange(len(v));morphs=[];target_names=[];report={}
wr=Writer(j,b)
# Local joint correction delta from desired world rotation, derived from source pose.
def rotate(tr,name,t,delta,G=None):
 i=nodeid[name];G=poses(tr,t) if G is None else G;pm=G[boneidx[parents[i]],:3,:3];pm/=np.linalg.norm(pm,axis=0);rot=Rotation.from_quat(val(tr,i,'rotation',t,[0,0,0,1])).as_matrix();return Rotation.from_matrix(pm.T@delta@pm@rot).as_quat()
def apply_tracks(tr,curves):
 for name,(times,values) in curves.items():
  key=(nodeid[name],'rotation');tr[key]=(times,values,Slerp(times,Rotation.from_quat(values)))
def new_local(tr,name,t,q):
 old=tr[nodeid[name],'rotation'];tr[nodeid[name],'rotation']=(np.array([t]),np.array([q]),None);return old
def shape_delta(G,ids,dy):
 L=np.einsum('nv,nvij->nij',W[ids],(G@ib)[Q[ids],:3,:3]);delta=np.c_[np.zeros(len(ids)),dy,np.zeros(len(ids))];dd=np.zeros_like(v,dtype=np.float32);dd[ids]=np.linalg.solve(L,delta[...,None])[...,0];return dd
def shaped(G,ds,ws):
 P=deform(G);dd=sum(w*d for w,d in zip(ws,ds));ids=np.flatnonzero(np.linalg.norm(dd,axis=1)>1e-8)
 if len(ids):
  L=np.einsum('nv,nvij->nij',W[ids],(G@ib)[Q[ids],:3,:3]);P[ids]+=np.einsum('nij,nj->ni',L,dd[ids])
 return P
def weights(t,knots,values):return np.array([np.interp(t,knots,values[:,i])for i in range(values.shape[1])])
def export(name,curves,ts,ys,weights_local,offset_index):
 z=next(x for x in wr.j['animations']if x['name']==name)
 for c in z['channels']:
  n=c['target']['node'];k=c['target']['path'];ss=z['samplers'][c['sampler']]
  if n==root and k=='translation':tt,qq=ts,np.asarray(ys,np.float32);typ='VEC3'
  elif j['nodes'][n]['name'] in curves and k=='rotation':tt,qq=curves[j['nodes'][n]['name']];typ='VEC4'
  else:continue
  ss['input']=wr.arr(tt,'SCALAR',limits=True);ss['output']=wr.arr(qq,typ)
 return z,ts,weights_local,offset_index
def attack():
 name='attack';a=next(x for x in j['animations']if x['name']==name);orig=tracks(a);tr=dict(orig);duration=max(x[0][-1]for x in tr.values());ts=np.unique(np.r_[np.linspace(0,duration,151),*[x[0]for x in tr.values()]]).astype(np.float32);ts=np.unique(ts)
 curves={n:(ts,[])for n in ['lowerarm_l','lowerarm_r']}; angles={n:[]for n in curves}
 # For each actual source sample, put lowest foot on floor, and minimally flex the forearm
 # away from floor if the original extra-long Ghoul hook would otherwise penetrate.
 for t in ts:
  G=poses(orig,float(t));P0=deform(G);foot=P0[groups['bare_feet'],1].min();want=foot+.002
  for n,(tt,qs) in curves.items():
   side=1 if n.endswith('_l') else -1;ids=groups['source_claws'];ids=ids[v[ids,0]*side>0];low=ids[np.argmin(P0[ids,1])];deficit=want-P0[low,1]
   pivot=G[ji[n],:3,3];lever=P0[low]-pivot;axis=np.cross(lever,[0,1,0]);length=np.linalg.norm(axis)
   angle=0 if deficit<=0 or length<1e-5 else min(np.deg2rad(14),deficit/length*1.16)
   delta=Rotation.from_rotvec(axis/max(length,1e-9)*angle).as_matrix();q=rotate(orig,n,float(t),delta,G);qs.append(q);angles[n].append(float(np.rad2deg(angle)))
 curves={n:(t,np.asarray(q,np.float32))for n,(t,q) in curves.items()};apply_tracks(tr,curves)
 # Cloth is not a hard bone. Shape keys compress low tabard tips upward only during
 # original lunge; each shape is actual inverse-skinned delta at a measured key.
 ids=groups['teal_tabard'];knots=[0,.17,.208333,.229167,.25,.275,.315,.36,.45,.56,duration];sample=knots[2:7];deltas=[]
 for t in sample:
  G=poses(tr,t);P0=deform(G);foot=P0[groups['bare_feet'],1].min();dy=np.maximum(0,foot+.004-P0[ids,1]);dy=np.minimum(dy,.105);deltas.append(shape_delta(G,ids,dy))
 K=np.array(knots);T=np.zeros((len(knots),len(sample)));T[2:7]=np.eye(len(sample))
 offset_index=len(morphs);morphs.extend(deltas);target_names.extend(['attack_tabard_'+str(i)for i in range(len(deltas))])
 out=[];ws=[];rows=[]
 for t in ts:
  G=poses(tr,float(t));w=weights(float(t),K,T);P0=shaped(G,deltas,w);old=val(orig,root,'translation',float(t),[0,0,0]);foot=float(P0[groups['bare_feet'],1].min())
  shift=.004-float(P0[:,1].min());P0[:,1]+=shift;out.append(old+[0,shift,0]);ws.append(w)
  rows.append(dict(t=float(t),floor_mm=float(P0[:,1].min()*1000),foot_mm=float(P0[groups['bare_feet'],1].min()*1000),tabard_mm=float(P0[ids,1].min()*1000),claw_mm=float(P0[groups['source_claws'],1].min()*1000)))
 report[name]={'max_forearm_world_pitch_deg':{n:max(x)for n,x in angles.items()},'max_tabard_morph_mm':max(float(np.linalg.norm(x,axis=1).max()*1000)for x in deltas),'samples':rows,'max_lowest_foot_mm':max(x['foot_mm']for x in rows)}
 return export(name,curves,ts,out,np.asarray(ws),offset_index)
def death():
 name='death';a=next(x for x in j['animations']if x['name']==name);orig=tracks(a);tr=dict(orig);duration=max(x[0][-1]for x in tr.values());ts=np.unique(np.r_[np.linspace(0,duration,231),*[x[0]for x in tr.values()]]).astype(np.float32);ts=np.unique(ts)
 cloth=np.unique(np.r_[groups['cowl'],groups['rag_layers'],groups['teal_tabard'],groups['hair']]);solid=np.setdiff1d(allverts,cloth)
 # Settle actual heel and head contour toward the back torso. Fit at final source
 # frame, only late additive local motion and preserve all other joint tracks.
 G=poses(orig,duration);P0=deform(G);target=float(P0[groups['torso'],1].min());angles={};curves={}
 for name0,ids,limit in [('thigh_l',groups['bare_feet'][v[groups['bare_feet'],0]>0],13),('thigh_r',groups['bare_feet'][v[groups['bare_feet'],0]<0],13),('neck_01',groups['face'],16)]:
  pivot=G[ji[name0],:3,3];pts=P0[ids]-pivot;grid=np.linspace(-limit,limit,401);best=min((abs(float((Rotation.from_euler('x',a0,degrees=True).apply(pts)+pivot)[:,1].min())-target)+abs(a0)*.00008,a0)for a0 in grid)
  angles[name0]=float(best[1]);qq=[]
  for t in ts:
   u=np.clip((float(t)/duration-.60)/.25,0,1);ease=u*u*(3-2*u);qq.append(rotate(orig,name0,float(t),Rotation.from_euler('x',best[1]*ease,degrees=True).as_matrix()))
  curves[name0]=(ts,np.asarray(qq,np.float32))
 apply_tracks(tr,curves)
 # Actual underbody fabric/hair compresses at impact, no permanent rest change.
 fractions=[.48,.57,.65,.75,.85,1.0];deltas=[]
 for frac in fractions:
  G=poses(tr,duration*frac);P0=deform(G);f=float(P0[solid,1].min());dy=np.maximum(0,f-.001-P0[cloth,1]);dy=np.minimum(dy,.15);deltas.append(shape_delta(G,cloth,dy))
 K=duration*np.array([0,.37]+fractions);T=np.zeros((len(K),len(deltas)));T[2:]=np.eye(len(deltas));offset_index=len(morphs);morphs.extend(deltas);target_names.extend(['death_underbody_'+str(i)for i in range(len(deltas))])
 out=[];ws=[];rows=[]
 for t in ts:
  G=poses(tr,float(t));w=weights(float(t),K,T);P0=shaped(G,deltas,w);old=val(orig,root,'translation',float(t),[0,0,0]);shift=.004-float(P0[:,1].min());P0[:,1]+=shift;out.append(old+[0,shift,0]);ws.append(w)
  rows.append(dict(t=float(t),floor_mm=float(P0[:,1].min()*1000),torso_mm=float(P0[groups['torso'],1].min()*1000),feet_mm=float(P0[groups['bare_feet'],1].min()*1000),hair_mm=float(P0[groups['hair'],1].min()*1000),cowl_mm=float(P0[groups['cowl'],1].min()*1000),face_mm=float(P0[groups['face'],1].min()*1000)))
 report[name]={'late_world_pitch_deg':angles,'max_underbody_morph_mm':max(float(np.linalg.norm(x,axis=1).max()*1000)for x in deltas),'final':rows[-1],'samples':rows}
 return export(name,curves,ts,out,np.asarray(ws),offset_index)
exports=[attack(),death()]
mp=wr.j['meshes'][0];mp['weights']=[0.]*len(morphs);mp['extras']={**mp.get('extras',{}),'targetNames':target_names};mp['primitives'][0]['targets']=[{'POSITION':wr.arr(dd,'VEC3',target=34962,limits=True)}for dd in morphs]
for z,ts,ww,off in exports:
 full=np.zeros((len(ts),len(morphs)),np.float32);full[:,off:off+ww.shape[1]]=ww;z['channels'].append({'sampler':len(z['samplers']),'target':{'node':meshnode,'path':'weights'}});z['samplers'].append({'input':wr.arr(ts,'SCALAR',limits=True),'output':wr.arr(full.ravel(),'SCALAR'),'interpolation':'LINEAR'})
out=P/'ghoul_v3.glb';wr.save(out);J,BB=read_glb(out.read_bytes());assert all(x==next(y for y in J['animations']if y['name']==x['name'])for x in j['animations']if x['name']not in ['death','attack'])
for k,i in att.items():assert access(j,b,i).tobytes()==access(J,BB,J['meshes'][0]['primitives'][0]['attributes'][k]).tobytes()
report['identity']={'v2_sha':expected,'v3_sha':hashlib.sha256(out.read_bytes()).hexdigest(),'git':sha_git(out.read_bytes()),'original_base_vertex_buffers_exact':True,'four_unaffected_animations_exact':True,'morph_count':len(morphs)}
(P/'ghoul_v3_contact.json').write_text(json.dumps(report,indent=2));print({k:{a:b for a,b in r.items()if a!='samples'}for k,r in report.items()})
