"""V3b: zero only corrective morph weights on other clips; original source tracks retained."""
from ghoul_maker import *
P=ROOT/'output';src=P/'ghoul_v3.glb';j,b=read_glb(src.read_bytes());expected='bd501e166363089c2c5ce4868457342229926c83782ccba5e2b36c4d299c89fc';assert hashlib.sha256(src.read_bytes()).hexdigest()==expected
w=Writer(j,b);mc=len(j['meshes'][0]['weights']);meshnode=next(i for i,n in enumerate(j['nodes'])if n.get('mesh')==0)
for a in w.j['animations']:
 if a['name']in ['attack','death']:continue
 duration=max(float(access(j,b,s['input']).max())for s in a['samplers']);a['channels'].append({'sampler':len(a['samplers']),'target':{'node':meshnode,'path':'weights'}});a['samplers'].append({'input':w.arr(np.array([0,duration],np.float32),'SCALAR',limits=True),'output':w.arr(np.zeros(mc*2,np.float32),'SCALAR'),'interpolation':'LINEAR'})
out=P/'ghoul_v3b.glb';w.save(out);J,B=read_glb(out.read_bytes())
for a,z in zip(j['animations'],J['animations']):
 assert a['channels']==z['channels'][:len(a['channels'])]
 assert a['samplers']==z['samplers'][:len(a['samplers'])]
 for s in a['samplers']:
  for k in ['input','output']:assert access(j,b,s[k]).tobytes()==access(J,B,s[k]).tobytes()
assert j['meshes']==J['meshes'] and j['skins']==J['skins'];assert B[:len(b)]==b
r={'v3_sha':expected,'v3b_sha':hashlib.sha256(out.read_bytes()).hexdigest(),'git_blob':sha_git(out.read_bytes()),'all_original_v3_tracks_and_buffers_exact':True,'added_only_zero_morph_reset_clips':['idle','walk','run','hit']};(P/'ghoul_v3b_reset.json').write_text(json.dumps(r,indent=2));print(r)
