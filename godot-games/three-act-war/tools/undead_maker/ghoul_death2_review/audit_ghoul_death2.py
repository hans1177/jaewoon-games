"""Independent serialized candidate audit: actual quaternion velocities, floor and old arrays."""
exec(open('ghoul_death2.py').read().split('D=2.30;')[0])
cj,cb=read(R/'ghoul_death2_candidate.glb');assert cb[:len(b)]==b;assert cj['animations'][:-1]==j['animations'];assert cj['accessors'][:len(j['accessors'])]==j['accessors'];assert cj['bufferViews'][:len(j['bufferViews'])]==j['bufferViews'];assert all(cj[k]==j[k]for k in ['nodes','meshes','skins','materials','images','textures','samplers']);A=cj['animations'][-1];assert A['name']=='death2';tr0,du=tr(cj,cb,A);vel={};last=[]
for c in A['channels']:
 if c['target']['path']!='rotation':continue
 s=A['samplers'][c['sampler']];t=ac(cj,cb,s['input']).ravel();q=ac(cj,cb,s['output']);ang=(Rotation.from_quat(q[:-1]).inv()*Rotation.from_quat(q[1:])).magnitude()*180/np.pi;rate=ang/np.diff(t);vel[cj['nodes'][c['target']['node']]['name']]=float(max(rate));last.extend(rate[t[1:]>=du-.15].tolist())
assert max(vel.values())<400.1
N=[n for n in names if(n,'rotation')in tr0];rows=[]
for t in np.linspace(0,du,int(round(du*120))+1):
 q={n:at(tr0,(n,'rotation'),t,rest_rot(n))for n in N};p=at(tr0,('pelvis','translation'),t,p0);P=deform(q,p);r=at(tr0,('ghoul_ground_correction','translation'),t,[0,0,0]);P+=r;row={'t':float(t),'floor_mm':float(P[used,1].min()*1000)};row.update({k+'_floor_mm':float(P[x,1].min()*1000)for k,x in groups.items()});rows.append(row)
rr={'candidate_git':git(R/'ghoul_death2_candidate.glb'),'byte_exact_original_binary_prefix_and_old_json':True,'original_animations':len(j['animations']),'max_serialized_deg_per_s':max(vel.values()),'last_0_15s_max_deg_per_s':max(last),'sample_rate_hz':120,'min_mesh_floor_mm':min(x['floor_mm']for x in rows),'final_pose':rows[-1],'rows':rows}
(R/'ghoul_independent_audit.json').write_text(json.dumps(rr,indent=2));print({k:v for k,v in rr.items() if k!='rows'})
