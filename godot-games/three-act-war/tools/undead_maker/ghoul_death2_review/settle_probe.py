"""Bounded late new death2 pose contact search; original mesh immutable."""
exec(open('ghoul_death2.py').read().split('D=2.30;')[0])
from scipy.optimize import minimize
cj,cb=read(R/'ghoul_death2_initial.glb');A=next(x for x in cj['animations']if x['name']=='death2');Q0={}
for c in A['channels']:
 s=A['samplers'][c['sampler']];n=cj['nodes'][c['target']['node']]['name'];q=ac(cj,cb,s['output'])[-1]
 if c['target']['path']=='rotation':Q0[n]=q
 elif n=='pelvis' and c['target']['path']=='translation':p=q
P0=deform(Q0,p);low=np.unique(np.r_[np.argsort(P0[:,1])[:1200],*[ix[np.argsort(P0[ix,1])[:120]]for ix in groups.values()]])
V0=V[low];q0=Q[low];w0=W[low];ixgrp={k:np.where(np.isin(low,ix))[0]for k,ix in groups.items()};nodejoint={i:k for k,i in enumerate(sk['joints'])}
spec=[('pelvis','z',24),('pelvis','x',13),('spine_01','x',18),('spine_03','x',18),('neck_01','x',24),('head','x',24),('upperarm_l','z',22),('upperarm_r','z',22),('lowerarm_l','x',26),('lowerarm_r','x',26),('thigh_l','x',24),('thigh_r','x',24),('calf_l','x',28),('calf_r','x',28),('foot_l','x',22),('foot_r','x',22)]
G=fk(Q0,p);axes={}
for n,axis,lim in spec:
 parid=par[B[n]];mat=G[nodejoint[parid],:3,:3] if parid in nodejoint else np.eye(3);axes[n,axis]=mat.T@np.eye(3)['xyz'.index(axis)]
def fast(q,a):
 q=dict(q)
 for (n,axis,_),d in zip(spec,a):q[n]=(Rotation.from_rotvec(axes[n,axis]*np.deg2rad(d))*Rotation.from_quat(q.get(n,rest_rot(n)))).as_quat()
 return q
def score(x,full=False):
 q=fast(Q0,x);G=fk(q,p)
 P=np.einsum('nv,nvi->ni',w0,np.einsum('nvij,nj->nvi',(G@ib)[q0],V0))[:,:3];P[:,1]-=P[:,1].min()
 g={k:float(P[ix,1].min()*1000)for k,ix in ixgrp.items() if len(ix)}
 val=(max(0,g['torso']-13)**2*2+max(0,g['head']-22)**2+max(0,g['feet']-15)**2*.8+max(0,g['hands']-20)**2*.45+max(0,g['knees']-20)**2*.4)+np.sum(x*x)*.45
 return (val,g,q)if full else val
print('initial',score(np.zeros(len(spec)),True)[:2],flush=True)
res=minimize(score,np.zeros(len(spec)),method='Powell',bounds=[(-m,m)for _,_,m in spec],options={'maxiter':7,'maxfev':750,'xtol':.8,'ftol':.015})
val,g,q=score(res.x,True);P=deform(q,p);P[:,1]-=P[used,1].min();after={k:float(P[ix,1].min()*1000)for k,ix in groups.items()}
edits=[{'joint':n,'world_axis':axis,'degrees':float(d),'parent_local_axis':axes[n,axis].tolist()}for (n,axis,lim),d in zip(spec,res.x) if abs(d)>.05]
rec={'initial':score(np.zeros(len(spec)),True)[1],'candidate_full_mesh_mm':after,'edits':edits,'objective':float(val),'evals':int(res.nfev)}
(R/'settle_probe.json').write_text(json.dumps(rec,indent=2));print(rec,flush=True)
