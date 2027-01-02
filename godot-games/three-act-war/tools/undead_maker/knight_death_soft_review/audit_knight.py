"""Independent serialized 120Hz source/candidate actual dual-rig audit."""
from knight_death_soft import *
p=R/'knight_death_soft_review.glb';jj,bb=read(p);assert bb[:len(b)]==b;assert jj['animations'][:-1]==j['animations'];assert all(jj[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);assert jj['accessors'][:len(j['accessors'])]==j['accessors'] and jj['bufferViews'][:len(j['bufferViews'])]==j['bufferViews'];A=jj['animations'][-1];assert A['name']=='death_soft_review';tracks={};rates={};tail=[]
for c in A['channels']:
 s=A['samplers'][c['sampler']];key=c['target']['node'],c['target']['path'];t=ac(jj,bb,s['input']).ravel();v=ac(jj,bb,s['output']);tracks[key]=(t,v,Slerp(t,Rotation.from_quat(v))if key[1]=='rotation'else None)
 if key[1]=='rotation':
  a=(Rotation.from_quat(v[:-1]).inv()*Rotation.from_quat(v[1:])).magnitude()*180/np.pi/np.diff(t);rates[nd[key[0]]['name']]=float(max(a));tail.extend(a[t[1:]>=2.25].tolist())
assert max(rates.values())<400
receipt=json.loads((R/'knight_soft_receipt.json').read_text());rows=[]
for row in receipt['rows_120hz']:
 t=row['t'];u=row['source_t'];P,G=geometry(sample(tracks,t));now=metrics(P,G);S,SG=geometry(sample(tr,u));old=metrics(S,SG);rows.append({'t':t,'source_t':u,'source':old,'candidate':now})
ranges={k:[min(r['candidate'][k]for r in rows),max(r['candidate'][k]for r in rows)]for k in rows[0]['candidate']};source_ranges={k:[min(r['source'][k]for r in rows),max(r['source'][k]for r in rows)]for k in rows[0]['source']};maxfix=max(receipt['rows_120hz'],key=lambda r:abs(r['root_adjust_mm']));worst=min(rows,key=lambda r:abs(r['t']-maxfix['t']))
rec={'candidate_git':git(p),'original_binary_mesh_skin_other_clips_exact':True,'skin_counts':[len(x['joints'])for x in j['skins']],'max_serialized_deg_s':max(rates.values()),'tail_015_deg_s':max(tail),'samples':len(rows),'candidate_ranges':ranges,'source_ranges':source_ranges,'max_source_floor_correction_phase':worst,'final':rows[-1],'rows':rows}
(R/'knight_independent_audit.json').write_text(json.dumps(rec,indent=2));print({k:v for k,v in rec.items()if k!='rows'},flush=True)
