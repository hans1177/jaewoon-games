exec(open('bones_actions.py').read().split('clash_candidates=[]')[0])
A,AB=read(R/'bones_actions_initial.glb');Z,ZB=read(R/'bones_actions_candidate.glb')
results={}
for a,z in zip(A['animations'],Z['animations']):
 assert a['name']==z['name'] and a['channels']==z['channels']
 exact=all(ac(A,AB,s[k]).tobytes()==ac(Z,ZB,t[k]).tobytes()for s,t in zip(a['samplers'],z['samplers'])for k in ['input','output'])
 results[a['name']]=exact
assert all(x for k,x in results.items()if k!='death2') and not results['death2']
(R/'unchanged_motion_identity.json').write_text(json.dumps({'initial_sha256':hashlib.sha256((R/'bones_actions_initial.glb').read_bytes()).hexdigest(),'final_sha256':hashlib.sha256((R/'bones_actions_candidate.glb').read_bytes()).hexdigest(),'all_animations_except_new_death2_exact':results,'final_existing_base_6_animations_exact':Z['animations'][:6]==j['animations']},indent=2))
