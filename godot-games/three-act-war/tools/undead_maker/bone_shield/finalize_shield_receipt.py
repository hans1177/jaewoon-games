"""Promote verified micro-refined candidate inside isolated review output, retaining base locally."""
from pathlib import Path
import json,sys,hashlib,shutil
R=Path(__file__).resolve().parent;out=Path(sys.argv[1]) if len(sys.argv)>1 else R/'output';p=out/'bone_shield_receipt.json';j=json.loads(p.read_text());r=json.loads((out/'shield_mount_refinement.json').read_text());orig=out/'bone_shield.glb';refined=out/'bone_shield_refined.glb'
assert hashlib.sha256(orig.read_bytes()).hexdigest()==j['sha256']
assert hashlib.sha256(refined.read_bytes()).hexdigest()==r['result_sha256']
assert j['git_blob']==r['base_git']
shutil.copyfile(orig,out/'bone_shield_unrefined.glb');shutil.copyfile(p,out/'bone_shield_unrefined_receipt.json');shutil.copyfile(refined,orig)
j['base_generation_git']=j['git_blob'];j['base_generation_sha256']=j['sha256'];j['git_blob']=r['result_git'];j['sha256']=r['result_sha256'];j['mount_micro_refinement']=r;p.write_text(json.dumps(j,indent=2))
