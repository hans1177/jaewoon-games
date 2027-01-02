"""Single-command exact-input mount production and technical QA.
No game registration. Native rendering and Godot import are required by default.
"""
from pathlib import Path
import argparse,subprocess,sys,shutil,os,json
ROOT=Path(__file__).resolve().parent
def main():
 p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,help='existing authorized checkout; omitted when exact input already staged');p.add_argument('--godot',required=True,type=Path);p.add_argument('--blender',default='blender');p.add_argument('--previous',type=Path,help='previous verified GLB directory for same-scale comparison');p.add_argument('--technical-only',action='store_true',help='explicitly skip visual and native Blender ground proof; not a final visual handoff');a=p.parse_args()
 env=dict(os.environ);env['HOME']=str(ROOT/'.native-home');(ROOT/'.native-home').mkdir(exist_ok=True)
 def run(*cmd):subprocess.run([str(x) for x in cmd],cwd=ROOT,env=env,check=True)
 if a.repo:run(sys.executable,'stage_inputs.py',a.repo.resolve())
 run(sys.executable,'mount_maker.py','--output','intermediate')
 run(sys.executable,'proportion_retarget.py')
 run(sys.executable,'validate_glb.py')
 run(sys.executable,'maker_qa.py','--rerun')
 run(a.godot.resolve(),'--headless','--path',ROOT,'--script','native_test.gd')
 run(sys.executable,'audit_native_lods.py','--godot',a.godot.resolve())
 if not a.technical_only:
  run(a.blender,'-b','-t','4','--python','render_mounts.py')
  run(a.blender,'-b','-t','4','--python','check_ground.py')
  run(sys.executable,'compose_preview.py')
  if a.previous:
   d=ROOT/'previous';d.mkdir(exist_ok=True)
   for role in ['cavalry','knight']:
    src=(a.previous/f'{role}_mount.glb').resolve();dst=d/f'{role}_mount.glb'
    if src!=dst.resolve():shutil.copy2(src,dst)
   run(sys.executable,'silhouette_compare.py')
 print('TECHNICAL_QA_COMPLETE; VISUAL_REVIEW_HOLD; NO GAME REGISTRATION')
if __name__=='__main__':main()
