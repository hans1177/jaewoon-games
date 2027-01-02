"""Read actual V3 GLB animation samples including morphs; independent key+half-key audit."""
from ghoul_maker import *
exec(open(ROOT/'audit_ghoul.py').read().split('# Actual emitted skin sampling')[0])
variant=sys.argv[1] if len(sys.argv)>1 else 'v3';assert variant in ['v3','v3b'];ns={};src=open(ROOT/'ghoul_ground.py').read().split('wr=Writer(j,b)')[0].replace("path=P/'ghoul.glb'",f"path=P/'ghoul_{variant}.glb'");exec(src,ns)
J,BB,poses,deform,tracks,ib,Q,W=map(ns.get,['j','b','poses','deform','tracks','ib','Q','W'])
v3=P/f'ghoul_{variant}.glb';p3=J['meshes'][0]['primitives'][0];ds=np.array([access(J,BB,t['POSITION']) for t in p3['targets']]);records={}
for clip in J['animations']:
 name=clip['name']
 if name not in ['attack','death']:continue
 tr=tracks(clip);ci=next(c for c in clip['channels']if c['target']['path']=='weights');sm=clip['samplers'][ci['sampler']];tt=access(J,BB,sm['input']).ravel();ww=access(J,BB,sm['output']).reshape(len(tt),len(ds));root=next(c for c in clip['channels']if c['target']['node']==72 and c['target']['path']=='translation') if False else None
 ts=np.sort(np.unique(np.r_[tt,(tt[1:]+tt[:-1])/2]));rows=[]
 for t in ts:
  G=poses(tr,float(t));x=deform(G);weight=np.array([np.interp(t,tt,ww[:,i])for i in range(len(ds))]);dd=np.einsum('i,ijk->jk',weight,ds);ids=np.flatnonzero(np.linalg.norm(dd,axis=1)>1e-8);L=np.einsum('nv,nvij->nij',W[ids],(G@ib)[Q[ids],:3,:3]);x[ids]+=np.einsum('nij,nj->ni',L,dd[ids]);mins={name:float(x[ix,1].min()*1000)for name,ix in groups.items()};rows.append({'time':float(t),'min_all_mm':float(x[:,1].min()*1000),'groups_mm':mins})
 records[name]={'sample_count':len(rows),'minimum_all_mm':min(x['min_all_mm']for x in rows),'maximum_lowest_foot_mm':max(x['groups_mm']['bare_feet']for x in rows),'final_group_mm':rows[-1]['groups_mm'],'samples':rows}
r={'sha256':hashlib.sha256(v3.read_bytes()).hexdigest(),'weight_targets':len(ds),'records':records};(P/f'ghoul_{variant}_independent_audit.json').write_text(json.dumps(r,indent=2));print({k:{a:b for a,b in v.items()if a!='samples'}for k,v in records.items()})
