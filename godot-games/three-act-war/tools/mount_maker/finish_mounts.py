"""Reproducible final review stage from exact verified V9 cavalry + V4 knight."""
from pathlib import Path
import argparse,os,subprocess,sys,shutil
from mount_maker import sha_git
ROOT=Path(__file__).resolve().parent
p=argparse.ArgumentParser();p.add_argument('--godot',type=Path,required=True);p.add_argument('--blender',default='blender');a=p.parse_args();d=ROOT/'previous';d.mkdir(exist_ok=True)
expected={'cavalry':'ecaff8d9b0f89688626f1791982bec9d939e9c1e','knight':'7ca1f79076a603dbabd21afb343c1ec54b06cc19'}
for k,v in expected.items():
 src=ROOT/'output'/f'{k}_mount.glb';assert sha_git(src.read_bytes())==v,'expected verified base GLB';shutil.copy2(src,d/f'{k}_mount.glb')
env=dict(os.environ);env['HOME']=str(ROOT/'.native-home')
def run(*cmd):subprocess.run([str(x)for x in cmd],cwd=ROOT,env=env,check=True)
for role in ['cavalry','knight']:
 run(sys.executable,role+'_finish.py')
 run(sys.executable,role+'_finish_qa.py')
run(sys.executable,'knight_clearance.py')
run(sys.executable,'final_structure.py')
run(a.godot.resolve(),'--headless','--path',ROOT,'--script','native_test.gd')
run(sys.executable,'audit_native_lods.py','--godot',a.godot.resolve())
run(sys.executable,'saddle_contact.py')
run(a.blender,'-b','-t','4','-P','render_mounts.py')
run(a.blender,'-b','-t','4','-P','check_ground.py')
print('FINAL_MOUNT_TECHNICAL_QA; VISUAL_APPROVAL_REQUIRES_SUPERVISOR; NO GAME REGISTRATION')
