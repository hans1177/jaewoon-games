"""Lossless compact: discard only unreferenced buffers accumulated by visual revisions."""
from ghoul_maker import *
import copy
P=ROOT/'output';src=P/'ghoul_v4b.glb';j,b=read_glb(src.read_bytes());J=copy.deepcopy(j);refs=[]
for s in J['skins']:refs.append((s,'inverseBindMatrices'))
for m in J['meshes']:
 for p in m['primitives']:
  refs.append((p,'indices'));refs.extend((p['attributes'],k)for k in p['attributes'])
  for t in p.get('targets',[]):refs.extend((t,k)for k in t)
for a in J['animations']:
 for s in a['samplers']:refs.extend([(s,'input'),(s,'output')])
ids=sorted({d[k]for d,k in refs});acmap={i:k for k,i in enumerate(ids)};J['accessors']=[copy.deepcopy(j['accessors'][i])for i in ids]
vrefs=[(x,'bufferView')for x in J['accessors']]+[(x,'bufferView')for x in J['images']];vids=sorted({d[k]for d,k in vrefs});vmap={i:k for k,i in enumerate(vids)};J['bufferViews']=[];BB=bytearray()
for i in vids:
 s=copy.deepcopy(j['bufferViews'][i]);raw=b[s.get('byteOffset',0):s.get('byteOffset',0)+s['byteLength']];BB.extend(b'\0'*(-len(BB)%4));s['byteOffset']=len(BB);BB.extend(raw);J['bufferViews'].append(s)
for d,k in refs:d[k]=acmap[d[k]]
for d,k in vrefs:d[k]=vmap[d[k]]
w=Writer(J,bytes(BB));out=P/'ghoul_v4_final.glb';w.save(out)
JJ,B=read_glb(out.read_bytes());assert all(access(j,b,i).tobytes()==access(JJ,B,k).tobytes()for i,k in acmap.items())
for i,x in enumerate(j['images']):
 old=j['bufferViews'][x['bufferView']];new=JJ['bufferViews'][JJ['images'][i]['bufferView']];assert b[old.get('byteOffset',0):old.get('byteOffset',0)+old['byteLength']]==B[new.get('byteOffset',0):new.get('byteOffset',0)+new['byteLength']]
# Verify source V3b all original local and weight animation values EXACT. IDs alone remapped.
base,raw=read_glb((P/'ghoul_v3b.glb').read_bytes());assert base['nodes']==JJ['nodes']
for a,z in zip(base['animations'],JJ['animations']):
 assert a['channels']==z['channels'] and a['name']==z['name']
 for s,t in zip(a['samplers'],z['samplers']):
  for k in ['input','output']:assert access(base,raw,s[k]).tobytes()==access(JJ,B,t[k]).tobytes()
for old,new in zip(base['skins'],JJ['skins']):
 assert old['joints']==new['joints'];assert access(base,raw,old['inverseBindMatrices']).tobytes()==access(JJ,B,new['inverseBindMatrices']).tobytes()
r={'v4b_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'final_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'git_blob':sha_git(out.read_bytes()),'before_bytes':src.stat().st_size,'final_bytes':out.stat().st_size,'all_referenced_accessors_and_atlas_byte_exact':True,'every_v3b_joint_animation_channel_key_value_inverse_bind_exact':True,'only_accessor_and_bufferview_indices_remapped':True};(P/'ghoul_v4_final_compact.json').write_text(json.dumps(r,indent=2));print(r)
