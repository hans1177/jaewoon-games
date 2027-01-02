"""Independent emitted GLB actual half-key evaluation; no authoring changes."""
exec(open('bones_actions.py').read().split('clash_candidates=[]')[0])
candidate=R/'bones_actions_candidate.glb';J,BB=read(candidate);assert BB[:len(b)]==b;assert J['animations'][:len(j['animations'])]==j['animations'];assert all(J[k]==j[k]for k in ['nodes','skins','meshes','materials','textures','images'])
res={}
for a in J['animations'][len(j['animations']):]:
 name=a['name'];tr={}
 for c in a['channels']:
  sm=a['samplers'][c['sampler']];tt=ac(J,BB,sm['input']).ravel();yy=ac(J,BB,sm['output']);tr[nodes[c['target']['node']]['name'],c['target']['path']]=(tt,yy,Slerp(tt,Rotation.from_quat(yy))if c['target']['path']=='rotation'else None)
 duration=max(float(x[0][-1])for x in tr.values());rot={k:v for k,v in tr.items()if k[1]=='rotation'};delta={k[0]:float(np.max((Rotation.from_quat(y[1:])*Rotation.from_quat(y[:-1]).inv()).magnitude()*180/np.pi))for k,(tt,y,ss)in rot.items()};rows=[]
 for t in np.linspace(0,duration,int(round(duration*120))+1):
  q={k[0]:ss([np.clip(t,tt[0],tt[-1])]).as_quat()[0]for k,(tt,y,ss)in rot.items()};tt,yy,_=tr[('pelvis','translation')];p=np.array([np.interp(t,tt,yy[:,k])for k in range(3)]);G=fk(q,p);P=deform(G);hand=G[hand_i,:3,3];tip=(G@ib)[hand_i]@np.r_[v[tip_id],1.];axis=tip[:3]-hand;head=G[names.index('head'),:3,3];torso=G[names.index('spine_03'),:3,3];feet=G[[names.index('foot_l'),names.index('foot_r')],:3,3]
  rows.append({'t':float(t),'min_mesh_mm':float(P[:,1].min()*1000),'min_body_mm':float(P[body_ids,1].min()*1000),'min_sword_mm':float(P[weapon_ids,1].min()*1000),'lowest_foot_mm':float(P[foot_ids,1].min()*1000),'hand_above_head_mm':float((hand[1]-head[1])*1000),'sword_vertical_ratio':float(abs(axis[1])/np.linalg.norm(axis)),'head_y_mm':float(head[1]*1000),'torso_y_mm':float(torso[1]*1000),'feet_joint_y_mm':feet[:,1].tolist()})
 out={'duration':duration,'sample_count':len(rows),'max_joint_delta_deg_30fps':max(delta.values()),'minimum_mesh_mm':min(r['min_mesh_mm']for r in rows),'minimum_body_mm':min(r['min_body_mm']for r in rows),'minimum_sword_mm':min(r['min_sword_mm']for r in rows),'max_lowest_foot_mm':max(r['lowest_foot_mm']for r in rows),'max_hand_above_head_mm':max(r['hand_above_head_mm']for r in rows),'max_sword_vertical_ratio':max(r['sword_vertical_ratio']for r in rows),'rows':rows}
 if name=='death2':
  out['last_hold_exact']=all(np.all(y[tt>=1.3-1e-5]==y[-1])for tt,y,ss in tr.values())
 if name=='clash':
  out['loop_all_input_values_exact']=all(np.array_equal(y[0],y[-1])for tt,y,ss in tr.values())
 res[name]=out
summary={'candidate_sha256':hashlib.sha256(candidate.read_bytes()).hexdigest(),'old_all_referenced_data_exact':True,'all_clips':res};(R/'bones_actions_independent_audit.json').write_text(json.dumps(summary,indent=2));print({k:{a:b for a,b in v.items()if a!='rows'}for k,v in res.items()})
