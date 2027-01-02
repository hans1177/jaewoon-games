"""Assert actual micro correction only changes 2 visual equipment tracks sets; all source and geometry exact."""
from pathlib import Path
import sys,json,hashlib,numpy as np
sys.path.insert(0,str(Path(__file__).resolve().parent.parent))
from undead_maker import *
R=Path(__file__).resolve().parent;p=R/'output/bone_shield_unrefined.glb';q=R/'output/bone_shield.glb';J,b=read_glb(p.read_bytes());K,c=read_glb(q.read_bytes())
assert all(J[x]==K[x] for x in ['nodes','skins','meshes','materials','images','textures','samplers','scenes']);assert c[:len(b)]==b
diff=[]
for a,z in zip(J['animations'],K['animations']):
 assert a['name']==z['name'] and a['channels']==z['channels']
 for ca,cz in zip(a['channels'],z['channels']):
  s=a['samplers'][ca['sampler']];t=z['samplers'][cz['sampler']];node=J['nodes'][ca['target']['node']]['name'];path=ca['target']['path']
  old=[access(J,b,s[k]) for k in ['input','output']];new=[access(K,c,t[k]) for k in ['input','output']]
  assert (np.diff(new[0].ravel())>0).all()
  if any(not np.array_equal(x,y) for x,y in zip(old,new)):
   assert a['name'] in ['block','attack'] and node in ['shield_plate','shield_grip_strap_a','shield_grip_strap_b'];diff.append({'clip':a['name'],'node':node,'path':path})
res={'base_generation_git':sha_git(p.read_bytes()),'final_git':sha_git(q.read_bytes()),'all_original_BIN_bytes_prefix_exact':True,'all_geometry_nodes_skin_material_texture_exact':True,'all_source_bone_tracks_exact':True,'only_changed_visual_equipment_tracks':diff,'source_check':'no duplicate time keys'}
(R/'output/bone_shield_mount_exact.json').write_text(json.dumps(res,indent=2));print(json.dumps(res,indent=2))
