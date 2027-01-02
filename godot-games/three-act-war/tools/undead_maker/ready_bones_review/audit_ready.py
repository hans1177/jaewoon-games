"""Independent serialized ready verification (both actual approved models)."""
from ready_maker import *
for name in GIT:
 m=Model(name);p=R/(name+'_ready.glb');j,b=read(p);assert b[:len(m.b)]==m.b;assert j['animations'][:-1]==m.j['animations'];assert j['accessors'][:len(m.j['accessors'])]==m.j['accessors'];assert j['bufferViews'][:len(m.j['bufferViews'])]==m.j['bufferViews'];assert all(j[k]==m.j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers'])
 A=j['animations'][-1];assert A['name']=='ready';r=json.loads((R/(name+'_ready_receipt.json')).read_text());tr={};rates={};end=[]
 for c in A['channels']:
  s=A['samplers'][c['sampler']];x=ac(j,b,s['input']).ravel();v=ac(j,b,s['output']);k=(j['nodes'][c['target']['node']]['name'],c['target']['path']);assert v[0].tobytes()==v[-1].tobytes();tr[k]=(x,v,Slerp(x,Rotation.from_quat(v))if k[1]=='rotation'else None)
  if k[1]=='rotation':rates[str(k)]=float(np.max((Rotation.from_quat(v[:-1]).inv()*Rotation.from_quat(v[1:])).magnitude()*180/np.pi/np.diff(x)))
 assert max(rates.values())<=200.;du=float(x[-1]);T=np.linspace(0,du,301);rows=[];P0=None
 sr,sd=m.tracks(r['source_clip'])
 for t in T:
  q=m.base(tr,t);P,G=m.skin(q)
  if P0 is None:P0=P
  row={'t':float(t),'floor_mm':float(P[m.used,1].min()*1000),'sole_max_drift_mm':float(np.max(np.linalg.norm(P[m.soles]-P0[m.soles],axis=1))*1000)}
  if m.props:
   ts=r['source_center_s']+r['source_phase_amp_s']*np.sin(2*np.pi*t/du);src=m.base(sr,ts);SG=m.fk(src);i=m.jidx['hand_l'];M=G[i]@np.linalg.inv(SG[i]);err=[]
   for n in m.props:
    exp=(M@np.r_[src[n,'translation'],1])[:3];err.append(np.linalg.norm(q[n,'translation']-exp)*1000)
   row['source_hand_relative_translation_error_mm']=float(max(err))
  rows.append(row)
 rr={'candidate_git':git(p),'existing_json_binary_prefix_exact':True,'original_clips':len(m.j['animations']),'ready_s':du,'max_serialized_deg_per_s':max(rates.values()),'all_ends_byte_exact':True,'min_floor_mm':min(x['floor_mm']for x in rows),'max_sole_drift_mm':max(x['sole_max_drift_mm']for x in rows),'max_shield_relative_translation_error_mm':max(x.get('source_hand_relative_translation_error_mm',0)for x in rows),'samples':len(rows),'rows':rows}
 (R/(name+'_independent_audit.json')).write_text(json.dumps(rr,indent=2));print(name,{k:v for k,v in rr.items()if k!='rows'},flush=True)
