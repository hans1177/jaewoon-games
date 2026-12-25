"""Private 1517 Lisbon fit candidate generator; not game registration or approval."""
import argparse, hashlib, os, pathlib, shutil, subprocess, sys
p=argparse.ArgumentParser(); p.add_argument('--source-dir',type=pathlib.Path,required=True);p.add_argument('--portuguese-original',type=pathlib.Path,required=True);p.add_argument('--output-dir',type=pathlib.Path,required=True);p.add_argument('--blender',default='blender'); a=p.parse_args()
S={'body':'ea89a59a425c0916438181f0739bf77546aa1d461ba4b2a8685e11418c9931a6','arms':'95a36ea9a0f1cab0315b91bb50970a3ba955b5d82e3c4abe72fd07d11d410a22','legs':'7ededd49ace10d45bcfd2cef751f5fdeb0ec9459155f44c127d52b0437e240bd','feet':'99197fb1dfddfad234e4c365cc4bbbd713b1b47b955fb9f7fbbdb873187aa671'}
sha=lambda f:hashlib.sha256(f.read_bytes()).hexdigest()
if a.output_dir.exists() or a.output_dir.is_symlink():sys.exit('output directory must be fresh')
for path,expected in [(a.source_dir/f'female_peasant_{k}.glb',v) for k,v in S.items()]+[(a.portuguese_original,'f5be89ffc7ace71cee3f85a169abbc38deee16542d06d9558e0b47247e71f9eb')]:
 if path.is_symlink() or not path.is_file() or sha(path)!=expected:sys.exit('exact authorized source mismatch: '+path.name)
blender=shutil.which(a.blender)
if not blender:sys.exit('Blender not found')
version=subprocess.check_output([blender,'--version'],text=True).splitlines()[0]
if version.strip()!='Blender 4.3.2':sys.exit('expected Blender 4.3.2')
out=a.output_dir.resolve();out.mkdir(parents=False,exist_ok=False)
env={**os.environ,'LISBON_GOWN_OUTPUT':str(out),'LISBON_GOWN_SOURCE':str(a.source_dir.resolve()),'LISBON_GOWN_PORTUGUESE_ORIGINAL':str(a.portuguese_original.resolve())}
for name in ['sections.py','gown13.py']:
 script=pathlib.Path(__file__).resolve().with_name(name)
 with (out/(name+'.log')).open('xb') as log:
  subprocess.run([blender,'-b','-t','2','--factory-startup','--disable-autoexec','--python-exit-code','1','--python',str(script)],env=env,stdout=log,stderr=subprocess.STDOUT,check=True)
actual=sha(out/'lisbon_female_gown_v13.glb'); print('candidate sha256',actual)
if actual!='77af5fafd109911baa1ab3eceab2b4802815222f2bd93dc36ff3c484fa6260df':
 (out/'FAILED_HOLD').write_text('Candidate differs from measured exact V13 GLB. Not approved.\n');sys.exit('candidate differs from measured V13')
print('EXACT_V13_PRIVATE_HOLD')
