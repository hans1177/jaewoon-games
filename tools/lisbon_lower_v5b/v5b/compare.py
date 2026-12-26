import pathlib,json,numpy as np,hashlib
D=pathlib.Path(__file__).resolve().parent.parent
a=D/'v4c/actual_movement.ndjson';b=D/'v5b/actual_movement.ndjson'
m0=m1=None;delta0=[];delta1=[];e=0;ids0=ids1=None;fore0=[];fore1=[]
for l0,l1 in zip(a.open(),b.open()):
 r,q=json.loads(l0),json.loads(l1)
 assert r['frame']==q['frame']
 for u,v in zip(r['meshes'][:4],q['meshes'][:4]):e=max(e,float(np.max(np.abs(np.array(u['verts'])-np.array(v['verts'])))))
 x=[np.array(p['verts']) for p in r['meshes'][4:]];y=[np.array(p['verts']) for p in q['meshes'][4:]]
 fore0.append(float(np.ptp(np.concatenate(x)[:,1])));fore1.append(float(np.ptp(np.concatenate(y)[:,1])))
 if ids0 is None:ids0=[np.where(z[:,2]<.25)[0] for z in x];ids1=[np.where(z[:,2]<.25)[0] for z in y]
 h0=np.concatenate([z[i] for z,i in zip(x,ids0)]);h1=np.concatenate([z[i] for z,i in zip(y,ids1)])
 if m0 is not None:delta0.append(float(np.linalg.norm(h0-m0,axis=1).max()*1000));delta1.append(float(np.linalg.norm(h1-m1,axis=1).max()*1000))
 m0,m1=h0,h1
assert len(delta0)==204 and e==0
sha=lambda p:hashlib.sha256(p.read_bytes()).hexdigest()
r={'same_205_frames':205,'original_body_modules_max_coordinate_difference_m':e,'hem_delta_v4c_max_mm':max(delta0),'hem_delta_v5b_max_mm':max(delta1),'hem_delta_v4c_p95_mm':float(np.percentile(delta0,95)),'hem_delta_v5b_p95_mm':float(np.percentile(delta1,95)),'foreaft_v4c_max_m':max(fore0),'foreaft_v5b_max_m':max(fore1),'foreaft_v4c_205_end_m':fore0[-1],'foreaft_v5b_205_end_m':fore1[-1],'source_manifest_sha256':sha(D/'source_manifest.json'),'candidate_sha256':sha(D/'v5/candidate/lisbon_earth_wool_skirt.glb'),'status':'HOLD_NO_ACTUAL_GAME_WEAR'}
(D/'v5b/same205_comparison.json').write_text(json.dumps(r,indent=2));print(r)
