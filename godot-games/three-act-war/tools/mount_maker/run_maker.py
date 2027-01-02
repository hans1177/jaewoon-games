"""Single-command exact-input mount production and technical QA.
No game registration. Native rendering and Godot import are required by default.
"""
from pathlib import Path
import argparse,subprocess,sys,shutil,os,json
ROOT=Path(__file__).resolve().parent
def main():
 p=argparse.ArgumentParser();p.add_argument('--repo',type=Path,help='existing authorized checkout; omitted when exact input already staged');p.add_argument('--godot',required=True,type=Path);p.add_argument('--blender',default='blender');p.add_argument('--previous',type=Path,help='previous verified GLB directory for same-scale comparison');p.add_argument('--hindleg-v9',action='store_true',help='constrained hindleg rotations and midpoint support on V8');p.add_argument('--smooth-v8',action='store_true',help='smooth V7 cavalry throat and crest profile without hoof/rig changes');p.add_argument('--sagittal-v7',action='store_true',help='apply source-guided sagittal neck and four hoof shapes; preserve knight and V6 animation/skin');p.add_argument('--neck-v6',action='store_true',help='apply neck-only V6 after deterministic V5 foreleg stage');p.add_argument('--foreleg-v5',action='store_true',help='apply cavalry-only foreleg retarget; knight base output stays byte-identical');p.add_argument('--technical-only',action='store_true',help='explicitly skip visual and native Blender ground proof; not a final visual handoff');a=p.parse_args()
 if a.hindleg_v9:a.smooth_v8=True
 if a.smooth_v8:a.sagittal_v7=True
 if a.sagittal_v7:a.neck_v6=True
 if a.neck_v6:a.foreleg_v5=True
 env=dict(os.environ);env['OPENBLAS_NUM_THREADS']='1';env['HOME']=str(ROOT/'.native-home');(ROOT/'.native-home').mkdir(exist_ok=True)
 def run(*cmd):subprocess.run([str(x) for x in cmd],cwd=ROOT,env=env,check=True)
 if a.repo:run(sys.executable,'stage_inputs.py',a.repo.resolve())
 run(sys.executable,'mount_maker.py','--output','intermediate')
 run(sys.executable,'proportion_retarget.py')
 run(sys.executable,'validate_glb.py')
 run(sys.executable,'maker_qa.py','--rerun')
 if a.foreleg_v5:
  d=ROOT/'previous';d.mkdir(exist_ok=True)
  shutil.copy2(ROOT/'output/cavalry_mount.glb',d/'cavalry_mount.glb')
  run(sys.executable,'foreleg_refine.py')
  run(sys.executable,'foreleg_qa.py','--rerun')
  run(sys.executable,'motion_smoothness.py')
  if a.neck_v6:
   if not a.technical_only:
    run(a.blender,'-b','-t','4','--python','render_mounts.py','--','cavalry')
    run(a.blender,'-b','-t','4','--python','render_foreleg_comparison.py')
    run(sys.executable,'compose_foreleg.py')
   shutil.copy2(ROOT/'output/cavalry_mount.glb',d/'cavalry_v5.glb')
   run(sys.executable,'neck_refine.py','--input',d/'cavalry_v5.glb')
   run(sys.executable,'neck_qa.py','--baseline',d/'cavalry_v5.glb')
   run(sys.executable,'neck_forehoof_audit.py','--baseline',d/'cavalry_v5.glb')
   if a.sagittal_v7:
    shutil.copy2(ROOT/'output/cavalry_mount.glb',d/'cavalry_mount.glb')
    run(sys.executable,'neck_sagittal.py','--input',d/'cavalry_mount.glb','--output',d/'cavalry_neck_v7.glb')
    run(sys.executable,'hoof_refine.py','--input',d/'cavalry_neck_v7.glb')
    run(sys.executable,'v7_qa.py')
    run(sys.executable,'v7_forehoof_audit.py')
    if a.smooth_v8:
     shutil.copy2(ROOT/'output/cavalry_mount.glb',d/'cavalry_mount.glb')
     run(sys.executable,'neck_smooth.py')
     run(sys.executable,'v8_qa.py')
     run(sys.executable,'v8_forehoof_audit.py')
     if a.hindleg_v9:
      if not a.technical_only:
       run(a.blender,'-b','-t','4','--python','render_mounts.py','--','cavalry')
       im=d/'v8_images';im.mkdir(exist_ok=True)
       for n in ['cavalry_walk_side.png','cavalry_walk_threequarter.png']:shutil.copy2(ROOT/'output'/n,im/n)
      shutil.copy2(ROOT/'output/cavalry_mount.glb',d/'cavalry_mount.glb')
      run(sys.executable,'hindleg_refine.py')
      run(sys.executable,'v9_qa.py')
      run(sys.executable,'v9_allhoof_audit.py')
 run(a.godot.resolve(),'--headless','--path',ROOT,'--script','native_test.gd')
 run(sys.executable,'audit_native_lods.py','--godot',a.godot.resolve())
 if not a.technical_only:
  run(a.blender,'-b','-t','4','--python','render_mounts.py','--','cavalry') if a.foreleg_v5 else run(a.blender,'-b','-t','4','--python','render_mounts.py')
  run(a.blender,'-b','-t','4','--python','check_ground.py')
  if a.hindleg_v9:
   run(a.blender,'-b','-t','4','--python','render_hindleg_comparison.py')
   run(sys.executable,'compose_hindleg.py','--baseline-images',ROOT/'previous/v8_images')
   run(sys.executable,'saddle_contact.py')
  elif a.smooth_v8:
   run(a.blender,'-b','-t','4','--python','render_neck_smooth.py')
   run(sys.executable,'compose_smooth.py')
   run(sys.executable,'saddle_contact.py')
  elif a.sagittal_v7:
   run(a.blender,'-b','-t','4','--python','render_sagittal_comparison.py')
   run(a.blender,'-b','-t','4','--python','render_hoof_comparison.py')
   run(sys.executable,'compose_sagittal.py')
   run(sys.executable,'saddle_contact.py')
  elif a.neck_v6:
   run(a.blender,'-b','-t','4','--python','render_neck_comparison.py','--',ROOT/'previous/cavalry_v5.glb')
   run(sys.executable,'compose_neck.py')
   run(sys.executable,'saddle_contact.py')
  elif a.foreleg_v5:
   run(a.blender,'-b','-t','4','--python','render_foreleg_comparison.py')
   run(sys.executable,'compose_foreleg.py')
  else:run(sys.executable,'compose_preview.py')
  if a.previous and not a.foreleg_v5:
   d=ROOT/'previous';d.mkdir(exist_ok=True)
   for role in ['cavalry','knight']:
    src=(a.previous/f'{role}_mount.glb').resolve();dst=d/f'{role}_mount.glb'
    if src!=dst.resolve():shutil.copy2(src,dst)
   run(sys.executable,'silhouette_compare.py')
 print('TECHNICAL_QA_COMPLETE; VISUAL_REVIEW_HOLD; NO GAME REGISTRATION')
if __name__=='__main__':main()
