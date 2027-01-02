"""Cavalry-only V5 structural and exact track preservation/geometry QA."""
from pathlib import Path
import argparse,json,tempfile,subprocess,sys,hashlib
import numpy as np
from mount_maker import read_glb,access,sha_git
from foreleg_refine import frame_world,tracks_for,angles
ROOT=Path(__file__).resolve().parent
EXPECTED_KNIGHT='7ca1f79076a603dbabd21afb343c1ec54b06cc19'
def main():
 p=argparse.ArgumentParser();p.add_argument('--baseline',type=Path,default=ROOT/'previous/cavalry_mount.glb');p.add_argument('--output',type=Path,default=ROOT/'output');p.add_argument('--rerun',action='store_true');a=p.parse_args();out=a.output
 old=a.baseline.read_bytes();new=(out/'cavalry_mount.glb').read_bytes();j0,b0=read_glb(old);j,b=read_glb(new);source,bs=read_glb((ROOT/'input/horse.glb').read_bytes())
 assert sha_git((out/'knight_mount.glb').read_bytes())==EXPECTED_KNIGHT
 assert j['skins']==j0['skins'] and j['nodes']==j0['nodes'] and j['images']==j0['images'] and j['materials']==j0['materials']
 assert b[:len(b0)]==b0 and b[:len(bs)]==bs
 changed=[];unchanged=0;rot_exact_source=0;positions=0;rows=[]
 for m0,m in zip(j0['meshes'],j['meshes']):
  for p0,q in zip(m0['primitives'],m['primitives']):
   F=access(j,b,q['indices']).reshape(-1,3);P=access(j,b,q['attributes']['POSITION']);N=access(j,b,q['attributes']['NORMAL']);W=access(j,b,q['attributes']['WEIGHTS_0']);A=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1)
   assert np.array_equal(F,access(j0,b0,p0['indices']).reshape(-1,3));assert np.min(A)>1e-9 and np.max(abs(W.sum(1)-1))<2e-6
   for key,x in p0['attributes'].items():
    if m['name']=='body' and key in ('JOINTS_0','WEIGHTS_0'):continue
    assert np.array_equal(access(j0,b0,x),access(j,b,q['attributes'][key]))
   rows.append({'mesh':m['name'],'triangles':len(F),'min_area2':float(A.min())})
 expected=json.loads((out/'foreleg_refine.json').read_text());allowed=set(expected['modified_rotation_tracks'])
 for a0,a1,aS in zip(j0['animations'],j['animations'],source['animations']):
  assert a0['name']==a1['name']==aS['name'] and a0['channels']==a1['channels']
  for c in a0['channels']:
   t=c['target'];name=a0['name']+'/'+j['nodes'][t['node']]['name'];s0=a0['samplers'][c['sampler']];s1=a1['samplers'][c['sampler']];assert s0['input']==s1['input']
   same=np.array_equal(access(j0,b0,s0['output']),access(j,b,s1['output']))
   if t['path']=='rotation' and t['node'] in source['skins'][0]['joints']:
    if name in allowed:assert not same;changed.append(name)
    else:
     assert same;unchanged+=1
     cs=next(x for x in aS['channels'] if x['target']==t);ss=aS['samplers'][cs['sampler']]
     assert np.array_equal(access(source,bs,ss['output']),access(j,b,s1['output']));rot_exact_source+=1
   elif not same:
    assert t['path']=='translation' and name in expected['modified_pelvis_tracks']+expected['modified_saddle_translation_tracks']
 assert set(changed)==allowed and unchanged==744 and len(changed)==16
 tris=sum(r['triangles'] for r in rows);assert tris<=12000 and len(j['images'])==len(j['materials'])==1
 # Real original source joint segment angle data as a separate baseline.
 src_angles={};nm={n['name']:i for i,n in enumerate(source['nodes'])}
 for motion in ['idle','walk','run']:
  clip=next(x for x in source['animations'] if x['name']==motion);T=tracks_for(source,bs,clip);G=frame_world(source,T,len(T[(nm['pelvis'],'translation')]))
  src_angles[motion]={side:angles(G,[nm[x+'_'+side] for x in ['scap','shl','elb','wri','fpaw','ftoe']])for side in ['l','r']}
 result={'v4_baseline_git_blob':sha_git(old),'v5_git_blob':sha_git(new),'v5_sha256':hashlib.sha256(new).hexdigest(),'knight_exact_git_blob':EXPECTED_KNIGHT,'triangles':tris,'original_rotation_tracks_byte_exact':rot_exact_source,'explicit_modified_rotation_tracks':changed,'rest_skin_position_uv_index_exact':True,'mesh_rows':rows,'original_source_motion_angles':src_angles}
 if a.rerun:
  with tempfile.TemporaryDirectory(dir=ROOT) as d:
   d=Path(d);q=d/'cavalry_mount.glb';r=d/'foreleg_refine.json'
   subprocess.run([sys.executable,str(ROOT/'foreleg_refine.py'),'--input',str(a.baseline),'--output',str(q),'--report',str(r)],check=True,stdout=subprocess.DEVNULL)
   assert q.read_bytes()==new and r.read_bytes()==(out/'foreleg_refine.json').read_bytes();result['deterministic_rerun']={'glb_bytes_identical':True,'receipt_bytes_identical':True}
 # Mark final authoritative cavalry result; leave all knight values unchanged.
 for filename in ['build_receipt.json','structural_validation.json','proportion_retarget.json','maker_qa.json']:
  f=out/filename
  if not f.is_file():continue
  obj=json.loads(f.read_text());v=obj['variants']['cavalry'] if 'variants' in obj else obj['cavalry']
  if filename=='build_receipt.json':
   v['v4_base_git_blob']=result['v4_baseline_git_blob'];v['git_blob']=result['v5_git_blob'];v['sha256']=result['v5_sha256'];v['bytes']=len(new);v['source_rotation_tracks_exact']=744;v['foreleg_v5_modified_rotation_tracks']=changed
  elif filename=='structural_validation.json':
   v['git_blob']=result['v5_git_blob'];v['sha256']=result['v5_sha256'];v['original_rotation_tracks_byte_exact']=744;v['foreleg_v5_modified_rotation_tracks']=changed
  else:v['v5_refinement_git_blob']=result['v5_git_blob'];v['v5_refinement_sha256']=result['v5_sha256'];v['v5_note']='base V4 proof retained; final output checked by foreleg_qa.json'
  f.write_text(json.dumps(obj,indent=2,ensure_ascii=False)+'\n')
 (out/'foreleg_qa.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:v for k,v in result.items() if k not in ['mesh_rows','original_source_motion_angles','explicit_modified_rotation_tracks']}))
if __name__=='__main__':main()
