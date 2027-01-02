"""Preserve V3b motion/ground tracks; adapt ONLY death garment morph offsets to thicker skirt."""
from ghoul_maker import *
P=ROOT/'output';src=P/'ghoul_v4.glb';ns={};exec(open(ROOT/'ghoul_ground.py').read().split('wr=Writer(j,b)')[0].replace("path=P/'ghoul.glb'","path=P/'ghoul_v4.glb'"),ns)
j,b,poses,deform,tracks,ib,Q,W=map(ns.get,['j','b','poses','deform','tracks','ib','Q','W']);pr=j['meshes'][0]['primitives'][0];D=np.array([access(j,b,a['POSITION'])for a in pr['targets']]);before=D.copy();groups=np.load(P/'ghoul_v4_groups.npz');ids=np.unique(np.r_[groups['rag_layers'],groups['teal_tabard'],groups['hair']]);a=next(a for a in j['animations']if a['name']=='death');tr=tracks(a);c=next(c for c in a['channels']if c['target']['path']=='weights');sm=a['samplers'][c['sampler']];tt=access(j,b,sm['input']).ravel();ww=access(j,b,sm['output']).reshape(len(tt),len(D))
# Use a limited 97-sample garment-only fit to old motion's real floor contact.
# No ground-parent, joint or any clip/weight channel is changed. Only active existing
# death corrective shape positions learn a small inverse-skinned upward offset.
ts=np.linspace(tt[-1]*.37,tt[-1],97);data=[]
for t in ts:
 G=poses(tr,float(t));p=deform(G)[ids];w=np.array([np.interp(t,tt,ww[:,i])for i in range(len(D))]);L=np.einsum('nv,nvij->nij',W[ids],(G@ib)[Q[ids],:3,:3]);data.append((t,p,w,L))
for step in range(4):
 for t,p,w,L in data:
  if max(w)<.17:continue
  dd=np.einsum('m,mni->ni',w,D[:,ids]);py=p[:,1]+np.einsum('ni,ni->n',L[:,1,:],dd);dy=np.maximum(0,.004-py);i=np.flatnonzero(dy>.0003)
  if not len(i):continue
  delta=np.c_[np.zeros(len(i)),dy[i],np.zeros(len(i))];local=np.linalg.solve(L[i],delta[...,None])[...,0];weights=w/(w@w)
  for k in np.flatnonzero(weights):
   assert k>=5
   D[k,ids[i]]+=weights[k]*local
   dif=D[k,ids[i]]-before[k,ids[i]];lens=np.linalg.norm(dif,axis=1);D[k,ids[i]]=before[k,ids[i]]+dif*np.minimum(1,.125/np.maximum(lens,1e-8))[:,None]
mins=[]
for t,p,w,L in data:
 dd=np.einsum('m,mni->ni',w,D[:,ids]);py=p[:,1]+np.einsum('ni,ni->n',L[:,1,:],dd);mins.append(float(py.min()*1000))
w=Writer(j,b);targets=w.j['meshes'][0]['primitives'][0]['targets']
for k in range(5,len(D)):
 targets[k]={'POSITION':w.arr(D[k],'VEC3',target=34962,limits=True)}
out=P/'ghoul_v4b.glb';w.save(out);J,BB=read_glb(out.read_bytes());assert J['animations']==j['animations'] and J['nodes']==j['nodes'] and J['skins']==j['skins'];assert BB[:len(b)]==b
non=np.setdiff1d(np.arange(D.shape[1]),ids);assert np.array_equal(D[:,non],before[:,non]) and np.array_equal(D[:5],before[:5])
r={'v4_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'v4b_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'git_blob':sha_git(out.read_bytes()),'only_new_soft_garment_hair_death_morph_offsets_changed':True,'all_original_animation_and_rig_objects_exact':True,'garment_floor_min_mm':min(mins),'fit_sample_count':len(mins),'max_morph_local_adjustment_mm':float(np.linalg.norm(D-before,axis=2).max()*1000)};(P/'ghoul_v4b_clearance.json').write_text(json.dumps(r,indent=2));print(r)
