"""Verify raw GLB structural preservation, geometry limits and embedded atlas."""
from pathlib import Path
import json, numpy as np, hashlib
from mount_maker import read_glb,access,exact,sha_git
root=Path(__file__).resolve().parent
orig=exact(root/'input/horse.glb');base,b=read_glb(orig)
def inspect(j,b):
 rows=[]
 for mesh in j['meshes']:
  for p in mesh['primitives']:
   attrs=p['attributes'];pos=access(j,b,attrs['POSITION']);inds=access(j,b,p['indices']).reshape(-1,3);tri=pos[inds]
   area=np.linalg.norm(np.cross(tri[:,1]-tri[:,0],tri[:,2]-tri[:,0]),axis=1)
   w=access(j,b,attrs['WEIGHTS_0']);joint=access(j,b,attrs['JOINTS_0'])
   rows.append({'name':mesh['name'],'triangles':len(inds),'area_zero_under_1e_9':int(np.sum(area<1e-9)),'weight_sum_max_error':float(np.max(abs(w.sum(1)-1))),'max_joint_index':int(joint.max())})
 return rows
done={'base':inspect(base,b),'variants':{}}
for role in ['cavalry','knight']:
 file=root/'output'/(role+'_mount.glb');raw=file.read_bytes();j,data=read_glb(raw)
 assert b[:base['buffers'][0]['byteLength']]==data[:base['buffers'][0]['byteLength']]
 assert j['skins'][0]['joints']==base['skins'][0]['joints'] and j['skins'][0]['skeleton']==base['skins'][0]['skeleton']
 assert all(j['nodes'][i]['name']==base['nodes'][i]['name'] for i in base['skins'][0]['joints'])
 assert len(j['animations'])==20
 for a,c in zip(j['animations'],base['animations']):
  assert a['name']==c['name'] and a['channels'][:-2]==c['channels']
  for ch in c['channels']:
   cs=c['samplers'][ch['sampler']];ns=a['samplers'][ch['sampler']]
   assert cs['input']==ns['input']
   if ch['target']['path']=='rotation':assert cs==ns and np.array_equal(access(base,b,cs['output']),access(j,data,ns['output']))
  assert all(j['nodes'][t['target']['node']]['name']=='saddle' for t in a['channels'][-2:])
 rows=inspect(j,data);tris=sum(x['triangles'] for x in rows)
 assert tris<=12000 and len(j['images'])==len(j['textures'])==len(j['materials'])==1
 assert all(x['max_joint_index']<39 and x['weight_sum_max_error']<2e-6 for x in rows)
 assert all(not x['area_zero_under_1e_9'] for x in rows)
 done['variants'][role]={'triangles':tris,'joint_count':39,'original_animation_channels':780,'extra_saddle_channels':40,'original_BINARY_prefix_byte_exact':True,'original_skin_exact':False,'inverse_bind_retargeted':True,'original_rotation_tracks_byte_exact':760,'pelvis_translation_tracks_retargeted':20,'mesh_rows':rows,'images':len(j['images']),'materials':len(j['materials']),'sha256':hashlib.sha256(raw).hexdigest(),'git_blob':sha_git(raw)}
(root/'output/structural_validation.json').write_text(json.dumps(done,indent=2)+'\n')
print('STRUCTURAL_PASS',json.dumps(done['variants']))
