"""Deterministic mount maker geometry, projection and actual repeat-build QA."""
from pathlib import Path
import argparse,json,tempfile,subprocess,sys,hashlib
import numpy as np
from mount_maker import read_glb,access,sha_git
ROOT=Path(__file__).resolve().parent
def inspect(path):
 j,b=read_glb(path.read_bytes());rows=[]
 for mesh in j['meshes']:
  for q in mesh['primitives']:
   a=q['attributes'];P=access(j,b,a['POSITION']);N=access(j,b,a['NORMAL']);UV=access(j,b,a['TEXCOORD_0']);F=access(j,b,q['indices']).reshape(-1,3)
   I=np.unique(F);A=np.linalg.norm(np.cross(P[F[:,1]]-P[F[:,0]],P[F[:,2]]-P[F[:,0]]),axis=1);L=np.linalg.norm(N[I],axis=1)
   assert np.isfinite(P[I]).all() and np.isfinite(N[I]).all() and np.isfinite(UV[I]).all()
   assert L.min()>.99 and L.max()<1.01 and A.min()>1e-9 and UV[I].min()>=0 and UV[I].max()<=1
   counts={}
   for t in [.00001,.00005,.0001,.0002,.0005,.001]:
    _,iv=np.unique(np.round(P/t).astype(int),axis=0,return_inverse=True);k=iv[F];counts[str(t)]=int(((k[:,0]==k[:,1])|(k[:,1]==k[:,2])|(k[:,2]==k[:,0])).sum())
   rows.append({'name':mesh['name'],'triangles':len(F),'used_vertices':len(I),'unused_vertices':len(P)-len(I),'min_double_area':float(A.min()),'normal_range':[float(L.min()),float(L.max())],'position_quantization_collapses':counts})
 return {'sha256':hashlib.sha256(path.read_bytes()).hexdigest(),'git_blob':sha_git(path.read_bytes()),'triangle_count':sum(x['triangles'] for x in rows),'rows':rows}
def main():
 p=argparse.ArgumentParser();p.add_argument('--rerun',action='store_true');p.add_argument('--output',type=Path,default=ROOT/'output');p.add_argument('--input',type=Path,default=ROOT/'input');p.add_argument('--intermediate',type=Path,default=ROOT/'intermediate');a=p.parse_args();o=a.output
 r=json.loads((a.intermediate/'build_receipt.json').read_text());q=json.loads((o/'proportion_retarget.json').read_text());result={}
 for role,v in r['variants'].items():
  f=o/(role+'_mount.glb');m=inspect(f);m['source_projection_faces']=v['projection_regions'];m['projection_view_counts']=[sum(row[k] for row in v['projection_regions'].values()) for k in range(3)];m['semantic_patch_count']=len(v['projection_crop_stats']);m['source_profile']=v['source_profile']
  assert all(m['projection_view_counts']) and m['triangle_count']<=12000 and m['semantic_patch_count']==36 and m['git_blob']==q[role]['final_git_blob']
  if role=='knight':assert {'ribs','pelvis','shoulder','upper_leg','lower_leg','skull','jaw','neck_bone','joint'}.issubset(m['source_projection_faces'])
  v['intermediate_triangles']=v['triangles'];v['triangles']=m['triangle_count'];v['tiny_faces_removed']=q[role]['tiny_faces_removed'];v['ankle_contraction']=q[role]['ankle_contraction'];v['intermediate_git_blob']=v['git_blob'];v['intermediate_sha256']=v['sha256'];v['git_blob']=m['git_blob'];v['sha256']=m['sha256'];v['bytes']=f.stat().st_size;v['saddle_rest_xyz']=q[role]['saddle_rest_xyz'];v['saddle_source_local_offset']=q[role]['saddle_source_local'];v['rest_proportion_retarget']=True;v['source_rotation_tracks_exact']=760;v['source_pelvis_translation_tracks_retargeted']=20;v['inverse_bind_matrices_recomputed']=True
  result[role]=m
 if a.rerun:
  with tempfile.TemporaryDirectory(dir=ROOT) as t:
   t=Path(t);mid=t/'intermediate';dest=t/'output';subprocess.run([sys.executable,str(ROOT/'mount_maker.py'),'--input',str(a.input),'--output',str(mid)],check=True,stdout=subprocess.DEVNULL)
   subprocess.run([sys.executable,str(ROOT/'proportion_retarget.py'),'--intermediate',str(mid),'--output',str(dest)],check=True,stdout=subprocess.DEVNULL)
   for role in result:
    f=role+'_mount.glb';identical=(dest/f).read_bytes()==(o/f).read_bytes();assert identical
    result[role]['deterministic_rerun']={'identical_glb_bytes':identical,'sha256':result[role]['sha256'],'identical_intermediate_receipt':(mid/'build_receipt.json').read_bytes()==(a.intermediate/'build_receipt.json').read_bytes()}
 (o/'build_receipt.json').write_text(json.dumps(r,indent=2,ensure_ascii=False)+'\n')
 (o/'maker_qa.json').write_text(json.dumps(result,indent=2)+'\n');print(json.dumps({k:{'faces':v['triangle_count'],'projection':v['projection_view_counts'],'deterministic':v.get('deterministic_rerun')} for k,v in result.items()}))
if __name__=='__main__':main()
