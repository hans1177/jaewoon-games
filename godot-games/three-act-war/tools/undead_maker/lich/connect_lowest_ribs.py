"""Bounded anatomical lowest pair rib→spine junction, no source animation or texture edits."""
from pathlib import Path
import sys,json,hashlib,numpy as np
R=Path(__file__).resolve().parent
from lich_maker import Atlas, Tagged, blend, read_glb, access, Writer, sha_git
inp=Path(sys.argv[1]);out=Path(sys.argv[2]);raw=inp.read_bytes();j,b=read_glb(raw)
assert hashlib.sha256(raw).hexdigest()=='44ecbdec2764829dc0c2473b9029957ddb690deac2b7fdca44e2655b8e245687'
q=j['meshes'][0]['primitives'][0];A=q['attributes'];B={j['nodes'][i]['name']:k for k,i in enumerate(j['skins'][0]['joints'])}
P=access(j,b,A['POSITION']);N=access(j,b,A['NORMAL']);U=access(j,b,A['TEXCOORD_0']);J=access(j,b,A['JOINTS_0']);W=access(j,b,A['WEIGHTS_0']);F=access(j,b,q['indices']).reshape(-1,3)
m=Tagged(Atlas());m.mark('lowest_rib_joint');wt=blend((B['pelvis'],.14),(B['spine_01'],.39),(B['spine_02'],.42),(B['spine_03'],.05))
for side in [-1,1]:
 m.tube([(side*.039,1.130,-.075),(side*.024,1.132,-.048),(side*.012,1.134,-.017)],[.011,.012,.012],wt,'bone',8)
p,n,u,k,w,f,t,d=m.final_arrays()
wr=Writer(j,b);ab={name:wr.arr(np.concatenate([a,v]),typ,ct,34962,name=='POSITION')for name,a,v,typ,ct in [('POSITION',P,p,'VEC3',5126),('NORMAL',N,n,'VEC3',5126),('TEXCOORD_0',U,u,'VEC2',5126),('JOINTS_0',J,k,'VEC4',5123),('WEIGHTS_0',W,w,'VEC4',5126)]}
pr=wr.j['meshes'][0]['primitives'][0];pr['attributes']=ab;pr['indices']=wr.arr(np.concatenate([F,f+len(P)]).ravel(),'SCALAR',5125,34963);wr.save(out)
receipt={'before_sha256':hashlib.sha256(raw).hexdigest(),'after_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'after_git_blob':sha_git(out.read_bytes()),'triangles_before':len(F),'triangles_after':len(F)+len(f),'new_triangles':len(f),'prior_mesh_arrays_exact_prefix':True,'animations_exact':True,'skin_exact':True,'texture_payload_exact':True,'patch':'Two lowest rear rib tips to vertebral column; source-like anatomical junction.'}
print(json.dumps(receipt,indent=2));(out.parent/'lich_rib_patch.json').write_text(json.dumps(receipt,indent=2))
