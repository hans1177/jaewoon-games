"""Final exact native GLB structural receipt, with explicit source-rotation exceptions."""
from pathlib import Path
import hashlib,json,numpy as np
from mount_maker import read_glb,access,sha_git,exact
from foreleg_refine import tracks_for
ROOT=Path(__file__).resolve().parent;base,b=read_glb(exact(ROOT/'input/horse.glb'));oldnames={n['name']:i for i,n in enumerate(base['nodes'])}
r=json.load(open(ROOT/'output/structural_validation.json'));receipt=json.load(open(ROOT/'output/build_receipt.json'))
for role in ['cavalry','knight']:
 p=ROOT/'output'/f'{role}_mount.glb';raw=p.read_bytes();j,d=read_glb(raw);assert d[:base['buffers'][0]['byteLength']]==b[:base['buffers'][0]['byteLength']];names={n['name']:i for i,n in enumerate(j['nodes'])};assert [j['nodes'][i]['name']for i in j['skins'][0]['joints']]==[base['nodes'][i]['name']for i in base['skins'][0]['joints']]
 assert len(j['animations'])==20 and len(j['images'])==len(j['textures'])==len(j['materials'])==1
 changed=[];rot=0
 for a,c in zip(j['animations'],base['animations']):
  assert a['name']==c['name'];t=tracks_for(j,d,a);s=tracks_for(base,b,c)
  for (i,k),v in s.items():
   n=base['nodes'][i]['name']
   if k=='rotation':
    if np.array_equal(v,t[(names[n],k)]):rot+=1
    else:changed.append(a['name']+'/'+n)
  assert all(j['nodes'][q['target']['node']]['name']=='saddle' for q in a['channels'][-2:])
 assert rot==(728 if role=='cavalry'else 760)
 rows=[]
 for m in j['meshes']:
  q=m['primitives'][0];a=q['attributes'];P=access(j,d,a['POSITION']);F=access(j,d,q['indices']).reshape(-1,3);T=P[F];area=np.linalg.norm(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]),axis=1);W=access(j,d,a['WEIGHTS_0']);J=access(j,d,a['JOINTS_0']);row={'name':m['name'],'triangles':len(F),'area_zero_under_1e_9':int((area<1e-9).sum()),'weight_sum_max_error':float(abs(W.sum(1)-1).max()),'max_joint_index':int(J.max())};assert row['area_zero_under_1e_9']==0 and row['weight_sum_max_error']<2e-6 and row['max_joint_index']<39;rows.append(row)
 tri=sum(x['triangles']for x in rows);assert tri<=12000
 v=r['variants'][role];v.update(triangles=tri,original_rotation_tracks_byte_exact=rot,original_rotation_tracks_modified=len(changed),modified_source_rotation_tracks=changed,mesh_rows=rows,sha256=hashlib.sha256(raw).hexdigest(),git_blob=sha_git(raw),final_source_finish=True)
 z=receipt['variants'][role];z.update(triangles=tri,tack_triangles=next(x['triangles']for x in rows if x['name']=='source_tack'),sha256=hashlib.sha256(raw).hexdigest(),git_blob=sha_git(raw),bytes=len(raw),final_source_finish=True,original_rotation_tracks_byte_exact=rot)
 if role=='knight':
  z['skeleton_body_triangles']=next(x['triangles']for x in rows if x['name']=='open_ribs_and_bone_limbs');marker=j['nodes'][names['saddle']];z['saddle_rest_xyz']=marker['translation'];z['saddle_source_local_offset']=marker['extras']['source_local_offset'];z['saddle_extra_translation_tracks_retargeted']=20
(ROOT/'output/structural_validation.json').write_text(json.dumps(r,indent=2)+'\n');(ROOT/'output/build_receipt.json').write_text(json.dumps(receipt,indent=2,ensure_ascii=False)+'\n')
print('FINAL_STRUCTURAL_PASS',json.dumps({role:{k:r['variants'][role][k]for k in ['triangles','original_rotation_tracks_byte_exact','git_blob','sha256']}for role in ['cavalry','knight']}))
