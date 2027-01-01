"""Exact 4-view source atlas + scoped ear patch CLI; all outputs HOLD review."""
import argparse,hashlib,json,os,pathlib,shutil,struct,subprocess,sys
from pathlib import Path
sha=lambda p:hashlib.sha256(Path(p).read_bytes()).hexdigest()
RAW='43860d098fc5b9215eeae39b7c2b6149f269e1ede89023a4fa52efd04fed8f38'
PLY='5956e2bdc5abc3ee5e6a1f62b0140bf35501f9715b89e257ed0dd2b8c21a629c'
PRIMARY='92b1b9d8d768269bf1f5ca1abe4abd64afcc21c41dfdff54ed468737e22eb4cd'
OPP='37d3eff986a6b8f531e7193e6a55f484e0380ddaabc624c809c1e1291c43ea68'
FRONT='d156c6a3e62c024fc6f961fd185087e16de8c890bfc7ff4faac84aa1b24f10e2'
FOUR='e5a19c644b0c051aa622ce3db5f3ab43381eee66aabf64c82af57c6fbf3ff05e'
EAR='9462a00e33353ef14f6e84bbcff0566fc0644fa5cda204f01399b075eb744342'
def main():
 p=argparse.ArgumentParser(description=__doc__)
 p.add_argument('--raw-mesh-glb',type=Path,required=True);p.add_argument('--opposite-source',type=Path,required=True);p.add_argument('--output-dir',type=Path,required=True)
 p.add_argument('--existing-fourview',type=Path);p.add_argument('--mesh-ply',type=Path);p.add_argument('--source',type=Path);p.add_argument('--front-receipt',type=Path);p.add_argument('--validated-buv',type=Path)
 p.add_argument('--cxx',default='g++');p.add_argument('--blender',default='blender');p.add_argument('--render',action='store_true');a=p.parse_args()
 s=Path(__file__).resolve().parent;out=a.output_dir.resolve();raw=a.raw_mesh_glb.resolve();op=a.opposite_source.resolve()
 assert not out.exists() and sha(raw)==RAW and sha(op)==OPP,'wrong input identity or nonfresh output'
 if a.existing_fourview:
  four=a.existing_fourview.resolve();assert sha(four)==FOUR
 else:
  assert all([a.mesh_ply,a.source,a.front_receipt,a.validated_buv]),'missing exact inputs'
  assert sha(a.mesh_ply)==PLY and sha(a.source)==PRIMARY and sha(a.front_receipt)==FRONT
  four=out/'fourview.glb'
 out.mkdir(parents=True);env=dict(os.environ);env['OPENBLAS_NUM_THREADS']='3';env['OMP_NUM_THREADS']='3'
 def run(tag,cmd):
  with (out/(tag+'.log')).open('wb') as f:subprocess.run(list(map(str,cmd)),cwd=out,env=env,stdout=f,stderr=subprocess.STDOUT,check=True)
 try:
  run('compile_raster',[a.cxx,'-std=c++17','-O2','-o',out/'raster',s/'raster.cpp'])
  if not a.existing_fourview:
   run('fourview_bake',[sys.executable,s/'multiview_bake.py',a.mesh_ply.resolve(),a.source.resolve(),a.front_receipt.resolve(),a.validated_buv.resolve(),four,'--opposite-source',op])
   fr=json.loads((out/'multiview-receipt.json').read_text())
  else:
   fr=json.loads((s/'fourview-receipt.json').read_text())
  assert sha(four)==FOUR and fr['output_sha256']==FOUR and fr['opposite_source_sha256']==OPP and fr['source_sha256']==PRIMARY
  assert fr['triangles']==147298 and fr['raster_stats']['atlas']==0 and fr['chart_match_fraction']==1 and len(fr['source_projection_views'])==4
  run('ear_patch',[sys.executable,s/'patch_ear_texture.py',four,raw,op,out/'candidate.glb'])
  er=json.loads((out/'ear-local-receipt.json').read_text())
  assert er['output_sha256']==sha(out/'candidate.glb')==EAR and er['base_sha256']==FOUR and er['unchanged_geometry_uv_normal_index_binary_prefix'] and er['raster_atlas_overlap_pixels']==0
  data=(out/'candidate.glb').read_bytes();ln,_=struct.unpack_from('<II',data,12);j=json.loads(data[20:20+ln]);b=data[28+ln:];im=j['bufferViews'][j['images'][0]['bufferView']];(out/'atlas.png').write_bytes(b[im['byteOffset']:im['byteOffset']+im['byteLength']])
  r=dict(fr);r['fourview_pre_patch_sha256']=FOUR;r['output_sha256']=EAR;r['status']='HOLD_FOURVIEW_EAR_VISUAL_REVIEW';r['ear_patch']=er;r['atlas_sha256']=sha(out/'atlas.png');r['actual_source_stage_sha256']={name:sha(s/name) for name in ['multiview_bake.py','patch_ear_texture.py','raster.cpp','render_compare.py']}
  r['cached_fourview']=bool(a.existing_fourview);r['visual_approval']=False;r['game_registration']=False
  if a.render:
   run('render_candidate',[a.blender,'-b','-t','6','--python',s/'render_compare.py','--',out/'candidate.glb','candidate','0','90','45'])
   r['actual_render_sha256']={f.name:sha(f) for f in out.glob('candidate_*.png')};assert len(r['actual_render_sha256'])==3
  (out/'receipt.json').write_text(json.dumps(r,indent=2))
  print(json.dumps({'status':r['status'],'candidate_sha256':EAR,'cached_fourview':r['cached_fourview'],'visual_approval':False,'receipt':str(out/'receipt.json')}))
 except Exception as e:
  if (out/'candidate.glb').exists():(out/'candidate.glb').rename(out/'candidate_rejected.glb')
  (out/'failure.json').write_text(json.dumps({'status':'HOLD_STAGE_FAILURE','error':str(e),'visual_approval':False,'game_registration':False},indent=2));raise
if __name__=='__main__':main()

