"""Repeatable exact-source TripoSR 256 texture bake. Review only; no production activation."""
import argparse,hashlib,json,pathlib,subprocess,sys,os,shutil,struct
from pathlib import Path
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
MESH='5956e2bdc5abc3ee5e6a1f62b0140bf35501f9715b89e257ed0dd2b8c21a629c'
SOURCE='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
FRONT='d156c6a3e62c024fc6f961fd185087e16de8c890bfc7ff4faac84aa1b24f10e2'
FILES=['prepare_uv.py','blender_exact_uv.py','repair_tiny_uv.py','repair_uv_overlap.py','raster.cpp','multiview_bake.py','render_compare.py']
def baseline_content_sha(p):
 b=Path(p).read_bytes();n=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+n])
 for mesh in j['meshes']:mesh.get('extras',{}).pop('file_path',None)
 return hashlib.sha256(json.dumps(j,sort_keys=True,separators=(',',':')).encode()+b[20+n:]).hexdigest()
def main():
 p=argparse.ArgumentParser(description=__doc__);p.add_argument('--mesh-ply',type=Path,required=True);p.add_argument('--source',type=Path,required=True);p.add_argument('--front-receipt',type=Path,required=True);p.add_argument('--output-dir',type=Path,required=True);p.add_argument('--resolution',type=int,choices=[2048],default=2048);p.add_argument('--blender',default='blender');p.add_argument('--cxx',default='g++');p.add_argument('--baseline-glb',type=Path);p.add_argument('--render',action='store_true');a=p.parse_args()
 s=Path(__file__).resolve().parent;out=a.output_dir.resolve();m=a.mesh_ply.resolve();src=a.source.resolve();fr=a.front_receipt.resolve()
 assert sha(m)==MESH and sha(src)==SOURCE and sha(fr)==FRONT,'unapproved exact source/mesh/front calibration'
 assert not out.exists(),'output directory must be fresh (never overwrite)'
 assert subprocess.check_output([a.blender,'--version'],text=True).splitlines()[0]=='Blender 4.3.2','exact native UV version required'
 if a.render:assert a.baseline_glb and baseline_content_sha(a.baseline_glb)=='035c09edd89c721b8afc29695da8bbdac1031ff132d078c129b56df46894686d','exact baseline comparison input required'
 out.mkdir(parents=True)
 env=dict(os.environ);env['OPENBLAS_NUM_THREADS']='3';env['OMP_NUM_THREADS']='3'
 def run(tag,args):
  with (out/(tag+'.log')).open('wb') as f:subprocess.run(list(map(str,args)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,check=True)
 try:
  run('compile_raster',[a.cxx,'-std=c++17','-O2','-o',out/'raster',s/'raster.cpp'])
  run('prepare_uv',[sys.executable,s/'prepare_uv.py',m])
  run('blender_uv',[a.blender,'-b','-t','6','--python',s/'blender_exact_uv.py'])
  run('tiny_uv_repair',[sys.executable,s/'repair_tiny_uv.py'])
  run('atlas_overlap_repair',[sys.executable,s/'repair_uv_overlap.py'])
  run('source_texture_bake',[sys.executable,s/'multiview_bake.py',m,src,fr,out/'head_nonoverlap.buv',out/'candidate.glb'])
  r=json.loads((out/'multiview-receipt.json').read_text())
  assert r['original_geometry_sha256']==MESH and r['source_sha256']==SOURCE and r['output_sha256']==sha(out/'candidate.glb')
  assert r['triangles']==147298 and r['raster_stats']['atlas']==0 and r['chart_match_fraction']==1 and r['atlas_size']==[2048,2048]
  assert r['original_triangle_position_order_exact'] and r['hidden_opposite_view_not_invented'] and not r['visual_approval']
  assert all(v['foreground_iou']>.80 for v in r['source_projection_views'])
  assert r['front_features_px']>0 and r['unsupported_texels_preserve_neural_rgb']>0
  (out/'multiview_atlas.png').rename(out/'atlas.png')
  r['front_receipt_sha256']=FRONT;r['stage_source_sha256']={f:sha(s/f) for f in FILES};r['atlas_sha256']=sha(out/'atlas.png');r['source_coverage_review_only']=1-r['unsupported_texels_preserve_neural_rgb']/r['occupied_atlas_pixels']
  r['status']='HOLD_SOURCE_COVERAGE_AND_VISUAL_REVIEW';r['game_registration']=False;r['visual_approval']=False
  if a.render:
   run('baseline_render',[a.blender,'-b','-t','6','--python',s/'render_compare.py','--',a.baseline_glb.resolve(),'baseline'])
   run('candidate_render',[a.blender,'-b','-t','6','--python',s/'render_compare.py','--',out/'candidate.glb','candidate'])
   r['actual_render_sha256']={f.name:sha(f) for f in sorted(out.glob('baseline_*.png'))+sorted(out.glob('candidate_*.png'))}
  (out/'receipt.json').write_text(json.dumps(r,indent=2))
  print(json.dumps({'status':r['status'],'candidate':str(out/'candidate.glb'),'sha256':r['output_sha256'],'atlas_overlap':0,'source_coverage':r['source_coverage_review_only'],'visual_approval':False}))
 except Exception as e:
  if (out/'candidate.glb').exists():(out/'candidate.glb').rename(out/'candidate_rejected.glb')
  (out/'failure.json').write_text(json.dumps({'status':'HOLD_STAGE_FAILURE','error':str(e),'game_registration':False},indent=2));raise
if __name__=='__main__':main()

