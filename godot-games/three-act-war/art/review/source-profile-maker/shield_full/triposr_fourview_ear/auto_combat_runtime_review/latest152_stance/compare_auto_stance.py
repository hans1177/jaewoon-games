import sys;sys.path.insert(0,'.')
from final152_geometry import *
old=json.loads(pathlib.Path('native-final151-poses.json').read_text());new=json.loads(pathlib.Path('native-final152-poses.json').read_text());assert old['names']==new['names'];name_map={x:i for i,x in enumerate(new['names'])};a=look['mare_walk_run_shield2_phase_guard_thumb_boot_grounded_stance_review'];tracks=[(c['target']['node'],c['target']['path']) for c in a['channels']];boot=[x for x in prims if x[0] in ['Boot L','Boot R']]
def pose(x):return {k:np.array(x[name_map[nodes[k[0]]['name']]][1 if k[1]=='rotation' else 0]) for k in tracks}
def metrics(p):
 m=pose_mats(p);d={name:deform(m[s],V,G,W) for name,s,V,G,W,F in boot};return float(d['Boot L'][:,0].min()-d['Boot R'][:,0].max()),float(min(v[:,1].min() for v in d.values()))
rows=[];changes=set();upper=[]
for r0,r1 in zip(old['samples'],new['samples']):
 assert r0['t']==r1['t'] and r0['state']==r1['state'] and r0['repeat']==r1['repeat'];p0=pose(r0['pose']);p1=pose(r1['pose']);gap0,f0=metrics(p0);gap1,f1=metrics(p1);d={nodes[k[0]]['name']+' '+k[1]:float(min(np.linalg.norm(p0[k]-p1[k]),np.linalg.norm(p0[k]+p1[k])) if k[1]=='rotation' else np.linalg.norm(p0[k]-p1[k])) for k in tracks};changes.update(k for k,v in d.items() if v>1e-6);rows.append({'state':r0['state'],'repeat':r0['repeat'],'t':r0['t'],'gap_prev_m':gap0,'gap_new_m':gap1,'floor_prev_m':f0,'floor_new_m':f1,'max_pose_delta':max(d.values())})
summary={}
for state in sorted({x['state'] for x in rows}):
 a=[x for x in rows if x['state']==state];summary[state]={'samples':len(a),'min_gap_mm':[min(x[k] for x in a)*1000 for k in ['gap_prev_m','gap_new_m']],'negative_gap_samples':[sum(x[k]<0 for x in a) for k in ['gap_prev_m','gap_new_m']],'min_floor_mm':[min(x[k] for x in a)*1000 for k in ['floor_prev_m','floor_new_m']],'max_pose_delta':max(x['max_pose_delta'] for x in a)}
print('CHANGED',sorted(changes),'STATE',summary,flush=True);pathlib.Path('auto-stance-comparison.json').write_text(json.dumps({'changed_runtime_tracks':sorted(changes),'states':summary,'rows':rows},indent=2))
