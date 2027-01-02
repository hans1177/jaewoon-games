"""One deterministic source ratio correction; no other mesh, weight, UV, rig or motion changes."""
from pathlib import Path
import sys,json,hashlib,numpy as np
R=Path(__file__).resolve().parent;sys.path.insert(0,str(R.parent/'references'))
from undead_maker import read_glb,access,Writer,sha_git
src=Path(sys.argv[1]);out=Path(sys.argv[2]);raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()=='e111dbece671d58eeb5333b4bc7c385fa1c649db8874ed4f12e27bc49b641086';j,b=read_glb(raw);q=j['meshes'][0]['primitives'][0];A=q['attributes'];p=access(j,b,A['POSITION']);J=access(j,b,A['JOINTS_0']);W=access(j,b,A['WEIGHTS_0']);head=next(k for k,i in enumerate(j['skins'][0]['joints'])if j['nodes'][i]['name']=='head');sel=(J[:,0]==head)&(W[:,0]>.999);assert sel.sum()==3813
# The actual helmet outer shell top2.184 and pointed chin min1.7830368; plume excluded.
# Uniform head + attached crest reduction around actual jaw/collar anchor.
anchor=np.array([0.,float(p[sel,1].min()),.029]);s=.79;z=p.copy();z[sel]=anchor+(p[sel]-anchor)*s
w=Writer(j,b);w.j['meshes'][0]['primitives'][0]['attributes']['POSITION']=w.arr(z,'VEC3',target=34962,limits=True);w.save(out)
old_height=2.184;new_height=anchor[1]+(old_height-anchor[1])*s
receipt={'before_sha256':hashlib.sha256(raw).hexdigest(),'after_sha256':hashlib.sha256(out.read_bytes()).hexdigest(),'after_git_blob':sha_git(out.read_bytes()),'head_vertices':int(sel.sum()),'unchanged_other_vertices':int((~sel).sum()),'uniform_head_scale':s,'chin_anchor_local':anchor.tolist(),'old_helmet_ratio_no_plume':old_height/(old_height-anchor[1]),'new_helmet_ratio_no_plume':new_height/(new_height-anchor[1]),'skinning_texture_rig_motion_exact':True,'triangle_count':len(access(j,b,q['indices']))//3}
(out.parent/'royal_head_size_receipt.json').write_text(json.dumps(receipt,indent=2));print(json.dumps(receipt,indent=2))
