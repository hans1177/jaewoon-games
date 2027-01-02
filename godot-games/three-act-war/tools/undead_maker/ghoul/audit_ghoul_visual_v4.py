from ghoul_maker import *
from scipy.spatial import cKDTree
P=ROOT/'output';groups=dict(np.load(P/'ghoul_v4_groups.npz'));results={}
def actual(file):
 ns={};src=open(ROOT/'ghoul_ground.py').read().split('wr=Writer(j,b)')[0].replace("path=P/'ghoul.glb'",f"path=P/'{file}'");exec(src,ns)
 j,b,poses,deform,tracks,ib,Q,W=map(ns.get,['j','b','poses','deform','tracks','ib','Q','W']);pr=j['meshes'][0]['primitives'][0];ds=np.array([access(j,b,t['POSITION'])for t in pr['targets']]);r={}
 for clip in j['animations']:
  name=clip['name'];tr=tracks(clip);c=next(c for c in clip['channels']if c['target']['path']=='weights');sm=clip['samplers'][c['sampler']];tt=access(j,b,sm['input']).ravel();ww=access(j,b,sm['output']).reshape(len(tt),len(ds));ts=np.unique(np.r_[np.linspace(0,tt[-1],61),.270833 if name=='attack'else tt[-1]]);rows=[]
  for t in ts:
   G=poses(tr,float(t));p=deform(G);w=np.array([np.interp(t,tt,ww[:,i])for i in range(len(ds))]);dd=np.einsum('i,ijk->jk',w,ds);ids=np.flatnonzero(np.linalg.norm(dd,axis=1)>1e-8);ML=np.einsum('nv,nvij->nij',W[ids],(G@ib)[Q[ids],:3,:3]);p[ids]+=np.einsum('nij,nj->ni',ML,dd[ids]);row={'t':float(t),'minimum_world_y_mm':float(p[:,1].min()*1000)}
   if file=='ghoul_v4_final.glb':row['lowest_group']=min(groups,key=lambda k:float(p[groups[k],1].min()));row['lowest_foot_mm']=float(p[groups['bare_feet'],1].min()*1000);row['torso_mm']=float(p[groups['torso'],1].min()*1000)
   rows.append(row)
  r[name]={'min_mm':min(x['minimum_world_y_mm']for x in rows),'rows':rows}
 return r
old=actual('ghoul_v3b.glb');new=actual('ghoul_v4_final.glb')
summary={k:{'old_min_mm':old[k]['min_mm'],'new_min_mm':new[k]['min_mm'],'worst_delta_mm':min(a['minimum_world_y_mm']-b['minimum_world_y_mm']for a,b in zip(new[k]['rows'],old[k]['rows'])),'max_lowest_foot_mm':max(a['lowest_foot_mm']for a in new[k]['rows']),'final_torso_mm':new[k]['rows'][-1]['torso_mm'],'worst_group':min(new[k]['rows'],key=lambda x:x['minimum_world_y_mm'])['lowest_group']}for k in new}
r={'previous_sha256':hashlib.sha256((P/'ghoul_v3b.glb').read_bytes()).hexdigest(),'candidate_sha256':hashlib.sha256((P/'ghoul_v4_final.glb').read_bytes()).hexdigest(),'samples':sum(len(x['rows'])for x in new.values()),'summary':summary,'old':old,'new':new};(P/'ghoul_v4_contact_regression.json').write_text(json.dumps(r,indent=2));print(summary)
