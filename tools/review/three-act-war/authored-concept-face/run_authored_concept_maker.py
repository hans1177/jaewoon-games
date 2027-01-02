"""Optional exact authored shield face concept review maker; never a registrar."""
import argparse,hashlib,json,os,shutil,subprocess,sys,tempfile
from pathlib import Path
from collections import OrderedDict
HERE=Path(__file__).resolve().parent
PROFILE=HERE/'authored_concept_profile.json'
def sha(p):return hashlib.sha256(Path(p).read_bytes()).hexdigest()
def write_atomic(p,data):
 p.parent.mkdir(parents=True,exist_ok=True)
 with tempfile.NamedTemporaryFile('w',dir=p.parent,delete=False) as f:
  json.dump(data,f,indent=2);f.write('\n');q=Path(f.name)
 q.replace(p)
def exact(path,pin):
 if not path.is_file() or sha(path)!=pin:raise ValueError(f'Exact input/output verification failed: {path.name}')
def stage_outputs(work,stage):
 return {name:(work/name).is_file() and sha(work/name)==pin for name,pin in stage['outputs'].items()}
RECEIPTS={
 'local_jaw':'jaw_only_receipt.json',
 'source_palette':'palette-proof/palette_receipt.json',
 'palette_static':'palette-proof/render_receipt.json',
 'variant_static':'style-variation/variant_receipt.json',
 'hair_subdivision':'style-variation/hair-refinement/refinement_receipt.json',
 'restore_face_payloads':'style-variation/hair-refinement/face_exact_restore_receipt.json',
 'identity_cues':'style-variation/hair-refinement/identity-cues/identity_receipt.json',
 'optional_material_comparison':'style-variation/hair-refinement/identity-cues/style-material/material_receipt.json',
}
def stage_complete(work,st):
 return all(stage_outputs(work,st).values()) and (st['id'] not in RECEIPTS or (work/RECEIPTS[st['id']]).is_file())
def main():
 a=argparse.ArgumentParser();a.add_argument('--source',type=Path,required=True);a.add_argument('--head',type=Path,required=True);a.add_argument('--hair',type=Path,required=True);a.add_argument('--out',type=Path,required=True);a.add_argument('--blender',default='blender');a.add_argument('--verify-only',action='store_true');a.add_argument('--material-comparison',action='store_true');a.add_argument('--render',action='store_true');args=a.parse_args()
 p=json.loads(PROFILE.read_text())
 source,head,hair=[x.resolve() for x in (args.source,args.head,args.hair)]
 for f,key in [(source,'source_sha256'),(head,'head_sha256'),(hair,'hair_sha256')]:exact(f,p[key])
 out=args.out.resolve();work=out/'quaternius-shield-face-review'
 scripts={st['script']:st['script_sha256'] for st in p['stages']};scripts.update(p['extra_render_scripts'])
 for name,pin in scripts.items():exact(HERE/'recipe'/name,pin)
 stages=[st for st in p['stages'] if st['id']!='optional_material_comparison' or args.material_comparison]
 status={'status':'STATIC_REVIEW_HOLD','profile_sha256':sha(PROFILE),'source_sha256':p['source_sha256'],'baseline_sha256':p['owner_approved_provisional_baseline_sha256'],'material_comparison_sha256':p['optional_material_sha256'] if args.material_comparison else None,'game_registration':False,'stages':{}}
 if args.verify_only:
  for st in stages:
   if not stage_complete(work,st):raise ValueError(f'Existing retained stage not exact/complete: {st["id"]}')
   status['stages'][st['id']]='EXACT_RETAINED_VERIFIED_NO_BUILD'
  status['execution']='verify-only; previous actual retained inputs/results and source scripts; no rebuild'
  print(json.dumps(status,indent=2));return
 version=subprocess.check_output([args.blender,'--version'],text=True).splitlines()[0]
 if version!='Blender '+p['blender_version']:raise ValueError('Exact reviewed Blender version required: '+version)
 out.mkdir(parents=True,exist_ok=True)
 binding=out/'authored-concept-binding.json';identity={k:p[k] for k in ['source_sha256','head_sha256','hair_sha256','owner_approved_provisional_baseline_sha256']};identity['profile_sha256']=sha(PROFILE)
 lock=out/'authored-concept.lock'
 try:lock.mkdir()
 except FileExistsError:raise ValueError('Output already locked; never force-remove another run lock')
 try:
  if binding.is_file():
   if json.loads(binding.read_text())!=identity:raise ValueError('Output identity conflict')
  elif any(q!=lock for q in out.iterdir()):
   raise ValueError('Non-empty unbound output; use --verify-only for retained historical proof or fresh output')
  else:write_atomic(binding,identity)
  # Install exact validated inputs and scripts only. Refuse overwrites/conflicts.
  targets=[(source,out/'side-material-source'/'방패병_중립얼굴_고해상도원화.png'),(head,work/'head_m.glb'),(hair,work/'style-variation'/'hair_simpleparted.glb')]
  targets.extend((HERE/'recipe'/name,work/name) for name in scripts)
  for src,dst in targets:
   dst.parent.mkdir(parents=True,exist_ok=True)
   if dst.exists():exact(dst,sha(src))
   else:shutil.copyfile(src,dst)
  # Exact palette measurement from the previously verified original source swatch.
  from PIL import Image
  import numpy as np
  a=np.asarray(Image.open(source).convert('RGB'),float)[50:130,300:400].reshape(-1,3);brown=a[(a[:,0]>a[:,1])&(a[:,1]>a[:,2])]
  hp={'source_sha256':p['source_sha256'],'box':[300,50,400,130],'srgb':np.percentile(brown,60,axis=0).tolist(),'method':'source swatch only, no direct projection'}
  assert hp['srgb']==[98.,58.,42.]
  hp_path=work/'style-variation'/'hair_palette.json'
  if hp_path.exists():
   if json.loads(hp_path.read_text())!=hp:raise ValueError('Existing hair swatch conflict')
  else:write_atomic(hp_path,hp)
  def run(name,executor):
   target=work/name
   cmd=([args.blender,'-b','-t','4','--python-exit-code','1','-P',str(target)] if executor=='blender' else [sys.executable,str(target)])
   subprocess.run(cmd,cwd=work,check=True)
  for st in stages:
   if stage_complete(work,st):status['stages'][st['id']]='CACHE_HIT_EXACT';continue
   if any((work/x).exists() for x in st['outputs']):raise ValueError(f'Partial/nonexact stage {st["id"]}; no overwrite, inspect or fresh isolated output')
   run(st['script'],st['executor'])
   if not stage_complete(work,st):raise ValueError(f'Actual output differs from exact reviewed profile/receipt: {st["id"]}; HOLD')
   status['stages'][st['id']]='BUILT_EXACT'
   write_atomic(out/'authored-concept-manifest.json',status)
  if args.render:
   render=[('style-variation/hair-refinement/identity-cues/render_identity.py','style-variation/hair-refinement/identity-cues/identity_render_receipt.json')]
   if args.material_comparison:render.append(('style-variation/hair-refinement/identity-cues/style-material/render_polished.py','style-variation/hair-refinement/identity-cues/style-material/polished_render_receipt.json'))
   for script,receipt in render:
    if not (work/receipt).exists():run(script,'blender')
    if not (work/receipt).is_file():raise ValueError('Render receipt absent; HOLD')
  status['execution']='review-only exact stage outputs';write_atomic(out/'authored-concept-manifest.json',status);print(json.dumps(status,indent=2))
 finally:lock.rmdir()
if __name__=='__main__':main()
