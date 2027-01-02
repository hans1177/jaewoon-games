"""Optional local guarded maker runner: exact feedback preflight, then private build.
No canonical XP, production approval, or game task mutation. Caller-authorized builder only.
"""
import argparse,json,os,pathlib,shutil,subprocess,sys
from maker_feedback import RECIPE_ROLES,preflight
from quality_feedback import sha
p=argparse.ArgumentParser(description=__doc__)
for role in RECIPE_ROLES:p.add_argument('--'+role,required=True)
for field in ('source','manifest','manifest-sha','advisory','advisory-sha','output'):p.add_argument('--'+field,required=True)
p.add_argument('--category',default='LOWER_SKIRT',choices=['LOWER_SKIRT']);p.add_argument('--blender',default='blender')
a=p.parse_args();out=pathlib.Path(a.output);src=pathlib.Path(a.source).resolve()
try:
 if src.name!='source' or pathlib.Path(a.manifest).resolve()!=src.parent/'source_manifest.json':raise ValueError('expected exact existing recipe source layout')
 if out.exists() or out.is_symlink() or not out.parent.is_dir():raise ValueError('fresh private output required')
 dest=out.resolve()
 if dest.is_relative_to(src) or dest==src.parent:raise ValueError('output must not modify source')
 advice=preflight(a)
 print('PRIVATE_MAKER_ADVISORY '+json.dumps(advice,sort_keys=True),flush=True)
 if advice['action'].startswith('AVOID_EXACT_'):sys.exit(2)
 blender=shutil.which(a.blender)
 if not blender or subprocess.check_output([blender,'--version'],text=True).splitlines()[0].strip()!='Blender 4.3.2':raise ValueError('expected Blender 4.3.2')
 env=dict(os.environ,LISBON_RESUME=str(src.parent),LISBON_CANDIDATE_OUT=str(dest))
 subprocess.run([blender,'-b','-t','2','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',str(pathlib.Path(a.builder).resolve())],env=env,check=True)
 receipt=json.loads((dest/'rest_receipt.json').read_text());artifact=dest/'lisbon_earth_wool_skirt.glb'
 if receipt.get('status')!='HOLD_ACTUAL_GAIT_AND_RENDER_REQUIRED' or sha(artifact.read_bytes())!=receipt.get('candidate_sha256'):raise ValueError('unexpected private output receipt')
 print('PRIVATE_GENERATED_HOLD '+json.dumps({'candidate_sha256':receipt['candidate_sha256'],'requires_fresh_motion_and_visual_measurement':True,'production_approval':False,'xp':0},sort_keys=True))
except (ValueError,KeyError,TypeError,OSError,subprocess.CalledProcessError) as e:
 p.exit(1,'PRIVATE_MAKER_FAILED_HOLD: '+str(e)+'\n')
